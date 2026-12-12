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
	if pending > 0 then
		done.Event:Wait()
	end
	done:Destroy()
	folder.Parent = ReplicatedStorage
end

-- A fresh copy of a template ("Hammer", "Bomb" or "Goal"), or nil if it didn't load.
function ArtAssets.clone(name: string): Model?
	local t = templates[name]
	return if t then t:Clone() else nil
end

return ArtAssets
