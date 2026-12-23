--!strict
-- Builds the lobby (contestant prep bay) and the arenas from code, so the prototype needs no
-- binary place file. Look follows docs/art-direction.md: gunmetal stage, team colour and neon trim.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)
local PressRules = require(ReplicatedStorage:WaitForChild("Shared").Rules.PressRules)
local BombRules = require(ReplicatedStorage:WaitForChild("Shared").Rules.BombRules)
local ArtAssets = require(script.Parent.ArtAssets)
local LobbyCollision = require(script.Parent.LobbyCollision) :: { [string]: { { number } } }

local World = {}

-- A goal: a ring on the floor. `center` is on the floor's surface; scores within Config.Goal.Radius.
export type GoalPad = { center: Vector3, radius: number }

-- One arena. Goals and team spawns are keyed by team name ("Orange", "Blue", ...): each team
-- defends its own goal and scores in any other.
export type Pitch = {
	name: string,
	model: Model,
	centre: Vector3,
	floorY: number,
	goals: { [string]: GoalPad },
	teamSpawns: { [string]: { Vector3 } },
	ffaSpawns: { Vector3 },
	botFolder: Folder,
	graph: PressRules.Graph?,
	plusHalfWidth: number?,
	plusHalfLength: number?,
	clamp: (Vector3) -> Vector3, -- nearest point on this pitch's floor, inside the walls
}

export type Lobby = {
	model: Model,
	spawn: Vector3,
}

-- The practice room (see World.buildPractice). entry/exit are invisible trigger parts.
export type PracticeRoom = {
	model: Model,
	spawn: Vector3,
	goal: GoalPad,
	bombSpot: Vector3,
	dummySpot: Vector3,
	sparringPrompt: ProximityPrompt,
	entry: BasePart,
	exit: BasePart,
	clamp: (Vector3) -> Vector3,
	lobbySpawn: Vector3, -- where leaving sends you
}

local P = Config.Palette
local LOBBY_ORIGIN: Vector3 = Config.Halls.Lobby.origin
local PRACTICE_ORIGIN = Vector3.new(-250, 0, 250)
local GUNMETAL = P.Gunmetal
local WARM = P.WarmWhite
local ACCENTS = { P.Orange, P.Blue, P.Green, P.Violet }
local WALL_H = 12

local function part(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3, props: { [string]: any }?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props then
		for k, v in props do
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

-- A floor players fight on: the deck-panel material made in Blender (art/scripts/arena_floor.py), tinted
-- by `color`. Its base stays DiamondPlate, so grip is unchanged, and that's what shows if it is missing.
local function deck(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3): Part
	return part(parent, name, size, cframe, color, { Material = Enum.Material.DiamondPlate, MaterialVariant = Config.Art.FloorMaterial })
end

-- Non-colliding decoration: never part of the play space.
local function deco(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material?): Part
	local props: { [string]: any } = { CanCollide = false, CanQuery = false, CanTouch = false }
	if material then
		props.Material = material
	end
	return part(parent, name, size, cframe, color, props)
end

-- A team colour pulled 70% towards gunmetal: dark enough to keep characters readable.
local function tint(color: Color3): Color3
	return color:Lerp(GUNMETAL, 0.7)
end

-- A visible wall plus a tall invisible barrier above it, so knockback can't launch anyone out.
-- `center` is on the floor; `sizeX`/`sizeZ` are its footprint.
local function wall(model: Model, center: Vector3, sizeX: number, sizeZ: number)
	part(model, "Wall", Vector3.new(sizeX, WALL_H, sizeZ), CFrame.new(center + Vector3.new(0, WALL_H / 2, 0)), GUNMETAL, { Material = Enum.Material.Metal })
	part(model, "Barrier", Vector3.new(sizeX, 80, sizeZ), CFrame.new(center + Vector3.new(0, 40 + WALL_H, 0)), GUNMETAL, { Transparency = 1 })
end

-- Nothing here may lie flush with something of another colour: two faces on one plane flicker (z-fighting). Leave
-- 0.03 studs or more between them. art/scripts/unfight.py does the same for the models.

-- Neon strip just under the top edge of a wall: its footprint, PROUD wider all round. Strips along Z are a little
-- taller, so two that cross at a corner aren't flush.
local PROUD = 0.14
local function trim(model: Model, center: Vector3, sizeX: number, sizeZ: number, color: Color3)
	local h = if sizeZ > sizeX then 0.56 else 0.5
	deco(model, "Trim", Vector3.new(sizeX + 2 * PROUD, h, sizeZ + 2 * PROUD), CFrame.new(center + Vector3.new(0, WALL_H - 0.8, 0)), color, Enum.Material.Neon)
end

-- A goal: a small ring on the floor (team-coloured neon rim, dark core, like a hole to drop the
-- bomb into) with a faint white column of light over it, so it reads from across the pitch. It
-- scores only while the carrier stands on it (World.onGoal). Nothing collides or blocks rays.
-- With the art-sprint goal (ArtAssets) the pad and a containment hoop against the end wall replace
-- the ring parts: its rim is the same radius (Config.Goal.Radius). `outward` points at the end wall.
local GOAL_CORE = Color3.fromRGB(8, 8, 16)
local function goal(model: Model, teamName: string, pad: GoalPad, color: Color3, outward: Vector3)
	local r = pad.radius
	local flat = CFrame.Angles(0, 0, math.rad(90)) -- cylinders run along X: stand them on end
	local at = pad.center
	local props = { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Shape = Enum.PartType.Cylinder }
	local art = ArtAssets.clone("Goal")
	if art then
		ArtAssets.tint(art, color)
		art.Name = teamName .. "GoalArt"
		-- The template's hoop is on -X: turn it so -X points at the end wall.
		art:PivotTo(CFrame.fromMatrix(at, -outward, Vector3.yAxis))
		art.Parent = model
		local h = Config.Goal.ColumnHeight
		local column = part(model, teamName .. "Goal", Vector3.new(h, 2 * r - 0.1, 2 * r - 0.1), CFrame.new(at + Vector3.new(0, h / 2 + 0.1, 0)) * flat, Color3.new(1, 1, 1), props)
		column.Material = Enum.Material.Neon
		column.Transparency = 0.94
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = 14
		light.Brightness = 2
		light.Parent = art.PrimaryPart or column
		return
	end
	-- The rim is the scoring edge: its outside is the radius (standing on the light scores).
	local rim = part(model, teamName .. "GoalRim", Vector3.new(0.12, 2 * r, 2 * r), CFrame.new(at + Vector3.new(0, 0.06, 0)) * flat, color, props)
	rim.Material = Enum.Material.Neon
	local core = part(model, teamName .. "GoalCore", Vector3.new(0.14, 2 * r - 1.4, 2 * r - 1.4), CFrame.new(at + Vector3.new(0, 0.08, 0)) * flat, GOAL_CORE, props)
	core.Material = Enum.Material.SmoothPlastic
	-- A thin inner ring and a glowing centre dot in the team colour, like a target.
	local innerRing = part(model, teamName .. "GoalInner", Vector3.new(0.15, r, r), CFrame.new(at + Vector3.new(0, 0.105, 0)) * flat, color, props)
	innerRing.Material = Enum.Material.Neon
	innerRing.Transparency = 0.35
	part(model, teamName .. "GoalInnerCore", Vector3.new(0.16, r - 0.5, r - 0.5), CFrame.new(at + Vector3.new(0, 0.13, 0)) * flat, GOAL_CORE, props)
	local dot = part(model, teamName .. "GoalDot", Vector3.new(0.17, 1.2, 1.2), CFrame.new(at + Vector3.new(0, 0.155, 0)) * flat, color, props)
	dot.Material = Enum.Material.Neon
	local h = Config.Goal.ColumnHeight
	-- A faint white column of light over the ring (the rim and the light carry the team colour).
	local column = part(model, teamName .. "Goal", Vector3.new(h, 2 * r - 0.1, 2 * r - 0.1), CFrame.new(at + Vector3.new(0, h / 2 + 0.1, 0)) * flat, Color3.new(1, 1, 1), props)
	column.Material = Enum.Material.Neon
	column.Transparency = 0.92
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 14
	light.Brightness = 2
	light.Parent = rim
end

World.kit = { part = part, deck = deck, deco = deco, tint = tint, goal = goal } -- for server/TutorialRoom

local FLAT = CFrame.Angles(0, 0, math.rad(90)) -- cylinders run along X: lay them flat on the floor
local FLOOR_DECAL = { Shape = Enum.PartType.Cylinder, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }

local CENTRE_R, CORE_R = 12, 11.5
-- The Foundry art's plate round it (art/scripts/foundry.py): an octagon with an octagonal hole.
local PLATE_EDGE = 16.4 * math.cos(math.pi / 8)
local PLATE_HOLE_R = 12.6

-- The kick-off spot: a warm-white disc on a dark circle with a neon edge. It all stays under 0.08 studs: slam warnings,
-- oil and the bomb's pickup ring lie just above.
local function centreSpot(model: Model, origin: Vector3)
	part(model, "CentreRingCore", Vector3.new(0.08, 2 * CORE_R, 2 * CORE_R), CFrame.new(origin) * FLAT, GUNMETAL:Lerp(Color3.new(0, 0, 0), 0.35), FLOOR_DECAL)
	local sides = 24 -- the edge is laid round the core, not under it
	local size = Vector3.new(2 * CENTRE_R * math.tan(math.pi / sides), 0.08, CENTRE_R - CORE_R + 0.2)
	for i = 1, sides do
		local cf = CFrame.new(origin + Vector3.new(0, 0.03, 0)) * CFrame.Angles(0, i / sides * 2 * math.pi, 0) * CFrame.new(0, 0, CENTRE_R - size.Z / 2)
		deco(model, "CentreRing", size, cf, WARM, Enum.Material.Neon).CastShadow = false
	end
	part(model, "CentreSpot", Vector3.new(0.1, 8, 8), CFrame.new(origin + Vector3.new(0, 0.02, 0)) * FLAT, WARM, {
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
	})
end

-- The halfway line across a floor, from `from` to `to` studs either side of the middle.
local function halfway(model: Model, origin: Vector3, from: number, to: number)
	for _, sign in { -1, 1 } do
		part(model, "Halfway", Vector3.new(0.4, 0.05, to - from), CFrame.new(origin + Vector3.new(0, 0.055, sign * (from + to) / 2)), WARM, { CanCollide = false })
	end
end

-- A neon strip on the floor along the foot of a wall, from `a` to `b` (floor level).
local function edgeGlow(model: Model, a: Vector3, b: Vector3, color: Color3)
	local mid = (a + b) / 2
	local len = (b - a).Magnitude
	local cf = CFrame.lookAt(mid + Vector3.new(0, 0.04, 0), b + Vector3.new(0, 0.04, 0))
	local strip = deco(model, "EdgeGlow", Vector3.new(0.7, 0.08, len), cf, color, Enum.Material.Neon)
	strip.Transparency = 0.1
end

-- Soft overhead fill lights for an indoor-ish space (lobby, practice) under the dusk sky.
local function fillLights(model: Model, origin: Vector3, halfX: number, halfZ: number, color: Color3)
	for _, sx in { -0.5, 0.5 } do
		for _, sz in { -0.5, 0.5 } do
			local holder = deco(model, "FillLight", Vector3.new(1, 1, 1), CFrame.new(origin + Vector3.new(sx * halfX, 16, sz * halfZ)), color)
			holder.Transparency = 1
			local light = Instance.new("PointLight")
			light.Color = color
			light.Range = 45
			light.Brightness = 1.6
			light.Shadows = false
			light.Parent = holder
		end
	end
end

-- Stepped bleachers outside a wall. `base` is on the wall's outer face at floor level, `out` points
-- away from the field, `along` runs parallel to the wall.
local function bleachers(model: Model, base: Vector3, out: Vector3, along: Vector3, length: number, steps: number, seed: number)
	local stepDepth, stepH, seats = 4, 3, 8
	for i = 0, steps - 1 do
		local h = (i + 1) * stepH
		local dist = 3 + i * stepDepth + stepDepth / 2
		local centre = base + out * dist + Vector3.new(0, h / 2 - 1, 0)
		local frame = CFrame.fromMatrix(centre, along, Vector3.yAxis)
		deco(model, "Stand", Vector3.new(length, h + 2, stepDepth), frame, GUNMETAL, Enum.Material.Metal)
		local seatLen = length / seats
		for k = 0, seats - 1 do
			local off = -length / 2 + (k + 0.5) * seatLen
			local seatCf = frame * CFrame.new(off, (h + 2) / 2 + 0.2, 0)
			deco(model, "Seat", Vector3.new(seatLen - 0.8, 0.4, stepDepth - 1.2), seatCf, ACCENTS[((k + i + seed) % #ACCENTS) + 1])
		end
	end
end

local function pylon(model: Model, pos: Vector3, target: Vector3)
	deco(model, "PylonBase", Vector3.new(4, 2, 4), CFrame.new(pos + Vector3.new(0, 1, 0)), GUNMETAL, Enum.Material.Metal)
	deco(model, "PylonPole", Vector3.new(1.6, 36, 1.6), CFrame.new(pos + Vector3.new(0, 20, 0)), GUNMETAL, Enum.Material.Metal)
	local headPos = pos + Vector3.new(0, 38.5, 0)
	local head = CFrame.lookAt(headPos, Vector3.new(target.X, headPos.Y - 12, target.Z))
	deco(model, "PylonHead", Vector3.new(9, 5, 2), head, GUNMETAL, Enum.Material.Metal)
	local lamp = deco(model, "PylonLamp", Vector3.new(8, 4, 0.3), head * CFrame.new(0, 0, -1.1), WARM, Enum.Material.Neon)
	-- A floodlight onto the pitch (night lighting): characters must read clearly on the floor.
	local flood = Instance.new("SpotLight")
	flood.Face = Enum.NormalId.Front
	flood.Color = WARM
	flood.Brightness = 2.2
	flood.Range = 120
	flood.Angle = 80
	flood.Shadows = false
	flood.Parent = lamp
end

local function pipe(model: Model, centre: Vector3, length: number, alongX: boolean)
	local rot = if alongX then CFrame.identity else CFrame.Angles(0, math.rad(90), 0)
	deco(model, "Pipe", Vector3.new(length, 2.4, 2.4), CFrame.new(centre) * rot, GUNMETAL, Enum.Material.Metal).Shape = Enum.PartType.Cylinder
	for _, f in { -0.35, 0.35 } do
		deco(model, "PipeBand", Vector3.new(0.6, 2.7, 2.7), CFrame.new(centre) * rot * CFrame.new(f * length, 0, 0), WARM, Enum.Material.Metal).Shape =
			Enum.PartType.Cylinder
	end
end

-- Gunmetal panel with gold hazard stripes, standing at `pos` and facing `toward`.
local function hazardPanel(model: Model, pos: Vector3, toward: Vector3, w: number, h: number)
	local cf = CFrame.lookAt(pos + Vector3.new(0, h / 2, 0), Vector3.new(toward.X, pos.Y + h / 2, toward.Z))
	deco(model, "HazardPanel", Vector3.new(w, h, 0.4), cf, GUNMETAL, Enum.Material.DiamondPlate)
	local n = 6
	for k = 0, n - 1 do
		local x = -w / 2 + (2 * k + 1) * (w / (2 * n))
		deco(model, "HazardStripe", Vector3.new(w / (2 * n), h - 0.6, 0.5), cf * CFrame.new(x, 0, 0), WARM)
	end
end

local function newPitch(
	name: string,
	model: Model,
	origin: Vector3,
	goals: { [string]: GoalPad },
	teamSpawns: { [string]: { Vector3 } },
	ffaSpawns: { Vector3 },
	clamp: (Vector3) -> Vector3
): Pitch
	local botFolder = Instance.new("Folder")
	botFolder.Name = "Fighters"
	botFolder.Parent = model
	model.Parent = Workspace
	return {
		name = name,
		model = model,
		centre = origin + Vector3.new(0, 1.5, 0),
		floorY = origin.Y,
		goals = goals,
		teamSpawns = teamSpawns,
		ffaSpawns = ffaSpawns,
		botFolder = botFolder,
		clamp = clamp,
	}
end

-- Keep each solid a direct child: the same twelve parts support characters,
-- ragdolls, camera sweeps, combat casts and the material under slide effects.
local function pressBeds(model: Model, origin: Vector3, colors: { [string]: Color3 }, clad: boolean)
	local cfg = Config.Presses
	local h, w, len, run = cfg.Height, cfg.Width, cfg.Length, cfg.Run
	local slope = math.atan(h / run)
	for _, sx in { -1, 1 } do
		local color = if sx < 0 then colors.Orange else colors.Blue
		for _, sz in { -1, 1 } do
			local centre = origin + Vector3.new(sx * cfg.X, h / 2, sz * cfg.Z)
			local block = deck(model, "PressBed", Vector3.new(len, h, w), CFrame.new(centre), tint(color))
			if clad then
				block.Transparency = 1
			end
			for _, side in { -1, 1 } do
				local mid = centre + Vector3.xAxis * (side * (len + run) / 2)
				-- A wedge rises toward local +Z. Its vertical back meets the block exactly.
				local ramp = deck(model, "PressRamp", Vector3.new(w, h, run), CFrame.new(mid) * CFrame.Angles(0, -side * math.pi / 2, 0), tint(color))
				ramp.Shape = Enum.PartType.Wedge
				if clad then
					ramp.Transparency = 1
				else
					local offset = Vector3.zAxis * ((w - cfg.EdgeWidth) / 2)
					deco(model, "BedEdge", Vector3.new(len, 0.04, cfg.EdgeWidth),
						CFrame.new(centre + side * offset + Vector3.yAxis * (h / 2 + 0.02)), WARM, Enum.Material.Neon)
					for _, edge in { -1, 1 } do
						deco(model, "RampEdge", Vector3.new(math.sqrt(run * run + h * h), 0.04, cfg.EdgeWidth),
							CFrame.new(mid + edge * offset + Vector3.yAxis * 0.02) * CFrame.Angles(0, 0, -side * slope), WARM, Enum.Material.Neon)
					end
				end
			end
		end
	end
end

-- Shared rectangular court. Orange defends -X, Blue +X.
local function rectangle(name: string, origin: Vector3, teamColors: { [string]: Color3 }): Pitch
	local model = Instance.new("Model")
	local presses = name == "Presses"
	model.Name = if presses then "Presses" else "Pitch"
	local rect = Config.Rectangle
	local L, W = rect.Length, rect.Width
	local halfL, halfW = L / 2, W / 2
	local orange, blue = teamColors.Orange, teamColors.Blue

	-- Each half of the floor is tinted towards the team defending that side.
	deck(model, "FloorOrange", Vector3.new(L / 2, 2, W), CFrame.new(origin + Vector3.new(-L / 4, -1, 0)), tint(orange))
	deck(model, "FloorBlue", Vector3.new(L / 2, 2, W), CFrame.new(origin + Vector3.new(L / 4, -1, 0)), tint(blue))
	centreSpot(model, origin)
	for _, sign in { -1, 1 } do
		local zc = origin + Vector3.new(0, 0, sign * (halfW + 1))
		wall(model, zc, L + 4.1, 2) -- a hair past the art's strips, which end at L + 4
		-- Half and half, meeting in the middle.
		trim(model, zc + Vector3.new(-((L + 4) / 4 + PROUD / 2), 0, 0), (L + 4) / 2 - PROUD, 2, orange)
		trim(model, zc + Vector3.new((L + 4) / 4 + PROUD / 2, 0, 0), (L + 4) / 2 - PROUD, 2, blue)
		local xc = origin + Vector3.new(sign * (halfL + 1), 0, 0)
		wall(model, xc, 2, W)
		trim(model, xc, 2, W, if sign < 0 then orange else blue)
	end
	part(model, "Ceiling", Vector3.new(L, 2, W), CFrame.new(origin + Vector3.new(0, rect.Ceiling, 0)), GUNMETAL, { Transparency = 1 })

	local G = Config.Goal
	local goals: { [string]: GoalPad } = {
		Orange = { center = origin + Vector3.new(-(halfL - G.WallGap), 0, 0), radius = G.Radius },
		Blue = { center = origin + Vector3.new(halfL - G.WallGap, 0, 0), radius = G.Radius },
	}
	goal(model, "Orange", goals.Orange, orange, -Vector3.xAxis)
	goal(model, "Blue", goals.Blue, blue, Vector3.xAxis)

	-- Neon strips at the foot of the walls, each half in its team's colour.
	for _, zs in { -1, 1 } do
		local z = zs * (halfW - 0.5)
		edgeGlow(model, origin + Vector3.new(-halfL, 0, z), origin + Vector3.new(0, 0, z), orange)
		edgeGlow(model, origin + Vector3.new(0, 0, z), origin + Vector3.new(halfL, 0, z), blue)
	end
	edgeGlow(model, origin + Vector3.new(-(halfL - 0.5), 0, -halfW), origin + Vector3.new(-(halfL - 0.5), 0, halfW), orange)
	edgeGlow(model, origin + Vector3.new(halfL - 0.5, 0, -halfW), origin + Vector3.new(halfL - 0.5, 0, halfW), blue)

	-- Stadium dressing, outside the walls only: the Foundry decor (art sprint, display only) when it
	-- loaded, otherwise the code-built stands, pipes and panels. The floodlight pylons stay either way.
	local decor = ArtAssets.decor(if presses then "Presses" else "Foundry", origin)
	if decor then
		for _, d in decor:GetDescendants() do
			if d:IsA("BasePart") and d.Name:match("^DF_SpawnTicks") then
				d.Position += Vector3.new(0, 0.02, 0) -- made 0.01 above the white edge
			end
		end
		decor.Parent = model
	end
	local plate = decor ~= nil and not presses
	halfway(model, origin, if plate then PLATE_EDGE else CENTRE_R, halfW - 0.85) -- up to the edge glow
	if plate then
		-- The floor showed in the corners between the plate's hole and the round edge.
		part(model, "PlateFill", Vector3.new(0.04, 2 * PLATE_HOLE_R + 0.4, 2 * PLATE_HOLE_R + 0.4), CFrame.new(origin) * FLAT, Color3.fromRGB(65, 75, 91), FLOOR_DECAL).Material = Enum.Material.Metal
	end
	if presses then
		pressBeds(model, origin, teamColors, decor ~= nil)
		if decor then
			-- The Surround skin sits inside the wall volume. Keep collision and
			-- rays on the original wall, and avoid two visible layers at the seam.
			for _, d in model:GetChildren() do
				if d:IsA("BasePart") and d.Name == "Wall" then
					d.Transparency = 1
				end
			end
			for _, d in decor:GetDescendants() do
				if d:IsA("BasePart") then
					d.CastShadow = false -- keep the decks lit under the press heads
				end
			end
		end
	elseif decor then
		local glow = Instance.new("PointLight") -- the Crucible Core's warm light over the pitch
		glow.Color, glow.Brightness, glow.Range, glow.Shadows = Config.Palette.CoreGold, 1.5, 60, false
		local holder = deco(model, "CoreLight", Vector3.new(1, 1, 1), CFrame.new(origin + Vector3.new(0, 40, 0)), WARM)
		holder.Transparency = 1
		glow.Parent = holder
	end
	for _, sign in { -1, 1 } do
		if not decor then
			bleachers(model, origin + Vector3.new(0, 0, sign * (halfW + 2)), Vector3.new(0, 0, sign), Vector3.xAxis, L - 20, 4, if sign < 0 then 0 else 1)
			pipe(model, origin + Vector3.new(sign * (halfL + 5), 1.2, 0), W, false)
			for _, z in { -14, 14 } do
				hazardPanel(model, origin + Vector3.new(sign * (halfL + 9), 0, z), origin + Vector3.new(0, 0, z), 10, 5)
			end
		end
		for _, zs in { -1, 1 } do
			pylon(model, origin + Vector3.new(sign * (halfL + 8), 0, zs * (halfW + 8)), origin)
		end
	end

	local teamSpawns: { [string]: { Vector3 } } = { Orange = {}, Blue = {} }
	-- Spread across the width of each team's half, well back from the centre.
	for _, z in rect.SpawnZ do -- one per player (4 a side)
		table.insert(teamSpawns.Orange, origin + Vector3.new(-(halfL - rect.SpawnInset), rect.SpawnY, z))
		table.insert(teamSpawns.Blue, origin + Vector3.new(halfL - rect.SpawnInset, rect.SpawnY, z))
	end
	local ffaSpawns: { Vector3 } = {}
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		table.insert(ffaSpawns, origin + Vector3.new(math.cos(a) * (halfL - 30), 3, math.sin(a) * (halfW - 18)))
	end

	local function clamp(p: Vector3): Vector3
		local d = p - origin
		return origin + Vector3.new(math.clamp(d.X, -(halfL - 2), halfL - 2), d.Y, math.clamp(d.Z, -(halfW - 2), halfW - 2))
	end

	return newPitch(name, model, origin, goals, teamSpawns, ffaSpawns, clamp)
end

function World.buildRectPitch(origin: Vector3, teamColors: { [string]: Color3 }): Pitch
	return rectangle("Rect", origin, teamColors)
end

function World.buildPressesPitch(origin: Vector3, teamColors: { [string]: Color3 }): Pitch
	local pitch = rectangle("Presses", origin, teamColors)
	pitch.graph = PressRules.build(Config.Presses, Config.Rectangle.Length / 2 - Config.Goal.WallGap)
	return pitch
end

-- Plus-shaped arena for 4 Teams: a centre square with an arm on each side and a goal at the end
-- of each arm. Orange -X, Blue +X, Green -Z, Violet +Z.
function World.buildPlusPitch(origin: Vector3, teamColors: { [string]: Color3 }): Pitch
	local model = Instance.new("Model")
	model.Name = "PlusPitch"

	local S = 20 -- half the arm width (and of the centre square)
	local R = 75 -- centre to the end of each arm
	local A = R - S -- arm length

	-- Neutral centre square; each arm is tinted towards its team.
	deck(model, "FloorCentre", Vector3.new(2 * S, 2, 2 * S), CFrame.new(origin + Vector3.new(0, -1, 0)), GUNMETAL:Lerp(WARM, 0.12))
	centreSpot(model, origin)
	part(model, "CeilingX", Vector3.new(2 * R, 2, 2 * S), CFrame.new(origin + Vector3.new(0, 92, 0)), GUNMETAL, { Transparency = 1 })
	part(model, "CeilingZ", Vector3.new(2 * S, 2, 2 * R), CFrame.new(origin + Vector3.new(0, 92, 0)), GUNMETAL, { Transparency = 1 })

	local arms = {
		{ team = "Orange", dir = Vector3.new(-1, 0, 0) },
		{ team = "Blue", dir = Vector3.new(1, 0, 0) },
		{ team = "Green", dir = Vector3.new(0, 0, -1) },
		{ team = "Violet", dir = Vector3.new(0, 0, 1) },
	}
	local goals: { [string]: GoalPad } = {}
	local teamSpawns: { [string]: { Vector3 } } = {}
	local ffaSpawns: { Vector3 } = {}
	for index, arm in arms do
		local d = arm.dir
		local color = teamColors[arm.team]
		local alongX = d.X ~= 0
		local perp = if alongX then Vector3.new(0, 0, 1) else Vector3.new(1, 0, 0)
		-- Floor arm, tinted, with a warm-white line where it meets the centre square.
		local armSize = if alongX then Vector3.new(A, 2, 2 * S) else Vector3.new(2 * S, 2, A)
		deck(model, "Floor" .. arm.team, armSize, CFrame.new(origin + d * ((S + R) / 2) + Vector3.new(0, -1, 0)), tint(color))
		local lineSize = if alongX then Vector3.new(0.4, 0.05, 2 * S) else Vector3.new(2 * S, 0.05, 0.4)
		part(model, "ArmLine", lineSize, CFrame.new(origin + d * S + Vector3.new(0, 0.03, 0)), WARM, { CanCollide = false })
		-- End wall across the arm, and a side wall along each edge of it.
		local endCenter = origin + d * (R + 1)
		if alongX then
			wall(model, endCenter, 2, 2 * S + 4)
			trim(model, endCenter, 2, 2 * S + 4, color)
		else
			wall(model, endCenter, 2 * S + 4, 2)
			trim(model, endCenter, 2 * S + 4, 2, color)
		end
		for _, side in { -1, 1 } do
			local c = origin + d * ((S + R) / 2) + perp * side * (S + 1)
			if alongX then
				wall(model, c, A + 4, 2)
				trim(model, c, A + 4, 2, color)
			else
				wall(model, c, 2, A + 4)
				trim(model, c, 2, A + 4, color)
			end
			-- Bleachers on the outer side of the arm, clear of the neighbouring arm's stand.
			bleachers(model, origin + d * 54.5 + perp * side * (S + 2), perp * side, d, 37, 2, index)
		end
		-- Goal near the end of the arm: a ring on the floor.
		local pad: GoalPad = { center = origin + d * (R - Config.Goal.WallGap), radius = Config.Goal.Radius }
		goals[arm.team] = pad
		goal(model, arm.team, pad, color, d)
		pipe(model, origin + d * (R + 5) + Vector3.new(0, 1.2, 0), 2 * S, not alongX)
		for _, off in { -12, 12 } do
			hazardPanel(model, origin + d * (R + 9) + perp * off, origin + perp * off, 10, 5)
		end
		-- Team spawns partway down their own arm.
		local spawns: { Vector3 } = {}
		for _, offset in { -10, 0, 10 } do
			table.insert(spawns, origin + d * 45 + perp * offset + Vector3.new(0, 3, 0))
		end
		teamSpawns[arm.team] = spawns
		table.insert(ffaSpawns, origin + d * 35 + Vector3.new(0, 3, 0))
	end
	-- Floodlights in the four inner corners of the plus.
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			pylon(model, origin + Vector3.new(sx * (S + 8), 0, sz * (S + 8)), origin)
		end
	end

	local function clamp(p: Vector3): Vector3
		local d = p - origin
		local lim, half = R - 2, S - 2
		local dx, dz = math.clamp(d.X, -lim, lim), math.clamp(d.Z, -lim, lim)
		-- In a corner outside the plus: step into whichever arm is nearer.
		if math.abs(dx) > half and math.abs(dz) > half then
			if math.abs(dx) - half < math.abs(dz) - half then
				dx = math.sign(dx) * half
			else
				dz = math.sign(dz) * half
			end
		end
		return origin + Vector3.new(dx, d.Y, dz)
	end

	local pitch = newPitch("Plus", model, origin, goals, teamSpawns, ffaSpawns, clamp)
	pitch.plusHalfWidth = S - 2
	pitch.plusHalfLength = R - 2
	return pitch
end

-- Contestant prep bay: metal floor, warm-white lines, team-colour banners.
function World.buildLobby(): Lobby
	local model = Instance.new("Model")
	model.Name = "Lobby"
	local origin = LOBBY_ORIGIN
	local halfX: number, halfZ: number = Config.LobbyRoom.HalfX, Config.LobbyRoom.HalfZ
	fillLights(model, origin, halfX, halfZ, WARM)

	part(model, "Floor", Vector3.new(2 * halfX, 2, 2 * halfZ), CFrame.new(origin + Vector3.new(0, -1, 0)), GUNMETAL:Lerp(WARM, 0.1), {
		Material = Enum.Material.DiamondPlate,
	})
	local function line(size: Vector3, at: Vector3)
		part(model, "Line", size, CFrame.new(origin + at + Vector3.new(0, 0.03, 0)), WARM, { CanCollide = false })
	end
	for _, sign in { -1, 1 } do
		line(Vector3.new(2 * halfX - 4, 0.05, 0.4), Vector3.new(0, 0, sign * (halfZ - 3)))
		line(Vector3.new(0.4, 0.05, 2 * halfZ - 6), Vector3.new(sign * (halfX - 2), 0, 0))
	end
	line(Vector3.new(0.4, 0.05, 2 * halfZ - 6), Vector3.zero)
	for _, sign in { -1, 1 } do
		part(model, "Wall", Vector3.new(2 * halfX + 4, 6, 2), CFrame.new(origin + Vector3.new(0, 3, sign * (halfZ + 1))), GUNMETAL, { Material = Enum.Material.Metal })
		part(model, "Wall", Vector3.new(2, 6, 2 * halfZ), CFrame.new(origin + Vector3.new(sign * (halfX + 1), 3, 0)), GUNMETAL, { Material = Enum.Material.Metal })
		deco(model, "Trim", Vector3.new(2 * halfX, 0.4, 2.2), CFrame.new(origin + Vector3.new(0, 5.2, sign * (halfZ + 1))), WARM, Enum.Material.Neon)
	end
	-- Team banners along the back wall (behind the spawn).
	for i, color in ACCENTS do
		local x = (i - 2.5) * 16
		local at = origin + Vector3.new(x, 3.2, 0.2 - halfZ)
		deco(model, "Banner", Vector3.new(8, 4.4, 0.3), CFrame.new(at), tint(color):Lerp(color, 0.5))
		deco(model, "BannerStripe", Vector3.new(8.2, 0.6, 0.4), CFrame.new(at + Vector3.new(0, -1.9, 0)), color, Enum.Material.Neon)
	end

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "LobbySpawn"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.CFrame = CFrame.new(origin + Config.LobbyRoom.Spawn + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, math.pi, 0) -- facing +Z, the bays
	spawn.Color = WARM
	spawn.Material = Enum.Material.Metal
	spawn.Duration = 0 -- no spawn forcefield
	-- No visible pad: players drop onto the plaza floor inside its gold ring.
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.CastShadow = false
	spawn.Parent = model

	model.Parent = Workspace

	return {
		model = model,
		spawn = spawn.Position + Vector3.new(0, 3, 0),
	}
end

-- The Hammer Case and the Premium Case on their pedestals (Config.Progress.Cases.Stand), facing the spawn.
-- Client CaseStands adds what differs per player: prompt words, the odds sign and the hammer above.
function World.buildCases(lobby: Lobby)
	local S = Config.Progress.Cases.Stand
	local at: { [string]: Vector3 } = S.At
	local metal, smooth, neon = Enum.Material.Metal, Enum.Material.SmoothPlastic, Enum.Material.Neon
	for kind, offset in at do
		local rich = kind == "premium"
		local model = Instance.new("Model")
		model.Name = if rich then "PremiumCase" else "HammerCase"
		model:SetAttribute("Case", kind)
		local origin = CFrame.lookAt(LOBBY_ORIGIN + offset, LOBBY_ORIGIN + offset + S.Face)
		local glow = if rich then P.CoreGold else P.Blue
		local shell = if rich then Color3.fromRGB(58, 38, 92) else Color3.fromRGB(52, 62, 80)
		local edge = if rich then Color3.fromRGB(176, 128, 36) else P.IvoryPaint
		local function piece(name: string, size: Vector3, pos: Vector3, color: Color3, material: Enum.Material)
			deco(model, name, size, origin * CFrame.new(pos), color, material)
		end
		part(model, "Pedestal", Vector3.new(6.4, 0.8, 4.6), origin * CFrame.new(0, 0.4, 0), GUNMETAL, { Material = metal })
		piece("PedestalGlow", Vector3.new(6.5, 0.14, 4.7), Vector3.new(0, 0.62, 0), glow, neon)
		local base = part(model, "Base", Vector3.new(4.6, 1.7, 2.8), origin * CFrame.new(0, 1.65, 0), shell)
		piece("Seam", Vector3.new(4.64, 0.1, 2.84), Vector3.new(0, 2.5, 0), glow, neon)
		piece("Lid", Vector3.new(4.7, 0.5, 2.9), Vector3.new(0, 2.78, 0), shell, smooth)
		piece("LidTop", Vector3.new(4.1, 0.3, 2.3), Vector3.new(0, 3.12, 0), shell:Lerp(Color3.new(1, 1, 1), 0.1), smooth)
		for _, x in { -1, 1 } do
			for _, z in { -1, 1 } do
				piece("Corner", Vector3.new(0.5, 2.36, 0.5), Vector3.new(x * 2.18, 1.96, z * 1.28), edge, metal)
			end
			piece("Band", Vector3.new(0.44, 2.5, 3.04), Vector3.new(x * 1.15, 2.06, 0), edge, metal) -- over the lid's top, not flush with it
			piece("Handle", Vector3.new(0.24, 0.3, 1.3), Vector3.new(x * 2.5, 1.9, 0), P.Gunmetal, metal)
		end
		piece("Latch", Vector3.new(1.1, 0.95, 0.24), Vector3.new(0, 2.4, -1.5), edge, metal)
		piece("LatchGlow", Vector3.new(0.6, 0.45, 0.1), Vector3.new(0, 2.4, -1.64), glow, neon)
		if rich then
			piece("Crest", Vector3.new(1.3, 0.34, 1.3), Vector3.new(0, 3.4, 0), edge, metal)
			piece("CrestGlow", Vector3.new(0.7, 0.2, 0.7), Vector3.new(0, 3.6, 0), glow, neon)
		end
		for i, name in { "Open", "Details" } do
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = name
			prompt.ActionText = name
			prompt.HoldDuration = 0
			prompt.MaxActivationDistance = S.Prompt
			prompt.RequiresLineOfSight = false
			prompt.KeyboardKeyCode = if i == 1 then Enum.KeyCode.E else S.DetailsKey
			prompt.GamepadKeyCode = if i == 1 then Config.Controls.PromptGamepad else S.DetailsPad
			prompt.UIOffset = Vector2.new(0, (i - 1) * 78)
			if i == 1 then
				prompt:AddTag("BR_CasePrompt") -- client Preferences keeps it on the player's own key
			end
			prompt.Parent = base
		end
		model.PrimaryPart = base
		model:AddTag("BR_CaseStand")
		model.Parent = lobby.model
	end
end

-- A neon arch standing on the floor at `at`, opening toward `facing`, with a PRACTICE sign above it.
-- Returns the invisible, non-colliding trigger part inside it.
local function portal(model: Model, name: string, at: Vector3, facing: Vector3, color: Color3): Part
	local cf = CFrame.lookAt(at, at + facing)
	local H, halfW = 7.5, 5
	for _, side in { -1, 1 } do
		deco(model, "ArchPost", Vector3.new(2, H, 2), cf * CFrame.new(side * (halfW + 1), H / 2, 0), GUNMETAL, Enum.Material.Metal)
		deco(model, "ArchStripe", Vector3.new(0.6, H - 0.5, 2.2), cf * CFrame.new(side * (halfW + 1), H / 2, 0), color, Enum.Material.Neon)
	end
	deco(model, "ArchLintel", Vector3.new(2 * halfW + 4, 2, 2), cf * CFrame.new(0, H + 1, 0), GUNMETAL, Enum.Material.Metal)
	deco(model, "ArchStripe", Vector3.new(2 * halfW + 4, 0.6, 2.2), cf * CFrame.new(0, H + 1, 0), color, Enum.Material.Neon)
	-- Faint energy film across the opening.
	deco(model, "PortalFilm", Vector3.new(2 * halfW, H, 0.2), cf * CFrame.new(0, H / 2, 0), color, Enum.Material.ForceField).Transparency = 0.6
	local board = deco(model, "PortalSign", Vector3.new(2 * halfW + 4, 3.2, 0.4), cf * CFrame.new(0, H + 3.4, 0), GUNMETAL, Enum.Material.Metal)
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 40
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.TextColor3 = WARM
	label.Font = Enum.Font.FredokaOne
	label.Text = "PRACTICE"
	label.Parent = sg
	sg.Parent = board
	-- Needs CanTouch (unlike deco) so Touched fires; never collides or blocks queries.
	return part(model, name, Vector3.new(2 * halfW, H, 3), cf * CFrame.new(0, H / 2, 0), color, {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = true,
	})
end

-- The practice room: a small violet pitch beside the lobby with one goal, a bomb spot and a dummy
-- spot, plus the entry portal in the lobby and the exit portal at the room's spawn end.
-- Layout (X runs along the pitch; the goal is at -X, the spawn at +X).
function World.buildPractice(lobby: Lobby): PracticeRoom
	local model = Instance.new("Model")
	model.Name = "PracticeRoom"
	local origin = PRACTICE_ORIGIN
	local violet = P.Violet
	local L, W = Config.Practice.RoomLength, Config.Practice.RoomWidth
	local halfL, halfW = L / 2, W / 2
	fillLights(model, origin, halfL, halfW, WARM:Lerp(violet, 0.3))

	deck(model, "Floor", Vector3.new(L, 2, W), CFrame.new(origin + Vector3.new(0, -1, 0)), tint(violet))
	halfway(model, origin, CENTRE_R, halfW)
	centreSpot(model, origin)
	for _, sign in { -1, 1 } do
		local zc = origin + Vector3.new(0, 0, sign * (halfW + 1))
		wall(model, zc, L + 4, 2)
		trim(model, zc, L + 4, 2, violet)
		local xc = origin + Vector3.new(sign * (halfL + 1), 0, 0)
		wall(model, xc, 2, W)
		trim(model, xc, 2, W, violet)
	end
	part(model, "Ceiling", Vector3.new(L, 2, W), CFrame.new(origin + Vector3.new(0, 92, 0)), GUNMETAL, { Transparency = 1 })

	-- Warm-white sign on the inside of the back wall.
	local signAt = origin + Vector3.new(0, 8, halfW - 0.2)
	local board = deco(model, "PracticeSign", Vector3.new(30, 4.4, 0.4), CFrame.new(signAt), GUNMETAL, Enum.Material.Metal)
	deco(model, "PracticeSignStripe", Vector3.new(30.4, 0.5, 0.5), CFrame.new(signAt + Vector3.new(0, -2.4, 0)), violet, Enum.Material.Neon)
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front -- identity rotation: the front face (-Z) looks into the room
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 40
	local title = Instance.new("TextLabel")
	title.Size = UDim2.fromScale(1, 1)
	title.BackgroundTransparency = 1
	title.TextScaled = true
	title.TextColor3 = WARM
	title.Font = Enum.Font.FredokaOne
	title.Text = "PRACTICE"
	title.Parent = sg
	sg.Parent = board

	-- Off to the side of the dummy (which stands on the centre line near this end).
	local goalBox: GoalPad = { center = origin + Vector3.new(-(halfL - Config.Goal.WallGap), 0, -16), radius = Config.Goal.Radius }
	goal(model, "Practice", goalBox, violet, -Vector3.xAxis)

	-- Dressing outside the walls only.
	for _, sign in { -1, 1 } do
		pipe(model, origin + Vector3.new(sign * (halfL + 5), 1.2, 0), W, false)
		for _, zs in { -1, 1 } do
			pylon(model, origin + Vector3.new(sign * (halfL + 8), 0, zs * (halfW + 8)), origin)
		end
	end

	local function clamp(p: Vector3): Vector3
		local d = p - origin
		return origin + Vector3.new(math.clamp(d.X, -(halfL - 2), halfL - 2), d.Y, math.clamp(d.Z, -(halfW - 2), halfW - 2))
	end

	-- Entry on the lobby's -X wall, facing into the lobby.
	local entry = portal(lobby.model, "PracticeEntry", LOBBY_ORIGIN + Config.LobbyRoom.PracticeEntry, Vector3.new(1, 0, 0), violet)
	-- Exit on the room's +X end wall (inner face x = origin.X + halfL), facing into the room.
	local exit = portal(model, "PracticeExit", origin + Vector3.new(halfL - 0.9, 0, 12), Vector3.new(-1, 0, 0), violet)

	local dummySpot = origin + Vector3.new(-halfL + 12, 3, 0)
	local pc = Config.Practice
	local pedestal = deco(model, "SparringSwitch", pc.SparringSwitchSize, CFrame.new(dummySpot + pc.SparringSwitchOffset), violet)
	local sparringPrompt = Instance.new("ProximityPrompt")
	sparringPrompt.ObjectText = "Sparring"
	sparringPrompt.ActionText = if pc.DummySwings then "Turn off" else "Turn on"
	sparringPrompt.HoldDuration = pc.SparringPromptHoldDuration
	sparringPrompt.MaxActivationDistance = pc.SparringPromptDistance
	sparringPrompt.GamepadKeyCode = Config.Controls.PromptGamepad -- X is dash
	sparringPrompt:AddTag("BR_SparringPrompt")
	sparringPrompt.Parent = pedestal

	model.Parent = Workspace
	return {
		model = model,
		spawn = origin + Vector3.new(halfL - 12, 3, 0),
		goal = goalBox,
		bombSpot = origin + Vector3.new(2, 1.5, 0),
		dummySpot = dummySpot,
		sparringPrompt = sparringPrompt,
		entry = entry,
		exit = exit,
		clamp = clamp,
		lobbySpawn = lobby.spawn,
	}
end

-- The code-built dressing that the art replaces (by part name): floor lines, wall trim, banners, the
-- lobby's fill lights (its hall lamps are enough), the practice signs and centre marks, pipes, and the
-- portal arches. Floors, walls, spawns, triggers, the goal, prompts and pylons stay.
local LOBBY_LEGACY = {
	Line = true, Trim = true, Banner = true, BannerStripe = true, FillLight = true,
	ArchPost = true, ArchStripe = true, ArchLintel = true, PortalFilm = true, PortalSign = true,
}
local PRACTICE_LEGACY = {
	Trim = true, Halfway = true, CentreRing = true, CentreRingCore = true, CentreSpot = true, Pipe = true, PipeBand = true,
	PracticeSign = true, PracticeSignStripe = true,
	ArchPost = true, ArchStripe = true, ArchLintel = true, PortalFilm = true, PortalSign = true,
}

-- A collidable one is only hidden, so the walkable space stays exactly the same.
local function swapDressing(model: Model, legacy: { [string]: boolean }, art: Model)
	for _, d in model:GetChildren() do
		if legacy[d.Name] and d:IsA("BasePart") then
			if d.CanCollide then
				d.Transparency, d.CastShadow = 1, false
				d:ClearAllChildren() -- its SurfaceGui text
			else
				d:Destroy()
			end
		end
	end
	art.Parent = model
end

-- The art never collides, so its props get invisible boxes (LobbyCollision, generated
-- from the source scenes) to stop players running through.
local function propCollision(model: Model, origin: Vector3, boxes: { { number } })
	local folder = Instance.new("Folder")
	folder.Name = "PropCollision"
	for _, b in boxes do
		local p = Instance.new("Part")
		p.Name = "PropCollider"
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, true, false, true, false
		p.Transparency = 1
		p.Size = Vector3.new(b[10], b[11], b[12])
		p.CFrame = CFrame.fromMatrix(origin + Vector3.new(b[1], b[2], b[3]), Vector3.new(b[4], b[5], b[6]), Vector3.new(b[7], b[8], b[9]))
		p.Parent = folder
	end
	folder.Parent = model
end

-- Lay the art (Config.Art.Lobby / Practice, loaded by ArtAssets) over the code-built
-- lobby and practice room, once the art has loaded. Display only: with a set missing, its room keeps
-- the code-built look.
function World.dressVenues(lobby: Lobby, practice: PracticeRoom)
	local lobbyArt = ArtAssets.decor("Lobby", LOBBY_ORIGIN)
	if lobbyArt then
		swapDressing(lobby.model, LOBBY_LEGACY, lobbyArt)
		propCollision(lobby.model, LOBBY_ORIGIN, LobbyCollision.Lobby)
	end
	local practiceArt = ArtAssets.decor("Practice", PRACTICE_ORIGIN)
	if practiceArt then
		swapDressing(practice.model, PRACTICE_LEGACY, practiceArt)
		propCollision(practice.model, PRACTICE_ORIGIN, LobbyCollision.Practice)
	end
end

-- Indoor lighting (2026-12-12 evening sprint; every venue is inside a hall, Hall.luau): no sky is
-- seen, so the sun stands high as a neutral overhead key (the hall never casts shadows, and
-- GlobalShadows is off for low-end devices), with a cool ambient fill, a light neutral haze for depth
-- under the roof, and gentle bloom on the neon. Values in Config.Lighting. Characters and the bomb
-- must stay readable: ambient stays high.
local function effect(className: string): Instance
	local e = Lighting:FindFirstChildOfClass(className)
	if not e then
		e = Instance.new(className)
		e.Parent = Lighting
	end
	return e :: Instance
end

function World.setupLighting()
	local c = Config.Lighting
	for k, v in c.Lighting do
		(Lighting :: any)[k] = v
	end
	for className, props in { Atmosphere = c.Atmosphere, BloomEffect = c.Bloom, ColorCorrectionEffect = c.ColorCorrection } do
		local e = effect(className)
		for k, v in props do
			(e :: any)[k] = v
		end
	end
end

-- Tone down every part under `root` (Config.Lighting.ToneDown): Neon a lot, bright paint a little, so
-- the lobby and practice room stop washing out white. Goals (parts or models named "...Goal...") keep
-- full brightness: the scoring ring must stay easy to see. Parts under `skip` keep their colours too.
local function inGoal(d: Instance, root: Instance): boolean
	local node: Instance? = d
	while node and node ~= root do
		if node.Name:find("Goal", 1, true) then
			return true
		end
		node = node.Parent
	end
	return false
end

function World.toneDown(root: Instance, skip: Instance?)
	local t = Config.Lighting.ToneDown
	local black = Color3.new(0, 0, 0)
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and not inGoal(d, root) and not (skip and d:IsDescendantOf(skip)) then
			local _, saturation, value = d.Color:ToHSV()
			if d.Material == Enum.Material.Neon then
				d.Color = d.Color:Lerp(black, if saturation < t.NeutralSaturation then t.Neutral else t.Colour)
			elseif value > t.PaintAbove then
				d.Color = d.Color:Lerp(black, t.Paint * (value - t.PaintAbove) / (1 - t.PaintAbove))
			end
		end
	end
end

-- Is `c` standing on the goal ring? (BombRules.onGoalPad: on it horizontally, feet on the floor.)
function World.onGoal(pad: GoalPad, root: BasePart, humanoid: Humanoid?): boolean
	local standing = (if humanoid then humanoid.HipHeight else 2) + root.Size.Y / 2
	return BombRules.onGoalPad(pad.center, pad.radius, root.Position, standing, Config.Goal.StandTolerance)
end

return World
