--!strict
-- First-person bomb carry (client-only, purely visual). While you carry the bomb in first person,
-- the camera holds the ball low in the bottom-right corner, cradled by your right gauntlet; the
-- centre of the screen stays clear. Picking the bomb up drops the hammer out of view, then the ball
-- rises in (losing it plays the reverse). Your Bomb Bash rams the ball itself forward at the
-- crosshair, landing on the server's resolve (Config.Bash.Windup); a lock-on ring tightens round an
-- enemy in reach. The warm screen rim and its clamps fail when the shield breaks.
-- The rules are untouched: the server still decides pickups, drops and every bash.
-- Tune it in Config.Carry.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local CameraController = require(script.Parent.CameraController)
local BombVisuals = require(script.Parent.BombVisuals)
local ArtTemplates = require(script.Parent.ArtTemplates)
local ShieldFx = require(script.Parent.ShieldFx)

local C = Config.Carry
local VM = Config.ViewModel
local player = Players.LocalPlayer

local CarryView = {}

local folder = Instance.new("Folder")
folder.Name = "BR_CarryView"
folder.Parent = Workspace

local GUNMETAL = Color3.fromRGB(60, 64, 74)

local function part(name: string, size: Vector3, color: Color3, material: Enum.Material, parent: Instance, cf: CFrame, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	if shape then
		p.Shape = shape
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.CFrame = cf
	p.Parent = parent
	return p
end

----------------------------------------------------------------------------
-- The ball with the right hand under it, built round its own origin and moved with PivotTo.

local ballModel: Model? = nil
local ballArt: BombVisuals.ArtBomb? = nil -- the art-sprint bomb, when the server has it

-- The ball at the origin, emblem toward +Z (the camera); the right hand cradles it from below, its
-- fingers round the lower-left side (the side you see), the forearm off the bottom-right corner.
local function buildBall(): Model
	local m = Instance.new("Model")
	m.Name = "BR_CarryBall"
	local d = C.BallDiameter
	local r = d / 2
	local ball = part("Ball", Vector3.one * d, Color3.fromRGB(18, 18, 22), Enum.Material.Metal, m, CFrame.identity, Enum.PartType.Ball)
	ball.Reflectance = C.Reflectance
	m.PrimaryPart = ball
	ballArt = BombVisuals.newArtBomb(d, m)
	if ballArt then
		ball.Transparency = 1 -- the art bomb is drawn instead
	else
		local dressed = BombVisuals.dress(m, d)
		local bandCf, emblemCf = BombVisuals.dressCFrames(Vector3.zero, CFrame.identity, d)
		dressed.band.CFrame, dressed.emblem.CFrame = bandCf, emblemCf
	end
	-- The art cradle gauntlet (gear v3) when the server has it, else the code-built hand below.
	local cradle = ArtTemplates.clone("GauntletCradle")
	if cradle then
		local k = d / 1.9 -- the cradle was built round a 1.9-stud ball
		cradle:ScaleTo(cradle:GetScale() * k)
		local turn = C.CradleTurn
		local wrist = CFrame.Angles(turn.X, 0, 0) * CFrame.Angles(0, turn.Y, 0)
		cradle:PivotTo(CFrame.new(-(wrist * (C.CradleTarget * k))) * wrist)
		ArtTemplates.tint(cradle, C.CarrierColor)
		cradle.Name = "RightCradle"
		cradle.Parent = m
		return m
	end
	part("RightPalm", Vector3.new(0.62, 0.2, 0.7), C.CarrierColor, Enum.Material.Metal, m,
		CFrame.new(r * 0.1, -r - 0.06, 0.2) * CFrame.Angles(0, 0, math.rad(-10)))
	for i, deg in { -160, -140, -120, -100 } do
		local a = math.rad(deg)
		local pos = Vector3.new(math.cos(a) * (r + 0.07), math.sin(a) * (r + 0.07), 0.38 - i * 0.12)
		part("RightFinger" .. i, Vector3.new(0.15, 0.42, 0.15), GUNMETAL, Enum.Material.Metal, m, CFrame.new(pos) * CFrame.Angles(0, 0, a))
	end
	local cuffCf = CFrame.new(r * 0.75, -r - 0.45, 0.75) * CFrame.Angles(math.rad(-35), 0, math.rad(25))
	part("RightCuff", Vector3.new(0.5, 0.14, 0.5), C.CarrierColor, Enum.Material.Neon, m, cuffCf)
	part("RightForearm", Vector3.new(0.46, 2.4, 0.46), C.CarrierColor, Enum.Material.Metal, m, cuffCf * CFrame.new(0, -1.25, 0))
	part("RightPlate", Vector3.new(0.5, 1.2, 0.2), GUNMETAL, Enum.Material.Metal, m, cuffCf * CFrame.new(0, -0.8, 0.22))
	return m
end

----------------------------------------------------------------------------
-- Screen placement: a point given in screen heights from an edge (or from the centre), at a depth,
-- as a camera-space position. The same offsets frame it the same at any aspect ratio.

type Spot = { anchor: string, x: number, y: number, depth: number, rot: Vector3 }

local function camPoint(cam: Camera, s: Spot): Vector3
	local view = cam.ViewportSize
	local w, h = math.max(view.X, 1), math.max(view.Y, 1)
	local px, py
	if s.anchor == "right" then
		px, py = w - s.x * h, h - s.y * h
	else -- "centre": x right, y up
		px, py = w / 2 + s.x * h, h / 2 - s.y * h
	end
	local tanY = math.tan(math.rad(cam.FieldOfView) / 2)
	local d = s.depth
	return Vector3.new((px - w / 2) / (h / 2) * tanY * d, (h / 2 - py) / (h / 2) * tanY * d, -d)
end

-- Turned so the ball's emblem (+Z) points straight back at the camera, then by `rot` (degrees).
local function spotCFrame(cam: Camera, s: Spot): CFrame
	local r = s.rot
	local p = camPoint(cam, s)
	return CFrame.lookAt(p, p * 2) * CFrame.Angles(math.rad(r.X), math.rad(r.Y), math.rad(r.Z))
end

-- Poses: at rest; pulled back for the ram (closer and lower); rammed forward at the crosshair.
local BALL_REST: Spot = { anchor = "centre", x = C.BallFromCentre, y = -C.BallBelowCentre, depth = C.BallDepth, rot = Vector3.zero }
local BALL_BACK: Spot =
	{ anchor = "centre", x = C.BallFromCentre + 0.03, y = -C.BallBelowCentre - 0.08, depth = C.BallDepth - 0.35, rot = Vector3.new(10, 0, -8) }
local BALL_RAM: Spot = { anchor = "centre", x = 0.04, y = -0.08, depth = 4.4, rot = Vector3.new(-6, 0, 4) }

local function easeIn(k: number): number
	return k * k * k
end
local function easeOut(k: number): number
	return 1 - (1 - k) ^ 3
end
local function easeInOut(k: number): number
	return if k < 0.5 then 4 * k * k * k else 1 - (-2 * k + 2) ^ 3 / 2
end
local function easeOutBack(k: number): number
	local s = C.BallInOvershoot
	local x = k - 1
	return 1 + (s + 1) * x * x * x + s * x * x
end

----------------------------------------------------------------------------
-- Carry state: carrying or not, and when it last changed (drives this view's transitions, the
-- glow, and the hammer's in ViewModel).

local carrying = false
local changedAt = -math.huge
local lastCharacter: Model? = nil

local function updateCarrying(character: Model?)
	if character ~= lastCharacter then
		lastCharacter = character
		carrying = character ~= nil and character:HasTag("BombCarrier")
		changedAt = -math.huge -- a new body starts settled: no transition
		return
	end
	local now = character ~= nil and character:HasTag("BombCarrier")
	if now ~= carrying then
		carrying = now
		changedAt = os.clock()
	end
end

-- How far the hammer is out of view (0 in hand, 1 gone below the screen): it drops out when you pick
-- the bomb up, and rises back in after the ball has dropped away when you lose it.
function CarryView.hammerAway(): number
	local t = os.clock() - changedAt
	if carrying then
		return easeIn(math.clamp(t / C.WeaponOutTime, 0, 1))
	end
	local k = math.clamp((t - C.WeaponOutTime - C.EmptyTime) / C.BallInTime, 0, 1)
	return 1 - easeOutBack(k)
end

-- How far the ball is in (0 below the screen, 1 in place; it overshoots a little on the way in).
local function ballIn(): number
	local t = os.clock() - changedAt
	if carrying then
		local k = math.clamp((t - C.WeaponOutTime - C.EmptyTime) / C.BallInTime, 0, 1)
		return easeOutBack(k)
	end
	return 1 - easeIn(math.clamp(t / C.WeaponOutTime, 0, 1))
end

----------------------------------------------------------------------------
-- The screen-edge glow while you carry.

type Edge = { frame: Frame, core: Frame, vertical: boolean, crackleAt: number }
local glowEdges: { Edge } = {}
local S, P = Config.ShieldFx, Config.Palette

-- The same four jaws as the world shield, seen from inside the clamps.
type Jaw = { side: number, half: number, plate: Frame, rail: Frame, hook: Frame, detail: { Frame } }
local jaws: { Jaw } = {}

local function buildJaws(gui: ScreenGui)
	table.clear(jaws)
	for _, side in { -1, 1 } do
		for _, half in { -1, 1 } do
			local plate = Instance.new("Frame")
			plate.Name, plate.BorderSizePixel, plate.BackgroundColor3 = "Clamp", 0, P.Gunmetal
			plate.AnchorPoint = Vector2.new(0.5, 0.5)
			plate.Visible = false
			plate.Parent = gui
			-- Mirror the hooked gold edge, bevel and recessed pin across the split.
			local function piece(name: string, x: number, y: number, w: number, h: number, color: Color3): Frame
				local f = Instance.new("Frame")
				f.Name, f.BorderSizePixel, f.BackgroundColor3 = name, 0, color
				f.AnchorPoint = Vector2.new(0.5, 0.5)
				f.Position = UDim2.fromScale(0.5 - side * x, 0.5 + half * y)
				f.Size = UDim2.fromScale(w, h)
				f.Parent = plate
				return f
			end
			local bevel = piece("Bevel", 0, 0.36, 0.94, 0.2, P.Gunmetal:Lerp(P.WarmWhite, 0.14))
			local rail = piece("Rail", 0.37, 0, 0.16, 0.86, P.CoreGold)
			local hook = piece("Hook", 0.13, 0.35, 0.32, 0.16, P.CoreGold)
			local seam = piece("Seam", 0.21, -0.1, 0.025, 0.6, P.CoreGold)
			local pin = piece("Pin", 0.05, -0.26, 0.1, 0.1, P.CoreGold)
			pin.Rotation = 45
			table.insert(jaws, { side = side, half = half, plate = plate, rail = rail, hook = hook, detail = { bevel, pin, seam } })
		end
	end
end

local function stepJaws(view: Vector2, age: number, broken: boolean, still: boolean, fp: boolean)
	local duration = if broken then S.BreakTime else S.HitTime
	if age >= duration then
		for _, j in jaws do
			j.plate.Visible = false
		end
		return
	end
	local low = still or player:GetAttribute("LowSpec") == true
	local k = if broken then math.clamp((age - S.EdgeRelease) / (duration - S.EdgeRelease), 0, 1) else 0
	local spread = if still or not broken then 0 else easeOut(k)
	local pinch = if still then 1 else easeOut(math.clamp(age / S.PinchTime, 0, 1))
	local fade = if broken then k * k else math.clamp(age / duration, 0, 1)
	local w = view.X * (if fp then S.EdgeReach else S.ShoulderReach)
	local h = view.Y * S.EdgeHeight
	local angle = S.EdgeTilt + (if low then 0 else spread * S.EdgeTurn)
	-- Place by the innermost rotated corner. Even a tall phone keeps its middle half clear.
	local cos, sin = math.cos(math.rad(angle)), math.sin(math.rad(angle))
	local reach = if broken then w * (0.68 + 0.32 * pinch) * (1 - spread) else w * 0.24
	local x = reach - (w * cos + h * sin) / 2
	local y = (h * cos + w * sin) / 2 + view.Y * (0.01 + S.EdgeTravel * spread)
	for _, j in jaws do
		local plate, side, half = j.plate, j.side, j.half
		plate.Visible = true
		plate.Size = UDim2.fromOffset(w, h)
		plate.Position = UDim2.new((side + 1) / 2, -side * x, 0.5, half * y)
		plate.Rotation = side * half * angle
		plate.BackgroundTransparency = fade
		j.rail.BackgroundTransparency, j.hook.BackgroundTransparency = fade, fade
		for _, f in j.detail do
			f.Visible = not low
			f.BackgroundTransparency = fade
		end
	end
end

local function glowGui(): { Edge }
	local pg = player:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return {}
	end
	if #glowEdges > 0 and glowEdges[1].frame.Parent and glowEdges[1].frame.Parent.Parent == pg then
		return glowEdges
	end
	table.clear(glowEdges)
	local gui = Instance.new("ScreenGui")
	gui.Name = "BR_CarryGlow"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = -1 -- under the HUD, including its fuse and touch controls
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	if Config.Bomb.ShieldHits > 0 then
		buildJaws(gui)
	end
	-- One frame per edge, opaque at the edge and fading inward (the gradient's 0 end is the edge).
	for _, e in {
		{ anchor = Vector2.new(0.5, 1), pos = UDim2.fromScale(0.5, 1), rot = -90 }, -- bottom
		{ anchor = Vector2.new(0.5, 0), pos = UDim2.fromScale(0.5, 0), rot = 90 }, -- top
		{ anchor = Vector2.new(0, 0.5), pos = UDim2.fromScale(0, 0.5), rot = 0 }, -- left
		{ anchor = Vector2.new(1, 0.5), pos = UDim2.fromScale(1, 0.5), rot = 180 }, -- right
	} do
		local f = Instance.new("Frame")
		f.AnchorPoint = e.anchor
		f.Position = e.pos
		f.BackgroundColor3 = C.CarrierColor
		f.BackgroundTransparency = 1
		f.BorderSizePixel = 0
		local g = Instance.new("UIGradient")
		g.Rotation = e.rot
		g.Transparency = NumberSequence.new(0, 1)
		g.Parent = f
		f.Parent = gui
		-- The hot inner edge: a thinner, brighter band along the same edge.
		local core = Instance.new("Frame")
		core.AnchorPoint = e.anchor
		core.Position = e.pos
		core.BackgroundColor3 = C.GlowCoreColor
		core.BackgroundTransparency = 1
		core.BorderSizePixel = 0
		local cg = g:Clone()
		cg.Parent = core
		core.Parent = gui
		table.insert(glowEdges, { frame = f, core = core, vertical = e.rot == 0 or e.rot == 180, crackleAt = -math.huge })
	end
	gui.Parent = pg
	return glowEdges
end

-- Edge transparency now (1 = none): a flash on pickup settling to the carry glow; off when not carrying.
local function glowLevel(alive: boolean): number
	if not carrying or not alive then
		return 1
	end
	local k = math.clamp((os.clock() - changedAt) / C.GlowSettle, 0, 1)
	return C.GlowPeak + (C.GlowCarry - C.GlowPeak) * easeOut(k)
end

local glowShown = false
local function stepGlow(cam: Camera?, alive: boolean, dt: number, fp: boolean)
	local level = glowLevel(alive)
	if level >= 1 and not glowShown then
		return
	end
	glowShown = level < 1
	local edges = glowGui()
	local view = if cam then cam.ViewportSize else Vector2.new(1, 1)
	local band = C.GlowWidth * view.Y
	local coreBand = band * C.GlowCoreWidth
	local now = os.clock()
	local shield = ShieldFx.get(player.Character)
	local still = ShieldFx.reducedMotion()
	local broken = shield ~= nil and shield.hits == 0
	local age = if alive and carrying and shield and shield.hitAt then now - shield.hitAt else math.huge
	stepJaws(view, age, broken, still, fp)
	if broken then
		level = 1 -- the hot rim dies with the clamps
	elseif level < 1 and (shield or still) then
		level = 1 - (1 - (if still then C.GlowCarry else level)) * S.EdgeGlow
	end
	for _, e in edges do
		if e.vertical then
			e.frame.Size = UDim2.new(0, band, 1, 0)
			e.core.Size = UDim2.new(0, coreBand, 1, 0)
		else
			e.frame.Size = UDim2.new(1, 0, 0, band)
			e.core.Size = UDim2.new(1, 0, 0, coreBand)
		end
		if level >= 1 or shield or still then
			e.frame.BackgroundTransparency = level
			e.core.BackgroundTransparency = math.min(level + 0.15, 1)
			continue
		end
		-- Electric: a jitter every frame, and now and then a crackle (a quick bright flash).
		if math.random() < C.CrackleRate * dt then
			e.crackleAt = now
		end
		local crackle = math.clamp(1 - (now - e.crackleAt) / C.CrackleTime, 0, 1)
		local jitter = (math.random() * 2 - 1) * C.GlowFlicker
		local t = math.clamp(level + jitter - crackle * C.CrackleStrength, 0, 1)
		e.frame.BackgroundTransparency = t
		e.core.BackgroundTransparency = math.clamp(t + 0.15 - crackle * 0.3, 0, 1)
	end
end

----------------------------------------------------------------------------
-- The ram (your Bomb Bash).

local ramAt: number? = nil

-- The lock-on ring round an enemy in reach and in sight when you bash.
local function lockOn()
	local character = player.Character
	local cam = Workspace.CurrentCamera
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or not cam then
		return
	end
	local mySide = character and character:GetAttribute("BR_Side")
	local look = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
	if look.Magnitude < 1e-3 then
		return
	end
	look = look.Unit
	local reach = Config.Bash.Range + Config.Bash.LungeSpeed * Config.Bash.LungeDuration + 1
	local wallParams = RaycastParams.new()
	wallParams.FilterType = Enum.RaycastFilterType.Exclude
	local skip: { Instance } = { folder }
	for _, m in CollectionService:GetTagged("BR_Combatant") do
		table.insert(skip, m)
	end
	for _, name in { "BR_BombFx", "BR_ViewModelFx", "ClientFx" } do
		local f = Workspace:FindFirstChild(name)
		if f then
			table.insert(skip, f)
		end
	end
	wallParams.FilterDescendantsInstances = skip
	local best: BasePart? = nil
	local bestDist = reach
	for _, m in CollectionService:GetTagged("BR_Combatant") do
		if m == character or not m:IsA("Model") then
			continue
		end
		local side = m:GetAttribute("BR_Side")
		if mySide ~= nil and side == mySide then
			continue
		end
		local hrp = m:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = m:FindFirstChildOfClass("Humanoid")
		if not hrp or not hum or hum.Health <= 0 then
			continue
		end
		local off = hrp.Position - root.Position
		local flat = Vector3.new(off.X, 0, off.Z)
		local dist = flat.Magnitude
		local blocked = Workspace:Raycast(root.Position, off, wallParams) ~= nil -- no lock-on through walls
		if dist < bestDist and dist > 1e-3 and not blocked and flat.Unit:Dot(look) >= math.cos(Config.Bash.HalfAngle) then
			best, bestDist = hrp, dist
		end
	end
	if not best then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "BR_LockOn"
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Size = UDim2.fromScale(9, 9) -- studs
	gui.Adornee = best
	local circle = Instance.new("Frame")
	circle.Size = UDim2.fromScale(1, 1)
	circle.BackgroundTransparency = 1
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = circle
	local stroke = Instance.new("UIStroke")
	stroke.Color = C.CarrierColor
	stroke.Thickness = 3
	stroke.Parent = circle
	circle.Parent = gui
	gui.Parent = folder
	local tighten = C.LockOnTime * 0.6
	TweenService:Create(gui, TweenInfo.new(tighten, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromScale(4.5, 4.5) }):Play()
	TweenService:Create(stroke, TweenInfo.new(C.LockOnTime - tighten, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, tighten), { Transparency = 1 }):Play()
	task.delay(C.LockOnTime + 0.05, function()
		gui:Destroy()
	end)
end

-- Your Bomb Bash pressed (Input): ram the ball, and the lock-on ring.
function CarryView.shove()
	if not carrying then
		return
	end
	ramAt = os.clock()
	if CameraController.isFirstPersonActive() then
		lockOn()
	end
end

-- The ball's pose `t` seconds into the ram: from, to and the blend. Nil when it's over.
local function ramPose(t: number): (Spot?, Spot?, number)
	local back, strike = C.ShoveRaise, Config.Bash.Windup
	local holdEnd = strike + C.ShoveHold
	local endT = holdEnd + C.ShoveRecover
	if t < back then
		return BALL_REST, BALL_BACK, easeOut(t / back)
	elseif t < strike then
		return BALL_BACK, BALL_RAM, easeIn((t - back) / (strike - back))
	elseif t < holdEnd then
		return BALL_RAM, BALL_RAM, 1
	elseif t < endT then
		return BALL_RAM, BALL_REST, easeInOut((t - holdEnd) / C.ShoveRecover)
	end
	return nil, nil, 0
end

----------------------------------------------------------------------------
-- Per frame.

local lastCam: CFrame? = nil
local lag = Vector2.zero
local bobPhase = 0

local function hide()
	if ballModel then
		ballModel.Parent = nil
	end
	lastCam = nil
	lag = Vector2.zero
end

local function step(dt: number)
	local camera = Workspace.CurrentCamera
	local character = player.Character
	updateCarrying(character)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local fp = camera ~= nil and CameraController.isFirstPersonActive()
	local alive = humanoid ~= nil and humanoid.Health > 0 and humanoid:GetState() ~= Enum.HumanoidStateType.Dead
	local inPlay = character ~= nil and character:FindFirstChild("Hammer") ~= nil -- in a match or practice
	stepGlow(camera, alive, dt, fp)
	BombVisuals.setHideOwn(fp and carrying) -- the real ball on your body would sit in your face
	local amount = ballIn()
	if not (fp and alive and inPlay) or amount <= 0 then
		hide()
		if not carrying then
			ramAt = nil
		end
		return
	end
	local cam = camera :: Camera
	if ballModel and ((not ballArt and ArtTemplates.get("Bomb")) or (not ballModel:FindFirstChild("RightCradle") and ArtTemplates.get("GauntletCradle"))) then
		ballModel:Destroy() -- the art-sprint bomb has arrived: swap to it
		ballModel = nil
	end
	if not ballModel then
		ballModel = buildBall()
	end
	local bm = ballModel :: Model
	bm.Parent = folder
	-- Ram or rest.
	local ballCf = spotCFrame(cam, BALL_REST)
	if ramAt then
		local a, b, k = ramPose(os.clock() - ramAt)
		if a and b then
			ballCf = spotCFrame(cam, a):Lerp(spotCFrame(cam, b), k)
		else
			ramAt = nil
		end
	end
	-- Heavy, bouncy bob: the ball bounces and sways with each step.
	local speed = if hrp then Vector3.new(hrp.AssemblyLinearVelocity.X, 0, hrp.AssemblyLinearVelocity.Z).Magnitude else 0
	local walk = math.clamp(speed / Config.Movement.WalkSpeed, 0, 1.5)
	bobPhase += dt * C.CarryBobRate * math.max(walk, 0.01)
	local idle = math.sin(os.clock() * VM.IdleRate) * VM.IdleAmount
	local bob = Vector3.new(math.sin(bobPhase) * C.CarrySwayAmount * walk, -math.abs(math.sin(bobPhase)) * C.CarryBobAmount * walk + idle, 0)
	-- Turn lag, like the hammer's.
	local base = CameraController.baseCFrame() or cam.CFrame
	if lastCam then
		local rel = lastCam:ToObjectSpace(base)
		local rx, ry = rel:ToEulerAnglesYXZ()
		lag = (lag + Vector2.new(ry, rx)) * math.exp(-VM.TurnLagReturn * dt)
		local maxLag = VM.TurnLagMax * C.TurnLag
		lag = Vector2.new(math.clamp(lag.X, -maxLag, maxLag), math.clamp(lag.Y, -maxLag, maxLag))
	end
	lastCam = base
	local sway = CFrame.Angles(-lag.Y * 0.6 * C.TurnLag, -lag.X * 0.6 * C.TurnLag, 0)
	-- In from below (pickup) or out of the bottom (losing it).
	local rise = Vector3.new(0, -(1 - amount) * 2.4, 0)
	bm:PivotTo(cam.CFrame * sway * CFrame.new(bob + rise) * ballCf)
	if ballArt then
		local fuse = BombVisuals.myCarriedBomb()
		BombVisuals.poseArtBomb(ballArt, (bm.PrimaryPart :: BasePart).CFrame, os.clock(), fuse and fuse.Color, false, fuse ~= nil and fuse.Name == "Bomb", BombVisuals.fuseShare(fuse))
	end
end

function CarryView.isCarrying(): boolean
	return carrying
end

function CarryView.start()
	glowGui()
	RunService:BindToRenderStep("BR_CarryView", Enum.RenderPriority.Camera.Value + 3, step)
end

return CarryView
