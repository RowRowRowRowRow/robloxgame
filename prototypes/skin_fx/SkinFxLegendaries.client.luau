--!strict
-- Paste the entire chunk into execute_luau on the playtest client.
local T = {
	segment = 8, interval = 2.15, idle = 2, windup = 0.32, swing = 0.31, hold = 0.13, recovery = 0.74,
	ready = -32, arc = 120,
	altitude = 200, height = 7, grip = 1.5, pivotHeight = 3.4,
	floor = Vector3.new(100, 0.5, 40), aim = 5.6, elevation = 9, fov = 32, halfWidth = 9.6, halfHeight = 7.4,
	labelHeight = 9.6, padRadius = 2.05, targetWidth = 2.9, fill = 2.4, fillRange = 17,
	trailLife = 0.2, pulseHz = 0.85, brightness = 3.5,
	square = "rbxasset://textures/particles/SquareParticle.png",
	star = "rbxasset://textures/particles/sparkles_main.dds",
	smoke = "rbxasset://textures/particles/smoke_main.dds",
	-- Particle specs are size, lifetime, speed, spread and vertical acceleration.
	glint = {0.87, 0.38, 0, 0, 0},
	radius = 1.58, depth = 0.92, lane = 0.57, bob = 0.23, band = 0.36, turn = 4.2,
	moonSize = 0.34, haloRate = 8, period = 2.15,
	steps = 24, ringWidth = 0.09, ringTime = 0.52, meet = 0.17, ringLift = 0.42,
	flash = {1.45, 0.34, 6, 155, -7}, flashCount = 16,
	facets = 6, facetSize = Vector3.new(0.08, 0.52, 0.19), glintRate = 3,
	spectrumWidth = 1.18, edge = 0.075, folds = 8, foldTime = 0.54,
	hingeStart = 0.58, hingeTravel = 0.75, hingeWidth = 0.32, tip = 1.48,
	scatter = {0.17, 0.53, 5, 95, -14}, scatterCount = 14,
	clouds = 6, cloud = {1.65, 0.62, 0, 0, 0}, cloudRate = 7,
	rain = {0.105, 0.48, 0, 0, -14}, rainRate = 6,
	mist = {1.95, 0.41, 0.75, 90, 1}, mistRate = 49,
	puff = {2.1, 0.57, 5, 125, 0.6}, puffCount = 14,
	boltWidth = 0.16, boltTime = 0.26,
	crack = {
		Vector3.new(0.86, 0.68, 0.42), Vector3.new(0.72, 0.31, 0.64),
		Vector3.new(1.87, 1.24, 0.51), Vector3.new(1.69, 0.69, 0.63),
		Vector3.new(2.71, 1.61, 0.27),
	},
}
local Run = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local V, Y = Vector3.new, Vector3.yAxis
local tau = 2 * math.pi
local lineup = { "binary", "prism", "tempest" }
local duration = T.segment * #lineup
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

local function binary(head: BasePart, pad: Part, top: Vector3, s: Style, trim: Color3)
	local moons: {Part} = {}
	local trails: {Trail} = {}
	local rings: {{Attachment}} = {}
	local edges: {{Beam}} = {}
	for i, colour in {trim, s.Tail} do
		local side = i * 2 - 3
		local moon = part("Satellite", head.Position, Vector3.one * T.moonSize, colour, true)
		moon.Shape = Enum.PartType.Ball
		moons[i] = moon
		local halo = particles(point(moon, Vector3.zero), T.glint, colour, T.star)
		halo.LockedToPart, halo.Enabled, halo.Rate = true, true, T.haloRate
		trails[i] = ribbon(head, side * T.lane, T.band, false, colour, s.Seam)
		local nodes: {Attachment} = {}
		local lines: {Beam} = {}
		for j = 1, T.steps do
			nodes[j] = point(pad, top)
		end
		for j, a in nodes do
			local line = beam(a, nodes[j % #nodes + 1], colour, T.ringWidth)
			line.Enabled = false
			lines[j] = line
		end
		rings[i], edges[i] = nodes, lines
	end
	local flash = particles(point(pad, top), T.flash, s.Tail, T.star)
	local pending = false
	return function(t: number, swinging: boolean, impact: boolean, _ko: boolean, age: number)
		if impact then
			pending = true
		end
		if pending and age >= T.meet then
			pending = false
			flash:Emit(T.flashCount)
		end
		for i, moon in moons do
			local side = i * 2 - 3
			local angle = side * tau * t / T.period + (i - 1) * tau / 2
			moon.Position = head.CFrame:PointToWorldSpace(V(math.sin(angle) * T.depth,
				side * T.lane + math.sin(2 * angle) * T.bob, math.cos(angle) * T.radius))
			trails[i].Enabled = swinging
			if age < T.ringTime then
				local approach = math.max(0, 1 - age / T.meet)
				local fade = math.max(0, (age - T.meet) / (T.ringTime - T.meet))
				local centre = top + V(side * T.radius * approach, T.ringLift, 0)
				local alpha = NumberSequence.new(fade)
				for j, node in rings[i] do
					local theta = tau * j / T.steps
					local radius = T.radius * (0.68 + fade * (0.6 + i * 0.15))
					node.Position = centre + V(math.cos(theta), side * approach * 0.36 * math.sin(theta), math.sin(theta)) * radius
					local line = edges[i][j]
					line.Enabled, line.Transparency = true, alpha
				end
			elseif edges[i][1].Enabled then
				for _, line in edges[i] do
					line.Enabled = false
				end
			end
		end
	end
end

local function prism(head: BasePart, pad: Part, top: Vector3, s: Style, trim: Color3)
	local colours = {s.Seam, s.Tail, trim}
	local facets: {Part} = {}
	for i = 1, T.facets do
		local p = part("Glint", head.Position, T.facetSize, colours[i % 3 + 1], true)
		local sparkle = particles(point(p, Vector3.zero), T.glint, s.Seam, T.star)
		sparkle.LockedToPart, sparkle.Enabled, sparkle.Rate = true, true, T.glintRate
		facets[i] = p
	end
	local key = ColorSequenceKeypoint.new
	local trail = ribbon(head, 0, T.spectrumWidth, false, trim, s.Tail)
	trail.Color = ColorSequence.new({key(0, trim), key(0.32, s.Seam), key(0.65, s.Head), key(1, s.Tail)})
	trail.LightEmission, trail.Brightness = 0.45, 1.55
	local rim = ribbon(head, T.spectrumWidth / 2, T.edge, false, s.Tail, s.Seam)
	-- The base of each triangle travels along the deck while its tip hinges down.
	local folds: {{Attachment}} = {}
	local lines: {Beam} = {}
	for i = 1, T.folds do
		local corners = {point(pad, top), point(pad, top), point(pad, top)}
		folds[i] = corners
		for j, a in corners do
			local line = beam(a, corners[j % 3 + 1], colours[(i + j) % 3 + 1], T.edge)
			line.Enabled, line.LightEmission, line.Brightness = false, 0.5, 1.75
			table.insert(lines, line)
		end
	end
	local scatter = paper(point(pad, top), T.scatter, s.Tail)
	return function(t: number, swinging: boolean, impact: boolean, _ko: boolean, age: number)
		for i, p in facets do
			local angle = tau * (i / #facets + t / T.turn)
			p.CFrame = head.CFrame * CFrame.new(T.depth * math.sin(angle), T.lane * math.sin(2 * angle),
				T.radius * math.cos(angle)) * CFrame.Angles(angle, angle * 3, angle)
			p.Transparency = 0.44 + 0.36 * math.sin(5 * angle)
		end
		trail.Enabled, rim.Enabled = swinging, swinging
		if impact then
			scatter:Emit(T.scatterCount)
		end
		if age < T.foldTime then
			local u = age / T.foldTime
			for i, corners in folds do
				local angle = tau * i / #folds
				local radial = V(math.cos(angle), 0, math.sin(angle))
				local tangent = radial:Cross(Y) * T.hingeWidth
				local hinge = top + radial * (T.hingeStart + u * T.hingeTravel)
				local tilt = tau / 4 * u^(1 + i % 2)
				corners[1].Position, corners[2].Position = hinge - tangent, hinge + tangent
				corners[3].Position = hinge + (Y * math.cos(tilt) + radial * math.sin(tilt)) * T.tip
			end
			local alpha = NumberSequence.new(u^2)
			for _, line in lines do
				line.Enabled, line.Transparency = true, alpha
			end
		elseif lines[1].Enabled then
			for _, line in lines do
				line.Enabled = false
			end
		end
	end
end

local function tempest(head: BasePart, pad: Part, top: Vector3, s: Style, trim: Color3)
	local clouds: {Attachment} = {}
	for i = 1, T.clouds do
		local a = point(head, Vector3.zero)
		clouds[i] = a
		local cloud = particles(a, T.cloud, s.Seam, T.smoke)
		cloud.LockedToPart, cloud.Enabled, cloud.Rate = true, true, T.cloudRate
		cloud.Transparency = NumberSequence.new(0.57, 1)
		local rain = particles(a, T.rain, s.Seam, T.square)
		rain.Orientation, rain.Squash = Enum.ParticleOrientation.VelocityParallel, NumberSequence.new(0.75)
		rain.Enabled, rain.Rate = true, T.rainRate
	end
	local mist = particles(point(head, Vector3.zero), T.mist, s.Seam, T.smoke)
	mist.Rate, mist.Transparency = T.mistRate, NumberSequence.new(0.62, 1)
	local trail = ribbon(head, 0, T.band, true, s.Seam, s.Head)
	local puff = particles(point(pad, top), T.puff, s.Seam, T.smoke)
	puff.Transparency = NumberSequence.new(0.63, 1)
	local bolts: {Beam} = {}
	for _, side in {-1, 1} do
		local last = point(pad, top)
		for i, offset in T.crack do
			local nextPoint = point(pad, top + offset * V(side, 1, side))
			local line = beam(last, nextPoint, if i % 2 == 0 then trim else s.Tail, T.boltWidth)
			line.Enabled, line.Width1 = false, T.boltWidth * (1 - i / #T.crack)
			table.insert(bolts, line)
			last = nextPoint
		end
	end
	return function(t: number, swinging: boolean, impact: boolean, _ko: boolean, age: number)
		for i, a in clouds do
			local angle = tau * (i / #clouds + t / T.turn)
			a.Position = V(T.depth * math.sin(angle), T.bob * math.cos(3 * angle), T.radius * math.cos(angle))
		end
		mist.Enabled, trail.Enabled = swinging, swinging
		if impact then
			puff:Emit(T.puffCount)
		end
		local u = age / T.boltTime
		for _, line in bolts do
			line.Enabled = u < 1 and (u < 0.42 or u > 0.54)
		end
	end
end

local builders: {[string]: typeof(binary)} = {binary = binary, prism = prism, tempest = tempest}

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


	local function station(id: string)
		local s, entry = styles[id], skins.Catalogue[id]
		local trim = entry.trim
		local template = assets and assets:FindFirstChild("Hammer_" .. id)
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
		if template and template:IsA("Model") then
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
					p.Color = s.Seam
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

		local effects = builders[id](anchor, pad, top, s, trim)
		local last = -math.huge
		local nextHit = T.idle + T.windup + T.swing
		return function(t: number)
			local impact = t >= nextHit
			if impact then
				last = t
				nextHit += T.interval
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
				p.Color = trim:Lerp(if i % 3 == 1 then s.Tail else s.Seam, pulse)
			end
			effects(t, swinging, impact, false, age)
		end
	end

	local index = 1
	local update = station(lineup[index])
	local focus = CFrame.new(centre + Y * T.aim)
	local start = os.clock()
	repeat
		assert(stage.Parent, "Showcase removed")
		local t = os.clock() - start
		local current = math.min(#lineup, 1 + math.floor(t / T.segment))
		if current ~= index then
			index = current
			update = station(lineup[index])
		end
		update(t - (index - 1) * T.segment)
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
