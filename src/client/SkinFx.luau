--!strict
-- Legendary and Exclusive hammer skin effects, client only (ported from Codex's prototype in
-- prototypes/skin_fx). Each dressed hammer head gets a rig: an idle aura, extras while its swing trail
-- is on, and its own contact burst. A rig dies with its head. Tunables: Config.HammerSkins.Fx.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Performance = require(script.Parent.Performance)
local ShieldFx = require(script.Parent.ShieldFx)

local SkinFx = {}
local S = Config.HammerSkins
local F = S.Fx
local TX = F.Textures
local tau = 2 * math.pi
local key = NumberSequenceKeypoint.new

type Spec = { number }
type Style = { Head: Color3, Seam: Color3, Tail: Color3 }
-- step(now, show, still): show = on screen, in range and not hidden; still = reduced motion.
type Rig = { head: BasePart, parts: { Instance }, step: (number, boolean, boolean) -> (), stroke: (boolean, number?) -> (), shown: boolean?, orbit: boolean?, clear: (() -> ())?, reflect: ((number) -> ())? }
type Live = { started: number, finish: number, step: ((number) -> ())?, parts: { Instance } }

local rigs: { [BasePart]: Rig } = {}
local live: { Live } = {}

local function point(parent: Instance, offset: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Name = "BR_SkinFx"
	a.Position = offset
	a.Parent = parent
	return a
end

local function emitter(a: Attachment, spec: Spec, c0: Color3, c1: Color3, texture: string, k: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Enabled, e.Rate, e.Texture = false, 0, texture
	e.Color = ColorSequence.new(c0, c1)
	e.Size = NumberSequence.new(spec[1] * k, spec[1] * k * 0.3)
	e.LightInfluence, e.LightEmission, e.Brightness = 0, 1, F.Brightness
	e.Lifetime = NumberRange.new(spec[2] * 0.74, spec[2])
	e.Speed = NumberRange.new(spec[3] * 0.65 * k, spec[3] * k)
	e.SpreadAngle = Vector2.new(spec[4], spec[4])
	e.Acceleration = Vector3.yAxis * spec[5] * k
	e.Transparency = NumberSequence.new(0, 1)
	e.Parent = a
	return e
end

-- Square paper confetti: tumbling, unlit, opaque until late in its life.
local function paper(a: Attachment, spec: Spec, colour: Color3, k: number): ParticleEmitter
	local e = emitter(a, spec, colour, colour, TX.Square, k)
	e.Rotation, e.RotSpeed = NumberRange.new(-180, 180), NumberRange.new(-480, 480)
	e.LightEmission, e.Brightness = 0, 1.35
	e.Size = NumberSequence.new(spec[1] * k)
	e.Transparency = NumberSequence.new({ key(0, 0), key(0.72, 0), key(1, 1) })
	return e
end

-- A swing ribbon between two head attachments `offset` along the shaft, `width` apart.
local function band(head: BasePart, offset: number, width: number, c0: Color3, c1: Color3): Trail
	local a0 = point(head, Vector3.yAxis * (offset - width / 2))
	local a1 = point(head, Vector3.yAxis * (offset + width / 2))
	local t = Instance.new("Trail")
	t.Name = "BR_SkinFx"
	t.Attachment0, t.Attachment1 = a0, a1
	t.Enabled, t.FaceCamera, t.Lifetime = false, true, S.TrailLife * F.ExtraTrailLife
	t.LightInfluence, t.LightEmission, t.Brightness = 0, 1, F.Brightness
	t.Color, t.Transparency = ColorSequence.new(c0, c1), NumberSequence.new(0.05, 1)
	t.WidthScale = NumberSequence.new(1, 0)
	t.Parent = a0
	return t
end

-- Solid glowing bits (moons, shards) live in one client folder, not inside characters.
local folder: Folder? = nil
local function block(name: string, size: Vector3, colour: Color3): Part
	if not folder or not folder.Parent then
		local f = Instance.new("Folder")
		f.Name = "BR_SkinFxParts"
		f.Parent = Workspace
		folder = f
	end
	local p = Instance.new("Part")
	p.Name = name
	p.Size, p.Color, p.Material = size, colour, Enum.Material.Neon
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Parent = folder
	return p
end

local function strip(a0: Attachment, a1: Attachment, c0: Color3, c1: Color3, life: number): Trail
	local t = Instance.new("Trail")
	t.Name = "BR_SkinFx"
	t.Attachment0, t.Attachment1 = a0, a1
	t.Enabled, t.FaceCamera, t.Lifetime = false, true, life
	t.LightInfluence, t.LightEmission, t.Brightness = 0, 1, F.Brightness
	t.Color, t.Transparency = ColorSequence.new(c0, c1), NumberSequence.new(0.05, 1)
	t.WidthScale = NumberSequence.new({ key(0, 1), key(0.25, 0.62), key(0.5, 1), key(0.75, 0.55), key(1, 0) })
	t.Parent = a0
	return t
end

-- One contact's particle allowance (Config.HammerSkins.Fx.ContactCap), shared by its emitters. Requests
-- are scaled down on low spec, then clipped to what is left.
type Budget = { left: number }
local function budget(): Budget
	return { left = if Performance.low() then F.LowContactCap else F.ContactCap }
end
local function emit(b: Budget, e: ParticleEmitter, count: number)
	local n = math.min(b.left, math.floor(count * (if Performance.low() then Config.Performance.ParticleScale else 1) + 0.5))
	if n > 0 then
		b.left -= n
		e:Emit(n)
	end
end

local function trimOf(id: string, style: Style): Color3
	local entry = S.Catalogue and S.Catalogue[id]
	return if entry then entry.trim else style.Seam
end

-- Rigs ------------------------------------------------------------------------------------------

local builders: { [string]: (BasePart, Style, Color3, number, number) -> Rig } = {}

-- Kiln Crown: rising embers and a pulsing forge glow; sparks shed from the head on the swing.
builders.kiln = function(head, s, trim, k, rate)
	local c = F.kiln
	local source = point(head, Vector3.new(0, 0, -head.Size.Z / 2))
	local embers = emitter(source, c.Embers.Spec, s.Seam, trim, TX.Fire, k)
	embers.Orientation, embers.Squash = Enum.ParticleOrientation.VelocityParallel, NumberSequence.new(0.25)
	embers.Rate, embers.Enabled = c.Embers.Rate * rate, true
	local sparks = emitter(source, c.Sparks.Spec, s.Seam, trim, TX.Star, k)
	sparks.Orientation, sparks.Squash = Enum.ParticleOrientation.VelocityParallel, NumberSequence.new(0.75)
	sparks.Rate = c.Sparks.Rate * rate
	return {
		head = head, parts = { source },
		step = function(_, show, _still)
			embers.Enabled = show
		end,
		stroke = function(on)
			sparks.Enabled = on
		end,
	}
end

-- Victory Lap: gold stars orbiting in a soft glow; braided gold ribbons and confetti on the swing.
builders.victorylap = function(head, s, gold, k, rate)
	local c = F.victorylap
	local parts: { Instance } = {}
	local orbits: { Attachment } = {}
	for i = 1, c.Stars.Count do
		local a = point(head, Vector3.zero)
		local star = emitter(a, c.Stars.Spec, gold, gold, TX.Star, k)
		star.LockedToPart, star.Rate, star.Enabled = true, c.Stars.Rate * rate, true
		orbits[i] = a
		table.insert(parts, a)
	end
	local source = point(head, Vector3.zero)
	table.insert(parts, source)
	local aura = emitter(source, c.Aura.Spec, gold, gold, TX.Smoke, k)
	aura.Transparency = NumberSequence.new(c.Aura.Alpha, 1)
	aura.LockedToPart, aura.Rate, aura.Enabled = true, c.Aura.Rate * rate, true
	local shed: { ParticleEmitter } = {}
	for i, colour in { gold, s.Tail, s.Head } do
		shed[i] = paper(source, c.Flecks.Spec, colour, k)
		shed[i].Rate = c.Flecks.Rate * rate / 3
	end
	local stars: { ParticleEmitter } = {}
	for i, a in orbits do
		stars[i] = a:FindFirstChildOfClass("ParticleEmitter") :: ParticleEmitter
	end
	return {
		head = head, parts = parts,
		step = function(now, show, still)
			aura.Enabled = show
			local spin = if still then 0 else now / c.Stars.Period
			for i, a in orbits do
				local angle = tau * (i / #orbits + spin)
				a.Position = Vector3.new(math.cos(angle), 0.42 * math.sin(2 * angle), math.sin(angle)) * c.Stars.Radius * k
				stars[i].Enabled = show
			end
		end,
		stroke = function(on)
			for _, e in shed do
				e.Enabled = on
			end
		end,
	}
end

-- Orbit offset in head space: around the shaft (Z out from the face, X across), `lift` along it.
local function orbit(angle: number, radius: number, depth: number, lift: number): Vector3
	return Vector3.new(math.sin(angle) * depth, lift, math.cos(angle) * radius)
end

-- Only the nearest visible Split Orbits (F.OrbitIdle, fewer on low) run their idle decoration.
-- Strokes and confirmed reflections remain independent of this choice.
local orbitFocus: { [BasePart]: boolean } = {}

-- Split Orbit: two moons circling the head in opposite directions, with rails closing at the striking face.
builders.binary = function(head, s, trim, k, rate)
	local c = F.binary
	local m = c.Moons
	local parts: { Instance } = {}
	local moons: { Part } = {}
	local wakes: { { Beam } } = {}
	local halos: { ParticleEmitter } = {}
	local rails = c.Rails
	local ribbons: { Trail } = {}
	local started: number? = nil
	local duration = Config.Swing.StrikeTime - Config.Swing.WindupTime
	local glint: Part? = nil
	local reflectAt = math.huge
	local function place(u: number, view: boolean?)
		-- Match the accelerating view chop, closing across the grip onto the striking face.
		local axis = if view then Vector3.xAxis else Vector3.yAxis
		local lane = if view then rails.ViewLane else rails.Lane * k
		local half = axis * (if view then rails.ViewWidth else rails.Width * k) / 2
		local gap = 1 - (if view then u ^ rails.ViewPower else u)
		local base = Vector3.new(0, if view then -rails.ViewDrop * gap else 0, head.Size.Z * rails.Face)
		for i, rail in ribbons do
			local centre = base + axis * ((i * 2 - 3) * lane * gap)
			local a, b = rail.Attachment0 :: Attachment, rail.Attachment1 :: Attachment
			a.Position, b.Position = centre - half, centre + half
		end
	end
	for i, colour in { trim, s.Tail } do
		local moon = block("BR_SkinFxMoon", Vector3.one * m.Size * k, colour)
		moon.Shape = Enum.PartType.Ball
		-- A tapered arc traces the actual orbit, even when motion is paused.
		local wake: { Beam } = {}
		wakes[i] = wake
		local last = point(moon, Vector3.zero)
		for j = 1, c.Wake.Segments do
			local nextNode = point(moon, Vector3.zero)
			local line = Instance.new("Beam")
			line.Attachment0, line.Attachment1 = last, nextNode
			line.Width0 = c.Wake.Width * k * (1 - (j - 1) / c.Wake.Segments)
			line.Width1 = c.Wake.Width * k * (1 - j / c.Wake.Segments)
			line.Color = ColorSequence.new(if i == 1 then c.Accent else Config.Palette.CoreGold)
			line.FaceCamera, line.LightInfluence, line.Enabled = true, 0, false
			line.Parent = last
			wake[j], last = line, nextNode
		end
		local halo = emitter(point(moon, Vector3.zero), m.Halo, colour, colour, TX.Star, k)
		halo.LockedToPart, halo.Rate, halo.Enabled = true, m.HaloRate * rate, false
		local rail = if i == 1 then head:FindFirstChild("SwingTrail") :: Trail else band(head, 0, rails.Width * k, colour, s.Seam)
		if i == 2 then
			table.insert(parts, rail.Attachment0 :: Attachment)
			table.insert(parts, rail.Attachment1 :: Attachment)
		end
		rail.Texture = rails.Texture or ""
		rail.Color = ColorSequence.new(Config.Palette.WarmWhite, colour)
		rail.Transparency = NumberSequence.new({ key(0, 0), key(0.5, 0.16), key(1, 1) })
		rail.WidthScale = NumberSequence.new(1, 0)
		rail.LightEmission = 1
		ribbons[i] = rail
		moons[i], halos[i] = moon, halo
		table.insert(parts, moon)
	end
	place(0)
	local function clear()
		started, reflectAt = nil, math.huge
		for _, rail in ribbons do
			rail.Enabled = false
			rail:Clear()
		end
		if glint then
			glint.Transparency = 1
		end
	end
	return {
		head = head, parts = parts, clear = clear, orbit = true,
		reflect = function(at)
			reflectAt = at
		end,
		step = function(now, show, still)
			if not show then
				clear()
			end
			local r = c.Reflection
			local age = (now - reflectAt) / r.Time
			if age >= 0 and age < 1 then
				if not glint then
					glint = block("BR_SkinFxReflection", Vector3.one, Config.Palette.WarmWhite)
					table.insert(parts, glint)
				end
				local u = if still then 0 else age
				local size = head.Size
				glint.Size = Vector3.new(size.X * r.Width, size.Y * r.Thickness, size.Y * r.Thickness)
				glint.CFrame = head.CFrame * CFrame.new(0, size.Y * r.Collar * u, size.Z * r.Face * (1 - u))
				glint.Transparency = age ^ 2
			elseif glint then
				glint.Transparency = 1
			end
			local idle = show and orbitFocus[head] == true
			local t = if still then 0 else now
			for i, moon in moons do
				moon.LocalTransparencyModifier = if idle then 0 else 1
				if not idle and halos[i].Enabled then
					halos[i]:Clear()
				end
				halos[i].Enabled = idle
				for _, line in wakes[i] do
					line.Enabled = idle and not Performance.low()
				end
				if not idle then
					continue
				end
				local side = i * 2 - 3
				local angle = side * tau * t / m.Period + (i - 1) * tau / 2
				local function position(theta: number)
					return orbit(theta, m.Radius, m.Depth, side * m.Lane + math.sin(2 * theta) * m.Bob) * k
				end
				local centre = position(angle)
				moon.CFrame = head.CFrame * CFrame.new(centre)
				for j, line in wakes[i] do
					if not line.Enabled then
						break
					end
					local node = line.Attachment1 :: Attachment
					node.Position = position(angle - side * c.Wake.Length * j / c.Wake.Segments) - centre
				end
			end
		end,
		stroke = function(on, progress)
			if on then
				local now = os.clock()
				started = started or now
				place(progress or math.min(1, (now - started) / duration), progress ~= nil)
			elseif started then
				place(1)
				started = nil
			end
			ribbons[2].Lifetime = ribbons[1].Lifetime
			ribbons[2].Enabled = on
		end,
	}
end

-- Sky Fold: light shards turning round the head; a spectrum ribbon with a bright rim on the swing.
builders.prism = function(head, s, trim, k, rate)
	local c = F.prism
	local f = c.Facets
	local parts: { Instance } = {}
	local colours = { s.Seam, s.Tail, trim }
	local facets: { Part } = {}
	local glints: { ParticleEmitter } = {}
	for i = 1, f.Count do
		local p = block("BR_SkinFxFacet", f.Size * k, colours[i % 3 + 1])
		p.Shape = Enum.PartType.Wedge
		local glint = emitter(point(p, Vector3.zero), f.Glint, s.Seam, s.Seam, TX.Star, k)
		glint.LockedToPart, glint.Rate, glint.Enabled = true, f.GlintRate * rate, true
		facets[i], glints[i] = p, glint
		table.insert(parts, p)
	end
	return {
		head = head, parts = parts,
		step = function(now, show, still)
			local t = if still then 0 else now
			for i, p in facets do
				local angle = tau * (i / #facets + t / f.Turn)
				p.CFrame = head.CFrame * CFrame.new(orbit(angle, f.Radius, f.Depth, f.Lane * math.sin(2 * angle)) * k)
					* CFrame.Angles(angle, angle * 3, angle)
				p.Transparency = f.Alpha * (1 + math.sin(5 * angle))
				p.LocalTransparencyModifier = if show then 0 else 1
				glints[i].Enabled = show
			end
		end,
		stroke = function() end, -- folded ribbons are driven by the shared stroke clock
	}
end

-- Cloud Nine: little clouds with drizzle circling the head; mist sheds on the swing (the main ribbon ripples).
builders.tempest = function(head, s, _trim, k, rate)
	local c = F.tempest
	local parts: { Instance } = {}
	local clouds: { Attachment } = {}
	local emitters: { ParticleEmitter } = {}
	for i = 1, c.Clouds.Count do
		local a = point(head, Vector3.zero)
		local cloud = emitter(a, c.Clouds.Spec, s.Seam, s.Seam, TX.Smoke, k)
		cloud.LightEmission, cloud.Brightness = 0, 1
		cloud.Color = ColorSequence.new(c.Burst.Storm, s.Seam)
		cloud.LockedToPart, cloud.Rate, cloud.Enabled = true, c.Clouds.Rate * rate, true
		cloud.Transparency = NumberSequence.new(c.Clouds.Alpha, 1)
		local rain = emitter(a, c.Rain.Spec, s.Seam, s.Seam, TX.Square, k)
		rain.Orientation, rain.Squash = Enum.ParticleOrientation.VelocityParallel, NumberSequence.new(0.75)
		rain.Rate, rain.Enabled = c.Rain.Rate * rate, true
		clouds[i] = a
		table.insert(emitters, cloud)
		table.insert(emitters, rain)
		table.insert(parts, a)
	end
	local source = point(head, Vector3.zero)
	table.insert(parts, source)
	local mist = emitter(source, c.Mist.Spec, c.Burst.Rim, c.Burst.Storm, TX.Smoke, k)
	mist.LightEmission, mist.Brightness = 0, 1
	mist.Rate, mist.Transparency = c.Mist.Rate * rate, NumberSequence.new(c.Mist.Alpha, 1)
	return {
		head = head, parts = parts,
		step = function(now, show, still)
			local t = if still then 0 else now
			for i, a in clouds do
				local angle = tau * (i / #clouds + t / c.Clouds.Turn)
				a.Position = orbit(angle, c.Clouds.Radius, c.Clouds.Depth, c.Clouds.Bob * math.cos(3 * angle)) * k
			end
			for _, e in emitters do
				e.Enabled = show
			end
		end,
		stroke = function(on)
			mist.Enabled = on
		end,
	}
end

-- Rink Captain: frost mist and ice glints; parallel skate-blade ribbons, scratch sparks.
builders.skipper = function(head, s, trim, k, rate)
	local c = F.skipper
	local parts: { Instance } = {}
	local source = point(head, Vector3.zero)
	table.insert(parts, source)
	local mist = emitter(source, c.Mist.Spec, s.Seam, s.Seam, TX.Smoke, k)
	mist.LockedToPart, mist.Rate, mist.Enabled = true, c.Mist.Rate * rate, true
	mist.Transparency = NumberSequence.new(c.Mist.Alpha, 1)
	local glints: { Attachment } = {}
	local stars: { ParticleEmitter } = {}
	for i = 1, c.Glints.Count do
		local a = point(head, Vector3.zero)
		local colour = if i % 3 == 0 then s.Tail else s.Seam
		local star = emitter(a, c.Glints.Spec, colour, colour, TX.Star, k)
		star.LockedToPart, star.Rate, star.Enabled = true, c.Glints.Rate * rate, true
		glints[i], stars[i] = a, star
		table.insert(parts, a)
	end
	local lane = c.Blades.Lane * k
	local sparks: { ParticleEmitter } = {}
	for i, colour in { trim, s.Seam } do
		local side = i * 2 - 3
		local at = point(head, Vector3.yAxis * side * lane)
		table.insert(parts, at)
		local scratch = emitter(at, c.Scratch.Spec, colour, colour, TX.Square, k)
		scratch.Orientation, scratch.Squash = Enum.ParticleOrientation.VelocityParallel, NumberSequence.new(0.8)
		scratch.Rate = c.Scratch.Rate * rate
		sparks[i] = scratch
	end
	return {
		head = head, parts = parts,
		step = function(now, show, still)
			local t = if still then 0 else now
			mist.Enabled = show
			for i, a in glints do
				local angle = tau * (i / #glints + t / c.Glints.Turn)
				a.Position = orbit(angle, c.Glints.Radius, c.Glints.Depth, c.Glints.Bob * math.cos(3 * angle)) * k
				stars[i].Enabled = show
			end
		end,
		stroke = function(on)
			for _, e in sparks do
				e.Enabled = on
			end
		end,
	}
end

-- Soft, depth-tested light and vapour. Attach to terrain so neither a player's rig nor
-- the physics solver moves them. The owner removes the attachment with its other pieces.
local function sprite(parts: { Instance }, texture: string, shading: ColorSequence?)
	local a = point(Workspace.Terrain, Vector3.zero)
	table.insert(parts, a)
	local gui = Instance.new("BillboardGui")
	gui.LightInfluence, gui.Enabled = 0, false
	gui.Parent = a
	local image = Instance.new("ImageLabel")
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromScale(1, 1)
	image.Image, image.Parent = texture, gui
	if shading then
		local gradient = Instance.new("UIGradient")
		gradient.Rotation, gradient.Color, gradient.Parent = 90, shading, image
	end
	return function(pos: Vector3, w: number, h: number, roll: number, tint: Color3, alpha: number)
		gui.Enabled = alpha < 1
		if gui.Enabled then
			a.WorldPosition = pos
			gui.Size = UDim2.fromScale(w, h)
			image.ImageColor3, image.ImageTransparency = tint, alpha
			image.Rotation = math.deg(roll)
		end
	end
end

-- Camera-relative launch directions, with depth, gravity and rotation in world space.
-- Both visible faces of a shard meet along a real ridge, so the light changes as it turns.
local function signature(id: string, parts: { Instance }, finale: boolean, grip: boolean)
	local c = F.Signature
	local skin = (F :: any)[id]
	local b = skin.Burst
	local style = S.Styles[id]
	local trim = trimOf(id, style)
	local white = Config.Palette.WarmWhite
	local shade = style.Head:Lerp(Config.Palette.Gunmetal, c.Shade)
	local rise = if finale then F.Finale.Rise / (F.Finale.Time - F.Finale.Delay) else c.Open
	local fadeAt = if finale then (F.Finale.Fade - F.Finale.Delay) / (F.Finale.Time - F.Finale.Delay) else c.Fade
	local count = if grip or Performance.low() then math.min(b.Count, c.LowCount) else b.Count
	local solids: { Part } = {}
	local sprites: { (Vector3, number, number, number, Color3, number) -> () } = {}
	local n, m = 0, 0
	local frame = CFrame.identity
	local radius, fade = 0, 0
	local function glow(texture: string, offset: Vector3, w: number, h: number, roll: number, tint: Color3, alpha: number)
		m += 1
		if not sprites[m] then
			sprites[m] = sprite(parts, texture)
		end
		sprites[m](frame * (offset * radius), w * radius, h * radius, roll, tint, alpha + (1-alpha)*fade)
	end
	local function piece(shape: Enum.PartType, material: Enum.Material, pose: CFrame, size: Vector3, tint: Color3, alpha: number)
		n += 1
		local part = solids[n]
		if not part then
			part = block("BR_Signature_" .. id, Vector3.one, tint)
			part.Shape, part.Material = shape, material
			table.insert(parts, part)
			solids[n] = part
		end
		part.Size = size * radius
		part.CFrame = frame * (pose.Rotation + pose.Position * radius)
		part.Color = tint
		part.Transparency = alpha + (1-alpha)*fade
	end
	local function facet(pose: CFrame, length: number, width: number, tint: Color3, glint: Color3)
		for _, side in { -1, 1 } do
			local face = pose * CFrame.Angles(0, side*0.19, 0) * CFrame.new(side*width/4, length/2, 0)
				* CFrame.Angles(0, -side*math.pi/2, 0)
			piece(Enum.PartType.Wedge, Enum.Material.SmoothPlastic, face, Vector3.new(width*0.12, length, width/2),
				if side == 1 then tint else glint, 0.09)
		end
	end
	local function hide()
		for _, p in solids do
			p.Transparency = 1
		end
		for _, draw in sprites do
			draw(Vector3.zero, 0, 0, 0, white, 1)
		end
		m, n = 0, 0
	end
	return function(at: CFrame, size: number, age: number, still: boolean)
		if age < 0 or age >= 1 then
			if m + n > 0 then
				hide()
			end
			return
		end
		local t = if still then (if id == "tempest" and not grip then b.Touch else rise) else age
		local open = 1 - (1 - math.min(1, t/rise))^3
		local release = math.max(0, (t-rise)/(1-rise))
		local ease = 1 - (1-t)^2
		local pulse = math.max(0.01, math.sin(math.pi * age))
		frame, radius, m, n = at, size, 0, 0
		local f = math.max(0, (age-fadeAt)/(1-fadeAt))
		fade = f*f*(3-2*f)
		local hue = if id == "tempest" then Config.Palette.Periwinkle else skin.Accent
		-- A reflection sweeps the actual grip, with a short wake of coloured glints.
		if grip then
			local r = c.Flare * (if still then 1 else pulse)
			glow(TX.Star, Vector3.zero, r, r, t, white, 0)
			glow(TX.Smoke, Vector3.zero, r*1.4, r, 0, hue, 0.38)
			for i = 1, count do
				local a = tau*i/count + t
				local p = Vector3.new(math.cos(a), math.sin(a), 0) * c.EchoSpread * ease
				glow(TX.Star, p, r*0.55, r*0.55, a, trim, 0.08)
			end
			return
		end
		local flare = c.Flare * (1-release)
		glow(TX.Smoke, Vector3.zero, c.Haze*open, c.Haze*open, t, shade, 0.37+0.5*ease)
		glow(TX.Star, Vector3.zAxis*0.12, flare*1.4, flare, t, style.Seam, 0.08)
		if id == "kiln" then
			-- Forged fragments cool from yellow to rusty orange as they fall through the flames.
			for i = 1, count do
				local lane = (2*i-count-1)/(count-1)
				local speed = 0.8 + 0.2*math.cos(i*2.4)
				local p = Vector3.new(lane*b.Spread*ease + b.Drift*math.sin(i)*t,
					b.Rise*(4*t*(1-t)*speed + 0.22*math.cos(lane*tau)*open) - 0.76*t, 0.26*math.sin(i))
				local w = (1.24-0.6*t)*open
				glow(TX.Smoke, p - Vector3.zAxis*0.2, w, w*1.4, i+t, style.Head, 0.57+0.38*t)
				local tip = CFrame.new(p) * CFrame.Angles(t*math.pi, i, -lane*ease)
				piece(Enum.PartType.Ball, Enum.Material.Neon, tip, Vector3.new(0.13,0.24,0.12)*w,
					style.Seam:Lerp(style.Head,ease), 0.04)
				glow(TX.Star, p + Vector3.zAxis*0.08, w*0.88, w, i, trim, 0.06)
			end
		elseif id == "prism" then
			-- Mirrored, hinged fans. The outer feathers open first and peel backwards.
			for _, side in { -1, 1 } do
				for i = 1, count do
					local v = (i-1)/(count-1)
					local spread = (0.38 + v*1.48)*open + release*0.45
					local base = CFrame.new(side*(0.05+release*c.Scatter), 0.23*ease - v*0.32, -v*0.12)
						* CFrame.Angles(0, side*(1-open+release)*b.Twist, -side*spread)
					local len = b.Reach * (1-v*0.46) * open
					local tint = skin.Accent:Lerp(style.Head,v)
					facet(base, len, b.Width*(1-0.35*v), tint, style.Seam:Lerp(style.Tail,v))
					glow(TX.Star, base * Vector3.new(0,len,0), 0.62, 0.62, spread, white, 0.15)
				end
			end
		elseif id == "tempest" then
			local charge = math.clamp((t-b.Strike)/(b.Touch-b.Strike), 0, 1)
			local drain = math.clamp((t-b.Touch)/(b.Decay-b.Touch), 0, 1)
			local peak = if still then 0.72 else charge * (1-drain)^2
			local spread = b.Spread * (open + b.Drift*release)
			for i = 1, count do
				local lane = (2*i-count-1)/(count-1)
				local bulge = 1 - math.abs(lane)
				local r = (0.82 + 0.43*bulge + 0.11*math.cos(i*4))*open
				local p = Vector3.new(lane*spread + 0.06*math.sin(i*4+t), b.Lift + b.Rise*(bulge+release)
					- 0.12*(1-open) + 0.1*math.sin(i*5+ease), -0.21 - 0.19*math.cos(i*3))
				-- Smoky edges roll over a shadowed base. Only the lower lip catches the discharge.
				local tint = b.Storm:Lerp(b.Rim, peak*0.21)
				piece(Enum.PartType.Ball, Enum.Material.Neon, CFrame.new(p), Vector3.new(1.04,0.73,0.69)*r,
					tint, 0.52 + 0.46*release)
				glow(TX.Smoke, p, r*1.86, r*1.41, lane*t, b.Storm, 0.08 + 0.57*release)
				glow(TX.Smoke, p+Vector3.new(0,r*0.21,r*0.39), r*1.44, r*1.18, lane+t, style.Seam, 0.04+0.52*release)
				glow(TX.Smoke, p+Vector3.new(lane*r*0.14,-r*0.12,r*0.4), r*1.38, r*0.87,
					-lane*t, tint, 0.21+0.39*release)
				glow(TX.Star, p+Vector3.new(0,-r*0.22,r*0.46), r*1.58, r, lane, b.Rim, 0.66-0.61*peak)
			end
			local foot = Vector3.new(0,b.Ground,0.1)
			local hit = b.Flare*charge*(1-drain)
			glow(TX.Star, foot, hit*1.8, hit*0.6, 0, b.Rim, 0.04)
			glow(TX.Star, foot, hit, hit, 0, white, 0.06)
		elseif id == "victorylap" then
			-- Spinning medals with inset faces. Each follows a different ballistic arc.
			for i = 1, count do
				local lane = (2*i-count-1)/(count-1)
				local h = b.Toss*(1-0.48*math.abs(lane))
				local p = Vector3.new(lane*1.7*ease, 4*h*t*(1-t)-t*t*0.8, 0.34*math.cos(i))
				local coin = CFrame.new(p)*CFrame.Angles(0, math.pi/2 + b.Spin*tau*t + i, lane*ease)
				local d = b.Diameter*(1-0.42*math.abs(lane))*open
				piece(Enum.PartType.Cylinder, Enum.Material.Metal, coin, Vector3.new(d*0.2,d,d), trim:Lerp(Config.Palette.Gunmetal,b.Patina), 0)
				piece(Enum.PartType.Cylinder, Enum.Material.Metal, coin, Vector3.new(d*0.22,d*0.79,d*0.79),
					skin.Accent:Lerp(style.Head, b.Patina/2), 0)
				piece(Enum.PartType.Cylinder, Enum.Material.Metal, coin, Vector3.new(d*0.24,d*0.51,d*0.51),
					trim:Lerp(Config.Palette.Gunmetal, b.Patina), 0)
				glow(TX.Star, p + Vector3.new(d*0.2,d*0.27,d*0.4), d, d, t+i, white, 0.05)
			end
		else
			-- A radial ice fracture. Large shards shear away from a cold mist and tumble.
			for i = 1, count do
				local a = tau*i/count
				local ray = Vector3.new(math.cos(a),math.sin(a),0.26*math.cos(i*2))
				local p = ray*(0.11*open + release*c.Travel) - Vector3.yAxis*b.Gravity*release^2
				local pose = CFrame.new(p)*CFrame.Angles(0,release*math.sin(i)*math.pi,a-math.pi/2+release*0.72)
				local length = b.Reach * (0.78+0.22*math.cos(i*3)) * open * (1-release*0.4)
				facet(pose, length, b.Width, shade:Lerp(style.Head,0.48), if i%3 == 0 then trim else style.Seam)
				glow(TX.Star, pose * Vector3.new(0,length,0), 0.63, 0.63, a, white, 0.1)
			end
		end
	end
end

-- Two trails per swing, including the existing SwingTrail. The width samples shape
-- the fading edge while the two attachment pairs follow the live hammer pose.
local function dressStroke(rig: Rig, id: string, k: number, view: boolean)
	local head = rig.head
	local c = F.Signature
	local skin = (F :: any)[id]
	local shape = skin.Stroke
	local style = S.Styles[id]
	local main = head:FindFirstChild("SwingTrail") :: Trail
	local seam = band(head, 0, shape.Edge, style.Seam, style.Tail)
	table.insert(rig.parts, seam.Attachment0 :: Attachment)
	table.insert(rig.parts, seam.Attachment1 :: Attachment)
	local keys = {}
	for i, width in shape.Shape do
		table.insert(keys, key((i-1)/(#shape.Shape-1), width))
	end
	main.WidthScale = NumberSequence.new(keys)
	main.Color = ColorSequence.new(skin.Accent, style.Head)
	if id == "prism" then
		local stop = ColorSequenceKeypoint.new
		main.Color = ColorSequence.new({ stop(0, style.Tail), stop(0.32, style.Seam), stop(0.65, skin.Accent), stop(1, style.Head) })
	end
	if id == "tempest" then
		local stop = ColorSequenceKeypoint.new
		main.Color = ColorSequence.new({ stop(0, style.Seam), stop(0.3, skin.Burst.Rim), stop(1, skin.Burst.Storm) })
		seam.Color = ColorSequence.new(Config.Palette.WarmWhite, skin.Accent)
	end
	main.Transparency = NumberSequence.new({ key(0, c.TailAlpha), key(0.42, 0.38), key(0.76, 0.76), key(1, 1) })
	main.LightEmission = c.Emission
	seam.WidthScale = if id == "victorylap" or id == "tempest" then main.WidthScale else NumberSequence.new(1, 0)
	seam.LightEmission = main.LightEmission
	seam.Brightness = main.Brightness
	local axis = if view then Vector3.xAxis else Vector3.yAxis
	local lane = if view then c.ViewLane else c.Lane*k
	local function place(t: Trail, base: Vector3, offset: number, width: number)
		local a, b = t.Attachment0 :: Attachment, t.Attachment1 :: Attachment
		local centre = base + axis * offset * lane
		a.Position, b.Position = centre - axis*width*k, centre + axis*width*k
	end
	local start: number? = nil
	local model = head:FindFirstAncestorOfClass("Model")
	local handle = model and model:FindFirstChild("Handle", true)
	local echoAt = math.huge
	local echo = signature(id, rig.parts, false, true)
	local stroke, step = rig.stroke, rig.step
	local function position(u: number)
		local t = if view then u^c.ViewPower else u
		local base = Vector3.new(0, if view then -c.ViewDrop*(1-t) else 0, head.Size.Z*c.Face)
		local spread = 1
		if id == "prism" then
			spread = 1 - 2*t
		elseif id == "tempest" then
			spread = 0.24 + 0.71*math.sin(t*math.pi)
		elseif id == "kiln" then
			spread = 0.4 + t*0.6
		elseif id == "victorylap" then
			spread = math.cos(t*math.pi)
		end
		place(main, base, -spread, shape.Width)
		place(seam, base, spread, shape.Edge)
	end
	rig.stroke = function(on, progress)
		stroke(on)
		if on then
			start = start or os.clock()
			position(progress or 0)
			seam.Lifetime = main.Lifetime
		else
			start = nil
		end
		seam.Enabled = on
	end
	rig.clear = function()
		echoAt, start = math.huge, nil
		seam:Clear()
		echo(CFrame.identity, 0, -1, true)
	end
	rig.reflect = function(at)
		if echoAt == math.huge then
			echoAt = at
		end
	end
	rig.step = function(now, show, still)
		step(now, show, still)
		if not show then
			if rig.clear then
				rig.clear()
			end
			return
		end
		if start and not view then
			position(math.clamp((now-start)/(Config.Swing.StrikeTime-Config.Swing.WindupTime), 0, 1))
		end
		local camera = Workspace.CurrentCamera
		if camera and now >= echoAt then
			local age = (now-echoAt)/c.EchoTime
			local travel = if still then 1 else 1 - (1 - math.min(age, 1))^2
			-- The imported heads have different bounds. Follow the actual shaft in both views.
			local grip = if handle and handle:IsA("BasePart") then handle.Position
				else head.Position - head.CFrame.UpVector * head.Size.Y
			local pos = head.Position:Lerp(grip, c.Grip * travel)
			local frame = CFrame.new(pos) * camera.CFrame.Rotation
			echo(frame + camera.CFrame.ZVector * (c.Lift * k), c.EchoRadius * k, age, still)
			if age >= 1 then
				echoAt = math.huge
			end
		end
	end
end

local function enhance(rig: Rig, id: string, k: number, view: boolean)
	local head = rig.head
	local c = (F :: any)[id]
	local source = point(head, Vector3.zero)
	table.insert(rig.parts, source)
	local glow = c.Light or F.Glow
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Enabled = c.Accent, glow.Range * k / F.WorldScale, false
	light.Parent = source
	if id ~= "binary" then
		dressStroke(rig, id, k, view)
	end
	local step, stroke = rig.step, rig.stroke
	local swinging = false
	rig.stroke = function(on, progress)
		stroke(on, progress)
		swinging = on
	end
	rig.step = function(now, show, still)
		step(now, show, still)
		local pulse = if still then 0 else math.sin(now * tau * glow.Hz)
		light.Enabled = show and not Performance.low() and (id ~= "binary" or orbitFocus[head] == true)
		-- Zero brightness while hidden: leaving low spec can switch Enabled back on for a rig that no longer steps.
		light.Brightness = if show then glow.Brightness * k / F.WorldScale * (1 + pulse * glow.Pulse) * (if swinging then F.Glow.Swing else 1) else 0
	end
end

function SkinFx.has(id: string): boolean
	return builders[id] ~= nil
end

local function drop(head: BasePart)
	local rig = rigs[head]
	if rig then
		rigs[head] = nil
		for _, part in rig.parts do
			part:Destroy()
		end
	end
end

-- Build (or rebuild) the rig on a hammer head. Called by HammerFx.dress on build and on skin change.
function SkinFx.dress(head: BasePart, id: string, firstPerson: boolean)
	drop(head)
	local build = builders[id]
	local style = S.Styles[id]
	if not build or not style then
		return
	end
	local k = if firstPerson then F.ViewScale else F.WorldScale
	local rate = if firstPerson then F.ViewRate else 1
	local rig = build(head, style, trimOf(id, style), k, rate)
	enhance(rig, id, k, firstPerson)
	rigs[head] = rig
end

function SkinFx.reflect(head: Instance?, delay: number)
	local rig = if head and head:IsA("BasePart") then rigs[head] else nil
	if rig and rig.reflect and rig.shown then
		rig.reflect(os.clock() + math.max(delay, if rig.orbit then F.binary.Reflection.Delay else F.Signature.EchoDelay))
	end
end

-- Returns true if a skin rig owns this head (its ribbons outlast the normal trail).
function SkinFx.stroke(head: Instance?, on: boolean, clear: boolean?, progress: number?): boolean
	local rig = if head and head:IsA("BasePart") then rigs[head] else nil
	if rig then
		rig.stroke(on and rig.shown ~= false, progress)
		if clear and rig.clear then
			rig.clear()
		end
	end
	return rig ~= nil
end

-- Contact bursts ----------------------------------------------------------------------------------

-- Build one branching channel in the strike plane, then run a leader down it and a
-- return pulse back up. The same path persists through the glow, with no frame jitter.
local function lightning(origin: Attachment, frame: CFrame, radius: number)
	local c = F.tempest.Burst
	local low = Performance.low()
	local v = Vector3.new
	local path = {
		v(-0.12, c.Lift, 0.12), v(-0.08, 0.61, 0.16), v(-0.21, 0.41, 0.13),
		v(-0.13, 0.33, 0.15), v(-0.18, 0.2, 0.16), v(0.08, 0.14, 0.18),
		v(0.02, 0.01, 0.16), v(0.15, -0.12, 0.12), v(0.04, -0.29, 0.13),
		v(0.09, -0.38, 0.15), v(0, c.Ground, 0.16),
	}
	local segments: { { core: Beam, aura: Beam?, start: number, width: number } } = {}
	local function strand(points: { Vector3 }, start: number, scale: number)
		local previous: Attachment? = nil
		for j, p in points do
			local a = point(origin, frame:VectorToWorldSpace(p * radius))
			if previous then
				local u = (j-2)/(#points-1)
				local core = Instance.new("Beam")
				core.Attachment0, core.Attachment1 = previous, a
				core.Enabled, core.FaceCamera = false, true
				core.LightInfluence, core.LightEmission = 0, 0
				core.Color = ColorSequence.new(c.Rim:Lerp(Config.Palette.WarmWhite, 0.85), S.Styles.tempest.Seam)
				core.Parent = a
				local aura = if low then nil else core:Clone()
				if aura then
					aura.Color = ColorSequence.new(c.Rim, Config.Palette.Periwinkle)
					aura.ZOffset = -c.Width/2
					aura.Parent = a
				end
				table.insert(segments, { core = core, aura = aura, start = start+(1-start)*u,
					width = radius*c.Width*scale*(1-u*0.56) })
			end
			previous = a
		end
	end
	strand(path, 0, 1)
	if not low then
		strand({ path[3], v(-0.44,0.29,0), v(-0.49,0.06,0), v(-0.73,-0.06,0), v(-0.84,-0.37,0) }, 0.23, 0.52)
		strand({ path[6], v(0.38,0.09,0), v(0.51,0.12,0), v(0.62,-0.16,0), v(0.93,-0.3,0) }, 0.49, 0.63)
	end
	local active = false
	return function(age: number, still: boolean)
		local on = age >= c.Strike and age < c.Decay
		if not on and not active then
			return
		end
		active = on
		local t = if still then c.Touch else age
		local front = (t-c.Strike)/(c.Touch-c.Strike)
		local back = (t-c.Touch)/(c.Return-c.Touch)
		local fade = math.clamp((t-c.Return)/(c.Decay-c.Return), 0, 1)
		local alpha = NumberSequence.new(fade)
		local glow = NumberSequence.new(c.Gloom + (1-c.Gloom)*fade)
		for _, segment in segments do
			local pulse = if still then 0 else math.max(0, 1-math.abs(1-segment.start-back)*2)
			local w = segment.width*(1+pulse)*(1-fade)
			local core, aura = segment.core, segment.aura
			core.Enabled = on and front >= segment.start
			core.Width0, core.Width1, core.Transparency = w, w*0.91, alpha
			if aura then
				aura.Enabled = core.Enabled
				aura.Width0, aura.Width1, aura.Transparency = w*c.Halo, w*c.Halo*0.91, glow
			end
		end
	end
end

-- The built-in flame texture has a dark base. Use the particle renderer's additive
-- blend, and fire the jets only after the white combat flash has receded.
local function discharge(origin: Attachment, id: string, s: Style, k: number, b: Budget, camera: Camera)
	local fire = id == "kiln"
	local spec = if fire then F.Signature.FireJet else F.Signature.Charge
	local lanes = if Performance.low() then 1 else F.Signature.LowCount
	local low = Performance.low()
	for i = -lanes, lanes do
		local lane = i/lanes
		local offset = if fire then camera.CFrame.RightVector * (lane*k)
			else camera.CFrame.UpVector * (F.tempest.Burst.Ground*F.Signature.Radius*k)
		local a = point(origin, offset)
		a.WorldCFrame = CFrame.new(a.WorldPosition) * camera.CFrame.Rotation
			* CFrame.Angles(0, 0, if fire then -lane*0.71 else lane*math.pi/2)
		local jet = emitter(a, spec.Spec, if fire then Config.Palette.CoreGold else s.Seam,
			if fire then F.kiln.Accent else Config.Palette.Periwinkle, if fire then TX.Fire else TX.Star, k)
		jet.LightEmission, jet.Brightness = spec.Emission, spec.Brightness
		jet.Orientation = Enum.ParticleOrientation.VelocityParallel
		jet.Squash = NumberSequence.new(if fire then 0.22 else 0.68)
		jet.Transparency = NumberSequence.new({ key(0, 0.09), key(0.42, 0.24), key(1, 1) })
		emit(b, jet, if low then 2 else spec.Count)
	end
end

local function kilnContact(origin: Attachment, s: Style, trim: Color3, k: number, b: Budget): (number, ((number) -> ())?)
	local c = F.kiln
	local burst = emitter(origin, c.Hit.Spec, s.Seam, trim, TX.Fire, k)
	burst.Orientation, burst.Squash = Enum.ParticleOrientation.VelocityParallel, NumberSequence.new(0.75)
	emit(b, burst, c.Hit.Count)
	return c.Hit.Spec[2], nil
end

local function victoryContact(origin: Attachment, s: Style, gold: Color3, k: number, ko: boolean, camera: Camera, b: Budget): (number, ((number) -> ())?)
	local c = F.victorylap
	local colours = { gold, s.Tail, s.Head }
	if not ko then
		emit(b, emitter(origin, c.Pop.Spec, s.Tail, s.Tail, TX.Star, k), c.Pop.Count)
		for _, colour in colours do
			emit(b, paper(origin, c.Puff.Spec, colour, k), c.Puff.Count)
		end
		return c.Puff.Spec[2], nil
	end
	local right, up = camera.CFrame.RightVector, Vector3.yAxis
	-- Confetti cannons: two cones tilted apart, in the camera's plane.
	for _, side in { -1, 1 } do
		local nozzle = point(origin, right * side * 0.5)
		nozzle.WorldCFrame = CFrame.fromMatrix(nozzle.WorldPosition, right, up) * CFrame.Angles(0, 0, math.rad(-side * c.Cannon.Tilt))
		for _, colour in colours do
			emit(b, paper(nozzle, c.Cannon.Spec, colour, k), c.Cannon.Count)
		end
	end
	-- A firework ring a beat later, facing the camera.
	local fireworks: { ParticleEmitter } = {}
	local centre = up * c.Firework.Radius * k
	for i = 1, if Performance.low() then 0 else c.Firework.Count do
		local angle = tau * i / c.Firework.Count
		local dir = right * math.cos(angle) + up * math.sin(angle)
		local a = point(origin, centre + dir * c.Firework.Radius * k)
		a.WorldCFrame = CFrame.fromMatrix(a.WorldPosition, right * math.sin(angle) - up * math.cos(angle), dir)
		fireworks[i] = emitter(a, c.Firework.Spec, if i % 2 == 0 then gold else s.Tail, gold, TX.Star, k)
	end
	-- Streamers: paper strips thrown up and out, fluttering down.
	local streamers: { { a: Attachment, b: Attachment } } = {}
	for i = 1, c.Streamers.Count do
		local a0, a1 = point(origin, Vector3.zero), point(origin, Vector3.zero)
		local t = strip(a0, a1, if i % 2 == 0 then gold else s.Tail, gold, c.Streamers.Life)
		t.LightEmission, t.Brightness = 0.25, 1.6
		t.WidthScale = NumberSequence.new(1, 0.65)
		t.Transparency = NumberSequence.new(0, 0.36)
		t.Enabled = true
		streamers[i] = { a = a0, b = a1 }
	end
	local popped = false
	local n = c.Streamers.Count
	local width = c.Streamers.Width * k
	return math.max(c.Cannon.Spec[2], c.Streamers.Time), function(t: number)
		if not popped and t >= c.Firework.Delay then
			popped = true
			for _, e in fireworks do
				emit(b, e, 1)
			end
		end
		local u = math.min(t / c.Streamers.Time, 1)
		for i, pair in streamers do
			local lane = (i - 1) / math.max(n - 1, 1) * 2 - 1
			local wave = tau * (u * 2.5 + i / n)
			local x = lane * c.Streamers.Span * (1 - (1 - u) ^ 2) + u * 0.43 * math.sin(wave)
			local y = (c.Streamers.Rise + i % 3 * 2) * u * (1 - u) - u
			local tip = (right * x + up * y) * k + camera.CFrame.LookVector * (0.52 * math.cos(wave))
			local edge = (right + up * 0.35 * math.cos(wave)) * width / 2
			pair.a.Position, pair.b.Position = tip - edge, tip + edge
		end
	end
end

-- Contact effects: (origin, style, trim, scale, K.O.?, camera, budget) -> (seconds, step?, extra parts?)
type Contact = (Attachment, Style, Color3, number, boolean, Camera, Budget) -> (number, ((number) -> ())?, { Instance }?)

-- The face points down local -Z. Two short tracks end at the same point,
-- then the same two parts break away across the face as chips.
local function binaryContact(frame: CFrame, s: Style, trim: Color3, k: number, ko: boolean)
	local c = F.binary.Mark
	local delay = if ko then c.KoDelay else 0
	local flash = block("BR_OrbitPoint", Vector3.one * c.Point * k, Config.Palette.WarmWhite)
	flash.Shape, flash.Position = Enum.PartType.Ball, frame.Position
	local tracks = {
		block("BR_OrbitTrack", Vector3.one, trim:Lerp(Config.Palette.WarmWhite, c.WhiteMix)),
		block("BR_OrbitTrack", Vector3.one, s.Tail:Lerp(Config.Palette.WarmWhite, c.WhiteMix)),
	}
	flash.Transparency, tracks[1].Transparency, tracks[2].Transparency = 1, 1, 1
	local function step(t: number)
		t -= delay
		if t < 0 then
			return
		end
		local still = ShieldFx.reducedMotion()
		local u = math.clamp((t - c.Meet) / (c.Time - c.Meet), 0, 1)
		flash.Transparency = if still then math.min(t / c.Time, 1) else u
		for i, track in tracks do
			local side = i * 2 - 3
			if still or t < c.Meet then
				local delta = frame:VectorToWorldSpace(Vector3.new(side * c.Lane, 0, c.Length) * k)
				track.Size = Vector3.new(c.Width * k, c.Width * k, delta.Magnitude)
				track.CFrame = CFrame.lookAt(frame.Position + delta / 2, frame.Position)
			else
				track.Size = Vector3.new(c.Chip, c.Width, c.Width) * k
				track.CFrame = frame * CFrame.new(side * c.Travel * k * (1 - (1 - u) ^ 2), 0, 0)
			end
			track.Transparency = u
		end
	end
	step(0)
	return delay + c.Time, step, { flash, tracks[1], tracks[2] }
end

local function prismContact(origin: Attachment, s: Style, trim: Color3, k: number, _ko: boolean, _camera: Camera, b: Budget)
	local scatter = F.prism.Scatter
	emit(b, emitter(origin, scatter.Spec, s.Tail, trim, TX.Star, k), scatter.Count)
	return scatter.Spec[2], nil
end

local function tempestContact(origin: Attachment, s: Style, _trim: Color3, k: number, _ko: boolean, _camera: Camera, b: Budget)
	local c = F.tempest
	local puff = emitter(origin, c.Puff.Spec, s.Seam, s.Head, TX.Smoke, k)
	puff.LightEmission, puff.Brightness = 0, 1
	puff.Transparency = NumberSequence.new(c.Puff.Alpha, 1)
	emit(b, puff, c.Puff.Count)
	return c.Puff.Spec[2], nil
end

local function skipperContact(origin: Attachment, s: Style, trim: Color3, k: number, ko: boolean, camera: Camera, b: Budget)
	local c = F.skipper
	local low = Performance.low()
	for _, colour in { trim, s.Seam } do
		emit(b, paper(origin, c.Puff.Spec, colour, k), c.Puff.Count)
	end
	local right, up = camera.CFrame.RightVector, Vector3.yAxis
	if ko then
		for _, side in { -1, 1 } do
			local nozzle = point(origin, right * side * 0.65 * k)
			nozzle.WorldCFrame = CFrame.fromMatrix(nozzle.WorldPosition, right, up) * CFrame.Angles(0, 0, math.rad(-side * c.Cannon.Tilt))
			for _, tint in { trim, s.Seam, s.Tail } do
				emit(b, paper(nozzle, c.Cannon.Spec, tint, k), c.Cannon.Count)
			end
		end
	end
	local base = origin.WorldPosition
	local ice: { Part } = {}
	for i = 1, c.Shards.Count do
		ice[i] = block("BR_SkinFxIce", c.Shards.Size * k, if i % 3 == 0 then s.Head else s.Seam)
		ice[i].Shape = Enum.PartType.Wedge
		ice[i].CFrame = CFrame.new(base)
	end
	local w = c.Wave
	local fans: { { a: ParticleEmitter, b: ParticleEmitter } } = {}
	if ko and not low then
		local back = -camera.CFrame.LookVector * Vector3.new(1, 0, 1)
		back = if back.Magnitude > 1e-3 then back.Unit else Vector3.xAxis
		for i = 1, w.Fans do
			local lane = 2 * (i - 1) / (w.Fans - 1) - 1
			local seat = point(origin, (right * lane * w.Span + back * (lane * lane - 1.5)) * k) -- behind the impact
			fans[i] = {
				a = paper(seat, w.Salute, if i % 2 == 0 then trim else s.Seam, k),
				b = emitter(seat, w.Flurry, s.Tail, s.Tail, TX.Star, k),
			}
		end
	end
	local nextFan = 1
	local life = if ko
		then math.max(c.Cannon.Spec[2], w.Start + w.Fans * w.Delay + w.Salute[2])
		else math.max(c.Shards.Flight, c.Puff.Spec[2])
	local spread = c.Shards.Spread * k
	return life, function(t: number)
		while nextFan <= #fans and t >= w.Start + (nextFan - 1) * w.Delay do
			emit(b, fans[nextFan].a, w.Count)
			emit(b, fans[nextFan].b, w.Stars)
			nextFan += 1
		end
		if t < c.Shards.Flight then
			local u = t / c.Shards.Flight
			for i, shard in ice do
				local angle = tau * i / #ice
				local height = (5 + i % 4) * u * (1 - u) * k
				local pos = base + Vector3.new(spread * (1 - (1 - u) ^ 2) * math.cos(angle), height, spread * (1 - (1 - u) ^ 2) * math.sin(angle))
				shard.CFrame = CFrame.new(pos) * CFrame.Angles(0, -angle, -u * (2 + i % 3))
				shard.Transparency = 0.14 + 0.86 * u ^ 2
			end
		elseif ice[1].Transparency < 1 then
			for _, shard in ice do
				shard.Transparency = 1
			end
		end
	end, ice
end

local contacts: { [string]: Contact } = {
	kiln = function(origin, s, trim, k, _ko, _camera, b)
		return kilnContact(origin, s, trim, k, b)
	end,
	victorylap = function(origin, s, gold, k, ko, camera, b)
		return victoryContact(origin, s, gold, k, ko, camera, b)
	end,
	prism = prismContact,
	tempest = tempestContact,
	skipper = skipperContact,
}

-- A waterspout of rolling spray feeds a layered storm bank, then blows out across the court.
-- Only the floor estimate comes from the victim. All geometry lives in the contact budget.
local function cloudNine(pos: Vector3, victim: Model?, camera: Camera)
	local c, b = F.tempest.Eye, F.tempest.Burst
	local low, still = Performance.low(), ShieldFx.reducedMotion()
	local v, up = Vector3.new, Vector3.yAxis
	local ice, white = S.Styles.tempest.Seam, Config.Palette.WarmWhite
	local parts: { Instance } = {}
	local meshes: { [Part]: SpecialMesh } = {}
	local function solid(color: Color3): Part
		local p = block("BR_Signature_tempest", Vector3.one, color)
		-- Ball parts force uniform dimensions. Scale a sphere mesh along the flow instead.
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
		meshes[p] = mesh
		p.Material = Enum.Material.SmoothPlastic
		p.Transparency = 1
		table.insert(parts, p)
		return p
	end
	local root = victim and victim:FindFirstChild("HumanoidRootPart")
	local height = c.Floor
	if victim and root and root:IsA("BasePart") then
		local humanoid = victim:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.HipHeight > 0 then
			height = math.clamp(humanoid.HipHeight + root.Size.Y/2, c.MinFloor, c.MaxFloor)
		end
	end
	local floor = pos - up*height
	local top = pos + up*c.Height
	local origin = point(Workspace.Terrain, floor)
	table.insert(parts, origin)
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Range, lamp.Brightness = ice, c.Range, 0
	lamp.Parent = origin
	local clouds, drops, waves = {}, {}, {}
	local stop = ColorSequenceKeypoint.new
	-- Light the tops of the billows and let the discharge catch their torn lower edges.
	local sky = ColorSequence.new({
		stop(0,white), stop(0.31,ice), stop(0.49,Config.Palette.Periwinkle),
		stop(0.65,c.Deep), stop(0.79,b.Rim), stop(1,white),
	})
	local surf = ColorSequence.new({
		stop(0,ice), stop(0.27,white), stop(0.46,b.Rim), stop(0.61,c.Water), stop(0.84,c.Deep), stop(1,ice),
	})
	for _ = 1, if low then c.LowClouds else c.Clouds do
		table.insert(clouds, {
			shade = sprite(parts, TX.Smoke), billow = sprite(parts, TX.Smoke, sky),
			lip = sprite(parts, TX.Smoke, surf),
		})
	end
	for i = 1, if still then 0 elseif low then c.LowDrops else c.Drops do
		local bead = solid(if i%3 == 0 then white else b.Rim)
		if i%3 == 0 then
			bead.Material = Enum.Material.Neon
		end
		table.insert(drops, bead)
	end
	for _ = 1, if low then c.LowSteps else c.Steps do
		table.insert(waves, { mist = sprite(parts,TX.Smoke,surf), whitecap = sprite(parts,TX.Smoke) })
	end
	local heart, flash = sprite(parts,c.Glow), sprite(parts,TX.Star)
	local mist, corona = sprite(parts,TX.Smoke), sprite(parts,c.Glow)
	local boltScale = (height+c.Height)/(b.Lift-b.Ground)
	local source = point(Workspace.Terrain, floor - up*b.Ground*boltScale)
	table.insert(parts, source)
	local _, yaw = camera.CFrame:ToOrientation()
	local bolt = if still then nil else lightning(source, CFrame.Angles(0,yaw,0), boltScale)
	local splash = emitter(origin, c.Spray, ice, b.Rim, TX.Star, 1)
	local foam = emitter(origin, c.Foam, ice, c.Water, TX.Smoke, 1)
	foam.LightEmission, foam.Brightness = 0.12, 1
	foam.Rotation, foam.RotSpeed = NumberRange.new(0,360), NumberRange.new(-160,160)
	local drift = emitter(origin, c.Spindrift, white, b.Rim, TX.Star, 1)
	local allowance = budget()
	local fired, wisps = false, 0
	local function smooth(x: number): number
		local t = math.clamp(x, 0, 1)
		return t*t*(3-2*t)
	end
	local function step(t: number)
		local rise = if still then 1 else 1-(1-math.min(1,t/c.Rise))^3
		local fall = if still then 0 else smooth((t-c.Hold)/(c.Hit-c.Hold))
		local after = math.clamp((t-c.Hit)/(c.Time-c.Hit),0,1)
		local fade = smooth(after)
		local peak = if still then 0 else fall*(1-after)^4
		local open = smooth(t/c.Open)*(1-fade)
		local turn = if still then 0 else math.min(t,c.Hit)*c.Speed + rise
		local kick = 1-(1-math.min(1,after/c.Pop))^3
		local swell = if still then 1 else 1+0.22*math.sin(t*tau/c.Rise)*math.max(0,1-t/c.Rise)
		local span = height+c.Height
		-- Each wisp rolls independently in world space. The two sides of the spiral
		-- occlude one another as they move past the camera.
		for i, crest in waves do
			local u = (i-1)/#waves
			local a = turn+c.Twist*u+tau*(i%2)/2
			local dir = v(math.cos(a),0,math.sin(a))
			local curl = math.sin(i*7+turn)
			local push = kick*(0.6+after)*(0.84+0.24*math.sin(i*3))
			local r = c.Width*(0.21+u*u*0.8)*swell*open*(1-fall)+c.Splash*push
			local h = span*rise*u*(1-fall)+c.Arc*kick*(1-after)^3*(0.32+0.28*curl)
			local p = floor+dir*r+up*h
			local width = c.Thickness*(0.72+0.52*u+0.14*curl)*open
			local roll = 0.47*math.cos(a-yaw)+0.18*curl
			local density = open*(1-fall+kick)
			crest.mist(p,width*1.32,width*(0.63+0.2*kick),roll,white,1-density*0.94)
			crest.whitecap(p+up*(width*0.12)+dir*width*0.24,width*0.92,width*0.32,
				roll+0.12*curl,if i%3 == 0 then ice else b.Rim,1-density*(0.61+0.24*curl))
		end
		for i, puff in clouds do
			local a = tau*i/#clouds+turn*0.3+after
			local dir = v(math.cos(a),0,math.sin(a))
			local p = top+dir*c.Width*(0.76*open+after)+up*(math.sin(i*4)*0.51+after)
			local size = c.Size*(1+0.2*math.cos(i*3))*open*swell
			local roll = 0.34*math.sin(a*2)
			puff.shade(p-dir*0.66,size*1.28,size*0.86,a,c.Deep:Lerp(b.Rim,peak),1-open)
			puff.billow(p+up*0.38+dir*0.48,size*1.32,size,roll,white,1-open)
			puff.lip(p-up*0.73+dir*0.64,size,size*0.56,-roll,ice:Lerp(white,peak),1-open*0.94)
		end
		for i, bead in drops do
			local u = (i*0.618 + turn/tau)%1
			local a = i*2.4+turn+after*0.4
			local dir = v(math.cos(a),0,math.sin(a))
			local r = c.Width*(1.25-rise*0.42)*(1-fall) + c.Splash*(0.32*kick+after)
			local h = span*u*(1-fall)+c.Arc*4*after*(1-after)*(0.82+0.36*math.sin(i))
			local p = floor+up*h+dir*r
			local d = c.Drop*(1+0.42*math.sin(i*5))
			meshes[bead].Scale = v(d,d,d*(2+fall))
			bead.CFrame = CFrame.lookAt(p,p+up*(1-2*after)+dir*fall+v(-dir.Z,0,dir.X)*(1-fall))
			bead.Transparency = 1-open*(if fall > 0 then 1 else math.sin(math.pi*u))
		end
		local energy = open*(1-fall)
		local pulse = if still then 0 else rise*(0.5+0.5*math.sin(2*turn))^4
		heart(top-up*1.35,c.Size,c.Size*0.54,0,ice,1-energy*(0.39+0.48*pulse))
		corona(floor+up*(height+rise),c.Size*0.8,c.Size*1.4,0,b.Rim,1-energy*0.48)
		if not still and not low and t < c.Hold and wisps < math.floor(rise*c.Clouds) then
			wisps += 1
			emit(allowance, drift, c.LowClouds)
		end
		mist(floor+up*0.2,c.Splash*(1+after),c.Arc*after,0,ice,1-fall*(1-fade))
		flash(floor+up*0.4,c.Flare,c.Flare*0.62,0,white,1-peak)
		lamp.Brightness = if still then 0 else c.Light*(peak+energy*0.16)
		if bolt then
			bolt(b.Strike+(t-c.Hold)*(b.Touch-b.Strike)/(c.Hit-c.Hold),false)
		end
		if t >= c.Hit and not fired and not still then
			fired = true
			emit(allowance, splash, if low then c.LowDrops else c.Sparks)
			emit(allowance, foam, if low then c.LowClouds else c.Clouds*2)
		end
	end
	local now = os.clock()
	table.insert(live, { started = now, finish = now+c.Time, step = step, parts = parts })
end

-- The hit is fixed in the arena. Only the initial yaw frames the reveal.
-- Layer translucent material around a physical focal point, leaving play and the camera alone.
local function finisher(pos: Vector3, id: string, camera: Camera, victim: Model?)
	local c = F.Finisher
	local theme = (c :: any)[id]
	local style = S.Styles[id]
	local low, still = Performance.low(), ShieldFx.reducedMotion()
	local white = Config.Palette.WarmWhite
	local gold, violet = Config.Palette.CoreGold, Config.Palette.Violet
	local v, up, rot, at = Vector3.new, Vector3.yAxis, CFrame.Angles, CFrame.new
	local _, yaw = camera.CFrame:ToOrientation()
	local frame = at(pos)*rot(0,yaw,0)
	local ground = c.Floor
	local humanoid = victim and victim:FindFirstChildOfClass("Humanoid")
	local root = victim and victim:FindFirstChild("HumanoidRootPart")
	if humanoid and root and root:IsA("BasePart") and humanoid.HipHeight > 0 then
		ground = math.clamp(humanoid.HipHeight+root.Size.Y/2,c.MinFloor,c.MaxFloor)
	end
	local origin = point(Workspace.Terrain,pos)
	local parts: { Instance } = { origin }
	local allowance = budget()
	local main, edge, shade = theme.Main, theme.Edge, theme.Shade
	local light = Instance.new("PointLight")
	light.Range, light.Brightness, light.Color, light.Parent = c.Range, 0, main, origin
	local stop = ColorSequenceKeypoint.new
	local tint = ColorSequence.new({
		stop(0,white), stop(0.28,edge), stop(0.48,main), stop(0.68,shade), stop(1,main),
	})
	local function shape(kind: Enum.PartType, material: Enum.Material, color: Color3)
		local part = block("BR_Signature_"..id,Vector3.one,color)
		part.Transparency, part.Shape, part.Material = 1, kind, material
		table.insert(parts,part)
		return part
	end
	local function place(part: Part, pose: CFrame, size: Vector3, opacity: number)
		part.Size, part.CFrame = size, frame*pose
		part.Transparency = 1-math.clamp(opacity,0,1)
	end
	local function smooth(x: number): number
		local u = math.clamp(x,0,1)
		return u*u*(3-2*u)
	end
	local haze, rays = {}, {}
	for _ = 1, if low then c.LowLayers else c.Layers do
		table.insert(haze, sprite(parts,TX.Smoke,tint))
		table.insert(rays, sprite(parts,TX.Smoke))
	end
	local flash, halo = sprite(parts,TX.Star), sprite(parts,c.Glow)
	local grit = emitter(origin,c.Dust,edge,main,TX.Star,1)
	local burst = emitter(origin,theme.Burst,edge,main,if id == "kiln" then TX.Fire else TX.Star,1)
	local accent: ((number) -> ())? = nil
	if not still and not low then
		emit(allowance,grit,c.DustCount)
		if id == "victorylap" then
			local _, update = victoryContact(origin,style,gold,F.WorldScale,true,camera,allowance)
			accent = update
		elseif id == "kiln" then
			local jets = emitter(point(origin,-up*ground),c.Flames,gold,main,TX.Fire,1)
			jets.LightEmission, jets.Brightness = 0.72, 2.6
			jets.Rotation = NumberRange.new(-40,40)
			emit(allowance,jets,c.FlameCount)
		end
	end
	local rim = if id == "binary" then sprite(parts,c.Glow) else nil
	local count = if low then theme.Low else theme.Count
	local objects: { Part } = {}
	local glints = {}
	local ball, wedge, disk = Enum.PartType.Ball, Enum.PartType.Wedge, Enum.PartType.Cylinder
	local metal, neon, glass = Enum.Material.Metal, Enum.Material.Neon, Enum.Material.Glass
	local function add(kind: Enum.PartType, material: Enum.Material, color: Color3)
		table.insert(objects,shape(kind,material,color))
	end
	if id == "binary" then
		add(ball,Enum.Material.Slate,shade)
		add(ball,Enum.Material.Marble,edge)
		add(ball,Enum.Material.Marble,violet)
	elseif id == "victorylap" then
		-- A stepped, two-tone winner's cup, stem and plinth.
		for i = 1, c.CupSteps do
			add(disk,metal,if i == 1 then shade elseif i == c.CupSteps or i == 3 then main else main:Lerp(shade,0.46-0.018*i))
		end
		add(ball,neon,edge)
	elseif id == "kiln" then
		add(disk,Enum.Material.CorrodedMetal,shade)
		add(disk,neon,main)
	end
	for i = 1,count do
		table.insert(glints,sprite(parts,TX.Star))
		if id == "prism" or id == "skipper" then
			add(wedge,if id == "skipper" then Enum.Material.Ice else glass,main:Lerp(shade,0.35+(i%3)*0.23))
			add(wedge,Enum.Material.Marble,if id == "prism" then violet:Lerp(style.Tail,(i%3)*0.32) else edge:Lerp(shade,0.28+(i%3)*0.16))
		elseif id == "kiln" then
			add(wedge,Enum.Material.CorrodedMetal,main)
			add(wedge,metal,gold)
		elseif id == "victorylap" then
			add(wedge,metal,main:Lerp(shade,0.16+0.11*(i%3)))
		else
			add(ball,neon,if i%2 == 0 then edge else main)
		end
	end
	local fired = false
	local function step(age: number)
		local t = if still then theme.Break*0.79 else age
		local grow = smooth(t/theme.Rise)
		local release = smooth((t-theme.Break)/(theme.Time-theme.Break))
		local snap = 1-(1-math.min(1,release/c.Snap))^3
		local fade = smooth(age/c.FadeIn)*(1-smooth((age-theme.Fade)/(theme.Time-theme.Fade)))
		local spin = t*theme.Speed
		local pulse = if still then 0 else math.max(0,1-math.abs(t-theme.Break)/c.Flash)^2
		local radius = theme.Radius
		local floor = -up*ground
		if accent then
			accent(age)
		end
		if not fired and not still and age >= theme.Break then
			fired = true
			emit(allowance,burst,theme.Sparks)
			if id == "kiln" then
				discharge(origin,id,style,1,allowance,camera)
			end
		end
		light.Brightness = if still then 0 else c.Light*fade*(0.09+pulse)
		-- Texture moves in depth. Each theme has its own flow and release.
		for i, draw in haze do
			local u = (i-1)/#haze
			local a = u*tau+spin
			local dir = v(math.cos(a),0,math.sin(a))
			local wave = math.sin(i*2.4+spin)
			local p, roll = Vector3.zero, 0
			local w, h = c.Haze, c.Haze
			if id == "binary" then
				p = rot(0,0,theme.Tilt)*(dir*radius*(0.6+0.21*wave)*(1-snap)+up*wave*0.53)
				p += dir*radius*release
				roll, h = -theme.Tilt+0.23*wave, w*0.68
			elseif id == "kiln" then
				local f = (u+t*0.87)%1
				p = floor+dir*radius*(0.31+0.45*f)+up*(ground+theme.Height)*f*grow
				roll, w, h = -dir.X*0.46, w*0.83, h*(1.26+0.35*wave)
			elseif id == "prism" then
				local side = if i%2 == 0 then 1 else -1
				p = v(side*radius*u*grow, (u*u*theme.Height-0.45)*grow+release*2, wave*0.68)
				roll, h = -side*(0.35+0.52*u), w*0.88
			elseif id == "skipper" then
				p = floor+dir*radius*(grow*0.54+snap)+up*(0.58+wave*0.37+2*release)
				w, h, roll = w*1.36,h*0.82,0.18*wave
			else
				local side = if i%2 == 0 then 1 else -1
				p = floor+v(side*(0.43+u*radius*grow),u*(ground+theme.Height),-0.85+0.22*wave)
				roll, w, h = side*0.52,w*0.6,h*1.43
			end
			local opacity = fade*(0.82+0.17*wave)
			draw(frame*p,w,h,roll,white,1-opacity)
			rays[i](frame*(p+up*h*0.16),w*0.84,h*0.43,roll,edge,1-opacity*0.65)
		end
		local core = grow*(1-release)
		local hero = Vector3.zero
		if id == "binary" then
			-- Moons cross in front of and behind the eclipse, then rupture it.
			local d = theme.Diameter*grow*(1-snap)
			place(objects[1],at(0,0,0)*rot(0,spin,0),Vector3.one*d,fade)
			if rim then
				rim(frame*v(-0.48*d,0.16*d,0.27*d),d*1.25,d*1.2,0,edge,1-fade)
			end
			for j = 1,2 do
				local a = spin+(j-1)*math.pi
				local p = rot(0,0,theme.Tilt)*v(math.cos(a),0.43*math.sin(a),math.sin(a))*radius*(1-snap)
				place(objects[1+j],at(p)*rot(0,-spin,0),Vector3.one*theme.Moon*core,fade*(1-snap))
			end
		elseif id == "kiln" then
			hero = up*(-ground*(1-grow)+theme.Height*0.52*grow+release)
			local base = at(hero)*rot(0,0,math.pi/2)
			place(objects[1],base,v(0.54,radius*2,radius*2)*core,fade)
			place(objects[2],base,v(0.18,radius*2.04,radius*2.04)*core,fade)
		elseif id == "victorylap" then
			hero = up*(-ground*(1-grow)+theme.Lift*grow+release)
			for i = 1,c.CupSteps do
				local u = (i-3)/(c.CupSteps-3)
				local d = if i == 1 then 2.1 elseif i == 2 then 0.56 else 1.12+1.89*math.sqrt(u)
				local y = if i == 1 then -1.69 elseif i == 2 then -1.1 else -0.54+u*1.64
				local height = if i == 2 then 1.12 else 0.32
				place(objects[i],at(hero+up*y*core)*rot(0,0,math.pi/2),v(height,d,d)*core,fade)
			end
			place(objects[c.CupSteps+1],at(hero+up*1.53*core),Vector3.one*0.88*core,fade)
		end
		for i, glint in glints do
			local u = (i-1)/count
			local a = tau*u
			local side = if i%2 == 0 then 1 else -1
			local tip = Vector3.zero
			local strength = fade*grow
			if id == "binary" then
				local angle = a+spin*(1+0.21*side)
				local r = radius*(0.57+0.48*u)*(1-snap)+release*theme.Throw
				tip = rot(0,0,theme.Tilt)*v(math.cos(angle)*r,math.sin(angle*3)*0.28,math.sin(angle)*r)
				place(objects[3+i],at(tip),Vector3.one*(0.05+0.12*u)*core,fade)
			elseif id == "victorylap" then
				local f = math.floor((i-1)/2)/(count/2-1)
				local p = hero+v(side*(1.22+f*1.35),-0.51+f*f*1.81,-0.34)*core
				local base = at(p)*rot(0,side*0.27,-side*(1.33-0.94*f))*rot(0,math.pi/2,0)
				local length = (1.21-0.43*f)*core
				place(objects[c.CupSteps+1+i],base*at(0,length/2,0),v(0.18,length,0.41*core),fade)
				tip = base*(up*length)
			else
				local base, length, width = CFrame.identity, 0, 0
				local first = 2*i-1
				if id == "prism" then
					-- The tips spread first, then both wings sweep overhead.
					local f = math.floor((i-1)/2)/(count/2-1)
					local unfold = smooth((t-theme.Rise*f*0.38)/theme.Rise)
					local angle = (0.39+f*1.48)*unfold*(1-release*0.79)
					local p = v(side*(0.15+f*0.62+release*1.28),-0.72+release*2.65-f*0.46,-0.57*f)
					base = at(p)*rot(0,side*(0.56-unfold*0.42+release*0.82),-side*angle)
					length = radius*(1-f*0.45)*unfold*(1-release*0.44)
					width = theme.Width*(1-f*0.26)*unfold
				elseif id == "skipper" then
					local dir = v(math.cos(a),0,math.sin(a))
					local frost = smooth((t-0.13*u)/theme.Rise)
					local p = floor+dir*(radius*0.37+theme.Throw*release)+up*theme.Arc*4*release*(1-release)
					base = at(p)*rot(0,-a,0)*rot(release*math.sin(i)*3,0,-0.14-u*0.44-release*2)
					length = theme.Height*(0.72+0.28*math.cos(i*2.4))*frost*(1-0.62*snap)
					width = theme.Width*frost*(1-0.45*release)
				else
					first += 2
					local angle = a+spin
					base = at(hero)*rot(0,angle,0)*at(radius*(0.86+release),0,0)*rot(0,0,-0.28-release)
					length = theme.Height*(0.81+0.19*side)*core
					width = theme.Width*core
				end
				for j = 0,1 do
					local face = 2*j-1
					local pose = base*at(face*width/4,length/2,0)*rot(0,-face*math.pi/2+0.21*face,0)
					place(objects[first+j],pose,v(width*0.22,length,width*0.5),fade*(if j == 0 then 0.91 else 0.78))
				end
				tip = base*(up*length)
			end
			local shine = c.Glint*(0.86+0.34*math.sin(spin*2+i))
			glint(frame*tip,shine,shine,a+spin,edge,1-strength*0.78)
		end
		local glow = radius*(1.32+pulse)
		halo(frame*hero,glow,glow,0,main,1-fade*0.57)
		flash(frame*hero,c.Flare*(1+pulse),c.Flare*0.45,0,white,1-fade*pulse)
	end
	local now = os.clock()
	table.insert(live,{ started = now, finish = now+theme.Time, step = step, parts = parts })
end


-- Returns true when this skin has its own contact effect (HammerFx then skips its generic sparks).
function SkinFx.contact(pos: Vector3, id: string, ko: boolean, face: BasePart?, victim: Model?): boolean
	local style = S.Styles[id]
	local camera = Workspace.CurrentCamera
	if (id ~= "binary" and not contacts[id]) or not style or not camera then
		return false
	end
	if #live >= (if Performance.low() then F.LowMaxActive else F.MaxActive) then
		return true -- too busy: skip it rather than fall back to a different look
	end
	if id == "tempest" and ko then
		cloudNine(pos, victim, camera)
		return true
	elseif ko and (F.Finisher :: any)[id] then
		finisher(pos, id, camera, victim)
		return true
	end
	local trim, k = trimOf(id, style), F.WorldScale
	if id == "binary" then
		local frame = CFrame.new(pos) * (if face then face.CFrame.Rotation else camera.CFrame.Rotation)
		local duration, update, pieces = binaryContact(frame, style, trim, k, ko)
		local start = os.clock()
		table.insert(live, { started = start, finish = start + duration, step = update, parts = pieces })
		return true
	end
	local origin = Instance.new("Attachment")
	origin.Name = "BR_SkinFxContact"
	origin.Parent = Workspace.Terrain
	origin.WorldPosition = pos
	local b = budget()
	local parts: { Instance } = { origin }
	local c = F.Signature
	local finale = ko and (F :: any)[id].Exclusive == true
	local storm = if id == "tempest" then F.tempest.Burst else nil
	local delay = if not ko then 0 elseif finale then F.Finale.Delay else c.Delay
	local duration = if storm then storm.Duration elseif finale then F.Finale.Time - delay else c.Time
	local mark = signature(id, parts, finale, false)
	local life = delay + duration
	local themed: ((number) -> ())? = nil
	-- Low quality and reduced motion keep the mark without the surrounding debris.
	if not Performance.low() and not ShieldFx.reducedMotion() then
		local sparks = emitter(origin, F.Impact.Spec, style.Seam, trim, TX.Star, k)
		emit(b, sparks, F.Impact.Count)
		local debrisTime, update, extra = contacts[id](origin, style, trim, k, ko, camera, b)
		life, themed = math.max(life, debrisTime, F.Impact.Spec[2]), update
		for _, part in extra or {} do
			table.insert(parts, part)
		end
	end
	-- Lift floor marks off the slam surface. K.O. positions already lie at body height.
	local centre = if ko then pos else pos + Vector3.yAxis*c.Radius*k
	local frame = CFrame.new(centre) * camera.CFrame.Rotation
	local bolt = if storm then lightning(origin, frame, c.Radius*k) else nil
	local sprayAt = delay + (if storm then duration*storm.Spray else 0)
	local charged = id ~= "kiln" and not storm
	local function step(t: number)
		if bolt then
			bolt((t - delay) / duration, ShieldFx.reducedMotion())
		end
		if not charged and t >= sprayAt then
			charged = true
			if not ShieldFx.reducedMotion() then
				discharge(origin, id, style, k, b, camera)
			end
		end
		if themed then
			themed(t)
		end
		mark(frame, c.Radius*k, (t - delay) / duration, ShieldFx.reducedMotion())
	end
	local now = os.clock()
	table.insert(live, { started = now, finish = now + life + F.Linger, step = step, parts = parts })
	return true
end

local function visible(head: BasePart): boolean
	return head:IsDescendantOf(Workspace) and head.LocalTransparencyModifier < 0.99 and head.Transparency < 0.99
end

RunService.RenderStepped:Connect(function()
	local now = os.clock()
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else nil
	local still = ShieldFx.reducedMotion()
	table.clear(orbitFocus)
	if eye then
		local near: { { head: BasePart, distance: number } } = {}
		for head, rig in rigs do
			if rig.orbit and visible(head) then
				local distance = (head.Position - eye).Magnitude
				if distance <= F.IdleDistance then
					table.insert(near, { head = head, distance = distance })
				end
			end
		end
		table.sort(near, function(x, y)
			return x.distance < y.distance
		end)
		for i = 1, math.min(#near, if Performance.low() then F.LowOrbitIdle else F.OrbitIdle) do
			orbitFocus[near[i].head] = true
		end
	end
	for head, rig in rigs do
		if not head.Parent then
			drop(head) -- destroyed
			continue
		end
		-- Nothing shows for a hammer that is detached (the viewmodel unparents itself), hidden for first
		-- person (the viewmodel draws its own), invisible (carried bomb, thrown hammer) or far away.
		local show = eye ~= nil and visible(head)
			and (head.Position - eye).Magnitude <= F.IdleDistance
		if show then
			rig.shown = true
			rig.step(now, true, still)
		elseif rig.shown ~= false then
			-- Hide once, clearing what is already in the air, then leave it alone until it shows again.
			rig.shown = false
			rig.stroke(false)
			rig.step(now, false, still)
			for _, part in rig.parts do
				for _, d in part:GetDescendants() do
					if d:IsA("ParticleEmitter") or d:IsA("Trail") then
						d:Clear()
					end
				end
			end
		end
	end
	for i = #live, 1, -1 do
		local fx = live[i]
		if now >= fx.finish then
			for _, part in fx.parts do
				part:Destroy()
			end
			table.remove(live, i)
		elseif fx.step then
			fx.step(now - fx.started)
		end
	end
end)

return SkinFx
