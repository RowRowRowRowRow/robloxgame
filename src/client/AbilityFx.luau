--!strict
-- The client half of server/Abilities: what Rewind, Barricade, Launch Pad, Tether, Oil Slick, Hammer
-- Throw and Snare Mine look and sound like, and the two that act on our own body (the chain and oil,
-- through shared/AbilityMotion; a launch, through WallKick).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AbilityMotion = require(Shared.AbilityMotion)
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local AbilityRules = require(Shared.Rules.AbilityRules)
local CameraController = require(script.Parent.CameraController)
local Fx = require(script.Parent.Fx)
local ProgressUi = require(script.Parent.ProgressUi)
local State = require(script.Parent.State)
local WallKick = require(script.Parent.WallKick)

local AbilityFx = {}

local AB = Config.Abilities
local P = Config.Palette
local kit = Fx.kit
local player = Players.LocalPlayer
local UP = CFrame.Angles(0, 0, math.rad(90)) -- a cylinder lying flat
-- A trail puddle plays maxDuration of SlickTrail's drips, from up to this far in.
local SLICK_TRAIL_SLICES = math.max(0, Config.Sounds.SlickTrail.length - Config.Sounds.SlickTrail.maxDuration)
-- Which chain each tether hum belongs to now: a pooled copy may be handed to a newer chain.
local humOwner: { [Sound]: any } = setmetatable({}, { __mode = "k" }) :: any

local folder = Instance.new("Folder")
folder.Name = "AbilityFx"
folder.Parent = Workspace

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Shape = shape or Enum.PartType.Block
	p.Material = material or Enum.Material.Neon
	p.Color, p.Size, p.CFrame = color, size, cf
	p.Parent = parent
	return p
end

local function rootOf(model: any): BasePart?
	if typeof(model) ~= "Instance" or not model:IsA("Model") then
		return nil
	end
	local r = model:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

local function num(v: any, default: number): number
	return if typeof(v) == "number" then v else default
end

-- Run `fn(elapsed, dt)` each frame until it returns false, then `done`.
local function animate(fn: (number, number) -> boolean, done: () -> ())
	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function(dt)
		if not fn(os.clock() - t0, dt) then
			conn:Disconnect()
			done()
		end
	end)
end

-- Placed things: the server's part is the plain shape; this adds the side-coloured lights. ----------

-- Was it placed by someone we're playing against? (Not for a spectator, who has no side.)
local function isEnemys(base: BasePart): boolean
	local character = player.Character
	local side = State.mySide() or (character and character:GetAttribute("BR_Side"))
	return side ~= nil and base:GetAttribute("BR_Side") ~= side
end

local function dress(inst: Instance)
	if not inst:IsA("BasePart") then
		return
	end
	local base = inst :: BasePart
	local kind = base:GetAttribute("BR_Kind")
	local color = (base:GetAttribute("BR_Color") or P.WarmWhite) :: Color3
	local ends = num(base:GetAttribute("BR_EndsAt"), math.huge)
	local lights: { Part } = {}
	local at = base.Position
	if kind == "barricade" and base:GetAttribute("BR_Art") then -- the modelled wall has its own team lights
		kit.burst(at, P.WarmWhite, 2, 9, 0.2)
		kit.playSound("BarricadeUp", at)
	elseif kind == "barricade" then
		local S = AB.barricade
		local top = base.CFrame * CFrame.new(0, base.Size.Y / 2, 0)
		table.insert(lights, part(base, Vector3.new(S.Width, 0.2, S.Depth + 0.1), top, color))
		for _, side in { -1, 1 } do
			table.insert(lights, part(base, Vector3.new(0.3, S.Height, S.Depth + 0.2), top * CFrame.new(side * S.Width / 2, -S.Height / 2, 0), color))
		end
		kit.burst(at, P.WarmWhite, 2, 9, 0.2)
		kit.playSound("BarricadeUp", at)
	elseif kind == "pad" then
		local S = AB.pad
		local dir = base:GetAttribute("BR_Dir")
		local heading = if typeof(dir) == "Vector3" then dir else Vector3.zAxis
		table.insert(lights, part(base, Vector3.new(0.1, S.Radius * 2, S.Radius * 2), base.CFrame * CFrame.new(-0.16, 0, 0), color, nil, Enum.PartType.Cylinder))
		-- Chevrons pointing the way it throws.
		local up = base.CFrame.RightVector
		local along = (heading - up * heading:Dot(up)).Unit
		local frame = CFrame.lookAt(at + up * 0.3, at + up * 0.3 + along, up)
		for i = 0, 1 do
			for _, side in { -1, 1 } do
				table.insert(lights, part(base, Vector3.new(0.4, 0.12, 1.9),
					frame * CFrame.new(side * 0.6, 0, 0.6 - i * 1.5) * CFrame.Angles(0, side * math.rad(45), 0), P.WarmWhite, Enum.Material.SmoothPlastic))
			end
		end
		kit.ring(at, color, S.Radius * 3, 0.3)
		kit.playSound("PadPlace", at)
	elseif kind == "slick" then
		local d = base.Size.Y + 0.5 -- each puddle its own size (the trail's are smaller)
		local rim = part(base, Vector3.new(0.06, d, d), base.CFrame * CFrame.new(-0.04, 0, 0), color, nil, Enum.PartType.Cylinder)
		table.insert(lights, rim)
		if base:GetAttribute("BR_Trail") then -- each trail puddle: a different slice of the drips
			kit.playSound("SlickTrail", at, nil, nil, nil, math.random() * SLICK_TRAIL_SLICES)
		else
			kit.playSound("SlickSplat", at)
		end
	elseif kind == "mine" and isEnemys(base) then
		-- All an enemy gets is a faint disc: no light, no tick, no ring.
		base.Material, base.Transparency = Enum.Material.SmoothPlastic, AB.mine.EnemyFade
		kit.playSound("MinePlace", at)
		return
	elseif kind == "mine" then
		local dome = part(base, Vector3.one * 0.9, base.CFrame * CFrame.new(0.3, 0, 0), color, nil, Enum.PartType.Ball)
		table.insert(lights, dome)
		local armedAt = num(base:GetAttribute("BR_ArmedAt"), 0)
		kit.playSound("MinePlace", at)
		task.spawn(function()
			while base.Parent do -- dull until armed, then a blink and a tick you can hear nearby
				local armed = Workspace:GetServerTimeNow() >= armedAt
				dome.Color = if armed then P.DangerRed else color
				dome.Transparency = if armed then 0 else 0.5
				if armed then
					kit.playSound("FuseTick", at, 0.7, 0.5)
					kit.ring(at + Vector3.yAxis * 0.2, P.DangerRed, AB.mine.Radius * 2, 0.4)
				end
				task.wait(0.15)
				if not base.Parent then
					break
				end
				dome.Transparency = 0.6
				task.wait(0.85)
			end
		end)
		return
	end
	-- Blink through the last second, so nobody is surprised when it goes.
	task.delay(math.max(0, ends - Workspace:GetServerTimeNow() - 1), function()
		local art = base:GetAttribute("BR_Art") and base:FindFirstChild("Art")
		if art then -- the model's glow strips blink too (gathered now: they may replicate after the tag)
			for _, d in art:GetDescendants() do
				if d:IsA("BasePart") and d:GetAttribute("BR_Team") == "glow" then
					table.insert(lights, d :: any)
				end
			end
		end
		for i = 1, 10 do
			for _, l in lights do
				l.Transparency = if i % 2 == 1 then 0.8 else 0
			end
			task.wait(0.1)
			if not base.Parent then
				return
			end
		end
	end)
end

-- Cues --------------------------------------------------------------------------------------------

local leash: { holder: BasePart, untilT: number }? = nil -- we are on someone's chain
local chains: { [Model]: () -> () } = {} -- by victim: stop drawing it
-- Thrown hammers in the air, by thrower. back: seconds after the release that it is in the hand again.
type Flight = { landed: Vector3?, back: number }
local flying: { [Model]: Flight } = {}

local handlers: { [string]: (Vector3, any) -> () } = {
	abilityRefused = function(pos, info)
		kit.playMine({ info.model }, "Denied", pos)
	end,

	-- A body-sized ghost where they will reappear, for the whole wind-up.
	rewindStart = function(pos, info)
		local to = if typeof(info.to) == "Vector3" then info.to else pos
		local windup = num(info.windup, AB.rewind.Windup)
		local ghost = part(folder, Vector3.new(2, 5, 1.4), CFrame.new(to), P.Blue, Enum.Material.ForceField)
		kit.ring(to - Vector3.yAxis * 2.7, P.Blue, 8, windup)
		kit.burst(pos, P.Blue, 5, 1, windup)
		kit.playSound("RewindCharge", pos, nil, nil, kit.isMe(info.model), math.max(0, Config.Sounds.RewindCharge.length - windup))
		task.delay(windup + 0.1, ghost.Destroy, ghost)
	end,
	rewind = function(pos, info)
		local to = if typeof(info.to) == "Vector3" then info.to else pos
		kit.burst(pos, P.Blue, 3, 0.5, 0.25)
		kit.burst(to, P.Blue, 0.5, 5, 0.25)
		local len = (to - pos).Magnitude
		if len > 1 then
			local trail = part(folder, Vector3.new(0.5, 0.5, len), CFrame.lookAt((pos + to) / 2, to), P.Blue)
			trail.Transparency = 0.3
			TweenService:Create(trail, TweenInfo.new(0.35), { Transparency = 1, Size = Vector3.new(0.05, 0.05, len) }):Play()
			task.delay(0.4, trail.Destroy, trail)
		end
		kit.playSound("Rewind", to, nil, nil, kit.isMe(info.model))
	end,

	barricadeHit = function(pos) -- a blow it survived: sparks and a deep clang
		kit.burst(pos, P.WarmWhite, 3, 8, 0.15)
		kit.playSound("BarricadeHit", pos)
	end,
	barricadeBreak = function(pos, info)
		local color = if typeof(info.color) == "Color3" then info.color else P.WarmWhite
		for i = 1, 8 do
			local chunk = part(folder, Vector3.new(1.6, 1.4, 0.8), CFrame.new(pos + Vector3.new((i - 4.5) * 1.1, math.random() * 2, 0)),
				if i % 4 == 0 then color else P.Gunmetal, if i % 4 == 0 then nil else Enum.Material.DiamondPlate)
			local goal = chunk.CFrame * CFrame.new((math.random() - 0.5) * 12, 3 + math.random() * 4, (math.random() - 0.5) * 12)
				* CFrame.Angles(math.random() * 6, math.random() * 6, 0)
			TweenService:Create(chunk, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = goal, Transparency = 1 }):Play()
			task.delay(0.55, chunk.Destroy, chunk)
		end
		kit.burst(pos, P.WarmWhite, 3, 10, 0.2)
		kit.playSound("BarricadeBreak", pos)
	end,

	padLaunch = function(pos, info)
		kit.ring(pos, P.WarmWhite, AB.pad.Radius * 4, 0.3)
		kit.burst(pos, P.WarmWhite, 2, 7, 0.2)
		kit.playSound("PadLaunch", pos, nil, nil, kit.isMe(info.model))
		if kit.isMe(info.model) then
			WallKick.launched()
			CameraController.kick(Vector3.new(0, -0.5, 0.3), 0.25)
		end
	end,

	tetherStart = function(pos, info)
		kit.burst(pos, P.CoreGold, 4, 1, num(info.windup, 0.2))
		kit.playSound("TetherFire", pos, nil, nil, kit.isMe(info.model))
	end,
	tetherMiss = function(pos, info)
		local to = if typeof(info.to) == "Vector3" then info.to else pos
		local len = (to - pos).Magnitude
		if len > 1 then
			local line = part(folder, Vector3.new(0.12, 0.12, len), CFrame.lookAt((pos + to) / 2, to), P.CoreGold)
			TweenService:Create(line, TweenInfo.new(0.25), { Transparency = 1 }):Play()
			task.delay(0.3, line.Destroy, line)
		end
		kit.playMine({ info.model }, "GrappleMiss", pos)
	end,
	tether = function(pos, info)
		local holder, held = rootOf(info.model), rootOf(info.target)
		local duration = num(info.duration, AB.tether.Duration)
		kit.burst(pos, P.CoreGold, 1, 5, 0.25)
		local involved = kit.isMe(info.model) or kit.isMe(info.target)
		kit.playSound("TetherLatch", pos, nil, nil, involved)
		if not holder or not held then
			return
		end
		-- The chain hums while it holds: looped, following the holder, stopped with the chain.
		local hum = kit.playSound("TetherLoop", pos, nil, nil, involved)
		local humId = {}
		if hum then
			hum.Looped = true
			humOwner[hum] = humId
			if not involved then
				hum.Parent = holder
			end
		end
		if kit.isMe(info.target) then
			leash = { holder = holder, untilT = os.clock() + duration + 0.5 } -- the server's end cue comes first
			kit.floatingText(pos, "TETHERED!", P.CoreGold)
		end
		local victim = info.target :: Model
		if chains[victim] then
			chains[victim]()
		end
		local links: { Part } = {}
		for i = 1, 14 do
			links[i] = part(folder, Vector3.new(0.35, 0.12, 0.8), held.CFrame, if i % 2 == 0 then P.CoreGold else P.Gunmetal, if i % 2 == 0 then nil else Enum.Material.Metal)
		end
		local live = true
		local function stop()
			live = false
		end
		chains[victim] = stop
		animate(function(elapsed)
			if not live or elapsed > duration + 0.5 or not holder.Parent or not held.Parent then
				return false
			end
			local a, b = holder.Position, held.Position
			local d = b - a
			-- It sags while there is slack.
			local sag = math.max(0, 1 - d.Magnitude / AB.tether.Leash) * 2.5
			for i, l in links do
				local f = (i - 0.5) / #links
				local p = a + d * f - Vector3.yAxis * (sag * 4 * f * (1 - f))
				if d.Magnitude > 0.1 then
					l.CFrame = CFrame.lookAt(p, p + d) * CFrame.Angles(0, 0, if i % 2 == 0 then math.pi / 2 else 0)
				end
			end
			return true
		end, function()
			for _, l in links do
				l:Destroy()
			end
			if hum and humOwner[hum] == humId then
				humOwner[hum] = nil
				hum.Looped = false
				hum:Stop()
				if not involved then
					hum:Destroy() -- ours was moved off its throwaway anchor
				end
			end
			if chains[victim] == stop then
				chains[victim] = nil
			end
		end)
	end,
	tetherEnd = function(pos, info)
		if kit.isMe(info.target) then
			leash = nil
		end
		local stop = if info.target then chains[info.target] else nil
		if stop then
			stop()
			chains[info.target] = nil
		end
		if info.broke then
			kit.burst(pos, P.CoreGold, 1, 4, 0.2)
			kit.playSound("TetherSnap", pos, nil, nil, kit.isMe(info.target) or kit.isMe(info.model))
		end
	end,

	throwStart = function(pos, info)
		kit.burst(pos, P.DangerRed, 4, 1, num(info.windup, 0.25))
		kit.playSound("SwingWindup", pos, 1.15, 1, kit.isMe(info.model))
	end,
	-- A copy of the thrower's own hammer spins out, and comes back to the hand.
	throw = function(pos, info)
		local model = info.model
		local mine = kit.isMe(model)
		kit.playSound("Throw", pos, nil, nil, mine)
		local root = rootOf(model)
		local hammer = if root then model:FindFirstChild("Hammer") else nil
		if not root or not hammer or not hammer:IsA("Model") or typeof(info.dir) ~= "Vector3" then
			return
		end
		local copy = hammer:Clone()
		for _, tag in copy:GetTags() do
			copy:RemoveTag(tag) -- not a held hammer: SwingAnim and HammerFx follow the tag
		end
		for _, d in copy:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.Transparency = true, false, false, false, 0
			elseif d:IsA("JointInstance") or d:IsA("WeldConstraint") then
				d:Destroy()
			end
		end
		copy.Parent = folder
		local dir: Vector3 = info.dir
		local speed, range = num(info.speed, AB.throw.Speed), num(info.range, AB.throw.Range)
		local state: Flight = { landed = nil, back = num(info.back, AB.throw.Disarm) }
		flying[model] = state
		local turnedAt: number? = nil
		local turnedFrom = pos
		animate(function(elapsed)
			if elapsed >= state.back or not root.Parent then
				return false
			end
			local at: Vector3
			if not turnedAt and (state.landed or elapsed * speed >= range) then
				turnedAt, turnedFrom = elapsed, state.landed or pos + dir * range
			end
			if turnedAt then
				local f = (elapsed - turnedAt) / math.max(state.back - turnedAt, 0.05)
				at = turnedFrom:Lerp(root.Position, f * f) + Vector3.yAxis * (math.sin(f * math.pi) * 4)
			else
				at = pos + dir * (elapsed * speed)
			end
			copy:PivotTo(CFrame.lookAt(at, at + dir) * CFrame.Angles(-elapsed * 22, 0, 0))
			return true
		end, function()
			copy:Destroy()
			if mine and root.Parent then
				kit.playSound("HammerReturn", root.Position, nil, nil, true)
			end
			if flying[model] == state then
				flying[model] = nil
			end
		end)
	end,
	throwEnd = function(pos, info)
		local state = if info.model then flying[info.model] else nil
		if state then
			state.landed = pos
		end
		kit.burst(pos, P.WarmWhite, 1, 4, 0.2)
		if info.wall then
			kit.playSound("ThrowWall", pos)
		end
	end,
	throwHit = function(pos, info)
		local state = if info.attacker then flying[info.attacker] else nil
		if state then
			state.back = num(info.back, state.back) -- a hit brings it back sooner
		end
		kit.burst(pos, P.WarmWhite, 2, 8, 0.2)
		local mine = kit.isMe(info.model) or kit.isMe(info.attacker)
		kit.playSound("ThrowHit", pos, nil, nil, mine)
		local stun = num(info.stun, 0)
		if stun > 0 and rootOf(info.model) then
			kit.startTint("stun", info.model, P.CoreGold, stun, true, true)
		end
		if kit.isMe(info.model) then
			CameraController.kick(Vector3.new(0, 0.2, 0.7), 0.25)
		end
	end,

	mineSnap = function(pos, info)
		local duration = num(info.duration, AB.mine.Root)
		kit.burst(pos, P.DangerRed, 1, 7, 0.2)
		kit.ring(pos, P.DangerRed, 10, 0.3)
		kit.playSound("MineTrigger", pos, nil, nil, kit.isMe(info.model))
		if kit.isMe(info.model) then
			kit.floatingText(pos + Vector3.yAxis * 3, "SNARED!", P.DangerRed)
			CameraController.kick(Vector3.new(0, -0.5, 0), 0.2)
		end
		-- Jaws shut round the ankles for as long as it holds.
		local root = rootOf(info.model)
		if root then
			local jaws = {}
			for i = 0, 5 do
				local cf = CFrame.new(root.Position.X, pos.Y + 0.6, root.Position.Z) * CFrame.Angles(0, i * math.pi / 3, 0) * CFrame.new(0, 0, 1.6) * CFrame.Angles(math.rad(-25), 0, 0)
				table.insert(jaws, part(folder, Vector3.new(0.9, 1.6, 0.3), cf, P.Gunmetal, Enum.Material.Metal))
			end
			task.delay(duration, function()
				for _, j in jaws do
					j:Destroy()
				end
			end)
		end
	end,
	padBreak = function(pos)
		kit.burst(pos, P.WarmWhite, 1, 6, 0.2)
		kit.ring(pos, P.WarmWhite, AB.pad.Radius * 2, 0.25)
		kit.playSound("MineBreak", pos)
	end,
	mineBreak = function(pos)
		kit.burst(pos, P.WarmWhite, 1, 5, 0.2)
		kit.playSound("MineBreak", pos)
	end,
}

-- Rewind's own marker: a ring on the floor where a press would take you (only you see it). ----------

local trail: { AbilityRules.Sample } = {}
local marker: Part? = nil
local lastPos: Vector3? = nil

local function stepMarker(root: BasePart?, humanoid: Humanoid?)
	local R = AB.rewind
	local m = State.match
	local live = State.inPractice() or (State.inMatch() and m ~= nil and m.state == "Live")
	local now = Workspace:GetServerTimeNow()
	local to: Vector3? = nil
	if root and humanoid and humanoid.Health > 0 and live and ProgressUi.active() == "rewind" then
		local at = root.Position
		if lastPos and (at - lastPos).Magnitude > 30 then
			table.clear(trail) -- respawned or put back by the server, which forgot our trail too
		end
		lastPos = at
		AbilityRules.record(trail, now, at, R.SampleEvery, R.Age)
		if (State.cooldownReadyAt.Dash or 0) <= now and not State.amCarrier() then
			to = AbilityRules.rewindTo(trail, now, R.Age, R.MinAge)
		end
		if to then
			to -= Vector3.yAxis * (humanoid.HipHeight + root.Size.Y / 2 - 0.1)
		end
	else
		table.clear(trail)
		lastPos = nil
	end
	if not to then
		if marker then
			marker:Destroy()
			marker = nil
		end
		return
	end
	local p = marker
	if not p then
		p = part(folder, Vector3.new(0.08, 3, 3), CFrame.new(to) * UP, P.Blue, nil, Enum.PartType.Cylinder)
		p.Transparency = 0.55
		marker = p
	end
	p.CFrame = CFrame.new(to) * UP
end

function AbilityFx.start()
	local function dispatch(kind: string, position: Vector3, extra: any)
		local h = handlers[kind]
		if h and typeof(position) == "Vector3" then
			h(position, if typeof(extra) == "table" then extra else {})
		end
	end
	Net.unreliable("Fx_Play").OnClientEvent:Connect(dispatch)
	Net.event("Fx_Cue").OnClientEvent:Connect(dispatch)
	CollectionService:GetInstanceAddedSignal("BR_Placed"):Connect(dress)
	for _, inst in CollectionService:GetTagged("BR_Placed") do
		task.spawn(dress, inst)
	end
	player.CharacterAdded:Connect(function()
		leash = nil
	end)
	RunService.PreSimulation:Connect(function(dt: number)
		local character = player.Character
		local root = rootOf(character)
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not root or not humanoid then
			return
		end
		if leash and os.clock() > leash.untilT then
			leash = nil
		end
		AbilityMotion.step(root, humanoid, character:GetAttribute("BR_Side") :: string?, if leash then leash.holder else nil,
			if State.amCarrier() then AB.slick.CarrierMaxSpeed else AB.slick.MaxSpeed, dt)
	end)
	RunService.Heartbeat:Connect(function()
		local character = player.Character
		stepMarker(rootOf(character), character and character:FindFirstChildOfClass("Humanoid"))
	end)
end

return AbilityFx
