--!strict
-- The art-sprint models the server loaded and repaired (server/ArtAssets), from
-- ReplicatedStorage.ArtAssets: "Hammer", "Bomb" and "Goal". Never yields: nil until (or unless) the
-- server has them, so callers keep their code-built look and switch when one appears.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)

local ArtTemplates = {}

local VORTEX_BASE = Color3.fromRGB(11, 14, 22)

function ArtTemplates.get(name: string): Model?
	local folder = ReplicatedStorage:FindFirstChild("ArtAssets")
	local m = folder and folder:FindFirstChild(name)
	return if m and m:IsA("Model") and m.PrimaryPart then m else nil
end

-- The template for a hammer skin: its own model once it has loaded, else the standard one.
function ArtTemplates.hammer(skin: string): string
	local own = (Config.HammerSkins.Models :: any)[skin]
	return if own and ArtTemplates.get(own) then own else "Hammer"
end

-- A fresh copy, anchored (placed by CFrame), or nil.
function ArtTemplates.clone(name: string): Model?
	local t = ArtTemplates.get(name)
	if not t then
		return nil
	end
	local m = t:Clone()
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	return m
end

-- The parts painted in the team colour ("BR_Team" paint or glow).
function ArtTemplates.teamParts(model: Instance): { BasePart }
	local list = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and (d:GetAttribute("BR_Team") == "paint" or d:GetAttribute("BR_Team") == "glow") then
			table.insert(list, d)
		end
	end
	return list
end

function ArtTemplates.tint(model: Instance, color: Color3)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local kind = d:GetAttribute("BR_Team")
			if kind == "paint" or kind == "glow" then
				d.Color = color
			elseif kind == "vortex" then
				d.Color = VORTEX_BASE:Lerp(color, 0.3)
			end
		end
	end
end

-- The lowest point of a model's parts along its own Y axis, in its pivot frame.
function ArtTemplates.bottomY(model: Model): number
	local pivot = model:GetPivot()
	local y = math.huge
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local h = d.Size / 2
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local p = pivot:PointToObjectSpace(d.CFrame:PointToWorldSpace(Vector3.new(h.X * sx, h.Y * sy, h.Z * sz)))
						y = math.min(y, p.Y)
					end
				end
			end
		end
	end
	return y
end

return ArtTemplates
