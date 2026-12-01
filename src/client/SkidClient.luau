--!strict
-- Predicted Skid driver for our own character. The server only validates and times it; we own our
-- physics, so we run MovementRules.skidStep each frame and apply it with a planar LinearVelocity
-- (XZ plane, so gravity, slopes and edges still work). Also poses a crouch for our own character.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local MovementRules = require(Shared.Rules.MovementRules)
local CameraController = require(script.Parent.CameraController)
local State = require(script.Parent.State)

local SkidRemote = Net.event("Move_Skid")
local SkidEndRemote = Net.event("Move_SkidEnd")

local player = Players.LocalPlayer
local cfg = Config.Skid

local FOV_PUSH = 6 -- degrees; the cap from the design contract
local POSE_TIME = 0.12 -- seconds to ease into / out of the crouch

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
-- Crouch pose (local only). Same layering trick as SwingAnim: write Transform after the Animator.

type Joint = { instance: Instance, offset: (number) -> CFrame, base: CFrame?, written: CFrame? }

local joints: { Joint } = {}
local poseWeight = 0

local function isJoint(i: Instance?): boolean
	return i ~= nil and (i:IsA("Motor6D") or i:IsA("AnimationConstraint"))
end

local function findJoint(model: Model, part: string, name: string, offset: (number) -> CFrame)
	local p = model:FindFirstChild(part)
	local j = p and p:FindFirstChild(name)
	if j and isJoint(j) then
		table.insert(joints, { instance = j, offset = offset, base = nil, written = nil })
	end
end

local function buildRig(model: Model)
	table.clear(joints)
	-- Hips drop and lean back; thighs kick forward and the knees fold so the feet slide ahead.
	findJoint(model, "LowerTorso", "Root", function(w)
		return CFrame.new(0, -0.7 * w, 0) * CFrame.Angles(0.3 * w, 0, 0)
	end)
	for _, side in { "Right", "Left" } do
		findJoint(model, side .. "UpperLeg", side .. "Hip", function(w)
			return CFrame.Angles(0.5 * w, 0, 0)
		end)
		findJoint(model, side .. "LowerLeg", side .. "Knee", function(w)
			return CFrame.Angles(-0.5 * w, 0, 0)
		end)
	end
end

local function poseJoint(j: Joint, w: number)
	local inst = j.instance :: any
	local current: CFrame = inst.Transform
	local base = if j.written and j.base and current:FuzzyEq(j.written, 1e-4) then j.base else current
	local written = j.offset(w) * base
	inst.Transform = written
	j.base, j.written = base, written
end

local function unposeJoint(j: Joint)
	local inst = j.instance :: any
	if j.written and j.base and (inst.Transform :: CFrame):FuzzyEq(j.written, 1e-4) then
		inst.Transform = j.base
	end
	j.base, j.written = nil, nil
end

local function updatePose(dt: number)
	if #joints == 0 then
		return
	end
	local target = if active then 1 else 0
	local step = dt / POSE_TIME
	poseWeight = if target > poseWeight then math.min(target, poseWeight + step) else math.max(target, poseWeight - step)
	if poseWeight <= 0 then
		for _, j in joints do
			unposeJoint(j)
		end
		table.clear(joints)
		return
	end
	-- Ease so the crouch snaps in and settles out.
	local w = poseWeight * poseWeight * (3 - 2 * poseWeight)
	for _, j in joints do
		if j.instance.Parent then
			poseJoint(j, w)
		end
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
	buildRig(character)
	CameraController.setFovPush(FOV_PUSH)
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
		updatePose(dt)
	end)
end

return SkidClient
