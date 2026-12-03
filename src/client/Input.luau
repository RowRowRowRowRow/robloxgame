--!strict
-- Maps PC / gamepad / touch input to combat intents. The server validates everything.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local State = require(script.Parent.State)
local CameraController = require(script.Parent.CameraController)
local SkidClient = require(script.Parent.SkidClient)
local SwingAnim = require(script.Parent.SwingAnim)

local SwingRemote = Net.event("Combat_Swing")
local ParryRemote = Net.event("Combat_Parry")
local DashRemote = Net.event("Combat_Dash")

local player = Players.LocalPlayer
local DASH_FOV_PUSH = 3 -- degrees, for the dash's duration

local Input = {}

-- After a swing press you're committed for the wind-up: no swing, parry or dash.
local committedUntil = 0

-- True while the server says we're recovering (whiffed, or stunned by a parry).
local function recovering(): boolean
	return (State.cooldownReadyAt.Recovery or 0) > Workspace:GetServerTimeNow()
end

local function locked(): boolean
	return os.clock() < committedUntil or recovering()
end

-- Touch-only devices: the SKID button toggles the slide instead of being held.
local function touchOnly(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

local function root(): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function flat(v: Vector3): Vector3?
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-3 then f.Unit else nil
end

-- Aim where the camera looks on mouse/gamepad; where the character faces on touch.
local function aimDirection(): Vector3?
	local r = root()
	if not r then
		return nil
	end
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		return flat(r.CFrame.LookVector)
	end
	local camera = Workspace.CurrentCamera
	return if camera then flat(camera.CFrame.LookVector) else flat(r.CFrame.LookVector)
end

local function faceDirection(dir: Vector3)
	local r = root()
	if r then
		r.CFrame = CFrame.lookAt(r.Position, r.Position + dir)
	end
end

-- Combat actions apply in a match or in the practice room.
local function inPlay(): boolean
	return State.inMatch() or State.inPractice()
end

local function onSwing(_: string, inputState: Enum.UserInputState): Enum.ContextActionResult
	if inputState ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	if not inPlay() then
		return Enum.ContextActionResult.Pass
	end
	if locked() or SkidClient.isAirborne() then
		return Enum.ContextActionResult.Sink -- no swinging mid slide-jump: land first
	end
	SkidClient.stop(true) -- a swing ends the skid first: normal wind-up speed, no lunge
	local dir = aimDirection()
	if dir then
		faceDirection(dir) -- immediate visual feedback; the server uses the sent direction
	end
	-- Animate our own swing immediately when the server will accept it (live play, not carrying,
	-- off cooldown), so the hammer responds without waiting a round trip.
	local m = State.match
	local readyAt = State.cooldownReadyAt.Swing or 0
	local live = State.inPractice() or (m ~= nil and m.state == "Live")
		if live and not State.amCarrier() and Workspace:GetServerTimeNow() >= readyAt then
		SwingAnim.play(player.Character)
		committedUntil = os.clock() + Config.Combat.SwingWindup
	end
	SwingRemote:FireServer(dir)
	return Enum.ContextActionResult.Sink
end

local function onParry(_: string, inputState: Enum.UserInputState): Enum.ContextActionResult
	if inputState ~= Enum.UserInputState.Begin or not inPlay() then
		return Enum.ContextActionResult.Pass
	end
	if locked() or SkidClient.isAirborne() then
		return Enum.ContextActionResult.Sink -- no parrying mid slide-jump: land first
	end
	if SkidClient.isSkidding() then
		-- A parry now breaks the skid, but only if it looks usable; otherwise keep sliding.
		if (State.cooldownReadyAt.Parry or 0) > Workspace:GetServerTimeNow() then
			return Enum.ContextActionResult.Sink
		end
		SkidClient.stop(true)
	end
	ParryRemote:FireServer()
	return Enum.ContextActionResult.Sink
end

-- Hold to skid (touch: tap to toggle). A press starts a skid, or continues a slide-jump chain when
-- held through a landing or pressed just after it; a release ends a skid on the ground.
local function onSkid(_: string, inputState: Enum.UserInputState): Enum.ContextActionResult
	local toggle = touchOnly()
	if inputState ~= Enum.UserInputState.Begin then
		if not toggle then
			SkidClient.release() -- no-op when not skidding; mid-air the landing decides
		end
		return Enum.ContextActionResult.Pass
	end
	if not inPlay() then
		return Enum.ContextActionResult.Pass
	end
	if toggle and SkidClient.isSkidding() and not SkidClient.inLandWindow() then
		SkidClient.release() -- second tap: let go
		return Enum.ContextActionResult.Sink
	end
	local m = State.match
	if locked() or not (State.inPractice() or (m and m.state == "Live")) then
		return Enum.ContextActionResult.Sink
	end
	SkidClient.press() -- checks speed and cooldown, tells the server
	return Enum.ContextActionResult.Sink
end

local function onDash(_: string, inputState: Enum.UserInputState): Enum.ContextActionResult
	if inputState ~= Enum.UserInputState.Begin or not inPlay() then
		return Enum.ContextActionResult.Pass
	end
	if locked() then
		return Enum.ContextActionResult.Sink
	end
	SkidClient.stop(true) -- a dash ends the skid
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local moveDir = humanoid and flat(humanoid.MoveDirection)
	DashRemote:FireServer(moveDir or aimDirection())
	-- A short FOV push when the dash will be accepted (the carrier's Q is Fuse Burn instead).
	if not State.amCarrier() and (State.cooldownReadyAt.Dash or 0) <= Workspace:GetServerTimeNow() then
		CameraController.setFovPush(DASH_FOV_PUSH)
		task.delay(Config.Combat.DashDuration + 0.1, function()
			if not SkidClient.isSkidding() then -- a skid out of the dash keeps its own push
				CameraController.setFovPush(0)
			end
		end)
	end
	return Enum.ContextActionResult.Sink
end

function Input.start()
	ContextActionService:BindAction("BR_Swing", onSwing, true, Enum.UserInputType.MouseButton1, Enum.KeyCode.ButtonR2)
	ContextActionService:BindAction("BR_Parry", onParry, true, Enum.KeyCode.F, Enum.KeyCode.ButtonL2)
	ContextActionService:BindAction("BR_Dash", onDash, true, Enum.KeyCode.Q, Enum.KeyCode.ButtonX)
	ContextActionService:BindAction("BR_Skid", onSkid, true, Enum.KeyCode.LeftControl, Enum.KeyCode.C, Enum.KeyCode.ButtonB)

	ContextActionService:SetTitle("BR_Swing", "SWING")
	ContextActionService:SetTitle("BR_Parry", "PARRY")
	ContextActionService:SetTitle("BR_Dash", "DASH")
	ContextActionService:SetTitle("BR_Skid", "SKID")
	-- Carriers can't dash; the same key burns fuse for a sprint (the server decides which).
	local carrying = false
	State.changed.Event:Connect(function(kind: string)
		if kind ~= "bomb" and kind ~= "practice" then
			return
		end
		local now = State.amCarrier()
		if now ~= carrying then
			carrying = now
			ContextActionService:SetTitle("BR_Dash", if now then "BURN" else "DASH")
		end
	end)
	-- Touch button layout (ignored on non-touch devices).
	ContextActionService:SetPosition("BR_Swing", UDim2.new(1, -95, 1, -170))
	ContextActionService:SetPosition("BR_Parry", UDim2.new(1, -170, 1, -100))
	ContextActionService:SetPosition("BR_Dash", UDim2.new(1, -175, 1, -190))
	ContextActionService:SetPosition("BR_Skid", UDim2.new(1, -250, 1, -165)) -- left of PARRY, below-left of DASH
end

return Input
