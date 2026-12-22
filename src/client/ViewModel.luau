--!strict
-- First-person hammer viewmodel (client-only, purely visual). In first person (CameraController)
-- the camera carries a long two-handed sci-fi warhammer held in armoured gauntlets: idle on a
-- diagonal from the bottom-left corner to the top-right, with sway, walk bob and turn lag. Your
-- swing plays an overhead chop timed to the real wind-up (it lands on Config.Swing.StrikeTime, when
-- the server resolves the hit), then an energy-blast impact: bloom and colour flash, sparks, a
-- shockwave ring, a red-orange tint at the bottom of the screen and a camera shake.
-- Gameplay is unchanged: the server still resolves every swing (Combat). Tune it in Config.ViewModel.

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Performance = require(script.Parent.Performance)
local HammerFx = require(script.Parent.HammerFx)
local HammerModel = require(Shared.HammerModel)
local HammerMotion = require(script.Parent.HammerMotion)
local ShieldFx = require(script.Parent.ShieldFx)
local CameraController = require(script.Parent.CameraController)
local CarryView = require(script.Parent.CarryView)
local ArtTemplates = require(script.Parent.ArtTemplates)

local VM = Config.ViewModel
local Palette = Config.Palette
local player = Players.LocalPlayer

local ViewModel = {}

-- Everything lives in a client-only folder (the camera can be replaced, destroying its children).
local folder = Instance.new("Folder")
folder.Name = "BR_ViewModelFx"
folder.Parent = Workspace

----------------------------------------------------------------------------
-- Building the model. The shaft runs along its root part's Y axis, from the butt (-L/2) to the
-- head (+L/2); the striking face is on the root's -Z side, the hooked blade on +Z.

local L = VM.ShaftLength
local model: Model? = nil
local trail: Trail? = nil
local mover: HammerMotion.Mover? = nil -- the hammer's own moving parts
local gauntletParts: { BasePart } = {}

local function part(name: string, size: Vector3, color: Color3, material: Enum.Material, parent: Instance, offset: CFrame, kind: string?): BasePart
	local p: BasePart
	if kind == "wedge" then
		p = Instance.new("WedgePart")
	else
		local q = Instance.new("Part")
		if kind == "cylinder" then
			q.Shape = Enum.PartType.Cylinder
		end
		p = q
	end
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.Anchored = true -- placed by CFrame each frame; nothing is simulated
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	p.CFrame = offset -- relative to the root at the origin; the model moves with PivotTo
	p.Parent = parent
	return p
end

local usedArt = false -- the model is the art-sprint hammer (rebuilt once that template arrives)
local usedTemplate = "" -- which one, "" for the code-built hammer
local artHands = false -- the hands are the art gauntlets (rebuilt once those templates arrive)
local buttToPivot = L / 2 -- studs along the shaft from its bottom end to the model's pivot

local currentSkin = ""
local function build(skin: string): Model
	currentSkin = skin
	-- The art-sprint hammer every character holds (ArtTemplates), else the code-built one
	-- (HammerModel). Either way the shaft runs along the pivot's Y axis and the face is on -Z.
	local template = ArtTemplates.hammer(skin)
	local art = ArtTemplates.clone(template)
	local m: Model
	local upperY, lowerY = L / 2 - 1.1, -L / 2 + 0.75
	if art and art:FindFirstChild("Head", true) then
		-- Smaller in first person (VM.ArtScale), so it stays out of the way at the screen edge.
		art:ScaleTo(art:GetScale() * VM.ArtScale)
		m = art
		local head = art:FindFirstChild("Head", true) :: BasePart
		-- Fists just under the head and near the butt.
		upperY = head.Position.Y - head.Size.Y / 2 - 0.35
		local bottom = ArtTemplates.bottomY(art)
		lowerY = bottom + 0.8
		buttToPivot = -bottom
		usedArt, usedTemplate = true, template
	else
		local built = HammerModel.build(L, 1, VM.AccentColor)
		m = built.model
		buttToPivot = L / 2
		usedArt, usedTemplate = false, ""
	end
	m.Name = "BR_ViewModel"
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true -- placed by CFrame each frame; nothing is simulated
		end
	end
	table.clear(gauntletParts)
	trail = HammerFx.dress(m, skin, gauntletParts, true)
	mover = HammerMotion.bind(m)
	-- The art gauntlets (gear v3) when the server has them: the right hand on the upper grip, the
	-- left on the lower, the shaft through VM.GauntletGrip, forearm toward the camera. Else the
	-- code-built fists below.
	local pivot = m:GetPivot()
	artHands = true
	for _, g in { { name = "GripR", y = upperY }, { name = "GripL", y = lowerY } } do
		local hand = ArtTemplates.clone("Gauntlet" .. g.name)
		if not hand then
			artHands = false
			break
		end
		hand:ScaleTo(hand:GetScale() * VM.ArtScale) -- the same size change as the hammer
		local onShaft = (VM.GauntletGrip :: any)[g.name] * VM.ArtScale
		hand:PivotTo(pivot * CFrame.new(0, g.y, 0) * CFrame.Angles(0, (VM.GauntletRoll :: any)[g.name] + math.pi, 0) * CFrame.new(-onShaft))
		hand.Name = g.name
		hand.Parent = m
		for _, p in ArtTemplates.teamParts(hand) do
			table.insert(gauntletParts, p)
		end
	end
	if not artHands then
		for _, name in { "GripR", "GripL" } do
			local h = m:FindFirstChild(name)
			if h then
				h:Destroy()
			end
		end
	end
	for _, g in { { name = "Upper", y = upperY }, { name = "Lower", y = lowerY } } do
		if artHands then
			break
		end
		local fist = part(g.name .. "Fist", Vector3.new(0.5, 0.42, 0.5), Palette.Orange, Enum.Material.Metal, m, CFrame.new(0, g.y, 0.05))
		local plate = part(g.name .. "Plate", Vector3.new(0.52, 0.2, 0.3), Color3.fromRGB(60, 64, 74), Enum.Material.Metal, m, CFrame.new(0, g.y, 0.28))
		local arm = part(g.name .. "Forearm", Vector3.new(0.38, 0.38, 1.6), Palette.Orange, Enum.Material.Metal, m,
			CFrame.new(0, g.y - 0.45, 0.95) * CFrame.Angles(math.rad(25), 0, 0))
		local cuff = part(g.name .. "Cuff", Vector3.new(0.44, 0.12, 0.44), Palette.Gunmetal, Enum.Material.Neon, m,
			CFrame.new(0, g.y - 0.22, 0.42) * CFrame.Angles(math.rad(25), 0, 0))
		table.insert(gauntletParts, fist)
		table.insert(gauntletParts, arm)
		cuff.Color = VM.AccentColor
		plate.Color = Color3.fromRGB(60, 64, 74)
	end
	return m
end

-- Move the whole model (anchored parts, no welds or physics), as one bulk move: PivotTo on its forty-odd parts was
-- the most expensive thing left in first person. `offsets` is each part's place from the model's pivot.
local placed: CFrame? = nil
local listed = false -- whether `moving` still holds every part (skin effects add some later)
local offsets: { [BasePart]: CFrame } = {}
local moving: { BasePart } = {}
local frames: { CFrame } = {}

local function relist()
	listed = false
end

local function adopt(m: Model)
	placed, listed = nil, false
	table.clear(offsets)
	m.DescendantAdded:Connect(relist)
	m.DescendantRemoving:Connect(relist)
end

local function place(cf: CFrame)
	local m = model
	if not m then
		return
	end
	if not listed then
		listed = true
		local pivot = placed or m:GetPivot()
		table.clear(moving)
		table.clear(frames)
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				offsets[d] = offsets[d] or pivot:ToObjectSpace(d.CFrame)
				table.insert(moving, d)
			end
		end
	end
	for i, p in moving do
		frames[i] = cf * offsets[p]
	end
	Workspace:BulkMoveTo(moving, frames, Enum.BulkMoveMode.FireCFrameChanged)
	placed = cf
end

----------------------------------------------------------------------------
-- Poses: the butt and top of the shaft in camera space (x right, y up, -z forward). The model's
-- CFrame is rebuilt from the two points, so interpolating them never bends or stretches it.

type Pose = { b: Vector3, t: Vector3 }
local P = VM.Poses :: { [string]: Pose } -- VM.ArtPoses for the art-sprint hammer (set in step)

local function lerpPose(a: Pose, b: Pose, k: number): Pose
	return { b = a.b:Lerp(b.b, k), t = a.t:Lerp(b.t, k) }
end

local function poseCFrame(p: Pose): CFrame
	local axis = (p.t - p.b)
	axis = if axis.Magnitude > 1e-3 then axis.Unit else Vector3.yAxis
	local x = Vector3.xAxis - axis * Vector3.xAxis:Dot(axis)
	x = if x.Magnitude > 1e-3 then x.Unit else Vector3.zAxis
	local centre = p.b + axis * buttToPivot
	return CFrame.fromMatrix(centre, x, axis)
end

local function easeIn(k: number): number
	return k * k * k
end
local function easeOut(k: number): number
	return 1 - (1 - k) ^ 3
end
local function easeInOut(k: number): number
	return if k < 0.5 then 4 * k * k * k else 1 - (-2 * k + 2) ^ 3 / 2
end

----------------------------------------------------------------------------
-- Swing timeline (seconds from the press). The downstroke always ends on the strike time
-- (Config.Swing.StrikeTime, or SlamStrikeTime for a slam), when the server resolves the hit.

local swingAt: number? = nil
local swingSlam = false
local impactDone = false
local swingLook: Vector3? = nil -- the aim when you pressed (the server resolves that aim)
local swingLanding: Vector3? = nil -- a slam's landing point, from the server

type Timeline = { dip: number, raised: number, strike: number, impactEnd: number, recoverEnd: number }

local function timeline(slam: boolean): Timeline
	local strike = if slam then Config.Swing.SlamStrikeTime else Config.Swing.StrikeTime
	local down = VM.StrikeTime
	local dip = VM.DipTime
	return {
		dip = dip,
		raised = strike - down - VM.RaisedHold, -- the overhead lift is done
		strike = strike,
		impactEnd = strike + VM.ImpactHold,
		recoverEnd = strike + VM.ImpactHold + VM.RecoveryTime,
	}
end

local T: Timeline = timeline(false) -- the current swing's (set on each swing)

-- The swing's pose at `t` seconds, or nil when it's over.
local function swingPose(t: number): (Pose?, boolean)
	if t < T.dip then
		return lerpPose(P.Idle, P.Dip, easeOut(t / T.dip)), false
	elseif t < T.raised then
		return lerpPose(P.Dip, P.Raised, easeIn(math.clamp((t - T.dip) / (T.raised - T.dip), 0, 1)) ^ 0.5), false
	elseif t < T.strike - VM.StrikeTime then
		return P.Raised, false -- a beat overhead (longer for a slam)
	elseif t < T.strike then
		local k = (t - (T.strike - VM.StrikeTime)) / VM.StrikeTime
		return lerpPose(P.Raised, P.Strike, easeIn(k)), true
	elseif t < T.impactEnd then
		return P.Strike, false
	elseif t < T.recoverEnd then
		return lerpPose(P.Strike, P.Idle, easeInOut((t - T.impactEnd) / VM.RecoveryTime)), false
	end
	return nil, false
end

----------------------------------------------------------------------------
-- Impact: bloom and colour flash, sparks, a shockwave, a red-orange tint at the bottom of the
-- screen and a camera shake. Only on your own screen.

local bloom: BloomEffect? = nil
local grade: ColorCorrectionEffect? = nil
local tintFrame: Frame? = nil
local crosshair: Frame? = nil

local function screenGui(): ScreenGui?
	local pg = player:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return nil
	end
	local g = pg:FindFirstChild("BR_ViewModelGui") :: ScreenGui?
	if g then
		return g
	end
	local s = Instance.new("ScreenGui")
	s.Name = "BR_ViewModelGui"
	s.IgnoreGuiInset = true
	s.ResetOnSpawn = false
	s.DisplayOrder = 2
	s.Parent = pg
	-- Red-orange glow rising from the bottom edge on impact.
	local f = Instance.new("Frame")
	f.Name = "ImpactTint"
	f.AnchorPoint = Vector2.new(0, 1)
	f.Position = UDim2.fromScale(0, 1)
	f.Size = UDim2.fromScale(1, 0.45)
	f.BackgroundColor3 = Color3.fromRGB(255, 90, 40)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	local grad = Instance.new("UIGradient")
	grad.Rotation = -90 -- opaque at the bottom, clear at the top
	grad.Color = ColorSequence.new(Color3.fromRGB(255, 70, 30), Color3.fromRGB(255, 150, 60))
	grad.Transparency = NumberSequence.new(0, 1)
	grad.Parent = f
	f.Parent = s
	tintFrame = f
	-- A small crosshair dot (first person only).
	local c = Instance.new("Frame")
	c.Name = "Crosshair"
	c.AnchorPoint = Vector2.new(0.5, 0.5)
	c.Position = UDim2.fromScale(0.5, 0.5)
	c.Size = UDim2.fromOffset(6, 6)
	c.BackgroundColor3 = Palette.WarmWhite
	c.BackgroundTransparency = 0.15
	c.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = c
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Transparency = 0.4
	stroke.Parent = c
	c.Visible = false
	c.Parent = s
	crosshair = c
	return s
end

local function lightingEffects()
	if not bloom or not bloom.Parent then
		local b = Instance.new("BloomEffect")
		b.Name = "BR_ImpactBloom"
		b.Intensity, b.Size, b.Threshold = 0, VM.FlashSize, VM.FlashThreshold
		b.Parent = Lighting
		bloom = b
	end
	if not grade or not grade.Parent then
		local c = Instance.new("ColorCorrectionEffect")
		c.Name = "BR_ImpactGrade"
		c.Parent = Lighting
		grade = c
	end
end

local function impact()
	local camera = Workspace.CurrentCamera
	local character = player.Character
	if not camera then
		return
	end
	lightingEffects()
	local b, c = bloom :: BloomEffect, grade :: ColorCorrectionEffect
	-- Flash: up fast, then fade.
	b.Intensity = VM.FlashBloom
	c.Brightness, c.TintColor = VM.FlashBrightness, Color3.fromRGB(225, 240, 255)
	task.delay(VM.FlashHold, function()
		TweenService:Create(b, TweenInfo.new(VM.FlashFade), { Intensity = 0 }):Play()
		TweenService:Create(c, TweenInfo.new(VM.FlashFade), { Brightness = 0, TintColor = Color3.new(1, 1, 1) }):Play()
	end)
	-- Lower-screen tint.
	screenGui()
	local f = tintFrame
	if f then
		f.BackgroundTransparency = VM.TintStrength
		TweenService:Create(f, TweenInfo.new(VM.TintFade), { BackgroundTransparency = 1 }):Play()
	end
	-- Where the blast goes: what the crosshair points at within reach, else a few studs ahead.
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character :: any, model :: any, Workspace:FindFirstChild("ClientFx") :: any }
	local look = swingLook or camera.CFrame.LookVector
	local hit = Workspace:Raycast(camera.CFrame.Position, look * Config.Combat.SwingRange, params)
	local at = swingLanding or (if hit then hit.Position else camera.CFrame.Position + look * VM.BlastDistance)
	-- Shockwave: a neon ball and ring that swell and fade.
	local ball = Instance.new("Part")
	ball.Shape = Enum.PartType.Ball
	ball.Material = Enum.Material.Neon
	ball.Color = Color3.fromRGB(200, 230, 255)
	ball.Anchored, ball.CanCollide, ball.CanQuery, ball.CanTouch, ball.CastShadow = true, false, false, false, false
	ball.Size = Vector3.one * 0.6
	ball.Transparency = 0.1
	ball.CFrame = CFrame.new(at)
	ball.Parent = folder
	TweenService:Create(ball, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.one * VM.BlastRadius,
		Transparency = 1,
	}):Play()
	Debris:AddItem(ball, 0.3)
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Material = Enum.Material.Neon
	ring.Color = Palette.WarmWhite
	ring.Anchored, ring.CanCollide, ring.CanQuery, ring.CanTouch, ring.CastShadow = true, false, false, false, false
	ring.Size = Vector3.new(0.1, 1, 1)
	ring.Transparency = 0.2
	ring.CFrame = CFrame.new(at) * CFrame.Angles(0, 0, math.rad(90)) -- flat on the ground
	ring.Parent = folder
	TweenService:Create(ring, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.1, VM.BlastRadius * 2.2, VM.BlastRadius * 2.2),
		Transparency = 1,
	}):Play()
	Debris:AddItem(ring, 0.35)
	-- Sparks and radial streaks.
	local anchor = Instance.new("Part")
	anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = true, false, false, false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.2
	anchor.CFrame = CFrame.new(at)
	anchor.Parent = folder
	local style = if currentSkin == Config.Progress.DefaultSkin then nil else Config.HammerSkins.Styles[currentSkin]
	local burst = if currentSkin == "binary" then Config.HammerSkins.Fx.binary.ViewBurst else VM
	local sparks = Instance.new("ParticleEmitter")
	sparks.Color = if style then ColorSequence.new(style.Tail, style.Seam) else ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(120, 200, 255))
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new(0.35, 0)
	sparks.Lifetime = NumberRange.new(0.15, 0.35)
	sparks.Speed = NumberRange.new(25, 55)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Drag = 6
	sparks.Enabled = false
	sparks.Parent = anchor
	Performance.emitHammer(sparks, burst.Sparks, true)
	local streaks = Instance.new("ParticleEmitter")
	streaks.Color = if style then ColorSequence.new(style.Tail) else ColorSequence.new(Color3.fromRGB(190, 230, 255))
	streaks.LightEmission = 1
	streaks.Orientation = Enum.ParticleOrientation.VelocityParallel
	streaks.Size = NumberSequence.new(0.12, 0)
	streaks.Squash = NumberSequence.new(-2.5)
	streaks.Lifetime = NumberRange.new(0.12, 0.22)
	streaks.Speed = NumberRange.new(45, 80)
	streaks.SpreadAngle = Vector2.new(180, 180)
	streaks.Enabled = false
	streaks.Parent = anchor
	Performance.emitHammer(streaks, burst.Streaks, true)
	Debris:AddItem(anchor, 0.6)
	CameraController.shake(VM.ShakeDegrees, VM.ShakeTime) -- off if camera shake is off in Settings
end

----------------------------------------------------------------------------
-- Per frame: show it in first person with the hammer out, place it, play the swing.

local lastCam: CFrame? = nil
local lag = Vector2.zero -- turn lag (radians, yaw and pitch)
local bobPhase = 0

local function step(dt: number)
	local camera = Workspace.CurrentCamera
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hammer = character and character:FindFirstChild("Hammer")
	local show = camera ~= nil
		and CameraController.isFirstPersonActive()
		and character ~= nil
		and humanoid ~= nil
		and humanoid.Health > 0
		and humanoid:GetState() ~= Enum.HumanoidStateType.Dead -- a K.O. ragdoll keeps its hammer
		and hammer ~= nil -- in a match or practice
	-- Picking up the bomb drops the hammer out of the bottom of the view (CarryView holds the ball);
	-- losing it brings the hammer back up.
	local away = CarryView.hammerAway()
	if character and character:GetAttribute("BR_HammerThrown") then
		away = 1 -- Hammer Throw: it's out there, not in our hands
	end
	show = show and away < 1
	local g = screenGui()
	if crosshair then
		crosshair.Visible = CameraController.isFirstPersonActive() and g ~= nil
	end
	if not show then
		if model and model.Parent then
			HammerFx.clear(trail)
			model.Parent = nil
		end
		swingAt = nil
		lastCam = nil
		lag = Vector2.zero
		return
	end
	local cam = camera :: Camera
	local skin = HammerFx.skin(hammer)
	if model and (skin ~= currentSkin or (usedTemplate ~= ArtTemplates.hammer(skin) and ArtTemplates.get("Hammer")) or (not artHands and ArtTemplates.get("GauntletGripR") and ArtTemplates.get("GauntletGripL"))) then
		HammerFx.clear(trail)
		model:Destroy() -- skin change or late art template
		model = nil
	end
	if not model then
		model = build(skin)
		adopt(model :: Model)
		P = (if usedArt then VM.ArtPoses else VM.Poses) :: { [string]: Pose }
	end
	local m = model :: Model
	if m.Parent ~= folder then
		m.Parent = folder
	end
	-- Team-coloured gauntlets.
	local teamColor = character:GetAttribute("BR_Color")
	local tint = if typeof(teamColor) == "Color3" then teamColor else Palette.Orange
	for _, p in gauntletParts do
		if p.Color ~= tint then
			p.Color = tint
		end
	end
	-- Swing or idle.
	local pose: Pose = P.Idle
	local smear = false
	local swingT: number? = nil
	if swingAt then
		local t = os.clock() - swingAt
		swingT = t
		local sp, downstroke = swingPose(t)
		if sp then
			pose, smear = sp, downstroke
			if HammerFx.hasRecovery(currentSkin) and (downstroke or (not impactDone and t >= T.strike and t < T.impactEnd)) then
				smear = true -- include the strike frame, so the ribbon reaches the face even at 30 fps
			end
			if not impactDone and t >= T.strike then
				impactDone = true
				impact()
			end
		else
			swingAt = nil
		end
	end
	if character:HasTag("BombCarrier") then
		swingAt = nil
		HammerFx.clear(trail)
	elseif trail then
		HammerFx.stroke(trail, smear, true)
	end
	-- Sway: a slow idle bob, a walk bob with speed, turn lag, and lifted when looking down.
	local now = os.clock()
	local speed = if hrp then Vector3.new(hrp.AssemblyLinearVelocity.X, 0, hrp.AssemblyLinearVelocity.Z).Magnitude else 0
	local walk = math.clamp(speed / Config.Movement.WalkSpeed, 0, 1.5)
	bobPhase += dt * (VM.WalkBobRate * math.max(walk, 0.01))
	local bob = Vector3.new(
		math.sin(now * VM.IdleRate) * VM.IdleAmount + math.sin(bobPhase) * VM.WalkBob * walk,
		math.sin(now * VM.IdleRate * 2) * VM.IdleAmount + math.abs(math.cos(bobPhase)) * -VM.WalkBob * walk,
		0
	)
	local base = CameraController.baseCFrame() or cam.CFrame -- before the shake: shake isn't a turn
	if lastCam then
		local rel = lastCam:ToObjectSpace(base)
		local rx, ry = rel:ToEulerAnglesYXZ()
		lag = (lag + Vector2.new(ry, rx)) * math.exp(-VM.TurnLagReturn * dt)
		lag = Vector2.new(math.clamp(lag.X, -VM.TurnLagMax, VM.TurnLagMax), math.clamp(lag.Y, -VM.TurnLagMax, VM.TurnLagMax))
	end
	lastCam = base
	local pitch = math.asin(math.clamp(cam.CFrame.LookVector.Y, -1, 1))
	local lookDown = math.clamp(-pitch / math.rad(60), 0, 1)
	local lift = if usedArt then VM.ArtLookDownLift else VM.LookDownLift
	local offset = Vector3.new(0, lookDown * lift - away * 4.5, lookDown * VM.LookDownCloser) + bob
	local sway = CFrame.Angles(-lag.Y * 0.6, -lag.X * 0.6, 0) -- trails behind the turn
	-- The hammer's own swing style: the arc tips to one side on the way up and straightens as it lands on the crosshair.
	local still = ShieldFx.reducedMotion()
	local flair = if still then HammerMotion.NONE else HammerMotion.flair(skin, swingSlam, swingT)
	local tip = 0
	if swingT and swingT < T.strike then
		local u = math.clamp((swingT - T.dip) / (T.raised - T.dip), 0, 1)
		local down = math.clamp((swingT - (T.strike - VM.StrikeTime)) / VM.StrikeTime, 0, 1)
		tip = flair.tilt * VM.FlairTilt * u * (1 - down * down)
	end
	place(cam.CFrame * sway * CFrame.new(offset) * CFrame.Angles(0, 0, math.rad(tip)) * poseCFrame(pose))
	if mover then
		local charge, kick = HammerMotion.phase(swingSlam, swingT)
		mover.step(if still then 0 else now, charge, kick, math.rad(flair.roll + flair.yaw))
	end
end

-- Your swing pressed (Input via Fx.ownSwing): play the chop, timed to land on the server resolve.
function ViewModel.swing(slam: boolean)
	swingAt, swingSlam, impactDone = os.clock(), slam, false
	T = timeline(slam)
	swingLanding = nil
	local camera = Workspace.CurrentCamera
	swingLook = if camera then camera.CFrame.LookVector else nil
end

-- The server's echo of your swing: if it made a predicted slam a normal swing (or the reverse),
-- retime the chop to land when the server resolves it; a slam's blast goes where it lands.
function ViewModel.confirm(slam: boolean, landing: Vector3?)
	if not swingAt or impactDone then
		return
	end
	if slam ~= swingSlam then
		swingSlam = slam
		T = timeline(slam)
	end
	swingLanding = if slam then landing else nil
end

-- The server cancelled your wind-up: drop back to idle without an impact.
function ViewModel.cancel()
	swingAt = nil
	HammerFx.clear(trail)
end

function ViewModel.start()
	player.CharacterRemoving:Connect(function()
		if HammerFx.hasRecovery(currentSkin) then
			ViewModel.cancel()
		end
	end)
	RunService:BindToRenderStep("BR_ViewModel", Enum.RenderPriority.Camera.Value + 3, step) -- after the camera and its shake
end

return ViewModel
