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
--   BlastGuard: pivot at the wearer's UpperTorso centre, front -Z (client/ShieldFx).
--   Barricade: pivot on the floor under the wall's centre, width along X (server/Abilities).
-- Team-coloured parts carry the attribute "BR_Team" ("paint" or "glow"): paint them with
-- ArtAssets.tint.

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)

local Rigs = require(ReplicatedStorage:WaitForChild("Shared").HammerRigs)
local BombRig = require(ReplicatedStorage:WaitForChild("Shared").BombRig)
local GuardRig = require(ReplicatedStorage:WaitForChild("Shared").GuardRig)

local ArtAssets = {}

local M = Enum.Material
local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
-- The Blender material library (art/scripts/brlib.py), as Roblox colours and materials.
local LOOK: { [string]: { any } } = {
	WarmWhite = { rgb(242, 235, 221), M.SmoothPlastic },
	Ivory = { Config.Palette.IvoryPaint, M.SmoothPlastic },
	Dark = { rgb(37, 44, 56), M.Metal },
	Steel = { rgb(65, 75, 91), M.Metal },
	Brass = { rgb(196, 156, 72), M.Metal },
	Brushed = { rgb(154, 163, 176), M.Metal },
	Rubber = { rgb(20, 23, 30), M.Rubber },
	CoreDark = { rgb(11, 14, 22), M.SmoothPlastic },
	Gold = { rgb(255, 210, 63), M.Neon },
	Plate = { rgb(65, 75, 91), M.DiamondPlate },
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
	-- Core Breaker (art/reports/core-breaker.md)
	HammerCB_Armour = "WarmWhite", HammerCB_Bumper = "Rubber", HammerCB_Cage = "Dark", HammerCB_Core = "Gold",
	HammerCB_Cradle = "Steel", HammerCB_FaceGlow = "glow", HammerCB_Grip = "Rubber", HammerCB_Hardware = "Brushed",
	HammerCB_HeadGlow = "glow", HammerCB_HeadShell = "Dark", HammerCB_Livery = "paint", HammerCB_Pommel = "Dark",
	HammerCB_ShaftCore = "Steel", HammerCB_Shards = "Dark",
	-- Shared Crucible Works parts (art/reports/hammers.md). Enamel, inlay and the
	-- raised condiment use each skin's flat paint, independent of team accents.
	HammerCB_Frame = "Dark", HammerCB_Steel = "Steel", HammerCB_Ivory = "Ivory",
	HammerCB_Enamel = "shell", HammerCB_Inlay = "trim", HammerCB_Mustard = "seam",
	Goal_Buttress = "paint", Goal_ButtressGlow = "glow", Goal_GlowLip = "glow", Goal_HoopFrame = "Dark",
	Goal_Hub = "WarmWhite", Goal_Lugs = "Steel", Goal_PadChevrons = "paint", Goal_PadHub = "WarmWhite",
	Goal_PadInner = "glow", Goal_PadPlate = "CoreDark", Goal_PadRim = "glow", Goal_Plinth = "Steel",
	Goal_ReactorRings = "glow", Goal_SpinBand = "paint", Goal_Vortex = "vortex",
	-- The Barricade (art/scripts/barricade.py)
	Barricade_Plate = "Plate", Barricade_Ribs = "Dark", Barricade_Rivets = "Brushed", Barricade_HazardBack = "Dark",
	Barricade_Hazard = "paint", Barricade_TopRail = "WarmWhite", Barricade_TopGlow = "glow", Barricade_Posts = "Dark",
	Barricade_PostCaps = "Steel", Barricade_PostGlow = "glow", Barricade_Feet = "Dark", Barricade_Rams = "Brushed",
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

local function repair(model: Model, skin: string?)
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
			elseif look == "shell" or look == "trim" or look == "seam" then
				assert(skin, "Missing hammer skin for " .. d.Name)
				local styles: { [string]: typeof(Config.HammerSkins.Styles.classic) } = Config.HammerSkins.Styles
				local style = styles[skin]
				d.Color = if look == "shell" then style.Head elseif look == "seam" then style.Seam
					else Config.HammerSkins.Catalogue[skin].trim
				d.Material = M.SmoothPlastic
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

local function normalizeGoal(model: Model): boolean
	local pad, hoop = find(model, "PadPlate"), find(model, "HoopFrame")
	if not pad or not hoop then
		return false
	end
	local rim = find(model, "PadRim")
	if rim then
		rim.Position += Vector3.new(0, 0.02, 0) -- made 0.01 above the plate: that flickers
	end
	-- Turn about the vertical so the hoop is on -X of the pad.
	local off = hoop.Position - pad.Position
	local yaw = math.atan2(-off.Z, -off.X) -- rotating by this about +Y takes `off` onto -X
	local floor = pad.Position - Vector3.new(0, pad.Size.Y / 2, 0)
	frame(model, floor, CFrame.Angles(0, yaw, 0), pad)
	return true
end

-- Pivot on the floor under the wall's centre, its width along X. The plate runs Sunk studs below the floor.
local function normalizeBarricade(model: Model): boolean
	local plate = find(model, "Barricade_Plate")
	if not plate then
		return false
	end
	local along = plate.CFrame.RightVector * plate.Size.X
	local turn = if math.abs(along.Z) > math.abs(along.X) then CFrame.Angles(0, math.pi / 2, 0) else CFrame.identity
	local floor = plate.Position - Vector3.new(0, plate.Size.Y / 2 - Config.Abilities.barricade.Sunk, 0)
	frame(model, floor, turn, plate)
	return true
end

local templates: { [string]: Model } = {}

local function load(name: string, assetId: number, normalize: (Model) -> boolean, skin: string?): Model?
	local ok, container = pcall(function()
		return InsertService:LoadAsset(assetId)
	end)
	if not ok or not container then
		warn(("[BombRush] art asset %s (%d) did not load: %s"):format(name, assetId, tostring(container)))
		return nil
	end
	local model = container:FindFirstChildWhichIsA("Model") or container
	model.Parent = nil
	repair(model :: Model, skin)
	if not normalize(model :: Model) then
		warn(("[BombRush] art asset %s is missing a part it needs; using the code-built look"):format(name))
		return nil
	end
	model.Name = name
	return model :: Model
end

-- The Legendary and Exclusive hammers with moving parts (art/scripts/hammer_v2*.py). Their colours are baked into the
-- meshes, so parts stay near white; every part is placed and sized from shared/HammerRigs, whatever the importer did.
-- BR_Rig on the model names the rig, BR_RigPart on a part its entry. nil unless every part is there.
local RIG_LOOK: { [string]: { any } } = {
	-- A little under white, or the lamps wash the baked colours out up close.
	paint = { rgb(202, 202, 208), M.SmoothPlastic, 0 }, metal = { rgb(210, 210, 214), M.Metal, 0 },
	crystal = { rgb(215, 215, 222), M.SmoothPlastic, 0.14 }, ice = { rgb(215, 215, 222), M.SmoothPlastic, 0.1 },
	glow = { Color3.new(1, 1, 1), M.Neon, 0 }, plasma = { rgb(255, 205, 150), M.Neon, 0 }, lava = { rgb(255, 170, 120), M.Neon, 0 },
	team = { Color3.new(1, 1, 1), M.Neon, 0 }, teamcloth = { Color3.new(1, 1, 1), M.SmoothPlastic, 0 },
}
local function loadRigged(name: string, assetId: number, id: string): Model?
	local rig = if id == "bomb" then BombRig elseif id == "guard" then GuardRig else Rigs[id]
	local container = InsertService:LoadAsset(assetId)
	local model = Instance.new("Model")
	model.Name = name
	local found, wanted = 0, 0
	for _ in rig.parts do
		wanted += 1
	end
	for _, d in container:GetDescendants() do
		local spec = if d:IsA("BasePart") then rig.parts[d.Name] else nil
		local look = RIG_LOOK[d.Name:match("_(%a+)$") or ""]
		if d:IsA("BasePart") and spec and look and not model:FindFirstChild(d.Name) then
			d:ClearAllChildren()
			d.Size, d.CFrame = spec.size, CFrame.new(spec.at) * CFrame.Angles(0, math.pi, 0) -- meshes come in turned half round
			d.Color, d.Material, d.Reflectance = look[1], look[2], look[3]
			if id == "tempest" and d.Name:match("_paint$") then
				d.Color = rgb(240, 242, 248) -- its cloud must read white, never grey
			end
			d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery, d.Massless = true, false, false, false, true
			d.CastShadow = look[2] ~= M.Neon
			d:SetAttribute("BR_RigPart", d.Name)
			if d.Name:match("_team$") then
				d:SetAttribute("BR_Team", "glow")
			elseif d.Name:match("_teamcloth$") then
				d:SetAttribute("BR_Team", "paint")
			end
			d.Parent = model
			found += 1
		end
	end
	container:Destroy()
	if found ~= wanted then
		warn(("[BombRush] rigged %s has %d of %d parts; using the fallback look"):format(name, found, wanted))
		return nil
	end
	if id == "bomb" then
		local core = model:FindFirstChild("head_paint") :: BasePart
		core.Name = "Core"
		core.PivotOffset = core.CFrame:Inverse() -- the ball's centre
		model.PrimaryPart = core
		return model
	end
	if id == "guard" then
		local back = model:FindFirstChild("back_paint") :: BasePart
		back.PivotOffset = back.CFrame:Inverse() -- the torso's centre
		model.PrimaryPart = back
		return model
	end
	-- The eyes start open (client/HammerMotion blinks them).
	local lids = model:FindFirstChild("lids_paint") :: BasePart?
	if lids then
		lids.CFrame += Vector3.new(0, 0, 0.32)
	end
	local handle = (model:FindFirstChild("shaft_paint") or model:FindFirstChildWhichIsA("BasePart")) :: BasePart
	model.PrimaryPart = handle
	handle.PivotOffset = handle.CFrame:Inverse()
	-- "Head" is the biggest fixed mesh up there: its lower edge places the first-person hands.
	local head: BasePart? = nil
	for _, mesh in { "head_paint", "head_crystal", "head_metal" } do
		local p = model:FindFirstChild(mesh)
		if p and p:IsA("BasePart") and (not head or p.Size.X * p.Size.Y * p.Size.Z > head.Size.X * head.Size.Y * head.Size.Z) then
			head = p
		end
	end
	if head then
		handle.Name, head.Name = "Handle", "Head"
	end
	model:SetAttribute("BR_Rig", id)
	ArtAssets.tint(model, Config.Palette.Orange)
	return model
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
	glow_green = { Config.Palette.Green, M.Neon },
	glow_violet = { Config.Palette.Violet, M.Neon },
	concrete = { rgb(58, 64, 78), M.Concrete }, -- the halls (art/scripts/halls.py)
	panel = { rgb(74, 82, 98), M.Metal },
	roof = { rgb(35, 41, 55), M.Metal },
	-- The featured stands (Config.Art.Featured)
	paint_violet = { Config.Palette.Violet, M.SmoothPlastic },
	paint_mint = { Config.Palette.Mint, M.SmoothPlastic },
	paint_pink = { Config.Palette.Orchid, M.SmoothPlastic },
	paint_gold = { Config.Palette.CoreGold, M.SmoothPlastic },
	glow_pink = { Config.Palette.Orchid, M.Neon },
	glow_mint = { Config.Palette.Mint, M.Neon },
	ice = { rgb(202, 225, 232), M.Glacier },
	glass = { rgb(160, 215, 235), M.Glass }, -- drawn see-through (loadDecor)
	chrome = { rgb(200, 208, 220), M.Metal },
	vinyl = { rgb(28, 32, 44), M.Fabric },
	-- The lobby and its hall (art/scripts/lobby_v4.py). Textured materials where the paint should not look flat.
	lobby_floor = { Color3.fromHex("8F8B9B"), M.Concrete },
	lobby_floor2 = { Color3.fromHex("7C7890"), M.Metal },
	hall_wall = { Color3.fromHex("5A5C9C"), M.Concrete },
	lobby_wood = { Color3.fromHex("C98A52"), M.WoodPlanks },
	lobby_leaf = { Color3.fromHex("46A878"), M.SmoothPlastic },
	lobby_print = { Color3.fromHex("2F6FB8"), M.SmoothPlastic },
	lobby_lamp = { rgb(200, 172, 124), M.Neon },
	cloth_gold = { Config.Palette.CoreGold, M.SmoothPlastic },
	cloth_pink = { Config.Palette.Orchid, M.SmoothPlastic },
	cloth_blue = { Config.Palette.Blue, M.SmoothPlastic },
	cloth_violet = { Config.Palette.Violet, M.SmoothPlastic },
	lobby_wall = { Color3.fromHex("4B4D86"), M.SmoothPlastic },
	lobby_wave = { Color3.fromHex("6B6FB0"), M.SmoothPlastic },
	lobby_roof = { Color3.fromHex("33355E"), M.SmoothPlastic },
	lobby_cream = { Color3.fromHex("CFC6B4"), M.SmoothPlastic },
	lobby_navy = { Color3.fromHex("262A4C"), M.SmoothPlastic },
}
local FOUNDRY_FALLBACK = LOOK.Steel
-- The lobby set's materials (art/lobby/codex/palette.csv): parts are named "<Piece>_<Material>".
local function hex(h: string, m: Enum.Material): { any }
	return { Color3.fromHex(h), m }
end
local PALETTE: { [string]: { any } } = {
	BR_PaintedMetal_Orange = hex("FF7138", M.SmoothPlastic),
	BR_PaintedMetal_Blue = hex("38C8FF", M.SmoothPlastic),
	BR_PaintedMetal_Green = hex("B7FF43", M.SmoothPlastic),
	BR_PaintedMetal_Violet = hex("A77BFF", M.SmoothPlastic),
	BR_PaintedMetal_WarmWhite = hex("F2EBDD", M.SmoothPlastic),
	BR_DarkStructural = hex("252C38", M.Metal),
	BR_SteelGrey = hex("414B5B", M.Metal),
	BR_BrushedAccent = hex("9AA3B0", M.Metal),
	BR_BrassAccent = hex("C49C48", M.Metal),
	BR_CoreDark = hex("0B0E16", M.SmoothPlastic),
	BR_Emissive_Violet = hex("A77BFF", M.Neon),
	BR_Emissive_White = hex("F2EBDD", M.Neon),
	BR_Emissive_Gold = hex("FFD23F", M.Neon),
	RT_court = hex("8292A4", M.SmoothPlastic),
	RT_ice = hex("CAD9DB", M.SmoothPlastic),
	RT_ink = hex("192943", M.SmoothPlastic),
	RT_glassblue = hex("245575", M.SmoothPlastic),
	RT_turf = hex("534576", M.SmoothPlastic),
	RT_leaf = hex("269580", M.SmoothPlastic),
	RT_lime = hex("86D56A", M.SmoothPlastic),
	RT_wood = hex("D67B45", M.SmoothPlastic),
	RT_cup = hex("F5AE36", M.Metal),
}

-- Colour and material for a decor part: Foundry parts end in "__<look>", lobby parts are
-- "<Piece>_<Material>". Glow parts cast no shadow.
local function decorLook(name: string): ({ any }, boolean)
	local key = name:match("__([%w_]+)$")
	if key then
		return FOUNDRY_LOOK[key] or FOUNDRY_FALLBACK, key:sub(1, 5) == "glow_"
	end
	local mat = name:match("^%w-_(.+)$")
	local l = mat and PALETTE[mat]
	return l or FOUNDRY_FALLBACK, l ~= nil and l[2] == M.Neon
end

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

-- Decor sets (Config.Art.Foundry, Presses, Lobby, Practice): each set's pieces, all or nothing.
local decorSets: { [string]: { Model } } = {}

-- One mesh per look in presses.py. Reject partial imports before hiding any solids.
local PRESS_MESHES: { [string]: number } = { Beds = 10, Gantry = 10, Floor = 4, Surround = 10 }

-- One decor piece: coloured, non-colliding, turned the right way (the importer brings it in turned
-- half round) and scaled and moved so its bounds match `spec.size` about `spec.centre` (the set's
-- origin at the world origin).
local function loadDecor(spec: { name: string, id: number, size: Vector3, centre: Vector3, drop: string? }, set: string): Model?
	local container = InsertService:LoadAsset(spec.id)
	local model = (container:FindFirstChildWhichIsA("Model") or container) :: Model
	model.Parent = nil
	local seen: { [string]: boolean } = {}
	local count = 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			if set == "Presses" then
				local look = d.Name:match("^FP_" .. spec.name .. "__([%w_]+)$")
				assert(look and FOUNDRY_LOOK[look] and not seen[look], "unexpected mesh " .. d.Name)
				seen[look] = true
				count += 1
			end
			local l, glow = decorLook(d.Name)
			d.Color, d.Material = l[1], l[2]
			d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery, d.CastShadow = true, false, false, false, not glow and set ~= "Lobby"
			if d.Name:match("__glass$") then
				d.Transparency, d.CastShadow = 0.55, false
			end
		end
	end
	if set == "Presses" then
		assert(count == PRESS_MESHES[spec.name], "incomplete mesh set")
	end
	transform(model, CFrame.Angles(0, math.pi, 0))
	local lo, hi = bounds(model)
	local size = hi - lo
	if size.X <= 0 or size.Z <= 0 then
		return nil
	end
	local k = spec.size.X / size.X
	if math.abs(size.Z * k - spec.size.Z) > 0.03 * spec.size.Z then
		warn(("[BombRush] decor %s has unexpected proportions %s"):format(spec.name, tostring(size)))
		return nil
	end
	transform(model, CFrame.new(-(lo + hi) / 2))
	model.PrimaryPart = nil -- else ScaleTo scales about the primary part, not WorldPivot
	model.WorldPivot = CFrame.identity
	model:ScaleTo(model:GetScale() * k)
	transform(model, CFrame.new(spec.centre))
	if spec.drop then
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and d.Name:find(spec.drop, 1, true) then
				d:Destroy()
			end
		end
	end
	model.Name = spec.name
	return model
end

-- The first-person gauntlets (docs/CHARACTER_ART.md "Gear v3"; Config.Art.Gauntlets): they import
-- at true size (no ImportScale), coloured by name suffix (_Team / _White / _dark / _steel / _rubber),
-- kept in the import frame with the pivot at its origin (the wrist), for client/ViewModel and
-- client/CarryView to place.
local GAUNTLET_FINISH: { [string]: { any } } = {
	White = LOOK.WarmWhite,
	dark = LOOK.Dark,
	steel = LOOK.Steel,
	rubber = LOOK.Rubber,
}
local function loadGauntlet(assetId: number): Model?
	local container = InsertService:LoadAsset(assetId)
	local model = (container:FindFirstChildWhichIsA("Model") or container) :: Model
	model.Parent = nil
	local primary: BasePart? = nil
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery, d.CastShadow, d.Massless = true, false, false, false, false, true
			local finish = d.Name:match("_(%a+)$")
			if finish == "Team" then
				d.Material = M.SmoothPlastic
				d:SetAttribute("BR_Team", "paint")
			elseif finish and GAUNTLET_FINISH[finish] then
				local l = GAUNTLET_FINISH[finish]
				d.Color, d.Material = l[1], l[2]
			end
			primary = primary or d
		end
	end
	if not primary then
		return nil
	end
	model.WorldPivot = CFrame.identity
	model.PrimaryPart = primary
	primary.PivotOffset = primary.CFrame:Inverse() -- keeps the pivot at the import origin
	ArtAssets.tint(model, Config.Palette.Orange)
	return model
end

-- Load the templates (yields for the downloads). Safe to call once at server start.
function ArtAssets.load()
	local folder = Instance.new("Folder")
	folder.Name = "ArtAssets"
	local A = Config.Art
	if not A.Enabled then
		folder.Parent = ReplicatedStorage
		return
	end
	-- Start downloads concurrently.
	local pending = 0
	local done = Instance.new("BindableEvent")
	for name, id in A.Gauntlets do
		pending += 1
		task.spawn(function()
			local ok, res = pcall(loadGauntlet, id)
			if ok and res then
				res.Name = "Gauntlet" .. name
				res.Parent = folder
			else
				warn(("[BombRush] gauntlet %s failed: %s"):format(name, tostring(res)))
			end
			pending -= 1
			if pending == 0 then
				done:Fire()
			end
		end)
	end
	local props: { [string]: { any } } = { Hammer = { A.HammerId, normalizeHammer }, Bomb = { A.BombId, nil, "bomb" }, Goal = { A.GoalId, normalizeGoal } }
	if A.BarricadeId ~= 0 then
		props.Barricade = { A.BarricadeId, normalizeBarricade }
	end
	if A.GuardId ~= 0 then
		props.BlastGuard = { A.GuardId, nil, "guard" }
	end
	if A.HammerCoreBreakerId ~= 0 then
		props.HammerCoreBreaker = { A.HammerCoreBreakerId, nil, "corebreaker" }
	end
	-- Only released skins are listed. Withheld art never replicates, even with an ID.
	local ids: { [string]: number } = A.HammerIds
	local models: { [string]: string } = Config.HammerSkins.Models
	for _, skin in Config.Progress.SkinOrder do
		local id = ids[skin]
		if id and id > 0 then
			props[models[skin]] = { id, if Rigs[skin] then nil else normalizeHammer, skin }
		end
	end
	if A.HammerExtrasId ~= 0 then
		props.HammerExtras = { A.HammerExtrasId, nil, "extras" } -- pieces only the K.O.s use (client/HammerKo)
	end
	for name, spec in props do
		pending += 1
		task.spawn(function()
			local ok, err = pcall(function()
				local m = if spec[2] then load(name, spec[1], spec[2], spec[3]) else loadRigged(name, spec[1], spec[3])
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
	local sets: { [string]: { any }? } = { Foundry = A.Foundry, Lobby = A.Lobby, Practice = A.Practice }
	-- Never hide a bed for a partial upload. A failed download is handled by
	-- the same all-or-nothing collection step below as Foundry.
	sets.Presses = A.Presses
	for _, spec in A.Presses do
		if spec.id == 0 then
			sets.Presses = nil
			break
		end
	end
	for name, spec in A.Halls do -- each hall is its own one-piece set, "Hall<Name>"
		if spec.id ~= 0 then
			sets["Hall" .. name] = { spec }
		end
	end
	local pieces: { [string]: { Model? } } = {}
	for set, specs in sets do
		pieces[set] = {}
		for i, spec in specs or {} do
			pending += 1
			task.spawn(function()
				local ok, res = pcall(loadDecor, spec, set)
				if ok then
					pieces[set][i] = res
				else
					warn(("[BombRush] %s decor %s failed: %s"):format(set, spec.name, tostring(res)))
				end
				pending -= 1
				if pending == 0 then
					done:Fire()
				end
			end)
		end
	end
	if pending > 0 then
		done.Event:Wait()
	end
	-- All or nothing: World only swaps its own dressing for a set when every piece of it is there.
	for set, specs in sets do
		local list: { Model } = {}
		for i = 1, if specs then #specs else 0 do
			local m = pieces[set][i]
			if not m then
				list = {}
				break
			end
			table.insert(list, m)
		end
		if #list > 0 then
			decorSets[set] = list
		end
	end
	done:Destroy()
	-- The featured stands (Config.Art.Featured), about the stand's base, for client/FeaturedClaude and FeaturedCodex.
	for _, spec in A.Featured or {} do
		if spec.id > 0 then
			local ok, res = pcall(loadDecor, spec, "Featured")
			local primary = ok and res and res:FindFirstChildWhichIsA("BasePart", true)
			if ok and res and primary then
				-- ArtTemplates.get needs a PrimaryPart; keep the pivot on the stand's base (the origin).
				res.PrimaryPart = primary
				primary.PivotOffset = primary.CFrame:Inverse()
				res.Parent = folder
			else
				warn(("[BombRush] featured stand %s failed: %s"):format(spec.name, tostring(res)))
			end
		end
	end
	folder.Parent = ReplicatedStorage
end

-- A decor set ("Foundry", "Presses", "Lobby", "Practice" or "Hall<Name>") placed with its origin at `origin` (a new Model),
-- or nil if any piece of it didn't load.
function ArtAssets.decor(set: string, origin: Vector3): Model?
	local list = decorSets[set]
	if not list then
		return nil
	end
	local decor = Instance.new("Model")
	decor.Name = set .. "Decor"
	for _, piece in list do
		local m = piece:Clone()
		transform(m, CFrame.new(origin))
		m.Parent = decor
	end
	return decor
end

-- The template for a hammer skin: its own model if it loaded, else the standard one.
function ArtAssets.hammer(skin: string): string
	local own = (Config.HammerSkins.Models :: any)[skin]
	return if own and templates[own] then own else "Hammer"
end

-- A fresh copy of a template ("Hammer", "Bomb" or "Goal"), or nil if it didn't load.
function ArtAssets.clone(name: string): Model?
	local t = templates[name]
	return if t then t:Clone() else nil
end

return ArtAssets
