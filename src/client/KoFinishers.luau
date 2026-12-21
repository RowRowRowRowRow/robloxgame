--!strict
-- K.O. finishers for five Legendary/Exclusive hammers (Cloud Nine keeps its storm in SkinFx). Each one
-- draws from its own 2x2 texture atlas (art/scripts/finisher_textures.py) and has its own choreography:
--   binary     Split Orbit   two moons close into an eclipse; the corona rings out as star chips
--   kiln       Kiln Crown    a furnace mouth opens, three stacks fire, the crown cracks into glazed shards
--   prism      Sky Fold      glass facets unfold into a canopy, light pours through, they fly off as kites
--   skipper    Rink Captain  centre ice cracks, crystals burst up, the crowd wave throws confetti and snow
--   victorylap Victory Lap   a podium spotlight, a laurel wreath settles, champagne and streamers
-- Everything is client-only, anchored in the arena at the hit, framed by the camera's yaw at the K.O.
-- Tunables: Config.HammerSkins.Fx.Ko.
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Performance = require(script.Parent.Performance)
local ShieldFx = require(script.Parent.ShieldFx)

local KoFinishers = {}
local K = Config.HammerSkins.Fx.Ko
local tau = 2 * math.pi
local v3, up = Vector3.new, Vector3.yAxis

type Draw = (pos: Vector3, w: number, h: number, roll: number, tint: Color3, alpha: number) -> ()
type Plate = (pos: Vector3, size: number, spin: number, alpha: number) -> ()
type Bit = { draw: Draw, p: Vector3, v: Vector3, roll: number, spin: number, size: number, born: number, life: number, tint: Color3, drag: number, gravity: number, sway: number }

local WHITE = Color3.new(1, 1, 1)

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end
local function smooth(x: number): number
	local t = clamp01(x)
	return t * t * (3 - 2 * t)
end
local function outCubic(x: number): number
	local t = clamp01(x)
	return 1 - (1 - t) ^ 3
end
local function outBack(x: number): number
	local t = clamp01(x)
	local s = 1.9
	return 1 + (s + 1) * (t - 1) ^ 3 + s * (t - 1) ^ 2
end
-- 0 before a, 1 between b and c, 0 after d, smooth ramps.
local function window(t: number, a: number, b: number, c: number, d: number): number
	return smooth((t - a) / (b - a)) * (1 - smooth((t - c) / (d - c)))
end

-- One finisher's instances; everything is destroyed together when it ends.
local function kit(atlas: string, parts: { Instance }, at: Vector3)
	local folder = Instance.new("Folder")
	folder.Name = "BR_KoFinisher"
	folder.Parent = Workspace
	table.insert(parts, folder)
	local anchor = Instance.new("Part")
	anchor.Name = "Anchor"
	anchor.Anchored, anchor.CanCollide, anchor.CanTouch, anchor.CanQuery = true, false, false, false
	anchor.Transparency, anchor.Size = 1, Vector3.one * 0.2
	anchor.CFrame = CFrame.new(at) -- set before any attachment is placed in world space
	anchor.Parent = folder

	local function cell(image: ImageLabel, index: number)
		image.Image = atlas
		image.ImageRectOffset = Vector2.new((index % 2) * 512, (index // 2) * 512)
		image.ImageRectSize = Vector2.new(512, 512)
		image.BackgroundTransparency = 1
		image.Size = UDim2.fromScale(1, 1)
	end

	-- A camera-facing card showing atlas cell `index`.
	local function card(index: number): Draw
		local a = Instance.new("Attachment")
		a.Parent = anchor
		local gui = Instance.new("BillboardGui")
		gui.LightInfluence, gui.Enabled, gui.Brightness = 0, false, K.Brightness
		gui.Parent = a
		local image = Instance.new("ImageLabel")
		cell(image, index)
		image.Parent = gui
		return function(pos, w, h, roll, tint, alpha)
			local on = alpha < 0.995 and w > 0.01 and h > 0.01
			gui.Enabled = on
			if on then
				a.WorldPosition = pos
				gui.Size = UDim2.fromScale(w, h)
				image.ImageColor3, image.ImageTransparency = tint, alpha
				image.Rotation = math.deg(roll)
			end
		end
	end

	-- A flat decal lying on the floor (cell `index`), spun about the vertical.
	local function plate(index: number): Plate
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Transparency, p.Size = 1, v3(1, 0.05, 1)
		p.Parent = folder
		local gui = Instance.new("SurfaceGui")
		gui.Face, gui.LightInfluence, gui.Brightness = Enum.NormalId.Top, 0, K.Brightness
		gui.SizingMode, gui.CanvasSize = Enum.SurfaceGuiSizingMode.FixedSize, Vector2.new(512, 512)
		gui.Enabled = false
		gui.Parent = p
		local image = Instance.new("ImageLabel")
		cell(image, index)
		image.Parent = gui
		return function(pos, size, spin, alpha)
			local on = alpha < 0.995 and size > 0.05
			gui.Enabled = on
			if on then
				p.Size = v3(size, 0.05, size)
				p.CFrame = CFrame.new(pos + up * 0.06) * CFrame.Angles(0, spin, 0)
				image.ImageTransparency = alpha
			end
		end
	end

	local light = Instance.new("PointLight")
	light.Range, light.Brightness, light.Shadows = K.Range, 0, false
	light.Parent = anchor

	-- Loose pieces with simple ballistics: thrown at `born`, faded over `life`.
	local bits: { Bit } = {}
	local function throw(draw: Draw, p: Vector3, vel: Vector3, size: number, born: number, life: number, tint: Color3?, gravity: number?, drag: number?, sway: number?)
		table.insert(bits, {
			draw = draw, p = p, v = vel, roll = math.random() * tau, spin = (math.random() - 0.5) * 10,
			size = size, born = born, life = life, tint = tint or WHITE,
			gravity = gravity or 0, drag = drag or 0, sway = sway or 0,
		})
	end
	local last = 0
	local function fly(t: number)
		local dt = math.clamp(t - last, 0, 1 / 20)
		last = t
		for i, b in bits do
			local age = t - b.born
			if age < 0 then
				b.draw(b.p, 0, 0, 0, b.tint, 1)
				continue
			end
			b.v = b.v * (1 - b.drag * dt) - up * b.gravity * dt
			b.p += b.v * dt
			b.roll += b.spin * dt
			local u = age / b.life
			local swayX = if b.sway > 0 then math.sin(age * 5 + i) * b.sway else 0
			local s = b.size * (1 - 0.35 * u)
			b.draw(b.p + v3(swayX, 0, 0), s, s, b.roll, b.tint, if u >= 1 then 1 else 0.05 + 0.95 * smooth((u - 0.55) / 0.45))
		end
	end

	return { card = card, plate = plate, light = light, throw = throw, fly = fly, anchor = anchor }
end

local function groundUnder(victim: Model?): number
	local ground = K.Floor
	local humanoid = victim and victim:FindFirstChildOfClass("Humanoid")
	local root = victim and victim:FindFirstChild("HumanoidRootPart")
	if humanoid and root and root:IsA("BasePart") and humanoid.HipHeight > 0 then
		ground = math.clamp(humanoid.HipHeight + root.Size.Y / 2, K.MinFloor, K.MaxFloor)
	end
	return ground
end

local function rand(a: number, b: number): number
	return a + math.random() * (b - a)
end

type Ctx = { pos: Vector3, floor: Vector3, frame: CFrame, right: Vector3, back: Vector3, low: boolean, still: boolean }
type Build = (ctx: Ctx, parts: { Instance }) -> (number, (number) -> ())

local builds: { [string]: Build } = {}

-- Split Orbit -------------------------------------------------------------------------------------
builds.binary = function(ctx, parts)
	local c = K.binary
	local k = kit(c.Atlas, parts, ctx.pos)
	local moonA, moonB = k.card(0), k.card(0)
	local corona, ring, flash = k.card(1), k.card(3), k.card(2)
	local graphite = Color3.fromRGB(120, 104, 168)
	local stars = {}
	for i = 1, if ctx.low then 5 else c.Stars do
		local a, e = i * 2.39996, math.asin(rand(-0.6, 0.8))
		table.insert(stars, { draw = k.card(2), p = ctx.pos + v3(math.cos(a) * math.cos(e), math.sin(e), math.sin(a) * math.cos(e)) * rand(2.6, 4.6), phase = rand(0, tau), size = rand(0.5, 1.1) })
	end
	local chips = {}
	for _ = 1, if ctx.low then 6 else c.Chips do
		table.insert(chips, k.card(2))
	end
	local thrown = false
	local tilt = CFrame.Angles(0, 0, c.Tilt)
	local function step(t: number)
		local close = clamp01(t / c.Meet)
		-- Opposite orbits that speed up and tighten as they close.
		local angle = (close ^ 1.6) * c.Turns * tau
		local r = c.Radius * (1 - close ^ 1.4)
		local fadeMoons = 1 - smooth((t - c.Meet + 0.06) / 0.1)
		for side, draw in { moonA, moonB } do
			local s = if side == 1 then 1 else -1
			local a = s * angle + (if side == 1 then 0 else math.pi)
			-- Orbit plane faces the camera, so the moons meet above and below the victim, never behind it.
			local local3 = tilt * v3(math.cos(a) * r, math.sin(a) * r * 0.8, 1.2 + math.sin(a) * r * 0.35)
			local p = ctx.frame * local3
			local size = c.Moon * (0.8 + 0.4 * close)
			draw(p, size, size, a * 0.5 + (if s > 0 then 0 else math.pi), if side == 1 then WHITE else graphite, 1 - smooth(t / 0.15) * fadeMoons)
		end
		for _, st in stars do
			local tw = 0.5 + 0.5 * math.sin(t * 9 + st.phase)
			st.draw(st.p, st.size * (0.6 + 0.6 * tw), st.size * (0.6 + 0.6 * tw), 0, WHITE, 1 - window(t, 0, 0.25, c.Time - 0.5, c.Time) * (0.35 + 0.6 * tw))
		end
		-- The eclipse: pops with an overshoot, turns slowly, then collapses into a point of light.
		local pop = outBack((t - c.Meet) / 0.22)
		local collapse = smooth((t - c.Hold) / 0.25)
		local cs = c.Corona * pop * (1 - collapse)
		local eye = ctx.frame * v3(0, 0.5, 1.2) -- +Z is toward the camera
		corona(eye, cs, cs, t * 0.6, WHITE, if t < c.Meet then 1 else 0.02 + 0.98 * collapse)
		local wave = clamp01((t - c.Meet) / 0.7)
		local rs = 2 + outCubic(wave) * c.Ring
		ring(eye, rs, rs, 0, WHITE, if t < c.Meet then 1 else 0.1 + 0.9 * wave)
		local sparkle = window(t, c.Hold + 0.12, c.Hold + 0.22, c.Hold + 0.3, c.Hold + 0.55)
		flash(eye, 4 * sparkle + 0.01, 4 * sparkle + 0.01, t, WHITE, 1 - sparkle)
		if not thrown and t >= c.Meet and not ctx.still then
			thrown = true
			for i, draw in chips do
				local a = tau * i / #chips + rand(-0.2, 0.2)
				local dir = ctx.frame:VectorToWorldSpace(tilt * v3(math.cos(a), rand(-0.25, 0.25), math.sin(a) * 0.6))
				k.throw(draw, eye, dir * rand(9, 14), rand(0.6, 1.1), t, rand(0.7, 1), WHITE, 0, 3.2)
			end
		end
		k.fly(t)
		k.light.Color = Color3.fromRGB(190, 160, 255)
		k.light.Brightness = K.Light * (0.3 * smooth(t / 0.2) + 2.5 * window(t, c.Meet - 0.02, c.Meet + 0.05, c.Meet + 0.1, c.Meet + 0.5)) * (1 - smooth((t - c.Time + 0.4) / 0.4))
	end
	return c.Time, step
end

-- Kiln Crown --------------------------------------------------------------------------------------
builds.kiln = function(ctx, parts)
	local c = K.kiln
	local k = kit(c.Atlas, parts, ctx.pos)
	local grate = k.plate(0)
	local stacks, crown = {}, {}
	for i = 1, 3 do
		table.insert(stacks, { draw = k.card(1), a = tau * i / 3 + math.pi / 2, seed = rand(0, 10) })
	end
	for i = 1, if ctx.low then 5 else c.Crown do
		table.insert(crown, { draw = k.card(1), a = tau * i / (if ctx.low then 5 else c.Crown), seed = rand(0, 10) })
	end
	local core = k.card(3)
	local shards, embers = {}, {}
	for _ = 1, if ctx.low then 5 else c.Shards do
		table.insert(shards, k.card(2))
	end
	for _ = 1, if ctx.low then 6 else c.Embers do
		table.insert(embers, k.card(3))
	end
	local fired, rising = false, false
	local function step(t: number)
		local open = outBack(t / 0.3)
		local close = smooth((t - c.Fire - 0.3) / 0.5)
		grate(ctx.floor, c.Grate * open * (1 - 0.3 * close), t * 0.5, 0.05 + 0.95 * close)
		-- Three stacks roar up, flicker, then cut out the instant the crown fires.
		local cut = smooth((t - c.Fire) / 0.12)
		for _, s in stacks do
			local grow = outCubic((t - 0.15) / 0.35)
			local flick = 1 + 0.18 * math.sin(t * 31 + s.seed) + 0.1 * math.sin(t * 17 + s.seed * 2)
			local h = c.Stack * grow * flick * (1 - cut)
			local w = h * 0.62
			local p = ctx.floor + (ctx.right * math.cos(s.a) + ctx.back * math.sin(s.a)) * c.StackRadius + up * (h * 0.5)
			s.draw(p, w, h, 0.06 * math.sin(t * 7 + s.seed), WHITE, if h < 0.05 then 1 else 0.05)
		end
		-- A ring of small flames forms the crown at head height and tightens before firing.
		for _, f in crown do
			local grow = outBack((t - 0.4) / 0.3)
			local spin = t * 1.4
			local r = c.CrownRadius * (1 - 0.25 * smooth((t - 0.6) / (c.Fire - 0.6)))
			local a = f.a + spin
			local p = ctx.pos + up * c.CrownHeight + (ctx.right * math.cos(a) + ctx.back * math.sin(a)) * r
			local h = 1.5 * grow * (1 + 0.2 * math.sin(t * 25 + f.seed)) * (1 - cut)
			f.draw(p + up * h * 0.4, h * 0.68, h, 0, WHITE, if h < 0.05 then 1 else 0.05)
		end
		local glow = window(t, 0.1, 0.5, c.Fire, c.Fire + 0.35)
		local burst = window(t, c.Fire - 0.02, c.Fire + 0.04, c.Fire + 0.08, c.Fire + 0.4)
		local cs = 2.5 * glow + 9 * burst
		core(ctx.pos + up * 0.4 - ctx.back * 1.2, cs, cs * 0.8, 0, WHITE, 1 - math.max(glow * 0.7, burst))
		if not ctx.still and not rising and t > 0.2 then
			rising = true
			for i, draw in embers do
				local a = rand(0, tau)
				local p = ctx.floor + (ctx.right * math.cos(a) + ctx.back * math.sin(a)) * rand(0.3, c.StackRadius + 0.6)
				k.throw(draw, p, up * rand(4, 8) + (ctx.right * math.cos(a) + ctx.back * math.sin(a)) * rand(-0.6, 0.6), rand(0.25, 0.5), 0.2 + i * 0.05, rand(0.9, 1.4), WHITE, -1.5, 0.6, 0.25)
			end
		end
		if not fired and t >= c.Fire and not ctx.still then
			fired = true
			for i, draw in shards do
				local a = tau * i / #shards + rand(-0.2, 0.2)
				local dir = ctx.right * math.cos(a) + ctx.back * math.sin(a)
				k.throw(draw, ctx.pos + up * c.CrownHeight * 0.7, dir * rand(7, 11) + up * rand(5, 9), rand(1.3, 2.0), t, rand(0.8, 1.05), WHITE, 26, 0.4)
			end
		end
		k.fly(t)
		k.light.Color = Color3.fromRGB(255, 150, 60)
		k.light.Brightness = K.Light * (1.2 * glow + 3 * burst + 0.6 * (1 - cut) * smooth(t / 0.3)) * (1 - close)
	end
	return c.Time, step
end

-- Sky Fold ----------------------------------------------------------------------------------------
builds.prism = function(ctx, parts)
	local c = K.prism
	local k = kit(c.Atlas, parts, ctx.pos)
	local count = if ctx.low then 6 else c.Facets
	local facets = {}
	for i = 1, count do
		local u = (i - 0.5) / count
		table.insert(facets, {
			facet = k.card(0), kite = k.card(2),
			fan = (u - 0.5) * c.Fan, -- angle in the canopy, about the victim
			delay = math.abs(u - 0.5) * 0.25,
			drift = v3(rand(-2.2, 2.2), rand(-1, 1.5), rand(-1.5, 0.5)), seed = rand(0, tau),
		})
	end
	local beam, flare = k.card(1), k.card(3)
	local glints = {}
	for _ = 1, if ctx.low then 3 else 6 do
		table.insert(glints, { draw = k.card(3), p = ctx.pos + v3(rand(-3, 3), rand(-0.5, 3.5), rand(-3, 3)), phase = rand(0, tau) })
	end
	local lavender = Color3.fromRGB(226, 214, 255)
	local function step(t: number)
		local centre = ctx.pos + up * 0.6 + ctx.back * 0.8
		for i, f in facets do
			-- Unfold: every facet starts stacked on the centre and swings out to its place in the canopy.
			local unfold = outBack((t - f.delay) / 0.5)
			local a = f.fan * unfold
			local radial = (math.sin(a) * ctx.right + math.cos(a) * up)
			local p = centre + radial * c.Radius * unfold
			local flight = clamp01((t - c.Release - f.delay * 0.6) / (c.Time - c.Release))
			local swap = smooth(flight / 0.15)
			if flight > 0 then
				local lift = flight * flight
				p += (radial * 2 + up * 3 + f.drift) * lift * c.Fly + ctx.right * math.sin(flight * 8 + f.seed) * 0.4 * flight
			end
			local size = c.Size * (0.35 + 0.65 * unfold)
			local roll = -a
			local tint = if i % 2 == 0 then lavender else WHITE
			local out = smooth((flight - 0.7) / 0.3)
			f.facet(p, size * 0.75, size, roll, tint, if t < f.delay then 1 else 0.1 + 0.9 * math.max(swap, out))
			local ks = c.Kite * (1 - 0.3 * flight)
			f.kite(p, ks, ks, roll + math.sin(flight * 10 + f.seed) * 0.25, WHITE, if flight <= 0 then 1 else 1 - swap * (1 - out))
		end
		-- Late light drops through the diamond window at the top of the canopy.
		local shine = window(t, 0.35, 0.6, c.Release, c.Release + 0.45)
		beam(centre + up * 2.4 * (1 - 0.3 * shine), 2.6 * shine + 0.01, 8 * shine, 0, WHITE, 1 - shine * 0.92)
		local pulse = shine * (0.8 + 0.2 * math.sin(t * 14))
		flare(centre, 4 * pulse + 0.01, 4 * pulse + 0.01, t * 0.8, WHITE, 1 - pulse)
		for _, g in glints do
			local tw = math.max(0, math.sin(t * 6 + g.phase)) ^ 4
			g.draw(g.p, 1.4 * tw + 0.01, 1.4 * tw + 0.01, t, WHITE, 1 - tw * shine)
		end
		k.light.Color = Color3.fromRGB(200, 210, 255)
		k.light.Brightness = K.Light * (0.5 * smooth(t / 0.3) + 2 * shine) * (1 - smooth((t - c.Time + 0.5) / 0.5))
	end
	return c.Time, step
end

-- Rink Captain ------------------------------------------------------------------------------------
builds.skipper = function(ctx, parts)
	local c = K.skipper
	local k = kit(c.Atlas, parts, ctx.pos)
	local crack, cheer = k.plate(0), k.plate(3)
	local crystals = {}
	for i = 1, if ctx.low then 4 else c.Crystals do
		local n = if ctx.low then 4 else c.Crystals
		table.insert(crystals, { draw = k.card(1), a = tau * i / n + rand(-0.2, 0.2), delay = (i % 3) * 0.05, scale = rand(0.8, 1.15) })
	end
	local flakes = {}
	for _ = 1, if ctx.low then 6 else c.Flakes do
		table.insert(flakes, k.card(2))
	end
	-- Pink and seafoam confetti: one emitter per colour (a ColorSequence runs over a particle's life).
	local confetti: { ParticleEmitter } = {}
	if not ctx.low and not ctx.still then
		local a = Instance.new("Attachment")
		a.Parent = k.anchor
		a.WorldPosition = ctx.floor
		for _, colour in { c.Pink, c.Seafoam } do
			local e = Instance.new("ParticleEmitter")
			e.Enabled, e.Texture = false, "rbxasset://textures/particles/SquareParticle.png"
			e.Color = ColorSequence.new(colour)
			e.Size = NumberSequence.new(0.28)
			e.Lifetime = NumberRange.new(1.1, 1.6)
			e.Speed = NumberRange.new(14, 22)
			e.SpreadAngle = Vector2.new(35, 35)
			e.Acceleration = -up * 22
			e.Drag = 1.6
			e.Rotation, e.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-400, 400)
			e.LightInfluence, e.LightEmission = 0, 0.4
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.75, 0), NumberSequenceKeypoint.new(1, 1) })
			e.EmissionDirection = Enum.NormalId.Top
			e.Parent = a
			table.insert(confetti, e)
		end
	end
	local shattered = false
	local function step(t: number)
		local snap = outCubic(t / 0.14)
		local melt = smooth((t - c.Time + 0.6) / 0.6)
		crack(ctx.floor, c.Crack * snap, 0.3, 0.02 + 0.98 * melt)
		local wave = clamp01((t - 0.25) / 0.9)
		cheer(ctx.floor, 3 + c.Cheer * outCubic(wave), t * 2.2, if t < 0.25 then 1 else 0.1 + 0.9 * smooth((wave - 0.5) / 0.5))
		-- Crystals punch up through the ice around the hit, hold a beat, then burst.
		local burst = smooth((t - c.Shatter) / 0.08)
		for _, cr in crystals do
			local grow = outBack((t - 0.08 - cr.delay) / 0.25)
			local h = c.Crystal * cr.scale * grow
			local dir = ctx.right * math.cos(cr.a) + ctx.back * math.sin(cr.a)
			local p = ctx.floor + dir * c.Ring + up * (h * 0.42)
			cr.draw(p, h, h, math.cos(cr.a) * 0.25, WHITE, if h < 0.05 then 1 else 0.05 + 0.95 * burst)
		end
		if not shattered and t >= c.Shatter then
			shattered = true
			if not ctx.still then
				for i, draw in flakes do
					local a = tau * i / #flakes
					local dir = ctx.right * math.cos(a) + ctx.back * math.sin(a)
					k.throw(draw, ctx.floor + dir * c.Ring + up * 1.2, dir * rand(3, 7) + up * rand(8, 13), rand(0.9, 1.5), t, rand(1.0, 1.2), WHITE, 14, 1.8, 0.35)
				end
				for _, e in confetti do
					e:Emit(c.Confetti // 2)
				end
			end
		end
		k.fly(t)
		k.light.Color = Color3.fromRGB(150, 255, 230)
		k.light.Brightness = K.Light * (1.4 * window(t, 0, 0.08, 0.2, 0.6) + 1.6 * window(t, c.Shatter - 0.02, c.Shatter + 0.04, c.Shatter + 0.1, c.Shatter + 0.5))
	end
	return c.Time, step
end

-- Victory Lap -------------------------------------------------------------------------------------
builds.victorylap = function(ctx, parts)
	local c = K.victorylap
	local k = kit(c.Atlas, parts, ctx.pos)
	local spot, pool, wreath = k.card(2), k.plate(1), k.card(0)
	local bubbles, ribbons = {}, {}
	for _ = 1, if ctx.low then 8 else c.Bubbles do
		table.insert(bubbles, k.card(1))
	end
	for _ = 1, if ctx.low then 4 else c.Ribbons do
		table.insert(ribbons, k.card(3))
	end
	local popped = false
	local function step(t: number)
		local on = outCubic(t / 0.12)
		local off = smooth((t - c.Time + 0.5) / 0.5)
		local flicker = 1 - 0.08 * math.max(0, math.sin(t * 40)) * (1 - smooth(t / 0.3))
		spot(ctx.floor + up * (c.Spot * 0.5), c.Spot * 0.45 * on, c.Spot * on, 0, WHITE, 1 - on * flicker * (1 - off) * 0.95)
		pool(ctx.floor, 4 * on, 0, 1 - on * 0.35 * (1 - off))
		-- The wreath sweeps in from above the camera, spins down and settles round the shoulders.
		local land = outBack((t - 0.12) / 0.55)
		local lift = smooth((t - c.Time + 0.7) / 0.7)
		local size = c.Wreath * (2.4 - 1.4 * land) * (1 - 0.3 * lift)
		local spin = (1 - land) * 2 * tau
		local p = ctx.pos + up * (c.WreathHeight + (1 - land) * 5 + lift * 2.5) - ctx.back * 1.2
		wreath(p, size, size, spin + 0.05 * math.sin(t * 3), WHITE, if t < 0.12 then 1 else 0.02 + 0.98 * lift)
		if not popped and t >= c.Pop and not ctx.still then
			popped = true
			for i, draw in bubbles do
				local side = if i % 2 == 0 then 1 else -1
				local base = ctx.floor + ctx.right * side * 1.6 + up * 0.5
				local vel = up * rand(9, 15) + ctx.right * side * rand(0.4, 2.2) + ctx.back * rand(-1, 1)
				k.throw(draw, base, vel, rand(0.5, 1.0), t + i * 0.025, rand(0.9, 1.3), WHITE, 9, 0.8, 0.3)
			end
			for i, draw in ribbons do
				local a = tau * i / #ribbons
				local dir = ctx.right * math.cos(a) + ctx.back * math.sin(a)
				k.throw(draw, ctx.pos + up * 3.5, dir * rand(2, 4) + up * rand(3, 6), rand(1.4, 2.0), t + 0.05, rand(1.1, 1.3), WHITE, 5, 1.4, 0.6)
			end
		end
		k.fly(t)
		k.light.Color = Color3.fromRGB(255, 220, 140)
		k.light.Brightness = K.Light * (1.2 * on + 1.5 * window(t, 0.6, 0.67, 0.72, 1.1)) * (1 - off)
	end
	return c.Time, step
end

function KoFinishers.has(id: string): boolean
	return builds[id] ~= nil and (K :: any)[id] ~= nil
end

-- Builds the finisher for `id` at `pos`. Returns its duration, a step(age) and the instances to destroy.
function KoFinishers.play(pos: Vector3, id: string, camera: Camera, victim: Model?): (number, (number) -> (), { Instance })
	local _, yaw = camera.CFrame:ToOrientation()
	local frame = CFrame.new(pos) * CFrame.Angles(0, yaw, 0)
	local ctx: Ctx = {
		pos = pos, floor = pos - up * groundUnder(victim), frame = frame,
		right = frame.RightVector, back = frame.LookVector,
		low = Performance.low(), still = ShieldFx.reducedMotion(),
	}
	local parts: { Instance } = {}
	local duration, step = builds[id](ctx, parts)
	if ctx.still then
		-- Reduced motion: hold the finisher's showpiece frame and fade it out in place.
		local hold = (K :: any)[id].Still or duration * 0.5
		local inner = step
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

return KoFinishers
