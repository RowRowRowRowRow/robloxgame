--!strict
-- The contestant gear (docs/CHARACTER_ART.md "Gear v3"; 2026-12-12 evening sprint, part 6): the armour
-- (suit shells, pads, gloves, knees, boots, helmet) on every combatant, players and bots, in their
-- side's colour. Loaded once (Config.Gear.ArmorId; it imports at true size, plain grey), coloured by
-- the name suffix (_Team / _White / _dark / _steel / _rubber), then for each character every piece
-- is fitted to its R15 body part and welded on: the art was built round the default blocky R15 body
-- (Config.Gear.Rest, each part's rest frame and size relative to the armour model's pivot), and a
-- piece is scaled per axis by its host part's size over that rest size, so it follows slimmer or
-- bulkier avatars. Visual only: massless, no collision, touch or queries. Without the asset (or on
-- a non-R15 body) the character simply plays without gear.

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)

local Gear = {}

local G = Config.Gear
local M = Enum.Material
-- Name suffix -> colour and material (nil colour: the side colour, set per character).
local FINISH: { [string]: { any } } = {
	Team = { false, M.SmoothPlastic },
	White = { Color3.fromRGB(242, 235, 221), M.SmoothPlastic },
	dark = { Color3.fromRGB(37, 44, 56), M.Metal },
	steel = { Color3.fromRGB(65, 75, 91), M.Metal },
	rubber = { Color3.fromRGB(20, 23, 30), M.Fabric },
}
-- Piece -> the R15 part it rides on.
local HOST: { [string]: string } = {
	Helmet = "Head",
	Torso = "UpperTorso", Chest = "UpperTorso", Pack = "UpperTorso",
	Belt = "LowerTorso", ShortsL = "LowerTorso", ShortsR = "LowerTorso",
	PadL = "LeftUpperArm", PadR = "RightUpperArm", SleeveL = "LeftUpperArm", SleeveR = "RightUpperArm",
	ForearmL = "LeftLowerArm", ForearmR = "RightLowerArm",
	GloveL = "LeftHand", GloveR = "RightHand",
	ThighL = "LeftUpperLeg", ThighR = "RightUpperLeg",
	KneeL = "LeftLowerLeg", KneeR = "RightLowerLeg", ShinL = "LeftLowerLeg", ShinR = "RightLowerLeg",
	BootL = "LeftFoot", BootR = "RightFoot",
}

type Piece = { part: BasePart, host: string, offset: CFrame, team: boolean }
local pieces: { Piece }? = nil

-- Load and prepare the armour (yields). Safe to call once at server start; no-op if disabled.
function Gear.load()
	if not G.Enabled or G.ArmorId == 0 then
		return
	end
	local ok, res = pcall(function()
		return InsertService:LoadAsset(G.ArmorId)
	end)
	if not ok then
		warn(("[BombRush] armour %d failed to load: %s (playing without gear)"):format(G.ArmorId, tostring(res)))
		return
	end
	local container = res :: Instance
	local model = (container:FindFirstChildWhichIsA("Model") or container) :: Instance
	local pivot = if model:IsA("Model") then model:GetPivot() else CFrame.identity
	local list: { Piece } = {}
	for _, d in model:GetDescendants() do
		if not d:IsA("BasePart") then
			continue
		end
		local piece, finish = d.Name:match("^BR_Armor_(%a+)_(%a+)")
		local host = piece and HOST[piece]
		local rest = host and G.Rest[host]
		local look = finish and FINISH[finish]
		if not host or not rest or not look then
			continue
		end
		d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery, d.Massless = false, false, false, false, true
		d.CastShadow = false
		d.Material = look[2]
		if look[1] then
			d.Color = look[1]
		end
		-- The piece's frame relative to its host's rest frame (rest hosts are axis-aligned).
		local rel = pivot:Inverse() * d.CFrame
		table.insert(list, {
			part = d,
			host = host,
			offset = CFrame.new(rel.Position - rest[1]) * rel.Rotation,
			team = finish == "Team",
		})
		d.Parent = nil
	end
	container:Destroy()
	if #list > 0 then
		pieces = list
	end
end

-- Remove a character's gear.
function Gear.strip(model: Model)
	local old = model:FindFirstChild("BR_Gear")
	if old then
		old:Destroy()
	end
	for _, a in model:GetChildren() do -- the head accessories hidden under the helmet come back
		local handle = a:IsA("Accessory") and a:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") and handle:GetAttribute("BR_GearHid") ~= nil then
			handle.Transparency = handle:GetAttribute("BR_GearHid") :: number
			handle:SetAttribute("BR_GearHid", nil)
		end
	end
end

-- Hats and hair would poke through the helmet: hide them while the gear is on.
local function hideHeadAccessory(a: Instance)
	if not a:IsA("Accessory") then
		return
	end
	local t = a.AccessoryType
	if t == Enum.AccessoryType.Hat or t == Enum.AccessoryType.Hair or t == Enum.AccessoryType.Face then
		local handle = a:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") and handle:GetAttribute("BR_GearHid") == nil then
			handle:SetAttribute("BR_GearHid", handle.Transparency)
			handle.Transparency = 1
		end
	end
end

-- Put the armour on `model` (an R15 character) in `color`, replacing any it had.
function Gear.dress(model: Model, color: Color3)
	Gear.strip(model)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not pieces or not humanoid or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return -- R6 has a Head too, but none of the other hosts
	end
	local folder = Instance.new("Model")
	folder.Name = "BR_Gear"
	for _, p in pieces do
		local hostPart = model:FindFirstChild(p.host)
		if not hostPart or not hostPart:IsA("BasePart") then
			continue -- not an R15 body part here
		end
		local restSize: Vector3 = G.Rest[p.host][2]
		local k = hostPart.Size / restSize -- per axis: follows slimmer or bulkier avatars
		local part = p.part:Clone()
		part.Size = part.Size * k
		part.CFrame = hostPart.CFrame * CFrame.new(p.offset.Position * k) * p.offset.Rotation
		if p.team then
			part.Color = color
		end
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = hostPart, part
		weld.Parent = part
		part.Parent = folder
	end
	folder.Parent = model
	if G.HideHeadAccessories then
		for _, a in model:GetChildren() do
			hideHeadAccessory(a)
		end
		-- Accessories can load after the character spawns (and dressing): hide those too, while
		-- the gear is still on. One watcher per character.
		if not model:GetAttribute("BR_GearWatch") then
			model:SetAttribute("BR_GearWatch", true)
			model.ChildAdded:Connect(function(a)
				if model:FindFirstChild("BR_Gear") then
					task.defer(hideHeadAccessory, a) -- once its Handle is in
				end
			end)
		end
	end
end

return Gear
