--!strict
-- First-person bomb carry (client-only, purely visual). While you carry the bomb in first person,
-- the camera holds the ball low in the bottom-right corner, cradled by your right gauntlet, with your
-- open left hand low in the bottom-left; the centre of the screen stays clear. Picking the bomb up
-- drops the hammer out of view, then the ball rises in (losing it plays the reverse). Your Bomb
-- Bash swings the left hand up and shoves it at the crosshair, landing on the server's resolve
-- (Config.Bash.Windup); a lock-on ring tightens round an enemy in reach.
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
-- The models: the ball with the right hand under it, and the open left hand. Each is built round
-- its own origin and moved with PivotTo.

local ballModel: Model? = nil
local leftModel: Model? = nil
local leftParts: { { part: BasePart, base: number } } = {} -- for the fade-in

-- The ball at the origin, emblem toward +Z (the camera); the right hand cradles it from below and
-- behind on the right, the forearm running off the bottom-right of the screen.
local function buildBall(): Model
	local m = Instance.new("Model")
	m.Name = "BR_CarryBall"
	local d = C.BallDiameter
	local r = d / 2
	local ball = part("Ball", Vector3.one * d, Color3.fromRGB(18, 18, 22), Enum.Material.Metal, m, CFrame.identity, Enum.PartType.Ball)
	ball.Reflectance = C.Reflectance
	m.PrimaryPart = ball
	local dressed = BombVisuals.dress(m, d)
	local bandCf, emblemCf = BombVisuals.dressCFrames(Vector3.zero, CFrame.identity, d)
	dressed.band.CFrame, dressed.emblem.CFrame = bandCf, emblemCf
	-- Right hand: a palm under the ball, fingers wrapping round its lower-left side (the side you see).
	part("RightPalm", Vector3.new(0.62, 0.2, 0.7), C.CarrierColor, Enum.Material.Metal, m,
		CFrame.new(r * 0.1, -r - 0.06, 0.2) * CFrame.Angles(0, 0, math.rad(-10)))
	for i, deg in { -160, -140, -120, -100 } do
		local a = math.rad(deg)
		local pos = Vector3.new(math.cos(a) * (r + 0.07), math.sin(a) * (r + 0.07), 0.38 - i * 0.12)
		local finger = part("RightFinger", Vector3.new(0.15, 0.42, 0.15), GUNMETAL, Enum.Material.Metal, m,
			CFrame.new(pos) * CFrame.Angles(0, 0, a))
		finger.Name = "RightFinger" .. i
	end
	local cuffCf = CFrame.new(r * 0.75, -r - 0.45, 0.75) * CFrame.Angles(math.rad(-35), 0, math.rad(25))
	part("RightCuff", Vector3.new(0.5, 0.14, 0.5), C.CarrierColor, Enum.Material.Neon, m, cuffCf)
	part("RightForearm", Vector3.new(0.46, 2.4, 0.46), C.CarrierColor, Enum.Material.Metal, m,
		cuffCf * CFrame.new(0, -1.25, 0))
	part("RightPlate", Vector3.new(0.5, 1.2, 0.2), GUNMETAL, Enum.Material.Metal, m, cuffCf * CFrame.new(0, -0.8, 0.22))
	return m
end

-- The left hand at its wrist (the origin): fingers along +Y, the palm facing -Z, the forearm running
-- back down -Y. Open and loosely spread, the fingers a little curled (a relaxed claw).
local function buildLeft(): Model
	local m = Instance.new("Model")
	m.Name = "BR_CarryLeft"
	local root = part("Wrist", Vector3.new(0.5, 0.18, 0.46), GUNMETAL, Enum.Material.Metal, m, CFrame.identity)
	m.PrimaryPart = root
	part("LeftPalm", Vector3.new(0.6, 0.62, 0.18), C.CarrierColor, Enum.Material.Metal, m, CFrame.new(0, 0.38, 0))
	for i, x in { -0.22, -0.075, 0.075, 0.22 } do
		local spread = math.rad(-x * 60) -- fanned out
		local base = CFrame.new(x, 0.7, 0) * CFrame.Angles(0, 0, spread)
		part("LeftFinger" .. i, Vector3.new(0.13, 0.3, 0.13), GUNMETAL, Enum.Material.Metal, m, base * CFrame.new(0, 0.15, 0))
		part("LeftTip" .. i, Vector3.new(0.12, 0.26, 0.12), GUNMETAL, Enum.Material.Metal, m,
			base * CFrame.new(0, 0.3, 0) * CFrame.Angles(math.rad(-35), 0, 0) * CFrame.new(0, 0.13, 0))
	end
	part("LeftThumb", Vector3.new(0.14, 0.4, 0.14), GUNMETAL, Enum.Material.Metal, m,
		CFrame.new(-0.36, 0.3, -0.05) * CFrame.Angles(0, 0, math.rad(50)))
	part("LeftCuff", Vector3.new(0.52, 0.14, 0.52), C.CarrierColor, Enum.Material.Neon, m, CFrame.new(0, -0.12, 0))
	part("LeftForearm", Vector3.new(0.48, 2.6, 0.48), C.CarrierColor, Enum.Material.Metal, m, CFrame.new(0, -1.45, 0))
	part("LeftPlate", Vector3.new(0.52, 1.4, 0.2), GUNMETAL, Enum.Material.Metal, m, CFrame.new(0, -1.0, 0.24))
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d ~= root then
			table.insert(leftParts, { part = d, base = d.Transparency })
		end
	end
	table.insert(leftParts, { part = root, base = 0 })
	return m
end

----------------------------------------------------------------------------
-- Screen placement: a point given in screen heights from an edge (or from the centre), at a depth,
-- as a camera-space position. The same offsets frame it the same at any aspect ratio.

type Spot = { anchor: string, x: number, y: number, depth: number, rot: Vector3, faceCam: boolean? }

local function camPoint(cam: Camera, s: Spot): Vector3
	local view = cam.ViewportSize
	local w, h = math.max(view.X, 1), math.max(view.Y, 1)
	local px, py
	if s.anchor == "left" then
		px, py = s.x * h, h - s.y * h
	elseif s.anchor == "right" then
		px, py = w - s.x * h, h - s.y * h
	else -- "centre": x right, y up
		px, py = w / 2 + s.x * h, h / 2 - s.y * h
	end
	local tanY = math.tan(math.rad(cam.FieldOfView) / 2)
	local d = s.depth
	return Vector3.new((px - w / 2) / (h / 2) * tanY * d, (h / 2 - py) / (h / 2) * tanY * d, -d)
end

local function spotCFrame(cam: Camera, s: Spot): CFrame
	local r = s.rot
	local p = camPoint(cam, s)
	-- faceCam: turned so its +Z (the ball's emblem) points straight back at the camera.
	local base = if s.faceCam then CFrame.lookAt(p, p * 2) else CFrame.new(p)
	return base * CFrame.Angles(math.rad(r.X), math.rad(r.Y), math.rad(r.Z))
end

-- Poses (rotations in degrees, pitch/yaw/roll).
local BALL_REST: Spot = { anchor = "right", x = C.BallFromRight, y = C.BallFromBottom, depth = C.BallDepth, rot = Vector3.new(0, 0, 0), faceCam = true }
local BALL_DIP: Spot = { anchor = "right", x = C.BallFromRight - 0.04, y = C.BallFromBottom - 0.09, depth = C.BallDepth, rot = Vector3.new(6, 0, -6), faceCam = true }
local LEFT_REST: Spot = { anchor = "left", x = C.LeftFromLeft, y = C.LeftFromBottom, depth = C.LeftDepth, rot = Vector3.new(-40, -20, -38) }
local LEFT_RAISED: Spot = { anchor = "centre", x = -0.22, y = -0.06, depth = 2.4, rot = Vector3.new(-25, -15, -35) }
local LEFT_SHOVE: Spot = { anchor = "centre", x = -0.09, y = -0.07, depth = 3.0, rot = Vector3.new(-55, -30, -8) }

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
-- Carry state: carrying or not, and when it last changed (drives both this view's transitions and
-- the hammer's, in ViewModel).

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
-- The shove (your Bomb Bash).

local shoveAt: number? = nil

-- The lock-on ring round an enemy in reach when you bash.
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

-- Your Bomb Bash pressed (Input): play the shove, and the lock-on ring.
function CarryView.shove()
	if not carrying then
		return
	end
	shoveAt = os.clock()
	if CameraController.isFirstPersonActive() then
		lockOn()
	end
end

-- The poses at `t` seconds into the shove: the ball's and the left hand's, as Spots to blend.
-- Returns nil when it's over.
local function shovePose(t: number): (Spot?, Spot?, number, Spot?, Spot?, number)
	local raise, strike = C.ShoveRaise, Config.Bash.Windup
	local holdEnd = strike + C.ShoveHold
	local endT = holdEnd + C.ShoveRecover
	if t < raise then
		local k = easeOut(t / raise)
		return BALL_REST, BALL_DIP, k, LEFT_REST, LEFT_RAISED, k
	elseif t < strike then
		return BALL_DIP, BALL_DIP, 1, LEFT_RAISED, LEFT_SHOVE, easeIn((t - raise) / (strike - raise))
	elseif t < holdEnd then
		return BALL_DIP, BALL_DIP, 1, LEFT_SHOVE, LEFT_SHOVE, 1
	elseif t < endT then
		local k = easeInOut((t - holdEnd) / C.ShoveRecover)
		return BALL_DIP, BALL_REST, k, LEFT_SHOVE, LEFT_REST, k
	end
	return nil, nil, 0, nil, nil, 0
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
	if leftModel then
		leftModel.Parent = nil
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
	BombVisuals.setHideOwn(fp and carrying) -- the real ball on your body would sit in your face
	local amount = ballIn()
	if not (fp and alive and inPlay) or amount <= 0 then
		hide()
		if not carrying then
			shoveAt = nil
		end
		return
	end
	local cam = camera :: Camera
	if not ballModel then
		ballModel = buildBall()
		leftModel = buildLeft()
	end
	local bm, lm = ballModel :: Model, leftModel :: Model
	bm.Parent, lm.Parent = folder, folder
	-- The left hand fades in as the ball rises.
	local fade = 1 - math.clamp(amount, 0, 1)
	for _, e in leftParts do
		e.part.Transparency = e.base + (1 - e.base) * fade
	end
	-- Shove or rest.
	local ballCf = spotCFrame(cam, BALL_REST)
	local leftCf = spotCFrame(cam, LEFT_REST)
	if shoveAt then
		local b0, b1, bk, l0, l1, lk = shovePose(os.clock() - shoveAt)
		if b0 and b1 and l0 and l1 then
			ballCf = spotCFrame(cam, b0):Lerp(spotCFrame(cam, b1), bk)
			leftCf = spotCFrame(cam, l0):Lerp(spotCFrame(cam, l1), lk)
		else
			shoveAt = nil
		end
	end
	-- Heavy, bouncy bob: the ball bounces and sways with each step, the left hand swings opposite.
	local speed = if hrp then Vector3.new(hrp.AssemblyLinearVelocity.X, 0, hrp.AssemblyLinearVelocity.Z).Magnitude else 0
	local walk = math.clamp(speed / Config.Movement.WalkSpeed, 0, 1.5)
	bobPhase += dt * C.CarryBobRate * math.max(walk, 0.01)
	local now = os.clock()
	local idle = math.sin(now * VM.IdleRate) * VM.IdleAmount
	local ballBob = Vector3.new(math.sin(bobPhase) * C.CarrySwayAmount * walk, -math.abs(math.sin(bobPhase)) * C.CarryBobAmount * walk + idle, 0)
	local leftBob = Vector3.new(-math.sin(bobPhase) * C.CarrySwayAmount * walk, -math.abs(math.cos(bobPhase)) * C.CarryBobAmount * 0.7 * walk + idle * 0.6, -math.sin(bobPhase) * 0.08 * walk)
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
	local leftRise = Vector3.new(0, -(1 - math.clamp(amount, 0, 1)) * 1.6, 0)
	bm:PivotTo(cam.CFrame * sway * CFrame.new(ballBob + rise) * ballCf)
	lm:PivotTo(cam.CFrame * sway * CFrame.new(leftBob + leftRise) * leftCf)
end

function CarryView.isCarrying(): boolean
	return carrying
end

function CarryView.start()
	RunService:BindToRenderStep("BR_CarryView", Enum.RenderPriority.Camera.Value + 3, step)
end

return CarryView
