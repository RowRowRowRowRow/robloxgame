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
local PressSurface = require(Shared.PressSurface)

local P = Config.SkidPose

local SkidPose = {}

-- `leg`: folded by how far the body has actually dropped (see legWeight), not by the timer.
type Joint = { instance: Instance, rotation: CFrame, leg: boolean, base: CFrame?, written: CFrame? }
type Entry = {
	weight: number, -- eased in/out on a timer: the lean, and our own HipHeight drop
	active: boolean,
	expiresAt: number,
	standHeight: number, -- root height above the floor when standing
	joints: { Joint },
}

local posed: { [Model]: Entry } = {}

local function isJoint(i: Instance?): boolean
	return i ~= nil and (i:IsA("Motor6D") or i:IsA("AnimationConstraint"))
end

local function buildJoints(model: Model): { Joint }
	local joints: { Joint } = {}
	local function add(part: string, name: string, rotation: CFrame, leg: boolean)
		local p = model:FindFirstChild(part)
		local j = p and p:FindFirstChild(name)
		if j and isJoint(j) then
			table.insert(joints, { instance = j, rotation = rotation, leg = leg, base = nil, written = nil })
		end
	end
	add("LowerTorso", "Root", CFrame.Angles(P.LeanBack, 0, 0), false)
	add("RightUpperLeg", "RightHip", CFrame.Angles(P.LeadHip, 0, 0), true)
	add("RightLowerLeg", "RightKnee", CFrame.Angles(P.LeadKnee, 0, 0), true)
	add("LeftUpperLeg", "LeftHip", CFrame.Angles(P.TrailHip, 0, 0), true)
	add("LeftLowerLeg", "LeftKnee", CFrame.Angles(P.TrailKnee, 0, 0), true)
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

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

-- How far the legs fold, 0..1, from how far the root has really dropped towards the floor. The body
-- drops and rises through physics (and replication for other players), which lags any timer; tying
-- the legs to the real drop keeps the feet out of the floor on the way down and back up. They fold
-- slightly ahead of the drop (LegLead), so in between the feet sit above the floor, not in it.
-- nil when there's no floor close below (airborne).
local function legWeight(model: Model, entry: Entry, dt: number): number?
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil
	end
	rayParams.FilterDescendantsInstances = { model }
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -(entry.standHeight + 1), 0), PressSurface.params(root.Position) or rayParams)
	if not hit then
		return nil
	end
	-- PreSimulation runs before this frame's physics: when the body is falling (a HipHeight drop
	-- snaps it down fast), count where it will be after this step, so the legs aren't a frame late.
	local fall = math.min(root.AssemblyLinearVelocity.Y, 0) * dt * 1.5
	local drop = entry.standHeight - (root.Position.Y + fall - hit.Position.Y)
	return math.clamp(drop / (P.HipDrop * P.LegLead), 0, 1)
end

local function standHeight(model: Model): number
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	return (if humanoid then humanoid.HipHeight else 2) + (if root then root.Size.Y / 2 else 1)
end

-- Start or stop the slide pose on `model`.
function SkidPose.set(model: Model, active: boolean)
	local entry = posed[model]
	if active then
		if not entry then
			-- Created before SkidClient lowers our HipHeight, so this is the standing height.
			entry = {
				weight = 0,
				active = true,
				expiresAt = 0,
				standHeight = standHeight(model),
				joints = buildJoints(model),
			}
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
			local w = SkidPose.weight(model)
			-- Whichever is further along: the timer leads on the way down (our HipHeight drops before
			-- the body does), the real drop leads on the way up (the body rises after the timer ends).
			-- Fully blended in already: the legs are at their fold, no floor probe needed.
			local legs = if w >= 1 then 1 else math.max(legWeight(model, entry, dt) or 0, w)
			if entry.weight <= 0 and legs <= 0.01 then
				for _, j in entry.joints do
					unposeJoint(j)
				end
				posed[model] = nil
				continue
			end
			for _, j in entry.joints do
				if j.instance.Parent then
					poseJoint(j, if j.leg then legs else w)
				end
			end
		end
	end)
end

return SkidPose
