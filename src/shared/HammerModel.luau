--!strict
-- The sci-fi warhammer's look, shared by the first-person viewmodel (client/ViewModel) and the
-- hammer every character holds in the world (server/Combatant), so both look the same.
-- The shaft runs along the Handle part's Y axis, from the butt (-length/2) to the head (+length/2);
-- the flat striking face is on -Z, the hooked blade on +Z. Every part is placed relative to the
-- Handle at the origin; callers then anchor (viewmodel) or weld (world) them.

local HammerModel = {}

export type Built = {
	model: Model,
	handle: BasePart, -- the shaft's core (square; its corners stay inside the grip wrap)
	head: BasePart,
	ring: BasePart, -- the neon ring under the head (callers tint it, e.g. team colour)
}

local DARK = Color3.fromRGB(32, 34, 40)
local WRAP = Color3.fromRGB(48, 44, 42)
local SILVER = Color3.fromRGB(175, 180, 190)
local FACE = Color3.fromRGB(58, 62, 72)

-- `length`: shaft length in studs. `s`: thickness and head size (1 = the viewmodel's 7-stud hammer).
function HammerModel.build(length: number, s: number, accent: Color3): Built
	local m = Instance.new("Model")
	m.Name = "Hammer"
	local function part(name: string, size: Vector3, color: Color3, material: Enum.Material, offset: CFrame, kind: string?): BasePart
		local p: BasePart
		if kind == "wedge" then
			p = Instance.new("WedgePart")
		else
			local q = Instance.new("Part")
			if kind == "cylinder" then
				q.Shape = Enum.PartType.Cylinder
			end
			p = q
		end
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = material
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Massless = true
		p.CFrame = offset
		p.Parent = m
		return p
	end
	local L = length
	local along = CFrame.Angles(0, 0, math.rad(90)) -- a cylinder's axis is X: turn it onto Y
	local handle = part("Handle", Vector3.new(0.14 * s, L - 0.4 * s, 0.14 * s), WRAP, Enum.Material.Fabric, CFrame.identity)
	m.PrimaryPart = handle
	-- Shaft: ribbed grip wrap (alternating bands) between silver collars with neon accent strips.
	local wrapLen = L - 0.4 * s
	local bands = 14
	for i = 0, bands - 1 do
		local y = -L / 2 + 0.2 * s + (i + 0.5) * wrapLen / bands
		local thick = (if i % 2 == 0 then 0.24 else 0.21) * s
		part("Wrap", Vector3.new(wrapLen / bands, thick, thick), WRAP, Enum.Material.Fabric, CFrame.new(0, y, 0) * along, "cylinder")
	end
	for _, y in { -L / 2 + 0.15 * s, -L * 0.18, L * 0.18, L / 2 - 0.55 * s } do
		part("Collar", Vector3.new(0.22, 0.31, 0.31) * s, SILVER, Enum.Material.Metal, CFrame.new(0, y, 0) * along, "cylinder")
		part("CollarGlow", Vector3.new(0.05, 0.33, 0.33) * s, accent, Enum.Material.Neon, CFrame.new(0, y, 0) * along, "cylinder")
	end
	-- Head: an angular dark block across the top of the shaft, a flat striking face on -Z, a hooked
	-- blade on +Z, neon panels and a ring.
	local top = L / 2
	local head = part("Head", Vector3.new(0.75, 0.85, 1.5) * s, DARK, Enum.Material.Metal, CFrame.new(0, top, 0))
	part("Face", Vector3.new(0.95, 1.05, 0.35) * s, FACE, Enum.Material.DiamondPlate, CFrame.new(0, top, -0.92 * s))
	part("FaceRim", Vector3.new(1.0, 1.1, 0.08) * s, accent, Enum.Material.Neon, CFrame.new(0, top, -0.74 * s))
	part("Blade", Vector3.new(0.18, 0.8, 1.1) * s, DARK, Enum.Material.Metal,
		CFrame.new(0, top + 0.05 * s, 1.25 * s) * CFrame.Angles(math.rad(-20), 0, 0), "wedge")
	part("BladeHook", Vector3.new(0.18, 0.55, 0.6) * s, DARK, Enum.Material.Metal,
		CFrame.new(0, top - 0.45 * s, 1.55 * s) * CFrame.Angles(math.rad(160), 0, 0), "wedge")
	part("BladeEdge", Vector3.new(0.05, 0.06, 1.15) * s, accent, Enum.Material.Neon,
		CFrame.new(0.1 * s, top + 0.32 * s, 1.2 * s) * CFrame.Angles(math.rad(-20), 0, 0))
	part("PanelL", Vector3.new(0.05, 0.3, 0.7) * s, accent, Enum.Material.Neon, CFrame.new(-0.385 * s, top, -0.1 * s))
	part("PanelR", Vector3.new(0.05, 0.3, 0.7) * s, accent, Enum.Material.Neon, CFrame.new(0.385 * s, top, -0.1 * s))
	local ring = part("HeadRing", Vector3.new(0.12, 0.5, 0.5) * s, accent, Enum.Material.Neon, CFrame.new(0, top - 0.5 * s, 0) * along, "cylinder")
	return { model = m, handle = handle, head = head, ring = ring }
end

-- ArtAssets normalizes HeadShell to Head. Keep HeadGlow and PommelGlow in team
-- colour, and use FaceGlow for the seam. The fallback keeps its panels and collars.
function HammerModel.paint(part: BasePart, style: { Head: Color3, Seam: Color3 }): boolean
	local name = part.Name
	if part:GetAttribute("BR_RigPart") then
		return name == "Head" -- the v2 hammers' colours are baked into their meshes
	elseif name == "Head" or name == "Blade" or name == "BladeHook" then
		part.Color = style.Head
	elseif name == "FaceRim" or name == "BladeEdge" or name:find("BR_Hammer_FaceGlow", 1, true) then
		part.Color = style.Seam
	else
		return false
	end
	return true
end

return HammerModel
