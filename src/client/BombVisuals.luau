--!strict
-- How the bomb and its carrier look (client-only, purely visual; the rules are on the server).
-- * The bomb: a glossy near-black ball with a brass rim and a bright yellow emblem that turns to face
--   your camera. On the ground it sits in a spinning, pulsing gold ring under a beam of light, with a
--   PICK UP label.
-- * A drop: the bomb pops out of the carrier's hands and bounces to where the server put it down.
-- * The carrier: a K.O. bursts into sparks. With shields off, arcs and a flickering rim replace
--   ShieldFx on the through-wall glow (the server's SideHighlight, in their side's colour).
-- Tune it in Config.Carry.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local State = require(script.Parent.State)
local ArtTemplates = require(script.Parent.ArtTemplates)

local C = Config.Carry
local Palette = Config.Palette
local player = Players.LocalPlayer

local BombVisuals = {}

local folder = Instance.new("Folder")
folder.Name = "BR_BombFx"
folder.Parent = Workspace

local function fxPart(name: string, size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	if shape then
		p.Shape = shape
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

-- The emblem, on a SurfaceGui: your image, or a bold letter in a ring.
local function emblemGui(parent: Instance, face: Enum.NormalId): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.CanvasSize = Vector2.new(200, 200)
	gui.LightInfluence = 0
	gui.Brightness = 1.6
	gui.AlwaysOnTop = false
	if C.EmblemImage ~= "" then
		local img = Instance.new("ImageLabel")
		img.Size = UDim2.fromScale(1, 1)
		img.BackgroundTransparency = 1
		img.Image = C.EmblemImage
		img.ImageColor3 = C.EmblemColor
		img.Parent = gui
	else
		local ring = Instance.new("Frame")
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Position = UDim2.fromScale(0.5, 0.5)
		ring.Size = UDim2.fromScale(0.86, 0.86)
		ring.BackgroundTransparency = 1
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = ring
		local stroke = Instance.new("UIStroke")
		stroke.Color = C.EmblemColor
		stroke.Thickness = 18
		stroke.Parent = ring
		ring.Parent = gui
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.Font = Enum.Font.FredokaOne
		text.Text = C.EmblemText
		text.TextScaled = true
		text.TextColor3 = C.EmblemColor
		text.Parent = ring
	end
	gui.Parent = parent
	return gui
end

-- The brass rim and the emblem for a ball of `diameter`, centred on the origin with the emblem on
-- its +Z side (toward whoever it should face). Used by the world bomb and the first-person ball.
function BombVisuals.dress(parent: Instance, diameter: number): { band: Part, emblem: Part }
	local band = fxPart("Band", Vector3.new(0.14, diameter * 1.035, diameter * 1.035), C.BandColor, Enum.Material.Metal, Enum.PartType.Cylinder)
	band.Reflectance = 0.15
	band.Parent = parent
	local plate = fxPart("Emblem", Vector3.new(diameter * 0.74, diameter * 0.74, 0.02), Color3.new(), Enum.Material.SmoothPlastic)
	plate.Transparency = 1
	emblemGui(plate, Enum.NormalId.Back) -- a part's Back face points along +Z
	plate.Parent = parent
	return { band = band, emblem = plate }
end

-- Where the rim and emblem sit for a ball at `centre` turned by `facing` (a rotation; its +Z is
-- where the emblem faces): the rim round the ball's equator, the emblem just off its surface.
function BombVisuals.dressCFrames(centre: Vector3, facing: CFrame, diameter: number): (CFrame, CFrame)
	local band = facing * CFrame.Angles(0, 0, math.rad(90)) -- a cylinder's axis is X: stand it up
	local emblem = facing * CFrame.new(0, 0, diameter * 0.51)
	return CFrame.new(centre) * band, CFrame.new(centre) * emblem
end

----------------------------------------------------------------------------
-- The art bomb (ArtTemplates "Bomb", art/scripts/bomb_v3.py): drawn in place of the plain ball. The fuse wound round
-- it is the timer: its segments go dark one by one, seg01 first. Also used by the first-person carry (CarryView).

export type ArtBomb = {
	model: Model,
	parts: { BasePart },
	offsets: { CFrame }, -- of each part, from the ball
	places: { CFrame }, -- of each part this frame, for one bulk move
	segments: { BasePart }, -- in the order they burn
	spark: number?, -- which part is the star on the tail; it turns to the camera
	hidden: boolean?,
}

local BOMB_PARTS = 0
for _ in require(Shared.BombRig).parts do
	BOMB_PARTS += 1
end
local BURNT = Color3.fromRGB(70, 62, 90)
local LIT = Color3.fromRGB(255, 205, 150) -- over the gold baked into the mesh; plain white glows lemon

-- A new copy scaled to `diameter` (studs), or nil before the server has the template.
function BombVisuals.newArtBomb(diameter: number, parent: Instance): ArtBomb?
	-- Its parts replicate one by one: wait for the whole fuse, or the copy would lack segments for good.
	local template = ArtTemplates.get("Bomb")
	local parts = 0
	for _, d in if template then template:GetDescendants() else {} do
		parts += if d:IsA("BasePart") then 1 else 0
	end
	local m = if parts >= BOMB_PARTS then ArtTemplates.clone("Bomb") else nil
	if not m then
		return nil
	end
	m:ScaleTo(m:GetScale() * diameter / 2.6)
	local pivot = m:GetPivot()
	local art: ArtBomb = { model = m, parts = {}, offsets = {}, places = {}, segments = {}, spark = nil, hidden = nil }
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CastShadow = false
			table.insert(art.parts, d)
			table.insert(art.offsets, pivot:ToObjectSpace(d.CFrame))
			if d.Name:match("^seg%d") then
				table.insert(art.segments, d)
			elseif d.Name:match("^spark") then
				art.spark = #art.parts
				d.Material = Enum.Material.Neon
			end
		end
	end
	table.sort(art.segments, function(a, b)
		return a.Name < b.Name
	end)
	m.Parent = parent
	return art
end

-- The share of the fuse left on a server ball (Fx keeps the attribute; practice bombs have no fuse and stay full).
function BombVisuals.fuseShare(bomb: BasePart?): number
	local left = bomb and bomb:GetAttribute("BR_FuseLeft")
	return if typeof(left) == "number" then math.clamp(left / Config.Bomb.FuseDuration, 0, 1) else 1
end

-- Place it at `cf`. `share` of the fuse is lit; while `burning` its end flickers. `blink` is the server ball's colour,
-- which Fx flashes red when the fuse is low.
function BombVisuals.poseArtBomb(art: ArtBomb, cf: CFrame, now: number, blink: Color3?, hidden: boolean, burning: boolean, share: number)
	if art.hidden ~= hidden then
		art.hidden = hidden
		for _, part in art.parts do
			part.LocalTransparencyModifier = if hidden then 1 else 0
		end
	end
	if hidden then
		return -- nothing to place or light
	end
	local places = art.places
	for i, offset in art.offsets do
		places[i] = cf * offset
	end
	local cam = workspace.CurrentCamera
	if art.spark and cam then
		local at = places[art.spark].Position
		if (cam.CFrame.Position - at).Magnitude > 0.05 then
			places[art.spark] = CFrame.lookAt(at, cam.CFrame.Position) * CFrame.Angles(0, 0, math.sin(now * 5) * 0.25)
		end
	end
	workspace:BulkMoveTo(art.parts, places, Enum.BulkMoveMode.FireCFrameChanged) -- one call, not one per part
	local n = #art.segments
	local burnt = math.floor((1 - share) * n + 1e-3)
	local lit = if blink == Config.Palette.DangerRed then blink else LIT
	for i, seg in art.segments do
		local on = i > burnt and not (burning and i == burnt + 1 and math.floor(now * 9) % 3 == 0)
		local color, material = if on then lit else BURNT, if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
		if seg.Color ~= color then
			seg.Color = color
		end
		if seg.Material ~= material then
			seg.Material = material
		end
	end
end

----------------------------------------------------------------------------
-- World bombs (the match bomb, Workspace.Bomb, and each practice room's PracticeBomb).

type Rec = {
	bomb: BasePart,
	band: Part,
	emblem: Part,
	ring: Part,
	ringGui: SurfaceGui,
	ringStroke: UIStroke,
	beam: Beam,
	beamTop: Attachment,
	label: BillboardGui,
	wasGround: boolean?,
	lastCarried: Vector3?,
	popFrom: Vector3?,
	popAt: number?,
	popTo: Vector3?,
	flashAt: number?,
	art: ArtBomb?,
	parked: boolean?, -- too far off to see: nothing is drawn or updated
	floorAt: Vector3?, -- where the floor under it was last looked up, and when to look again
	floorNext: number?,
	floorY: number?,
	floorNormal: Vector3?,
}

local recs: { [BasePart]: Rec } = {}

local function isBomb(inst: Instance): boolean
	return inst:IsA("BasePart") and (inst.Name == "Bomb" or inst.Name == "PracticeBomb") and (inst :: any).Shape == Enum.PartType.Ball
end

local function track(bomb: BasePart)
	if recs[bomb] then
		return
	end
	bomb.Material = Enum.Material.Metal -- local only: glossy near-black
	bomb.Reflectance = C.Reflectance
	local d = bomb.Size.X
	local dressed = BombVisuals.dress(folder, d)
	-- The ground ring: a SurfaceGui circle on a flat invisible plate (spun and pulsed each frame).
	local ring = fxPart("GroundRing", Vector3.new(C.RingDiameter, 0.05, C.RingDiameter), Color3.new(), Enum.Material.SmoothPlastic)
	ring.Transparency = 1
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.CanvasSize = Vector2.new(400, 400)
	gui.LightInfluence = 0
	gui.Brightness = 3
	local circle = Instance.new("Frame")
	circle.AnchorPoint = Vector2.new(0.5, 0.5)
	circle.Position = UDim2.fromScale(0.5, 0.5)
	circle.Size = UDim2.fromScale(0.9, 0.9)
	circle.BackgroundTransparency = 1
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = circle
	local stroke = Instance.new("UIStroke")
	stroke.Color = Palette.CoreGold
	stroke.Thickness = 10
	stroke.Parent = circle
	circle.Parent = gui
	-- Three notches on the rim so the spin shows.
	for i = 0, 2 do
		local a = i * math.pi * 2 / 3
		local notch = Instance.new("Frame")
		notch.AnchorPoint = Vector2.new(0.5, 0.5)
		notch.Position = UDim2.fromScale(0.5 + math.cos(a) * 0.47, 0.5 + math.sin(a) * 0.47)
		notch.Size = UDim2.fromOffset(34, 34)
		notch.Rotation = math.deg(a) + 45
		notch.BackgroundColor3 = Palette.CoreGold
		notch.BorderSizePixel = 0
		notch.Parent = gui
	end
	gui.Parent = ring
	ring.Parent = folder
	-- The beam of light, from the ring straight up.
	local a0 = Instance.new("Attachment")
	a0.Parent = ring
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, C.BeamHeight, 0)
	a1.Parent = ring
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a0, a1
	beam.Width0, beam.Width1 = C.BeamWidth, C.BeamWidth * 0.4
	beam.Color = ColorSequence.new(Palette.CoreGold)
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(0.6, 0.85),
		NumberSequenceKeypoint.new(1, 1),
	})
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.FaceCamera = true
	beam.Segments = 1
	beam.Parent = ring
	-- PICK UP, above the fuse number.
	local label = Instance.new("BillboardGui")
	label.Name = "PickUpLabel"
	label.Size = UDim2.fromOffset(120, 30)
	label.StudsOffsetWorldSpace = Vector3.new(0, 4.4, 0)
	label.AlwaysOnTop = false
	label.MaxDistance = 120
	label.Adornee = bomb
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.Text = "PICK UP"
	text.TextColor3 = Palette.CoreGold
	text.TextStrokeTransparency = 0.2
	text.Parent = label
	label.Parent = folder
	recs[bomb] = {
		bomb = bomb,
		band = dressed.band,
		emblem = dressed.emblem,
		ring = ring,
		ringGui = gui,
		ringStroke = stroke,
		beam = beam,
		beamTop = a1,
		label = label,
	}
end

local function untrack(bomb: BasePart)
	local r = recs[bomb]
	if not r then
		return
	end
	r.band:Destroy()
	r.emblem:Destroy()
	if r.art then
		r.art.model:Destroy()
	end
	r.ring:Destroy()
	r.label:Destroy()
	recs[bomb] = nil
end

local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Exclude

local function support(at: Vector3): (number, Vector3)
	local list: { Instance } = { folder }
	for b in recs do
		table.insert(list, b)
	end
	for _, m in CollectionService:GetTagged("BR_Combatant") do
		table.insert(list, m)
	end
	local cam = Workspace:FindFirstChild("ClientFx")
	if cam then
		table.insert(list, cam)
	end
	floorParams.FilterDescendantsInstances = list
	local hit = Workspace:Raycast(at + Vector3.new(0, 1, 0), Vector3.new(0, -12, 0), floorParams)
	if hit then
		return hit.Position.Y, hit.Normal
	end
	return at.Y - 1.4, Vector3.yAxis
end

-- The bomb welded to your own body (you're carrying it), if any.
function BombVisuals.myCarriedBomb(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil
	end
	for b in recs do
		if not b.Anchored and b.AssemblyRootPart == root then
			return b
		end
	end
	return nil
end

local hideOwn = false -- first person draws its own ball: hide the real one welded to you
function BombVisuals.setHideOwn(on: boolean)
	hideOwn = on
end

-- A bomb nobody here can see (the practice room's during a match, the arena's from the lobby) is put away.
local function parked(r: Rec, cam: Camera?): boolean
	local b = r.bomb
	local mine = if b.Name == "PracticeBomb" then State.inPractice() else State.inMatch()
	local far = cam ~= nil and (cam.CFrame.Position - b.Position).Magnitude > (if mine then C.DrawWithin else C.DrawWithinIdle)
	if far ~= (r.parked == true) then
		r.parked = far
		if far then
			r.band.Transparency = 1
			r.ringGui.Enabled, r.beam.Enabled, r.label.Enabled = false, false, false
			local emblem = r.emblem:FindFirstChildOfClass("SurfaceGui")
			if emblem then
				emblem.Enabled = false
			end
			r.popAt, r.flashAt, r.wasGround = nil, nil, nil
		end
		if r.art then
			r.art.model.Parent = if far then nil else folder
		end
	end
	return far
end

local function stepBomb(r: Rec, now: number, cam: Camera?)
	if parked(r, cam) then
		return
	end
	local b = r.bomb
	local shown = b.Transparency < 1 and b.Parent ~= nil
	local ground = shown and b.Anchored
	local carried = shown and not b.Anchored
	local myRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local mineHidden = carried and hideOwn and myRoot ~= nil and b.AssemblyRootPart == myRoot
	-- A drop: it was carried a moment ago and now rests on the ground: pop it from the hands to there.
	if ground and r.wasGround == false and r.lastCarried and (r.lastCarried - b.Position).Magnitude > 0.5 then
		r.popFrom, r.popTo, r.popAt = r.lastCarried, b.Position, now
	end
	if carried and r.wasGround == true then
		r.flashAt = now -- picked up: a gold flash from the ring
	end
	if carried then
		r.lastCarried = b.Position
	end
	r.wasGround = if shown then ground else nil
	local centre = b.Position
	local popping = false
	if r.popAt and r.popFrom and r.popTo then
		local k = (now - r.popAt) / C.DropPopTime
		if k < 1 and ground then
			popping = true
			-- An arc out of the hands, then a small bounce as it lands.
			local arcK = math.min(k / 0.75, 1)
			local flat = (r.popFrom :: Vector3):Lerp(r.popTo :: Vector3, arcK)
			local h = if k < 0.75 then math.sin(arcK * math.pi) * C.DropPopHeight else math.sin((k - 0.75) / 0.25 * math.pi) * 0.4
			centre = flat + Vector3.new(0, h, 0)
		else
			r.popAt = nil
		end
	end
	-- The art-sprint bomb, once the server has it, replaces the plain ball and its rim and emblem.
	if not r.art then
		r.art = BombVisuals.newArtBomb(b.Size.X, folder)
		if r.art then
			r.band.Transparency = 1
			local g = r.emblem:FindFirstChildOfClass("SurfaceGui")
			if g then
				g:Destroy()
			end
		end
	end
	b.LocalTransparencyModifier = if mineHidden or popping or r.art then 1 else 0
	-- The server's outline and glowing rim disc are billboards the modifier doesn't hide.
	if shown then
		local outline = b:FindFirstChild("Outline") :: Highlight?
		local rim = b:FindFirstChild("OutlineRing") :: BillboardGui?
		if outline then
			outline.Enabled = not (mineHidden or popping)
		end
		if rim then
			rim.Enabled = ground and not popping -- in the hands the bomb needs no halo
		end
	end
	local drawBall = shown and not mineHidden
	-- The rim and emblem follow the ball (or its pop), the emblem turned to your camera.
	local camPos = if cam then cam.CFrame.Position else centre + Vector3.new(0, 0, 10)
	local flat = Vector3.new(camPos.X - centre.X, 0, camPos.Z - centre.Z)
	local facing = if flat.Magnitude > 1e-3 then CFrame.lookAt(Vector3.zero, -flat) else CFrame.identity
	local bandCf, emblemCf = BombVisuals.dressCFrames(centre, facing, b.Size.X)
	r.band.CFrame, r.emblem.CFrame = bandCf, emblemCf
	r.band.Transparency = if drawBall and not r.art then 0 else 1
	if r.art then
		-- Carried: it leans with the body, so the grips stay in the carrier's hands. Otherwise a slow turn shows it off.
		local turn = if carried then b.CFrame.Rotation else CFrame.Angles(0, now * 0.6, 0)
		BombVisuals.poseArtBomb(r.art, CFrame.new(centre) * turn, now, b.Color, not drawBall, carried and b.Name == "Bomb", BombVisuals.fuseShare(b))
	end
	local emblemGuiInst = r.emblem:FindFirstChildOfClass("SurfaceGui")
	if emblemGuiInst then
		emblemGuiInst.Enabled = drawBall
	end
	-- If popping, a stand-in ball is drawn by the band's sibling below.
	local stand = r.band:FindFirstChild("PopBall") :: Part?
	if popping and not r.art then -- (the art bomb pops itself: it's drawn at `centre`)
		if not stand then
			local s = fxPart("PopBall", b.Size, b.Color, Enum.Material.Metal, Enum.PartType.Ball)
			s.Reflectance = C.Reflectance
			s.Parent = r.band
			stand = s
		end
		(stand :: Part).CFrame = CFrame.new(centre)
	elseif stand then
		stand:Destroy()
	end
	-- Ground marker: the ring spins and pulses, the beam rises, PICK UP floats above.
	local fy, normal = b.Position.Y - b.Size.X / 2, Vector3.yAxis
	local presses = State.match ~= nil and State.match.pitch == "Presses" and State.inMatch()
	if ground or (presses and r.flashAt and now - r.flashAt < 0.35) then
		-- The floor under a resting bomb doesn't move: look again only when the bomb has, or twice a second.
		if not r.floorAt or (r.floorAt - b.Position).Magnitude > 0.02 or now >= (r.floorNext or 0) then
			floorParams.RespectCanCollide = presses
			r.floorY, r.floorNormal = support(b.Position)
			r.floorAt, r.floorNext = b.Position, now + 0.5
		end
		fy, normal = r.floorY :: number, r.floorNormal :: Vector3
	end
	local flash = if r.flashAt then math.clamp(1 - (now - r.flashAt) / 0.35, 0, 1) else 0
	local pulse = 0.5 + 0.5 * math.sin(now * C.RingPulseRate)
	r.ringGui.Enabled = ground or flash > 0
	if r.ringGui.Enabled then
		local right = normal:Cross(Vector3.zAxis).Unit
		r.ring.CFrame = CFrame.fromMatrix(Vector3.new(b.Position.X, fy + 0.06, b.Position.Z), right, normal) * CFrame.Angles(0, now * C.RingSpin, 0)
		r.ringStroke.Thickness = 8 + pulse * 6 + flash * 30
		r.ringStroke.Transparency = if ground then 0.15 * pulse else 1 - flash
		r.ringGui.Brightness = 2.5 + pulse * 1.5 + flash * 4
		r.beam.Width0 = C.BeamWidth * (0.9 + 0.2 * pulse)
	end
	r.beam.Enabled = ground
	-- PICK UP: only for someone who could (in that bomb's match or practice room, not carrying it).
	local canGrab = if b.Name == "PracticeBomb" then State.inPractice() else State.inMatch()
	r.label.AlwaysOnTop = presses
	r.label.Enabled = ground and not popping and canGrab and BombVisuals.myCarriedBomb() == nil
	if flash <= 0 then
		r.flashAt = nil
	end
end

----------------------------------------------------------------------------
-- Without shields, carriers keep their old arcs and flickering rim. ShieldFx owns the rim otherwise.
-- (A head marker was here until 2026-12-12; it sat a little off the carrier and was removed.)

type Glow = { root: BasePart, beams: { Beam }, atts: { Attachment }, nextAt: number }
local glows: { [Model]: Glow } = {}
local lastCarrierAt: { [Model]: number } = {}
local H = Config.Highlight
local rng = Random.new()

local function addGlow(model: Model)
	if Config.Bomb.ShieldHits > 0 or model == player.Character or glows[model] then
		return -- not on yourself: the arcs would flash across your own view
	end
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local g: Glow = { root = root, beams = {}, atts = {}, nextAt = 0 }
	for _ = 1, H.ArcCount do
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Name, a1.Name = "BR_Arc", "BR_Arc"
		a0.Parent, a1.Parent = root, root
		local beam = Instance.new("Beam")
		beam.Name = "BR_Arc"
		beam.Attachment0, beam.Attachment1 = a0, a1
		beam.Width0, beam.Width1 = H.ArcWidth, H.ArcWidth * 0.5
		beam.FaceCamera = true
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Segments = 8
		beam.Transparency = NumberSequence.new(0)
		beam.Parent = root
		table.insert(g.beams, beam)
		table.insert(g.atts, a0)
		table.insert(g.atts, a1)
	end
	glows[model] = g
end

local function removeGlow(model: Model)
	lastCarrierAt[model] = os.clock()
	local g = glows[model]
	if g then
		local highlight = model:FindFirstChild("SideHighlight") :: Highlight?
		if highlight then
			highlight.OutlineTransparency = 0 -- the server's value in both states, so it won't resend it
		end
		for _, b in g.beams do
			b:Destroy()
		end
		for _, a in g.atts do
			a:Destroy()
		end
		glows[model] = nil
	end
end

-- Re-roll the arcs (every ArcInterval) and flicker the highlight rim.
local function stepGlow(model: Model, g: Glow, now: number)
	local highlight = model:FindFirstChild("SideHighlight") :: Highlight?
	if highlight then
		highlight.OutlineTransparency = 0.25 + 0.25 * math.sin(now * H.PulseSpeed) + (if rng:NextNumber() < 0.08 then 0.4 else 0)
	end
	if now < g.nextAt then
		return
	end
	g.nextAt = now + H.ArcInterval
	local color = ColorSequence.new(H.ArcColor)
	local function point(): Vector3 -- on a shell around the body, so the arcs wrap round it
		local a = rng:NextNumber(0, 2 * math.pi)
		local r = rng:NextNumber(H.ArcRadius.Min, H.ArcRadius.Max)
		return Vector3.new(math.cos(a) * r, rng:NextNumber(-H.ArcHeight, H.ArcHeight), math.sin(a) * r)
	end
	for i, beam in g.beams do
		g.atts[2 * i - 1].Position = point()
		g.atts[2 * i].Position = point()
		beam.CurveSize0 = rng:NextNumber(-H.ArcCurve, H.ArcCurve)
		beam.CurveSize1 = rng:NextNumber(-H.ArcCurve, H.ArcCurve)
		beam.Color = color
		beam.Enabled = rng:NextNumber() > 0.15 -- a flicker now and then
	end
end

-- Was `model` carrying the bomb now or within `window` seconds (a K.O. drops it first)?
function BombVisuals.wasCarrier(model: Instance?, window: number): boolean
	if typeof(model) ~= "Instance" or not model:IsA("Model") then
		return false
	end
	if model:HasTag("BombCarrier") then
		return true
	end
	local at = lastCarrierAt[model]
	return at ~= nil and os.clock() - at < window
end

-- Particles in a one-off burst: fewer on low-end devices (client/Performance only thins Rate).
local function burstCount(n: number): number
	return if player:GetAttribute("LowSpec") then math.floor(n * Config.Performance.ParticleScale) else n
end

-- A carrier's body bursting into a shower of yellow-orange spark streaks.
function BombVisuals.carrierBurst(pos: Vector3)
	local anchor = fxPart("CarrierBurst", Vector3.one * 0.2, Color3.new(), Enum.Material.SmoothPlastic)
	anchor.Transparency = 1
	anchor.CFrame = CFrame.new(pos)
	anchor.Parent = folder
	local streaks = Instance.new("ParticleEmitter")
	streaks.Color = ColorSequence.new(Color3.fromRGB(255, 235, 120), C.CarrierColor)
	streaks.LightEmission = 1
	streaks.Orientation = Enum.ParticleOrientation.VelocityParallel
	streaks.Size = NumberSequence.new(0.2, 0)
	streaks.Squash = NumberSequence.new(-2)
	streaks.Lifetime = NumberRange.new(0.3, 0.7)
	streaks.Speed = NumberRange.new(25, 60)
	streaks.SpreadAngle = Vector2.new(180, 180)
	streaks.Acceleration = Vector3.new(0, -60, 0)
	streaks.Drag = 2
	streaks.Enabled = false
	streaks.Parent = anchor
	streaks:Emit(burstCount(70))
	local glow = Instance.new("ParticleEmitter")
	glow.Color = ColorSequence.new(C.CarrierColor)
	glow.LightEmission = 1
	glow.Size = NumberSequence.new(1.2, 0)
	glow.Lifetime = NumberRange.new(0.2, 0.4)
	glow.Speed = NumberRange.new(8, 20)
	glow.SpreadAngle = Vector2.new(180, 180)
	glow.Enabled = false
	glow.Parent = anchor
	glow:Emit(burstCount(25))
	task.delay(1, function()
		anchor:Destroy()
	end)
end

-- A Bomb Bash connecting (everyone sees it): a white flash at the contact, thin shock rings
-- swelling out one after another, and a burst of yellow-orange spark streaks.
function BombVisuals.bashBurst(pos: Vector3)
	local TweenService = game:GetService("TweenService")
	local flash = fxPart("BashFlash", Vector3.one * 0.8, Color3.new(1, 1, 1), Enum.Material.Neon, Enum.PartType.Ball)
	flash.CFrame = CFrame.new(pos)
	flash.Parent = folder
	TweenService:Create(flash, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.one * 4, Transparency = 1 }):Play()
	local anchor = fxPart("BashSparks", Vector3.one * 0.2, Color3.new(), Enum.Material.SmoothPlastic)
	anchor.Transparency = 1
	anchor.CFrame = CFrame.new(pos)
	anchor.Parent = folder
	for i = 1, C.ImpactRings do
		local gui = Instance.new("BillboardGui")
		gui.AlwaysOnTop = false
		gui.LightInfluence = 0
		gui.Brightness = 3
		gui.Size = UDim2.fromScale(1, 1)
		gui.Adornee = anchor
		local circle = Instance.new("Frame")
		circle.Size = UDim2.fromScale(1, 1)
		circle.BackgroundTransparency = 1
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = circle
		local stroke = Instance.new("UIStroke")
		stroke.Color = if i == 1 then Color3.new(1, 1, 1) else Palette.CoreGold
		stroke.Thickness = 3
		circle.Parent = gui
		stroke.Parent = circle
		gui.Parent = folder
		local delay = (i - 1) * 0.06
		local info = TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, delay)
		TweenService:Create(gui, info, { Size = UDim2.fromScale(5 + i * 3, 5 + i * 3) }):Play()
		TweenService:Create(stroke, info, { Transparency = 1 }):Play()
		task.delay(delay + 0.35, function()
			gui:Destroy()
		end)
	end
	local streaks = Instance.new("ParticleEmitter")
	streaks.Color = ColorSequence.new(Color3.fromRGB(255, 230, 90), C.CarrierColor)
	streaks.LightEmission = 1
	streaks.Orientation = Enum.ParticleOrientation.VelocityParallel
	streaks.Size = NumberSequence.new(0.16, 0)
	streaks.Squash = NumberSequence.new(-2.5)
	streaks.Lifetime = NumberRange.new(0.12, 0.3)
	streaks.Speed = NumberRange.new(35, 70)
	streaks.SpreadAngle = Vector2.new(180, 180)
	streaks.Enabled = false
	streaks.Parent = anchor
	streaks:Emit(burstCount(C.ImpactSparks))
	task.delay(0.6, function()
		flash:Destroy()
		anchor:Destroy()
	end)
end

----------------------------------------------------------------------------

function BombVisuals.start()
	for _, d in Workspace:GetDescendants() do
		if isBomb(d) then
			track(d :: BasePart)
		end
	end
	Workspace.DescendantAdded:Connect(function(d)
		if isBomb(d) then
			track(d :: BasePart)
		end
	end)
	Workspace.DescendantRemoving:Connect(function(d)
		if d:IsA("BasePart") and recs[d] then
			untrack(d)
		end
	end)
	for _, m in CollectionService:GetTagged("BombCarrier") do
		if m:IsA("Model") then
			addGlow(m)
		end
	end
	CollectionService:GetInstanceAddedSignal("BombCarrier"):Connect(function(m)
		if m:IsA("Model") then
			addGlow(m)
		end
	end)
	CollectionService:GetInstanceRemovedSignal("BombCarrier"):Connect(function(m)
		if m:IsA("Model") then
			removeGlow(m)
		end
	end)
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local cam = Workspace.CurrentCamera
		for _, r in recs do
			stepBomb(r, now, cam)
		end
		if Config.Bomb.ShieldHits <= 0 then
			for _, m in CollectionService:GetTagged("BombCarrier") do
				if m:IsA("Model") and not glows[m] then
					addGlow(m) -- the tag can arrive before the root part: retry until it's there
				end
			end
		end
		for m, g in glows do
			if not m.Parent or not g.root.Parent then
				removeGlow(m)
			else
				stepGlow(m, g, now)
			end
		end
		for m, at in lastCarrierAt do
			if now - at > 2 then
				lastCarrierAt[m] = nil -- only a K.O. right after the drop needs it
			end
		end
	end)
end

return BombVisuals
