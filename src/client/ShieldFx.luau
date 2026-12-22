--!strict
-- The Blast Guard: three pieces of the bomb's own casing lock round the carrier's back and shoulders
-- (art/scripts/blast_guard.py, shared/GuardRig). They are worn, so they lean and turn with the body; on
-- the last hit their fuses die and they are knocked off, leaving the carrier bare.
-- Also owns the carrier's highlight: a thin rim while you can see them, a filled glow only through walls.
-- CarryView and the HUD use the same clock, including when the camera changes mid-hit.

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local ArtTemplates = require(script.Parent.ArtTemplates)
local State = require(script.Parent.State)
local CameraController = require(script.Parent.CameraController)
local Rules = require(Shared.Rules.ShieldRules)

local GUARD_PARTS = 0
for _ in require(Shared.GuardRig).parts do
	GUARD_PARTS += 1
end

local S, P, H = Config.ShieldFx, Config.Palette, Config.Highlight
local player = Players.LocalPlayer
local ShieldFx = {}

type Piece = { part: BasePart, offset: CFrame }
type Plate = {
	seat: CFrame, -- where its middle sits, from the torso, its -Z pointing out from the body
	pieces: { Piece }, -- offsets from the seat
	cells: { BasePart }, -- its glowing fuse
	order: number,
	from: CFrame?, -- where it was in the world when it was knocked off
	velocity: Vector3,
}
type Carrier = {
	state: Rules.State,
	folder: Folder,
	art: boolean, -- wearing the art model, not the plain slabs
	plates: { Plate },
	since: number,
	fill: number, -- the highlight's fill now
	hidden: boolean, -- behind something, as of the last look
	lookAt: number,
	artAt: number,
}
local carriers: { [Model]: Carrier } = {}
-- A break that beat its carrier's tag here (a hit in the same frame as the pickup).
local early: { [Model]: { left: number, attacker: boolean, untilTime: number } } = setmetatable({}, { __mode = "k" }) :: any

local SEATS = {
	back = CFrame.lookAt(Vector3.new(0, 0.1, 1.2), Vector3.new(0, 0.1, 2.2)),
	left = CFrame.lookAt(Vector3.new(-2.25, 0.27, 0.2), Vector3.new(-3.25, 0.27, 0.35)),
	right = CFrame.lookAt(Vector3.new(2.25, 0.27, 0.2), Vector3.new(3.25, 0.27, 0.35)),
}
local ORDER = { "back", "left", "right" }

function ShieldFx.get(model: Model?): Rules.State?
	local c = model and carriers[model]
	return if c then c.state else nil
end

function ShieldFx.reducedMotion(): boolean
	return GuiService.ReducedMotionEnabled or not State.settings.shake
end

local function torsoOf(model: Model): BasePart?
	local t = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso") or model:FindFirstChild("HumanoidRootPart")
	return if t and t:IsA("BasePart") then t else nil
end

-- The art model is here, whole: its parts replicate one by one.
local function artReady(): boolean
	local template = ArtTemplates.get("BlastGuard")
	local n = 0
	for _, d in if template then template:GetDescendants() else {} do
		n += if d:IsA("BasePart") then 1 else 0
	end
	return n >= GUARD_PARTS
end

-- The plates for one carrier: the art model's, or plain slabs until (or unless) the server has it.
local function buildPlates(model: Model, folder: Folder): ({ Plate }, boolean)
	local torso = torsoOf(model)
	local k = if torso then math.clamp(torso.Size.X / 2, 0.7, 1.4) else 1
	local color = model:GetAttribute("BR_Color")
	local side = if typeof(color) == "Color3" then color else P.WarmWhite
	local art = if artReady() then ArtTemplates.clone("BlastGuard") else nil
	local pivot = if art then art:GetPivot() else CFrame.identity
	local plates: { Plate } = {}
	if art then
		ArtTemplates.tint(art, side)
	end
	for i, name in ORDER do
		local seat = SEATS[name]
		local plate: Plate = { seat = seat.Rotation + seat.Position * k, pieces = {}, cells = {}, order = i, from = nil, velocity = Vector3.zero }
		local function add(p: BasePart, at: CFrame, cell: boolean)
			p.Size *= k
			p.Anchored = true
			p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
			p.Parent = folder
			table.insert(plate.pieces, { part = p, offset = plate.seat:ToObjectSpace(at.Rotation + at.Position * k) })
			if cell then
				table.insert(plate.cells, p)
			end
		end
		if art then
			for _, d in art:GetDescendants() do
				if d:IsA("BasePart") then
					local own = d:GetAttribute("BR_RigPart")
					local kind = if type(own) == "string" then own:match("^(%a+)_") else nil
					if kind == name or kind == "cell" .. name then
						add(d, pivot:ToObjectSpace(d.CFrame), kind ~= name)
					end
				end
			end
		else
			local wide = if name == "back" then 2.4 else 1.2
			for j, look in { { Vector3.new(wide, 1.5, 0.18), P.Gunmetal, 0 }, { Vector3.new(wide * 0.7, 0.16, 0.1), P.CoreGold, 0.12 } } do
				local p = Instance.new("Part")
				p.Size, p.Color, p.Material = look[1] :: Vector3, look[2] :: Color3, Enum.Material.SmoothPlastic
				add(p, seat * CFrame.new(0, 0, -(look[3] :: number)), j == 2)
			end
		end
		table.insert(plates, plate)
	end
	if art then
		art:Destroy()
	end
	return plates, art ~= nil
end

local function attach(model: Instance)
	if not model:IsA("Model") or carriers[model] then
		return
	end
	local hits = Rules.read(Config.Bomb.ShieldHits, model:HasTag("BombCarrier"), model:GetAttribute("BR_Shield"))
	if hits then
		local state = Rules.new(hits)
		local cue = early[model]
		early[model] = nil
		if cue and cue.left == hits and os.clock() < cue.untilTime then
			state = Rules.new(hits + 1) -- show the hit it has already taken
			Rules.cue(state, cue.left, cue.attacker, cue.untilTime)
		end
		local folder = Instance.new("Folder")
		folder.Name = "BR_BlastGuard"
		local plates, art = buildPlates(model, folder)
		carriers[model] = {
			state = state,
			folder = folder,
			art = art,
			plates = plates,
			since = os.clock(),
			fill = 1,
			hidden = false,
			lookAt = 0,
			artAt = 0,
		}
	end
end

local function detach(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local c = carriers[model]
	if c then
		carriers[model] = nil
		c.folder:Destroy()
		-- Back to the server's look for everyone else: values it doesn't change on a drop aren't resent.
		local rim = model:FindFirstChild("SideHighlight") :: Highlight?
		if rim then
			rim.OutlineTransparency = 0
			rim.FillTransparency = H.SideFillTransparency
			rim.DepthMode = Enum.HighlightDepthMode.Occluded
		end
	end
end

----------------------------------------------------------------------------
-- The highlight. Can you see the carrier? Looks past other bodies and anything see-through. An invisible solid
-- part is the collision of some art you can see (press beds, ramps, barricades), except the arena's bounds.

local sight = RaycastParams.new()
sight.FilterType = Enum.RaycastFilterType.Exclude
sight.IgnoreWater = true

local function seeThrough(p: BasePart): boolean
	if p.Name == "Bomb" or p.Name == "PracticeBomb" then
		return true
	elseif p.Transparency < 1 then
		return p.Transparency >= 0.5
	end
	return not p.CanCollide or p.Name == "Barrier" or p.Name:match("^Ceiling") ~= nil
end

local function blocked(cam: Camera, at: Vector3): boolean
	local skip: { Instance } = {}
	for _, m in CollectionService:GetTagged("BR_Combatant") do
		table.insert(skip, m)
	end
	local from = cam.CFrame.Position
	for _ = 1, 6 do
		sight.FilterDescendantsInstances = skip
		local hit = Workspace:Raycast(from, at - from, sight)
		if not hit then
			return false
		elseif not hit.Instance:IsA("BasePart") or not seeThrough(hit.Instance) then
			return true
		end
		table.insert(skip, hit.Instance)
	end
	return false
end

local function stepRim(model: Model, c: Carrier, at: Vector3, cam: Camera, now: number, dt: number, broken: boolean)
	local rim = model:FindFirstChild("SideHighlight") :: Highlight?
	if not rim then
		return
	end
	if now >= c.lookAt then
		c.lookAt = now + S.LookEvery
		c.hidden = model ~= player.Character and blocked(cam, at) and blocked(cam, at + Vector3.new(0, 1.8, 0))
	end
	local goal = if c.hidden then H.CarrierFillTransparency else 1
	c.fill += (goal - c.fill) * (1 - math.exp(-S.FillRate * dt))
	rim.FillTransparency = c.fill
	rim.DepthMode = if c.hidden then Enum.HighlightDepthMode.AlwaysOnTop else Enum.HighlightDepthMode.Occluded
	rim.OutlineTransparency = if broken then S.RimOff elseif c.hidden then 0 else S.RimSeen
end

----------------------------------------------------------------------------
-- The plates.

local function setPlate(plate: Plate, at: CFrame, transparency: number, cell: Color3?)
	for _, piece in plate.pieces do
		piece.part.CFrame = at * piece.offset
		piece.part.Transparency = transparency
	end
	for _, p in plate.cells do
		p.Material = if cell then Enum.Material.Neon else Enum.Material.SmoothPlastic
		p.Color = cell or S.CellDead
	end
end

-- Settles with a small overshoot, like a latch closing.
local function latch(k: number): number
	local x = k - 1
	return 1 + 2.4 * x * x * x + 1.4 * x * x
end

-- Knocked off: thrown out from the body, one bounce, then it lies there and fades.
local function flight(y: number, up: number, floor: number, t: number): number
	local g = S.Gravity
	local landing = math.sqrt(math.max(0, up * up + 2 * g * math.max(0, y - floor)))
	local contact = (up + landing) / g
	if t > contact then
		t, y, up = t - contact, floor, landing * S.Bounce
	end
	return math.max(floor, y + up * t - g * t * t / 2)
end

local function sparks(at: Vector3, folder: Folder)
	local low = player:GetAttribute("LowSpec") == true
	local p = Instance.new("Part")
	p.Name, p.Size, p.Transparency, p.Anchored = "GuardSparks", Vector3.one * 0.2, 1, true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.CFrame = CFrame.new(at)
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(P.WarmWhite, P.CoreGold)
	e.LightEmission = 0.8
	e.Orientation = Enum.ParticleOrientation.VelocityParallel
	e.Size = NumberSequence.new(0.16, 0)
	e.Squash = NumberSequence.new(-1.6)
	e.Lifetime = S.SparkLife
	e.Speed = NumberRange.new(12, 30)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, -50, 0)
	e.Drag = 2
	e.Enabled = false
	e.Parent = p
	p.Parent = folder
	e:Emit(if low then math.ceil(S.Sparks * Config.Performance.ParticleScale) else S.Sparks)
end

local function draw(model: Model, c: Carrier, torso: BasePart, root: BasePart, now: number, still: boolean)
	local s = c.state
	local broken = s.hits == 0
	local age = if s.hitAt then now - s.hitAt else math.huge
	if broken and age >= S.BreakTime then
		c.folder.Parent = nil
		return
	end
	-- Worn: part of the body, inside its rim. Knocked off: loose in the world.
	local home: Instance = if broken then Workspace else model
	if c.folder.Parent ~= home then
		c.folder.Parent = home
	end
	if not broken and not c.art and now >= c.artAt then
		c.artAt = now + S.ArtRetry
		if artReady() then -- it arrived mid-carry
			c.folder:ClearAllChildren()
			c.plates, c.art = buildPlates(model, c.folder)
		end
	end
	local base = torso.CFrame
	local flash = math.max(0, 1 - age / S.HitTime)
	for _, plate in c.plates do
		if broken and not still then
			if not plate.from then
				local from = base * plate.seat
				local out = Vector3.new(from.LookVector.X, 0, from.LookVector.Z)
				local ahead = if plate.order == 1 then 0 else S.ThrowAhead
				plate.from = from
				plate.velocity = (if out.Magnitude > 1e-3 then out.Unit else Vector3.zAxis) * S.ThrowSpeed
					+ root.CFrame.LookVector * ahead
					+ Vector3.new(0, S.Lift * (if plate.order == 1 then 0.7 else 1), 0)
				sparks(from.Position, c.folder)
			end
			local from, v = plate.from :: CFrame, plate.velocity
			local travel = (1 - math.exp(-S.Drag * age)) / S.Drag
			local floor = math.min(from.Y, root.Position.Y - S.Floor)
			local at = Vector3.new(from.X + v.X * travel, flight(from.Y, v.Y, floor, age), from.Z + v.Z * travel)
			local turn = S.Spin * travel * (if plate.order == 2 then -1 else 1)
			local fade = math.clamp((age / S.BreakTime - S.FadeStart) / (1 - S.FadeStart), 0, 1)
			setPlate(plate, CFrame.new(at) * from.Rotation * CFrame.Angles(turn, turn * 0.35, turn * 0.5), fade,
				if age < S.FlashTime then P.WarmWhite else nil)
		elseif broken then
			setPlate(plate, base * plate.seat, math.clamp(age / S.BreakTime, 0, 1), nil)
		else
			plate.from = nil
			-- Slides in from outside and latches, one plate after another.
			local k = if still then 1 else math.clamp((now - c.since - (plate.order - 1) * S.LatchGap) / S.LatchTime, 0, 1)
			local gap = (1 - latch(k)) * S.LatchReach - flash * (if still then 0 else S.HitRecoil)
			-- The fuse lights as it latches, then breathes slowly.
			local breath = if still then 0.5 else 0.5 + 0.5 * math.sin(now * S.BreathRate + plate.order)
			local lit = S.CellLow:Lerp(S.CellLit, breath):Lerp(P.WarmWhite, math.max(flash, if k < 1 then 0 else math.clamp(1 - (now - c.since - (plate.order - 1) * S.LatchGap - S.LatchTime) / S.LatchFlash, 0, 1) * 0.7))
			setPlate(plate, base * plate.seat * CFrame.new(0, 0, -gap), math.clamp(1 - k * 2.5, 0, 1), if k < 1 then nil else lit)
		end
	end
end

function ShieldFx.start(playSound: (string, number?) -> ())
	if Config.Bomb.ShieldHits <= 0 then
		return
	end
	CollectionService:GetInstanceAddedSignal("BombCarrier"):Connect(attach)
	CollectionService:GetInstanceRemovedSignal("BombCarrier"):Connect(detach)
	for _, m in CollectionService:GetTagged("BombCarrier") do
		attach(m)
	end
	Net.event("Fx_Cue").OnClientEvent:Connect(function(kind: string, _: Vector3, extra: any)
		if kind ~= "shieldHit" or type(extra) ~= "table" or type(extra.left) ~= "number" then
			return
		end
		local c = carriers[extra.model]
		local attacker = player.Character ~= nil and extra.attacker == player.Character
		local expires = os.clock() + S.BreakTime
		if c then
			Rules.cue(c.state, extra.left, attacker, expires)
		elseif typeof(extra.model) == "Instance" and extra.model:IsA("Model") then
			early[extra.model] = { left = extra.left, attacker = attacker, untilTime = expires }
		end
	end)

	RunService:BindToRenderStep("BR_Shield", Enum.RenderPriority.Camera.Value + 2, function(dt: number)
		if not next(carriers) then
			return
		end
		local now, cam = os.clock(), Workspace.CurrentCamera
		local still = ShieldFx.reducedMotion()
		for model, c in carriers do
			local hits = Rules.read(Config.Bomb.ShieldHits, model:HasTag("BombCarrier"), model:GetAttribute("BR_Shield"))
			local hum = model:FindFirstChildOfClass("Humanoid")
			if not hits or (hum and hum.Health <= 0) then
				detach(model)
				continue
			end
			local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
			local torso = torsoOf(model)
			if not root or not torso or not model:IsDescendantOf(Workspace) or not cam then
				-- Stream back in settled, without playing a hit from before the gap.
				if c.state.hits ~= hits or c.state.hitAt or c.state.cueLeft then
					c.state = Rules.new(hits)
				end
				c.folder.Parent = nil
				continue
			end
			local impact, attacker = Rules.step(c.state, hits, now, S.DropWait)
			local mine = model == player.Character
			local broken = c.state.hits == 0
			if broken and impact and mine and not still then
				CameraController.kick(S.Kick, S.KickTime)
			end
			local fresh = c.state.hitAt ~= nil and now - c.state.hitAt < S.BreakTime -- a very late cue stays silent
			if broken and fresh and ((mine and impact) or attacker) then
				playSound("ShieldBreak")
			end
			stepRim(model, c, root.Position, cam, now, dt, broken)
			-- First person sees them only as they are knocked away.
			local inside = (mine and CameraController.isFirstPersonActive()) or (cam.CFrame.Position - root.Position).Magnitude < S.NearFade
			if inside and not (broken and fresh) then
				c.folder.Parent = nil
			else
				draw(model, c, torso, root, now, still)
			end
		end
	end)
end

return ShieldFx
