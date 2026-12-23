--!strict
-- One learner's private tutorial lane (server/Tutorial), built from code: a closed corridor along +Z, split into
-- sections by doors, so the only way is forward. Distances come from Config.Tutorial, in studs from the spawn.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)
local World = require(script.Parent.World)

local T = Config.Tutorial
local P = Config.Palette
local kit = World.kit

local LOCK = "rbxassetid://104400752087406" -- the HUD's padlock (client/Icons)

export type Room = {
	model: Model,
	origin: Vector3,
	spawn: Vector3, -- where a fall puts them back: moves on with the lesson
	goal: World.GoalPad,
	bombSpot: Vector3,
	clamp: (Vector3) -> Vector3,
	lobbySpawn: Vector3,
	enemies: Folder,
	at: (s: number, y: number?) -> Vector3, -- the middle of the lane, `s` studs along it
	open: (step: string, instant: boolean?) -> (), -- the door that waits for `step`
	lowerHurdle: () -> (),
}

local TutorialRoom = {}

-- A door is one solid part (Combat's wall checks look at the arena's direct children), dressed with a SurfaceGui.
local function buildDoor(model: Model, at: Vector3): Part
	local size = Vector3.new(2 * T.HalfWidth, T.Height, 1)
	local door = kit.part(model, "Door", size, CFrame.new(at + Vector3.new(0, T.Height / 2, 0)), P.Gunmetal:Lerp(P.Blue, 0.25), {
		Material = Enum.Material.Metal,
	})
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front -- -Z: toward whoever is coming
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.LightInfluence = 0
	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(1, -24, 1, -24)
	frame.Position = UDim2.fromOffset(12, 12)
	frame.BackgroundTransparency = 1
	frame.Parent = gui
	local edge = Instance.new("UIStroke")
	edge.Color = P.Blue
	edge.Thickness = 8
	edge.Parent = frame
	local lock = Instance.new("ImageLabel")
	lock.BackgroundTransparency = 1
	lock.Image = LOCK
	lock.ScaleType = Enum.ScaleType.Fit
	lock.AnchorPoint = Vector2.new(0.5, 0.5)
	lock.Position = UDim2.fromScale(0.5, 0.62)
	lock.Size = UDim2.fromOffset(130, 130)
	lock.Parent = frame
	gui.Parent = door
	return door
end

function TutorialRoom.build(origin: Vector3, lobbySpawn: Vector3): Room
	local model = Instance.new("Model")
	model.Name = "Tutorial"
	local W, H = T.HalfWidth, T.Height
	local function at(s: number, y: number?): Vector3
		return origin + Vector3.new(0, y or 0, s)
	end

	-- The floor, one colour per section: blue for you, orange where the enemies and their goal are.
	local D = T.Doors
	local sections = {
		{ T.From, D.walk, P.Blue }, { D.walk, D.slide, P.Violet }, { D.slide, D.swing, P.Orange }, { D.swing, D.parry, P.Blue },
		{ D.parry, T.DashTo + 3, P.Violet }, { T.DashTo + 3, D.bash, P.Blue }, { D.bash, T.To, P.Orange },
	}
	for i, s in sections do
		local from, to, color = s[1] :: number, s[2] :: number, s[3] :: Color3
		local mid, length = (from + to) / 2, to - from
		kit.deck(model, "Floor" .. i, Vector3.new(2 * W, 2, length), CFrame.new(at(mid, -1)), kit.tint(color))
		for _, side in { -1, 1 } do
			local wallAt = at(mid) + Vector3.new(side * (W + 1), 0, 0)
			kit.part(model, "Wall", Vector3.new(2, H, length), CFrame.new(wallAt + Vector3.new(0, H / 2, 0)), P.Gunmetal, { Material = Enum.Material.Metal })
			for _, y in { 0.4, H * 0.55 } do
				kit.deco(model, "Trim", Vector3.new(0.3, 0.5, length), CFrame.new(wallAt + Vector3.new(-side * 1.1, y, 0)), color, Enum.Material.Neon)
			end
		end
	end
	local length, mid = T.To - T.From, (T.To + T.From) / 2
	kit.part(model, "Roof", Vector3.new(2 * W + 4, 2, length + 4), CFrame.new(at(mid, H + 1)), P.Gunmetal:Lerp(Color3.new(), 0.4), { Material = Enum.Material.Metal })
	for _, s in { T.From - 1, T.To + 1 } do
		kit.part(model, "Wall", Vector3.new(2 * W + 4, H, 2), CFrame.new(at(s, H / 2)), P.Gunmetal, { Material = Enum.Material.Metal })
	end
	for i = 0, T.Lamps - 1 do
		local lamp = kit.deco(model, "Lamp", Vector3.new(8, 0.3, 3), CFrame.new(at(T.From + (i + 0.5) * length / T.Lamps, H - 0.2)), P.WarmWhite, Enum.Material.Neon)
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness, light.Shadows = P.WarmWhite, 45, 1.2, false
		light.Parent = lamp
	end

	-- The hurdle to jump, with a bright top edge, and the painted strip to slide along.
	local hurdle = kit.part(model, "Hurdle", Vector3.new(2 * W, T.HurdleHeight, T.HurdleDepth), CFrame.new(at(T.Hurdle, T.HurdleHeight / 2)), P.Gunmetal:Lerp(P.WarmWhite, 0.25), {
		Material = Enum.Material.Metal,
	})
	local rim = kit.deco(model, "HurdleRim", Vector3.new(2 * W, 0.35, T.HurdleDepth + 0.1), CFrame.new(at(T.Hurdle, T.HurdleHeight)), P.Green, Enum.Material.Neon)
	for s = T.SlideFrom, T.SlideTo, 6 do
		for _, side in { -1, 1 } do -- a chevron pointing down the lane
			kit.deco(model, "SlideMark", Vector3.new(0.7, 0.06, 5), CFrame.new(at(s, 0.03) + Vector3.new(side * 1.5, 0, 0)) * CFrame.Angles(0, -side * math.rad(40), 0), P.Blue, Enum.Material.Neon)
		end
	end

	local goalPad: World.GoalPad = { center = at(T.Goal), radius = Config.Goal.Radius }
	kit.goal(model, "Tutorial", goalPad, P.Orange, Vector3.zAxis)

	local doors: { [string]: Part } = {}
	for step, s in T.Doors :: { [string]: number } do
		doors[step] = buildDoor(model, at(s))
	end

	local enemies = Instance.new("Folder")
	enemies.Name = "Enemies"
	enemies.Parent = model
	model.Parent = Workspace

	-- Out of the way at once for everything that asks the server; clients see it sink into the floor.
	local function sink(part: Part, instant: boolean?)
		part.CanCollide, part.CanQuery = false, false
		if instant then
			part:Destroy()
			return
		end
		local tween = TweenService:Create(part, TweenInfo.new(T.DoorTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			CFrame = part.CFrame - Vector3.new(0, part.Size.Y + 1, 0),
		})
		tween.Completed:Once(function()
			part:Destroy()
		end)
		tween:Play()
	end

	return {
		model = model,
		origin = origin,
		spawn = at(0, 3),
		goal = goalPad,
		bombSpot = at(T.Bomb, 1.5),
		clamp = function(p: Vector3): Vector3
			local d = p - origin
			return origin + Vector3.new(math.clamp(d.X, 2 - W, W - 2), d.Y, math.clamp(d.Z, T.From + 2, T.To - 2))
		end,
		lobbySpawn = lobbySpawn,
		enemies = enemies,
		at = at,
		open = function(step: string, instant: boolean?)
			local door = doors[step]
			if door then
				doors[step] = nil
				sink(door, instant)
			end
		end,
		lowerHurdle = function()
			if hurdle.CanCollide then
				sink(hurdle)
				rim:Destroy()
			end
		end,
	}
end

return TutorialRoom
