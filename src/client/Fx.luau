--!strict
-- Grey-box visual effects: simple neon shapes that pop and fade. Replace with real VFX later.
-- Also drives the bomb's fuse billboard and blinking.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Players = game:GetService("Players")
local ContentProvider = game:GetService("ContentProvider")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local State = require(script.Parent.State)
local SwingAnim = require(script.Parent.SwingAnim)

type SoundDef = {
	id: string,
	volume: number,
	speed: number,
	pitchJitter: number,
	maxDuration: number,
	hearDistance: number?,
	everywhere: boolean?,
}

-- One template Sound per effect, cloned each time it plays.
local soundTemplates: { [string]: Sound } = {}
for name, def in Config.Sounds :: { [string]: SoundDef } do
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = def.id
	s.Volume = def.volume
	s.RollOffMinDistance = 10
	s.RollOffMaxDistance = def.hearDistance or 120
	soundTemplates[name] = s
end

local Fx = {}

local folder = Instance.new("Folder")
folder.Name = "ClientFx"
folder.Parent = Workspace

local function burst(position: Vector3, color: Color3, fromSize: number, toSize: number, duration: number, shape: Enum.PartType?)
	local p = Instance.new("Part")
	p.Shape = shape or Enum.PartType.Ball
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = 0.2
	p.Size = Vector3.one * fromSize
	p.CFrame = CFrame.new(position)
	p.Parent = folder
	TweenService:Create(p, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.one * toSize,
		Transparency = 1,
	}):Play()
	Debris:AddItem(p, duration + 0.05)
end

local function floatingText(position: Vector3, text: string, color: Color3)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.2
	anchor.CFrame = CFrame.new(position + Vector3.new(0, 4, 0))
	anchor.Parent = folder
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(200, 60)
	gui.AlwaysOnTop = true
	gui.Parent = anchor
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBlack
	t.TextScaled = true
	t.TextColor3 = color
	t.TextStrokeTransparency = 0
	t.Text = text
	t.Parent = gui
	TweenService:Create(anchor, TweenInfo.new(0.8), { CFrame = anchor.CFrame + Vector3.new(0, 3, 0) }):Play()
	TweenService:Create(t, TweenInfo.new(0.8), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(anchor, 0.85)
end

local function swingArc(position: Vector3, dir: Vector3)
	local p = Instance.new("WedgePart")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(255, 255, 255)
	p.Transparency = 0.85 -- faint reach hint; the hammer animation and trail carry the swing now
	p.Size = Vector3.new(0.2, 2.5, 6)
	p.CFrame = CFrame.lookAt(position, position + dir) * CFrame.Angles(0, 0, math.rad(90))
	p.Parent = folder
	TweenService:Create(p, TweenInfo.new(0.15), { Transparency = 1 }):Play()
	Debris:AddItem(p, 0.2)
end

-- Play Config.Sounds[name]: from `position` in 3D, or at full volume for everyone if the sound is
-- marked `everywhere`. Slightly random pitch so repeats don't sound identical; faded out and
-- stopped after its maxDuration.
local function playSound(name: string, position: Vector3)
	local template = soundTemplates[name]
	local def = (Config.Sounds :: any)[name] :: SoundDef?
	if not template or not def then
		return
	end
	local anchor: Instance
	if def.everywhere then
		anchor = Instance.new("Folder") -- a Sound that isn't in a part or attachment plays non-positionally
	else
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Transparency = 1
		part.Size = Vector3.one * 0.2
		part.CFrame = CFrame.new(position)
		anchor = part
	end
	local s = template:Clone()
	s.PlaybackSpeed = def.speed * (1 + (math.random() * 2 - 1) * def.pitchJitter)
	s.Parent = anchor
	anchor.Parent = folder
	s:Play()
	-- Short effects cut off crisply; long ones (crowds) fade out gently.
	local fade = math.min(def.maxDuration / 3, if def.maxDuration >= 2 then 0.8 else 0.15)
	task.delay(def.maxDuration - fade, function()
		if s.Parent then
			TweenService:Create(s, TweenInfo.new(fade), { Volume = 0 }):Play()
		end
	end)
	Debris:AddItem(anchor, def.maxDuration + 0.05)
end

local handlers: { [string]: (Vector3, any) -> () } = {
	swing = function(pos, extra)
		local dir = if typeof(extra) == "table" then extra.dir else nil
		local model = if typeof(extra) == "table" then extra.model else nil
		if typeof(dir) == "Vector3" then
			swingArc(pos, dir)
		end
		if typeof(model) == "Instance" and model:IsA("Model") then
			local mine = model == Players.LocalPlayer.Character
			if mine and SwingAnim.startedRecently(model, 0.5) then
				return -- already animated the moment we clicked (Input)
			end
			-- Remote swings were already resolved on the server: skip most of the wind-up so the
			-- hammer comes down close to when the hit shows.
			SwingAnim.play(model, if mine then 0 else Config.Swing.WindupTime * 0.75)
		end
	end,
	hit = function(pos)
		burst(pos, Color3.fromRGB(255, 80, 60), 1, 5, 0.25)
		playSound("HammerHit", pos)
	end,
	parryStart = function(pos)
		burst(pos, Color3.fromRGB(90, 180, 255), 3, 7, 0.25, Enum.PartType.Ball)
		playSound("ParryRaise", pos)
	end,
	parry = function(pos)
		burst(pos, Color3.fromRGB(120, 210, 255), 2, 14, 0.4)
		floatingText(pos, "PARRY!", Color3.fromRGB(120, 210, 255))
		playSound("Parry", pos)
	end,
	dash = function(pos)
		burst(pos, Color3.fromRGB(235, 235, 235), 2, 4, 0.2)
		playSound("Dash", pos)
	end,
	burn = function(pos, extra)
		burst(pos, Color3.fromRGB(255, 150, 40), 2, 6, 0.3)
		playSound("Burn", pos)
		local model = if typeof(extra) == "table" then extra.model else nil
		local duration = if typeof(extra) == "table" and typeof(extra.duration) == "number" then extra.duration else 1.2
		if typeof(model) ~= "Instance" or not model:IsA("Model") then
			return
		end
		local r = model:FindFirstChild("HumanoidRootPart")
		if not r or not r:IsA("BasePart") then
			return
		end
		local fire = Instance.new("Fire")
		fire.Name = "BurnFx"
		fire.Heat = 12
		fire.Size = 7
		fire.Color = Color3.fromRGB(255, 170, 40)
		fire.SecondaryColor = Color3.fromRGB(255, 70, 20)
		fire.Parent = r
		-- Destroy is safe if the model (and these with it) is already gone.
		Debris:AddItem(fire, duration)
	end,
	pickup = function(pos, color)
		burst(pos, if typeof(color) == "Color3" then color else Color3.new(1, 1, 1), 2, 6, 0.3)
	end,
	drop = function(pos)
		burst(pos, Color3.fromRGB(255, 200, 60), 2, 8, 0.3)
		floatingText(pos, "FUMBLE!", Color3.fromRGB(255, 200, 60))
	end,
	explode = function(pos, radius)
		local r = if typeof(radius) == "number" then radius else 12
		burst(pos, Color3.fromRGB(255, 140, 30), 4, r * 2.2, 0.6)
		burst(pos, Color3.fromRGB(255, 240, 150), 2, r * 1.2, 0.35)
		floatingText(pos, "BOOM!", Color3.fromRGB(255, 140, 30))
		playSound("Explosion", pos)
	end,
	goal = function(pos, color)
		local c = if typeof(color) == "Color3" then color else Color3.fromRGB(255, 215, 0)
		burst(pos, c, 4, 30, 0.8)
		burst(pos, Color3.fromRGB(255, 215, 0), 2, 16, 0.5)
		floatingText(pos, "GOAL!", Color3.fromRGB(255, 215, 0))
		playSound("Goal", pos)
	end,
	respawn = function(pos)
		burst(pos, Color3.fromRGB(255, 255, 255), 6, 1, 0.4)
	end,
}

----------------------------------------------------------------------------
-- Bomb fuse billboard + blink (client-side only, from Bomb_State timings)

local bombGui: BillboardGui? = nil
local bombLabel: TextLabel? = nil

local function getBombPart(): BasePart?
	return Workspace:FindFirstChild("Bomb") :: BasePart?
end

local function ensureBombGui(bomb: BasePart)
	if bombGui and bombGui.Adornee == bomb and bombGui.Parent then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "FuseGui"
	gui.Size = UDim2.fromOffset(90, 40)
	gui.StudsOffset = Vector3.new(0, 2.6, 0)
	gui.AlwaysOnTop = true -- doubles as an "where is the bomb" indicator through walls
	gui.Adornee = bomb
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0
	label.Parent = gui
	gui.Parent = folder
	bombGui, bombLabel = gui, label
end

local function fuseLeft(): number?
	local b = State.bomb
	if not b then
		return nil
	end
	if b.state == "Carried" and b.fuseEndsAt then
		return math.max(0, b.fuseEndsAt - Workspace:GetServerTimeNow())
	end
	return b.fuseRemaining
end

local function updateBomb()
	local bomb = getBombPart()
	if not bomb then
		return
	end
	ensureBombGui(bomb)
	local b = State.bomb
	local left = fuseLeft()
	local visible = b ~= nil and (b.state == "Carried" or b.state == "Loose" or b.state == "AtCentre") and bomb.Transparency < 1
	local gui, label = bombGui :: BillboardGui, bombLabel :: TextLabel
	gui.Enabled = visible
	if not visible or not left then
		return
	end
	label.Text = ("%.1f"):format(left)
	local danger = left < 4
	label.TextColor3 = if danger then Color3.fromRGB(255, 80, 60) else Color3.new(1, 1, 1)
	-- Blink faster as the fuse runs out (local colour change only).
	local rate = if b and b.state == "Carried" then (if danger then 8 else 3) else 1
	local on = math.floor(os.clock() * rate) % 2 == 0
	bomb.Color = if on and b and b.state == "Carried" then Color3.fromRGB(200, 40, 30) else Color3.fromRGB(25, 25, 25)
end

function Fx.start()
	task.spawn(function()
		local list = {}
		for _, s in soundTemplates do
			table.insert(list, s)
		end
		ContentProvider:PreloadAsync(list) -- so the first hit/parry/dash isn't silent
	end)
	Net.unreliable("Fx_Play").OnClientEvent:Connect(function(kind: string, position: Vector3, extra: any)
		local h = handlers[kind]
		if h and typeof(position) == "Vector3" then
			h(position, extra)
		end
	end)
	RunService.RenderStepped:Connect(updateBomb)

	-- Kick-off whistle at "GO!" (the countdown ending, not play resuming after a goal), and the
	-- final whistle the moment a match ends (goals, time or forfeit all go to Results).
	local lastState: string? = nil
	State.changed.Event:Connect(function(kind: string)
		if kind ~= "match" or not State.match then
			return
		end
		local state = State.match.state
		if state == "Live" and lastState == "Countdown" then
			playSound("MatchStart", Vector3.zero)
		elseif state == "Results" and lastState ~= "Results" then
			playSound("MatchEnd", Vector3.zero)
		end
		lastState = state
	end)
end

return Fx
