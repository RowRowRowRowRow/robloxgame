--!strict
-- Exclusive hammer effects, a tier above the Legendary set in SkinFx/KoFinishers:
--   corebreaker  Core Breaker  a captive bomb core: gold heartbeat, orbiting shell plates; K.O. "Core Breach"
--   skipper      Rink Captain  rink ice and a cheering crowd: snowflakes, frost; K.O. "Freeze Frame"
--   victorylap   Victory Lap   a trophy lap: laurel rotor, glitter; K.O. "Podium Finish"
-- Each has a textured swing trail with a bright core ribbon, an idle aura with a mark under the holder's
-- feet, its own slam burst, and a staged K.O. with real 3D pieces, a floor mark that lingers after it
-- and a flourish only the killer sees. Client only. Tunables: Config.HammerSkins.Fx.<id>; textures:
-- art/scripts/exclusive_textures.py (two 2x2 sheets per hammer, cells 0-7, plus a trail strip).
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Performance = require(script.Parent.Performance)
local KoFinishers = require(script.Parent.KoFinishers)
local ShieldFx = require(script.Parent.ShieldFx)

local ExclusiveFx = {}
local F = Config.HammerSkins.Fx
local kit = KoFinishers.kit
local E = KoFinishers.ease
local smooth, outCubic, outBack, window, clamp01 = E.smooth, E.outCubic, E.outBack, E.window, E.clamp01
local tau = 2 * math.pi
local v3, up = Vector3.new, Vector3.yAxis
local WHITE = Color3.new(1, 1, 1)
local key = NumberSequenceKeypoint.new
local SPARKS = "rbxasset://textures/particles/sparkles_main.dds"
local SQUARE = "rbxasset://textures/particles/SquareParticle.png"

type Rig = { head: BasePart, parts: { Instance }, step: (number, boolean, boolean) -> (), stroke: (boolean, number?) -> (), shown: boolean?, clear: (() -> ())? }

local IDS = { corebreaker = true, skipper = true, victorylap = true }
function ExclusiveFx.has(id: string): boolean
	return IDS[id] == true and (F :: any)[id] ~= nil
end

local function rand(a: number, b: number): number
	return a + math.random() * (b - a)
end

local function cellOf(image: ImageLabel, sheets: { string }, index: number)
	image.Image = sheets[index // 4 + 1]
	local i = index % 4
	image.ImageRectOffset = Vector2.new((i % 2) * 512, (i // 2) * 512)
	image.ImageRectSize = Vector2.new(512, 512)
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromScale(1, 1)
end

local folder: Folder? = nil
local function fxFolder(): Folder
	if not folder or not folder.Parent then
		local f = Instance.new("Folder")
		f.Name = "BR_ExclusiveFx"
		f.Parent = Workspace
		folder = f
	end
	return folder :: Folder
end

-- The character holding this hammer head (nil for display stands without a Humanoid).
local function holder(head: BasePart): Model?
	local node: Instance? = head.Parent
	while node and node ~= Workspace do
		if node:IsA("Model") and node:FindFirstChildOfClass("Humanoid") then
			return node
		end
		node = node.Parent
	end
	return nil
end

-- Rigs ------------------------------------------------------------------------------------------

function ExclusiveFx.rig(head: BasePart, id: string, k: number, view: boolean): Rig
	local c = (F :: any)[id]
	local parts: { Instance } = {}
	local low = Performance.low()

	-- A camera-facing card on the head, placed in world space every frame.
	local function card(index: number, brightness: number?)
		local a = Instance.new("Attachment")
		a.Name = "BR_ExclusiveFx"
		a.Parent = head
		table.insert(parts, a)
		local gui = Instance.new("BillboardGui")
		gui.LightInfluence, gui.Brightness, gui.Enabled = 0, brightness or c.Brightness, false
		gui.Parent = a
		local image = Instance.new("ImageLabel")
		cellOf(image, c.Atlas, index)
		image.Parent = gui
		return function(world: Vector3, size: number, roll: number, alpha: number, tint: Color3?)
			local on = alpha < 0.995 and size > 0.01
			gui.Enabled = on
			if on then
				a.WorldPosition = world
				gui.Size = UDim2.fromScale(size, size)
				image.ImageTransparency, image.Rotation = alpha, math.deg(roll)
				image.ImageColor3 = tint or WHITE
			end
		end
	end

	-- Main swing ribbon: the uploaded strip, plus a thin bright core ribbon inside it.
	local main = head:FindFirstChild("SwingTrail") :: Trail?
	if main then
		main.Texture, main.TextureMode = c.Trail, Enum.TextureMode.Stretch
		main.Color = ColorSequence.new(WHITE)
		main.LightEmission, main.LightInfluence = 0.55, 0
		main.Transparency = NumberSequence.new({ key(0, 0), key(0.55, 0.2), key(1, 1) })
		local w = c.TrailWidth
		main.WidthScale = NumberSequence.new({ key(0, w[1]), key(0.25, w[2]), key(0.5, w[3]), key(0.75, w[4]), key(1, w[5]) })
	end
	local a0 = Instance.new("Attachment")
	a0.Name, a0.Position, a0.Parent = "BR_ExclusiveFx", v3(0, 0, -head.Size.Z * 0.25), head
	local a1 = Instance.new("Attachment")
	a1.Name, a1.Position, a1.Parent = "BR_ExclusiveFx", v3(0, 0, head.Size.Z * 0.45), head
	table.insert(parts, a0)
	table.insert(parts, a1)
	local core = Instance.new("Trail")
	core.Attachment0, core.Attachment1 = a0, a1
	core.Enabled, core.FaceCamera, core.LightEmission, core.LightInfluence = false, true, 1, 0
	core.Color = ColorSequence.new(c.Hot or WHITE, c.Light)
	core.Transparency = NumberSequence.new({ key(0, 0.05), key(0.6, 0.5), key(1, 1) })
	core.WidthScale = NumberSequence.new(0.6, 0)
	core.Parent = a0

	-- Swing particles and the head's light.
	local mid = Instance.new("Attachment")
	mid.Name, mid.Parent = "BR_ExclusiveFx", head
	table.insert(parts, mid)
	local spray = Instance.new("ParticleEmitter")
	spray.Enabled, spray.Texture = false, if id == "skipper" then SQUARE else SPARKS
	spray.Color = ColorSequence.new(c.Light, c.Pink or c.Hot or WHITE)
	spray.Size = NumberSequence.new(0.35 * k, 0)
	spray.Lifetime, spray.Speed = NumberRange.new(0.35, 0.6), NumberRange.new(3 * k, 7 * k)
	spray.SpreadAngle, spray.Acceleration = Vector2.new(70, 70), -up * 12 * k
	spray.Rotation, spray.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-300, 300)
	spray.Rate, spray.LightEmission, spray.LightInfluence = (if view then 25 else 60), 0.8, 0
	spray.Parent = mid
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = c.Light, 9 * k / F.WorldScale, 0, false
	light.Parent = mid

	-- The mark under the holder's feet (world hammers only).
	local feet: Model? = if view then nil else holder(head)
	local floorPart: Part? = nil
	local floorImage: ImageLabel? = nil
	local floorCell = if id == "corebreaker" then 5 elseif id == "skipper" then 4 else 4
	if feet and not low then
		local p = Instance.new("Part")
		p.Name = "BR_ExclusiveFloor"
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Transparency, p.Size = 1, v3(c.Floor, 0.05, c.Floor)
		p.Parent = fxFolder()
		local gui = Instance.new("SurfaceGui")
		gui.Face, gui.LightInfluence, gui.Brightness = Enum.NormalId.Top, 0, 1.2
		gui.SizingMode, gui.CanvasSize = Enum.SurfaceGuiSizingMode.FixedSize, Vector2.new(512, 512)
		gui.Parent = p
		local image = Instance.new("ImageLabel")
		cellOf(image, c.Atlas, floorCell)
		image.ImageTransparency = 0.45
		image.Parent = gui
		floorPart, floorImage = p, image
		table.insert(parts, p)
	end
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	local floorY: number? = nil
	local nextCast = 0

	-- Idle decorations.
	local orbit: { any } = {}
	local count = if view then 2 elseif low then 2 else (if id == "victorylap" then c.Leaves else c.Shards or 3)
	for i = 1, count do
		local index = if id == "corebreaker" then 0 elseif id == "skipper" then 6 else 5
		table.insert(orbit, { draw = card(index), phase = tau * i / count })
	end
	local heart = card(if id == "corebreaker" then 1 elseif id == "skipper" then 7 else 7)
	-- No halo in first person: right at the camera it would cover the view.
	local halo = if id == "victorylap" or view then nil else card(if id == "corebreaker" then 3 else 7)
	local spark = card(if id == "corebreaker" then 6 elseif id == "skipper" then 6 else 7)
	local swinging = false

	local function hide()
		for _, o in orbit do
			o.draw(head.Position, 0, 0, 1)
		end
		heart(head.Position, 0, 0, 1)
		spark(head.Position, 0, 0, 1)
		if halo then
			halo(head.Position, 0, 0, 1)
		end
		light.Brightness = 0
		local gui = floorPart and floorPart:FindFirstChildOfClass("SurfaceGui")
		if gui then
			gui.Enabled = false
		end
	end

	return {
		head = head, parts = parts,
		step = function(now: number, show: boolean, still: boolean)
			if not show then
				hide()
				return
			end
			local t = if still then 0 else now
			local centre = head.Position
			local radius = c.Orbit * k
			-- Heartbeat: two quick pulses each beat (Core Breaker); a slow shimmer for the others.
			local beat = (t % (c.Beat or 1.6)) / (c.Beat or 1.6)
			local pulse = if id == "corebreaker"
				then math.max(math.exp(-((beat - 0.08) / 0.05) ^ 2), 0.7 * math.exp(-((beat - 0.28) / 0.05) ^ 2))
				else 0.5 + 0.5 * math.sin(t * 2.4)
			for i, o in orbit do
				local a = o.phase + t * (if id == "victorylap" then 1.4 else 0.8)
				local pos = centre + v3(math.cos(a) * radius, math.sin(a * 2 + i) * 0.3 * k + (if id == "victorylap" then 0.2 * k else 0), math.sin(a) * radius)
				local size = (if id == "corebreaker" then 1.15 elseif id == "skipper" then 1 else 0.95) * k / F.WorldScale
				o.draw(pos, size, if id == "victorylap" then a + math.pi / 2 else t * 1.5 + i, 0.05)
			end
			-- The glow sits on the camera side of the head, or the head's own geometry hides it.
			local camera = Workspace.CurrentCamera
			local toward = if camera then (camera.CFrame.Position - centre).Unit else Vector3.zero
			local front = centre + toward * head.Size.Magnitude * 0.45
			local hs = (if id == "corebreaker" then 2.2 + 1.1 * pulse else 1.5 + 0.5 * pulse) * k / F.WorldScale * (if view then 0.55 else 1)
			heart(front, hs, t, if id == "corebreaker" then 0.2 - 0.15 * pulse else 0.45 - 0.3 * pulse)
			if halo then
				local rs = (if id == "corebreaker" then 3.6 else 3.2) * k / F.WorldScale
				halo(centre - toward * 0.2, rs * (1 + 0.06 * pulse), t * 0.4, if id == "corebreaker" then 0.55 - 0.3 * pulse else 0.65 - 0.2 * pulse)
			end
			-- A brief flicker: a filament across the cage, a snow glint, a glitter sparkle.
			local flick = (t * 3.1) % 1
			local fa = math.floor(t * 3.1) * 2.39
			spark(centre + v3(math.cos(fa), math.sin(fa * 1.7) * 0.6, math.sin(fa)) * radius * 0.6,
				0.9 * k / F.WorldScale, fa, if flick < 0.22 then 0.1 else 1)
			light.Brightness = (if swinging then 3 else 1.1 + 1.4 * pulse) * k / F.WorldScale
			if floorPart and floorImage and feet then
				local root = feet:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root then
					if now >= nextCast then
						nextCast = now + 0.2
						ray.FilterDescendantsInstances = { feet, fxFolder() }
						local hit = Workspace:Raycast(root.Position, -up * 8, ray)
						floorY = if hit then hit.Position.Y else nil
					end
					local gui = floorPart:FindFirstChildOfClass("SurfaceGui") :: SurfaceGui
					gui.Enabled = floorY ~= nil
					if floorY then
						floorPart.CFrame = CFrame.new(root.Position.X, floorY + 0.06, root.Position.Z) * CFrame.Angles(0, t * 0.35, 0)
						floorImage.ImageTransparency = 0.55 - 0.15 * pulse
					end
				end
			end
		end,
		stroke = function(on: boolean)
			swinging = on
			core.Enabled = on
			if main then
				core.Lifetime = main.Lifetime
			end
			spray.Enabled = on
		end,
		clear = function()
			core:Clear()
			spray:Clear()
		end,
	}
end

-- Shared pieces for contacts and finishers ---------------------------------------------------------

type Ctx = { pos: Vector3, floor: Vector3, frame: CFrame, right: Vector3, back: Vector3, low: boolean, still: boolean, mine: boolean }

local function groundUnder(victim: Model?, pos: Vector3): number
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.FilterDescendantsInstances = { victim or fxFolder(), fxFolder() }
	local hit = Workspace:Raycast(pos, -up * 9, ray)
	return if hit then pos.Y - hit.Position.Y else F.Ko.Floor
end

-- A solid 3D piece owned by one effect.
local function solid(parts: { Instance }, shape: Enum.PartType, material: Enum.Material, colour: Color3): Part
	local p = Instance.new("Part")
	p.Name = "BR_ExclusivePiece"
	p.Shape, p.Material, p.Color = shape, material, colour
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	p.Parent = fxFolder()
	table.insert(parts, p)
	return p
end

local function emitter(at: Attachment, texture: string, c0: Color3, c1: Color3, size: number, speed: NumberRange, life: NumberRange, gravity: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Enabled, e.Rate, e.Texture = false, 0, texture
	e.Color = ColorSequence.new(c0, c1)
	e.Size = NumberSequence.new(size, size * 0.2)
	e.Speed, e.Lifetime = speed, life
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = -up * gravity
	e.Rotation, e.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-360, 360)
	e.LightEmission, e.LightInfluence = 0.7, 0
	e.Transparency = NumberSequence.new({ key(0, 0), key(0.7, 0.1), key(1, 1) })
	e.Parent = at
	return e
end

local function burstAt(parts: { Instance }, pos: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Name = "BR_ExclusiveFx"
	a.Parent = Workspace.Terrain
	a.WorldPosition = pos
	table.insert(parts, a)
	return a
end

-- The killer's own moment: an edge glow in the hammer's colour and the finisher's name under its emblem.
local function flourish(parts: { Instance }, c: any, emblem: number): (number) -> ()
	local player = Players.LocalPlayer
	local pg = player and player:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return function() end
	end
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.IgnoreGuiInset, gui.ResetOnSpawn, gui.DisplayOrder = "BR_ExclusiveKO", true, false, 40
	gui.Parent = pg
	table.insert(parts, gui)
	local edges: { Frame } = {}
	for i, spec in { { 0, 0, 1, 0.16, 90 }, { 0, 0.84, 1, 0.16, -90 }, { 0, 0, 0.1, 1, 0 }, { 0.9, 0, 0.1, 1, 180 } } do
		local f = Instance.new("Frame")
		f.BorderSizePixel, f.BackgroundColor3 = 0, c.Light
		f.Position, f.Size = UDim2.fromScale(spec[1], spec[2]), UDim2.fromScale(spec[3], spec[4])
		local g = Instance.new("UIGradient")
		g.Rotation, g.Transparency = spec[5], NumberSequence.new(0.25, 1)
		g.Parent = f
		f.Parent = gui
		edges[i] = f
	end
	local badge = Instance.new("ImageLabel")
	cellOf(badge, c.Atlas, emblem)
	badge.AnchorPoint, badge.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.64)
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.Parent = badge
	badge.Parent = gui
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency, title.AnchorPoint = 1, Vector2.new(0.5, 0)
	title.Position, title.Size = UDim2.fromScale(0.5, 0.74), UDim2.fromScale(0.6, 0.06)
	title.Font, title.TextScaled, title.Text = Enum.Font.GothamBlack, true, c.Ko.Name
	title.TextColor3, title.TextStrokeColor3, title.TextStrokeTransparency = c.Light, Color3.new(0, 0, 0), 0.35
	title.Parent = gui
	gui.Enabled = false
	return function(u: number) -- 0..1 over the flourish; nothing shows before 0
		gui.Enabled = u > 0 and u < 1
		local inn, out = outBack(u / 0.18), smooth((u - 0.7) / 0.3)
		for _, f in edges do
			f.BackgroundTransparency = 0.15 + 0.85 * math.max(out, 1 - smooth(u / 0.06))
		end
		badge.Size = UDim2.fromScale(0.17 * inn * (1 + 0.15 * out), 0.17 * inn * (1 + 0.15 * out))
		badge.ImageTransparency = out
		title.TextTransparency, title.TextStrokeTransparency = out, 0.35 + 0.65 * out
		title.Position = UDim2.fromScale(0.5, 0.74 + 0.02 * (1 - smooth(u / 0.2)))
	end
end

-- Slam contacts (not a K.O.) ------------------------------------------------------------------------

local function slam(ctx: Ctx, id: string, parts: { Instance }): (number, (number) -> ())
	local c = (F :: any)[id]
	local k = kit(c.Atlas, parts, ctx.pos)
	local floorMark = k.plate(if id == "corebreaker" then 2 elseif id == "skipper" then 4 else 4)
	local ring = k.card(if id == "corebreaker" then 3 elseif id == "skipper" then 7 else 1)
	local pieces = {}
	for _ = 1, if ctx.low then 4 else 9 do
		table.insert(pieces, k.card(if id == "corebreaker" then 0 elseif id == "skipper" then 5 else 2))
	end
	local fans = {}
	if id == "skipper" then
		for _ = 1, 2 do
			table.insert(fans, k.card(1))
		end
	end
	local thrown = false
	return 1.1, function(t: number)
		local open = outCubic(t / 0.18)
		floorMark(ctx.floor, 7 * open, 0.4, 0.15 + 0.85 * smooth((t - 0.5) / 0.5))
		local rs = 2 + 9 * outCubic(t / 0.45)
		ring(ctx.pos + up * 0.6, rs, rs, 0, WHITE, 0.1 + 0.9 * smooth(t / 0.5))
		for i, draw in fans do
			local side = if i == 1 then -1 else 1
			local s = 5 * outCubic(t / 0.25)
			draw(ctx.floor + ctx.right * side * 2 + up * 1.4, s, s, if side > 0 then 0 else math.pi / 2, WHITE, 0.1 + 0.9 * smooth((t - 0.2) / 0.5))
		end
		if not thrown and not ctx.still then
			thrown = true
			for i, draw in pieces do
				local a = tau * i / #pieces + rand(-0.3, 0.3)
				local dir = ctx.right * math.cos(a) + ctx.back * math.sin(a)
				k.throw(draw, ctx.floor + up * 0.8, dir * rand(5, 9) + up * rand(7, 12), rand(0.7, 1.2), 0, rand(0.7, 0.95), WHITE, 30, 0.6)
			end
		end
		k.fly(t)
		k.light.Color = c.Light
		k.light.Brightness = F.Ko.Light * 2.2 * window(t, 0, 0.04, 0.12, 0.6)
	end
end

-- Core Breach -----------------------------------------------------------------------------------------

local function coreBreach(ctx: Ctx, parts: { Instance }): (number, (number) -> ())
	local c = F.corebreaker
	local o = c.Ko
	local k = kit(c.Atlas, parts, ctx.pos)
	local centre = ctx.pos + up * 0.4
	local hex, scorch, floorRing = k.plate(5), k.plate(4), k.plate(3)
	local glow, flash, wave = k.card(1), k.card(1), k.card(3)
	local shards = {}
	for i = 1, if ctx.low then 8 else o.Shards do
		-- Even points on a sphere: each plate's seat in the cage.
		local y = 1 - 2 * (i - 0.5) / o.Shards
		local r = math.sqrt(1 - y * y)
		local a = i * 2.39996
		local seat = v3(math.cos(a) * r, y, math.sin(a) * r)
		local from = seat * rand(8, 11) + v3(rand(-2, 2), rand(1, 4), rand(-2, 2))
		table.insert(shards, { draw = k.card(0), seat = seat, from = from, spin = rand(-4, 4), delay = rand(0, 0.15), size = rand(2.1, 2.7) })
	end
	local filaments = {}
	for _ = 1, if ctx.low then 2 else 4 do
		table.insert(filaments, k.card(6))
	end
	local smokes = {}
	for i = 1, if ctx.low then 4 else o.Smoke do
		local a = tau * i / o.Smoke
		table.insert(smokes, { draw = k.card(7), dir = ctx.right * math.cos(a) + ctx.back * math.sin(a), size = rand(3, 4.5), rise = rand(0.5, 2) })
	end
	-- 3D: a shimmering core sphere inside the cage, and the breach dome.
	local orb = solid(parts, Enum.PartType.Ball, Enum.Material.ForceField, c.Light)
	local dome = solid(parts, Enum.PartType.Ball, Enum.Material.ForceField, c.Hot)
	local at = burstAt(parts, centre)
	local sparks = emitter(at, SPARKS, c.Hot, c.Light, 0.9, NumberRange.new(18, 34), NumberRange.new(0.6, 1.1), 22)
	local mark = if ctx.mine then flourish(parts, c, 1) else nil
	local blasted = false
	local total = o.Time + o.Linger
	return total, function(t: number)
		-- The containment hex opens under the hit; the scorch takes its place after the breach.
		local open = outBack(t / 0.35)
		local gone = smooth((t - o.Breach) / 0.2)
		hex(ctx.floor, 8 * open, t * 0.8, 0.1 + 0.9 * gone)
		local after = t - o.Breach
		scorch(ctx.floor, o.Scorch * outCubic(after / 0.25), 0.6, if after < 0 then 1 else 0.05 + 0.95 * smooth((t - total + 1.6) / 1.6))
		floorRing(ctx.floor, 2 + o.Blast * outCubic(after / 0.6), 0, if after < 0 then 1 else 0.1 + 0.9 * smooth(after / 0.6))
		-- Shell plates fly in and lock into a turning cage, then blow out at the breach.
		local turn = t * 0.9
		local rot = CFrame.Angles(0, turn, 0.3 * math.sin(t * 2))
		for _, s in shards do
			local u = outCubic((t - s.delay) / o.Close)
			local seat = centre + rot:VectorToWorldSpace(s.seat) * o.Cage
			local p = (centre + s.from):Lerp(seat, u)
			if after > 0 and not ctx.still then
				p = seat + rot:VectorToWorldSpace(s.seat) * (after * 26 + after * after * 10) - up * after * after * 12
			end
			local alpha = if t < s.delay then 1 else 0.05 + 0.95 * smooth((after - 0.7) / 0.4)
			s.draw(p, s.size, s.size, s.spin * t, WHITE, alpha)
		end
		-- The core beats three times, faster each time, and swells.
		local charge = clamp01((t - o.Close) / (o.Breach - o.Close))
		local beats = 0
		for _, b in { 0.15, 0.5, 0.78 } do
			beats = math.max(beats, math.exp(-((charge - b) / 0.06) ^ 2))
		end
		local core = o.Core * (0.3 + 0.7 * charge) * (1 + 0.35 * beats) * (1 - gone)
		glow(centre - ctx.back * 0.6, core, core, t, WHITE, if t < o.Close * 0.6 then 1 else 0.05)
		orb.Size = Vector3.one * (core * 0.5 + 0.01)
		orb.CFrame = CFrame.new(centre)
		orb.Transparency = if core > 0.05 then 0.15 else 1
		for i, f in filaments do
			local a = math.floor(t * 9 + i * 3) * 1.93
			local p = centre + v3(math.cos(a), math.sin(a * 1.3) * 0.7, math.sin(a)) * o.Cage * 0.7
			local on = charge > 0 and charge < 1 and ((t * 9 + i) % 1) < 0.45
			f(p, 2.2, 2.2, a, WHITE, if on then 0.1 else 1)
		end
		-- The breach: a blinding flash, a dome, smoke, sparks.
		local fl = o.Flash * window(t, o.Breach - 0.02, o.Breach + 0.05, o.Breach + 0.12, o.Breach + 0.5)
		flash(centre - ctx.back * 1.2, fl + 0.01, fl + 0.01, 0, WHITE, 1 - window(t, o.Breach - 0.02, o.Breach + 0.05, o.Breach + 0.12, o.Breach + 0.5))
		local d = clamp01(after / 0.55)
		dome.Size = Vector3.one * (4 + o.Dome * outCubic(d))
		dome.CFrame = CFrame.new(ctx.floor)
		dome.Transparency = if after < 0 then 1 else 0.2 + 0.8 * d
		local ws = 3 + 20 * outCubic(after / 0.5)
		wave(centre - ctx.back * 1.2, ws, ws, 0, WHITE, if after < 0 then 1 else 0.1 + 0.9 * smooth(after / 0.5))
		for _, m in smokes do
			local u = clamp01(after / 1.3)
			local p = centre + m.dir * (1 + 6 * outCubic(u)) + up * m.rise * u
			local s = m.size * (0.5 + outCubic(u))
			m.draw(p, s, s, u * 2, WHITE, if after < 0 then 1 else 0.15 + 0.85 * smooth((u - 0.4) / 0.6))
		end
		if not blasted and after >= 0 then
			blasted = true
			if not ctx.still then
				sparks:Emit(if ctx.low then 20 else o.Sparks)
			end
		end
		if mark then
			mark(clamp01((t - o.Breach) / 1.6))
		end
		k.fly(t)
		k.light.Color = c.Light
		k.light.Range = 18
		k.light.Brightness = F.Ko.Light * (1.5 * charge * (0.5 + beats) * (1 - gone) + 6 * window(t, o.Breach - 0.02, o.Breach + 0.05, o.Breach + 0.15, o.Breach + 0.8)
			+ 0.8 * (1 - smooth((t - o.Time) / 0.5)) * gone)
	end
end

-- Freeze Frame --------------------------------------------------------------------------------------

local function freezeFrame(ctx: Ctx, parts: { Instance }): (number, (number) -> ())
	local c = F.skipper
	local o = c.Ko
	local k = kit(c.Atlas, parts, ctx.pos)
	local rink = k.plate(4)
	local crack, spotA, spotB = k.card(0), k.card(3), k.card(3)
	local sprays = { k.card(1), k.card(1) }
	local flakes = {}
	for i = 1, if ctx.low then 6 else o.Snow do
		table.insert(flakes, { draw = k.card(2), p = ctx.pos + v3(rand(-6, 6), rand(3, 9), rand(-6, 6)), seed = i, size = rand(0.5, 1.1) })
	end
	local sparkles = {}
	for _ = 1, if ctx.low then 3 else 8 do
		table.insert(sparkles, { draw = k.card(6), p = ctx.pos + v3(rand(-3, 3), rand(-1, 3.5), rand(-3, 3)), phase = rand(0, tau) })
	end
	-- 3D: the ice block, and the chunks it bursts into.
	local block = solid(parts, Enum.PartType.Block, Enum.Material.Glass, c.Ice)
	local chunks = {}
	if not ctx.low then
		for i = 1, o.Chunks do
			local p = solid(parts, if i % 3 == 0 then Enum.PartType.Wedge else Enum.PartType.Block, Enum.Material.Ice, if i % 4 == 0 then c.Pink else c.Ice)
			local s = rand(1.1, 2)
			p.Size = v3(s, s * rand(0.8, 1.6), s * rand(0.6, 1))
			local a = tau * i / o.Chunks + rand(-0.2, 0.2)
			table.insert(chunks, { part = p, dir = ctx.right * math.cos(a) + ctx.back * math.sin(a), lift = rand(9, 16), speed = rand(6, 12),
				spin = v3(rand(-8, 8), rand(-8, 8), rand(-8, 8)), y = rand(0.5, o.Block.Y - 1) })
		end
	end
	local at = burstAt(parts, ctx.floor + up * 1)
	local confetti: { ParticleEmitter } = {}
	for _, colour in { c.Pink, c.Accent, WHITE } do
		local e = emitter(at, SQUARE, colour, colour, 0.32, NumberRange.new(20, 32), NumberRange.new(1.4, 2.2), 24)
		e.SpreadAngle, e.EmissionDirection, e.Drag = Vector2.new(40, 40), Enum.NormalId.Top, 1.4
		e.Size = NumberSequence.new(0.32)
		table.insert(confetti, e)
	end
	local mark = if ctx.mine then flourish(parts, c, 2) else nil
	local burst = false
	local total = o.Time + o.Linger
	return total, function(t: number)
		rink(ctx.floor, o.Rink * outCubic(t / 0.2), 0, if t < 0.01 then 1 else 0.05 + 0.95 * smooth((t - total + 1.4) / 1.4))
		-- The block grows up from the ice around the hit, then cracks.
		local freeze = outCubic(t / o.Freeze)
		local shatter = t >= o.Shatter
		local size = o.Block
		block.Size = v3(size.X, math.max(0.05, size.Y * freeze), size.Z)
		block.CFrame = CFrame.new(ctx.floor + up * (size.Y * freeze / 2)) * CFrame.Angles(0, math.atan2(ctx.back.X, ctx.back.Z), 0)
		block.Transparency = if shatter or t < 0.01 then 1 else 0.22
		local cracks = smooth((t - o.Freeze) / (o.Shatter - o.Freeze))
		local cs = 1 + 6 * cracks
		crack(ctx.floor + up * size.Y * 0.5 - ctx.back * (size.Z / 2 + 0.2), cs, cs, 0.3, c.Deep, if shatter or cracks <= 0 then 1 else 0)
		-- Two spotlights sweep in from the sides and meet on the block.
		local sweep = outCubic(t / 0.7)
		local spotOff = smooth((t - o.Time + 0.6) / 0.6)
		for i, spot in { spotA, spotB } do
			local side = if i == 1 then -1 else 1
			local base = ctx.floor + ctx.right * side * (10 - 9 * sweep) + up * 6 + ctx.back * 1.5
			spot(base, 6, 13, side * 0.35 * (1 - sweep), if i == 1 then WHITE else c.Ice, 0.15 + 0.85 * math.max(spotOff, 1 - smooth(t / 0.15)))
		end
		-- The burst: ice chunks, two snow sprays, confetti cannons.
		local after = t - o.Shatter
		for _, ch in chunks do
			if after < 0 then
				ch.part.Transparency = 1
			else
				local p = ctx.floor + up * ch.y + ch.dir * ch.speed * after + up * (ch.lift * after - 22 * after * after)
				if p.Y < ctx.floor.Y + 0.3 then
					p = v3(p.X, ctx.floor.Y + 0.3, p.Z)
				end
				ch.part.CFrame = CFrame.new(p) * CFrame.Angles(ch.spin.X * after, ch.spin.Y * after, ch.spin.Z * after)
				ch.part.Transparency = 0.2 + 0.8 * smooth((after - 1.1) / 0.5)
			end
		end
		for i, draw in sprays do
			local side = if i == 1 then -1 else 1
			local s = 7 * outCubic(after / 0.3)
			draw(ctx.floor + ctx.right * side * 2.5 + up * 2, s, s, if side > 0 then 0 else math.pi / 2, WHITE, if after < 0 then 1 else 0.05 + 0.95 * smooth((after - 0.25) / 0.5))
		end
		if not burst and after >= 0 then
			burst = true
			if not ctx.still then
				for _, e in confetti do
					e:Emit(if ctx.low then 8 else o.Confetti // 3)
				end
			end
		end
		for _, f in flakes do
			local u = clamp01((t - 0.2) / (o.Time - 0.2))
			local p = f.p - up * u * 5 + v3(math.sin(t * 2 + f.seed) * 0.6, 0, 0)
			f.draw(p, f.size, f.size, t + f.seed, WHITE, if t < 0.2 then 1 else 0.15 + 0.85 * smooth((u - 0.75) / 0.25))
		end
		for _, s in sparkles do
			local tw = math.max(0, math.sin(t * 7 + s.phase)) ^ 6
			s.draw(s.p, 1.8 * tw + 0.01, 1.8 * tw + 0.01, 0, WHITE, 1 - tw * window(t, 0.3, 0.5, o.Time - 0.5, o.Time))
		end
		if mark then
			mark(clamp01((t - o.Shatter + 0.1) / 1.6))
		end
		k.fly(t)
		k.light.Color = c.Light
		k.light.Range = 16
		k.light.Brightness = F.Ko.Light * (1.2 * freeze * (1 - spotOff) + 4 * window(t, o.Shatter - 0.02, o.Shatter + 0.04, o.Shatter + 0.12, o.Shatter + 0.7))
	end
end

-- Podium Finish ---------------------------------------------------------------------------------------

local function podiumFinish(ctx: Ctx, parts: { Instance }): (number, (number) -> ())
	local c = F.victorylap
	local o = c.Ko
	local k = kit(c.Atlas, parts, ctx.pos)
	local plaque = k.plate(4)
	local trophy, spotA, spotB = k.card(0), k.card(3), k.card(3)
	local bursts = {}
	for i = 1, o.Fireworks do
		local side = (i - 2)
		table.insert(bursts, { draw = k.card(1), at = 1.0 + (i - 1) * 0.22, p = ctx.pos + ctx.right * side * 7 + up * (9 + (i % 2) * 3) + ctx.back * 4, size = rand(11, 14) })
	end
	local leaves = {}
	for i = 1, if ctx.low then 5 else 10 do
		table.insert(leaves, { draw = k.card(5), phase = tau * i / 10 })
	end
	local tape = {}
	for _ = 1, if ctx.low then 8 else o.Tape do
		table.insert(tape, { draw = k.card(if math.random() < 0.6 then 6 else 2), p = ctx.pos + v3(rand(-7, 7), rand(10, 15), rand(-7, 7)), drift = rand(-1, 1), seed = rand(0, tau), size = rand(0.9, 1.6), delay = rand(0, 0.5) })
	end
	-- 3D: a three-step podium with gold-lit edges, winner's step in the middle.
	local steps = {}
	for i, h in { 1.6, 2.6, 1.1 } do
		local slab = solid(parts, Enum.PartType.Block, Enum.Material.SmoothPlastic, c.Navy)
		local trim = solid(parts, Enum.PartType.Block, Enum.Material.Neon, c.Light)
		table.insert(steps, { slab = slab, trim = trim, h = h, x = (i - 2) * 3.3 })
	end
	local at = burstAt(parts, ctx.pos + up * 4)
	local glitter = emitter(at, SPARKS, c.Light, WHITE, 0.6, NumberRange.new(6, 16), NumberRange.new(1, 1.8), 6)
	local mark = if ctx.mine then flourish(parts, c, 0) else nil
	local popped = false
	local total = o.Time + o.Linger
	return total, function(t: number)
		plaque(ctx.floor, o.Plaque * outBack(t / 0.3), 0, if t < 0.01 then 1 else 0.05 + 0.95 * smooth((t - total + 1.4) / 1.4))
		local rise = outBack((t - 0.1) / o.Rise)
		local sink = smooth((t - o.Time + 0.5) / 0.5)
		local yaw = CFrame.Angles(0, math.atan2(-ctx.back.X, -ctx.back.Z), 0)
		for _, s in steps do
			local h = s.h * rise * (1 - sink) + 0.01
			local base = ctx.floor + ctx.right * s.x + ctx.back * 1.5
			s.slab.Size = v3(3.2, h, 3.2)
			s.slab.CFrame = CFrame.new(base + up * h / 2) * yaw
			s.slab.Transparency = if t < 0.1 then 1 else 0
			s.trim.Size = v3(3.3, 0.16, 3.3)
			s.trim.CFrame = CFrame.new(base + up * (h + 0.04)) * yaw
			s.trim.Transparency = if t < 0.1 or h < 0.05 then 1 else 0
		end
		-- The trophy rises behind the winner's step; laurel leaves spiral up around it.
		local lift = outCubic((t - 0.35) / 0.7)
		local ts = o.Trophy * lift
		local tp = ctx.floor + ctx.back * 4 + up * (5.5 + ts * 0.45 + 0.2 * math.sin(t * 3))
		trophy(tp, ts, ts, 0, WHITE, if lift <= 0 then 1 else 0.02 + 0.98 * sink)
		for i, l in leaves do
			local u = clamp01((t - 0.4 - i * 0.03) / 1.4)
			local a = l.phase + u * tau * 1.3
			local p = tp + v3(math.cos(a) * (3 - u), -ts * 0.4 + u * ts * 0.9, math.sin(a) * (3 - u))
			l.draw(p, 1.1, 1.1, a, WHITE, if u <= 0 then 1 else 0.05 + 0.95 * smooth((u - 0.8) / 0.2))
		end
		local sweep = outCubic(t / 0.6)
		for i, spot in { spotA, spotB } do
			local side = if i == 1 then -1 else 1
			local base = ctx.floor + ctx.right * side * (11 - 8 * sweep) + up * 7 + ctx.back * 2
			spot(base, 6.5, 14, side * 0.4 * (1 - sweep), WHITE, 0.2 + 0.8 * math.max(sink, 1 - smooth(t / 0.15)))
		end
		for _, b in bursts do
			local u = clamp01((t - b.at) / 0.9)
			local s = b.size * outCubic(u / 0.4)
			b.draw(b.p - up * u * 1.5, s, s, u, WHITE, if u <= 0 then 1 else 0.02 + 0.98 * smooth((u - 0.45) / 0.55))
		end
		for _, p in tape do
			local u = clamp01((t - 0.9 - p.delay) / 2)
			local pos = p.p - up * u * 13 + v3(math.sin(t * 2.5 + p.seed) * 0.8 + p.drift * u * 3, 0, 0)
			p.draw(pos, p.size, p.size, t * 2 + p.seed, WHITE, if u <= 0 then 1 else 0.05 + 0.95 * smooth((u - 0.8) / 0.2))
		end
		if not popped and t >= 1.0 then
			popped = true
			if not ctx.still then
				glitter:Emit(if ctx.low then 15 else o.Glitter)
			end
		end
		if mark then
			mark(clamp01((t - 0.55) / 1.8))
		end
		k.fly(t)
		k.light.Color = c.Light
		k.light.Range = 18
		k.light.Brightness = F.Ko.Light * (1.2 * sweep * (1 - sink) + 2.5 * window(t, 1.0, 1.05, 1.5, 1.9))
	end
end

local finishers = { corebreaker = coreBreach, skipper = freezeFrame, victorylap = podiumFinish }

-- A contact for an Exclusive: its slam burst, or its K.O. finisher. `mine` = the local player landed it.
-- Returns the duration, a step(age) and the instances to destroy.
function ExclusiveFx.contact(pos: Vector3, id: string, ko: boolean, victim: Model?, camera: Camera, mine: boolean): (number, (number) -> (), { Instance })
	local _, yaw = camera.CFrame:ToOrientation()
	local frame = CFrame.new(pos) * CFrame.Angles(0, yaw, 0)
	local still = ShieldFx.reducedMotion()
	local ctx: Ctx = {
		pos = pos, floor = pos - up * groundUnder(victim, pos), frame = frame,
		right = frame.RightVector, back = frame.LookVector,
		low = Performance.low(), still = still, mine = mine,
	}
	local parts: { Instance } = {}
	local duration, step
	if ko then
		duration, step = finishers[id](ctx, parts)
	else
		duration, step = slam(ctx, id, parts)
	end
	if still then
		-- Reduced motion: hold one settled frame and fade it out.
		local inner = step
		local hold = if ko then (if id == "corebreaker" then F.corebreaker.Ko.Breach + 0.3 else 1.4) else 0.3
		step = function(age: number)
			inner(hold)
			for _, inst in parts do
				for _, gui in inst:GetDescendants() do
					if gui:IsA("ImageLabel") then
						gui.ImageTransparency = math.max(gui.ImageTransparency, smooth(age / duration))
					end
				end
			end
		end
	end
	return duration, step, parts
end

return ExclusiveFx
