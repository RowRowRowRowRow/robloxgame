--!strict
-- Your own screen while you carry the bomb with no shield. The break: eight leaves of the bomb's casing slam shut
-- across the view like a camera iris, its light bursts through and blows them open. Then they stay jammed in the
-- corners, a length of fuse burning down along each, biting further in as the bomb runs out.
-- Only drawn for you: the thrown plates others see are ShieldFx's, whose clock this follows.
-- Poses and brightness: shared/Rules/ExposedRules. Tuning: Config.ExposedFx. Art: art/scripts/iris.py.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Rules = require(Shared.Rules.ExposedRules)
local BombVisuals = require(script.Parent.BombVisuals)
local CameraController = require(script.Parent.CameraController)
local ShieldFx = require(script.Parent.ShieldFx)
local State = require(script.Parent.State)

local E, P = Config.ExposedFx, Config.Palette
local player = Players.LocalPlayer
local ExposedFx = {}

-- The leaf images' place on a leaf, in units: along the edge (x) and out from it (y). iris.py renders to this.
local SEAM, TOP, WIDE, TALL = 1.75, 5.28, 10.24, 7.68
local LEFT, RIGHT = SEAM - WIDE, SEAM + WIDE

type Leaf = { root: Frame, body: { ImageLabel }, fill: Frame, spill: { ImageLabel }, fuse: { ImageLabel }, burn: { UIGradient }, far: { ImageLabel }, ember: ImageLabel, tight: boolean }
type Wedge = { root: Frame, spill: { ImageLabel }, fuse: { ImageLabel } }
type Scrap = { image: ImageLabel, angle: number, speed: number, spin: number, size: number }
type Screen = {
	gui: ScreenGui,
	leaves: { Leaf },
	last: Wedge, -- shut, the last leaf shows only the wedge the first one leaves it,
	cap: Wedge, -- and the first one's own wedge goes over that: an iris has no top leaf
	flash: ImageLabel,
	star: ImageLabel,
	scraps: { Scrap },
	world: BillboardGui,
	worldStars: { ImageLabel },
	grade: ColorCorrectionEffect,
}
local screen: Screen? = nil

local function image(id: string, parent: Instance, z: number): ImageLabel
	local i = Instance.new("ImageLabel")
	i.BackgroundTransparency = 1
	i.BorderSizePixel = 0
	i.Image = id
	i.AnchorPoint = Vector2.new(0.5, 0.5)
	i.ZIndex = z
	i.Parent = parent
	return i
end

-- A leaf is one unit square, turned about its middle; everything on it is placed in units from there.
local function buildRoot(gui: Instance, name: string, z: number): Frame
	local root = Instance.new("Frame")
	root.Name = name
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.BackgroundTransparency = 1
	root.ZIndex = z
	root.Parent = gui
	return root
end

-- A fuse lit up to the middle of its image; the gradient's Offset is where it has burnt to.
local function burnt(fuse: ImageLabel): UIGradient
	local burn = Instance.new("UIGradient")
	burn.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.495, 0),
		NumberSequenceKeypoint.new(0.505, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	burn.Parent = fuse
	return burn
end

local function buildLeaf(gui: Instance, z: number): Leaf
	local root = buildRoot(gui, "Leaf", z)
	local fill = Instance.new("Frame") -- the casing beyond the images
	fill.Name = "Shell"
	fill.BorderSizePixel = 0
	fill.BackgroundColor3 = E.Shell
	fill.Position = UDim2.fromScale(0.5 - 16, 0.5 - 18)
	fill.Size = UDim2.fromScale(32, 18 - TOP + 0.04)
	fill.ZIndex = 1
	fill.Parent = root
	local A = E.Art
	local leaf: Leaf = { root = root, fill = fill, body = {}, spill = {}, fuse = {}, burn = {}, far = {}, ember = image(A.Ember, root, 5), tight = false }
	leaf.ember.Name = "Ember"
	leaf.ember.Size = UDim2.fromScale(1.5, 1.5)
	for _, side in { "L", "R" } do
		local function half(name: string, id: string, layer: number): ImageLabel
			local i = image(id, root, layer)
			i.Name = name .. side
			i.AnchorPoint = Vector2.new(if side == "L" then 1 else 0, 0)
			i.Position = UDim2.fromScale(0.5 + SEAM, 0.5 - TOP)
			i.Size = UDim2.fromScale(WIDE, TALL)
			return i
		end
		table.insert(leaf.body, half("Body", A["Body" .. side], 2))
		table.insert(leaf.spill, half("Spill", A["Spill" .. side], 3))
		local fuse = half("Fuse", A["Fuse" .. side], 4)
		table.insert(leaf.fuse, fuse)
		table.insert(leaf.burn, burnt(fuse))
	end
	-- On an ultrawide screen a leaf shows past the end of its left image: the end of the right one, mirrored.
	for layer, id in { A.BodyR, A.SpillR, A.FuseR } do
		local i = image(id, root, layer + 1)
		local k = 1024 / WIDE
		i.Name = "Far"
		i.AnchorPoint = Vector2.zero
		i.Position = UDim2.fromScale(0.5 - RIGHT, 0.5 - TOP)
		i.Size = UDim2.fromScale(RIGHT + LEFT, TALL)
		i.ImageRectOffset = Vector2.new(1024, 0)
		i.ImageRectSize = Vector2.new(-(RIGHT + LEFT) * k, 1024 * TALL / WIDE)
		i.Visible = false
		table.insert(leaf.far, i)
	end
	table.insert(leaf.burn, burnt(leaf.far[3]))
	return leaf
end

-- What shows of a leaf in the shut iris: from its edge to the next leaf's, in steps of (from x, to x, from y, to y).
local WEDGE = { { 0.9, SEAM, TOP - TALL, 0.75 }, { SEAM, RIGHT, TOP - TALL, 1.5 }, { 3.5, RIGHT, 1.5, 3.1 }, { 6, RIGHT, 3.1, TOP } }

local function buildWedge(gui: Instance, name: string, z: number): Wedge
	local wedge: Wedge = { root = buildRoot(gui, name, z), spill = {}, fuse = {} }
	for n, c in WEDGE do
		local side = if n == 1 then "L" else "R"
		local function piece(what: string, layer: number): ImageLabel
			local i = image(E.Art[what .. side], wedge.root, layer)
			local k = 1024 / WIDE
			i.Name = what
			i.AnchorPoint = Vector2.zero
			i.Position = UDim2.fromScale(0.5 + c[1], 0.5 - c[4])
			i.Size = UDim2.fromScale(c[2] - c[1], c[4] - c[3])
			i.ImageRectOffset = Vector2.new((c[1] - (if side == "L" then LEFT else SEAM)) * k, (TOP - c[4]) * k)
			i.ImageRectSize = Vector2.new(c[2] - c[1], c[4] - c[3]) * k
			return i
		end
		piece("Body", 2)
		table.insert(wedge.spill, piece("Spill", 3))
		if n <= 2 then
			table.insert(wedge.fuse, piece("Fuse", 4))
		end
	end
	return wedge
end

local function build(): Screen?
	local pg = player:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return nil
	end
	if screen and screen.gui.Parent == pg then
		return screen
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "BR_Exposed"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.None -- right to the glass, past a phone's notch
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = -2 -- under the whole HUD and the touch controls
	gui.Enabled = false
	local leaves = {}
	for i = 1, 8 do
		leaves[i] = buildLeaf(gui, i)
	end
	local flash = image(E.Art.Glow, gui, 20)
	flash.Name = "Flash"
	local star = image(E.Art.Star, gui, 21)
	star.Name = "Star"
	local scraps = {}
	for n = 1, E.Scraps do
		local angle, speed, spin, size = Rules.scrap(n, E.Scraps)
		local i = image(E.Art.Debris, gui, 22)
		i.Name = "Scrap"
		i.ImageRectSize = Vector2.new(256, 256)
		i.ImageRectOffset = Vector2.new((n * 7 % 16) % 4 * 256, (n * 7 % 16) // 4 * 256)
		i.Visible = false
		scraps[n] = { image = i, angle = angle, speed = speed, spin = spin, size = size }
	end
	local world = Instance.new("BillboardGui") -- in the arena, so your own body stands in front of it
	world.Name = "BR_ExposedStar"
	world.ResetOnSpawn = false
	world.AlwaysOnTop = false
	world.LightInfluence = 0
	world.Brightness = E.StarBrightness
	world.Size = UDim2.fromScale(E.StarStuds, E.StarStuds)
	world.Enabled = false
	local worldStars = {}
	for n, size in { 1, 0.7, E.HaloSize } do -- two stars turning against each other, and the halo
		local s = image(if n == 3 then E.Art.Glow else E.Art.Star, world, n)
		s.Position = UDim2.fromScale(0.5, 0.5)
		s.Size = UDim2.fromScale(size, size)
		worldStars[n] = s
	end
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "BR_ExposedGrade"
	grade.Enabled = false
	grade.Parent = game:GetService("Lighting")
	if screen then
		screen.gui:Destroy()
		screen.world:Destroy()
		screen.grade:Destroy()
	end
	screen = { gui = gui, leaves = leaves, last = buildWedge(gui, "Last", 9), cap = buildWedge(gui, "Cap", 10), flash = flash, star = star, scraps = scraps, world = world, worldStars = worldStars, grade = grade }
	world.Parent = pg
	gui.Parent = pg
	return screen
end

local function ready(): boolean
	for _, id in E.Art do
		if id == "" then
			return false
		end
	end
	return E.Enabled
end

----------------------------------------------------------------------------
-- One carry with the shield gone.

local since: number? = nil -- when it broke; -inf when it was already gone (joined late, streamed back in)
local leftAt: number? = nil -- when it ended: the leaves back off the screen
local started = false
local burst = false -- the shake as they blow open, once
local lastTime, lastPressure, lastHeat = math.huge, 0, 0
local lastCam: CFrame? = nil
local lag = Vector2.zero

-- From the shield itself, not from our own last frame: CarryView steps before us.
function ExposedFx.active(): boolean
	local shield = ShieldFx.get(player.Character)
	return started and shield ~= nil and shield.hits == 0
end

local function hide(s: Screen)
	s.gui.Enabled = false
	s.world.Enabled = false
	s.grade.Enabled = false
	since, leftAt, lastCam, lag = nil, nil, nil, Vector2.zero
end

-- The leaves trail the camera a little, like something hung in front of it.
local function trail(cam: Camera, dt: number, still: boolean): Vector2
	local base = CameraController.baseCFrame() or cam.CFrame
	if lastCam and dt > 0 and not still then
		local rx, ry = lastCam:ToObjectSpace(base):ToEulerAnglesYXZ()
		lag = (lag + Vector2.new(ry, rx) * E.Lag) * math.exp(-E.LagReturn * dt)
		if lag.Magnitude > E.LagMax then
			lag = lag.Unit * E.LagMax
		end
	else
		lag = Vector2.zero
	end
	lastCam = base
	return lag
end

-- Shut, the leaves overlap all the way round, which flat layers can't: each then keeps only its leading half (the
-- next leaf covers the rest), so only the last one and the first still clash: their wedges settle that.
local function setTight(leaf: Leaf, tight: boolean)
	if leaf.tight == tight then
		return
	end
	leaf.tight = tight
	leaf.fill.Position = UDim2.fromScale(if tight then 0.5 else 0.5 - 16, 0.5 - 18)
	leaf.fill.Size = UDim2.fromScale(if tight then 16 else 32, 18 - TOP + 0.04)
	for _, i in { leaf.body[1], leaf.spill[1], leaf.fuse[1] } do
		i.Size = UDim2.fromScale(if tight then SEAM else WIDE, TALL)
		i.ImageRectOffset = if tight then Vector2.new(1024 * (1 - SEAM / WIDE), 0) else Vector2.zero
		i.ImageRectSize = if tight then Vector2.new(1024 * SEAM / WIDE, 1024 * TALL / WIDE) else Vector2.zero
	end
end

local function pose(root: Frame, angle: number, back: number, px: number, cx: number, cy: number)
	local a = math.rad(angle)
	root.Size = UDim2.fromOffset(px, px)
	root.Position = UDim2.fromOffset(cx + math.cos(a) * back * px, cy - math.sin(a) * back * px)
	root.Rotation = 90 - angle
end

-- `gone` (0 to 1) fades the light and backs the leaves off the screen.
local function draw(s: Screen, cam: Camera, t: number, share: number, left: number, now: number, dt: number, still: boolean, gone: number, blink: boolean)
	local view = cam.ViewportSize
	local px = math.max(view.Y, 1) / 9
	local aspect = math.max(view.X, 1) / math.max(view.Y, 1)
	local pressure, heat = Rules.pressure(share), Rules.heat(E, left)
	local light = Rules.light(E, t, pressure, heat)
	local shown = 1 - gone
	local dying = (1 - math.sqrt(gone)) ^ 2 -- the burst goes out faster than the leaves can leave
	light.flash *= dying
	light.star *= dying
	local bite = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then E.TouchBite else 1
	local sway = trail(cam, dt, still)
	local rested = math.clamp((t - E.Slam - E.Shut) / E.Open, 0, 1)
	local cx, cy = view.X / 2 + sway.X * px, view.Y / 2 + (sway.Y - E.CentreUp * (1 - rested)) * px
	local beat = if still then 0 else heat * math.max(0, math.sin(now * math.pi * 2 * (1 + heat))) ^ 3
	local color, spill = E.Gold:Lerp(P.DangerRed, heat), E.SpillGold:Lerp(P.DangerRed, heat)
	-- The burnt end of the fuse, along a leaf. Red and nearly out, all of it lights again on each beat.
	local front = E.BurnSpan * aspect * 9 / 16 * (2 * share - 1)
	local relit = rested < 1 or (heat > 0 and blink)
	local flicker = if still then 1 else 0.85 + 0.15 * math.sin(now * 23) * math.sin(now * 37)

	for i = 1, 8 do
		local angle, back = Rules.leaf(E, i, t, aspect, bite, pressure)
		if not still then
			back += E.Breath * math.sin(now * E.BreathRate + i * 1.7) * rested - E.Clench * beat
		end
		back += (Rules.support(E.RestAngles[i], aspect) + E.OffScreen - back) * gone
		local leaf = s.leaves[i]
		pose(leaf.root, angle, back, px, cx, cy)
		setTight(leaf, back < E.TightBack)
		for h = 1, 2 do
			leaf.spill[h].ImageColor3 = spill
			leaf.spill[h].ImageTransparency = 1 - math.min(1, light.spill + beat * 0.3) * shown
			leaf.fuse[h].ImageColor3 = color
			leaf.fuse[h].ImageTransparency = 1 - light.fuse * shown * (if heat > 0 then 0.75 + 0.25 * beat else 1)
			local middle = SEAM + (if h == 1 then -0.5 else 0.5) * WIDE
			leaf.burn[h].Offset = Vector2.new(if relit then 1 else (front - middle) / WIDE, 0)
		end
		leaf.burn[3].Offset = Vector2.new(if relit then 1 else (front + (RIGHT - LEFT) / 2) / (RIGHT + LEFT), 0)
		for n, far in leaf.far do
			far.Visible = aspect > 1.9 and not leaf.tight
			if n > 1 then
				local near = if n == 2 then leaf.spill[1] else leaf.fuse[1]
				far.ImageColor3, far.ImageTransparency = near.ImageColor3, near.ImageTransparency
			end
		end
		leaf.ember.Position = UDim2.fromScale(0.5 + front, 0.5 - (0.8 - front * front / 52))
		leaf.ember.ImageTransparency = if relit then 1 else 1 - flicker * rested * shown
		leaf.ember.Rotation = now * 90 % 360
		local wedge = if i == 1 then s.cap elseif i == 8 then s.last else nil
		if wedge then
			wedge.root.Visible = leaf.tight
			leaf.root.Visible = i == 1 or not leaf.tight
			if leaf.tight then
				pose(wedge.root, angle, back, px, cx, cy)
				for _, p in wedge.spill do
					p.ImageColor3, p.ImageTransparency = spill, leaf.spill[2].ImageTransparency
				end
				for _, p in wedge.fuse do
					p.ImageColor3, p.ImageTransparency = color, leaf.fuse[2].ImageTransparency
				end
			end
		end
	end

	-- The burst through the middle.
	local centre = UDim2.fromOffset(cx, cy)
	s.flash.Visible = light.flash > 0.01 and not still
	if s.flash.Visible then
		s.flash.Position = centre
		s.flash.Size = UDim2.fromOffset(E.FlashSize * px * (1.4 - 0.4 * light.flash), E.FlashSize * px * (1.4 - 0.4 * light.flash))
		s.flash.ImageColor3 = E.Gold:Lerp(P.WarmWhite, light.flash)
		s.flash.ImageTransparency = 1 - light.flash * E.FlashPeak
	end
	s.star.Visible = light.star > 0.01 and not still
	if s.star.Visible then
		local size = E.StarSize * px * (0.45 + 0.75 * math.clamp((t - E.Slam) / (E.Shut + E.Open), 0, 1))
		s.star.Position = centre
		s.star.Size = UDim2.fromOffset(size, size)
		s.star.Rotation = t * 60
		s.star.ImageColor3 = P.WarmWhite
		s.star.ImageTransparency = 1 - light.star
	end

	-- The scraps.
	local flight = t - E.Slam - E.Shut
	local count = if player:GetAttribute("LowSpec") == true then E.LowScraps else E.Scraps
	for n, scrap in s.scraps do
		local k = flight / E.ScrapTime
		local on = k >= 0 and k < 1 and n <= count and not still and gone == 0
		scrap.image.Visible = on
		if on then
			local go = (1.2 + E.ScrapSpeed * scrap.speed * flight * (1 - 0.35 * k)) * px
			local size = E.ScrapSize * scrap.size * (0.6 + E.ScrapGrow * k) * px
			scrap.image.Position = UDim2.fromOffset(cx + math.cos(scrap.angle) * go, cy + math.sin(scrap.angle) * go + E.ScrapGravity * flight * flight * px)
			scrap.image.Size = UDim2.fromOffset(size, size)
			scrap.image.Rotation = scrap.angle * 57 + scrap.spin * E.ScrapSpin * flight
			scrap.image.ImageTransparency = math.clamp((k - 0.8) / 0.2, 0, 1)
		end
	end

	-- The bomb's own light, out in the arena.
	local from = BombVisuals.myCarriedBomb()
	local studs = E.StarStuds
	if CameraController.isFirstPersonActive() then -- the ball CarryView holds up, not the hidden one on your body
		local held = Workspace:FindFirstChild("BR_CarryView")
		local model = held and held:FindFirstChild("BR_CarryBall")
		from, studs = if model and model:IsA("Model") then model.PrimaryPart else nil, E.HeldStarStuds
	end
	if from then
		s.world.Adornee = from
	end
	s.world.Size = UDim2.fromScale(studs, studs)
	s.world.Enabled = from ~= nil and light.world > 0.01
	for n, w in s.worldStars do
		w.ImageColor3 = (if n == 2 then P.WarmWhite else color)
		w.ImageTransparency = 1 - light.world * shown * E.StarLevels[n] * (if still then 1 else 0.9 + 0.1 * math.sin(now * 5 + n))
		w.Rotation = if still then 0 else now * E.StarSpin * (if n == 1 then 1 else -1.6) % 360
	end

	-- The camera: over-exposed, stopped down, level.
	local settle = math.clamp((flight - E.FlashTime) / E.StopTime, 0, 1)
	local dip = if flight > 0 and not still then math.sin(settle * math.pi) * E.StopDown else 0
	s.grade.Brightness = if still then 0 else E.Exposure * light.flash + dip * shown
	s.grade.Contrast = (E.Contrast + (E.LateContrast - E.Contrast) * pressure) * rested * shown
	s.grade.Saturation = E.LateSaturation * heat * shown
	s.grade.Enabled = true
end

local function step(dt: number)
	local cam = Workspace.CurrentCamera
	local character = player.Character
	local shield = ShieldFx.get(character)
	-- ShieldFx keeps its record of a body that has streamed out; there is nothing to light until it is back.
	local bare = shield ~= nil and shield.hits == 0 and (character :: Model):FindFirstChild("HumanoidRootPart") ~= nil and (character :: Model):IsDescendantOf(Workspace)
	if not bare and not since then
		if screen and screen.gui.Enabled then -- it ended under a menu, which has just handed the gui back
			hide(screen)
		end
		return
	end
	local s = build()
	if not s or not cam then
		return
	end
	local now, still = os.clock(), ShieldFx.reducedMotion()
	if bare and (leftAt or not since) then -- a fresh break, or one from before we could see it
		local at = (shield :: any).hitAt
		since, leftAt, burst, lastCam = at or -math.huge, nil, at == nil, nil
	elseif not bare and not leftAt then
		leftAt = now
	end
	if leftAt and now - leftAt >= E.Leave then
		hide(s)
		return
	end
	local t = now - (since :: number)
	if leftAt then
		t = lastTime -- the break stops where it was, and backs off from there
	else
		lastTime = t
		local bomb = BombVisuals.myCarriedBomb()
		local left = bomb and bomb:GetAttribute("BR_FuseLeft")
		lastPressure = BombVisuals.fuseShare(bomb)
		lastHeat = if typeof(left) == "number" then left else math.huge
	end
	if still then
		t = math.max(t, Rules.breakTime(E)) -- settled at once
	end
	if not burst and t >= E.Slam + E.Shut then
		burst = true
		if not still and not leftAt and not State.overlayOpen then
			CameraController.shake(E.Shake, E.ShakeTime)
		end
	end
	if State.overlayOpen then -- a menu is over the arena: UiVisibility holds the gui, this holds the rest
		s.world.Enabled, s.grade.Enabled = false, false
		return
	end
	s.gui.Enabled = true
	local gone = if leftAt then math.clamp((now - leftAt) / E.Leave, 0, 1) else 0
	draw(s, cam, t, lastPressure, lastHeat, now, dt, still, gone * gone, still or math.floor(now * 6) % 2 == 0)
end

function ExposedFx.start()
	if not ready() or Config.Bomb.ShieldHits <= 0 then
		return
	end
	task.spawn(function() -- a hidden gui loads nothing: have the images here before the first break
		local images = {}
		for _, id in E.Art do
			local i = Instance.new("ImageLabel")
			i.Image = id
			table.insert(images, i)
		end
		pcall(function()
			ContentProvider:PreloadAsync(images)
		end)
	end)
	started = true
	RunService:BindToRenderStep("BR_Exposed", Enum.RenderPriority.Camera.Value + 4, step)
end

return ExposedFx
