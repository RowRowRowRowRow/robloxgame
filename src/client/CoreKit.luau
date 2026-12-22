--!strict
-- "Core Plate": the shared look of the Bomb Rush UI (mockup: art/ui/mockup/, shots in art/ui/mockup/shots/).
-- Every piece is drawn the way the icons are: a flat two-tone plate with a thick deep-navy outline,
-- one lighter highlight band on top and a navy lip below, cut at one 14-degree slant.
--   plate(): a slanted plate, three stacked image layers (art/ui/plates/make_plates.py):
--     ink (navy outline + lip, never tinted), fill (tinted), hi (white top band, half transparent).
--     Height classes are fixed (26, 44, 52, 92 design px); width stretches. Each layer is a left cap,
--     a stretched middle and a right cap cut from the texture with ImageRect (Roblox's 9-slice
--     stretched and cropped these full-height slices at small sizes, measured in Studio 2026-12-14).
--   panel(): a rounded, unslanted plate drawn in code (UICorner + UIStroke + lip frame) for big boxes.
-- Gold belongs to the core (fuse, coins, rewards); team colours mark sides; red only for danger.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)
local Icons = require(script.Parent.Icons)
local Screen = require(script.Parent.Screen)

local P = Config.Palette
local K = {}

K.NAVY = Color3.fromHex("151B25")
K.GUN = P.Gunmetal
K.GUN_HI = Color3.fromHex("323B4C") -- gunmetal's highlight band
K.CARD = Color3.fromHex("2B3342") -- a card sitting on a panel
K.STEEL = Color3.fromHex("414B5B")
K.DIM = Color3.fromHex("8A93A3") -- secondary text
K.LOCKED = Color3.fromHex("2A2F38")
K.WHITE = P.WarmWhite
K.GOLD = P.CoreGold
K.RED = P.DangerRed
K.ORANGE = P.Orange
K.BLUE = P.Blue
K.GREEN = P.Green
K.VIOLET = P.Violet

K.HEAVY = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic)
K.BOLD = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold, Enum.FontStyle.Normal)
K.ROUND = Font.fromEnum(Enum.Font.FredokaOne)

K.INK = 3 -- outline
K.LIP = 5 -- navy lip under every plate
K.PAD = 2 -- empty rows above a slanted plate's face (in its images)
K.TAN = math.tan(math.rad(14)) -- horizontal run per unit of height on every slant

-- Slanted plate images per face height: { ink, fill, hi, canvas width, cap } (design px; images are 2x).
local SLANTS: { [number]: { ink: string, fill: string, hi: string, w: number, cap: number } } = {
	[26] = { ink = "rbxassetid://109993045773002", fill = "rbxassetid://86337656889265", hi = "rbxassetid://105384954137058", w = 42, cap = 17 },
	[44] = { ink = "rbxassetid://124219077092914", fill = "rbxassetid://83713903901907", hi = "rbxassetid://94256761199408", w = 50, cap = 21 },
	[52] = { ink = "rbxassetid://96695065081533", fill = "rbxassetid://112054004215858", hi = "rbxassetid://88654581270595", w = 54, cap = 23 },
	[92] = { ink = "rbxassetid://99864893075940", fill = "rbxassetid://137573496395219", hi = "rbxassetid://79992094087686", w = 74, cap = 33 },
}
K.SLANT_IDS = SLANTS

-- Design reference: a 720 px tall screen. A TV is drawn bigger: as tall as a monitor, but much further away.
function K.scaleFor(gui: ScreenGui, lo: number?, hi: number?): number
	local tv = Screen.scale()
	return math.clamp(Screen.size(gui).Y / 720 * tv, lo or 0.62, (hi or 1.3) * tv)
end

function K.box(parent: Instance, name: string, color: Color3?, transparency: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color or K.GUN
	f.BackgroundTransparency = if color then (transparency or 0) else 1
	f.Parent = parent
	return f
end

function K.at(f: GuiObject, x: number, y: number, w: number, h: number): GuiObject
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(w, h)
	return f
end

function K.corner(f: GuiObject, r: number?): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = if r then UDim.new(0, r) else UDim.new(1, 0)
	c.Parent = f
	return c
end

function K.stroke(f: GuiObject, color: Color3, thickness: number, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.Parent = f
	return s
end

-- A label. `outline` gives it a navy text outline (for numbers over the world).
function K.text(parent: Instance, name: string, font: Font, size: number, color: Color3, outline: number?): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.FontFace = font
	t.TextSize = size
	t.TextColor3 = color
	t.Text = ""
	t.Size = UDim2.fromScale(1, 1)
	t.Parent = parent
	if outline then
		local s = Instance.new("UIStroke")
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		s.Color = K.NAVY
		s.Thickness = outline
		s.LineJoinMode = Enum.LineJoinMode.Round
		s.Parent = t
	end
	return t
end

function K.icon(parent: Instance, name: string, size: number, pos: UDim2?, anchor: Vector2?): ImageLabel
	local im = Icons.image(parent, name, size, pos, anchor)
	im.ZIndex = 3
	return im
end

-- An invisible full-size button over a piece, for clicks and taps.
function K.hit(parent: GuiObject, name: string): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.BackgroundTransparency = 1
	b.Text = ""
	b.Size = UDim2.fromScale(1, 1)
	b.ZIndex = 8
	b.AutoButtonColor = false
	b.Parent = parent
	return b
end

-- Keep a gamepad's selection inside an open panel: past its last row the highlight jumped to whatever lay behind it
-- (AFK, for one). `up`: whether it may leave at the top.
function K.keepSelection(f: GuiObject, up: boolean?)
	f.SelectionGroup = true
	f.SelectionBehaviorUp = if up then Enum.SelectionBehavior.Escape else Enum.SelectionBehavior.Stop
	f.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	f.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
	f.SelectionBehaviorRight = Enum.SelectionBehavior.Stop
end

-- How see-through the highlight band is on a fill colour: lighter fills take a stronger band.
local function hiTransparency(c: Color3): number
	local lum = 0.3 * c.R + 0.59 * c.G + 0.11 * c.B
	return math.clamp(0.95 - lum * 0.55, 0.45, 0.9)
end
K.hiTransparency = hiTransparency

-- Slanted plates ---------------------------------------------------------------------------------

export type Plate = {
	root: Frame, -- the whole canvas: w x (PAD + h + LIP)
	ink: Frame, -- each layer holds three ImageLabels (left cap, middle, right cap)
	fill: Frame,
	hi: Frame,
	face: Frame, -- content area over the face (unslanted box; keep text inside the middle)
	h: number,
	color: Color3?, -- as last painted
	band: number?,
}

-- One layer: left cap, stretched middle, right cap, each a crop of the 2x texture.
local function sliced(parent: Instance, name: string, id: string, s: { w: number, cap: number }, h: number, z: number): Frame
	local layer = K.box(parent, name)
	layer.Size = UDim2.fromScale(1, 1)
	layer.ZIndex = z
	local hpx = (K.PAD + h + K.LIP) * 2
	local function piece(pname: string, rx: number, rw: number, pos: UDim2, size: UDim2)
		local im = Instance.new("ImageLabel")
		im.Name = pname
		im.BackgroundTransparency = 1
		im.Image = id
		im.ScaleType = Enum.ScaleType.Stretch
		im.ImageRectOffset = Vector2.new(rx, 0)
		im.ImageRectSize = Vector2.new(rw, hpx)
		im.Position = pos
		im.Size = size
		im.ZIndex = z
		im.Parent = layer
	end
	local mid = (s.w - 2 * s.cap) * 2
	piece("L", 0, s.cap * 2, UDim2.new(), UDim2.new(0, s.cap, 1, 0))
	-- The middle overlaps each cap by half a pixel so no gap shows when scaled; not on the see-through
	-- highlight, where the overlap would draw as a brighter line.
	local over = if name == "Hi" then 0 else 0.5
	piece("M", s.cap * 2 + 1, mid - 2, UDim2.new(0, s.cap - over, 0, 0), UDim2.new(1, -2 * s.cap + 2 * over, 1, 0))
	piece("R", (s.w - s.cap) * 2, s.cap * 2, UDim2.new(1, -s.cap, 0, 0), UDim2.new(0, s.cap, 1, 0))
	return layer
end

local function layerSet(layer: Frame, color: Color3?, transparency: number?)
	for _, im in layer:GetChildren() do
		if im:IsA("ImageLabel") then
			if color then
				im.ImageColor3 = color
			end
			if transparency then
				im.ImageTransparency = transparency
			end
		end
	end
end

-- A slanted plate `w` wide with a face `h` tall (26, 44, 52 or 92), its face's top-left at (x, y).
function K.plate(parent: Instance, name: string, x: number, y: number, w: number, h: number, color: Color3?): Plate
	local s = SLANTS[h]
	assert(s, "CoreKit.plate: no slant images for height " .. tostring(h))
	local root = K.box(parent, name)
	K.at(root, x, y - K.PAD, math.max(w, s.cap * 2 + 2), K.PAD + h + K.LIP)
	local ink = sliced(root, "Ink", s.ink, s, h, 1)
	local fill = sliced(root, "Fill", s.fill, s, h, 1)
	local hi = sliced(root, "Hi", s.hi, s, h, 1)
	local face = K.box(root, "Face")
	K.at(face, 0, K.PAD, w, h)
	face.ZIndex = 2
	local p: Plate = { root = root, ink = ink, fill = fill, hi = hi, face = face, h = h }
	K.paint(p, color or K.GUN)
	return p
end

function K.paint(p: Plate, color: Color3, band: number?)
	if p.color == color and p.band == band then
		return -- the HUD paints every frame; most frames nothing changed
	end
	p.color, p.band = color, band
	layerSet(p.fill, color, nil)
	layerSet(p.hi, nil, band or hiTransparency(color))
end

-- Fade a whole plate (0 = solid, 1 = gone), keeping its highlight band in proportion.
function K.fade(p: Plate, t: number)
	layerSet(p.ink, nil, t)
	layerSet(p.fill, nil, t)
end

-- Rounded panels -----------------------------------------------------------------------------------

export type Panel = { root: Frame, face: Frame, lip: Frame, lipStroke: UIStroke, stroke: UIStroke, gradient: UIGradient }

-- A rounded plate: navy lip under a face with a navy outline and a highlight band `band` px tall.
function K.panel(parent: Instance, name: string, x: number, y: number, w: number, h: number, color: Color3?, radius: number?, band: number?): Panel
	local r = radius or 12
	local root = K.box(parent, name)
	K.at(root, x, y, w, h + K.LIP)
	local lip = K.box(root, "Lip", K.NAVY)
	K.at(lip, 0, K.LIP, w, h)
	K.corner(lip, r)
	local lipStroke = K.stroke(lip, K.NAVY, K.INK)
	local face = K.box(root, "Face", Color3.new(1, 1, 1))
	K.at(face, 0, 0, w, h)
	K.corner(face, r)
	local stroke = K.stroke(face, K.NAVY, K.INK)
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Parent = face
	local pn: Panel = { root = root, face = face, lip = lip, lipStroke = lipStroke, stroke = stroke, gradient = g }
	K.panelColor(pn, color or K.GUN, band or 8)
	return pn
end

-- Repaint a panel: `color` below a lighter band `band` px tall (0 = flat).
function K.panelColor(pn: Panel, color: Color3, band: number?, hiColor: Color3?)
	local h = math.max(pn.face.AbsoluteSize.Y, pn.face.Size.Y.Offset, 1)
	local k = math.clamp((band or 8) / h, 0, 0.98)
	local top = hiColor or color:Lerp(Color3.new(1, 1, 1), if color == K.GUN then 0.07 else 0.3)
	if k <= 0 then
		pn.gradient.Color = ColorSequence.new(color)
	else
		pn.gradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, top),
			ColorSequenceKeypoint.new(k, top),
			ColorSequenceKeypoint.new(math.min(k + 0.001, 0.999), color),
			ColorSequenceKeypoint.new(1, color),
		})
	end
end

-- A row of skewed progress cells (quests, XP). Returns the cells to colour.
function K.cells(parent: Instance, x: number, y: number, w: number, h: number, n: number, gap: number?): { Frame }
	local g = gap or 4
	local cw = (w - (n - 1) * g) / n
	local out = {}
	for i = 1, n do
		local c = K.box(parent, "Cell" .. i, K.NAVY)
		K.at(c, x + (i - 1) * (cw + g), y, cw, h)
		K.corner(c, 2)
		table.insert(out, c)
	end
	return out
end

-- A small slanted navy tag with text (SCORE, YOUR PICK, tiers). Returns the plate and its label.
function K.tag(parent: Instance, name: string, x: number, y: number, w: number, text: string, color: Color3?, ink: Color3?): (Plate, TextLabel)
	local p = K.plate(parent, name, x, y, w, 26, color or K.NAVY)
	local t = K.text(p.face, "Text", K.HEAVY, 13, ink or K.WHITE)
	t.Text = text
	return p, t
end

-- Team/mode colours for a vote mode.
function K.modeColors(mode: string): { Color3 }
	local def = Config.Modes[mode]
	if def and def.teams then
		local out = {}
		for _, team in def.teams do
			local c = (P :: any)[team]
			table.insert(out, if typeof(c) == "Color3" then c else K.WHITE)
		end
		return out
	end
	return { K.VIOLET }
end

return K
