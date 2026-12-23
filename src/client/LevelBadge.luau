--!strict
-- The "LVL 12" badge beside a player's name (Nameplates) and the lettering for a level elsewhere (`letter`). The
-- look grows at each milestone in Config.LevelStyles: its own font and colours first, then a plate, a passing
-- sheen, a pulsing edge, side fins, sparks and a crown. Drawn in code; `step` animates it. `show` puts any other
-- words in the same dress (the [OWNER] and [ADMIN] tags, Config.RoleStyles).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local ProgressRules = require(Shared.Rules.ProgressRules)

type Style = typeof(Config.LevelStyles[1])
type Spark = { frame: Frame, x: number, delay: number }
type Badge = {
	root: Frame, plate: Frame, back: UIGradient, edge: UIStroke, edgeColor: UIGradient, halo: UIStroke,
	label: TextLabel, ink: UIStroke, fill: UIGradient, sheen: Frame, shine: UIGradient,
	extras: { Frame }, sparks: { Spark }, tint: { UIGradient },
	height: number, text: string, compact: boolean, style: Style?, width: number,
	stopped: boolean, -- drawn at rest already
}

local LevelBadge = {}

LevelBadge.HEIGHT = 24
local HEIGHT = LevelBadge.HEIGHT
local INK = Color3.fromHex("151B25")
local WHITE = Color3.new(1, 1, 1)
local styles: { Style } = Config.LevelStyles

function LevelBadge.style(level: number): Style
	return styles[ProgressRules.milestone(styles, level)]
end

local function cycles(style: Style): boolean
	return style.rainbow or style.loop ~= nil
end

-- The cycling colours from one end of the badge to the other, moved along by `offset` (1: once round).
local function cycle(style: Style, offset: number): ColorSequence
	local keys, loop = {}, style.loop
	for i = 0, 6 do
		local at = (offset + i / 6) % 1
		local color = Color3.fromHSV(at, 0.62, 1)
		if loop then
			local x = at * #loop
			local n = math.floor(x)
			color = loop[n % #loop + 1]:Lerp(loop[(n + 1) % #loop + 1], x - n)
		end
		table.insert(keys, ColorSequenceKeypoint.new(i / 6, color))
	end
	return ColorSequence.new(keys)
end

local function colours(style: Style): ColorSequence
	return if cycles(style) then cycle(style, 0) else ColorSequence.new(style.from, style.to)
end

local function face(style: Style): Font
	local f = Font.fromEnum(style.font)
	if style.heavy then
		f.Weight = Enum.FontWeight.Heavy
	end
	if style.italic then
		f.Style = Enum.FontStyle.Italic
	end
	return f
end

-- A level's font and colours on an ordinary label, whose own text colour it replaces.
function LevelBadge.letter(label: TextLabel, level: number)
	local style = LevelBadge.style(level)
	label.FontFace = face(style)
	label.TextColor3 = WHITE
	local fill = label:FindFirstChild("LevelFill") :: UIGradient?
	if not fill then
		local g = Instance.new("UIGradient")
		g.Name, g.Rotation, g.Parent = "LevelFill", 90, label
		fill = g
	end
	(fill :: UIGradient).Rotation = if cycles(style) then 0 else 90;
	(fill :: UIGradient).Color = colours(style)
end

local function box(parent: Instance, name: string, size: UDim2, position: UDim2, z: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BorderSizePixel = 0
	f.BackgroundColor3 = WHITE
	f.Size, f.Position, f.ZIndex = size, position, z
	f.Parent = parent
	return f
end

local function corner(parent: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = parent
end

local function stroke(parent: Instance, thickness: number, color: Color3): UIStroke
	local s = Instance.new("UIStroke")
	s.Thickness, s.Color = thickness, color
	s.Parent = parent
	return s
end

local function gradient(parent: Instance, rotation: number): UIGradient
	local g = Instance.new("UIGradient")
	g.Rotation = rotation
	g.Parent = parent
	return g
end

function LevelBadge.new(parent: Instance, height: number?): Badge
	local tall = height or HEIGHT
	local root = Instance.new("Frame")
	root.Name = "Level"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromOffset(0, tall)
	root.Visible = false
	root.Parent = parent
	local plate = box(root, "Plate", UDim2.fromScale(1, 1), UDim2.fromScale(0.5, 0.5), 2)
	corner(plate, 7)
	local edge = stroke(plate, 2, WHITE)
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local glow = box(root, "Halo", UDim2.fromScale(1, 1), UDim2.fromScale(0.5, 0.5), 1)
	glow.BackgroundTransparency = 1
	corner(glow, 8)
	local halo = stroke(glow, 6, WHITE)
	halo.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local sheen = box(plate, "Sheen", UDim2.fromScale(1, 1), UDim2.fromScale(0.5, 0.5), 3)
	corner(sheen, 7)
	local shine = gradient(sheen, 20)
	shine.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 1), NumberSequenceKeypoint.new(0.5, 0.35),
		NumberSequenceKeypoint.new(0.6, 1), NumberSequenceKeypoint.new(1, 1),
	})
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.TextColor3 = WHITE
	label.ZIndex = 4
	label.Parent = plate
	return {
		root = root, plate = plate, back = gradient(plate, 90), edge = edge, edgeColor = gradient(edge, 0), halo = halo,
		label = label, ink = stroke(label, 2, INK), fill = gradient(label, 90), sheen = sheen, shine = shine,
		extras = {}, sparks = {}, tint = {}, height = tall, text = "", compact = false, style = nil, width = 0, stopped = false,
	}
end

-- The pieces that only some styles have.
local function dress(b: Badge, style: Style, compact: boolean)
	for _, f in b.extras do
		f:Destroy()
	end
	table.clear(b.extras)
	table.clear(b.sparks)
	table.clear(b.tint)
	if compact then
		return
	end
	local function extra(name: string, size: UDim2, at: UDim2, z: number): Frame
		local f = box(b.plate, name, size, at, z)
		table.insert(b.extras, f)
		return f
	end
	for i = 1, style.fins do -- slanted bars that get shorter away from the plate
		for _, side in { -1, 1 } do
			local f = extra("Fin", UDim2.fromOffset(4, b.height - 3 - i * 5), UDim2.new((side + 1) / 2, side * (1 + i * 6), 0.5, 0), 1)
			f.Rotation = side * 16
			f.BackgroundColor3 = style.from:Lerp(style.to, i / style.fins)
			corner(f, 2)
			stroke(f, 1, INK)
			if cycles(style) then
				table.insert(b.tint, gradient(f, 90))
				f.BackgroundColor3 = WHITE
			end
		end
	end
	if style.crown then
		for i, x in { -11, 0, 11 } do
			local f = extra("Crown", UDim2.fromOffset(if i == 2 then 9 else 7, if i == 2 then 9 else 7), UDim2.new(0.5, x, 0, if i == 2 then -8 else -5), 3)
			f.Rotation = 45
			f.BackgroundColor3 = Config.Palette.CoreGold
			stroke(f, 1.5, INK)
		end
	end
	for i = 1, style.sparks do
		local f = extra("Spark", UDim2.fromOffset(4, 4), UDim2.fromScale(0.5, 0.5), 3)
		f.Rotation = 45
		f.BackgroundColor3 = style.from:Lerp(WHITE, 0.35)
		table.insert(b.sparks, { frame = f, x = (i * 0.618) % 1, delay = i / style.sparks })
	end
end

-- Show `level` (0 or nothing known: hide). compact: in a match, no fins, crown or sparks, and a smaller badge.
function LevelBadge.set(b: Badge, level: number, compact: boolean)
	if level > 0 then
		LevelBadge.show(b, LevelBadge.style(level), "LVL " .. level, compact)
	else
		LevelBadge.show(b, nil, "", compact)
	end
end

-- Show `text` in `style` (nil: hide).
function LevelBadge.show(b: Badge, style: Style?, text: string, compact: boolean)
	if b.text == text and b.compact == compact then
		return
	end
	b.text, b.compact = text, compact
	b.root.Visible = style ~= nil
	if not style then
		return
	end
	b.label.Text = text
	dress(b, style, compact)
	b.style = style
	b.label.FontFace = face(style)
	b.label.TextSize = if compact then math.min(style.size, 17) else style.size
	b.fill.Rotation = if cycles(style) then 0 else 90
	b.fill.Color = colours(style)
	b.edgeColor.Color = colours(style)
	b.halo.Color = style.from
	b.halo.Transparency = 1
	b.halo.Enabled = style.pulse and not compact
	b.edge.Enabled = style.plate
	b.plate.BackgroundTransparency = if style.plate then 0 else 1
	b.back.Color = ColorSequence.new(style.back:Lerp(WHITE, 0.12), style.back)
	b.sheen.Visible = style.sheen
	b.shine.Offset = Vector2.new(-1, 0)
	b.width, b.stopped = 0, false -- measure and draw again
end

-- Fit the plate to its text, and move what moves. still: reduced motion, or too far away to notice.
function LevelBadge.step(b: Badge, now: number, still: boolean)
	local style = b.style
	if not style or not b.root.Visible then
		return
	end
	-- TextBounds are in screen pixels: undo any UIScale above the badge, and ignore its rounding.
	local tall = b.root.AbsoluteSize.Y
	local width = math.ceil(b.label.TextBounds.X * (if tall > 0 then b.height / tall else 1)) + (if style.plate then 16 else 4)
	if math.abs(width - b.width) > 3 then
		b.width = width
		local side = if style.fins > 0 and not b.compact then 2 * (5 + style.fins * 6) else 0
		b.root.Size = UDim2.fromOffset(width + side, b.height)
		-- The root also holds the fins, which hang outside the plate's edges.
		b.plate.Size = UDim2.new(1, -side, 1, 0)
		local halo = b.halo.Parent :: Frame
		halo.Size = b.plate.Size
	end
	if still and b.stopped then
		return
	end
	b.stopped = still
	if cycles(style) then
		local c = cycle(style, if still then 0 else -now * 0.25)
		b.fill.Color, b.edgeColor.Color = c, c
		for _, g in b.tint do
			g.Color = c
		end
	elseif style.pulse and not still then
		b.edgeColor.Offset = Vector2.new(math.sin(now * 2) * 0.5, 0)
	end
	b.sheen.Visible = style.sheen and not still
	b.shine.Offset = Vector2.new((now % 2.8) / 0.9 * 2 - 1, 0) -- crosses in 0.9 s, then waits
	b.halo.Transparency = if still then 0.8 else 0.78 + 0.14 * math.sin(now * 3.2)
	for _, s in b.sparks do
		local t = (now * 0.7 + s.delay) % 1
		s.frame.Visible = not still
		s.frame.Position = UDim2.new(s.x, math.sin((t + s.delay) * 9) * 3, 0.5, 8 - t * 32)
		s.frame.BackgroundTransparency = math.max(0, t * 1.6 - 0.6)
	end
end

return LevelBadge
