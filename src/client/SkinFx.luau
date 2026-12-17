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
type Rig = { head: BasePart, parts: { Instance }, step: (number, boolean, boolean) -> (), stroke: (boolean) -> () }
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
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = s.Seam, c.Light.Range * k / F.WorldScale, c.Light.Brightness
	light.Parent = source
	local embers = emitter(source, c.Embers.Spec, s.Seam, trim, TX.Fire, k)
	embers.Orientation, embers.Squash = Enum.ParticleOrientation.VelocityParallel, NumberSequence.new(0.25)
	embers.Rate, embers.Enabled = c.Embers.Rate * rate, true
	local sparks = emitter(source, c.Sparks.Spec, s.Seam, trim, TX.Star, k)
	sparks.Orientation, sparks.Squash = Enum.ParticleOrientation.VelocityParallel, NumberSequence.new(0.75)
	sparks.Rate = c.Sparks.Rate * rate
	return {
		head = head, parts = { source },
		step = function(now, show, still)
			embers.Enabled, light.Enabled = show, show
			light.Brightness = c.Light.Brightness * (if still then 1 else 1 + c.Light.Pulse * math.sin(now * tau * c.Light.Hz))
		end,
		stroke = function(on)
			sparks.Enabled = on
		end,
	}
end

-- Victory Lap: gold stars orbiting in a soft glow; a second wavy gold ribbon and confetti on the swing.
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
	-- The second ribbon runs beside HammerFx's own, offset along the head.
	local depth = head.Size.Z
	local up = c.Ribbon.Offset * k / F.WorldScale
	local a0 = point(head, Vector3.new(0, up, -depth * 0.6))
	local a1 = point(head, Vector3.new(0, up, -depth * 0.6 + c.Ribbon.Width * k / F.WorldScale))
	table.insert(parts, a0)
	table.insert(parts, a1)
	local ribbon = strip(a0, a1, s.Seam, gold, S.TrailLife * c.Ribbon.Life)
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
			ribbon.Enabled = on
			for _, e in shed do
				e.Enabled = on
			end
		end,
	}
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
	rigs[head] = build(head, style, trimOf(id, style), k, if firstPerson then F.ViewRate else 1)
end

function SkinFx.stroke(head: Instance?, on: boolean)
	local rig = if head and head:IsA("BasePart") then rigs[head] else nil
	if rig then
		rig.stroke(on)
	end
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
		b.LightInfluence, b.LightEmission, b.Brightness = 0, 1, F.Brightness
		b.Color, b.FaceCamera = ColorSequence.new(colour), true
		b.Parent = a
		lines[i] = b
	end
	return function(u: number)
		local r = radius * (1 - (1 - u) ^ 2)
		for i, a in nodes do
			local angle = tau * i / steps
			a.Position = Vector3.new(math.cos(angle), 0, math.sin(angle)) * r
			lines[i].Transparency = NumberSequence.new(u)
		end
	end
end

local function kilnContact(origin: Attachment, s: Style, trim: Color3, k: number, b: Budget): (number, ((number) -> ())?)
	local c = F.kiln
	local burst = emitter(origin, c.Hit.Spec, s.Seam, trim, TX.Fire, k)
	burst.Orientation, burst.Squash = Enum.ParticleOrientation.VelocityParallel, NumberSequence.new(0.75)
	emit(b, burst, c.Hit.Count)
	local open = ring(origin, s.Seam, c.Ring.Steps, c.Ring.Radius * k, c.Ring.Width)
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
			for _, child in origin:GetChildren() do
				if child:IsA("Attachment") then
					child:Destroy()
				end
			end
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
		a.WorldCFrame = CFrame.lookAt(a.WorldPosition, a.WorldPosition + dir) * CFrame.Angles(-math.pi / 2, 0, 0)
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
	return c.Cannon.Spec[2], function(t: number)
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

-- Returns true when this skin has its own contact effect (HammerFx then skips its generic sparks).
function SkinFx.contact(pos: Vector3, id: string, ko: boolean): boolean
	local style = S.Styles[id]
	local camera = Workspace.CurrentCamera
	if not builders[id] or not style or not camera then
		return false
	end
	if #live >= (if Performance.low() then F.LowMaxActive else F.MaxActive) then
		return true -- too busy: skip it rather than fall back to a different look
	end
	local origin = Instance.new("Attachment")
	origin.Name = "BR_SkinFxContact"
	origin.Parent = Workspace.Terrain
	origin.WorldPosition = pos
	local trim, k = trimOf(id, style), F.WorldScale
	local b = budget()
	local life, step
	if id == "kiln" then
		life, step = kilnContact(origin, style, trim, k, b)
	else
		life, step = victoryContact(origin, style, trim, k, ko, camera, b)
	end
	local now = os.clock()
	local hold = if ko and id == "victorylap" then math.max(life, F.victorylap.Streamers.Time) else life
	table.insert(live, { started = now, finish = now + hold + F.Linger, step = step, parts = { origin } })
	return true
end

RunService.RenderStepped:Connect(function()
	local now = os.clock()
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else nil
	local still = ShieldFx.reducedMotion()
	for head, rig in rigs do
		if not head.Parent then
			drop(head) -- destroyed
		elseif head:IsDescendantOf(Workspace) then
			-- A world hammer hidden for first person (the viewmodel draws its own) shows nothing.
			local show = eye ~= nil and head.LocalTransparencyModifier < 0.99
				and (head.Position - eye).Magnitude <= F.IdleDistance
			if not show then
				rig.stroke(false)
			end
			rig.step(now, show, still)
		end -- else detached for now (the viewmodel unparents itself): left as it is until it returns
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
