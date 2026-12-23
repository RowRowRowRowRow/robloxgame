--!strict
-- The stand's avatar: a copy of yours, only on your screen, that shows off the featured hammer. It keeps its joints,
-- so hats and hair stay on the head whatever it does. SwingAnim poses it like any hammer holder: the hammer's own
-- swing, moving parts and trail. Between swings it shows off with emotes, hammer in hand
-- (Config.Progress.Featured.Codex.Show).
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Preview = require(script.Parent.HammerPreview)
local HammerFx = require(script.Parent.HammerFx)
local ShieldFx = require(script.Parent.ShieldFx)
local SwingAnim = require(script.Parent.SwingAnim)
local F = Config.Progress.Featured
local S = F.Codex.Show
local Avatar = {}

local function ghost(part: BasePart, anchored: boolean)
	part.Anchored, part.Massless = anchored, true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.LocalTransparencyModifier = 0
end

-- The hammer in the right hand, held and welded as in a match (server/Combatant's mountHammer). An R6 body has no
-- hand and isn't posed: its hammer hangs from the fist, already out to the side (`still`).
local function mount(hand: BasePart, source: Model?, still: boolean): Model?
	local hammer = Preview.model(F.Item, source)
	local handle = hammer.PrimaryPart
	if not handle then
		hammer:Destroy()
		return nil
	end
	if not source then
		local size = handle.Size
		hammer:ScaleTo(hammer:GetScale() * Config.Hammer.HandleLength * Config.Hammer.Scale / math.max(size.X, size.Y, size.Z))
	end
	hammer.Name = "Hammer"
	local grip = if still then CFrame.new(0, -hand.Size.Y / 2, 0) * S.StillGrip else Config.Hammer.Grip
	hammer:PivotTo(hand.CFrame * grip * CFrame.new(0, Config.hammerHandleShift(), 0))
	for _, part in hammer:GetDescendants() do
		if part:IsA("BasePart") then
			ghost(part, false)
			local rig = part:GetAttribute("BR_RigPart")
			local moving = type(rig) == "string" and not rig:match("^head_") and not rig:match("^shaft_")
			local weld = Instance.new("Weld")
			weld.Name = if part == handle then "BR_GripWeld" elseif moving then "BR_RigWeld" else "Weld" -- HammerMotion moves two of them
			weld.Part0, weld.Part1 = if part == handle then hand else handle, part
			weld.C0 = (weld.Part0 :: BasePart).CFrame:ToObjectSpace(part.CFrame)
			weld.Parent = part
		end
	end
	hammer:SetAttribute("BR_HammerSkin", F.Item)
	return hammer
end

-- A Humanoid makes its torso solid once it's in the world (without a changed signal), and it stays off once cleared.
local function soften(copy: Model)
	for _, body in copy:GetChildren() do
		if body:IsA("BasePart") and body.CanCollide then
			body.CanCollide = false
		end
	end
end

-- Undo whatever the body was doing when it was copied: each limb back at rest on its joint. Layered clothing keeps the
-- shape of the pose it first shows up in.
local function settle(copy: Model, root: BasePart)
	local joints: { any } = {} -- Motor6Ds or AnimationConstraints: both have Part0, Part1, C0 and C1
	for _, d in copy:GetDescendants() do
		if d:IsA("Motor6D") or d:IsA("AnimationConstraint") then
			table.insert(joints, d)
		end
	end
	local placed: { [Instance]: boolean } = {}
	local function place(body: BasePart)
		placed[body] = true
		for _, joint in joints do
			local limb = joint.Part1
			if joint.Part0 == body and limb and not placed[limb] then
				limb.CFrame = body.CFrame * joint.C0 * joint.C1:Inverse()
				place(limb)
			end
		end
	end
	place(root)
end

-- Hold each hat, hair and piece of clothing on by its own attachment. The joint Roblox made for it (an AccessoryWeld
-- once, a RigidConstraint now) may not have arrived when the body is copied.
local function wear(copy: Model)
	local points: { [string]: Attachment } = {}
	for _, body in copy:GetChildren() do
		if body:IsA("BasePart") then
			for _, a in body:GetChildren() do
				if a:IsA("Attachment") then
					points[a.Name] = a
				end
			end
		end
	end
	for _, item in copy:GetChildren() do
		local handle = if item:IsA("Accessory") then item:FindFirstChild("Handle") else nil
		if not handle or not handle:IsA("BasePart") then
			continue
		end
		for _, a in handle:GetChildren() do
			local point = if a:IsA("Attachment") then points[a.Name] else nil
			if point and a:IsA("Attachment") then
				for _, d in handle:GetChildren() do
					if d:IsA("JointInstance") or d:IsA("RigidConstraint") then
						d:Destroy()
					end
				end
				local body = point.Parent :: BasePart
				handle.CFrame = body.CFrame * point.CFrame * a.CFrame:Inverse()
				local weld = Instance.new("Weld")
				weld.Name = "AccessoryWeld"
				weld.Part0, weld.Part1 = body, handle
				weld.C0, weld.C1 = point.CFrame, a.CFrame
				weld.Parent = handle
				break
			end
		end
	end
end

local function face(copy: Model, root: BasePart, home: CFrame, degrees: number)
	local from = home:ToObjectSpace(root.CFrame).Rotation
	local to = CFrame.Angles(0, math.rad(degrees), 0)
	if from:FuzzyEq(to, 1e-3) then
		return
	end
	local started = os.clock()
	repeat
		task.wait()
		local x = math.clamp((os.clock() - started) / S.TurnTime, 0, 1)
		root.CFrame = home * from:Lerp(to, x * x * (3 - 2 * x))
	until x >= 1 or not copy.Parent
end

-- Slide the right hand `studs` up the shaft from where it grips, over `seconds`: a long hammer is twirled from its
-- middle, or its head goes through the floor.
local function choke(copy: Model, studs: number, seconds: number)
	local hammer = copy:FindFirstChild("Hammer")
	local handle = if hammer and hammer:IsA("Model") then hammer.PrimaryPart else nil
	local weld = handle and handle:FindFirstChild("BR_GripWeld")
	if not handle or not weld or not weld:IsA("Weld") then
		return
	end
	local from, to = weld.C1.Position, handle.PivotOffset.UpVector * studs
	local started = os.clock()
	repeat
		task.wait()
		local x = math.clamp((os.clock() - started) / seconds, 0, 1)
		weld.C1 = CFrame.new(from:Lerp(to, x * x * (3 - 2 * x)))
	until x >= 1 or not copy.Parent
end

-- Swings and emotes in turn until the copy is destroyed. With reduced motion it only stands there.
local function perform(copy: Model, humanoid: Humanoid, root: BasePart, home: CFrame, deck: number)
	SwingAnim.arms(copy, "rest")
	local animator = Instance.new("Animator")
	animator.Parent = humanoid
	local tracks: { [string]: AnimationTrack } = {}
	local function track(id: string, priority: Enum.AnimationPriority): AnimationTrack
		if not tracks[id] then
			local animation = Instance.new("Animation")
			animation.AnimationId = id
			tracks[id] = animator:LoadAnimation(animation)
			tracks[id].Priority, tracks[id].Looped = priority, true
		end
		return tracks[id]
	end
	local function swing(slam: boolean)
		local s = Config.Swing
		local strike, over = if slam then s.SlamStrikeTime else s.StrikeTime, if slam then s.SlamRecoverTime else s.RecoverTime
		SwingAnim.play(copy, slam)
		task.wait(strike)
		local hammer = copy:FindFirstChild("Hammer")
		local head = hammer and hammer:FindFirstChild("Head", true)
		if slam and head and head:IsA("BasePart") then
			HammerFx.contact(Vector3.new(head.Position.X, deck + 0.5, head.Position.Z), copy, false) -- the hammer's slam effect
		end
		task.wait(over - strike)
	end
	track(S.Idle, Enum.AnimationPriority.Idle):Play()
	for _, act in S.Acts do
		if act.Emote then
			track(act.Emote, Enum.AnimationPriority.Action) -- starts loading it
		end
	end
	local n = 0
	while true do
		task.wait(S.Rest)
		if not copy:IsDescendantOf(Workspace) then
			return
		end
		soften(copy)
		if ShieldFx.reducedMotion() then
			continue
		end
		n = n % #S.Acts + 1
		local act = S.Acts[n]
		if act.Emote then
			local emote = track(act.Emote, Enum.AnimationPriority.Action)
			if emote.Length <= 0 then
				continue -- not loaded, or taken down by its creator: on to the next act
			end
			task.spawn(face, copy, root, home, act.Turn or 0)
			task.spawn(choke, copy, act.Choke or 0, S.TurnTime)
			SwingAnim.arms(copy, "free")
			emote:Play(S.Fade)
			task.wait(act.Time or emote.Length)
			emote:Stop(S.Fade)
			SwingAnim.arms(copy, "rest")
			task.spawn(choke, copy, 0, S.TurnTime)
			face(copy, root, home, 0)
		else
			SwingAnim.arms(copy, nil)
			face(copy, root, home, act.Turn or 0)
			for _ = 1, act.Swings or 1 do
				swing(act.Slam == true)
			end
			SwingAnim.arms(copy, "rest")
			face(copy, root, home, 0)
		end
	end
end

function Avatar.build(character: Model, parent: Model, at: CFrame, source: Model?): Model?
	local was = character.Archivable
	character.Archivable = true
	local copy = character:Clone()
	character.Archivable = was
	local root = copy:FindFirstChild("HumanoidRootPart")
	local humanoid = copy:FindFirstChildOfClass("Humanoid")
	local hand = copy:FindFirstChild("RightHand") or copy:FindFirstChild("Right Arm")
	local foot = copy:FindFirstChild("RightFoot") or copy:FindFirstChild("Right Leg")
	if not root or not root:IsA("BasePart") or not humanoid or not hand or not hand:IsA("BasePart")
		or not foot or not foot:IsA("BasePart") then
		copy:Destroy()
		return nil
	end
	copy.Name = "Captain"
	for _, child in copy:GetChildren() do
		if child:IsA("Model") or child:IsA("Tool") or child:IsA("Folder") or child:IsA("ForceField") then
			child:Destroy()
		elseif child.Name == "Hammer" then
			child.Name = "HammerItem" -- an avatar item by that name: SwingAnim takes "Hammer" for ours
		end
	end
	for _, tag in copy:GetTags() do
		copy:RemoveTag(tag)
	end
	for _, d in copy:GetDescendants() do
		for _, tag in d:GetTags() do
			d:RemoveTag(tag)
		end
		if d:IsA("BasePart") then
			ghost(d, d == root)
			local hidden = d:GetAttribute("BR_GearHid")
			if typeof(hidden) == "number" then
				d.Transparency = hidden
			end
		elseif d:IsA("AnimationConstraint") then
			d.Enabled, d.IsKinematic, d.Transform = true, true, CFrame.identity
		elseif d:IsA("Motor6D") then
			d.Transform = CFrame.identity
		elseif d:IsA("LuaSourceContainer") or d:IsA("Animator") or d:IsA("IKControl") or d:IsA("LayerCollector")
			or d:IsA("ProximityPrompt") or d:IsA("Highlight") or d:IsA("Light")
			or d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam") or d:IsA("Sound")
			-- Not RigidConstraint (it holds the hats on) or BallSocketConstraint (part of every joint).
			or (d:IsA("Constraint") and not d:IsA("RigidConstraint") and not d:IsA("BallSocketConstraint")) then
			d:Destroy()
		end
	end
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.RequiresNeck, humanoid.BreakJointsOnDeath, humanoid.AutoRotate = false, false, false
	humanoid.EvaluateStateMachine = false
	humanoid.MaxHealth, humanoid.Health = 100, 100 -- copied from a body that had just been knocked out

	-- Feet on the deck, measured on the body at rest: HipHeight is lower while its owner slides.
	copy.PrimaryPart = root
	root.CFrame = at * CFrame.new(S.Offset)
	settle(copy, root)
	local home = root.CFrame + Vector3.yAxis * (at.Position.Y - foot.Position.Y + foot.Size.Y / 2)
	root.CFrame = home
	settle(copy, root)
	wear(copy)
	local posed = humanoid.RigType == Enum.HumanoidRigType.R15
	local hammer = mount(hand, source, not posed)
	if hammer then
		hammer.Parent = copy
	end
	copy.Parent = parent
	task.delay(0.1, soften, copy)
	if posed then
		if hammer then
			hammer:AddTag("Hammer") -- SwingAnim takes it from here
		end
		task.spawn(perform, copy, humanoid, root, home, at.Position.Y)
	elseif hammer then
		HammerFx.dress(hammer, F.Item)
	end
	return copy
end

return Avatar
