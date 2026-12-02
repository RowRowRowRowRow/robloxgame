--!strict
-- Predicted Skid driver for our own character. The server only validates and times it; we own our
-- physics, so we run MovementRules.skidStep each frame and apply it with a planar LinearVelocity
-- (XZ plane, so gravity, slopes and edges still work). SkidPose lowers the body.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local MovementRules = require(Shared.Rules.MovementRules)
local CameraController = require(script.Parent.CameraController)
local SkidPose = require(script.Parent.SkidPose)
local State = require(script.Parent.State)

local SkidRemote = Net.event("Move_Skid")
local SkidEndRemote = Net.event("Move_SkidEnd")

local player = Players.LocalPlayer
local cfg = Config.Skid

local FOV_PUSH = 6 -- degrees; the cap from the design contract
local ZOOM_OUT = Config.Camera.SkidZoomOut

type Vec = { X: number, Z: number }

local SkidClient = {}

local active = false
local speed = 0
local dir: Vec = { X = 0, Z = -1 }
local startedAt = 0
local lv: LinearVelocity? = nil
local rootPart: BasePart? = nil
local humanoidRef: Humanoid? = nil
local stateConn: RBXScriptConnection? = nil

----------------------------------------------------------------------------
-- Lower body: SkidPose bends the legs (on every client); here we also drop our own HipHeight
-- with the same eased weight, so the body really sits lower (it replicates as our root position).

local hipHumanoid: Humanoid? = nil
local hipModel: Model? = nil
local baseHipHeight = 0

local function updateHip()
	local humanoid, model = hipHumanoid, hipModel
	if not humanoid or not model then
		return
	end
	if not humanoid.Parent then
		hipHumanoid, hipModel = nil, nil
		return
	end
	local w = SkidPose.weight(model)
	humanoid.HipHeight = baseHipHeight - Config.SkidPose.HipDrop * w
	if w <= 0 and not active then
		humanoid.HipHeight = baseHipHeight
		hipHumanoid, hipModel = nil, nil
	end
end

----------------------------------------------------------------------------

local function flatVec(v: Vector3): Vec?
	local m = math.sqrt(v.X * v.X + v.Z * v.Z)
	if m < 1e-3 then
		return nil
	end
	return { X = v.X / m, Z = v.Z / m }
end

-- Camera look when the shoulder camera drives facing; otherwise (touch) the move direction.
local function wantedDir(humanoid: Humanoid): Vec?
	if CameraController.isShiftLocked() then
		local camera = Workspace.CurrentCamera
		if camera then
			return flatVec(camera.CFrame.LookVector)
		end
		return nil
	end
	return flatVec(humanoid.MoveDirection)
end

function SkidClient.isSkidding(): boolean
	return active
end

-- End the skid. The root keeps its horizontal velocity so momentum carries on.
-- `notifyServer` is false when the server is the one that ended it.
function SkidClient.stop(notifyServer: boolean)
	if not active then
		return
	end
	active = false
	if stateConn then
		stateConn:Disconnect()
		stateConn = nil
	end
	local root = rootPart
	if lv then
		lv:Destroy()
		lv = nil
	end
	if root and root.Parent then
		local v = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(dir.X * speed, v.Y, dir.Z * speed)
	end
	rootPart, humanoidRef = nil, nil
	CameraController.setFovPush(0)
	CameraController.setZoomPush(0)
	if hipModel then
		SkidPose.set(hipModel, false) -- eases out; updateHip restores the HipHeight with it
	end
	if notifyServer then
		SkidRemote:FireServer(false)
	end
end

-- Try to start a skid; true if it started (and the server was told).
function SkidClient.begin(): boolean
	if active then
		return true
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not character or not humanoid or not root or humanoid.Health <= 0 then
		return false
	end
	local now = Workspace:GetServerTimeNow()
	if (State.cooldownReadyAt.Skid or 0) > now then
		return false
	end
	local carrier = State.amCarrier()
	if carrier and not cfg.CarrierCanSkid then
		return false
	end

	-- Out of a dash: take over the dash velocity (it is what we are actually moving at).
	local kb = root:FindFirstChild("KnockbackVelocity") :: LinearVelocity?
	local vel = if kb then kb.VectorVelocity else root.AssemblyLinearVelocity
	local startDir = flatVec(vel)
	if not startDir then
		return false
	end
	local boostReady = (State.cooldownReadyAt.SkidBoost or 0) <= now
	local entry = MovementRules.skidEntry(math.sqrt(vel.X * vel.X + vel.Z * vel.Z), boostReady, carrier, cfg)
	if not entry then
		return false
	end
	if kb then
		kb:Destroy()
	end

	local attachment = root:FindFirstChild("SkidAttachment") :: Attachment?
	if not attachment then
		local a = Instance.new("Attachment")
		a.Name = "SkidAttachment"
		a.Parent = root
		attachment = a
	end
	local c = Instance.new("LinearVelocity")
	c.Name = "SkidVelocity"
	c.Attachment0 = attachment
	c.RelativeTo = Enum.ActuatorRelativeTo.World
	c.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	c.PrimaryTangentAxis = Vector3.xAxis
	c.SecondaryTangentAxis = Vector3.zAxis
	c.PlaneVelocity = Vector2.new(startDir.X * entry, startDir.Z * entry)
	c.MaxForce = math.huge
	c.Parent = root

	active, speed, dir, startedAt = true, entry, startDir, os.clock()
	lv, rootPart, humanoidRef = c, root, humanoid
	stateConn = humanoid.StateChanged:Connect(function(_, new)
		if new == Enum.HumanoidStateType.Jumping then
			SkidClient.stop(true)
		end
	end)
	SkidPose.set(character, true)
	if hipModel ~= character then
		hipHumanoid, hipModel, baseHipHeight = humanoid, character, humanoid.HipHeight
	end
	CameraController.setFovPush(FOV_PUSH)
	CameraController.setZoomPush(ZOOM_OUT)
	SkidRemote:FireServer(true)
	return true
end

function SkidClient.start()
	SkidEndRemote.OnClientEvent:Connect(function()
		SkidClient.stop(false)
	end)
	RunService.PreSimulation:Connect(function(dt: number)
		if active then
			local humanoid, root, c = humanoidRef, rootPart, lv
			if not humanoid or not root or not c or not root.Parent or not c.Parent or humanoid.Health <= 0 then
				SkidClient.stop(true)
			else
				local carrier = State.amCarrier()
				speed, dir = MovementRules.skidStep(speed, dir, wantedDir(humanoid), dt, carrier, cfg)
				if MovementRules.skidOver(speed, os.clock() - startedAt, cfg) then
					SkidClient.stop(true)
				else
					c.PlaneVelocity = Vector2.new(dir.X * speed, dir.Z * speed)
				end
			end
		end
		updateHip()
	end)
end

return SkidClient
