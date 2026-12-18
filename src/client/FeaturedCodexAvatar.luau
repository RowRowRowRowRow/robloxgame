--!strict
-- Freeze a local copy. Rebuild the rest pose from rig attachments so a jump,
-- swing or crouch at spawn can't become the mannequin's permanent stance.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Preview = require(script.Parent.HammerPreview)
local HammerFx = require(script.Parent.HammerFx)
local F = Config.Progress.Featured
local S = F.Codex
local Avatar = {}

local function freeze(part: BasePart)
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.LocalTransparencyModifier = 0
end

function Avatar.hammer(source: Model?, length: number): Model
	local model = Preview.model(F.Item, source)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			freeze(d)
		end
	end
	local handle = model.PrimaryPart
	if handle then
		local size = handle.Size
		model:ScaleTo(model:GetScale() * length / math.max(size.X, size.Y, size.Z))
	end
	return model
end

local function pose(copy: Model, root: BasePart)
	local links: { [string]: { Attachment } } = {}
	local old: { [BasePart]: CFrame } = {}
	for _, body in copy:GetChildren() do
		if body:IsA("BasePart") then
			old[body] = body.CFrame
			for _, a in body:GetChildren() do
				if a:IsA("Attachment") and a.Name:match("RigAttachment$") then
					links[a.Name] = links[a.Name] or {}
					table.insert(links[a.Name], a)
				end
			end
		end
	end
	local placed: { [BasePart]: boolean } = {}
	local function align(body: BasePart)
		placed[body] = true
		for _, a in body:GetChildren() do
			local pair = links[a.Name]
			if pair and a:IsA("Attachment") then
				for _, b in pair do
					local limb = b.Parent :: BasePart
					if not placed[limb] then
						local turn = if limb.Name == "RightUpperArm" then S.Shoulder else CFrame.identity
						limb.CFrame = body.CFrame * a.CFrame * turn * b.CFrame:Inverse()
						align(limb)
					end
				end
			end
		end
	end
	align(root)
	-- Move hats and layered clothing with the body parts they were worn on.
	for _, accessory in copy:GetChildren() do
		if accessory:IsA("Accessory") then
			local handle = accessory:FindFirstChild("Handle")
			local weld = handle and handle:FindFirstChild("AccessoryWeld")
			if handle and handle:IsA("BasePart") and weld and weld:IsA("Weld") then
				local body = weld.Part1
				if body and old[body] then
					handle.CFrame = body.CFrame * old[body]:ToObjectSpace(handle.CFrame)
				end
			end
		end
	end
end

function Avatar.build(character: Model, parent: Model, at: CFrame, source: Model?): Model?
	local was = character.Archivable
	character.Archivable = true
	local copy = character:Clone()
	character.Archivable = was
	local root = copy:FindFirstChild("HumanoidRootPart")
	local hand = copy:FindFirstChild("RightHand") or copy:FindFirstChild("Right Arm")
	local foot = copy:FindFirstChild("RightFoot") or copy:FindFirstChild("Right Leg")
	if not root or not root:IsA("BasePart") or not hand or not hand:IsA("BasePart")
		or not foot or not foot:IsA("BasePart") then
		copy:Destroy()
		return nil
	end
	copy.Name = "Captain"
	for _, child in copy:GetChildren() do
		if child:IsA("Model") or child:IsA("Tool") or child:IsA("Folder") or child:IsA("ForceField") then
			child:Destroy()
		end
	end
	for _, d in copy:GetDescendants() do
		for _, tag in d:GetTags() do
			d:RemoveTag(tag)
		end
		if d:IsA("BasePart") then
			freeze(d)
			local hidden = d:GetAttribute("BR_GearHid")
			if typeof(hidden) == "number" then
				d.Transparency = hidden
			end
		elseif d:IsA("Humanoid") then
			d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			d.RequiresNeck, d.EvaluateStateMachine, d.AutoRotate = false, false, false
		elseif d:IsA("LuaSourceContainer") or d:IsA("Animator") or d:IsA("LayerCollector")
			or d:IsA("ProximityPrompt") or d:IsA("Highlight") or d:IsA("Light")
			or d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam") or d:IsA("Sound")
			or d:IsA("Constraint") or d:IsA("AnimationConstraint") or d:IsA("Motor6D") then
			d:Destroy()
		end
	end
	for _, tag in copy:GetTags() do
		copy:RemoveTag(tag)
	end
	copy.PrimaryPart = root
	copy:PivotTo(at)
	pose(copy, root)
	copy:PivotTo(at + Vector3.yAxis * (at.Position.Y - foot.Position.Y + foot.Size.Y / 2))
	local grip = hand:FindFirstChild("RightGripAttachment")
	local point = if grip and grip:IsA("Attachment") then grip.WorldPosition else hand.Position
	local hammer = Avatar.hammer(source, Config.Hammer.HandleLength * Config.Hammer.Scale)
	hammer:PivotTo(CFrame.new(point) * at.Rotation * S.Hold * CFrame.new(0, Config.hammerHandleShift(), 0))
	hammer.Parent = copy
	copy.Parent = parent
	HammerFx.dress(hammer, F.Item)
	return copy
end

return Avatar
