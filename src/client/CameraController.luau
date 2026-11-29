--!strict
-- Shift lock on by default: the mouse is locked to the screen centre, the character always faces
-- where the camera looks (so swings go where you aim), and the camera sits over the right shoulder.
-- Shift toggles it. Touch-only devices keep the default camera, because there the character's
-- facing is the aim (see Input.aimDirection).

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local State = require(script.Parent.State)

local player = Players.LocalPlayer

local CameraController = {}

local wanted = Config.Camera.ShiftLockByDefault
local applied = false -- whether the lock is currently applied to the character/mouse

local function supported(): boolean
	return not (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled)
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

local function update()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local camera = Workspace.CurrentCamera
	local active = wanted
		and supported()
		and humanoid ~= nil
		and root ~= nil
		and camera ~= nil
		and humanoid.Health > 0
		and not GuiService.MenuIsOpen
		and not State.voteOpen -- free the mouse so you can click a vote button
		and UserInputService:GetFocusedTextBox() == nil
	if not active then
		release(humanoid)
		return
	end
	local h, r, cam = humanoid :: Humanoid, root :: BasePart, camera :: Camera
	-- Re-applied every frame: the default camera scripts reset MouseBehavior, and a respawn brings a new humanoid.
	UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	h.AutoRotate = false
	h.CameraOffset = Config.Camera.ShoulderOffset
	local look = cam.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude > 1e-3 then
		-- Rotate only; position and velocity (knockback, dashes) are left alone.
		r.CFrame = CFrame.lookAt(r.Position, r.Position + flat.Unit)
	end
	applied = true
end

local function onToggle(_: string, inputState: Enum.UserInputState): Enum.ContextActionResult
	if inputState == Enum.UserInputState.Begin then
		wanted = not wanted
	end
	return Enum.ContextActionResult.Pass
end

function CameraController.isShiftLocked(): boolean
	return applied
end

function CameraController.start()
	-- Run right after the default camera has moved this frame.
	RunService:BindToRenderStep("BR_ShiftLock", Enum.RenderPriority.Camera.Value + 1, update)
	ContextActionService:BindAction("BR_ToggleShiftLock", onToggle, false, Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift)
end

return CameraController
