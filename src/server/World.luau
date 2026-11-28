--!strict
-- Builds the grey-box lobby and pitch from code, so the prototype needs no binary place file.

local Workspace = game:GetService("Workspace")

local World = {}

export type Box = { center: Vector3, size: Vector3 }

export type Pitch = {
	model: Model,
	centre: Vector3,
	floorY: number,
	halfLength: number,
	halfWidth: number,
	goals: { Red: Box, Blue: Box }, -- Red DEFENDS the Red goal; Red scores in the Blue goal
	teamSpawns: { Red: { Vector3 }, Blue: { Vector3 } },
	ffaSpawns: { Vector3 },
	botFolder: Folder,
}

export type Lobby = {
	model: Model,
	spawn: Vector3,
	pads: { Team: BasePart, FFA: BasePart },
}

local GREY = Color3.fromRGB(163, 162, 165)
local DARK = Color3.fromRGB(90, 90, 95)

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

local function label(adornee: BasePart, text: string, offsetY: number): TextLabel
	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Size = UDim2.fromOffset(260, 70)
	gui.StudsOffset = Vector3.new(0, offsetY, 0)
	gui.AlwaysOnTop = true
	gui.Adornee = adornee
	local t = Instance.new("TextLabel")
	t.Name = "Text"
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.TextScaled = true
	t.Font = Enum.Font.GothamBlack
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0.3
	t.Text = text
	t.Parent = gui
	gui.Parent = adornee
	return t
end

function World.buildPitch(teamColors: { Red: Color3, Blue: Color3 }): Pitch
	local model = Instance.new("Model")
	model.Name = "Pitch"

	local L, W = 140, 80 -- full length (X) and width (Z)
	local halfL, halfW = L / 2, W / 2
	local wallH = 12

	part(model, "Floor", Vector3.new(L, 2, W), CFrame.new(0, -1, 0), GREY, { Material = Enum.Material.Concrete })
	-- Halfway line and centre spot.
	part(model, "Halfway", Vector3.new(0.4, 0.05, W), CFrame.new(0, 0.03, 0), Color3.new(1, 1, 1), { CanCollide = false })
	part(model, "CentreSpot", Vector3.new(0.1, 8, 8), CFrame.new(0, 0.05, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.new(1, 1, 1), {
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
	})

	-- Visible walls plus tall invisible walls so knockback can't launch anyone out.
	for _, sign in { -1, 1 } do
		part(model, "SideWall", Vector3.new(L, wallH, 2), CFrame.new(0, wallH / 2, sign * (halfW + 1)), DARK)
		part(model, "EndWall", Vector3.new(2, wallH, W), CFrame.new(sign * (halfL + 1), wallH / 2, 0), DARK)
		part(model, "SideBarrier", Vector3.new(L, 80, 2), CFrame.new(0, 40 + wallH, sign * (halfW + 1)), DARK, { Transparency = 1 })
		part(model, "EndBarrier", Vector3.new(2, 80, W), CFrame.new(sign * (halfL + 1), 40 + wallH, 0), DARK, { Transparency = 1 })
	end
	part(model, "Ceiling", Vector3.new(L, 2, W), CFrame.new(0, 92, 0), DARK, { Transparency = 1 })

	-- Goals: translucent volumes at each end. Red goal at -X, Blue goal at +X.
	local goalSize = Vector3.new(8, 10, 20)
	local goals = {
		Red = { center = Vector3.new(-(halfL - 4), 5, 0), size = goalSize },
		Blue = { center = Vector3.new(halfL - 4, 5, 0), size = goalSize },
	}
	for teamName, box in goals do
		local color = (teamColors :: any)[teamName]
		part(model, teamName .. "Goal", box.size, CFrame.new(box.center), color, {
			Transparency = 0.6,
			CanCollide = false,
			CanQuery = false,
			Material = Enum.Material.ForceField,
		})
		-- Goal posts for readability.
		for _, z in { -box.size.Z / 2, box.size.Z / 2 } do
			part(model, "Post", Vector3.new(1, box.size.Y, 1), CFrame.new(box.center.X, box.size.Y / 2, z), color)
		end
		part(model, "Crossbar", Vector3.new(1, 1, box.size.Z + 1), CFrame.new(box.center.X, box.size.Y, 0), color)
	end

	local teamSpawns = { Red = {} :: { Vector3 }, Blue = {} :: { Vector3 } }
	for _, z in { -15, 0, 15 } do
		table.insert(teamSpawns.Red, Vector3.new(-45, 3, z))
		table.insert(teamSpawns.Blue, Vector3.new(45, 3, z))
	end
	local ffaSpawns: { Vector3 } = {}
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		table.insert(ffaSpawns, Vector3.new(math.cos(a) * 32, 3, math.sin(a) * 28))
	end

	local botFolder = Instance.new("Folder")
	botFolder.Name = "Bots"
	botFolder.Parent = model

	model.Parent = Workspace

	return {
		model = model,
		centre = Vector3.new(0, 1.5, 0),
		floorY = 0,
		halfLength = halfL,
		halfWidth = halfW,
		goals = goals,
		teamSpawns = teamSpawns,
		ffaSpawns = ffaSpawns,
		botFolder = botFolder,
	}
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

	local teamPad = part(model, "TeamPad", Vector3.new(14, 1, 14), CFrame.new(origin + Vector3.new(-16, 0.5, 8)), Color3.fromRGB(60, 200, 120), {
		Material = Enum.Material.Neon,
	})
	local ffaPad = part(model, "FFAPad", Vector3.new(14, 1, 14), CFrame.new(origin + Vector3.new(16, 0.5, 8)), Color3.fromRGB(170, 90, 230), {
		Material = Enum.Material.Neon,
	})
	label(teamPad, "TEAM 3v3", 6)
	label(ffaPad, "FREE-FOR-ALL", 6)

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
		.. "Swing: Click / R2   Parry: F / L2   Dash: Q / X\nStand on a pad to queue."
	t.Parent = sg
	sg.Parent = sign -- Front face (-Z) points back toward the spawn

	model.Parent = Workspace

	return {
		model = model,
		spawn = spawn.Position + Vector3.new(0, 3, 0),
		pads = { Team = teamPad, FFA = ffaPad },
	}
end

-- Axis-aligned containment test for goal volumes.
function World.inBox(box: Box, pos: Vector3): boolean
	local d = pos - box.center
	local h = box.size / 2
	return math.abs(d.X) <= h.X and math.abs(d.Y) <= h.Y + 2 and math.abs(d.Z) <= h.Z
end

return World
