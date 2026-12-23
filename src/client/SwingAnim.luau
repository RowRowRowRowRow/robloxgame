--!strict
-- Procedural two-handed hammer, played on every client for every hammer holder (players and bots).
-- No animation assets.
--
-- Ready stance: everyone holding a hammer (server tag "Hammer" on the hammer model) holds it in
-- both hands across the chest. The right arm and waist are posed from Config.Swing.Ready and held
-- outright, so the walk cycle doesn't swing the arms. The left hand is kept on the handle by an
-- IKControl aimed at an attachment on the handle, so it stays there through the whole swing.
--
-- Swing: ready -> raised overhead (ease out) -> smash down (accelerating) -> a beat on the ground ->
-- back to ready (ease in-out). Each joint's pitch/yaw/roll is interpolated between keyframes, so
-- the arc goes over the top instead of cutting through the body. Purely cosmetic: hits are decided
-- on the server.
--
-- Carry pose: the bomb carrier (server tag "BombCarrier") hugs the bomb in both arms instead; the
-- hammer is hidden then. Bomb Bash adds a shoulder ram on the waist over the carry pose.
--
-- Joints may be classic Motor6Ds or the newer AnimationConstraints (avatar joint upgrade); both
-- expose a writable `Transform`. The Animator writes Transform each frame before physics, so poses
-- are written in PreSimulation, after it.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local HammerFx = require(script.Parent.HammerFx)
local HammerMotion = require(script.Parent.HammerMotion)
local Performance = require(script.Parent.Performance)
local ShieldFx = require(script.Parent.ShieldFx)
local CameraController = require(script.Parent.CameraController)

local S = Config.Swing
local C = Config.CarryPose

local SwingAnim = {}

-- One joint we pose: remembers the pose under ours so we can tell whether the Animator rewrote it.
type Joint = {
	instance: Instance, -- Motor6D or AnimationConstraint
	base: CFrame?, -- Transform before ours, last frame
	written: CFrame?, -- what we wrote last frame
}

local function isJoint(i: Instance?): boolean
	return i ~= nil and (i:IsA("Motor6D") or i:IsA("AnimationConstraint"))
end

local function joint(i: Instance): Joint
	return { instance = i, base = nil, written = nil }
end

-- `build` turns the pose under ours (the Animator's, this frame) into the pose we write. If nothing
-- rewrote the joint since last frame (e.g. a bot with no animations playing), reuse the remembered
-- base so poses don't pile up frame after frame.
local function poseWith(j: Joint, build: (CFrame) -> CFrame)
	local inst = j.instance :: any
	local current: CFrame = inst.Transform
	local base = if j.written and j.base and current:FuzzyEq(j.written, 1e-4) then j.base else current
	local written = build(base)
	inst.Transform = written
	j.base, j.written = base, written
end

-- Put the joint back to the pose under ours, if we were the last to write it.
local function unpose(j: Joint)
	local inst = j.instance :: any
	if j.written and j.base and (inst.Transform :: CFrame):FuzzyEq(j.written, 1e-4) then
		inst.Transform = j.base
	end
	j.base, j.written = nil, nil
end

local function easeOutCubic(x: number): number
	return 1 - (1 - x) ^ 3
end

local function easeInQuad(x: number): number
	return x * x
end

local function easeInOutCubic(x: number): number
	return if x < 0.5 then 4 * x * x * x else 1 - (-2 * x + 2) ^ 3 / 2
end

----------------------------------------------------------------------------
-- Poses: { [jointKey]: Vector3 of degrees (pitch, yaw, roll) }

type Pose = { [string]: Vector3 }
local KEYS = { "Shoulder", "Elbow", "Wrist", "Waist" }

local function toPose(def: { [string]: { number } }): Pose
	local pose: Pose = {}
	for _, k in KEYS do
		local a = def[k]
		pose[k] = Vector3.new(a[1], a[2], a[3])
	end
	return pose
end

local READY, RAISED, SMASH = toPose(S.Ready), toPose(S.Raised), toPose(S.Smash)
local SLAM_RAISED, SLAM_SMASH = toPose(S.SlamRaised), toPose(S.SlamSmash)
local REST = toPose(S.Rest)

local function mix(a: Pose, b: Pose, k: number): Pose
	local out: Pose = {}
	for _, key in KEYS do
		out[key] = a[key]:Lerp(b[key], k)
	end
	return out
end

local function angles(v: Vector3): CFrame
	return CFrame.Angles(math.rad(v.X), math.rad(v.Y), math.rad(v.Z))
end

-- The swing's pose `t` seconds after it started; nil once it's back at ready.
function SwingAnim.poseAt(t: number): Pose?
	if t < 0 then
		return READY
	elseif t < S.WindupTime then
		return mix(READY, RAISED, easeOutCubic(t / S.WindupTime))
	elseif t < S.StrikeTime then
		return mix(RAISED, SMASH, easeInQuad((t - S.WindupTime) / (S.StrikeTime - S.WindupTime)))
	elseif t < S.StrikeTime + S.ImpactHold then
		return SMASH
	elseif t < S.RecoverTime then
		local from = S.StrikeTime + S.ImpactHold
		return mix(SMASH, READY, easeInOutCubic((t - from) / (S.RecoverTime - from)))
	end
	return nil
end

-- The slam's pose `t` seconds after the press: raised high over the head (back arched), held,
-- driven down deeper than a swing, a long beat on the ground, back to ready. nil once over.
function SwingAnim.slamPoseAt(t: number): Pose?
	if t < 0 then
		return READY
	elseif t < S.SlamRaiseTime then
		return mix(READY, SLAM_RAISED, easeOutCubic(t / S.SlamRaiseTime))
	elseif t < S.SlamHoldUntil then
		return SLAM_RAISED
	elseif t < S.SlamStrikeTime then
		return mix(SLAM_RAISED, SLAM_SMASH, easeInQuad((t - S.SlamHoldUntil) / (S.SlamStrikeTime - S.SlamHoldUntil)))
	elseif t < S.SlamStrikeTime + S.SlamImpactHold then
		return SLAM_SMASH
	elseif t < S.SlamRecoverTime then
		local from = S.SlamStrikeTime + S.SlamImpactHold
		return mix(SLAM_SMASH, READY, easeInOutCubic((t - from) / (S.SlamRecoverTime - from)))
	end
	return nil
end

----------------------------------------------------------------------------
-- Hammer holders

type Holder = {
	weight: number, -- 0..1 blend of the ready stance (eased in and out)
	joints: { [string]: Joint },
	ik: IKControl?,
	grip: Attachment?,
	trail: Trail?,
	mover: HammerMotion.Mover?, -- the hammer's own moving parts, if it has any
	rebind: boolean,
	root: Joint?, -- turned and lifted only by a hammer's own swing style
	skin: string?,
	hammer: Instance?,
	fadeParts: { BasePart }?, -- your own hammer's parts, faded in third person
	added: RBXScriptConnection?,
	moveAt: number?, -- when an idle hammer's moving parts are next due
	swingStartedAt: number?, -- os.clock() of the current swing
	slam: boolean, -- the current swing is a slam (its own, longer timeline)
	heldAt: number?, -- os.clock() at which it was stopped mid-swing (SwingAnim.hold)
	arms: string?, -- "rest" or "free" instead of the two-handed stance (SwingAnim.arms)
	restWeight: number?, -- 0..1 blend of the "rest" hold
}

local holders: { [Model]: Holder } = {}

local function findHolder(model: Model): Holder?
	local function find(part: string, name: string): Joint?
		local p = model:FindFirstChild(part)
		local j = p and p:FindFirstChild(name)
		return if j and isJoint(j) then joint(j) else nil
	end
	local shoulder = find("RightUpperArm", "RightShoulder")
	local elbow = find("RightLowerArm", "RightElbow")
	local wrist = find("RightHand", "RightWrist")
	local waist = find("UpperTorso", "Waist")
	if not shoulder or not elbow or not wrist or not waist then
		return nil -- R15 only
	end
	local holder: Holder = {
		weight = 0,
		joints = { Shoulder = shoulder, Elbow = elbow, Wrist = wrist, Waist = waist },
		ik = nil,
		grip = nil,
		trail = nil,
		mover = nil,
		rebind = false,
		root = find("LowerTorso", "Root"),
		skin = nil,
		hammer = nil,
		added = nil,
		swingStartedAt = nil,
		slam = false,
	}
	-- Left hand on the handle: a local IKControl (each client poses every character itself).
	local hammer = model:FindFirstChild("Hammer")
	local handle = hammer and hammer:FindFirstChild("Handle") :: BasePart?
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local upper, hand = model:FindFirstChild("LeftUpperArm"), model:FindFirstChild("LeftHand")
	if handle and humanoid and upper and hand then
		local grip = Instance.new("Attachment")
		grip.Name = "LeftGrip"
		-- Measured from the right hand, along the shaft (the pivot's Y; the handle's mesh may sit off its centre).
		grip.CFrame = handle.PivotOffset * CFrame.new(0, S.LeftGrip - Config.hammerHandleShift(), 0)
		grip.Parent = handle
		local ik = Instance.new("IKControl")
		ik.Name = "LeftHandOnHammer"
		ik.Type = Enum.IKControlType.Position
		ik.ChainRoot = upper :: BasePart
		ik.EndEffector = hand :: BasePart
		ik.Target = grip
		ik.Weight = 0
		ik.Parent = humanoid
		holder.ik, holder.grip = ik, grip
	end
	return holder
end

local function dropHolder(model: Model, holder: Holder)
	for _, j in holder.joints do
		unpose(j)
	end
	if holder.root then
		unpose(holder.root)
	end
	if holder.ik then
		holder.ik:Destroy()
	end
	if holder.grip then
		holder.grip:Destroy()
	end
	HammerFx.clear(holder.trail)
	if holder.added then
		holder.added:Disconnect()
	end
	holders[model] = nil
end

local function holderOf(model: Model): Holder?
	local holder = holders[model]
	if not holder then
		holder = findHolder(model)
		if holder then
			holders[model] = holder
		end
	end
	return holder
end

-- Start (or restart) a swing on `model`; `slam` plays the big overhead slam instead.
function SwingAnim.play(model: Model?, slam: boolean?)
	if not model or not model.Parent then
		return
	end
	local holder = holderOf(model)
	if not holder then
		return
	end
	holder.swingStartedAt = os.clock()
	holder.slam = slam == true
	holder.heldAt = nil
end

-- Stop `model`'s swing where it is, or let it go on from there (the tutorial stops time on a raised hammer).
function SwingAnim.hold(model: Model, on: boolean)
	local holder = holders[model]
	if not holder then
		return
	end
	if on then
		holder.heldAt = holder.heldAt or os.clock()
	elseif holder.heldAt then
		if holder.swingStartedAt then
			holder.swingStartedAt += os.clock() - holder.heldAt
		end
		holder.heldAt = nil
	end
end

-- True if `model` started a swing of the same kind (`slam` or not) within the last `window` seconds
-- (used to skip the server's echo of a swing the local player already animated on input; a
-- predicted slam the server turned into a normal swing, or the reverse, still gets replayed).
function SwingAnim.startedRecently(model: Model, window: number, slam: boolean?): boolean
	local holder = holders[model]
	local at = holder and holder.swingStartedAt
	return at ~= nil and os.clock() - at < window and holder.slam == (slam == true)
end

-- For the lobby stand's avatar, between its swings. "rest": the hammer out to the side in the right hand
-- (Config.Swing.Rest), the rest of the body left to the Animator. "free": the arms too, hammer still in hand, for an
-- emote. nil: the two-handed stance again.
function SwingAnim.arms(model: Model, how: string?)
	local holder = holderOf(model)
	if holder then
		holder.arms = how
	end
end

function SwingAnim.cancel(model: Model)
	local holder = holders[model]
	if holder then
		holder.swingStartedAt = nil
		HammerFx.clear(holder.trail)
	end
end

local function alive(model: Model): boolean
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0 and humanoid:GetState() ~= Enum.HumanoidStateType.Dead
end

-- Moving parts run on the hammers near the camera and in view, and on any that is swinging.
local function moves(model: Model, swinging: boolean): boolean
	local camera = workspace.CurrentCamera
	local root = model:FindFirstChild("HumanoidRootPart")
	if not camera or not root or not root:IsA("BasePart") then
		return false
	end
	local limits = Config.HammerSkins.Motion
	local far = if Performance.low() then limits.LowDistance else limits.Distance
	if (root.Position - camera.CFrame.Position).Magnitude >= (if swinging then limits.SwingDistance else far) then
		return false
	end
	if swinging then
		return true
	end
	local _, inView = camera:WorldToViewportPoint(root.Position)
	return inView
end

local function stepHolders(dt: number)
	for _, hammer in CollectionService:GetTagged("Hammer") do
		local model = hammer.Parent
		if model and model:IsA("Model") and not holders[model] and alive(model) then
			local holder = findHolder(model)
			if holder then
				holders[model] = holder
			end
		end
	end
	local now = os.clock()
	for model, holder in holders do
		local hammer = model:FindFirstChild("Hammer")
		if not model.Parent or not hammer or not alive(model) or (holder.hammer and holder.hammer ~= hammer) then
			dropHolder(model, holder) -- gone, disarmed or knocked out (the ragdoll takes over)
			continue
		end
		if not holder.hammer then
			holder.hammer = hammer
			holder.added = hammer.DescendantAdded:Connect(function(part)
				if part:IsA("BasePart") then
					holder.skin = nil -- repaint late replicated pieces
					holder.fadeParts = nil
				elseif part:IsA("Weld") then
					holder.rebind = true -- a moving part's weld came after the part
				end
			end)
		end
		local skin = HammerFx.skin(hammer)
		if skin ~= holder.skin then
			holder.trail = HammerFx.dress(hammer, skin)
			holder.rebind = true
			holder.skin = skin
		end
		if holder.rebind then
			holder.rebind = false
			holder.mover = HammerMotion.bind(hammer)
		end
		local hidden = model == Players.LocalPlayer.Character and CameraController.isFirstPersonActive()
		-- Your own hammer is faded so the big head doesn't block your view (others see it solid); in
		-- first person it's hidden (the viewmodel hammer is drawn instead).
		if model == Players.LocalPlayer.Character then
			local fade = if hidden then 1 else Config.Hammer.OwnFade -- shown again in menus (shoulder view)
			local parts = holder.fadeParts
			if not parts then
				parts = {}
				for _, part in hammer:GetDescendants() do
					if part:IsA("BasePart") then
						table.insert(parts, part)
					end
				end
				holder.fadeParts = parts
			end
			for _, part in parts do -- Roblox's camera resets these when it zooms, so check every frame
				if part.LocalTransparencyModifier ~= fade then
					part.LocalTransparencyModifier = fade
				end
			end
		end
		-- The carrier hugs the bomb instead (carry pose below); blend the stance out and back in.
		local free = holder.arms == "free"
		local target = if free or model:HasTag("BombCarrier") then 0 else 1
		if target == 0 and holder.swingStartedAt then
			SwingAnim.cancel(model)
		end
		local step = dt / math.max(S.HoldBlend, 1e-3)
		holder.weight = if target > holder.weight
			then math.min(target, holder.weight + step)
			else math.max(target, holder.weight - step)

		local pose: Pose = READY
		local swingT = if holder.swingStartedAt then (holder.heldAt or now) - holder.swingStartedAt else nil
		if swingT then
			local p = if holder.slam then SwingAnim.slamPoseAt(swingT) else SwingAnim.poseAt(swingT)
			if p then
				pose = p
			else
				holder.swingStartedAt = nil
			end
		end
		local rest = holder.restWeight or 0
		if holder.arms or rest > 0 then
			-- Also while the arms are free, so the one-handed hold fades straight into the emote and back.
			rest = if holder.arms then math.min(1, rest + step) else math.max(0, rest - step)
			holder.restWeight = rest
			rest = easeInOutCubic(rest)
			pose = mix(pose, REST, rest)
		end
		if hidden or target == 0 then
			HammerFx.clear(holder.trail)
		elseif holder.trail then
			local strikeFrom = if holder.slam then S.SlamHoldUntil else S.WindupTime
			local strikeTo = if holder.slam then S.SlamStrikeTime else S.StrikeTime
			local active = swingT ~= nil and swingT >= strikeFrom and swingT < strikeTo + Config.HammerSkins.TrailTail
			HammerFx.stroke(holder.trail, active, false)
		end

		-- The hammer's own swing style and moving parts (cosmetic; the strike times are the same for all).
		local flair = HammerMotion.NONE
		if holder.mover and not hidden and (target > 0 or free) then
			local still = ShieldFx.reducedMotion()
			if not still then
				flair = HammerMotion.flair(skin, holder.slam, swingT)
			end
			-- At rest they drift slowly: a few updates a second less than the screen's look the same, and every one
			-- moves each part's weld.
			local due = swingT ~= nil or now >= (holder.moveAt or 0)
			if due and moves(model, swingT ~= nil) then
				holder.moveAt = now + 1 / Config.HammerSkins.Motion.IdleRate
				local charge, kick = HammerMotion.phase(holder.slam, swingT)
				holder.mover.step(if still then 0 else now, charge, kick, math.rad(flair.roll))
			end
		end
		if holder.root then
			if flair ~= HammerMotion.NONE then
				local extra = CFrame.new(0, flair.hop, 0) * CFrame.Angles(0, math.rad(flair.yaw), 0)
				poseWith(holder.root, function(base)
					return extra * base
				end)
			elseif holder.root.written then
				unpose(holder.root)
			end
		end

		local w = holder.weight
		if w <= 0 then
			for _, j in holder.joints do
				unpose(j)
			end
		else
			local k = easeInOutCubic(w)
			for key, j in holder.joints do
				local held = angles(pose[key] + (if key == "Waist" then Vector3.new(-flair.lean, 0, flair.tilt) else Vector3.zero))
				local hold = if key == "Waist" then k * (1 - rest) else k
				poseWith(j, function(base)
					return base:Lerp(held, hold)
				end)
			end
		end
		if holder.ik then
			holder.ik.Weight = w * (1 - rest)
		end
	end
end

----------------------------------------------------------------------------
-- Carry pose: the bomb carrier hugs the heavy bomb in both arms and leans back. `weight` blends the
-- pose in and out so the arms don't snap. R15 only. pitch: about the joint's X (forward/up for
-- arms, back for the waist); yaw: about its Y (turns a forward-pointing arm across the body).
-- `hold`: replace the Animator's pose instead of adding to it, so the arms stay locked on the bomb
-- while walking, jumping or skidding.
type Posed = { joint: Joint, pitch: number, yaw: number, hold: boolean, waist: boolean }
type Carry = { weight: number, joints: { Posed }, root: BasePart?, phase: number, walk: number }
local carrying: { [Model]: Carry } = {}

-- Bomb Bash rams in progress: os.clock() each started.
local bashStartedAt: { [Model]: number } = {}

-- The shoulder ram's extra waist (pitch, yaw) in radians `t` seconds after the press; nil once over.
-- Load (twist away, rock back) -> ram (shoulder in, drive forward, accelerating) -> hold -> recover.
function SwingAnim.bashOffsetAt(t: number): (number?, number?)
	local loadT, ramT = C.BashLoadTime, C.BashRamTime
	local holdEnd = ramT + C.BashHold
	if t < 0 then
		return 0, 0
	elseif t < loadT then
		local k = easeOutCubic(t / loadT)
		return C.BashLoadPitch * k, C.BashLoadYaw * k
	elseif t < ramT then
		local k = easeInQuad((t - loadT) / (ramT - loadT))
		return C.BashLoadPitch + (C.BashRamPitch - C.BashLoadPitch) * k, C.BashLoadYaw + (C.BashRamYaw - C.BashLoadYaw) * k
	elseif t < holdEnd then
		return C.BashRamPitch, C.BashRamYaw
	elseif t < C.BashRecoverTime then
		local k = 1 - easeInOutCubic((t - holdEnd) / (C.BashRecoverTime - holdEnd))
		return C.BashRamPitch * k, C.BashRamYaw * k
	end
	return nil, nil
end

-- Start a Bomb Bash shoulder ram on `model` (a carrier; ignored otherwise).
function SwingAnim.playBash(model: Model?)
	if model and model.Parent then
		bashStartedAt[model] = os.clock()
	end
end

-- Stop a ram (the server cancelled the bash: stunned, dropped the bomb, ...).
function SwingAnim.stopBash(model: Model)
	bashStartedAt[model] = nil
end

-- True if `model` started a ram within the last `window` seconds (skips the echo of our own).
function SwingAnim.bashStartedRecently(model: Model, window: number): boolean
	local at = bashStartedAt[model]
	return at ~= nil and os.clock() - at < window
end

local function findCarryRig(model: Model): Carry?
	local joints: { Posed } = {}
	local function add(partName: string, jointName: string, pitch: number, yaw: number, hold: boolean)
		local part = model:FindFirstChild(partName)
		local j = part and part:FindFirstChild(jointName)
		if j and isJoint(j) then
			-- Own Joint records: the hammer stance's base/written bookkeeping stays separate.
			table.insert(joints, { joint = joint(j), pitch = pitch, yaw = yaw, hold = hold, waist = jointName == "Waist" })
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
	return { weight = 0, joints = joints, root = model:FindFirstChild("HumanoidRootPart") :: BasePart?, phase = 0, walk = 0 }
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
			bashStartedAt[model] = nil
			continue
		end
		local target = if model:HasTag("BombCarrier") then 1 else 0
		local step = dt / math.max(C.BlendTime, 1e-3)
		entry.weight = if target > entry.weight
			then math.min(target, entry.weight + step)
			else math.max(target, entry.weight - step)
		if entry.weight <= 0 then
			for _, p in entry.joints do
				unpose(p.joint)
			end
			carrying[model] = nil
			continue
		end
		local k = easeInOutCubic(entry.weight)
		-- Shoulder ram on top of the waist lean while a bash plays.
		local bashPitch, bashYaw = 0, 0
		local started = bashStartedAt[model]
		if started then
			local bp, by = SwingAnim.bashOffsetAt(os.clock() - started)
			if bp and by then
				bashPitch, bashYaw = bp, by
			else
				bashStartedAt[model] = nil
			end
		end
		-- The bomb's weight: a roll to each side and a dip on each step, eased in and out with speed.
		local v = if entry.root then entry.root.AssemblyLinearVelocity else Vector3.zero
		local grounded = math.abs(v.Y) < 4
		local pace = if grounded then math.clamp(Vector3.new(v.X, 0, v.Z).Magnitude / Config.Movement.WalkSpeed, 0, 1.3) else 0
		entry.walk += (pace - entry.walk) * (1 - math.exp(-8 * dt))
		entry.phase += dt * C.StepRate * math.max(entry.walk, 0.2)
		local heft = entry.walk * k
		local dip = -math.abs(math.sin(entry.phase)) * C.StepDip * heft
		local roll = CFrame.Angles(0, 0, math.sin(entry.phase) * C.StepRoll * heft)
		for _, p in entry.joints do
			if p.hold then
				local held = CFrame.Angles(0, p.yaw, 0) * CFrame.Angles(p.pitch, 0, 0)
				poseWith(p.joint, function(base)
					return base:Lerp(held, k)
				end)
			else
				local extraPitch = if p.waist then bashPitch else 0
				local extraYaw = if p.waist then bashYaw else 0
				local rotation = CFrame.Angles(0, p.yaw * k + extraYaw, 0) * CFrame.Angles(p.pitch * k + extraPitch + (if p.waist then dip else 0), 0, 0)
				if p.waist then
					rotation *= roll
				end
				poseWith(p.joint, function(base)
					return rotation * base
				end)
			end
		end
	end
end

function SwingAnim.start()
	-- After the Animator has written this frame's pose, before physics moves the limbs. The
	-- hammer stance runs first; the carry pose (when carrying, the stance has blended out) on top.
	RunService.PreSimulation:Connect(function(dt: number)
		stepHolders(dt)
		stepCarry(dt)
	end)
end

return SwingAnim
