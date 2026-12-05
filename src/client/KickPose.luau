--!strict
-- Wall-kick pose for any character: one leg driven straight back (the foot that pushed off the
-- wall), the other knee tucked up, the free arm flung up and the body tucked forward, for
-- Config.WallKick.PoseTime. Own character: WallKick plays it on the press (prediction). Others: the
-- server's `wallKick` cue (Fx). Same layering trick as SkidPose: written over the Animator's pose.

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local KickPose = {}

local BLEND_IN = 0.05
local BLEND_OUT = 0.18

type Joint = { instance: Instance, rotation: CFrame }
type Entry = { startedAt: number, joints: { Joint } }

local posed: { [Model]: Entry } = {}

local function isJoint(i: Instance?): boolean
	return i ~= nil and (i:IsA("Motor6D") or i:IsA("AnimationConstraint"))
end

local function buildJoints(model: Model): { Joint }
	local joints: { Joint } = {}
	local function add(part: string, name: string, x: number, y: number, z: number)
		local p = model:FindFirstChild(part)
		local j = p and p:FindFirstChild(name)
		if j and isJoint(j) then
			table.insert(joints, { instance = j, rotation = CFrame.Angles(math.rad(x), math.rad(y), math.rad(z)) })
		end
	end
	add("LowerTorso", "Root", -18, 0, 0) -- tucked forward
	add("RightUpperLeg", "RightHip", -55, 0, 0) -- the pushing leg, driven back
	add("RightLowerLeg", "RightKnee", -10, 0, 0)
	add("LeftUpperLeg", "LeftHip", 85, 0, 0) -- knee tucked up
	add("LeftLowerLeg", "LeftKnee", -110, 0, 0)
	add("LeftUpperArm", "LeftShoulder", 120, 0, -25) -- free arm flung up (the right holds the hammer)
	return joints
end

-- Play (or restart) the kick-off pose on `model`.
function KickPose.play(model: Model?)
	if not model or not model.Parent then
		return
	end
	posed[model] = { startedAt = os.clock(), joints = buildJoints(model) }
end

-- 0..1: eased in fast, held, eased out over the end of PoseTime.
local function weightAt(t: number): number
	local total = Config.WallKick.PoseTime
	local w
	if t < BLEND_IN then
		w = t / BLEND_IN
	elseif t > total - BLEND_OUT then
		w = (total - t) / BLEND_OUT
	else
		w = 1
	end
	w = math.clamp(w, 0, 1)
	return w * w * (3 - 2 * w)
end

function KickPose.start()
	-- After the Animator (PreSimulation runs once it has written this frame's pose).
	RunService.PreSimulation:Connect(function()
		local now = os.clock()
		for model, entry in posed do
			local t = now - entry.startedAt
			if not model.Parent or t >= Config.WallKick.PoseTime then
				posed[model] = nil
				continue
			end
			local w = weightAt(t)
			for _, j in entry.joints do
				if j.instance.Parent then
					local inst = j.instance :: any
					inst.Transform = (inst.Transform :: CFrame):Lerp(j.rotation, w)
				end
			end
		end
	end)
end

return KickPose
