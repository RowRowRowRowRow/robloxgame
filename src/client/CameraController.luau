--!strict
-- Over-the-shoulder camera, on in matches and practice (the lobby keeps the default camera): the mouse is locked to the screen centre, the character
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
local PressSurface = require(Shared.PressSurface)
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

-- In the lobby (not playing a match or practice, or the match is on its results screen) the camera
-- is Roblox's default third-person one with the mouse free; the shoulder lock and first person are
-- for play only.
local function inLobby(): boolean
	if State.inPractice() then
		return false
	end
	return not State.inMatch() or (State.match :: any).state == "Results"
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

-- The server stands you on a spawn facing the middle of the arena, but the camera kept looking wherever it did
-- before, and on mouse and gamepad it then turned your body to match: rounds opened facing a wall. So for a moment
-- after a kick-off, a goal reset, joining a running match or a new body, a jump in position (or the first sight of a body) turns the camera
-- to face the way the body was put down.
local seenRoot: BasePart? = nil
local seenAt: Vector3? = nil
local placedLook: Vector3?, placedTime = nil, 0
local faceUntil = 0
-- The touch camera (Follow) remembers its last view and turns to where you travelled: after a teleport it looked from
-- the lobby towards the arena, usually at the wall behind the spawn, and turned back there if only its CFrame was
-- changed. Taking the camera off it for a moment (Scriptable) clears that memory.
local faceLook: Vector3?, faceFrames = nil, 0

local function holdFace(camera: Camera)
	local look = faceLook
	if not look then
		return
	end
	if faceFrames <= 0 then
		faceLook = nil
		camera.CameraType = Enum.CameraType.Custom
		return
	end
	faceFrames -= 1
	camera.CameraType = Enum.CameraType.Scriptable
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	local focus = if head and head:IsA("BasePart") then head.Position else camera.Focus.Position
	local facing = CFrame.lookAt(Vector3.zero, look) * CFrame.Angles(math.rad(Config.Camera.FacePitch), 0, 0)
	local back = if CameraController.isFirstPerson() then Config.Camera.FirstPersonDistance else Config.Camera.Distance
	camera.CFrame = facing + focus - facing.LookVector * back
	camera.Focus = CFrame.new(focus)
end

-- Turn the view to look along `dir` (flat).
function CameraController.face(dir: Vector3)
	faceLook, faceFrames = dir, Config.Camera.FaceFrames
end

-- Roblox attaches the camera to a new body when its Humanoid arrives, but not while the camera is Scriptable
-- (holdFace, above). On a slow device the Humanoid can arrive in just that moment: the camera then stayed on the old
-- body, on the floor where it fell, while you played on from there. So attach it ourselves whenever it isn't.
local function followBody(camera: Camera, humanoid: Humanoid)
	if camera.CameraSubject ~= humanoid then
		camera.CameraSubject = humanoid
	end
end

local function faceAsPlaced(root: BasePart)
	local now = os.clock()
	if root ~= seenRoot then
		seenRoot, seenAt = root, nil
		faceUntil = now + Config.Camera.FaceWindow
	end
	local at = root.Position
	if seenAt == nil or (at - seenAt).Magnitude > Config.Camera.FaceJump then
		placedLook, placedTime = root.CFrame.LookVector, now -- read before the shoulder camera turns the body
	end
	seenAt = at
	local look = placedLook
	-- The placing and the news of it (Match_State) arrive in either order: allow a short gap.
	if look and now < faceUntil and now - placedTime < Config.Camera.FaceGap and (State.inMatch() or State.inPractice()) then
		placedLook = nil
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude > 1e-3 then
			faceLook, faceFrames = flat, Config.Camera.FaceFrames
		end
	end
end

local shoulder = 1
local function update(dt: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local camera = Workspace.CurrentCamera
	applyZoomAndFov(camera)
	if camera then
		if humanoid then
			followBody(camera, humanoid)
		end
		if root then
			faceAsPlaced(root)
		end
		holdFace(camera)
	end
	local active = supported()
		and humanoid ~= nil
		and root ~= nil
		and camera ~= nil
		and humanoid.Health > 0
		and not inLobby()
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
	local params = PressSurface.params(r.Position)
	local offset = Config.Camera.ShoulderOffset
	if params and not CameraController.isFirstPerson() then
		local p = Config.Presses
		local focus = r.Position + Vector3.yAxis * r.Size.Y / 2
		local side = cam.CFrame.RightVector * offset.X + Vector3.yAxis * offset.Y
		local back = -cam.CFrame.LookVector * (Config.Camera.Distance + zoomPush)
		if Workspace:Spherecast(focus, p.CameraRadius, side, params)
			or Workspace:Spherecast(focus, p.CameraRadius, side + back, params) then
			shoulder = 0
		else
			shoulder += (1 - shoulder) * (1 - math.exp(-p.ShoulderEase * dt))
		end
		offset *= shoulder
	else
		shoulder = 1
	end
	h.CameraOffset = (if CameraController.isFirstPerson() then Vector3.zero else offset) + currentKick()
	local look = if holdDir and os.clock() < holdUntil then holdDir else cam.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude > 1e-3 then
		-- Rotate only; position and velocity (knockback, dashes) are left alone. And only when it has turned: placing
		-- the body moves everything it wears.
		local now = r.CFrame
		if now.LookVector:Dot(flat.Unit) < 0.999999 or now.UpVector.Y < 0.999999 then
			r.CFrame = CFrame.lookAt(r.Position, r.Position + flat.Unit)
		end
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

-- Do not feed the temporary near-wall position back into Roblox's camera input.
local restoreCamera: CFrame? = nil
local function beforeCamera()
	local camera = Workspace.CurrentCamera
	if restoreCamera and camera then
		camera.CFrame = restoreCamera
	end
	restoreCamera = nil
end

local function postEffects()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	-- Also guard touch and the first frame of a turn. Cast from the body,
	-- before the shoulder offset, even if the collision parts are transparent.
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root and not CameraController.isFirstPersonActive() then
		local params = PressSurface.params(root.Position)
		if params then
			local focus = root.Position + Vector3.yAxis * root.Size.Y / 2
			local original = camera.CFrame
			local delta = original.Position - focus
			local p = Config.Presses
			local function obstruction(offset: Vector3): RaycastResult?
				if offset.Magnitude == 0 then
					return nil
				end
				return Workspace:Spherecast(focus, p.CameraRadius, offset, params) or Workspace:Raycast(focus, offset, params)
			end
			if delta.Magnitude < p.CameraClose or obstruction(delta) then
				local back = -original.LookVector * (Config.Camera.Distance + zoomPush)
				local hit = obstruction(back)
				local distance = if hit then math.max(0, hit.Distance - p.SurfacePadding) else back.Magnitude
				local offset = back.Unit * distance
				restoreCamera = original
				camera.CFrame = original.Rotation + focus + offset
				if distance < p.CameraClose then
					-- With the player's back flush against a side, shortening
					-- the boom alone would put the camera inside their head.
					local up = Vector3.yAxis * (p.CameraLift * (1 - distance / p.CameraClose))
					local raised = offset + up
					if not obstruction(raised) then
						-- Over the head, still looking where you aim.
						camera.CFrame = original.Rotation + focus + raised
					end
				end
			end
		end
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
	return State.settings.firstPerson == true and supported() and not inLobby()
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
	local lastState: string? = nil
	local wasIn = false
	State.changed.Event:Connect(function(kind: string)
		if kind == "match" then
			local state = State.match and State.match.state
			local inMatch = State.inMatch()
			if (state ~= lastState and (state == "Countdown" or state == "GoalPause")) or (inMatch and not wasIn) then
				faceUntil = os.clock() + Config.Camera.FaceWindow
			end
			lastState, wasIn = state, inMatch
		elseif kind == "practice" then
			faceUntil = os.clock() + Config.Camera.FaceWindow
		end
	end)
	RunService:BindToRenderStep("BR_CameraRestore", Enum.RenderPriority.Camera.Value - 1, beforeCamera)
	-- Run right after the default camera has moved this frame.
	RunService:BindToRenderStep("BR_ShoulderCam", Enum.RenderPriority.Camera.Value + 1, update)
	RunService:BindToRenderStep("BR_CameraJuice", Enum.RenderPriority.Camera.Value + 2, postEffects)
end

return CameraController
