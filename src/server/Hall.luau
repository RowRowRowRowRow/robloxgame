--!strict
-- The indoor halls (2026-12-12 evening sprint): every venue (the pitches, the lobby and the
-- practice room) stands inside a closed hall. The look is Blender art (art/scripts/halls.py,
-- Config.Art.Halls: clad walls, an arched roof on lattice trusses, a lamp rig); this module adds the
-- apron floor and the collision (walls and a flat roof at the eaves, invisible under the art), and
-- falls back to a code-built shell (walls, columns, neon band, flat roof, trusses) when the art didn't
-- load. All of it sits outside and above the play space (Config.Halls), so gameplay geometry, spawns,
-- goals and triggers are unchanged. Nothing casts shadows, so the hall never darkens the venue.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)
local ArtAssets = require(script.Parent.ArtAssets)

local Hall = {}

local P = Config.Palette
local BLACK = Color3.new(0, 0, 0)
local WALL = P.Gunmetal:Lerp(BLACK, 0.35)
local COLUMN = P.Gunmetal
local ROOF = P.Gunmetal:Lerp(BLACK, 0.55)
local STEEL = P.Gunmetal:Lerp(P.WarmWhite, 0.18)
local APRON = P.Gunmetal:Lerp(BLACK, 0.2)

local function block(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, solid: boolean): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CastShadow = false
	p.CanCollide = solid
	p.CanQuery = solid
	p.CanTouch = false
	p.Parent = parent
	return p
end

export type HallInfo = {
	model: Model,
	origin: Vector3,
	halfX: number,
	halfZ: number,
	height: number,
	art: Model?, -- the Blender hall, if it loaded
}

-- Build the hall named `name` (a key of Config.Halls) and parent it to Workspace.
function Hall.build(name: string): HallInfo
	local cfg = Config.Halls[name]
	local o: Vector3 = cfg.origin
	local hx, hz, H = cfg.halfX, cfg.halfZ, cfg.height
	local T = Config.Halls.WallThickness
	local spacing = Config.Halls.PilasterSpacing

	local model = Instance.new("Model")
	model.Name = name .. "Hall"
	local art = ArtAssets.decor("Hall" .. (cfg.art or name), o)
	if art then
		local lamp = Config.Lighting.Lamp
		for _, d in art:GetDescendants() do
			if d:IsA("BasePart") then
				d.CastShadow = false
				if cfg.lampLights and d.Name:match("Lamp%d+__") then
					local light = Instance.new("SpotLight")
					light.Face = Enum.NormalId.Bottom
					light.Color, light.Brightness, light.Range, light.Angle = lamp.Color, lamp.Brightness, lamp.Range, lamp.Angle
					light.Shadows = false
					light.Parent = d
				end
			end
		end
		art.Parent = model
	end
	local shell = Instance.new("Model") -- the code-built look: only without the art
	shell.Name = "CodeShell"
	-- Collision: visible concrete without the art, invisible under it.
	local function collider(partName: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
		local p = block(model, partName, size, cf, color, material, true)
		if art then
			p.Transparency = 1
		end
		return p
	end

	-- Apron: a floor under the whole hall, a hair below the venue floors (top at y = 0) so they never z-fight.
	block(model, "HallApron", Vector3.new(2 * hx, 2, 2 * hz), CFrame.new(o + Vector3.new(0, -1.08, 0)), APRON, Enum.Material.Concrete, true)
	collider("HallRoof", Vector3.new(2 * hx + 2 * T, T, 2 * hz + 2 * T), CFrame.new(o + Vector3.new(0, H + T / 2, 0)), ROOF, Enum.Material.Metal)

	-- The four walls: { outward direction, inner half-extent along it, half-length along the wall, accent }.
	local walls = {
		{ dir = -Vector3.xAxis, d = hx, len = hz, accent = cfg.accents[1] },
		{ dir = Vector3.xAxis, d = hx, len = hz, accent = cfg.accents[2] },
		{ dir = -Vector3.zAxis, d = hz, len = hx, accent = cfg.accents[3] },
		{ dir = Vector3.zAxis, d = hz, len = hx, accent = cfg.accents[4] },
	}
	local wallH = H + 2
	for _, w in walls do
		local along = Vector3.new(math.abs(w.dir.Z), 0, math.abs(w.dir.X)) -- unit vector along the wall
		local face = o + w.dir * w.d -- centre of the inner face, at floor level
		local function size(alongLen: number, height: number, depth: number): Vector3
			return along * alongLen + Vector3.new(0, height, 0) + Vector3.new(math.abs(w.dir.X), 0, math.abs(w.dir.Z)) * depth
		end
		collider("HallWall", size(2 * w.len + 2 * T, wallH, T), CFrame.new(face + w.dir * (T / 2) + Vector3.new(0, wallH / 2 - 2, 0)), WALL, Enum.Material.Concrete)
		-- Neon band around the hall in the wall's accent colour, and a dim skirting line at the floor.
		local accent: Color3 = (P :: any)[w.accent]
		block(shell, "HallBand", size(2 * w.len, 1.2, 0.4), CFrame.new(face - w.dir * 0.2 + Vector3.new(0, H * Config.Halls.BandHeight, 0)), accent, Enum.Material.Neon, false)
		block(shell, "HallSkirt", size(2 * w.len, 0.4, 0.3), CFrame.new(face - w.dir * 0.15 + Vector3.new(0, 0.4, 0)), accent:Lerp(BLACK, 0.4), Enum.Material.Neon, false)
		-- Columns at the corners and every `spacing` studs along the wall.
		local n = math.max(1, math.floor(2 * w.len / spacing + 0.5))
		for i = 0, n do
			local t = -w.len + 2 * w.len * i / n
			block(shell, "HallColumn", size(3, H, 2), CFrame.new(face - w.dir * 1 + along * t + Vector3.new(0, H / 2, 0)), COLUMN, Enum.Material.Metal, false)
		end
	end

	-- Roof trusses across the short side, every `spacing` studs: a deep web with a bottom chord, plus
	-- three purlins along the long side.
	local spanX = hx < hz -- trusses run along X when the hall is deeper than it is wide
	local long, short = if spanX then hz else hx, if spanX then hx else hz
	local acrossAxis = if spanX then Vector3.xAxis else Vector3.zAxis -- the truss's length
	local alongAxis = if spanX then Vector3.zAxis else Vector3.xAxis -- where the trusses are spaced
	local n = math.max(2, math.floor(2 * long / spacing + 0.5))
	for i = 1, n - 1 do
		local at = o + alongAxis * (-long + 2 * long * i / n)
		local web = acrossAxis * (2 * short) + Vector3.new(0, 6, 0) + alongAxis * 0.6
		block(shell, "HallTruss", web, CFrame.new(at + Vector3.new(0, H - 3, 0)), STEEL, Enum.Material.Metal, false)
		local chord = acrossAxis * (2 * short) + Vector3.new(0, 0.8, 0) + alongAxis * 2.4
		local chordAt = at + Vector3.new(0, H - 6.4, 0)
		block(shell, "HallChord", chord, CFrame.new(chordAt), STEEL, Enum.Material.Metal, false)
	end
	for _, f in { -0.5, 0, 0.5 } do
		local purlin = alongAxis * (2 * long) + Vector3.new(0, 1.2, 0) + acrossAxis * 1.2
		block(shell, "HallPurlin", purlin, CFrame.new(o + acrossAxis * (f * short) + Vector3.new(0, H - 1.2, 0)), STEEL, Enum.Material.Metal, false)
	end

	if art then
		shell:Destroy()
	else
		shell.Parent = model
	end
	model.Parent = Workspace
	return { model = model, origin = o, halfX = hx, halfZ = hz, height = H, art = art }
end

return Hall
