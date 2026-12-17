--!strict
-- Paste the entire chunk into execute_luau on the playtest client.
local T = {
	segment = 14, interval = 3.05, idle = 2, windup = 0.32, swing = 0.31, hold = 0.13, recovery = 0.74,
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
	mist = {2.25, 0.74, 0.42, 85, -1.6}, mistRate = 11,
	glints = 7, turn = 3.8, radius = 1.43, depth = 0.75, bob = 0.54,
	lane = 0.38, blade = 0.075, scratch = {0.16, 0.29, 3, 135, -8}, scratchRate = 54,
	paper = {0.24, 0.78, 5.6, 83, -14}, puffCount = 9,
	shards = 15, shardSize = Vector3.new(0.14, 0.63, 0.09), flight = 0.65, spread = 2.55,
	segments = 24, ringTime = 0.72, shatter = 0.32, ringRadius = 4.1, rimWidth = 0.19,
	cannon = {0.32, 1.47, 12, 21, -16}, coneCount = 17, tilt = 22,
	fans = 11, waveDelay = 0.04, waveStart = 0.19, span = 4.2,
	salute = {0.23, 1.16, 8.6, 16, -14}, fanCount = 6,
	flurry = {1.2, 0.82, 6, 28, -8}, stars = 4,
}
local Run = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local V, Y = Vector3.new, Vector3.yAxis
local tau = 2 * math.pi
local lineup = { "skipper" }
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

local function skipper(head: BasePart, pad: Part, top: Vector3, s: Style, trim: Color3)
	local source, origin = point(head, Vector3.zero), point(pad, top)
	local mist = particles(source, T.mist, s.Seam, T.smoke)
	mist.LockedToPart, mist.Enabled, mist.Rate = true, true, T.mistRate
	mist.Transparency = NumberSequence.new(0.79, 1)
	local glints: {Attachment} = {}
	for i = 1, T.glints do
		local a = point(head, Vector3.zero)
		local star = particles(a, T.glint, if i % 3 == 0 then s.Tail else s.Seam, T.star)
		star.LockedToPart, star.Enabled, star.Rate = true, true, 4
		glints[i] = a
	end
	-- Two sharp skate cuts around a translucent strip of frost.
	local frost = ribbon(head, 0, T.lane * 2, false, s.Seam, s.Head)
	frost.Transparency = NumberSequence.new(0.52, 1)
	local blades: {Trail} = {}
	local sparks: {ParticleEmitter} = {}
	local confetti: {ParticleEmitter} = {}
	local cones: {ParticleEmitter} = {}
	for i, colour in {trim, s.Seam} do
		local side = i * 2 - 3
		blades[i] = ribbon(head, side * T.lane, T.blade, false, colour, s.Tail)
		local scratch = particles(point(head, Y * side * T.lane), T.scratch, colour, T.square)
		scratch.Orientation = Enum.ParticleOrientation.VelocityParallel
		scratch.Squash, scratch.Rate = NumberSequence.new(0.8), T.scratchRate
		sparks[i] = scratch
		confetti[i] = paper(origin, T.paper, colour)
		local nozzle = point(pad, top + V(side * 0.65, 0, 0))
		nozzle.Orientation = V(0, 0, -side * T.tilt)
		for _, tint in {trim, s.Seam, s.Tail} do
			table.insert(cones, paper(nozzle, T.cannon, tint))
		end
	end

	local ice: {Part} = {}
	for i = 1, T.shards do
		local shard = part("Ice", origin.WorldPosition, T.shardSize, if i % 3 == 0 then s.Head else s.Seam, true)
		shard.Transparency = 1
		ice[i] = shard
	end
	-- Separate endpoints let the frozen rim fracture into alternating teeth.
	local rim: {Beam} = {}
	for i = 1, T.segments do
		local line = beam(point(pad, top), point(pad, top), if i % 2 == 0 then s.Seam else s.Head, T.rimWidth)
		line.Enabled = false
		rim[i] = line
	end
	-- A stadium wave runs along the far side of the ring after the cannons fire.
	local fans: {ParticleEmitter} = {}
	local stars: {ParticleEmitter} = {}
	for i = 1, T.fans do
		local lane = 2 * (i - 1) / (T.fans - 1) - 1
		local seat = point(pad, top + V(lane * T.span, 0, lane * lane - 1.5))
		fans[i] = paper(seat, T.salute, if i % 2 == 0 then trim else s.Seam)
		stars[i] = particles(seat, T.flurry, s.Tail, T.star)
	end
	local nextFan = T.fans + 1
	return function(t: number, swinging: boolean, impact: boolean, ko: boolean, age: number)
		for i, a in glints do
			local angle = tau * (i / #glints + t / T.turn)
			a.Position = V(T.depth * math.sin(angle), T.bob * math.cos(3 * angle), T.radius * math.cos(angle))
		end
		frost.Enabled = swinging
		for i, blade in blades do
			blade.Enabled, sparks[i].Enabled = swinging, swinging
		end
		if impact then
			for _, e in confetti do
				e:Emit(T.puffCount)
			end
			nextFan = if ko then 1 else T.fans + 1
			if ko then
				for _, e in cones do
					e:Emit(T.coneCount)
				end
			end
		end
		while nextFan <= T.fans and age >= T.waveStart + (nextFan - 1) * T.waveDelay do
			fans[nextFan]:Emit(T.fanCount)
			stars[nextFan]:Emit(T.stars)
			nextFan += 1
		end
		if age < T.flight then
			local u = age / T.flight
			for i, shard in ice do
				local angle = tau * i / #ice
				local radius = (if ko then T.ringRadius else T.spread) * (1 - (1 - u)^2)
				local height = (5 + i % 4) * u * (1 - u)
				local pos = origin.WorldPosition + V(radius * math.cos(angle), height, radius * math.sin(angle))
				shard.CFrame = CFrame.new(pos) * CFrame.Angles(0, -angle, -u * (2 + i % 3))
				shard.Transparency = 0.14 + 0.86 * u^2
			end
		elseif ice[1].Transparency < 1 then
			for _, shard in ice do
				shard.Transparency = 1
			end
		end
		if ko and age < T.ringTime then
			local radius = T.ringRadius * (1 - (1 - age / T.ringTime)^2)
			local split = math.max(0, (age - T.shatter) / (T.ringTime - T.shatter))
			local alpha = NumberSequence.new(split)
			for i, line in rim do
				local angle = tau * i / #rim
				local arc = tau / #rim * (1 - split * 0.68)
				local a, b = line.Attachment0 :: Attachment, line.Attachment1 :: Attachment
				a.Position = top + V(math.cos(angle), 0, math.sin(angle)) * radius
				b.Position = top + V(math.cos(angle + arc), 0, math.sin(angle + arc)) * radius
					+ Y * split * (2 + i % 2)
				line.Width1 = T.rimWidth * (1 - split)
				line.Enabled, line.Transparency = true, alpha
			end
		elseif rim[1].Enabled then
			for _, line in rim do
				line.Enabled = false
			end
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

		local effects = skipper(anchor, pad, top, s, trim)
		local last, count = -math.huge, 0
		local nextHit = T.idle + T.windup + T.swing
		return function(t: number)
			local impact = t >= nextHit
			if impact then
				last, count = t, count + 1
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
			effects(t, swinging, impact, count > 0 and count % 2 == 0, age)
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
