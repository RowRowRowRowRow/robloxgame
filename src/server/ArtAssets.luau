--!strict
-- The art-sprint models (art/, docs/ART_SPRINT_REPORT.md): the bomb, hammer and goal, uploaded as
-- Model assets (Config.Art). Loaded once at server start with InsertService and repaired the way the
-- importer needs (it brings FBX in 100x too big and plain grey): scaled, given their colours and
-- materials by part name, made non-colliding, and set to a known frame. The templates go in
-- ReplicatedStorage.ArtAssets for the clients (first-person hammer and bomb, the dressed bomb).
-- Purely visual: if a load fails, the code-built looks are used instead.
--
-- Template frames:
--   Hammer: PrimaryPart "Handle" (the shaft) at the pivot, shaft along +Y, head up, striking face -Z.
--           "Head" is the head shell (SwingAnim's trail).
--   Bomb:   pivot at the ball's centre (PrimaryPart "Core").
--   Goal:   pivot at the pad's centre on the floor, the hoop toward -X (the end wall).
-- Team-coloured parts carry the attribute "BR_Team" ("paint" or "glow"): paint them with
-- ArtAssets.tint.

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)

local ArtAssets = {}

local M = Enum.Material
local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
-- The Blender material library (art/scripts/brlib.py), as Roblox colours and materials.
local LOOK: { [string]: { any } } = {
	WarmWhite = { rgb(242, 235, 221), M.SmoothPlastic },
	Dark = { rgb(37, 44, 56), M.Metal },
	Steel = { rgb(65, 75, 91), M.Metal },
	Brass = { rgb(196, 156, 72), M.Metal },
	Brushed = { rgb(154, 163, 176), M.Metal },
	Rubber = { rgb(20, 23, 30), M.Rubber },
	CoreDark = { rgb(11, 14, 22), M.SmoothPlastic },
	Gold = { rgb(255, 210, 63), M.Neon },
}
-- Part name (after the "BR_" prefix) -> look. "paint"/"glow": the team colour; "hidden": a collision
-- proxy (removed); "vortex": dark with a hint of the team colour.
local MAP: { [string]: string } = {
	Bomb_Collars = "Brass", Bomb_Collision = "hidden", Bomb_Core = "Gold", Bomb_Pins = "Steel",
	Bomb_RingA_Frame = "Dark", Bomb_RingA_Glow = "Gold", Bomb_RingB_Frame = "WarmWhite", Bomb_RingB_Glow = "Gold",
	Bomb_ShellDark = "Dark", Bomb_ShellWhite = "WarmWhite",
	Hammer_Bumper = "Rubber", Hammer_Collars = "Brushed", Hammer_Collision = "hidden", Hammer_FaceGlow = "glow",
	Hammer_FaceHub = "WarmWhite", Hammer_FaceRim = "Brushed", Hammer_Grip = "Rubber", Hammer_Gusset = "Dark",
	Hammer_HeadGlow = "glow", Hammer_HeadRings = "Dark", Hammer_HeadShell = "paint", Hammer_Pommel = "Dark",
	Hammer_PommelGlow = "glow", Hammer_RearCap = "Brushed", Hammer_RearPiston = "Dark", Hammer_ShaftCore = "Steel",
	Hammer_TopFin = "WarmWhite",
	Goal_Buttress = "paint", Goal_ButtressGlow = "glow", Goal_GlowLip = "glow", Goal_HoopFrame = "Dark",
	Goal_Hub = "WarmWhite", Goal_Lugs = "Steel", Goal_PadChevrons = "paint", Goal_PadHub = "WarmWhite",
	Goal_PadInner = "glow", Goal_PadPlate = "CoreDark", Goal_PadRim = "glow", Goal_Plinth = "Steel",
	Goal_ReactorRings = "glow", Goal_SpinBand = "paint", Goal_Vortex = "vortex",
}
local VORTEX_BASE = rgb(11, 14, 22)

local function lookFor(name: string): string?
	local best: string? = nil
	for key in MAP do
		local full = "BR_" .. key
		if (name == full or name:sub(1, #full + 1) == full .. "_") and (not best or #key > #best) then
			best = key
		end
	end
	return if best then MAP[best] else nil
end

local function find(model: Instance, key: string): BasePart?
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Name:find(key, 1, true) then
			return d
		end
	end
	return nil
end

-- Paint the team-coloured parts of a model (a clone of a template).
function ArtAssets.tint(model: Instance, color: Color3)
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

-- Turn every part of `model` rigidly by `cf` about the world origin.
local function transform(model: Model, cf: CFrame)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CFrame = cf * d.CFrame
		end
	end
end

local function repair(model: Model)
	model:ScaleTo(model:GetScale() * Config.Art.ImportScale)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local look = lookFor(d.Name)
			if look == "hidden" then
				d:Destroy()
				continue
			end
			d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery, d.Massless = true, false, false, false, true
			if look == "paint" then
				d.Material = M.SmoothPlastic
				d:SetAttribute("BR_Team", "paint")
			elseif look == "glow" then
				d.Material = M.Neon
				d:SetAttribute("BR_Team", "glow")
			elseif look == "vortex" then
				d.Material = M.SmoothPlastic
				d:SetAttribute("BR_Team", "vortex")
			elseif look then
				local l = LOOK[look]
				d.Color, d.Material = l[1], l[2]
			end
		end
	end
	ArtAssets.tint(model, Config.Palette.Orange)
end

-- Move a model so `anchor` becomes the origin with the given rotation, and pivot it there, on
-- `primary` (its PivotOffset keeps that pivot, so PivotTo keeps the frame).
local function frame(model: Model, anchor: Vector3, rot: CFrame, primary: BasePart)
	transform(model, rot * CFrame.new(-anchor))
	model.PrimaryPart = primary
	primary.PivotOffset = primary.CFrame:Inverse()
end

local function normalizeHammer(model: Model): boolean
	local shaft, head, face = find(model, "ShaftCore"), find(model, "HeadShell"), find(model, "FaceGlow")
	if not shaft or not head then
		return false
	end
	-- Striking face on -Z (as shared/HammerModel and Config.Hammer.Grip expect).
	local turn = if face and (face.Position - head.Position).Z > 0 then CFrame.Angles(0, math.pi, 0) else CFrame.identity
	frame(model, shaft.Position, turn, shaft)
	shaft.Name, head.Name = "Handle", "Head"
	return true
end

local function normalizeBomb(model: Model): boolean
	local core = find(model, "Bomb_Core")
	if not core then
		return false
	end
	frame(model, core.Position, CFrame.identity, core)
	core.Name = "Core"
	return true
end

local function normalizeGoal(model: Model): boolean
	local pad, hoop = find(model, "PadPlate"), find(model, "HoopFrame")
	if not pad or not hoop then
		return false
	end
	-- Turn about the vertical so the hoop is on -X of the pad.
	local off = hoop.Position - pad.Position
	local yaw = math.atan2(-off.Z, -off.X) -- rotating by this about +Y takes `off` onto -X
	local floor = pad.Position - Vector3.new(0, pad.Size.Y / 2, 0)
	frame(model, floor, CFrame.Angles(0, yaw, 0), pad)
	return true
end

local templates: { [string]: Model } = {}

local function load(name: string, assetId: number, normalize: (Model) -> boolean): Model?
	local ok, container = pcall(function()
		return InsertService:LoadAsset(assetId)
	end)
	if not ok or not container then
		warn(("[BombRush] art asset %s (%d) did not load: %s"):format(name, assetId, tostring(container)))
		return nil
	end
	local model = container:FindFirstChildWhichIsA("Model") or container
	model.Parent = nil
	repair(model :: Model)
	if not normalize(model :: Model) then
		warn(("[BombRush] art asset %s is missing a part it needs; using the code-built look"):format(name))
		return nil
	end
	model.Name = name
	return model :: Model
end

-- The Foundry decor (Config.Art.Foundry). Each part's name ends in "__<look>", the Blender material
-- it had (art/scripts/foundry_export.py).
local FOUNDRY_LOOK: { [string]: { any } } = {
	paint_orange = { Config.Palette.Orange, M.SmoothPlastic },
	paint_blue = { Config.Palette.Blue, M.SmoothPlastic },
	paint_white = LOOK.WarmWhite,
	dark = LOOK.Dark,
	steel = LOOK.Steel,
	brushed = LOOK.Brushed,
	brass = LOOK.Brass,
	rubber = LOOK.Rubber,
	void = LOOK.CoreDark,
	glow_gold = LOOK.Gold,
	glow_orange = { Config.Palette.Orange, M.Neon },
	glow_blue = { Config.Palette.Blue, M.Neon },
	glow_white = { Config.Palette.WarmWhite, M.Neon },
}
local FOUNDRY_FALLBACK = LOOK.Steel

-- World-axis bounds of a model's parts.
local function bounds(model: Instance): (Vector3, Vector3)
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local cf, h = d.CFrame, d.Size / 2
			local e = Vector3.new(
				math.abs(cf.RightVector.X) * h.X + math.abs(cf.UpVector.X) * h.Y + math.abs(cf.LookVector.X) * h.Z,
				math.abs(cf.RightVector.Y) * h.X + math.abs(cf.UpVector.Y) * h.Y + math.abs(cf.LookVector.Y) * h.Z,
				math.abs(cf.RightVector.Z) * h.X + math.abs(cf.UpVector.Z) * h.Y + math.abs(cf.LookVector.Z) * h.Z
			)
			lo, hi = lo:Min(cf.Position - e), hi:Max(cf.Position + e)
		end
	end
	return lo, hi
end

local foundry: { Model } = {}

-- One Foundry piece: coloured, non-colliding, turned the right way (the importer brings it in turned
-- half round) and scaled and moved so its bounds match `spec.size` about `spec.centre` (pitch origin
-- at the world origin).
local function loadFoundry(spec: { name: string, id: number, size: Vector3, centre: Vector3 }): Model?
	local container = InsertService:LoadAsset(spec.id)
	local model = (container:FindFirstChildWhichIsA("Model") or container) :: Model
	model.Parent = nil
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local key = d.Name:match("__([%w_]+)$")
			local l = (key and FOUNDRY_LOOK[key]) or FOUNDRY_FALLBACK
			d.Color, d.Material = l[1], l[2]
			d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery, d.CastShadow = true, false, false, false, key ~= nil and key:sub(1, 5) ~= "glow_"
		end
	end
	transform(model, CFrame.Angles(0, math.pi, 0))
	local lo, hi = bounds(model)
	local size = hi - lo
	if size.X <= 0 or size.Z <= 0 then
		return nil
	end
	local k = spec.size.X / size.X
	if math.abs(size.Z * k - spec.size.Z) > 0.03 * spec.size.Z then
		warn(("[BombRush] Foundry %s has unexpected proportions %s"):format(spec.name, tostring(size)))
		return nil
	end
	transform(model, CFrame.new(-(lo + hi) / 2))
	model.PrimaryPart = nil -- else ScaleTo scales about the primary part, not WorldPivot
	model.WorldPivot = CFrame.identity
	model:ScaleTo(model:GetScale() * k)
	transform(model, CFrame.new(spec.centre))
	model.Name = "Foundry_" .. spec.name
	return model
end

-- Load the three templates (yields for the downloads). Safe to call once at server start.
function ArtAssets.load()
	local folder = Instance.new("Folder")
	folder.Name = "ArtAssets"
	local A = Config.Art
	if not A.Enabled then
		folder.Parent = ReplicatedStorage
		return
	end
	-- The three downloads at once.
	local pending = 0
	local done = Instance.new("BindableEvent")
	for name, spec in { Hammer = { A.HammerId, normalizeHammer }, Bomb = { A.BombId, normalizeBomb }, Goal = { A.GoalId, normalizeGoal } } do
		pending += 1
		task.spawn(function()
			local ok, err = pcall(function()
				local m = load(name, spec[1], spec[2])
				if m then
					templates[name] = m
					m:Clone().Parent = folder
				end
			end)
			if not ok then
				warn(("[BombRush] art asset %s failed: %s"):format(name, tostring(err))) -- the code-built look is used
			end
			pending -= 1
			if pending == 0 then
				done:Fire()
			end
		end)
	end
	local pieces: { Model? } = {}
	for i, spec in A.Foundry or {} do
		pending += 1
		task.spawn(function()
			local ok, res = pcall(loadFoundry, spec)
			if ok then
				pieces[i] = res
			else
				warn(("[BombRush] Foundry %s failed: %s"):format(spec.name, tostring(res)))
			end
			pending -= 1
			if pending == 0 then
				done:Fire()
			end
		end)
	end
	if pending > 0 then
		done.Event:Wait()
	end
	-- All or nothing: World only swaps its dressing for the Foundry when every piece is there.
	if A.Foundry and #A.Foundry > 0 then
		for i = 1, #A.Foundry do
			if not pieces[i] then
				table.clear(foundry)
				break
			end
			table.insert(foundry, pieces[i] :: Model)
		end
	end
	done:Destroy()
	folder.Parent = ReplicatedStorage
end

-- The Foundry decor around a Rect pitch at `origin` (a new Model), or nil if any piece didn't load.
function ArtAssets.foundry(origin: Vector3): Model?
	if #foundry == 0 then
		return nil
	end
	local decor = Instance.new("Model")
	decor.Name = "FoundryDecor"
	for _, piece in foundry do
		local m = piece:Clone()
		transform(m, CFrame.new(origin))
		m.Parent = decor
	end
	return decor
end

-- A fresh copy of a template ("Hammer", "Bomb" or "Goal"), or nil if it didn't load.
function ArtAssets.clone(name: string): Model?
	local t = templates[name]
	return if t then t:Clone() else nil
end

return ArtAssets
