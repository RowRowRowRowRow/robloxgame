--!strict
-- Paste the entire chunk into execute_luau on the playtest client.
local T = {
	kilnTime = 10, victoryTime = 14, idle = 2.5, windup = 0.32, swing = 0.31, hold = 0.13, recovery = 0.74,
	kilnInterval = 2.55, victoryInterval = 2.85, ready = -32, arc = 120,
	altitude = 200, height = 7, grip = 1.5, pivotHeight = 3.4,
	floor = Vector3.new(100, 0.5, 40), aim = 5.6, elevation = 9, fov = 32, halfWidth = 9.6, halfHeight = 7.4,
	labelHeight = 9.6, padRadius = 2.05, targetWidth = 2.9, fill = 2.4, fillRange = 17,
	trailLife = 0.19, hotWidth = 1.45, ribbonWidth = 0.52, ribbonOffset = 0.44,
	pulseHz = 0.85, glowRange = 5, glow = 3.2, idleRate = 26, shedRate = 40, brightness = 3.5,
	orbitCount = 6, orbitRadius = 1.85, orbitPeriod = 4, sweepPeriod = 2.6,
	ringSteps = 32, ringRadius = 3.1, flash = 0.42, embers = 48, stars = 19, puffPerColour = 10,
	conePerColour = 14, coneTilt = 19, firework = 32, fireworkRadius = 2.95, fireworkDelay = 0.23,
	streamers = 8, streamerTime = 1.85, streamerWidth = 0.19, streamerLife = 0.46, streamerSpan = 4.6,
	square = "rbxasset://textures/particles/SquareParticle.png",
	star = "rbxasset://textures/particles/sparkles_main.dds",
	fire = "rbxasset://textures/particles/fire_main.dds",
	smoke = "rbxasset://textures/particles/smoke_main.dds",
	-- Size, lifetime, speed, spread angle, vertical acceleration.
	ash = {0.42, 1.15, 1.55, 65, 0.35},
	sparks = {0.58, 0.47, 3.8, 120, -8},
	flecks = {0.24, 0.6, 3, 150, -9},
	burst = {0.65, 0.96, 10, 115, -21},
	pop = {1.38, 0.77, 8, 145, -13},
	paper = {0.26, 1.05, 7, 100, -15},
	cannon = {0.29, 1.65, 12.5, 24, -15},
	glint = {1.05, 0.48, 0, 0, 0},
	aura = {4.2, 0.75, 0, 0, 0},
	flare = {1.14, 0.92, 1.7, 10, -4},
}
local Run = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local V, Y = Vector3.new, Vector3.yAxis
local tau = 2 * math.pi
local duration = T.kilnTime + T.victoryTime
local stage = Instance.new("Folder")
stage.Name = "SkinFxShowcase"

local function part(name: string, position: Vector3, size: Vector3, colour: Color3, neon: boolean?): Part
	local p = Instance.new("Part")
	p.Name, p.Position, p.Size, p.Color = name, position, size, colour
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Material = if neon then Enum.Material.Neon else Enum.Material.Metal
	p.Parent = stage
	return p
end

local function disc(pos: Vector3, radius: number, thickness: number, colour: Color3, neon: boolean): Part
	local p = part("Disc", pos, V(thickness, radius * 2, radius * 2), colour, neon)
	p.Shape = Enum.PartType.Cylinder
	p.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, tau / 4)
	return p
end

local function point(parent: BasePart, offset: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Position, a.Parent = offset, parent
	return a
end

local function beam(a: Attachment, b: Attachment, colour: Color3, width: number): Beam
	local line = Instance.new("Beam")
	line.Attachment0, line.Attachment1 = a, b
	line.Width0, line.Width1 = width, width
	line.LightInfluence, line.LightEmission, line.Brightness = 0, 1, T.brightness
	line.Color, line.FaceCamera, line.Parent = ColorSequence.new(colour), true, a
	return line
end

local function particles(a: Attachment, spec: {number}, colour: Color3, texture: string): ParticleEmitter
	local size, life, speed, spread, gravity = spec[1], spec[2], spec[3], spec[4], spec[5]
	local e = Instance.new("ParticleEmitter")
	e.Enabled, e.Rate, e.Texture = false, 0, texture
	e.Color, e.Size = ColorSequence.new(colour), NumberSequence.new(size, size * 0.3)
	e.LightInfluence, e.LightEmission, e.Brightness = 0, 1, T.brightness
	e.Lifetime, e.Speed = NumberRange.new(life * 0.74, life), NumberRange.new(speed * 0.65, speed)
	e.SpreadAngle, e.Acceleration = Vector2.new(spread, spread), Y * gravity
	e.Transparency = NumberSequence.new(0, 1)
	e.Parent = a
	return e
end

local function paper(a: Attachment, spec: {number}, colour: Color3): ParticleEmitter
	local e = particles(a, spec, colour, T.square)
	e.Rotation, e.RotSpeed = NumberRange.new(-180, 180), NumberRange.new(-480, 480)
	e.LightEmission, e.Brightness = 0, 1.35
	e.Size = NumberSequence.new(spec[1])
	local key = NumberSequenceKeypoint.new
	e.Transparency = NumberSequence.new({key(0, 0), key(0.72, 0), key(1, 1)})
	return e
end

type Style = {Head: Color3, Seam: Color3, Tail: Color3}
local function ribbon(head: BasePart, offset: number, width: number, gold: boolean, start: Color3, finish: Color3): Trail
	local tr = Instance.new("Trail")
	tr.Attachment0 = point(head, Y * (offset - width / 2))
	tr.Attachment1 = point(head, Y * (offset + width / 2))
	tr.Enabled, tr.FaceCamera, tr.Lifetime = false, true, T.trailLife
	tr.LightInfluence, tr.LightEmission, tr.Brightness = 0, 1, T.brightness
	tr.Color, tr.Transparency = ColorSequence.new(start, finish), NumberSequence.new(0.05, 1)
	local key = NumberSequenceKeypoint.new
	tr.WidthScale = if gold then NumberSequence.new({
		key(0, 1), key(0.25, 0.62), key(0.5, 1), key(0.75, 0.55), key(1, 0),
	}) else NumberSequence.new(1, 0)
	tr.Parent = head
	return tr
end

-- Reuse the same emitters and beams on every impact.
local function forge(head: BasePart, pad: Part, top: Vector3, s: Style, trim: Color3)
	local source = point(head, V(0, 0, -head.Size.Z / 2))
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Parent = s.Seam, T.glowRange, source
	local ash = particles(source, T.ash, s.Seam, T.fire)
	ash.Rate, ash.Enabled = T.idleRate, true
	local stream = particles(source, T.sparks, s.Tail, T.star)
	stream.Rate = T.shedRate
	local trail = ribbon(head, 0, T.hotWidth, false, s.Seam, s.Tail)
	local burst = particles(point(pad, top), T.burst, s.Seam, T.fire)
	for _, e in {ash, stream, burst} do
		e.Color = ColorSequence.new(s.Seam, trim)
		e.Orientation = Enum.ParticleOrientation.VelocityParallel
		e.Squash = NumberSequence.new(if e == ash then 0.25 else 0.75)
	end
	local nodes: {Attachment} = {}
	local lines: {Beam} = {}
	for i = 1, T.ringSteps do
		nodes[i] = point(pad, top)
	end
	for i, a in nodes do
		lines[i] = beam(a, nodes[i % #nodes + 1], s.Seam, 0.16)
		lines[i].Enabled = false
	end
	return function(t: number, swinging: boolean, impact: boolean, _ko: boolean, age: number)
		light.Brightness = T.glow * (1 + 0.45 * math.sin(t * tau * T.pulseHz))
		stream.Enabled, trail.Enabled = swinging, swinging
		if impact then
			burst:Emit(T.embers)
		end
		if age < T.flash then
			local u = age / T.flash
			for i, a in nodes do
				local angle = tau * i / #nodes
				a.Position = top + V(math.cos(angle), 0, math.sin(angle)) * T.ringRadius * (1 - (1 - u)^2)
				lines[i].Transparency = NumberSequence.new(u)
				lines[i].Enabled = true
			end
		elseif lines[1].Enabled then
			for _, line in lines do
				line.Enabled = false
			end
		end
	end
end

local function celebration(head: BasePart, pad: Part, top: Vector3, s: Style, gold: Color3)
	local orbits: {Attachment} = {}
	for i = 1, T.orbitCount do
		local a = point(head, Vector3.zero)
		local star = particles(a, T.glint, gold, T.star)
		star.LockedToPart, star.Enabled, star.Rate = true, true, 5
		orbits[i] = a
	end
	local left, right = point(head, Vector3.zero), point(head, Vector3.zero)
	local sweep = beam(left, right, s.Tail, 0.065)
	local upper = ribbon(head, T.ribbonOffset, T.ribbonWidth, true, gold, s.Tail)
	local lower = ribbon(head, -T.ribbonOffset, T.ribbonWidth, true, s.Seam, gold)
	local source = point(head, Vector3.zero)
	local origin = point(pad, top)
	local aura = particles(source, T.aura, gold, T.smoke)
	aura.Transparency = NumberSequence.new(0.83, 1)
	aura.LockedToPart, aura.Enabled, aura.Rate = true, true, 7
	local pop = particles(origin, T.pop, s.Tail, T.star)
	local shed: {ParticleEmitter} = {}
	local puff: {ParticleEmitter} = {}
	local cones: {ParticleEmitter} = {}
	local colours = {gold, s.Tail, s.Head}
	for i, colour in colours do
		shed[i] = paper(source, T.flecks, colour)
		shed[i].Rate = T.shedRate / #colours
		puff[i] = paper(origin, T.paper, colour)
	end
	for _, side in {-1, 1} do
		local nozzle = point(pad, top + V(side * 0.5, 0, 0))
		nozzle.Orientation = V(0, 0, -side * T.coneTilt)
		for _, colour in colours do
			table.insert(cones, paper(nozzle, T.cannon, colour))
		end
	end
	local fireworks: {ParticleEmitter} = {}
	for i = 1, T.firework do
		local angle = tau * i / T.firework
		local direction = V(math.cos(angle), math.sin(angle), 0)
		local a = point(pad, top + Y * T.fireworkRadius + direction * T.fireworkRadius)
		a.Orientation = V(0, 0, math.deg(angle) - 90)
		fireworks[i] = particles(a, T.flare, if i % 2 == 0 then gold else s.Tail, T.star)
	end
	-- Each moving pair draws a strip of paper along its own flight path.
	local strips: {Trail} = {}
	for i = 1, T.streamers do
		local colour = if i % 2 == 0 then gold else s.Tail
		local strip = ribbon(pad, 0, T.streamerWidth, true, colour, gold)
		strip.Lifetime, strip.LightEmission, strip.Brightness = T.streamerLife, 0.25, 1.6
		strip.WidthScale = NumberSequence.new(1, 0.65)
		strip.Transparency = NumberSequence.new(0, 0.36)
		strips[i] = strip
	end
	local fireworkPending = false
	return function(t: number, swinging: boolean, impact: boolean, ko: boolean, age: number)
		for i, a in orbits do
			local angle = tau * (i / #orbits + t / T.orbitPeriod)
			a.Position = V(math.cos(angle), 0.42 * math.sin(2 * angle), math.sin(angle)) * T.orbitRadius
		end
		local phase = (t / T.sweepPeriod) % 1
		local centre = V(0.55, 0, (phase - 0.5) * 3)
		local diagonal = V(0, 0.62, 0.22)
		left.Position, right.Position = centre - diagonal, centre + diagonal
		sweep.Transparency = NumberSequence.new(math.abs(2 * phase - 1))
		upper.Enabled, lower.Enabled = swinging, swinging
		for _, e in shed do
			e.Enabled = swinging
		end
		if impact then
			if ko then
				for _, e in cones do
					e:Emit(T.conePerColour)
				end
				fireworkPending = true
			else
				pop:Emit(T.stars)
				for _, e in puff do
					e:Emit(T.puffPerColour)
				end
			end
		end
		if fireworkPending and age >= T.fireworkDelay then
			fireworkPending = false
			for _, e in fireworks do
				e:Emit(1)
			end
		end
		for i, strip in strips do
			local flying = ko and age < T.streamerTime
			if flying then
				local u = age / T.streamerTime
				local lane = (i - 1) / (T.streamers - 1) * 2 - 1
				local wave = tau * (u * 2.5 + i / T.streamers)
				local x = lane * T.streamerSpan * (1 - (1 - u)^2) + u * 0.43 * math.sin(wave)
				local y = (18 + i % 3 * 2) * u * (1 - u) - u
				local tip = top + V(x, y, 0.52 * math.cos(wave))
				local edge = V(1, 0.35 * math.cos(wave), 0) * T.streamerWidth / 2
				local a, b = strip.Attachment0 :: Attachment, strip.Attachment1 :: Attachment
				a.Position, b.Position = tip - edge, tip + edge
			end
			strip.Enabled = flying
		end
	end
end

local hidden: {[ScreenGui]: RBXScriptConnection} = {}
local playerGui = game:GetService("Players").LocalPlayer:FindFirstChildOfClass("PlayerGui")
local function hideHud()
	if playerGui then
		for _, gui in playerGui:GetDescendants() do
			if gui:IsA("ScreenGui") and gui.Enabled and not hidden[gui] then
				gui.Enabled = false
				-- Some HUD code re-enables its gui every frame; switch it straight back off.
				hidden[gui] = gui:GetPropertyChangedSignal("Enabled"):Connect(function()
					if gui.Enabled then
						gui.Enabled = false
					end
				end)
			end
		end
	end
end

local function run(camera: Camera)
	local shared = Storage:WaitForChild("Shared", 5)
	assert(shared, "Missing ReplicatedStorage.Shared")
	local config = require(shared.Config)
	local hammer = require(shared.HammerModel)
	local palette = config.Palette
	local skins = config.HammerSkins
	local styles: {[string]: Style} = skins.Styles
	local spawnPad = workspace:FindFirstChild("LobbySpawn", true)
	local base = if spawnPad and spawnPad:IsA("BasePart") then spawnPad.Position else Vector3.zero
	local centre = base + Y * T.altitude
	local dark = palette.Gunmetal:Lerp(Color3.new(), 0.56)
	local assets = Storage:FindFirstChild("ArtAssets")
	local template = assets and assets:FindFirstChild("Hammer_kiln")

	local function station(id: string)
		local s, entry = styles[id], skins.Catalogue[id]
		local trim = entry.trim
		local kiln = id == "kiln"
		stage:ClearAllChildren()
		part("Deck", centre - Y * T.floor.Y / 2, T.floor, dark)
		part("Backdrop", centre + V(0, 8, -7), V(T.floor.X, 20, 0.4), palette.Gunmetal)
		part("Rim", centre + V(0, 0.15, -6.7), V(T.floor.X, 0.045, 0.08), trim, true)
		local fill = Instance.new("PointLight")
		local rig = part("Fill", centre + V(0, 7, 6), Vector3.one, trim)
		rig.Transparency = 1
		fill.Color, fill.Range, fill.Brightness, fill.Parent = palette.WarmWhite, T.fillRange, T.fill, rig
		local glows: {BasePart} = {}
		local model: Model
		if kiln and template and template:IsA("Model") then
			model = template:Clone()
		else
			model = hammer.build(T.height, 1, trim).model
		end
		model.Parent = stage
		-- Imported mesh axes can differ from the normalized model pivot.
		model:PivotTo(CFrame.identity)
		local face = Vector3.zero
		local low, high, front = math.huge, -math.huge, math.huge
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
				hammer.paint(p, s)
				if p.Material == Enum.Material.Neon or p:GetAttribute("BR_Team") or p.Name:lower():find("glow", 1, true) then
					p.Color = if kiln then s.Seam else trim
					table.insert(glows, p)
				end
				local cf, half = p.CFrame, p.Size / 2
				local function extent(axis: Vector3): number
					return math.abs(axis:Dot(cf.RightVector)) * half.X
						+ math.abs(axis:Dot(cf.UpVector)) * half.Y
						+ math.abs(axis:Dot(cf.LookVector)) * half.Z
				end
				local dy = extent(Y)
				low, high = math.min(low, p.Position.Y - dy), math.max(high, p.Position.Y + dy)
				local z = p.Position.Z - extent(Vector3.zAxis)
				if z < front then
					front, face = z, V(p.Position.X, p.Position.Y, z)
				end
			end
		end
		local head = model:FindFirstChild("Head", true)
		assert(head and head:IsA("BasePart"), "Missing hammer head")
		local scale = T.height / (high - low)
		model:ScaleTo(model:GetScale() * scale)
		face *= scale
		local mid = centre
		local foot = mid - V((face.Y + T.grip) / 2, 0, 0)
		-- Give trails the normalized shaft axes even when an imported mesh uses rotated local axes.
		local anchor = part("FxOrigin", head.Position, V(0.1, 0.1, math.max(0.1, head.Position.Z - face.Z) * 2), trim)
		anchor.Transparency, anchor.Parent = 1, model
		local pivot = CFrame.new(foot + Y * T.pivotHeight) * CFrame.Angles(0, -tau / 4, 0)
		local function pose(angle: number)
			model:PivotTo(pivot * CFrame.Angles(math.rad(angle), 0, 0) * CFrame.new(0, T.grip, 0))
		end
		-- At -90 degrees the striking face (-Z) points directly down.
		pose(-90)
		local contact = model:GetPivot():PointToWorldSpace(face)
		local height = contact.Y - centre.Y
		assert(height > 0, "Hammer face below deck")
		local pad = part("Target", contact - Y * height / 2, V(T.targetWidth, height, T.targetWidth), palette.Gunmetal)
		local top = Y * (height / 2 + 0.04)
		part("TargetBand", contact - Y * 0.2, V(T.targetWidth + 0.04, 0.07, T.targetWidth + 0.04), trim, true)
		disc(foot + Y * 0.29, T.padRadius, 0.58, palette.Gunmetal, false)
		disc(foot + Y * 0.6, T.padRadius, 0.055, trim, true)
		disc(foot + Y * 0.66, T.padRadius * 0.94, 0.1, dark, false)
		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromScale(10, 0.68)
		gui.Adornee = pad
		gui.StudsOffsetWorldSpace = mid + Y * T.labelHeight - pad.Position
		gui.AlwaysOnTop, gui.Parent = true, pad
		local label = Instance.new("TextLabel")
		label.Size, label.BackgroundTransparency = UDim2.fromScale(1, 1), 1
		label.Text, label.TextColor3 = entry.item.name .. " — " .. entry.item.rarity, s.Seam
		label.TextScaled, label.Font, label.Parent = true, Enum.Font.GothamBold, gui
		label.TextStrokeTransparency = 0.45

		local effects = (if kiln then forge else celebration)(anchor, pad, top, s, trim)
		local last, count = -math.huge, 0
		local nextHit = T.idle + T.windup + T.swing
		local interval = if kiln then T.kilnInterval else T.victoryInterval
		return function(t: number)
			local impact = t >= nextHit
			if impact then
				last, count = t, count + 1
				nextHit += interval
			end
			local age, remaining = t - last, nextHit - t
			local swinging = remaining <= T.swing
			local angle = T.ready
			if swinging then
				angle = -90 + T.arc * (1 - (1 - remaining / T.swing)^2)
			elseif remaining <= T.swing + T.windup then
				local u = 1 - (remaining - T.swing) / T.windup
				angle += (T.arc - 90 - T.ready) * u * u * (3 - 2 * u)
			elseif age < T.hold + T.recovery then
				local u = math.max(0, (age - T.hold) / T.recovery)
				angle = -90 + (90 + T.ready) * u * u * (3 - 2 * u)
			end
			pose(angle)
			local pulse = (1 + math.sin(t * tau * T.pulseHz)) / 2
			for i, p in glows do
				if kiln then
					local hot = if i % 3 == 1 then s.Tail else s.Seam
					p.Color = s.Head:Lerp(hot, 0.15 + 0.85 * pulse^2)
				else
					p.Color = trim:Lerp(s.Seam, pulse)
				end
			end
			effects(t, swinging, impact, not kiln and count > 0 and count % 2 == 0, age)
		end
	end

	local update = station("kiln")
	local victory = false
	local focus = CFrame.new(centre + Y * T.aim)
	local start = os.clock()
	repeat
		assert(stage.Parent, "Showcase removed")
		local t = os.clock() - start
		if not victory and t >= T.kilnTime then
			victory = true
			update = station("victorylap")
		end
		update(if victory then t - T.kilnTime else t)
		-- Reapply after the game's bound shoulder camera and shake.
		assert(workspace.CurrentCamera == camera, "Camera replaced")
		local viewport = camera.ViewportSize
		local half = math.max(T.halfHeight, T.halfWidth * viewport.Y / math.max(1, viewport.X))
		local distance = half / math.tan(math.rad(T.fov / 2))
		camera.CameraType, camera.FieldOfView = Enum.CameraType.Scriptable, T.fov
		camera.Focus = focus
		camera.CFrame = focus * CFrame.Angles(-math.rad(T.elevation), 0, 0) * CFrame.new(0, 0, distance)
		Run.RenderStepped:Wait()
	until os.clock() - start >= duration
end

if not Run:IsClient() then
	return "Run on the playtest client."
end
local camera = workspace.CurrentCamera
if not camera or workspace:FindFirstChild(stage.Name) then
	return "Camera unavailable or showcase already running."
end
local kind, view, focus, fov = camera.CameraType, camera.CFrame, camera.Focus, camera.FieldOfView
stage.Parent = workspace
-- Hide the HUD after every other render step: IntermissionUi re-enables its banner each frame.
Run:BindToRenderStep("SkinFxHideHud", Enum.RenderPriority.Last.Value + 1, hideHud)
local finished = false
local function cleanup()
	if finished then
		return
	end
	finished = true
	Run:UnbindFromRenderStep("SkinFxHideHud")
	stage:Destroy()
	for gui, watch in hidden do
		watch:Disconnect()
		if gui.Parent then
			gui.Enabled = true
		end
	end
	if camera.Parent then
		camera.CFrame, camera.Focus, camera.FieldOfView, camera.CameraType = view, focus, fov, kind
	end
end

-- Release the camera even if the caller loses its waiting thread.
local watchdog = task.delay(duration + 10, cleanup)
local ok, err = pcall(run, camera)
if not finished then
	task.cancel(watchdog)
	cleanup()
end
return if ok then "Skin showcase complete." else "Showcase stopped: " .. tostring(err)

