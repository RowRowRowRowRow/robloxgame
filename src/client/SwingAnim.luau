--!strict
-- Procedural hammer swing, played on every client for every swinging character (players and bots).
-- No animation assets: it bends the right shoulder and the waist for a quick wind-up, a fast
-- overhead smash with follow-through, and a recovery, and streaks a trail off the hammer head.
-- Purely cosmetic: hits are decided on the server.
--
-- Joints may be classic Motor6Ds or the newer AnimationConstraints (avatar joint upgrade); both
-- expose a writable `Transform`. The Animator writes Transform each frame before physics, so the
-- swing is layered on top of whatever pose is playing (idle, walk) in PreSimulation.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local S = Config.Swing
local C = Config.CarryPose

local SwingAnim = {}

-- One joint we pose: remembers the pose under ours so we can tell whether the Animator rewrote it.
type Joint = {
	instance: Instance, -- Motor6D or AnimationConstraint
	axis: Vector3, -- local axis for this joint's rotation
	base: CFrame?, -- Transform before our rotation, last frame
	written: CFrame?, -- what we wrote last frame
}

type Rig = {
	shoulder: Joint,
	waist: Joint?,
	trail: Trail?,
}

local playing: { [Model]: { startedAt: number, rig: Rig } } = {}

local function isJoint(i: Instance?): boolean
	return i ~= nil and (i:IsA("Motor6D") or i:IsA("AnimationConstraint"))
end

local function joint(i: Instance, axis: Vector3): Joint
	return { instance = i, axis = axis, base = nil, written = nil }
end

local function findRig(model: Model): Rig?
	-- R15 (Motor6D or AnimationConstraint)
	local upperArm = model:FindFirstChild("RightUpperArm")
	local shoulder = upperArm and upperArm:FindFirstChild("RightShoulder")
	local upperTorso = model:FindFirstChild("UpperTorso")
	local waist = upperTorso and upperTorso:FindFirstChild("Waist")
	if shoulder and isJoint(shoulder) then
		return {
			shoulder = joint(shoulder, Vector3.xAxis), -- +X pitches the arm forward and up
			waist = if waist and isJoint(waist) then joint(waist, Vector3.yAxis) else nil,
			trail = nil,
		}
	end
	-- R6: the shoulder's frame is turned 90 degrees, so its forward pitch is about Z
	local torso = model:FindFirstChild("Torso")
	local r6Shoulder = torso and torso:FindFirstChild("Right Shoulder")
	if r6Shoulder and isJoint(r6Shoulder) then
		return { shoulder = joint(r6Shoulder, Vector3.zAxis), waist = nil, trail = nil }
	end
	return nil
end

-- Trail between two attachments across the hammer head; only emits during the strike.
local function ensureTrail(model: Model): Trail?
	local hammer = model:FindFirstChild("Hammer")
	local head = hammer and hammer:FindFirstChild("Head") :: BasePart?
	if not head then
		return nil
	end
	local existing = head:FindFirstChild("SwingTrail") :: Trail?
	if existing then
		return existing
	end
	local a0 = Instance.new("Attachment")
	a0.Name = "TrailTop"
	a0.Position = Vector3.new(0, 0, -head.Size.Z / 2)
	a0.Parent = head
	local a1 = Instance.new("Attachment")
	a1.Name = "TrailBottom"
	a1.Position = Vector3.new(0, 0, head.Size.Z / 2)
	a1.Parent = head
	local trail = Instance.new("Trail")
	trail.Name = "SwingTrail"
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.12
	trail.Color = ColorSequence.new(Config.Palette.WarmWhite)
	trail.Transparency = NumberSequence.new(0.35, 1)
	trail.LightEmission = 0.5
	trail.FaceCamera = true
	trail.Enabled = false
	trail.Parent = head
	return trail
end

local function easeOutQuad(x: number): number
	return 1 - (1 - x) * (1 - x)
end

local function easeInCubic(x: number): number
	return x * x * x
end

local function easeInOutQuad(x: number): number
	return if x < 0.5 then 2 * x * x else 1 - (-2 * x + 2) ^ 2 / 2
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- Shoulder pitch and waist twist (radians) at `t` seconds into the swing; nil once finished.
function SwingAnim.poseAt(t: number): (number?, number)
	if t < 0 then
		return 0, 0
	elseif t < S.WindupTime then
		local k = easeOutQuad(t / S.WindupTime)
		return lerp(0, S.WindupAngle, k), lerp(0, S.WaistTwist, k)
	elseif t < S.StrikeTime then
		local k = easeInCubic((t - S.WindupTime) / (S.StrikeTime - S.WindupTime))
		return lerp(S.WindupAngle, S.StrikeAngle, k), lerp(S.WaistTwist, -S.WaistTwist, k)
	elseif t < S.RecoverTime then
		local k = easeInOutQuad((t - S.StrikeTime) / (S.RecoverTime - S.StrikeTime))
		return lerp(S.StrikeAngle, 0, k), lerp(-S.WaistTwist, 0, k)
	end
	return nil, 0
end

-- Rotate `j` by `angle` on top of its current pose. If nothing rewrote the joint since last
-- frame (e.g. a bot with no animations playing), reuse the remembered base so rotations
-- don't pile up frame after frame.
-- `build` turns the pose under ours (the Animator's, this frame) into the pose we write.
local function poseWith(j: Joint, build: (CFrame) -> CFrame)
	local inst = j.instance :: any
	local current: CFrame = inst.Transform
	local base = if j.written and j.base and current:FuzzyEq(j.written, 1e-4) then j.base else current
	local written = build(base)
	inst.Transform = written
	j.base, j.written = base, written
end

local function poseRotation(j: Joint, rotation: CFrame)
	poseWith(j, function(base)
		return rotation * base
	end)
end

local function pose(j: Joint, angle: number)
	poseRotation(j, CFrame.fromAxisAngle(j.axis, angle))
end

-- Put the joint back to the pose under ours, if we were the last to write it.
local function unpose(j: Joint)
	local inst = j.instance :: any
	if j.written and j.base and (inst.Transform :: CFrame):FuzzyEq(j.written, 1e-4) then
		inst.Transform = j.base
	end
	j.base, j.written = nil, nil
end

local function finish(model: Model)
	local entry = playing[model]
	if not entry then
		return
	end
	unpose(entry.rig.shoulder)
	if entry.rig.waist then
		unpose(entry.rig.waist)
	end
	if entry.rig.trail then
		entry.rig.trail.Enabled = false
	end
	playing[model] = nil
end

-- Start (or restart) a swing on `model`. `skip` jumps ahead in the animation (unused now: the
-- server announces every swing at the wind-up start, so everyone sees the full raise-and-hold).
function SwingAnim.play(model: Model?, skip: number?)
	if not model or not model.Parent then
		return
	end
	local entry = playing[model]
	local rig: Rig? = if entry then entry.rig else findRig(model)
	if not rig then
		return
	end
	rig.trail = rig.trail or ensureTrail(model)
	playing[model] = { startedAt = os.clock() - (skip or 0), rig = rig }
end

-- True if `model` started a swing within the last `window` seconds (used to skip the server's echo
-- of a swing the local player already animated on input).
function SwingAnim.startedRecently(model: Model, window: number): boolean
	local entry = playing[model]
	return entry ~= nil and os.clock() - entry.startedAt < window
end

-- Carry pose: the bomb carrier (server tag `BombCarrier`) hugs the heavy bomb in both arms and
-- leans back. `weight` blends the pose in and out so the arms don't snap. R15 only.
-- pitch: about the joint's X (forward/up for arms, back for the waist); yaw: about its Y (turns a
-- forward-pointing arm across the body). `hold`: replace the Animator's pose instead of adding to it,
-- so the arms stay locked on the bomb while walking, jumping or skidding.
type Posed = { joint: Joint, pitch: number, yaw: number, hold: boolean }
type Carry = { weight: number, joints: { Posed } }
local carrying: { [Model]: Carry } = {}

local function findCarryRig(model: Model): Carry?
	local joints: { Posed } = {}
	local function add(partName: string, jointName: string, pitch: number, yaw: number, hold: boolean)
		local part = model:FindFirstChild(partName)
		local j = part and part:FindFirstChild(jointName)
		if j and isJoint(j) then
			-- Own Joint records: the swing's base/written bookkeeping stays separate.
			table.insert(joints, { joint = joint(j, Vector3.xAxis), pitch = pitch, yaw = yaw, hold = hold })
		end
	end
	add("RightUpperArm", "RightShoulder", C.ShoulderAngle, C.ArmsIn, true)
	add("LeftUpperArm", "LeftShoulder", C.ShoulderAngle, -C.ArmsIn, true)
	add("RightLowerArm", "RightElbow", C.ElbowAngle, 0, true)
	add("LeftLowerArm", "LeftElbow", C.ElbowAngle, 0, true)
	add("RightHand", "RightWrist", 0, 0, true)
	add("LeftHand", "LeftWrist", 0, 0, true)
	add("UpperTorso", "Waist", C.WaistLean, 0, false)
	if #joints == 0 then
		return nil
	end
	return { weight = 0, joints = joints }
end

local function stepCarry(dt: number)
	for _, inst in CollectionService:GetTagged("BombCarrier") do
		if inst:IsA("Model") and not carrying[inst] then
			local entry = findCarryRig(inst)
			if entry then
				carrying[inst] = entry
			end
		end
	end
	for model, entry in carrying do
		if not model.Parent or not entry.joints[1].joint.instance.Parent then
			carrying[model] = nil
			continue
		end
		local target = if model:HasTag("BombCarrier") then 1 else 0
		local step = dt / math.max(C.BlendTime, 1e-3)
		entry.weight = if target > entry.weight
			then math.min(target, entry.weight + step)
			else math.max(target, entry.weight - step)
		if entry.weight <= 0 or playing[model] then
			-- Lowered (or mid-swing, which owns the shoulder): stop posing.
			for _, p in entry.joints do
				unpose(p.joint)
			end
			if entry.weight <= 0 then
				carrying[model] = nil
			end
			continue
		end
		local k = easeInOutQuad(entry.weight)
		for _, p in entry.joints do
			if p.hold then
				local held = CFrame.Angles(0, p.yaw, 0) * CFrame.Angles(p.pitch, 0, 0)
				poseWith(p.joint, function(base)
					return base:Lerp(held, k)
				end)
			else
				poseRotation(p.joint, CFrame.Angles(0, p.yaw * k, 0) * CFrame.Angles(p.pitch * k, 0, 0))
			end
		end
	end
end

function SwingAnim.start()
	-- After the Animator has written this frame's pose, before physics moves the limbs.
	RunService.PreSimulation:Connect(function(dt: number)
		stepCarry(dt)
		local now = os.clock()
		for model, entry in playing do
			if not model.Parent or not entry.rig.shoulder.instance.Parent then
				playing[model] = nil
				continue
			end
			local t = now - entry.startedAt
			local arm, twist = SwingAnim.poseAt(t)
			if arm == nil then
				finish(model)
				continue
			end
			pose(entry.rig.shoulder, arm)
			if entry.rig.waist then
				pose(entry.rig.waist, twist)
			end
			if entry.rig.trail then
				entry.rig.trail.Enabled = t >= S.WindupTime and t < S.StrikeTime + 0.04
			end
		end
	end)
end

return SwingAnim
