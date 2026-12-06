--!strict
-- Builds the lobby (contestant prep bay) and both arenas from code, so the prototype needs no
-- binary place file. Look follows docs/art-direction.md: gunmetal stage, team colour and neon trim.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)
local BombRules = require(ReplicatedStorage:WaitForChild("Shared").Rules.BombRules)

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

-- A goal: a small ring on the floor (team-coloured neon rim, dark core, like a hole to drop the
-- bomb into) with a faint white column of light over it, so it reads from across the pitch. It
-- scores only while the carrier stands on it (World.onGoal). Nothing collides or blocks rays.
local GOAL_CORE = Color3.fromRGB(8, 8, 16)
local function goal(model: Model, teamName: string, pad: GoalPad, color: Color3)
	local r = pad.radius
	local flat = CFrame.Angles(0, 0, math.rad(90)) -- cylinders run along X: stand them on end
	local at = pad.center
	local props = { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Shape = Enum.PartType.Cylinder }
	-- The rim is the scoring edge: its outside is the radius (standing on the light scores).
	local rim = part(model, teamName .. "GoalRim", Vector3.new(0.12, 2 * r, 2 * r), CFrame.new(at + Vector3.new(0, 0.06, 0)) * flat, color, props)
	rim.Material = Enum.Material.Neon
	local core = part(model, teamName .. "GoalCore", Vector3.new(0.14, 2 * r - 1.4, 2 * r - 1.4), CFrame.new(at + Vector3.new(0, 0.08, 0)) * flat, GOAL_CORE, props)
	core.Material = Enum.Material.SmoothPlastic
	local h = Config.Goal.ColumnHeight
	-- A faint white column of light over the ring (the rim and the light carry the team colour).
	local column = part(model, teamName .. "Goal", Vector3.new(h, 2 * r, 2 * r), CFrame.new(at + Vector3.new(0, h / 2 + 0.1, 0)) * flat, Color3.new(1, 1, 1), props)
	column.Material = Enum.Material.Neon
	column.Transparency = 0.92
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 14
	light.Brightness = 2
	light.Parent = rim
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
	goals: { [string]: GoalPad },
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

	local L, W = 160, 130 -- full length (X) and width (Z); 140 x 80 until 2026-12-06 (widened for room to move)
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

	local G = Config.Goal
	local goals: { [string]: GoalPad } = {
		Orange = { center = origin + Vector3.new(-(halfL - G.WallGap), 0, 0), radius = G.Radius },
		Blue = { center = origin + Vector3.new(halfL - G.WallGap, 0, 0), radius = G.Radius },
	}
	goal(model, "Orange", goals.Orange, orange)
	goal(model, "Blue", goals.Blue, blue)

	-- Stadium dressing, outside the walls only.
	for _, sign in { -1, 1 } do
		bleachers(model, origin + Vector3.new(0, 0, sign * (halfW + 2)), Vector3.new(0, 0, sign), Vector3.xAxis, L - 20, 4, if sign < 0 then 0 else 1)
		pipe(model, origin + Vector3.new(sign * (halfL + 5), 1.2, 0), W, false)
		for _, z in { -14, 14 } do
			hazardPanel(model, origin + Vector3.new(sign * (halfL + 9), 0, z), origin + Vector3.new(0, 0, z), 10, 5)
		end
		for _, zs in { -1, 1 } do
			pylon(model, origin + Vector3.new(sign * (halfL + 8), 0, zs * (halfW + 8)), origin)
		end
	end

	local teamSpawns: { [string]: { Vector3 } } = { Orange = {}, Blue = {} }
	-- Spread across the width of each team's half, well back from the centre.
	for _, z in { -38, 0, 38 } do
		table.insert(teamSpawns.Orange, origin + Vector3.new(-(halfL - 26), 3, z))
		table.insert(teamSpawns.Blue, origin + Vector3.new(halfL - 26, 3, z))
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
		-- Goal near the end of the arm: a ring on the floor.
		local pad: GoalPad = { center = origin + d * (R - Config.Goal.WallGap), radius = Config.Goal.Radius }
		goals[arm.team] = pad
		goal(model, arm.team, pad, color)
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
	t.Text = "Grab the bomb. Stand on the enemy goal ring with it before the fuse runs out.\n"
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

	-- Off to the side of the dummy (which stands on the centre line near this end).
	local goalBox: GoalPad = { center = origin + Vector3.new(-(halfL - Config.Goal.WallGap), 0, -16), radius = Config.Goal.Radius }
	goal(model, "Practice", goalBox, violet)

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

-- Is `c` standing on the goal ring? (BombRules.onGoalPad: on it horizontally, feet on the floor.)
function World.onGoal(pad: GoalPad, root: BasePart, humanoid: Humanoid?): boolean
	local standing = (if humanoid then humanoid.HipHeight else 2) + root.Size.Y / 2
	return BombRules.onGoalPad(pad.center, pad.radius, root.Position, standing, Config.Goal.StandTolerance)
end

return World
