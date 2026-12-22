--!strict
-- Low-end device support (2026-12-12 evening sprint, part 3). The scene itself is light (about 3k
-- instances; at most ~120k triangles and ~180 draw calls in any view), so what costs on a weak device
-- is the dynamic lights, the post-processing and the particles. This module watches the frame rate
-- and the player's graphics quality; when either is low it switches the client to "low spec": bloom
-- off, haze off, every dynamic light off (the neon, the ambient and the floodlit floors still carry
-- the look), particle emitters thinned, and the outline on every fighter but the bomb carrier off (the
-- armour already shows the side). A low graphics setting switches it on and off; a frame
-- rate that stays low switches it on for the rest of the session. Purely local and visual.
-- Other modules can read Performance.low() (also the LocalPlayer attribute "LowSpec").

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)

local Performance = {}

local C = Config.Performance
local isLow = false
-- What low spec changed, per instance: the values the game wants (restored when low spec ends), and
-- the connections that keep the low values while game code writes new ones. Weak keys, and dropped
-- when the instance is destroyed, so short-lived effects don't pile up over a long session.
type Entry = { wanted: { [string]: any }, conns: { RBXScriptConnection } }
local saved: { [Instance]: Entry } = setmetatable({}, { __mode = "k" }) :: any
local addedConn: RBXScriptConnection? = nil
local writing = false -- our own writes, which the property listeners ignore

function Performance.low(): boolean
	return isLow
end

-- Reserve the local strike separately so simultaneous contacts cannot starve it.
-- The allowances refill every frame. (Not RunService.FrameNumber: game scripts may not read it.)
local emitted, viewEmitted = 0, 0
RunService.RenderStepped:Connect(function()
	emitted, viewEmitted = 0, 0
end)
local recent: { { at: number, count: number } } = {}
function Performance.emitHammer(emitter: ParticleEmitter, requested: number, firstPerson: boolean?): boolean
	local budget = Config.HammerSkins
	local scale = if isLow then C.ParticleScale else 1
	if firstPerson then
		local remaining = math.floor(budget.ViewFrameCap * scale + 0.5) - viewEmitted
		local count = math.min(remaining, math.floor(math.min(requested, budget.ViewBurstCap) * scale + 0.5))
		if count <= 0 then
			return false
		end
		viewEmitted += count
		emitter:Emit(count)
		return true
	end
	local cap = if isLow then budget.LowBurstCap else budget.BurstCap
	local remaining = (if isLow then budget.LowFrameCap else budget.FrameCap) - emitted
	local now = os.clock()
	local available = if isLow then budget.LowSecondCap else budget.SecondCap
	for i = #recent, 1, -1 do
		local burst = recent[i]
		if now - burst.at >= 1 then
			table.remove(recent, i)
		else
			available -= burst.count
		end
	end
	local scaled = math.floor(requested * scale + 0.5)
	local count = math.min(cap, remaining, available, scaled)
	if count <= 0 then
		return false
	end
	table.insert(recent, { at = now, count = count })
	emitted += count
	emitter:Emit(count)
	return true
end

local function forget(inst: Instance)
	local e = saved[inst]
	if e then
		for _, c in e.conns do
			c:Disconnect()
		end
		saved[inst] = nil
	end
end

-- Hold `prop` of `inst` at low(wanted) while low spec is on, remembering the game's wanted value
-- (also when game code changes it later). Idempotent: an instance is degraded once.
local function hold(inst: Instance, prop: string, low: (any) -> any)
	local e = saved[inst]
	if not e then
		e = { wanted = {}, conns = {} }
		saved[inst] = e
		table.insert(e.conns, inst.Destroying:Connect(function()
			forget(inst)
		end))
	end
	if e.wanted[prop] ~= nil then
		return
	end
	e.wanted[prop] = (inst :: any)[prop]
	writing = true;
	(inst :: any)[prop] = low(e.wanted[prop])
	writing = false
	table.insert(e.conns, inst:GetPropertyChangedSignal(prop):Connect(function()
		if writing or not isLow then
			return
		end
		e.wanted[prop] = (inst :: any)[prop]
		writing = true;
		(inst :: any)[prop] = low(e.wanted[prop])
		writing = false
	end))
end

local function constant(v: any): (any) -> any
	return function()
		return v
	end
end

local function degrade(inst: Instance)
	if not isLow then
		return
	end
	if inst:IsA("Light") then
		hold(inst, "Enabled", constant(false))
	elseif inst:IsA("ParticleEmitter") then
		hold(inst, "Rate", function(rate)
			return rate * C.ParticleScale
		end)
	elseif inst:IsA("Highlight") and inst.Name == "SideHighlight" then
		hold(inst, "Enabled", function(on)
			return on and inst.Parent ~= nil and inst.Parent:HasTag("BombCarrier")
		end)
	end
end

-- The bomb changed hands: its carrier's outline shows, the last one's goes.
local function restyleCarrier(model: Instance)
	local outline = model:FindFirstChild("SideHighlight")
	local e = outline and saved[outline]
	if isLow and outline and e and e.wanted.Enabled ~= nil then
		writing = true;
		(outline :: any).Enabled = e.wanted.Enabled and model:HasTag("BombCarrier")
		writing = false
	end
end

local function setLow(low: boolean)
	if low == isLow then
		return
	end
	isLow = low
	local player = Players.LocalPlayer
	if player then
		player:SetAttribute("LowSpec", low)
	end
	if low then
		for _, e in Lighting:GetChildren() do
			if e:IsA("BloomEffect") or e:IsA("SunRaysEffect") or e:IsA("DepthOfFieldEffect") then
				hold(e, "Enabled", constant(false))
			elseif e:IsA("Atmosphere") then
				hold(e, "Haze", constant(0))
				hold(e, "Glare", constant(0))
			end
		end
		for _, d in Workspace:GetDescendants() do
			degrade(d)
		end
		addedConn = Workspace.DescendantAdded:Connect(function(d)
			-- A new body is hundreds of instances and few are lights or emitters: don't schedule a thread for each.
			if d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("Highlight") then
				task.defer(degrade, d) -- after its creator has set it up; skipped if low spec ended meanwhile
			end
		end)
	else
		if addedConn then
			addedConn:Disconnect()
			addedConn = nil
		end
		writing = true
		for inst, e in saved do
			for prop, value in e.wanted do
				(inst :: any)[prop] = value
			end
		end
		writing = false
		for inst in saved do
			forget(inst)
		end
	end
end

-- The player's own graphics setting, 1-10; 0 when it is on Automatic.
local function qualityLevel(): number
	local ok, level = pcall(function()
		return (UserSettings():GetService("UserGameSettings") :: any).SavedQualityLevel.Value
	end)
	return if ok and typeof(level) == "number" then level else 0
end

function Performance.start()
	CollectionService:GetInstanceAddedSignal("BombCarrier"):Connect(restyleCarrier)
	CollectionService:GetInstanceRemovedSignal("BombCarrier"):Connect(restyleCarrier)
	local frames, elapsed = 0, 0
	local lowStreak = 0
	local fpsLow = false -- sticky: low spec raises the frame rate, so switching back would flip-flop
	local sessionTime = 0
	RunService.Heartbeat:Connect(function(dt)
		frames += 1
		elapsed += dt
		sessionTime += dt
		if elapsed < C.SampleSeconds then
			return
		end
		local fps = frames / elapsed
		local sampleStart = sessionTime - elapsed
		frames, elapsed = 0, 0
		-- Loading stalls aren't the device's real frame rate: latching low spec on them dimmed the lobby for
		-- good. Only samples that start after the warmup count.
		if not fpsLow and sampleStart >= C.WarmupSeconds then
			lowStreak = if fps < C.LowFps then lowStreak + 1 else 0
			fpsLow = lowStreak >= C.SamplesToSwitch
		end
		local level = qualityLevel()
		setLow(fpsLow or (level > 0 and level <= C.LowQualityLevel))
	end)
end

return Performance
