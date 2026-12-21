--!strict
-- Grey-box visual effects: simple neon shapes that pop and fade. Replace with real VFX later.
-- Also drives the bomb's fuse billboard and blinking.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local effects = Instance.new("SoundGroup")
effects.Name = "BombRushEffects"
effects.Volume = 1
effects.Parent = SoundService
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Players = game:GetService("Players")
local ContentProvider = game:GetService("ContentProvider")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local PressRules = require(Shared.Rules.PressRules)
local SoundRules = require(Shared.Rules.SoundRules)
local Palette = Config.Palette
local CameraController = require(script.Parent.CameraController)
local CombatCues = require(script.Parent.CombatCues)
local SkidPose = require(script.Parent.SkidPose)
local SkidClient = require(script.Parent.SkidClient)
local State = require(script.Parent.State)
local ViewModel = require(script.Parent.ViewModel)
local CarryView = require(script.Parent.CarryView)
local BombVisuals = require(script.Parent.BombVisuals)
local HammerFx = require(script.Parent.HammerFx)
local SwingAnim = require(script.Parent.SwingAnim)
local KickPose = require(script.Parent.KickPose)

type SoundDef = {
	id: string,
	volume: number,
	speed: number,
	pitchJitter: number,
	volumeJitter: number?,
	maxDuration: number,
	hearDistance: number?,
	everywhere: boolean?,
}

-- One template Sound per effect, cloned each time it plays.
local soundTemplates: { [string]: Sound } = {}
for name, def in Config.Sounds :: { [string]: SoundDef } do
	local s = Instance.new("Sound")
	s.SoundGroup = effects
	s.Name = name
	s.SoundId = def.id
	s.Volume = def.volume
	s.RollOffMinDistance = 10
	s.RollOffMaxDistance = def.hearDistance or 120
	soundTemplates[name] = s
end

-- Pale cyan-white so the guard cue never reads as a team colour.
local GUARD_COLOR = Color3.fromRGB(205, 240, 255)

local Fx = {}

local folder = Instance.new("Folder")
folder.Name = "ClientFx"
folder.Parent = Workspace

-- Flat sounds (yours and match-wide) play from a few ready copies made at start and reused. A
-- freshly made Sound starts anywhere from 15 to 300 ms late, which made skids and fuse ticks lag
-- or stutter; one that has existed for a moment starts within a frame or two.
local POOL_SIZE = 3
local pool: { [string]: { Sound } } = {}
local poolNext: { [string]: number } = {}
local playId: { [Sound]: number } = {} -- bumps on every play, so an old play's fade can't touch a newer one
local fading: { [Sound]: Tween } = {}
local poolFolder = Instance.new("Folder")
poolFolder.Name = "SoundPool"
poolFolder.Parent = folder -- not in a part: plays non-positionally
for name, template in soundTemplates do
	local copies = {}
	for i = 1, POOL_SIZE do
		local s = template:Clone()
		s.Name = name
		s.Parent = poolFolder
		copies[i] = s
	end
	pool[name], poolNext[name] = copies, 1
end

-- A ready copy of `name`: an idle one if there is one, else the next in turn.
local function pooledSound(name: string): Sound?
	local copies = pool[name]
	if not copies then
		return nil
	end
	for _, s in copies do
		if not s.IsPlaying then
			return s
		end
	end
	local i = poolNext[name]
	poolNext[name] = i % #copies + 1
	return copies[i]
end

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
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = color
	t.TextStrokeTransparency = 0
	t.Text = text
	t.Parent = gui
	TweenService:Create(anchor, TweenInfo.new(0.8), { CFrame = anchor.CFrame + Vector3.new(0, 3, 0) }):Play()
	TweenService:Create(t, TweenInfo.new(0.8), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(anchor, 0.85)
end

local function swingArc(position: Vector3, dir: Vector3, range: number)
	local p = Instance.new("WedgePart")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Material = Enum.Material.Neon
	p.Color = Palette.WarmWhite
	p.Transparency = 0.85 -- faint reach hint; the hammer animation and trail carry the swing now
	p.Size = Vector3.new(0.2, 2.5, range * 0.75) -- scales with the attack's reach
	p.CFrame = CFrame.lookAt(position, position + dir) * CFrame.Angles(0, 0, math.rad(90))
	p.Parent = folder
	TweenService:Create(p, TweenInfo.new(0.15), { Transparency = 1 }):Play()
	Debris:AddItem(p, 0.2)
end

-- Play Config.Sounds[name]: from `position` in 3D, or at full volume for everyone if the sound is
-- marked `everywhere`. Slightly random pitch and volume, never close to the previous play's, so
-- repeats never sound identical; faded out and stopped after its maxDuration.
local lastPitch: { [string]: number } = {}
local lastVolume: { [string]: number } = {}
local quietUntil = 0
local tickSequence = 0
local function stopOrbitTicks()
	tickSequence += 1
	for _, sound in pool[Config.HammerSkins.HitSounds.binary] or {} do
		if sound.IsPlaying then
			sound:Stop()
		end
	end
end

local function playSound(name: string, position: Vector3, speedMul: number?, volumeMul: number?, flat: boolean?, startAt: number?): Sound?
	local template = soundTemplates[name]
	local def = (Config.Sounds :: any)[name] :: SoundDef?
	if not template or not def then
		return nil
	end
	if name == "Parry" or name == "ParryRaise" or name == "ParryMiss" or name == "FuseTick" then
		stopOrbitTicks()
		quietUntil = os.clock() + Config.HammerSkins.Fx.binary.Ticks.Duck
	end
	local gap = Config.SoundVariation.MinGap
	local pitch = SoundRules.pickOffset(math.random(), lastPitch[name], gap)
	local volume = SoundRules.pickOffset(math.random(), lastVolume[name], gap)
	lastPitch[name], lastVolume[name] = pitch, volume
	local speed = def.speed * (speedMul or 1) * (1 + pitch * def.pitchJitter)
	local vol = def.volume * (volumeMul or 1) * (1 + volume * (def.volumeJitter or 0))
	-- Short effects cut off crisply; long ones (crowds) fade out gently. maxDuration is at the
	-- sound's own speed, so a slowed play (lower pitch) gets proportionally longer.
	local duration = def.maxDuration * def.speed / math.max(speed, 0.05)
	local fade = math.min(duration / 3, if duration >= 2 then 0.8 else 0.15)

	if def.everywhere or flat then
		local s = pooledSound(name)
		if not s then
			return nil
		end
		local id = (playId[s] or 0) + 1
		playId[s] = id
		local old = fading[s]
		if old then
			old:Cancel()
			fading[s] = nil
		end
		s:Stop()
		s.PlaybackSpeed, s.Volume = speed, vol
		s.TimePosition = startAt or 0 -- seconds into the file
		s:Play()
		task.delay(duration - fade, function()
			if playId[s] == id and s.IsPlaying then
				local t = TweenService:Create(s, TweenInfo.new(fade), { Volume = 0 })
				fading[s] = t
				t:Play()
				task.delay(fade, function()
					if playId[s] == id then
						s:Stop()
					end
				end)
			end
		end)
		return s
	end

	local anchor: Instance
	do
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
	s.PlaybackSpeed, s.Volume = speed, vol
	s.Parent = anchor
	anchor.Parent = folder
	s.TimePosition = startAt or 0 -- seconds into the file
	s:Play()
	task.delay(duration - fade, function()
		if s.Parent then
			TweenService:Create(s, TweenInfo.new(fade), { Volume = 0 }):Play()
		end
	end)
	Debris:AddItem(anchor, duration + 0.05)
	return s
end

-- You hear your own actions (and what's done to you), not everyone else's; only match-wide events
-- (goals, whistles, explosions, streaks) sound for all. Plays the sound if any of `models` is you.
local function isMe(model: any): boolean
	return model ~= nil and model == Players.LocalPlayer.Character
end
-- Yours play flat (not from a spot in the world), so they sound just like the source file.
local function playMine(models: { any }, name: string, position: Vector3, speedMul: number?, volumeMul: number?)
	for _, model in models do
		if isMe(model) then
			playSound(name, position, speedMul, volumeMul, true)
			return
		end
	end
end

-- An Exclusive hammer's own cues (Config.HammerSkins.ExclusiveSounds), or nil.
local function exclusiveCues(hammer: Instance?): any
	local id = if hammer then hammer:GetAttribute("BR_HammerSkin") else nil
	return if typeof(id) == "string" then (Config.HammerSkins.ExclusiveSounds :: any)[id] else nil
end

-- Other players' own body sounds (Roblox's footsteps, jumps, landings) go in a silent group.
local function muteOtherCharacters()
	local silent = Instance.new("SoundGroup")
	silent.Name = "OtherCharacters"
	silent.Volume = 0
	silent.Parent = SoundService
	local function muteCharacter(character: Model)
		local function mute(d: Instance)
			if d:IsA("Sound") then
				d.SoundGroup = silent
			elseif d:IsA("AudioPlayer") then -- Roblox's newer character sounds; they may set their own volume
				d.Volume = 0
				d:GetPropertyChangedSignal("Volume"):Connect(function()
					if d.Volume ~= 0 then
						d.Volume = 0
					end
				end)
			end
		end
		character.DescendantAdded:Connect(mute)
		for _, d in character:GetDescendants() do
			mute(d)
		end
	end
	local function watch(player: Player)
		if player == Players.LocalPlayer then
			return
		end
		player.CharacterAdded:Connect(muteCharacter)
		if player.Character then
			muteCharacter(player.Character)
		end
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

-- Effect states per model, drawn with ONE shared Highlight per model (Roblox renders only ~31
-- Highlights at once). Highest-priority active state wins: telegraph > stun > miss > guard.
type StateRec = { startedAt: number, endsAt: number, extra: Instance?, spin: TextLabel? }
type Entry = { highlight: Highlight, active: { [string]: StateRec } }
local entries: { [Model]: Entry } = {}
local PRIORITY = { "telegraph", "stun", "miss", "guard" }

local function destroyEntry(model: Model)
	local e = entries[model]
	if not e then
		return
	end
	entries[model] = nil
	for _, rec in e.active do
		if rec.extra then
			rec.extra:Destroy()
		end
	end
	e.highlight:Destroy()
end

local function stopState(kind: string, model: Model)
	local e = entries[model]
	local rec = e and e.active[kind]
	if not e or not rec then
		return
	end
	e.active[kind] = nil
	if rec.extra then
		rec.extra:Destroy()
	end
	if next(e.active) == nil then
		destroyEntry(model)
	end
end

local function startState(kind: string, model: Model, duration: number): StateRec
	stopState(kind, model)
	local e = entries[model]
	if not e then
		local h = Instance.new("Highlight")
		h.Name = "FxHighlight"
		h.OutlineColor = Palette.WarmWhite
		h.Parent = model
		e = { highlight = h, active = {} }
		entries[model] = e
	end
	local rec: StateRec = { startedAt = os.clock(), endsAt = os.clock() + duration, extra = nil, spin = nil }
	local entry = e :: Entry
	entry.active[kind] = rec
	return rec
end

local function stopAllStates(model: Model)
	destroyEntry(model)
end

-- Wind-up telegraph: the swinger gets a steady red outline and a red fill that deepens across
-- `duration` (no strobe), so defenders can read the strike and parry or dash. Silent: you only
-- hear your own swing.
local function telegraph(model: Model, duration: number)
	startState("telegraph", model, duration)
end

-- Your own swing's whoosh, on the press (Input); the server's echo only plays it if that didn't.
-- Fitted to the wind-up: natural speed for a swing (0.35 s), deeper and slower for a slam (0.6 s).
local ownSwingAt = -math.huge
local ownSwingSound: Sound? = nil
-- A UI sound (not placed in the world): progression pops, level-ups, the shop.
function Fx.ui(name: string, speedMul: number?)
	playSound(name, Vector3.zero, speedMul, nil, true)
end

function Fx.ownSwing(slam: boolean)
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local windup = if slam then Config.Combat.SlamWindup else Config.Combat.SwingWindup
	ownSwingAt = os.clock()
	ViewModel.swing(slam)
	local cues = exclusiveCues(character and character:FindFirstChild("Hammer"))
	local whoosh = if cues then cues.Swing else "SwingWindup"
	ownSwingSound = playSound(whoosh, root.Position, math.clamp(0.35 / windup, 0.8, 1.3), nil, true)
end

-- Your own Bomb Bash, on the press (Input): the first-person shove.
function Fx.ownBash()
	CarryView.shove()
end

local function orbitTicks(hammer: Instance, name: string, pos: Vector3)
	stopOrbitTicks()
	local sequence = tickSequence
	local ticks = Config.HammerSkins.Fx.binary.Ticks
	local owner = hammer.Parent
	local character = Players.LocalPlayer.Character
	local first = CameraController.isFirstPersonActive()
	local function valid()
		return sequence == tickSequence and os.clock() >= quietUntil and character == Players.LocalPlayer.Character
			and first == CameraController.isFirstPersonActive() and owner and owner:IsDescendantOf(Workspace)
			and hammer.Parent == owner and HammerFx.skin(hammer) == "binary"
	end
	task.delay(ticks.Delay, function()
		if valid() then
			local tickSound = playSound(name, pos, nil, nil, true)
			task.delay(ticks.Gap, function()
				if valid() then
					if tickSound then
						tickSound:Stop()
					end
					playSound(name, pos, ticks.Pitch, nil, true)
				end
			end)
		end
	end)
end

-- Your own parry raise, on the press (Input); the server's echo only plays it if that didn't.
local ownParryAt = -math.huge
function Fx.ownParry()
	ownParryAt = os.clock()
	playSound("ParryRaise", Vector3.zero, nil, nil, true)
end

local function stopTint(kind: string, model: Model)
	stopState(kind, model)
end

-- Guard / stun / parry-miss status (the colour is chosen per kind in the update loop).
local function startTint(kind: string, model: Model, _color: Color3, duration: number, _pulse: boolean, stars: boolean): StateRec
	local rec = startState(kind, model, duration)
	local head = model:FindFirstChild("Head")
	if stars and head and head:IsA("BasePart") then
		local gui = Instance.new("BillboardGui")
		gui.Name = "StunStars"
		gui.Size = UDim2.fromOffset(90, 40)
		gui.StudsOffset = Vector3.new(0, 2.2, 0)
		gui.AlwaysOnTop = true
		gui.Adornee = head
		local l = Instance.new("TextLabel")
		l.Size = UDim2.fromScale(1, 1)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.FredokaOne
		l.TextScaled = true
		l.Text = "* * *"
		l.TextColor3 = Palette.CoreGold
		l.TextStrokeTransparency = 0.3
		l.Parent = gui
		gui.Parent = head
		rec.extra, rec.spin = gui, l
	end
	return rec
end

-- Small "OPEN" tag over a swinger whose parry missed, so opponents see the opening.
local function openTag(model: Model): Instance?
	local head = model:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return nil
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "OpenTag"
	gui.Size = UDim2.fromOffset(64, 24)
	gui.StudsOffset = Vector3.new(0, 2.4, 0)
	gui.AlwaysOnTop = true
	gui.Adornee = head
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromScale(1, 1)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.GothamBlack
	l.TextScaled = true
	l.Text = "OPEN"
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextStrokeColor3 = Palette.Gunmetal
	l.TextStrokeTransparency = 0.1
	l.Parent = gui
	gui.Parent = head
	return gui
end

-- Teammates (when we can tell) don't need the tag.
local function isFriendly(model: Model): boolean
	local p = Players:GetPlayerFromCharacter(model)
	local m = State.match
	local mine = State.mySide()
	if not p or not m or not m.sidesByPlayer or not mine then
		return false
	end
	return m.sidesByPlayer[tostring(p.UserId)] == mine
end

-- Brief white flash over the screen plus a small camera nudge, for your own successful parry.
local flashGui: ScreenGui? = nil
local flashFrame: Frame? = nil
-- The full-screen flash frame (created on first use).
local function ensureFlash(): Frame?
	local pg = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return nil
	end
	if not flashGui or not flashGui.Parent then
		local g = Instance.new("ScreenGui")
		g.Name = "ParryFlash"
		g.ResetOnSpawn = false
		g.IgnoreGuiInset = false
		g.DisplayOrder = 50
		local f = Instance.new("Frame")
		f.Size = UDim2.fromScale(1, 1)
		f.BackgroundColor3 = Palette.CoreGold:Lerp(Palette.WarmWhite, 0.6)
		f.BackgroundTransparency = 1
		f.BorderSizePixel = 0
		f.Parent = g
		g.Parent = pg
		flashGui, flashFrame = g, f
	end
	return flashFrame
end

-- Tint the whole screen `color`, fading out from `transparency` over `duration` seconds.
-- Confetti in `color` and gold, thrown up from `pos` (goals, the winners at the end).
function Fx.confetti(pos: Vector3, color: Color3, count: number)
	for i = 1, count do
		local piece = Instance.new("Part")
		piece.Anchored = false
		piece.CanCollide = false
		piece.CanQuery = false
		piece.CanTouch = false
		piece.Massless = true
		piece.Size = Vector3.new(0.5, 0.08, 0.35)
		piece.Material = Enum.Material.Neon
		piece.Color = if i % 3 == 0 then Palette.CoreGold else color
		piece.CFrame = CFrame.new(pos + Vector3.new(0, 2, 0)) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		piece.AssemblyLinearVelocity = Vector3.new((math.random() - 0.5) * 50, 35 + math.random() * 30, (math.random() - 0.5) * 50)
		piece.AssemblyAngularVelocity = Vector3.new(math.random() * 20, math.random() * 20, math.random() * 20)
		piece.Parent = folder
		Debris:AddItem(piece, 2.5)
	end
end

-- Broadcast GOAL! sweep: slanted bars in the scorer's colour race across the screen behind a big
-- GOAL! that pops in and fades. One ScreenGui, rebuilt per goal.
local sweepGui: ScreenGui? = nil
local function goalSweep(color: Color3)
	local pg = Players.LocalPlayer:FindFirstChild("PlayerGui")
	if not pg then
		return
	end
	if sweepGui then
		sweepGui:Destroy()
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "BR_GoalSweep"
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 4
	gui.ResetOnSpawn = false
	gui.Parent = pg
	sweepGui = gui
	State.goalSweepUntil = os.clock() + 1.4
	for i = 1, 3 do
		local bar = Instance.new("Frame")
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Size = UDim2.new(0.18, 0, 2.2, 0)
		bar.Rotation = 22
		bar.BorderSizePixel = 0
		bar.BackgroundColor3 = if i == 2 then Palette.CoreGold else color
		bar.BackgroundTransparency = 0.25 + i * 0.1
		bar.Position = UDim2.fromScale(-0.3 - i * 0.12, 0.5)
		bar.Parent = gui
		TweenService:Create(bar, TweenInfo.new(0.55 + i * 0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.fromScale(1.4 + i * 0.1, 0.5),
			BackgroundTransparency = 1,
		}):Play()
	end
	local word = Instance.new("TextLabel")
	word.AnchorPoint = Vector2.new(0.5, 0.5)
	word.Position = UDim2.fromScale(0.5, 0.38)
	word.Size = UDim2.fromScale(0.5, 0.2)
	word.BackgroundTransparency = 1
	word.Font = Enum.Font.FredokaOne
	word.Text = "GOAL!"
	word.TextScaled = true
	word.TextColor3 = Palette.CoreGold
	word.Parent = gui
	local wordStroke = Instance.new("UIStroke")
	wordStroke.Color = color:Lerp(Palette.Gunmetal, 0.4)
	wordStroke.Thickness = 4
	wordStroke.Parent = word
	local scale = Instance.new("UIScale")
	scale.Scale = 0.4
	scale.Parent = word
	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(1.1, function()
		if gui.Parent then
			TweenService:Create(word, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
			TweenService:Create(wordStroke, TweenInfo.new(0.4), { Transparency = 1 }):Play()
		end
	end)
	Debris:AddItem(gui, 1.8)
end

local function screenFlash(color: Color3, transparency: number, duration: number)
	local f = ensureFlash()
	if f then
		f.BackgroundColor3 = color
		f.BackgroundTransparency = transparency
		TweenService:Create(f, TweenInfo.new(duration), { BackgroundTransparency = 1 }):Play()
	end
end

-- A slam's landing warning: a red disc on the floor that fills in over the wind-up, then goes.
-- One per attacker, removed early if the slam is cancelled.
local slamDiscs: { [Model]: Folder } = {}
local function clearSlamWarning(model: Model)
	local disc = slamDiscs[model]
	if disc then
		slamDiscs[model] = nil
		disc:Destroy()
	end
end
local function slamWarning(model: Model, landing: Vector3, floorY: number, radius: number, duration: number, presses: boolean?)
	clearSlamWarning(model)
	local disc = Instance.new("Folder")
	disc.Name = "SlamWarning"
	local function piece(size: Vector3, frame: CFrame, shape: Enum.PartType)
		local tile = Instance.new("Part")
		tile.Shape, tile.Size, tile.CFrame = shape, size, frame
		tile.Anchored, tile.CanCollide, tile.CanQuery, tile.CanTouch, tile.CastShadow = true, false, false, false, false
		tile.Material, tile.Color, tile.Transparency = Enum.Material.Neon, Palette.DangerRed, 0.85
		tile.Parent = disc
		TweenService:Create(tile, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 0.45 }):Play()
	end
	if presses then
		local origin = Config.Halls.Presses.origin
		for _, band in PressRules.bands(Config.Presses, landing - origin, radius, Config.Presses.WarningStep) do
			local frame = CFrame.new(origin + Vector3.new(band.x, band.y + 0.08, band.z))
			piece(Vector3.new(band.length, 0.06, band.width), frame * CFrame.Angles(0, 0, band.angle), Enum.PartType.Block)
		end
	else
		piece(Vector3.new(0.1, radius * 2, radius * 2),
			CFrame.new(landing.X, floorY + 0.05, landing.Z) * CFrame.Angles(0, 0, math.rad(90)), Enum.PartType.Cylinder)
	end
	disc.Parent = folder
	slamDiscs[model] = disc
	task.delay(duration + 0.05, function()
		if slamDiscs[model] == disc then
			clearSlamWarning(model)
		end
	end)
end

-- Wall kick, seen by everyone: a ring flat on the wall where the foot pushed off, a puff, a hollow
-- metal thunk and a whoosh (heard only by the kicker), a short streak behind the body and the kick-off pose. Gold for the
-- carrier. Our own plays on the press (WallKick); the server's echo of it is skipped.
local localKickAt: { [Model]: number } = {}
function Fx.wallKick(contact: Vector3, normal: Vector3, model: Model?, carrier: boolean?)
	local color = if carrier then Palette.CoreGold else Palette.WarmWhite
	local at = contact + normal * 0.08
	local disc = Instance.new("Part")
	disc.Name = "WallKickRing"
	disc.Shape = Enum.PartType.Cylinder
	disc.Anchored = true
	disc.CanCollide = false
	disc.CanQuery = false
	disc.CanTouch = false
	disc.Material = Enum.Material.Neon
	disc.Color = color
	disc.Transparency = 0.15
	disc.Size = Vector3.new(0.15, 1.5, 1.5)
	-- lookAt points -Z along the normal; the cylinder's axis is X, so turn it onto Z.
	disc.CFrame = CFrame.lookAt(at, at + normal) * CFrame.Angles(0, math.rad(90), 0)
	disc.Parent = folder
	TweenService:Create(disc, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.15, 7, 7),
		Transparency = 1,
	}):Play()
	Debris:AddItem(disc, 0.35)
	burst(contact + normal * 0.6, color, 1, 3.5, 0.22)
	playMine({ model }, "WallKick", contact)
	playMine({ model }, "Dash", contact, 1.25, 0.45)
	local root = model and model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if model and root then
		if model == Players.LocalPlayer.Character then
			localKickAt[model] = os.clock()
		end
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, 1.2, 0)
		a0.Parent = root
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, -1.6, 0)
		a1.Parent = root
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = a0, a1
		trail.Color = ColorSequence.new(color)
		trail.Transparency = NumberSequence.new(0.35, 1)
		trail.Lifetime = 0.22
		trail.LightEmission = 0.6
		trail.FaceCamera = true
		trail.Parent = root
		for _, i in { a0, a1, trail } do
			Debris:AddItem(i, Config.WallKick.PoseTime)
		end
		KickPose.play(model)
	end
end

local function selfParryFeel()
	screenFlash(Palette.CoreGold:Lerp(Palette.WarmWhite, 0.6), 0.6, 0.25)
	CameraController.kick(Vector3.new(0, -0.5, 0.6), 0.2)
end

-- Photo finish: a brief desaturated "freeze-frame" look (Lighting ColorCorrection, eased out).
local photoCC: ColorCorrectionEffect? = nil
local function photoFinishLook()
	local J = Config.Juice
	if not photoCC or not photoCC.Parent then
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "BR_PhotoFinish"
		cc.Parent = game:GetService("Lighting")
		photoCC = cc
	end
	local cc = photoCC :: ColorCorrectionEffect
	cc.Saturation = J.PhotoFinishSaturation
	cc.Contrast = 0.15
	TweenService:Create(cc, TweenInfo.new(J.PhotoFinishTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Saturation = 0,
		Contrast = 0,
	}):Play()
	CameraController.setFovPush(J.PhotoFinishFov)
	task.delay(J.PhotoFinishTime * 0.6, function()
		CameraController.setFovPush(0)
	end)
end

local function ring(position: Vector3, color: Color3, toSize: number, duration: number)
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Cylinder
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = 0.1
	p.Size = Vector3.new(0.3, 2, 2)
	p.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90))
	p.Parent = folder
	TweenService:Create(p, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.3, toSize, toSize),
		Transparency = 1,
	}):Play()
	Debris:AddItem(p, duration + 0.05)
end

-- The basics, for client/AbilityFx.
Fx.kit = {
	burst = burst, ring = ring, floatingText = floatingText, playSound = playSound, playMine = playMine, isMe = isMe, startTint = startTint,
}

RunService.RenderStepped:Connect(function()
	local now = os.clock()
	for model, e in entries do
		if not model.Parent then
			destroyEntry(model)
			continue
		end
		for kind, rec in e.active do
			if now >= rec.endsAt then
				stopState(kind, model)
			elseif rec.spin then
				rec.spin.Rotation = (now * 360) % 360
			end
		end
		if entries[model] ~= e then
			continue
		end
		local top: string? = nil
		for _, kind in PRIORITY do
			if e.active[kind] then
				top = kind
				break
			end
		end
		local h = e.highlight
		h.OutlineColor = Palette.WarmWhite
		h.DepthMode = if top == "telegraph" or top == "miss" then Enum.HighlightDepthMode.AlwaysOnTop else Enum.HighlightDepthMode.Occluded
		if top == "telegraph" then
			local rec = e.active.telegraph
			local k = math.clamp((now - rec.startedAt) / math.max(rec.endsAt - rec.startedAt, 1e-3), 0, 1)
			h.OutlineColor = Palette.DangerRed
			h.FillColor = Palette.DangerRed
			h.FillTransparency = 0.85 - 0.5 * k -- deepens as the strike nears
			h.OutlineTransparency = 0
		elseif top == "stun" then
			h.FillColor = Palette.CoreGold
			h.FillTransparency = 0.7 - 0.4 * (0.5 + 0.5 * math.sin(now * 30))
			h.OutlineTransparency = 0.1
		elseif top == "miss" then
			-- Pure white outline, no fill: not red, gold, cyan or a team colour.
			h.OutlineColor = Color3.new(1, 1, 1)
			h.FillTransparency = 1
			h.OutlineTransparency = 0
		elseif top == "guard" then
			h.FillColor = GUARD_COLOR
			h.FillTransparency = 0.7 - 0.4 * (0.5 + 0.5 * math.sin(now * 30))
			h.OutlineTransparency = 0.1
		end
	end
end)

-- Skid sparks: one emitter per skidding model, parented to its root so it's gone with the model.
local skidSparks: { [Model]: Attachment } = {}

local function stopSkidSparks(model: Model)
	local a = skidSparks[model]
	if a then
		skidSparks[model] = nil
		a:Destroy()
	end
end

local function startSkidSparks(model: Model, _pos: Vector3)
	stopSkidSparks(model)
	local r = model:FindFirstChild("HumanoidRootPart")
	if not r or not r:IsA("BasePart") then
		return
	end
	local a = Instance.new("Attachment")
	a.Name = "SkidSparksAttachment"
	a.Position = Vector3.new(0, -2.6, 0.4) -- around the feet, just behind
	local e = Instance.new("ParticleEmitter")
	e.Name = "SkidSparks"
	e.Color = ColorSequence.new(Palette.WarmWhite, Palette.CoreGold)
	e.LightEmission = 1
	e.Size = NumberSequence.new(0.35, 0)
	e.Transparency = NumberSequence.new(0, 1)
	e.Lifetime = NumberRange.new(0.2, 0.45)
	e.Rate = 70
	e.Speed = NumberRange.new(8, 16)
	e.SpreadAngle = Vector2.new(35, 35)
	e.EmissionDirection = Enum.NormalId.Back
	e.Acceleration = Vector3.new(0, -35, 0)
	e.Parent = a
	a.Parent = r
	skidSparks[model] = a
	-- Forget it when it's gone (the cap below, or the model going away), unless a newer one replaced it.
	a.Destroying:Connect(function()
		if skidSparks[model] == a then
			skidSparks[model] = nil
		end
	end)
	-- Cap in case the stop cue is lost.
	Debris:AddItem(a, Config.Skid.MaxDuration + Config.Skid.ServerGrace + 0.5)
end

local handlers: { [string]: (Vector3, any) -> () } = {
	wallKick = function(pos, extra)
		if typeof(extra) ~= "table" or typeof(extra.normal) ~= "Vector3" then
			return
		end
		local model = if typeof(extra.model) == "Instance" and extra.model:IsA("Model") then extra.model else nil
		local mineAt = model and localKickAt[model]
		if mineAt and os.clock() - mineAt < 0.6 then
			return -- our own, already shown on the press
		end
		Fx.wallKick(pos, extra.normal, model, extra.carrier == true)
	end,
	-- The server cancelled a wind-up (attacker stunned, killed, grabbed the bomb, or play stopped).
	swingCancel = function(_, extra)
		local model = if typeof(extra) == "table" then extra.model else nil
		if typeof(model) == "Instance" and model:IsA("Model") then
			stopState("telegraph", model)
			CombatCues.clearMarker(model)
			SwingAnim.stopBash(model)
			SwingAnim.cancel(model)
			clearSlamWarning(model)
			if isMe(model) then
				stopOrbitTicks()
				ViewModel.cancel()
				if ownSwingSound then
					ownSwingSound:Stop()
					ownSwingSound = nil
				end
			end
		end
	end,
	swing = function(pos, extra)
		local dir = if typeof(extra) == "table" then extra.dir else nil
		local model = if typeof(extra) == "table" then extra.model else nil
		local lunge = if typeof(extra) == "table" and typeof(extra.lunge) == "number" then extra.lunge else 0
		local kind = if typeof(extra) == "table" then extra.kind else nil
		if typeof(dir) == "Vector3" and kind ~= "slam" then -- a slam shows its landing circle instead
			swingArc(pos + dir * lunge, dir, if kind == "bash" then Config.Bash.Range else Config.Combat.SwingRange)
		end
		if typeof(model) == "Instance" and model:IsA("Model") then
			local mine = model == Players.LocalPlayer.Character
			if mine and typeof(dir) == "Vector3" then
				-- Face the server's locked aim for the rest of the wind-up, whatever the camera does.
				local windupLeft = if typeof(extra.windup) == "number" then extra.windup else Config.Combat.SwingWindup
				CameraController.holdFacing(dir, windupLeft)
			end
			-- A Bomb Bash is the carrier's shove: no hammer swing, just the telegraph.
			local bash = typeof(extra) == "table" and extra.kind == "bash"
			local slam = typeof(extra) == "table" and extra.kind == "slam"
			if mine and not bash and os.clock() - ownSwingAt > 2 then
				Fx.ownSwing(slam) -- not heard on the press
			elseif mine and not bash then
				-- The server's kind wins (a predicted slam can be a swing); a slam's blast goes where it lands.
				ViewModel.confirm(slam, if typeof(extra.landing) == "Vector3" then extra.landing else nil)
			end
			if slam then
				-- The big overhead slam, and a warning circle where it will land (for everyone).
				if not (mine and SwingAnim.startedRecently(model, 0.5, true)) then
					SwingAnim.play(model, true)
				end
				if typeof(extra.landing) == "Vector3" then
					local radius = if typeof(extra.radius) == "number" then extra.radius else Config.Combat.SlamRadius
					local windupT = if typeof(extra.windup) == "number" then extra.windup else Config.Combat.SlamWindup
					local floorY = if typeof(extra.floorY) == "number" then extra.floorY else extra.landing.Y - 3
					slamWarning(model, extra.landing, floorY, radius, windupT, extra.presses)
				end
			elseif bash then
				-- The shoulder ram (our own already started on the key press, in Input), and its own
				-- whoosh if it's ours, so a bash never sounds like a hammer swing.
				if not (mine and SwingAnim.bashStartedRecently(model, 0.5)) then
					SwingAnim.playBash(model)
				end
				playMine({ model }, "BashWhoosh", pos)
			else
				if mine and SwingAnim.startedRecently(model, 0.5, false) then
					return -- already animated the moment we clicked (Input)
				end
				SwingAnim.play(model)
			end
			local windup = if typeof(extra) == "table" and typeof(extra.windup) == "number" then extra.windup else Config.Combat.SwingWindup
			local mySide = State.mySide()
			local friendly = mySide ~= nil and typeof(extra) == "table" and extra.side == mySide
			if not mine and not friendly then
				local aim = if typeof(dir) == "Vector3" then dir else nil
				-- The off-screen arrow is measured from where a lunging strike lands.
				local landing = if slam and typeof(extra.landing) == "Vector3" then extra.landing
					elseif aim then pos + aim * lunge
					else pos
				telegraph(model, windup)
				if aim then
					local markerRange = if bash then Config.Bash.Range
						elseif slam then (if typeof(extra.radius) == "number" then extra.radius else Config.Combat.SlamRadius)
						else Config.Combat.SwingRange
					CombatCues.attackerMarker(model, landing, aim, windup, markerRange, slam) -- a slam hits all round
				end
			end
		end
	end,
	eliminate = function(pos, extra)
		local model = if typeof(extra) == "table" then extra.model else nil
		if typeof(model) == "Instance" and model:IsA("Model") then
			stopAllStates(model)
			stopSkidSparks(model)
			CombatCues.clearMarker(model)
			clearSlamWarning(model)
			SwingAnim.cancel(model) -- practice can reset a player without killing the humanoid
			if isMe(model) then
				ViewModel.cancel()
			end
		end
		local explosion = typeof(extra) == "table" and extra.cause == "explosion"
		if typeof(extra) == "table" and not explosion and typeof(extra.by) == "string" and typeof(extra.victim) == "string" then
			local me = Players.LocalPlayer
			local victimIsMe = typeof(model) == "Instance" and model == me.Character
			local killerIsMe = if typeof(extra.byUserId) == "number" then extra.byUserId == me.UserId else (extra.by == me.DisplayName or extra.by == me.Name)
			if killerIsMe and not victimIsMe then
				CombatCues.koToast(extra.victim)
			end
		end
		-- Practice-room knockouts stay out of the match kill feed unless you're practising too.
		local practiceKo = typeof(extra) == "table" and extra.practice == true
		if typeof(extra) == "table" and (not practiceKo or State.inPractice()) then
			State.pushKill({
				by = if typeof(extra.by) == "string" then extra.by else nil,
				byColor = if typeof(extra.byColor) == "Color3" then extra.byColor else nil,
				victim = if typeof(extra.victim) == "string" then extra.victim else "Someone",
				victimColor = if typeof(extra.victimColor) == "Color3" then extra.victimColor else nil,
				cause = if explosion then "explosion" else "hammer",
				mine = typeof(model) == "Instance" and model == Players.LocalPlayer.Character,
			})
		end
		burst(pos, Palette.DangerRed, 2, 12, 0.35)
		burst(pos, Palette.WarmWhite, 1, 7, 0.2)
		floatingText(pos, "K.O.!", Palette.DangerRed)
		if typeof(extra) == "table" and extra.cause == "hammer" and practiceKo == State.inPractice() then
			local killer = if typeof(extra.byUserId) == "number" then Players:GetPlayerByUserId(extra.byUserId) else nil
			HammerFx.contact(pos, if killer then killer.Character else nil, true,
				if typeof(model) == "Instance" and model:IsA("Model") then model else nil)
			-- An Exclusive's staged K.O. has its own beats: flat for the killer and the victim, placed for the rest.
			local cues = exclusiveCues(killer and killer.Character and killer.Character:FindFirstChild("Hammer"))
			if cues then
				local flat = killer == Players.LocalPlayer or isMe(model)
				for _, beat in cues.Ko do
					task.delay(beat[1], playSound, beat[2], pos, nil, nil, flat)
				end
			end
			if killer == Players.LocalPlayer and killer.Character and model ~= killer.Character then
				local hammer = killer.Character:FindFirstChild("Hammer")
				if hammer and HammerFx.hasRecovery(HammerFx.skin(hammer)) then
					if CameraController.isFirstPersonActive() then
						ViewModel.reflect()
					else
						HammerFx.reflect(hammer:FindFirstChild("Head", true), Config.Swing.ImpactHold)
					end
				end
			end
		end
		if BombVisuals.wasCarrier(model, 0.5) then
			BombVisuals.carrierBurst(pos) -- the carrier bursts into sparks (the bomb drops)
		end
		if not explosion then
			-- The hammer clang at its own pitch, on top: it was slowed to 0.7x and buried under the
			-- K.O. thud (every hammer hit is a K.O., so this is the only hit sound). Only for the
			-- killer and the victim.
			local me = Players.LocalPlayer
			if isMe(model) or (typeof(extra) == "table" and extra.byUserId == me.UserId) then
				playSound("HammerHit", pos, 1, 1.4, true)
				playSound("KOImpact", pos, 1, 0.75, true)
				local by = if typeof(extra) == "table" and typeof(extra.byUserId) == "number" then Players:GetPlayerByUserId(extra.byUserId) else nil
				local hammer = by and by.Character and by.Character:FindFirstChild("Hammer")
				local skin = HammerFx.skin(hammer)
				local layer = (Config.HammerSkins.HitSounds :: any)[skin]
				if skin == "binary" then
					if hammer and layer and extra.cause == "hammer" and practiceKo == State.inPractice() then
						orbitTicks(hammer, layer, pos)
					end
				elseif layer then
					playSound(layer, pos, nil, nil, true)
				end
			end
		end

		-- Juice: everyone sees a shockwave; the killer, the victim and anyone close feel it.
		if typeof(extra) == "table" and not (extra.practice == true and not State.inPractice()) then
			local J = Config.Juice
			ring(pos, Palette.DangerRed, 22, 0.4)
			ring(pos, Palette.WarmWhite, 14, 0.25)
			local me = Players.LocalPlayer
			local victimIsMe = typeof(model) == "Instance" and model == me.Character
			local killerIsMe = typeof(extra.byUserId) == "number" and extra.byUserId == me.UserId and not victimIsMe
			if victimIsMe then
				CameraController.freeze(J.VictimFreeze)
				CameraController.shake(J.VictimShake[1], J.VictimShake[2])
				screenFlash(Palette.DangerRed, J.VictimFlash, 0.5)
			elseif killerIsMe then
				CameraController.freeze(J.KillerFreeze)
				CameraController.shake(J.KillerShake[1], J.KillerShake[2])
				screenFlash(Palette.WarmWhite, J.KillerFlash, 0.3)
			else
				local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root and (root.Position - pos).Magnitude <= J.NearbyRange then
					CameraController.shake(J.NearbyShake[1], J.NearbyShake[2])
				end
			end
		end
	end,
	whiff = function(pos, extra)
		burst(pos - Vector3.new(0, 2.5, 0), Color3.fromRGB(190, 175, 150), 1.5, 5, 0.35)
		local info = if typeof(extra) == "table" then extra else {}
		if info.kind == "bash" then
			playMine({ info.model }, "Dash", pos, 0.8, 0.35)
		elseif info.kind ~= "slam" then -- a slam has its landing
			playMine({ info.model }, "HammerMiss", pos)
		end
	end,
	parryStart = function(pos, extra)
		burst(pos, GUARD_COLOR, 3, 7, 0.25, Enum.PartType.Ball)
		local model = if typeof(extra) == "table" then extra.model else nil
		if isMe(model) and os.clock() - ownParryAt > 1 then
			Fx.ownParry() -- not heard on the press
		end
		local window = if typeof(extra) == "table" and typeof(extra.window) == "number" then extra.window else Config.Combat.ParryWindow
		if typeof(model) == "Instance" and model:IsA("Model") then
			startTint("guard", model, GUARD_COLOR, window, true, false)
		end
	end,
	parry = function(pos, extra)
		burst(pos, Palette.WarmWhite, 3, 16, 0.3)
		burst(pos, Palette.CoreGold, 2, 22, 0.5)
		ring(pos, Palette.CoreGold, 24, 0.45)
		floatingText(pos, "PARRY!", Palette.CoreGold)
		local info = if typeof(extra) == "table" then extra else {}
		-- Your block, or your swing getting blocked.
		playMine({ info.parrier, info.attacker }, "Parry", pos, 0.9, 1.6)
		local parrier, attacker = info.parrier, info.attacker
		-- The guard tint stays until its window ends: the window keeps blocking after a block, so a
		-- second attacker must still see it (it times out on its own).
		local stun = if typeof(info.stun) == "number" then info.stun else Config.Combat.ParryStun
		if typeof(attacker) == "Instance" and attacker:IsA("Model") then
			startTint("stun", attacker, Palette.CoreGold, stun, true, true)
		end
		if typeof(parrier) == "Instance" and parrier == Players.LocalPlayer.Character then
			selfParryFeel()
		end
	end,
	-- A slam came down: shockwave on the ground, a heavy boom, and the camera shakes for anyone close.
	slamImpact = function(pos, extra)
		local radius = if typeof(extra) == "table" and typeof(extra.radius) == "number" then extra.radius else Config.Combat.SlamRadius
		local floorY = if typeof(extra) == "table" and typeof(extra.floorY) == "number" then extra.floorY else pos.Y - 3
		local floorPos = Vector3.new(pos.X, floorY + 0.5, pos.Z)
		ring(floorPos, Palette.WarmWhite, radius * 2.2, 0.35)
		ring(floorPos, Palette.DangerRed, radius * 2.8, 0.5)
		burst(floorPos, Color3.fromRGB(190, 175, 150), 3, radius * 1.6, 0.45)
		local attacker = if typeof(extra) == "table" then extra.model else nil
		if typeof(attacker) == "Instance" and attacker:IsA("Model") then
			HammerFx.contact(floorPos, attacker, false)
		end
		playMine({ if typeof(extra) == "table" then extra.model else nil }, "SlamImpact", pos)
		local cues = if typeof(attacker) == "Instance" then exclusiveCues(attacker:FindFirstChild("Hammer")) else nil
		if cues then
			playMine({ attacker }, cues.Slam, pos)
		end
		local root = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - pos).Magnitude <= radius * 2.5 then
			CameraController.shake(1.4, 0.35)
		end
	end,
	-- Picked up the bomb mid-window (carriers can't parry): the guard just ends.
	parryCancel = function(_, extra)
		local model = if typeof(extra) == "table" then extra.model else nil
		if typeof(model) == "Instance" and model:IsA("Model") then
			stopTint("guard", model)
		end
	end,
	parryMiss = function(pos, extra)
		burst(pos, Color3.new(1, 1, 1), 2, 6, 0.4)
		local info = if typeof(extra) == "table" then extra else {}
		local model = info.model
		local duration = if typeof(info.duration) == "number" then info.duration else Config.Combat.ParryMissSlow
		local lockout = if typeof(info.lockout) == "number" then info.lockout else Config.Combat.ParryMissLockout
		if State.inPractice() or (State.match and State.match.state == "Live") then -- not over the final buzzer
			playMine({ model }, "ParryMiss", pos)
		end
		if typeof(model) == "Instance" and model:IsA("Model") then
			stopTint("guard", model)
			local rec = startTint("miss", model, Color3.new(1, 1, 1), duration, false, false)
			if model == Players.LocalPlayer.Character then
				CombatCues.missVignette(lockout) -- your own screen; no OPEN tag for you
			elseif not (info.side ~= nil and info.side == State.mySide()) and not isFriendly(model) then
				rec.extra = openTag(model)
			end
		end
	end,
	dash = function(pos, extra)
		burst(pos, Palette.WarmWhite, 2, 4, 0.2)
		playMine({ if typeof(extra) == "table" then extra.model else nil }, "Dash", pos)
	end,
	-- Dash-slot abilities (Config.Abilities; server/Combat useAbility).
	-- Blink: a streak to where it lands (blinkStart: a shimmer first, if it has a wind-up).
	blinkStart = function(pos, extra)
		local info = if typeof(extra) == "table" then extra else {}
		burst(pos, Palette.Violet, 1, 5, info.windup or 0.15)
		playSound("Dash", pos, 1.35, 0.8)
	end,
	blink = function(pos, extra)
		local info = if typeof(extra) == "table" then extra else {}
		local to = if typeof(info.to) == "Vector3" then info.to else pos
		burst(pos, Palette.Violet, 3, 0.5, 0.25)
		burst(to, Palette.Violet, 0.5, 4, 0.25)
		local len = (to - pos).Magnitude
		if len > 0.5 then
			local p = Instance.new("Part")
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
			p.Material = Enum.Material.Neon
			p.Color = Palette.Violet
			p.Transparency = 0.3
			p.Size = Vector3.new(0.6, 0.6, len)
			p.CFrame = CFrame.lookAt((pos + to) / 2, to)
			p.Parent = folder
			TweenService:Create(p, TweenInfo.new(0.3), { Transparency = 1, Size = Vector3.new(0.05, 0.05, len) }):Play()
			Debris:AddItem(p, 0.35)
		end
		playMine({ info.model }, "Blink", to)
	end,
	-- Grapple: a rope from the hand to the hook for the reel-in.
	grapple = function(pos, extra)
		local info = if typeof(extra) == "table" then extra else {}
		local to = if typeof(info.to) == "Vector3" then info.to else pos
		local model = if typeof(info.model) == "Instance" and info.model:IsA("Model") then info.model else nil
		local duration = if typeof(info.duration) == "number" then math.min(info.duration, 1) else 0.4
		local rope = Instance.new("Part")
		rope.Anchored, rope.CanCollide, rope.CanQuery, rope.CanTouch, rope.CastShadow = true, false, false, false, false
		rope.Material = Enum.Material.Neon
		rope.Color = Palette.CoreGold
		rope.Size = Vector3.new(0.15, 0.15, 1)
		rope.Parent = folder
		burst(to, Palette.CoreGold, 0.5, 3, 0.25)
		playMine({ info.model }, "GrappleHit", to)
		local t0 = os.clock()
		local conn: RBXScriptConnection? = nil
		conn = RunService.RenderStepped:Connect(function()
			local root = model and model:FindFirstChild("HumanoidRootPart") :: BasePart?
			local from = if root then root.Position + Vector3.new(0, 1, 0) else pos
			local len = (to - from).Magnitude
			if os.clock() - t0 > duration + 0.1 or len < 0.5 then
				rope:Destroy()
				if conn then
					conn:Disconnect()
				end
				return
			end
			rope.Size = Vector3.new(0.15, 0.15, len)
			rope.CFrame = CFrame.lookAt((from + to) / 2, to)
		end)
	end,
	grappleMiss = function(pos, extra)
		local info = if typeof(extra) == "table" then extra else {}
		playMine({ info.model }, "GrappleMiss", pos)
	end,
	-- Shockwave: a red floor ring that grows over the wind-up (the tell), then the burst.
	shockwaveStart = function(pos, extra)
		local info = if typeof(extra) == "table" then extra else {}
		local radius = if typeof(info.radius) == "number" then info.radius else 8
		local windup = if typeof(info.windup) == "number" then info.windup else 0.25
		ring(pos - Vector3.new(0, 2.8, 0), Palette.DangerRed, radius * 2, windup + 0.1)
		-- Others hear both halves from where it is: it can push them.
		playSound("ShockwaveCharge", pos, nil, nil, isMe(info.model))
	end,
	shockwave = function(pos, extra)
		local info = if typeof(extra) == "table" then extra else {}
		local radius = if typeof(info.radius) == "number" then info.radius else 8
		ring(pos - Vector3.new(0, 2.6, 0), Palette.WarmWhite, radius * 2, 0.35) -- the real reach
		burst(pos, Palette.WarmWhite, 2, math.min(radius, 10), 0.25)
		playSound("Shockwave", pos, nil, nil, isMe(info.model))
		if isMe(info.model) then
			CameraController.shake(0.6, 0.15)
		end
	end,
	-- A Bomb Bash reached `model`: knocked back and stunned by the carrier.
	bash = function(pos, extra)
		burst(pos, Palette.CoreGold, 2, 12, 0.3)
		burst(pos, Palette.WarmWhite, 1, 6, 0.2)
		ring(pos, Palette.CoreGold, 14, 0.35)
		BombVisuals.bashBurst(pos) -- white flash, thin shock rings, spark streaks
		floatingText(pos, "BASH!", Palette.CoreGold)
		local info = if typeof(extra) == "table" then extra else {}
		local model = info.model
		playMine({ info.attacker, model }, "Bash", pos)
		if isMe(info.attacker) then
			-- Your shove connected: a white flash and a short shake.
			screenFlash(Palette.WarmWhite, 0.75, 0.2)
			CameraController.shake(Config.Carry.ImpactShake, 0.2)
		end
		local stun = if typeof(info.stun) == "number" then info.stun else Config.Bash.Stun
		if typeof(model) == "Instance" and model:IsA("Model") then
			startTint("stun", model, Palette.CoreGold, stun, true, true)
			if model == Players.LocalPlayer.Character then
				CameraController.kick(Vector3.new(0, 0.3, 0.9), 0.25)
			end
		end
	end,
	skid = function(pos, extra)
		local model = if typeof(extra) == "table" then extra.model else nil
		if typeof(model) ~= "Instance" or not model:IsA("Model") then
			return
		end
		local phase = extra.phase
		if phase == "jump" then
			-- Slide-jump takeoff: no sparks in the air, a puff and a lighter whoosh.
			stopSkidSparks(model)
			ring(pos - Vector3.new(0, 2.5, 0), Palette.WarmWhite, 7, 0.25)
			return
		elseif phase == "land" then
			-- Landed into the slide: the chain continues.
			ring(pos - Vector3.new(0, 2.5, 0), Palette.CoreGold, 9, 0.3)
			burst(pos - Vector3.new(0, 2.5, 0), Palette.WarmWhite, 1.5, 5, 0.25)
			startSkidSparks(model, pos)
			if model ~= Players.LocalPlayer.Character then
				SkidPose.set(model, true) -- a fresh slide: renews the pose's safety cap
			end
			return
		end
		if extra.active then
			startSkidSparks(model, pos)
		else
			stopSkidSparks(model)
		end
		-- Our own slide pose runs from input in SkidClient (prediction); pose everyone else here.
		if model ~= Players.LocalPlayer.Character then
			SkidPose.set(model, extra.active == true)
		end
	end,
	pickup = function(pos, extra)
		local info = if typeof(extra) == "table" then extra else {}
		burst(pos, if typeof(info.color) == "Color3" then info.color else Palette.WarmWhite, 2, 6, 0.3)
		playMine({ info.model }, "Pickup", pos)
	end,
	drop = function(pos)
		burst(pos, Palette.CoreGold, 2, 8, 0.3)
		floatingText(pos, "FUMBLE!", Palette.CoreGold)
	end,
	explode = function(pos, radius)
		local r = if typeof(radius) == "number" then radius else 12
		burst(pos, Palette.DangerRed, 4, r * 2.2, 0.6)
		burst(pos, Palette.CoreGold, 2, r * 1.2, 0.35)
		floatingText(pos, "BOOM!", Palette.CoreGold)
		playSound("Explosion", pos)
	end,
	goal = function(pos, color)
		local c = if typeof(color) == "Color3" then color else Palette.CoreGold
		burst(pos, c, 4, 30, 0.8)
		burst(pos, Palette.CoreGold, 2, 16, 0.5)
		ring(pos, c, 36, 0.6)
		Fx.confetti(pos, c, 24)
		-- The horn and screen-wide sweep only for goals in the space we're in (a practice goal mustn't
		-- sound like a live-match score; the venues are 250+ studs apart). No body (respawning): horn.
		local character = Players.LocalPlayer.Character
		local myRoot = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not myRoot or (myRoot.Position - pos).Magnitude < 200 then
			playSound("Goal", pos)
		end
		-- The screen effects only for players in that venue: in the match (or the practice room, for
		-- its goal). By distance alone, the lobby's edge is about 210 studs from the arena's goals, so
		-- a goal next door flashed lobby players' screens (2026-12-13).
		local inVenue = if State.inPractice() then myRoot ~= nil and (myRoot.Position - pos).Magnitude < 120
			else State.inMatch() and myRoot ~= nil and (myRoot.Position - pos).Magnitude < 200
		if inVenue then
			goalSweep(c)
			-- Everyone in the venue feels a goal.
			local J = Config.Juice
			CameraController.shake(J.GoalShake[1], J.GoalShake[2])
			screenFlash(c:Lerp(Palette.WarmWhite, 0.3), J.GoalFlash, 0.6)
		end
	end,
	-- A goal scored with the fuse nearly out (server: Config.Match.PhotoFinishFuse).
	-- A K.O. streak (server: Match.eliminate, StatsRules.streakCall): the announcer line for everyone.
	streak = function(pos, extra)
		if State.inPractice() then
			return -- a match announcement; practice is its own space
		end
		local info = if typeof(extra) == "table" then extra else {}
		local call = if typeof(info.call) == "string" then info.call else "STREAK!"
		local name = if typeof(info.name) == "string" then info.name else "?"
		local color = if typeof(info.color) == "Color3" then info.color else Palette.CoreGold
		local count = if typeof(info.count) == "number" then info.count else 2
		CombatCues.callout("streak", ("%s  %s"):format(name, call), color, 0.24, 30 + math.min(count, 5) * 3, 2)
		ring(pos, color, 14 + count * 4, 0.45)
		playSound("Streak", pos, 1 + 0.04 * (math.min(count, 5) - 2)) -- a touch higher for longer streaks
	end,
	photoFinish = function(pos, extra)
		local info = if typeof(extra) == "table" then extra else {}
		local left = if typeof(info.fuseLeft) == "number" then info.fuseLeft else 0
		local color = if typeof(info.color) == "Color3" then info.color else Palette.CoreGold
		CombatCues.callout("photo", ("PHOTO FINISH!  %.1f s LEFT"):format(left), Palette.CoreGold, 0.3, 40, 2.4)
		ring(pos, color, 40, 0.6)
		ring(pos, Palette.CoreGold, 28, 0.45)
		CameraController.kick(Vector3.new(0, 0.4, 0.8), 0.3)
		CameraController.freeze(0.12)
		photoFinishLook()
	end,
	-- The practice room's sparring switch (server: Practice).
	sparring = function(_pos, extra)
		local on = typeof(extra) == "table" and extra.on == true
		CombatCues.callout(
			"sparring",
			if on then "SPARRING ON: THE DUMMY FIGHTS BACK" else "SPARRING OFF",
			if on then Palette.DangerRed else Palette.WarmWhite,
			0.62,
			24,
			2
		)
	end,
	respawn = function(pos)
		burst(pos, Palette.WarmWhite, 6, 1, 0.4)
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
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Palette.WarmWhite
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

-- The fuse ticks of the bomb you're carrying: once a second, twice under 4 s, four times under 2 s, each faster
-- band a little higher. `lastTick` is the band and slot last ticked, so each plays once.
local lastTick = ""
local fuseEndLocal: number? = nil -- os.clock() when the carried fuse runs out
local function fuseTick(left: number, at: Vector3)
	local band, per, pitch = "a", 1, 1
	if left < 2 then
		band, per, pitch = "c", 4, 1.3
	elseif left < 4 then
		band, per, pitch = "b", 2, 1.15
	end
	local key = band .. math.floor(left * per)
	if key ~= lastTick then
		if lastTick ~= "" then
			playSound("FuseTick", at, pitch, nil, true)
		end
		lastTick = key
	end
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
	-- Not over your own carried bomb in first person: it would float in your face (the HUD has the fuse).
	local mineFp = b ~= nil and b.state == "Carried" and b.carrierUserId == Players.LocalPlayer.UserId
		and CameraController.isFirstPersonActive()
	-- The number only while someone carries it: on the ground the bomb shows no countdown (2026-12-13).
	gui.Enabled = visible and not mineFp and b ~= nil and b.state == "Carried"
	if not visible or not left then
		return
	end
	local text = ("%.1f"):format(left)
	if label.Text ~= text then
		label.Text = text -- changes 10 times a second; skip the rest of the frames
	end
	if b and b.state == "Carried" and b.carrierUserId == Players.LocalPlayer.UserId then
		-- Ticks run on our own clock, re-synced only when the server's fuse drifts 0.1 s away:
		-- server time shifts a little with every update, which made the fast ticks uneven.
		local now = os.clock()
		if not fuseEndLocal or math.abs(now + left - fuseEndLocal) > 0.1 then
			fuseEndLocal = now + left
		end
		fuseTick(math.max(0, (fuseEndLocal :: number) - now), bomb.Position)
	else
		lastTick = "" -- the next carry starts fresh (no tick on pickup)
		fuseEndLocal = nil
	end
	local danger = left < 4
	label.TextColor3 = if danger then Palette.DangerRed else Palette.WarmWhite
	-- Blink faster as the fuse runs out (local colour change only).
	local rate = if b and b.state == "Carried" then (if danger then 8 else 3) else 1
	local on = math.floor(os.clock() * rate) % 2 == 0
	bomb.Color = if on and b and b.state == "Carried" then (if danger then Palette.DangerRed else Palette.CoreGold) else Color3.fromRGB(25, 25, 25)
end

function Fx.start()
	effects.Volume = State.settings.volume
	State.changed.Event:Connect(function(kind)
		if kind == "settings" then
			effects.Volume = State.settings.volume
		end
	end)
	task.spawn(function()
		local list = {}
		for _, s in soundTemplates do
			table.insert(list, s)
		end
		ContentProvider:PreloadAsync(list) -- so the first hit/parry/dash isn't silent
	end)
	muteOtherCharacters()

	-- Your slide's sounds follow your own slide (SkidClient), not the server's echo, so they're on
	-- time: the scrape loops while you slide on the ground (its restart is the landing cue) and a
	-- whoosh plays on each slide-jump, started near its peak (the dash whoosh takes 0.14 s to swell).
	local scrape: Sound? = nil -- set while the scrape plays
	local scrapeSound: Sound? = nil
	if soundTemplates.SkidLoop then
		local s = soundTemplates.SkidLoop:Clone()
		s.Looped = true
		s.Parent = poolFolder
		scrapeSound = s
	end
	local scrapeFade: Tween? = nil
	local wasAirborne = false
	local lastChain = 0
	RunService.RenderStepped:Connect(function()
		local skidding = SkidClient.isSkidding()
		local airborne = SkidClient.isAirborne()
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local at = if root then root.Position else Vector3.zero
		-- A chained landing: the combo ding, a step higher per link.
		local chain = SkidClient.chainCount()
		if chain > lastChain then -- the count only resets when a new slide starts
			local links = math.min(chain, Config.Skid.ChainPitchMaxLinks)
			playSound("SkidChain", at, 1 + Config.Skid.ChainPitchStep * (links - 1), nil, true)
		end
		lastChain = chain
		if skidding and airborne and not wasAirborne then
			playSound("Dash", at, 1.25, Config.Skid.JumpWhooshVolume, true, Config.Skid.JumpWhooshStart)
		end
		-- Feet on the floor too: a slide started mid-jump only scrapes once you touch down.
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local onFloor = humanoid ~= nil and humanoid.FloorMaterial ~= Enum.Material.Air
		local grounded = skidding and not airborne and onFloor
		if grounded and not scrape and scrapeSound then
			if scrapeFade then
				scrapeFade:Cancel()
				scrapeFade = nil
			end
			local s = scrapeSound
			s.Volume = Config.Sounds.SkidLoop.volume
			s.TimePosition = 0
			s:Play()
			scrape = s
		elseif not grounded and scrape then
			local s = scrape
			scrape = nil
			local t = TweenService:Create(s, TweenInfo.new(0.06), { Volume = 0 }) -- no click on stop
			scrapeFade = t
			t.Completed:Connect(function(state)
				if state == Enum.PlaybackState.Completed and scrapeFade == t then
					s:Stop()
				end
			end)
			t:Play()
		end
		wasAirborne = airborne
	end)
	local function dispatch(kind: string, position: Vector3, extra: any)
		local h = handlers[kind]
		if h and typeof(position) == "Vector3" then
			h(position, extra)
		end
	end
	Net.unreliable("Fx_Play").OnClientEvent:Connect(dispatch) -- cosmetic
	Net.event("Fx_Cue").OnClientEvent:Connect(dispatch) -- gameplay cues (reliable)
	RunService.RenderStepped:Connect(updateBomb)

	-- Kick-off whistle at "GO!" (the countdown ending, not play resuming after a goal), and the
	-- final buzzer the moment a match ends (goals, time or forfeit all go to Results).
	local lastState: string? = nil
	local ticking: Sound? = nil -- the countdown click playing now, if any
	local resultAt: number? = nil -- when Win or Loss is due, until the winner is known
	State.changed.Event:Connect(function(kind: string)
		if kind ~= "match" or not State.match then
			return
		end
		local state = State.match.state
		local mine = State.inMatch() and not State.inPractice()
		if mine and state == "Live" and lastState == "Countdown" then
			if ticking then
				ticking:Stop() -- a late "1" click never runs over the whistle
			end
			playSound("MatchStart", Vector3.zero)
		elseif mine and state == "Results" and lastState ~= nil and lastState ~= "Results" then
			playSound("MatchEnd", Vector3.zero)
			resultAt = os.clock() + Config.ResultSoundDelay
		end
		-- The winner can arrive a snapshot after Results begins. A draw has none, and no sound.
		local side, stats = State.mySide(), State.match.stats
		local winner = if stats then stats.winner else nil
		if state ~= "Results" or not mine then
			resultAt = nil
		elseif resultAt and side and winner then
			local name = if winner == side then "Win" else "Loss"
			task.delay(math.max(0, resultAt - os.clock()), function()
				if State.match and State.match.state == "Results" and State.inMatch() then
					playSound(name, Vector3.zero, nil, nil, true)
				end
			end)
			resultAt = nil
		end
		lastState = state
	end)

	-- Countdown clicks: one on each second shown (3, 2, 1), the last a touch higher; the kick-off
	-- whistle above is the "GO!". Only for the match you're in (the HUD hides it in practice).
	local lastCountKey: any = nil
	RunService.RenderStepped:Connect(function()
		local m = State.match
		if not m or m.state ~= "Countdown" or not m.phaseEndsAt or not State.inMatch() or State.inPractice() then
			lastCountKey = nil
			return
		end
		local left = m.phaseEndsAt - Workspace:GetServerTimeNow()
		local n = math.ceil(left)
		local key = tostring(m.phaseEndsAt) .. ":" .. n
		if n >= 1 and n <= 3 and key ~= lastCountKey then
			lastCountKey = key
			-- Seen late in its second (joined mid-countdown, a hitch)? Skip it rather than click off-beat.
			if left - (n - 1) > 0.6 then
				ticking = playSound("CountdownClick", Vector3.zero, if n == 1 then 1.12 else 1)
			end
		end
	end)

	-- A soft click on every UI button the player presses (menu, settings, vote, top bar).
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local hooked: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
	local function hookButton(b: Instance)
		if b:IsA("GuiButton") and not hooked[b] then
			hooked[b] = true -- once, even if it's reparented out of PlayerGui and back
			b.Activated:Connect(function()
				playSound("UIClick", Vector3.zero)
			end)
		end
	end
	for _, d in playerGui:GetDescendants() do
		hookButton(d)
	end
	playerGui.DescendantAdded:Connect(hookButton)
end

return Fx
