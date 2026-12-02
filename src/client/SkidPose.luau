--!strict
-- Slide pose for any skidding character (players; bots don't skid yet): the lead leg goes straight
-- out in front, the other folds under, and the hips lean back. Own character: SkidClient calls
-- `set` on input (prediction) and lowers its HipHeight too, so the body really drops. Others: the
-- server's `skid` cue calls `set` (Fx). Their lowered root replicates as physics, and this pose bends
-- their legs to match. Same layering trick as SwingAnim: write Transform after the Animator.

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local P = Config.SkidPose

local SkidPose = {}

type Joint = { instance: Instance, rotation: CFrame, base: CFrame?, written: CFrame? }
type Entry = { weight: number, active: boolean, expiresAt: number, joints: { Joint } }

local posed: { [Model]: Entry } = {}

local function isJoint(i: Instance?): boolean
	return i ~= nil and (i:IsA("Motor6D") or i:IsA("AnimationConstraint"))
end

local function buildJoints(model: Model): { Joint }
	local joints: { Joint } = {}
	local function add(part: string, name: string, rotation: CFrame)
		local p = model:FindFirstChild(part)
		local j = p and p:FindFirstChild(name)
		if j and isJoint(j) then
			table.insert(joints, { instance = j, rotation = rotation, base = nil, written = nil })
		end
	end
	add("LowerTorso", "Root", CFrame.Angles(P.LeanBack, 0, 0))
	add("RightUpperLeg", "RightHip", CFrame.Angles(P.LeadHip, 0, 0))
	add("RightLowerLeg", "RightKnee", CFrame.Angles(P.LeadKnee, 0, 0))
	add("LeftUpperLeg", "LeftHip", CFrame.Angles(P.TrailHip, 0, 0))
	add("LeftLowerLeg", "LeftKnee", CFrame.Angles(P.TrailKnee, 0, 0))
	return joints
end

local function poseJoint(j: Joint, w: number)
	local inst = j.instance :: any
	local current: CFrame = inst.Transform
	local base = if j.written and j.base and current:FuzzyEq(j.written, 1e-4) then j.base else current
	-- Held outright (not added to the Animator's pose), so the walk cycle doesn't run mid-slide.
	local written = base:Lerp(j.rotation, w)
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

-- Start or stop the slide pose on `model`.
function SkidPose.set(model: Model, active: boolean)
	local entry = posed[model]
	if active then
		if not entry then
			entry = { weight = 0, active = true, expiresAt = 0, joints = buildJoints(model) }
			posed[model] = entry
		end
		entry.active = true
		-- Cap in case the stop cue is lost.
		entry.expiresAt = os.clock() + Config.Skid.MaxDuration + Config.Skid.ServerGrace + 0.25
	elseif entry then
		entry.active = false
	end
end

-- Eased 0..1 pose weight on `model` (SkidClient uses it to drop the HipHeight in step).
function SkidPose.weight(model: Model): number
	local entry = posed[model]
	if not entry then
		return 0
	end
	local w = entry.weight
	return w * w * (3 - 2 * w)
end

function SkidPose.start()
	RunService.PreSimulation:Connect(function(dt: number)
		local now = os.clock()
		for model, entry in posed do
			if not model.Parent then
				posed[model] = nil
				continue
			end
			if entry.active and now > entry.expiresAt then
				entry.active = false
			end
			local target = if entry.active then 1 else 0
			local step = dt / math.max(P.BlendTime, 1e-3)
			entry.weight = if target > entry.weight
				then math.min(target, entry.weight + step)
				else math.max(target, entry.weight - step)
			if entry.weight <= 0 then
				for _, j in entry.joints do
					unposeJoint(j)
				end
				posed[model] = nil
				continue
			end
			local w = SkidPose.weight(model)
			for _, j in entry.joints do
				if j.instance.Parent then
					poseJoint(j, w)
				end
			end
		end
	end)
end

return SkidPose
