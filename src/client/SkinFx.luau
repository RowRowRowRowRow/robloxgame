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
		cloud.Color = ColorSequence.new(Config.Palette.Periwinkle, Config.Palette.WarmWhite)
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
	local mist = emitter(source, c.Mist.Spec, s.Seam, s.Seam, TX.Smoke, k)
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

-- Draw in the camera plane so the outline stays legible even with the shaft edge-on.
-- Nested attachments and beams are owned by the source, including during a skin swap.
local function crest(source: Attachment, id: string, colour: Color3, width: number)
	local path: { Vector3 } = {}
	local v = Vector3.new
	if id == "kiln" then
		path = { v(-0.8,-0.5,0), v(-1,0.55,0), v(-0.45,0,0), v(0,0.96,0),
			v(0.45,0,0), v(1,0.55,0), v(0.8,-0.5,0) }
	elseif id == "tempest" then
		path = { v(0.48,1,0), v(-0.6,-0.12,0), v(0,-0.12,0), v(-0.48,-1,0), v(0.6,0.12,0), v(0,0.12,0) }
	else
		-- Five-point trophy star or six-point ice crystal.
		local tips = if id == "skipper" then 6 else 5
		for i = 0, tips * 2 - 1 do
			local angle = math.pi * i / tips
			path[i + 1] = v(math.sin(angle), math.cos(angle), 0) * (if i % 2 == 0 then 1 else F.Crest.Inner)
		end
	end
	local nodes: { Attachment } = {}
	local lines: { Beam } = {}
	for i in path do
		nodes[i] = point(source, Vector3.zero)
	end
	for i, node in nodes do
		local line = Instance.new("Beam")
		line.Attachment0, line.Attachment1 = node, nodes[i % #nodes + 1]
		line.FaceCamera, line.Enabled = true, false
		line.LightInfluence, line.LightEmission = 0, 0
		line.Color = ColorSequence.new(colour, if id == "skipper" then Config.Palette.Orchid else Config.Palette.WarmWhite)
		line.Width0, line.Width1 = width, width
		line.Parent = node
		lines[i] = line
	end
	return function(frame: CFrame, size: number, fade: number)
		local alpha = NumberSequence.new(fade)
		for i, node in nodes do
			node.Position = frame * (path[i] * size)
			lines[i].Enabled = fade < 1
			lines[i].Transparency = alpha
		end
	end
end

-- Draw in the contact plane. A dark enamel edge keeps the fine strokes visible against
-- both the white K.O. bloom and the bright boards. Reuse the same pieces throughout.
local function signature(id: string, parts: { Instance }, finale: boolean)
	local c = F.Signature
	local style = S.Styles[id]
	local ink = (F :: any)[id].Accent
	local rise = if finale then F.Finale.Rise / (F.Finale.Time - F.Finale.Delay) else c.Open
	local fadeAt = if finale then (F.Finale.Fade - F.Finale.Delay) / (F.Finale.Time - F.Finale.Delay) else c.Fade
	local enamel = style.Head:Lerp(Config.Palette.Gunmetal, c.Shade)
	local trim = trimOf(id, style)
	local lines: { Part } = {}
	local low = Performance.low()
	local frame = CFrame.identity
	local radius, fade, used = 0, 0, 0
	local function paint(pose: CFrame, length: number, thickness: number, colour: Color3)
		used += 1
		local p = lines[used]
		if not p then
			p = block("BR_Signature_" .. id, Vector3.one, colour)
			table.insert(parts, p)
			lines[used] = p
		end
		p.Size = Vector3.new(length, thickness, thickness)
		p.CFrame = pose
		p.Color = colour
		p.Transparency = fade
	end
	local function line(x: number, y: number, a: number, b: number, colour: Color3)
		local dx, dy = a - x, b - y
		local length = math.sqrt(dx * dx + dy * dy) * radius
		local width = c.Width * radius
		local edge = c.Edge * radius
		local pose = frame * CFrame.new((x+a)*radius/2, (y+b)*radius/2, 0)
			* CFrame.Angles(0, 0, math.atan2(dy, dx))
		if not low then
			paint(pose, length + edge, width + edge, enamel)
		end
		paint(pose * CFrame.new(0, 0, edge), length, width, colour)
	end
	return function(at: CFrame, size: number, age: number, still: boolean)
		if age < 0 or age >= 1 then
			if used == 0 then
				return
			end
			used = 0
			for _, part in lines do
				part.Transparency = 1
			end
			return
		end
		local u = if still then rise else age
		local open = 1 - (1 - math.min(1, u / rise))^2
		local split = math.max(0, (u - c.Break) / (1 - c.Break))
		local gap = split * c.Travel
		frame, used = at, 0
		radius = size * (0.6 + 0.4 * open)
		fade = math.max(0, (age - fadeAt) / (1 - fadeAt))
		if id == "kiln" then
			-- A three-toothed crown stamps shut, shedding its outer teeth as embers.
			line(-0.65, -0.52, 0.65, -0.52, ink)
			for _, side in { -1, 1 } do
				local x = side * (0.84 + gap)
				line(side*0.61, -0.46, x, 0.55*open+gap, trim)
				line(x, 0.55*open+gap, side*0.34, 0, ink)
				line(side*0.34, 0, 0, 0.92*open, style.Seam)
			end
		elseif id == "prism" then
			-- Two folded paper wings open at a common keel and peel away.
			for _, side in { -1, 1 } do
				local root = side * gap
				local tip = side * (0.28 + 0.87*open + gap)
				local fold = side * (0.45 + gap)
				local lift = 0.83 - 0.28*open + gap
				local colour = if side < 0 then trim else style.Seam
				line(root, 0, tip, lift, colour)
				line(tip, lift, fold, -0.37, ink)
				line(fold, -0.37, root, 0, colour)
				line(root, 0, root + side*0.15, -0.68, style.Tail)
			end
		elseif id == "tempest" then
			-- The charge drops through a broken Z and forks out at the bend.
			line(0.4, 1.1 + gap, -0.32, 0, ink)
			line(-0.32, 0, 0.32, 0, style.Tail)
			line(0.32, 0, -0.4, -1.1*open - gap, ink)
			for _, side in { -1, 1 } do
				local x = side * (0.56 + gap)
				line(x, -0.18, x + side*0.21, 0.21, trim)
				line(x + side*0.21, 0.21, x + side*0.55*open, 0.11, style.Seam)
			end
		elseif id == "victorylap" then
			-- A gold medal with two ribbon tails spins face-on.
			frame *= CFrame.Angles(0, 0, (1-open)*math.pi/2)
			for i = 0, 9 do
				local a, b = tau*i/10, tau*(i+1)/10
				local r = if i%2 == 0 then 0.87 else 0.4
				local t = 1.27-r
				line(math.sin(a)*r, math.cos(a)*r, math.sin(b)*t, math.cos(b)*t, if i%2 == 0 then ink else trim)
			end
			for _, side in { -1, 1 } do
				line(side*0.52, -0.24, side*(0.98+gap), -0.86*open, style.Seam)
			end
		else
			-- Six separate ice blades skate apart after the star locks together.
			for i = 1, 6 do
				local a = i*tau/6 + (1-open)*math.pi/3
				local x, y = math.cos(a), math.sin(a)
				local r = 0.61 + gap
				line(x*gap, y*gap, x*(1+gap), y*(1+gap), if i%2 == 0 then ink else style.Seam)
				line(x*r, y*r, x*(r+0.17)-y*0.26, y*(r+0.17)+x*0.26, trim)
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
	main.Transparency = NumberSequence.new(c.TailAlpha, 1)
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
	local echo = signature(id, rig.parts, false)
	local stroke, step = rig.stroke, rig.step
	local function position(u: number)
		local t = if view then u^c.ViewPower else u
		local base = Vector3.new(0, if view then -c.ViewDrop*(1-t) else 0, head.Size.Z*c.Face)
		local spread = 1
		if id == "prism" then
			spread = 1 - 2*t
		elseif id == "tempest" then
			spread = 0.6 + 0.38*math.sin(t*tau*2)
		elseif id == "kiln" then
			spread = 0.4 + t*0.6
		elseif id == "victorylap" then
			spread = math.cos(t*tau)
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
			local travel = if still then 1 else math.min(age/c.Open, 1)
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
	local draw = if c.CrestSize and not view and not Performance.low() then crest(source, id, c.Accent, F.Crest.Width * k) else nil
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
		local camera = Workspace.CurrentCamera
		if draw then
			local rotation = if camera then head.CFrame:ToObjectSpace(camera.CFrame).Rotation else CFrame.identity
			draw(CFrame.new(0, F.Crest.Height * k, 0) * rotation, c.CrestSize * k * (1 + pulse * F.Crest.Pulse), if show and not Performance.low() then 0 else 1)
		end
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

-- A flat ring of beams that opens out and fades.
local function ring(origin: Attachment, colour: Color3, steps: number, radius: number, width: number): (number) -> ()
	local nodes: { Attachment } = {}
	local lines: { Beam } = {}
	for i = 1, steps do
		nodes[i] = point(origin, Vector3.zero)
	end
	for i, a in nodes do
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = a, nodes[i % steps + 1]
		b.Width0, b.Width1 = width, width
		b.LightInfluence, b.LightEmission, b.Brightness = 0, 0, 1
		b.Color, b.FaceCamera = ColorSequence.new(colour), true
		b.Parent = a
		lines[i] = b
	end
	return function(u: number)
		local r = radius * (1 - (1 - u) ^ 3)
		local alpha = NumberSequence.new(u ^ 2)
		for i, a in nodes do
			local angle = tau * i / steps
			a.Position = Vector3.new(math.cos(angle), 0, math.sin(angle)) * r
			lines[i].Transparency = alpha
		end
	end
end

local function kilnContact(origin: Attachment, s: Style, trim: Color3, k: number, b: Budget): (number, ((number) -> ())?)
	local c = F.kiln
	local burst = emitter(origin, c.Hit.Spec, s.Seam, trim, TX.Fire, k)
	burst.Orientation, burst.Squash = Enum.ParticleOrientation.VelocityParallel, NumberSequence.new(0.75)
	emit(b, burst, c.Hit.Count)
	local open = ring(origin, Config.Palette.CoreGold, c.Ring.Steps, c.Ring.Radius * k, c.Ring.Width)
	open(0)
	local done = false
	return c.Hit.Spec[2], function(t: number)
		if done then
			return
		end
		local u = math.min(t / c.Ring.Time, 1)
		open(u)
		if u >= 1 then
			done = true -- fully faded: stop moving the beams
		end
	end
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

-- Sky Fold: paper triangles slide out along the floor while their tips fold down; a scatter of paper.
local function prismContact(origin: Attachment, s: Style, trim: Color3, k: number, _ko: boolean, _camera: Camera, b: Budget)
	local c = F.prism
	local fo = c.Folds
	local colours = { s.Seam, s.Tail, trim }
	emit(b, paper(origin, c.Scatter.Spec, s.Tail, k), c.Scatter.Count)
	local folds: { { Attachment } } = {}
	local lines: { Beam } = {}
	for i = 1, fo.Count do
		local corners = { point(origin, Vector3.zero), point(origin, Vector3.zero), point(origin, Vector3.zero) }
		folds[i] = corners
		for j, a in corners do
			local line = Instance.new("Beam")
			line.Attachment0, line.Attachment1 = a, corners[j % 3 + 1]
			line.Width0, line.Width1 = fo.Edge, fo.Edge
			line.LightInfluence, line.LightEmission, line.Brightness = 0, 0.5, 1.75
			line.Color, line.FaceCamera = ColorSequence.new(colours[(i + j) % 3 + 1]), true
			line.Parent = a
			table.insert(lines, line)
		end
	end
	local done = false
	return math.max(fo.Time, c.Scatter.Spec[2]), function(t: number)
		if done then
			return
		end
		local u = math.min(t / fo.Time, 1)
		for i, corners in folds do
			local angle = tau * i / #folds
			local radial = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local tangent = radial:Cross(Vector3.yAxis) * fo.Width * k
			local hinge = radial * (fo.Start + (1 - (1 - u)^2) * fo.Travel) * k
			local tilt = tau / 4 * u ^ (1 + i % 2)
			corners[1].Position, corners[2].Position = hinge - tangent, hinge + tangent
			corners[3].Position = hinge + (Vector3.yAxis * math.cos(tilt) + radial * math.sin(tilt)) * fo.Tip * k
		end
		local alpha = NumberSequence.new(u ^ 2)
		for _, line in lines do
			line.Transparency = alpha
		end
		if u >= 1 then
			done = true
			for _, line in lines do
				line.Enabled = false
			end
		end
	end
end

-- Cloud Nine: a cloud puff and a forked lightning crack that blinks once.
local function tempestContact(origin: Attachment, s: Style, _trim: Color3, k: number, _ko: boolean, camera: Camera, b: Budget)
	local c = F.tempest
	local puff = emitter(origin, c.Puff.Spec, s.Seam, s.Seam, TX.Smoke, k)
	puff.Transparency = NumberSequence.new(c.Puff.Alpha, 1)
	emit(b, puff, c.Puff.Count)
	local right, depth = camera.CFrame.RightVector, -camera.CFrame.LookVector
	local bolts: { Beam } = {}
	for _, side in { -1, 1 } do
		local last = point(origin, Vector3.zero)
		for i, offset in c.Bolt.Path do
			local nextPoint = point(origin, (right * offset.X * side + Vector3.yAxis * offset.Y + depth * offset.Z * side) * k * c.Bolt.Scale)
			local line = Instance.new("Beam")
			line.Attachment0, line.Attachment1 = last, nextPoint
			line.Width0, line.Width1 = c.Bolt.Width, c.Bolt.Width * (1 - i / #c.Bolt.Path)
			line.LightInfluence, line.LightEmission, line.Brightness = 0, 0, 1
			line.Color, line.FaceCamera = ColorSequence.new(c.Accent, Config.Palette.WarmWhite), true
			line.Parent = last
			table.insert(bolts, line)
			last = nextPoint
		end
	end
	return math.max(c.Puff.Spec[2], c.Bolt.Time), function(t: number)
		local u = t / c.Bolt.Time
		local on = u < 1 and (u < c.Bolt.Gap[1] or u > c.Bolt.Gap[2])
		if bolts[1].Enabled ~= on then
			for _, line in bolts do
				line.Enabled = on
			end
		end
	end
end

-- Rink Captain: ice shards burst out with pink and teal confetti. A K.O. widens the burst and adds a ring
-- of ice that shatters, confetti cannons and a crowd wave of confetti across the back.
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
		ice[i].CFrame = CFrame.new(base)
	end
	local rim: { Beam } = {}
	if ko then
		for i = 1, c.Rim.Segments do
			local line = Instance.new("Beam")
			line.Attachment0, line.Attachment1 = point(origin, Vector3.zero), point(origin, Vector3.zero)
			line.Width0, line.Width1 = c.Rim.Width, c.Rim.Width
			line.LightInfluence, line.LightEmission, line.Brightness = 0, 1, F.Brightness
			line.Color, line.FaceCamera = ColorSequence.new(if i % 2 == 0 then s.Seam else s.Head), true
			line.Parent = line.Attachment0
			rim[i] = line
		end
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
		then math.max(c.Cannon.Spec[2], c.Rim.Time, w.Start + w.Fans * w.Delay + w.Salute[2])
		else math.max(c.Shards.Flight, c.Puff.Spec[2])
	local spread = (if ko then c.Rim.Radius else c.Shards.Spread) * k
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
		if #rim > 0 and t < c.Rim.Time then
			local radius = c.Rim.Radius * k * (1 - (1 - t / c.Rim.Time) ^ 2)
			local split = math.max(0, (t - c.Rim.Shatter) / (c.Rim.Time - c.Rim.Shatter))
			local alpha = NumberSequence.new(split)
			for i, line in rim do
				local angle = tau * i / #rim
				local arc = tau / #rim * (1 - split * 0.68)
				local a0, a1 = line.Attachment0 :: Attachment, line.Attachment1 :: Attachment
				a0.Position = Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius
				a1.Position = Vector3.new(math.cos(angle + arc), 0, math.sin(angle + arc)) * radius + Vector3.yAxis * split * (2 + i % 2) * k
				line.Width1 = c.Rim.Width * (1 - split)
				line.Transparency = alpha
			end
		elseif #rim > 0 and rim[1].Enabled then
			for _, line in rim do
				line.Enabled = false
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

-- Returns true when this skin has its own contact effect (HammerFx then skips its generic sparks).
function SkinFx.contact(pos: Vector3, id: string, ko: boolean, face: BasePart?): boolean
	local style = S.Styles[id]
	local camera = Workspace.CurrentCamera
	if (id ~= "binary" and not contacts[id]) or not style or not camera then
		return false
	end
	if #live >= (if Performance.low() then F.LowMaxActive else F.MaxActive) then
		return true -- too busy: skip it rather than fall back to a different look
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
	local delay = if finale then F.Finale.Delay elseif ko then c.Delay else 0
	local duration = if finale then F.Finale.Time - delay else c.Time
	local mark = signature(id, parts, finale)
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
	local function step(t: number)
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
