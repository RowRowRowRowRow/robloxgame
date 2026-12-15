--!strict
-- Over-the-shoulder camera, always on: the mouse is locked to the screen centre, the character
-- always faces where the camera looks (so swings go where you aim), and the camera sits over the
-- right shoulder at a fixed zoom and field of view. There is no toggle. Touch-only devices keep the
-- default camera (still at the fixed zoom), because there the character's facing is the aim
-- (see Input.aimDirection).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local State = require(script.Parent.State)
local Controls = require(script.Parent.Controls)

local player = Players.LocalPlayer

local CameraController = {}

-- Impact freeze and shake (K.O.s, goals): applied after the camera has moved each frame, straight
-- to the camera, so they also work while dead or with the default camera.
local freezeUntil, freezeCFrame = 0, nil :: CFrame?
local shakeDegrees, shakeStart, shakeDuration = 0, 0, 0

-- A short camera kick (e.g. on a parry), added on top of the shoulder offset and eased out.
local kickOffset, kickStart, kickDuration = Vector3.zero, 0, 0

local function currentKick(): Vector3
	local t = (os.clock() - kickStart) / math.max(kickDuration, 1e-3)
	if t >= 1 then
		return Vector3.zero
	end
	return kickOffset * (1 - t) * (1 - t)
end

-- Extra field of view in degrees (e.g. while skidding), eased towards its target each frame.
local fovPush, fovPushTarget, lastFovTick = 0, 0, os.clock()
-- Extra camera distance in studs (e.g. pulled back while skidding), eased the same way.
local zoomPush, zoomPushTarget = 0, 0

local applied = false -- whether the lock is currently applied to the character/mouse

-- A committed swing holds the character's facing on its locked aim through the wind-up, so a camera
-- flick doesn't swing the hammer one way while the hit resolves another.
local holdDir: Vector3? = nil
local holdUntil = 0

local function supported(): boolean
	return not Controls.touch()
end

local function release(humanoid: Humanoid?)
	if applied then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		if humanoid then
			humanoid.AutoRotate = true
			humanoid.CameraOffset = Vector3.zero
		end
		applied = false
	end
end

-- Fixed zoom and field of view, re-applied in case anything else changes them.
local function applyZoomAndFov(camera: Camera?)
	-- Ease the pushes towards their targets (exponential, so they never overshoot).
	local now = os.clock()
	local ease = 1 - math.exp(-8 * math.min(now - lastFovTick, 0.1))
	fovPush += (fovPushTarget - fovPush) * ease
	zoomPush += (zoomPushTarget - zoomPush) * ease
	lastFovTick = now
	-- First-person zoom only while the camera is locked: with a menu or vote open (or dead) it
	-- drops back to the shoulder view, so Roblox's first-person camera can't re-lock the mouse.
	local d = if CameraController.isFirstPersonActive() then Config.Camera.FirstPersonDistance else Config.Camera.Distance + zoomPush
	if math.abs(player.CameraMaxZoomDistance - d) > 1e-3 or math.abs(player.CameraMinZoomDistance - d) > 1e-3 then
		-- Order matters: Min may not exceed Max.
		if d > player.CameraMaxZoomDistance then
			player.CameraMaxZoomDistance = d
			player.CameraMinZoomDistance = d
		else
			player.CameraMinZoomDistance = d
			player.CameraMaxZoomDistance = d
		end
	end
	local fov = Config.Camera.FieldOfView + fovPush
	if camera and math.abs(camera.FieldOfView - fov) > 1e-3 then
		camera.FieldOfView = fov
	end
end

local function update()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local camera = Workspace.CurrentCamera
	applyZoomAndFov(camera)
	local active = supported()
		and humanoid ~= nil
		and root ~= nil
		and camera ~= nil
		and humanoid.Health > 0
		and not GuiService.MenuIsOpen
		and not (player:GetAttribute("BR_Afk") and not State.inMatch() and not State.inPractice())
		-- Free the mouse so you can click a vote button. In practice the camera stays locked so you can
		-- keep training; hold the vote cursor key to free the mouse and vote.
		and not (State.voteOpen and (not State.inPractice() or UserInputService:IsKeyDown(Controls.input("VoteCursor"))))
		and not State.menuOpen -- a menu panel is open: free the mouse to click it
		and UserInputService:GetFocusedTextBox() == nil
	if not active then
		release(humanoid)
		if humanoid then
			-- Write the kick while it runs, then zero it once, so a stalled frame can't leave it stuck.
			local kick = currentKick()
			if kick ~= Vector3.zero or humanoid.CameraOffset ~= Vector3.zero then
				humanoid.CameraOffset = kick
			end
		end
		return
	end
	local h, r, cam = humanoid :: Humanoid, root :: BasePart, camera :: Camera
	-- Re-applied every frame: the default camera scripts reset MouseBehavior, and a respawn brings a new humanoid.
	UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	h.AutoRotate = false
	h.CameraOffset = (if CameraController.isFirstPerson() then Vector3.zero else Config.Camera.ShoulderOffset) + currentKick()
	local look = if holdDir and os.clock() < holdUntil then holdDir else cam.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude > 1e-3 then
		-- Rotate only; position and velocity (knockback, dashes) are left alone.
		r.CFrame = CFrame.lookAt(r.Position, r.Position + flat.Unit)
	end
	applied = true
end

-- Nudge the camera by `offset` (character space), easing back over `duration` seconds.
function CameraController.kick(offset: Vector3, duration: number)
	if not State.settings.shake then
		return -- the player turned camera shake off (menu settings)
	end
	kickOffset, kickStart, kickDuration = offset, os.clock(), duration
end

-- Keep the character facing `dir` (flat) for `duration` seconds, whatever the camera does.
function CameraController.holdFacing(dir: Vector3, duration: number)
	holdDir, holdUntil = dir, os.clock() + duration
end

-- Widen the field of view by `amount` degrees (0 to ease back to normal).
function CameraController.setFovPush(amount: number)
	fovPushTarget = math.clamp(amount, 0, 8)
end

-- Pull the camera back by `amount` studs (0 to ease back to normal).
function CameraController.setZoomPush(amount: number)
	zoomPushTarget = math.clamp(amount, 0, 6)
end

-- Hold the camera still for `duration` seconds (a few frames: an impact freeze).
function CameraController.freeze(duration: number)
	local camera = Workspace.CurrentCamera
	if camera then
		freezeUntil = os.clock() + duration
		freezeCFrame = camera.CFrame
	end
end

-- Random camera wobble of up to `degrees`, decaying over `duration` seconds, starting once any
-- freeze ends (a frozen frame, then the shake). A stronger shake replaces a weaker one still running.
function CameraController.shake(degrees: number, duration: number)
	if not State.settings.shake then
		return
	end
	local now = os.clock()
	local left = if shakeDuration > 0 then math.max(0, 1 - (now - shakeStart) / shakeDuration) else 0
	if degrees >= shakeDegrees * left * left then
		shakeDegrees, shakeStart, shakeDuration = degrees, math.max(now, freezeUntil), duration
	end
end

local baseCFrame: CFrame? = nil -- this frame's camera before the freeze and shake

local function postEffects()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	baseCFrame = camera.CFrame
	local now = os.clock()
	if freezeCFrame and now < freezeUntil then
		camera.CFrame = freezeCFrame
	else
		freezeCFrame = nil
	end
	if shakeDuration > 0 and now >= shakeStart then
		local t = (now - shakeStart) / shakeDuration
		if t < 1 then
			local m = math.rad(shakeDegrees) * (1 - t) * (1 - t)
			camera.CFrame *= CFrame.Angles((math.random() * 2 - 1) * m, (math.random() * 2 - 1) * m, (math.random() * 2 - 1) * m * 0.5)
		else
			shakeDuration = 0
		end
	end
end

-- First person (Settings > View, Config.Camera.FirstPerson): the camera in the head, the
-- viewmodel hammer drawn instead of your body. Not on touch-only devices (they keep the default camera).
function CameraController.isFirstPerson(): boolean
	return State.settings.firstPerson == true and supported()
end

-- First person and the camera lock is applied right now (not in a menu, a vote or dead).
function CameraController.isFirstPersonActive(): boolean
	return CameraController.isFirstPerson() and applied
end

-- The camera this frame before the impact freeze and shake (for viewmodel sway).
function CameraController.baseCFrame(): CFrame?
	return baseCFrame
end

function CameraController.isShiftLocked(): boolean
	return applied
end

function CameraController.start()
	-- Run right after the default camera has moved this frame.
	RunService:BindToRenderStep("BR_ShoulderCam", Enum.RenderPriority.Camera.Value + 1, update)
	RunService:BindToRenderStep("BR_CameraJuice", Enum.RenderPriority.Camera.Value + 2, postEffects)
end

return CameraController
