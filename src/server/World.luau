--!strict
-- Builds the lobby (contestant prep bay) and both arenas from code, so the prototype needs no
-- binary place file. Look follows docs/art-direction.md: gunmetal stage, team colour and neon trim.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)

local World = {}

export type Box = { center: Vector3, size: Vector3 }

-- One arena. Goals and team spawns are keyed by team name ("Orange", "Blue", ...): each team
-- defends its own goal and scores in any other.
export type Pitch = {
	name: string,
	model: Model,
	centre: Vector3,
	floorY: number,
	goals: { [string]: Box },
	teamSpawns: { [string]: { Vector3 } },
	ffaSpawns: { Vector3 },
	botFolder: Folder,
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
	goal: Box,
	bombSpot: Vector3,
	dummySpot: Vector3,
	sparringPrompt: ProximityPrompt,
	entry: BasePart,
	exit: BasePart,
	clamp: (Vector3) -> Vector3,
	lobbySpawn: Vector3, -- where leaving sends you
}

local P = Config.Palette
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

-- Neon strip just under the top edge of a wall (same footprint as the wall, a hair thicker on its thin axis).
local function trim(model: Model, center: Vector3, sizeX: number, sizeZ: number, color: Color3)
	local sx = if sizeX <= 2 then sizeX + 0.2 else sizeX
	local sz = if sizeZ <= 2 then sizeZ + 0.2 else sizeZ
	deco(model, "Trim", Vector3.new(sx, 0.5, sz), CFrame.new(center + Vector3.new(0, WALL_H - 0.8, 0)), color, Enum.Material.Neon)
end

-- Translucent goal volume (the scoring box) with chunky gunmetal frame, neon stripes and a
-- backboard with a ring on the wall behind it. `out` points from the field towards the wall.
-- The collidable posts and crossbar keep their original size; the chunky cladding is cosmetic.
local function goal(model: Model, teamName: string, box: Box, color: Color3, out: Vector3)
	part(model, teamName .. "Goal", box.size, CFrame.new(box.center), color, {
		Transparency = 0.6,
		CanCollide = false,
		CanQuery = false,
		Material = Enum.Material.ForceField,
	})
	local alongZ = box.size.Z >= box.size.X
	local span = if alongZ then box.size.Z else box.size.X
	local depth = if alongZ then box.size.X else box.size.Z
	local base = Vector3.new(box.center.X, 0, box.center.Z)
	local H = box.size.Y
	for _, offset in { -span / 2, span / 2 } do
		local at = base + (if alongZ then Vector3.new(0, 0, offset) else Vector3.new(offset, 0, 0))
		local mid = at + Vector3.new(0, H / 2, 0)
		part(model, "Post", Vector3.new(1, H, 1), CFrame.new(mid), GUNMETAL, { Material = Enum.Material.Metal })
		deco(model, "PostCladding", Vector3.new(1.8, H, 1.8), CFrame.new(mid), GUNMETAL, Enum.Material.Metal)
		deco(model, "PostStripe", Vector3.new(0.5, H - 1, 1.9), CFrame.new(mid), color, Enum.Material.Neon)
		deco(model, "PostStripe", Vector3.new(1.9, H - 1, 0.5), CFrame.new(mid), color, Enum.Material.Neon)
	end
	local barSize = if alongZ then Vector3.new(1, 1, span + 1) else Vector3.new(span + 1, 1, 1)
	local barAt = base + Vector3.new(0, H, 0)
	part(model, "Crossbar", barSize, CFrame.new(barAt), GUNMETAL, { Material = Enum.Material.Metal })
	local cladSize = if alongZ then Vector3.new(1.8, 1.8, span + 1) else Vector3.new(span + 1, 1.8, 1.8)
	deco(model, "CrossbarCladding", cladSize, CFrame.new(barAt), GUNMETAL, Enum.Material.Metal)
	local stripeSize = if alongZ then Vector3.new(1.9, 0.5, span + 1) else Vector3.new(span + 1, 0.5, 1.9)
	deco(model, "CrossbarStripe", stripeSize, CFrame.new(barAt), color, Enum.Material.Neon)

	-- Backboard flush on the wall's inner face, with a neon ring in front of it.
	local face = box.center + out * (depth / 2 - 0.1)
	local boardSize = if alongZ then Vector3.new(0.2, H, span) else Vector3.new(span, H, 0.2)
	deco(model, "Backboard", boardSize, CFrame.new(face), tint(color):Lerp(color, 0.4))
	-- Cylinders point along their local X; turn them to face along the goal's depth axis.
	local rot = if alongZ then CFrame.identity else CFrame.Angles(0, math.rad(90), 0)
	local ringAt = box.center + out * (depth / 2 - 0.3)
	deco(model, "Ring", Vector3.new(0.2, H, H), CFrame.new(ringAt) * rot, color, Enum.Material.Neon).Shape = Enum.PartType.Cylinder
	deco(model, "RingCore", Vector3.new(0.2, H - 2.4, H - 2.4), CFrame.new(box.center + out * (depth / 2 - 0.5)) * rot, GUNMETAL, Enum.Material.Metal).Shape =
		Enum.PartType.Cylinder
end

local function centreSpot(model: Model, origin: Vector3)
	part(model, "CentreSpot", Vector3.new(0.1, 8, 8), CFrame.new(origin + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, 0, math.rad(90)), WARM, {
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
	})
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
	deco(model, "PylonLamp", Vector3.new(8, 4, 0.3), head * CFrame.new(0, 0, -1.1), WARM, Enum.Material.Neon)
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
		local x = -w / 2 + (2 * k + 1.5) * (w / (2 * n))
		deco(model, "HazardStripe", Vector3.new(w / (2 * n), h - 0.6, 0.5), cf * CFrame.new(x, 0, 0), WARM)
	end
end

local function newPitch(
	name: string,
	model: Model,
	origin: Vector3,
	goals: { [string]: Box },
	teamSpawns: { [string]: { Vector3 } },
	ffaSpawns: { Vector3 },
	clamp: (Vector3) -> Vector3
): Pitch
	local botFolder = Instance.new("Folder")
	botFolder.Name = "Bots"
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

-- Rectangular pitch: Orange goal at -X, Blue goal at +X. Used by Free-for-all (either goal) and 2 Teams.
function World.buildRectPitch(origin: Vector3, teamColors: { [string]: Color3 }): Pitch
	local model = Instance.new("Model")
	model.Name = "Pitch"

	local L, W = 140, 80 -- full length (X) and width (Z)
	local halfL, halfW = L / 2, W / 2
	local orange, blue = teamColors.Orange, teamColors.Blue

	-- Each half of the floor is tinted towards the team defending that side.
	part(model, "FloorOrange", Vector3.new(L / 2, 2, W), CFrame.new(origin + Vector3.new(-L / 4, -1, 0)), tint(orange), { Material = Enum.Material.DiamondPlate })
	part(model, "FloorBlue", Vector3.new(L / 2, 2, W), CFrame.new(origin + Vector3.new(L / 4, -1, 0)), tint(blue), { Material = Enum.Material.DiamondPlate })
	part(model, "Halfway", Vector3.new(0.4, 0.05, W), CFrame.new(origin + Vector3.new(0, 0.03, 0)), WARM, { CanCollide = false })
	centreSpot(model, origin)
	for _, sign in { -1, 1 } do
		local zc = origin + Vector3.new(0, 0, sign * (halfW + 1))
		wall(model, zc, L + 4, 2)
		trim(model, zc + Vector3.new(-(L + 4) / 4, 0, 0), (L + 4) / 2, 2, orange)
		trim(model, zc + Vector3.new((L + 4) / 4, 0, 0), (L + 4) / 2, 2, blue)
		local xc = origin + Vector3.new(sign * (halfL + 1), 0, 0)
		wall(model, xc, 2, W)
		trim(model, xc, 2, W, if sign < 0 then orange else blue)
	end
	part(model, "Ceiling", Vector3.new(L, 2, W), CFrame.new(origin + Vector3.new(0, 92, 0)), GUNMETAL, { Transparency = 1 })

	local goalSize = Vector3.new(8, 10, 20)
	local goals: { [string]: Box } = {
		Orange = { center = origin + Vector3.new(-(halfL - 4), 5, 0), size = goalSize },
		Blue = { center = origin + Vector3.new(halfL - 4, 5, 0), size = goalSize },
	}
	goal(model, "Orange", goals.Orange, orange, Vector3.new(-1, 0, 0))
	goal(model, "Blue", goals.Blue, blue, Vector3.new(1, 0, 0))

	-- Stadium dressing, outside the walls only.
	for _, sign in { -1, 1 } do
		bleachers(model, origin + Vector3.new(0, 0, sign * (halfW + 2)), Vector3.new(0, 0, sign), Vector3.xAxis, 120, 4, if sign < 0 then 0 else 1)
		pipe(model, origin + Vector3.new(sign * (halfL + 5), 1.2, 0), W, false)
		for _, z in { -14, 14 } do
			hazardPanel(model, origin + Vector3.new(sign * (halfL + 9), 0, z), origin + Vector3.new(0, 0, z), 10, 5)
		end
		for _, zs in { -1, 1 } do
			pylon(model, origin + Vector3.new(sign * (halfL + 8), 0, zs * (halfW + 8)), origin)
		end
	end

	local teamSpawns: { [string]: { Vector3 } } = { Orange = {}, Blue = {} }
	for _, z in { -15, 0, 15 } do
		table.insert(teamSpawns.Orange, origin + Vector3.new(-45, 3, z))
		table.insert(teamSpawns.Blue, origin + Vector3.new(45, 3, z))
	end
	local ffaSpawns: { Vector3 } = {}
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		table.insert(ffaSpawns, origin + Vector3.new(math.cos(a) * 32, 3, math.sin(a) * 28))
	end

	local function clamp(p: Vector3): Vector3
		local d = p - origin
		return origin + Vector3.new(math.clamp(d.X, -(halfL - 2), halfL - 2), d.Y, math.clamp(d.Z, -(halfW - 2), halfW - 2))
	end

	return newPitch("Rect", model, origin, goals, teamSpawns, ffaSpawns, clamp)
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
	part(model, "FloorCentre", Vector3.new(2 * S, 2, 2 * S), CFrame.new(origin + Vector3.new(0, -1, 0)), GUNMETAL:Lerp(WARM, 0.12), { Material = Enum.Material.DiamondPlate })
	centreSpot(model, origin)
	part(model, "CeilingX", Vector3.new(2 * R, 2, 2 * S), CFrame.new(origin + Vector3.new(0, 92, 0)), GUNMETAL, { Transparency = 1 })
	part(model, "CeilingZ", Vector3.new(2 * S, 2, 2 * R), CFrame.new(origin + Vector3.new(0, 92, 0)), GUNMETAL, { Transparency = 1 })

	local arms = {
		{ team = "Orange", dir = Vector3.new(-1, 0, 0) },
		{ team = "Blue", dir = Vector3.new(1, 0, 0) },
		{ team = "Green", dir = Vector3.new(0, 0, -1) },
		{ team = "Violet", dir = Vector3.new(0, 0, 1) },
	}
	local goals: { [string]: Box } = {}
	local teamSpawns: { [string]: { Vector3 } } = {}
	local ffaSpawns: { Vector3 } = {}
	for index, arm in arms do
		local d = arm.dir
		local color = teamColors[arm.team]
		local alongX = d.X ~= 0
		local perp = if alongX then Vector3.new(0, 0, 1) else Vector3.new(1, 0, 0)
		-- Floor arm, tinted, with a warm-white line where it meets the centre square.
		local armSize = if alongX then Vector3.new(A, 2, 2 * S) else Vector3.new(2 * S, 2, A)
		part(model, "Floor" .. arm.team, armSize, CFrame.new(origin + d * ((S + R) / 2) + Vector3.new(0, -1, 0)), tint(color), { Material = Enum.Material.DiamondPlate })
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
		-- Goal at the end of the arm, its mouth across the arm.
		local size = if alongX then Vector3.new(8, 10, 20) else Vector3.new(20, 10, 8)
		local box: Box = { center = origin + d * (R - 4) + Vector3.new(0, 5, 0), size = size }
		goals[arm.team] = box
		goal(model, arm.team, box, color, d)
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
	local origin = Vector3.new(0, 0, 250)

	part(model, "Floor", Vector3.new(80, 2, 60), CFrame.new(origin + Vector3.new(0, -1, 0)), GUNMETAL:Lerp(WARM, 0.1), {
		Material = Enum.Material.DiamondPlate,
	})
	local function line(size: Vector3, at: Vector3)
		part(model, "Line", size, CFrame.new(origin + at + Vector3.new(0, 0.03, 0)), WARM, { CanCollide = false })
	end
	line(Vector3.new(76, 0.05, 0.4), Vector3.new(0, 0, -27))
	line(Vector3.new(76, 0.05, 0.4), Vector3.new(0, 0, 27))
	line(Vector3.new(0.4, 0.05, 54), Vector3.new(-38, 0, 0))
	line(Vector3.new(0.4, 0.05, 54), Vector3.new(38, 0, 0))
	line(Vector3.new(0.4, 0.05, 54), Vector3.new(0, 0, 0))
	for _, sign in { -1, 1 } do
		part(model, "Wall", Vector3.new(80, 6, 2), CFrame.new(origin + Vector3.new(0, 3, sign * 31)), GUNMETAL, { Material = Enum.Material.Metal })
		part(model, "Wall", Vector3.new(2, 6, 60), CFrame.new(origin + Vector3.new(sign * 41, 3, 0)), GUNMETAL, { Material = Enum.Material.Metal })
		deco(model, "Trim", Vector3.new(80, 0.4, 2.2), CFrame.new(origin + Vector3.new(0, 5.2, sign * 31)), WARM, Enum.Material.Neon)
	end
	-- Team banners along the back wall (behind the spawn).
	for i, color in ACCENTS do
		local x = (i - 2.5) * 16
		local at = origin + Vector3.new(x, 3.2, -29.8)
		deco(model, "Banner", Vector3.new(8, 4.4, 0.3), CFrame.new(at), tint(color):Lerp(color, 0.5))
		deco(model, "BannerStripe", Vector3.new(8.2, 0.6, 0.4), CFrame.new(at + Vector3.new(0, -1.9, 0)), color, Enum.Material.Neon)
	end

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "LobbySpawn"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.CFrame = CFrame.new(origin + Vector3.new(0, 0.5, -18))
	spawn.Color = WARM
	spawn.Material = Enum.Material.Metal
	spawn.Duration = 0 -- no spawn forcefield
	spawn.Parent = model

	local sign = part(model, "HowTo", Vector3.new(30, 10, 1), CFrame.new(origin + Vector3.new(0, 6, 29)), GUNMETAL, { Material = Enum.Material.Metal })
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 30
	local title = Instance.new("TextLabel")
	title.Size = UDim2.fromScale(1, 0.3)
	title.BackgroundTransparency = 1
	title.TextScaled = true
	title.TextColor3 = WARM
	title.Font = Enum.Font.FredokaOne
	title.Text = "BOMB RUSH"
	title.Parent = sg
	local t = Instance.new("TextLabel")
	t.Position = UDim2.fromScale(0, 0.3)
	t.Size = UDim2.fromScale(1, 0.7)
	t.BackgroundTransparency = 1
	t.TextScaled = true
	t.TextColor3 = WARM
	t.Font = Enum.Font.GothamBold
	t.Text = "Grab the bomb. Carry it into the enemy goal before the fuse runs out.\n"
		.. "Swing: Click / R2   Parry: F / L2   Dash: Q / X\nVote for the next match at the top of the screen."
	t.Parent = sg
	sg.Parent = sign -- Front face (-Z) points back toward the spawn

	model.Parent = Workspace

	return {
		model = model,
		spawn = spawn.Position + Vector3.new(0, 3, 0),
	}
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
	local origin = Vector3.new(-250, 0, 250)
	local violet = P.Violet
	local L, W = Config.Practice.RoomLength, Config.Practice.RoomWidth
	local halfL, halfW = L / 2, W / 2

	part(model, "Floor", Vector3.new(L, 2, W), CFrame.new(origin + Vector3.new(0, -1, 0)), tint(violet), { Material = Enum.Material.DiamondPlate })
	part(model, "Halfway", Vector3.new(0.4, 0.05, W), CFrame.new(origin + Vector3.new(0, 0.03, 0)), WARM, { CanCollide = false })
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

	local goalBox: Box = { center = origin + Vector3.new(-(halfL - 4), 5, 0), size = Vector3.new(8, 10, 20) }
	goal(model, "Practice", goalBox, violet, Vector3.new(-1, 0, 0))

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

	-- Entry on the lobby's -X wall (inner face x = -40), facing into the lobby.
	local entry = portal(lobby.model, "PracticeEntry", Vector3.new(-39, 0, 250), Vector3.new(1, 0, 0), violet)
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

-- Bright broadcast-stadium lighting. Effects are only created if missing.
function World.setupLighting()
	Lighting.ClockTime = 13
	Lighting.Brightness = 2.6
	Lighting.Ambient = Color3.fromRGB(110, 115, 130)
	Lighting.OutdoorAmbient = Color3.fromRGB(140, 145, 160)
	Lighting.ColorShift_Top = Color3.fromRGB(255, 244, 225)
	Lighting.EnvironmentDiffuseScale = 0.5
	Lighting.EnvironmentSpecularScale = 0.5

	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local a = Instance.new("Atmosphere")
		a.Density = 0.22
		a.Offset = 0.1
		a.Color = Color3.fromRGB(190, 215, 245)
		a.Decay = Color3.fromRGB(150, 170, 200)
		a.Glare = 0
		a.Haze = 0.8
		a.Parent = Lighting
	end
	if not Lighting:FindFirstChildOfClass("BloomEffect") then
		local b = Instance.new("BloomEffect")
		b.Intensity = 0.35
		b.Size = 24
		b.Threshold = 1.1
		b.Parent = Lighting
	end
	if not Lighting:FindFirstChildOfClass("ColorCorrectionEffect") then
		local c = Instance.new("ColorCorrectionEffect")
		c.Saturation = 0.15
		c.Contrast = 0.1
		c.Parent = Lighting
	end
end

-- Axis-aligned containment test for goal volumes.
function World.inBox(box: Box, pos: Vector3): boolean
	local d = pos - box.center
	local h = box.size / 2
	return math.abs(d.X) <= h.X and math.abs(d.Y) <= h.Y + 2 and math.abs(d.Z) <= h.Z
end

return World
