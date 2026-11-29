--!strict
-- Builds the grey-box lobby and both arenas from code, so the prototype needs no binary place file.

local Workspace = game:GetService("Workspace")

local World = {}

export type Box = { center: Vector3, size: Vector3 }

-- One arena. Goals and team spawns are keyed by team name ("Red", "Blue", ...): each team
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
	clamp: (Vector3) -> Vector3, -- nearest point on this pitch's floor, inside the walls
}

export type Lobby = {
	model: Model,
	spawn: Vector3,
}

local GREY = Color3.fromRGB(163, 162, 165)
local DARK = Color3.fromRGB(90, 90, 95)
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

-- A visible wall plus a tall invisible barrier above it, so knockback can't launch anyone out.
-- `center` is on the floor; `sizeX`/`sizeZ` are its footprint.
local function wall(model: Model, center: Vector3, sizeX: number, sizeZ: number)
	part(model, "Wall", Vector3.new(sizeX, WALL_H, sizeZ), CFrame.new(center + Vector3.new(0, WALL_H / 2, 0)), DARK)
	part(model, "Barrier", Vector3.new(sizeX, 80, sizeZ), CFrame.new(center + Vector3.new(0, 40 + WALL_H, 0)), DARK, { Transparency = 1 })
end

-- Translucent goal volume with posts and a crossbar. The goal mouth spans its wider horizontal axis.
local function goal(model: Model, teamName: string, box: Box, color: Color3)
	part(model, teamName .. "Goal", box.size, CFrame.new(box.center), color, {
		Transparency = 0.6,
		CanCollide = false,
		CanQuery = false,
		Material = Enum.Material.ForceField,
	})
	local alongZ = box.size.Z >= box.size.X
	local span = if alongZ then box.size.Z else box.size.X
	local base = Vector3.new(box.center.X, 0, box.center.Z)
	for _, offset in { -span / 2, span / 2 } do
		local at = base + (if alongZ then Vector3.new(0, 0, offset) else Vector3.new(offset, 0, 0))
		part(model, "Post", Vector3.new(1, box.size.Y, 1), CFrame.new(at + Vector3.new(0, box.size.Y / 2, 0)), color)
	end
	local barSize = if alongZ then Vector3.new(1, 1, span + 1) else Vector3.new(span + 1, 1, 1)
	part(model, "Crossbar", barSize, CFrame.new(base + Vector3.new(0, box.size.Y, 0)), color)
end

local function centreSpot(model: Model, origin: Vector3)
	part(model, "CentreSpot", Vector3.new(0.1, 8, 8), CFrame.new(origin + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.new(1, 1, 1), {
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
	})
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

-- Rectangular pitch: Red goal at -X, Blue goal at +X. Used by Free-for-all (either goal) and 2 Teams.
function World.buildRectPitch(origin: Vector3, teamColors: { [string]: Color3 }): Pitch
	local model = Instance.new("Model")
	model.Name = "Pitch"

	local L, W = 140, 80 -- full length (X) and width (Z)
	local halfL, halfW = L / 2, W / 2

	part(model, "Floor", Vector3.new(L, 2, W), CFrame.new(origin + Vector3.new(0, -1, 0)), GREY, { Material = Enum.Material.Concrete })
	part(model, "Halfway", Vector3.new(0.4, 0.05, W), CFrame.new(origin + Vector3.new(0, 0.03, 0)), Color3.new(1, 1, 1), { CanCollide = false })
	centreSpot(model, origin)
	for _, sign in { -1, 1 } do
		wall(model, origin + Vector3.new(0, 0, sign * (halfW + 1)), L + 4, 2)
		wall(model, origin + Vector3.new(sign * (halfL + 1), 0, 0), 2, W)
	end
	part(model, "Ceiling", Vector3.new(L, 2, W), CFrame.new(origin + Vector3.new(0, 92, 0)), DARK, { Transparency = 1 })

	local goalSize = Vector3.new(8, 10, 20)
	local goals: { [string]: Box } = {
		Red = { center = origin + Vector3.new(-(halfL - 4), 5, 0), size = goalSize },
		Blue = { center = origin + Vector3.new(halfL - 4, 5, 0), size = goalSize },
	}
	for teamName, box in goals do
		goal(model, teamName, box, teamColors[teamName])
	end

	local teamSpawns: { [string]: { Vector3 } } = { Red = {}, Blue = {} }
	for _, z in { -15, 0, 15 } do
		table.insert(teamSpawns.Red, origin + Vector3.new(-45, 3, z))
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
-- of each arm. Red -X, Blue +X, Green -Z, Yellow +Z.
function World.buildPlusPitch(origin: Vector3, teamColors: { [string]: Color3 }): Pitch
	local model = Instance.new("Model")
	model.Name = "PlusPitch"

	local S = 20 -- half the arm width (and of the centre square)
	local R = 75 -- centre to the end of each arm
	local A = R - S -- arm length

	part(model, "FloorX", Vector3.new(2 * R, 2, 2 * S), CFrame.new(origin + Vector3.new(0, -1, 0)), GREY, { Material = Enum.Material.Concrete })
	part(model, "FloorZ", Vector3.new(2 * S, 2, 2 * R), CFrame.new(origin + Vector3.new(0, -1.001, 0)), GREY, { Material = Enum.Material.Concrete })
	centreSpot(model, origin)
	part(model, "CeilingX", Vector3.new(2 * R, 2, 2 * S), CFrame.new(origin + Vector3.new(0, 92, 0)), DARK, { Transparency = 1 })
	part(model, "CeilingZ", Vector3.new(2 * S, 2, 2 * R), CFrame.new(origin + Vector3.new(0, 92, 0)), DARK, { Transparency = 1 })

	local arms = {
		{ team = "Red", dir = Vector3.new(-1, 0, 0) },
		{ team = "Blue", dir = Vector3.new(1, 0, 0) },
		{ team = "Green", dir = Vector3.new(0, 0, -1) },
		{ team = "Yellow", dir = Vector3.new(0, 0, 1) },
	}
	local goals: { [string]: Box } = {}
	local teamSpawns: { [string]: { Vector3 } } = {}
	local ffaSpawns: { Vector3 } = {}
	for _, arm in arms do
		local d = arm.dir
		local alongX = d.X ~= 0
		local perp = if alongX then Vector3.new(0, 0, 1) else Vector3.new(1, 0, 0)
		-- End wall across the arm, and a side wall along each edge of it.
		local endCenter = origin + d * (R + 1)
		if alongX then
			wall(model, endCenter, 2, 2 * S + 4)
		else
			wall(model, endCenter, 2 * S + 4, 2)
		end
		for _, side in { -1, 1 } do
			local c = origin + d * ((S + R) / 2) + perp * side * (S + 1)
			if alongX then
				wall(model, c, A + 4, 2)
			else
				wall(model, c, 2, A + 4)
			end
		end
		-- Goal at the end of the arm, its mouth across the arm.
		local size = if alongX then Vector3.new(8, 10, 20) else Vector3.new(20, 10, 8)
		local box: Box = { center = origin + d * (R - 4) + Vector3.new(0, 5, 0), size = size }
		goals[arm.team] = box
		goal(model, arm.team, box, teamColors[arm.team])
		-- Team spawns partway down their own arm.
		local spawns: { Vector3 } = {}
		for _, offset in { -10, 0, 10 } do
			table.insert(spawns, origin + d * 45 + perp * offset + Vector3.new(0, 3, 0))
		end
		teamSpawns[arm.team] = spawns
		table.insert(ffaSpawns, origin + d * 35 + Vector3.new(0, 3, 0))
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

	return newPitch("Plus", model, origin, goals, teamSpawns, ffaSpawns, clamp)
end

function World.buildLobby(): Lobby
	local model = Instance.new("Model")
	model.Name = "Lobby"
	local origin = Vector3.new(0, 0, 250)

	part(model, "Floor", Vector3.new(80, 2, 60), CFrame.new(origin + Vector3.new(0, -1, 0)), Color3.fromRGB(120, 160, 120), {
		Material = Enum.Material.Grass,
	})
	for _, sign in { -1, 1 } do
		part(model, "Wall", Vector3.new(80, 6, 2), CFrame.new(origin + Vector3.new(0, 3, sign * 31)), DARK)
		part(model, "Wall", Vector3.new(2, 6, 60), CFrame.new(origin + Vector3.new(sign * 41, 3, 0)), DARK)
	end

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "LobbySpawn"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.CFrame = CFrame.new(origin + Vector3.new(0, 0.5, -18))
	spawn.Color = Color3.fromRGB(240, 240, 240)
	spawn.Duration = 0 -- no spawn forcefield
	spawn.Parent = model

	local sign = part(model, "HowTo", Vector3.new(30, 10, 1), CFrame.new(origin + Vector3.new(0, 6, 29)), DARK)
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 30
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.TextScaled = true
	t.TextColor3 = Color3.new(1, 1, 1)
	t.Font = Enum.Font.GothamBold
	t.Text = "BOMB RUSH\nGrab the bomb. Carry it into the enemy goal before the fuse runs out.\n"
		.. "Swing: Click / R2   Parry: F / L2   Dash: Q / X\nVote for the next match at the top of the screen."
	t.Parent = sg
	sg.Parent = sign -- Front face (-Z) points back toward the spawn

	model.Parent = Workspace

	return {
		model = model,
		spawn = spawn.Position + Vector3.new(0, 3, 0),
	}
end

-- Axis-aligned containment test for goal volumes.
function World.inBox(box: Box, pos: Vector3): boolean
	local d = pos - box.center
	local h = box.size / 2
	return math.abs(d.X) <= h.X and math.abs(d.Y) <= h.Y + 2 and math.abs(d.Z) <= h.Z
end

return World
