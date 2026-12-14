--!strict
-- Concept C "Hybrid Sports Arcade" match HUD, Claude's version (see HudView for the data, and
-- docs/references/hud/ for the brief and target image). Draw-only: Hud.luau builds a View every
-- frame and calls update(). Every Instance is made in mount(); update() only sets properties.
--
-- Slanted shapes are Frames cut by UIGradients with a hard transparency step, so every edge in the
-- HUD shares one slant (SLANT). Measured in Studio: UIGradient rotates in pixel space through the
-- frame's centre, and its 0..1 range spans the centre line clipped to the box,
-- L = min(W / cos r, H / sin r). Long panels therefore need end caps (panel); narrow ones can be
-- cut by one gradient (sliver).

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)
local ChatClear = require(script.Parent.ChatClear)
local HudView = require(script.Parent.HudView)

local P = Config.Palette
local NAVY = Color3.fromHex("151B25")
local GUN = P.Gunmetal
local STEEL = Color3.fromHex("414B5B")
local CHARCOAL = Color3.fromHex("2A2F38")
local YELLOW = Color3.fromHex("FFD447")
local RED = Color3.fromHex("FF414D")
local CYAN = P.Blue
local WHITE = P.WarmWhite

local REF_H = 941 -- the reference image's height: design units are its pixels
local SLANT = 0.34 -- horizontal run per unit of height on every slanted edge (about 19 degrees)

local HEAVY = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic)
local BOLD = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold, Enum.FontStyle.Normal)

local HudClaude = {}

-- Shapes ------------------------------------------------------------------------------------------

-- One end of a slanted panel: a frame exactly `s` x `h` whose own diagonal ("/", bottom-left to
-- top-right) is the edge. UIGradient rotates in pixel space through the frame's centre, and its
-- 0..1 range spans the centre line clipped to the box, so the 0.5 step is that diagonal. (A single
-- gradient can't cut both ends of a long panel: for a wide frame the range is only about H / sin.)
local function capCut(cap: GuiObject, s: number, h: number, keepRight: boolean)
	local g = cap:FindFirstChildOfClass("UIGradient") or Instance.new("UIGradient")
	g.Rotation = math.deg(math.atan(s / math.max(h, 0.01)))
	local a, b = if keepRight then 1 else 0, if keepRight then 0 else 1
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, a),
		NumberSequenceKeypoint.new(0.497, a),
		NumberSequenceKeypoint.new(0.503, b),
		NumberSequenceKeypoint.new(1, b),
	})
	g.Parent = cap
end

-- A narrow parallelogram (a racing stripe): one frame, both edges cut by one gradient. Only for
-- shapes narrower than about their own slant run, where both cuts fall inside the 0..1 range.
local function sliverCut(f: GuiObject, v: number, h: number)
	local s = h * SLANT
	local w = v + s
	local r = math.atan(s / h)
	local c = math.cos(r)
	local length = math.min(w / c, h / math.sin(r))
	local t1 = 0.5 - (v / 2) * c / length
	local t2 = 1 - t1
	local g = Instance.new("UIGradient")
	g.Rotation = math.deg(r)
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(t1 - 0.004, 1),
		NumberSequenceKeypoint.new(t1 + 0.004, 0),
		NumberSequenceKeypoint.new(t2 - 0.004, 0),
		NumberSequenceKeypoint.new(t2 + 0.004, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	g.Parent = f
end

local function frame(parent: Instance, name: string, color: Color3, transparency: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency or 0
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

-- Lays out a panel's three pieces for a visible mid-height width `v` and height `h`.
local function shape(f: Frame, v: number, h: number)
	local s = h * SLANT
	f.Size = UDim2.fromOffset(v + s, h)
	local capL = f:FindFirstChild("CapL") :: Frame
	local mid = f:FindFirstChild("Mid") :: Frame
	local capR = f:FindFirstChild("CapR") :: Frame
	capL.Size = UDim2.fromOffset(s, h)
	capCut(capL, s, h, true)
	mid.Position = UDim2.fromOffset(s - 1, 0)
	mid.Size = UDim2.fromOffset(math.max(0, v - s + 2), h)
	capR.Position = UDim2.fromOffset(v, 0)
	capR.Size = UDim2.fromOffset(s, h)
	capCut(capR, s, h, false)
end

-- A slanted panel (a parallelogram leaning right) whose visible span at mid-height is [x, x + v]
-- (design units), height h: a container holding two end caps and a middle rectangle. Colour it with
-- paint(); put its contents in the container (they draw above the pieces).
local function panel(parent: Instance, name: string, x: number, y: number, v: number, h: number, color: Color3, transparency: number?): Frame
	local s = h * SLANT
	local f = frame(parent, name, color, 1)
	f.Position = UDim2.fromOffset(x - s / 2, y)
	for _, piece in { "CapL", "Mid", "CapR" } do
		local pf = frame(f, piece, color, transparency)
		pf.ZIndex = 0
	end
	shape(f, v, h)
	return f
end

-- A racing stripe: visible mid-height span [x, x + v], v smaller than h * SLANT.
local function sliver(parent: Instance, x: number, y: number, v: number, h: number, color: Color3): Frame
	local s = h * SLANT
	local f = frame(parent, "Stripe", color)
	f.Position = UDim2.fromOffset(x - s / 2, y)
	f.Size = UDim2.fromOffset(v + s, h)
	sliverCut(f, v, h)
	return f
end

local function paint(f: Frame, color: Color3)
	if f.Name == "Stripe" then
		f.BackgroundColor3 = color
		return
	end
	for _, piece in f:GetChildren() do
		if piece:IsA("Frame") and (piece.Name == "CapL" or piece.Name == "Mid" or piece.Name == "CapR") then
			piece.BackgroundColor3 = color
		end
	end
end

local function text(parent: Instance, name: string, font: Font, size: number, color: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.FontFace = font
	t.TextSize = size
	t.TextColor3 = color
	t.Text = ""
	t.Parent = parent
	return t
end

local function round(f: GuiObject, radius: UDim?)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius or UDim.new(1, 0)
	c.Parent = f
end

-- A bar centred at (x, y) in its parent, rotated `deg`.
local function bar(parent: Instance, x: number, y: number, w: number, h: number, deg: number, color: Color3): Frame
	local f = frame(parent, "Bar", color)
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(w, h)
	f.Rotation = deg
	return f
end

-- Design-unit scale for the current screen height.
local function baseScale(gui: ScreenGui): number
	return math.clamp(gui.AbsoluteSize.Y / REF_H * 1.08, 0.55, 1.15)
end

local function fmtFuse(left: number): string
	return ("%.1f"):format(math.max(0, math.floor(left * 10) / 10))
end

-- State -------------------------------------------------------------------------------------------

type Wing = { root: Frame, name: TextLabel, score: TextLabel, mine: Frame }
type Tile = {
	root: Frame,
	body: Frame,
	fill: Frame,
	fillH: number,
	ink: { GuiObject },
	title: TextLabel,
	key: TextLabel,
	secs: TextLabel,
	lock: Frame,
	shackle: UIStroke,
	icons: { [string]: Frame },
	scale: UIScale,
	lastState: string,
	popAt: number,
}
type Marker = { root: Frame }

local root: Frame
local gui: ScreenGui
local ribbon: Frame
local ribbonScale: UIScale
local ribbonWidth = 0
local layout2: Frame
local layout4: Frame
local wings2: { Wing } = {}
local wings4: { Wing } = {}
local stripes2: { Frame } = {}
local clock2: TextLabel
local clock4: TextLabel
local chip: Frame
local chipScale: UIScale
local chipText: TextLabel
local chipTime: TextLabel
local chipDot: Frame
local hint: TextLabel
local fuseBox: Frame
local fuseScale: UIScale
local fuseNum: TextLabel
local fuseWarn: Frame
local segs: { { back: Frame, fill: Frame } } = {}
local tilesRow: Frame
local tilesScale: UIScale
local tiles: { [string]: Tile } = {}
local markers: { Marker } = {}

-- Score ribbon ------------------------------------------------------------------------------------

local RIB_H = 54
local function wing(parent: Instance, x: number, v: number, nameLeft: boolean, nameSize: number, scoreSize: number): Wing
	local w = panel(parent, "Wing", x, 0, v, RIB_H, GUN)
	local s = RIB_H * SLANT
	local name = text(w, "Name", HEAVY, nameSize, WHITE)
	local score = text(w, "Score", HEAVY, scoreSize, WHITE)
	name.TextTruncate = Enum.TextTruncate.AtEnd
	local scoreW = scoreSize * 1.4
	local inner = v - scoreW - 18
	if nameLeft then
		name.Position = UDim2.fromOffset(s / 2 + 14, 0)
		name.Size = UDim2.fromOffset(inner - 6, RIB_H)
		name.TextXAlignment = Enum.TextXAlignment.Left
		score.Position = UDim2.fromOffset(s / 2 + v - scoreW - 8, 0)
		score.TextXAlignment = Enum.TextXAlignment.Right
	else
		score.Position = UDim2.fromOffset(s / 2 + 8, 0)
		score.TextXAlignment = Enum.TextXAlignment.Left
		name.Position = UDim2.fromOffset(s / 2 + scoreW + 16, 0)
		name.Size = UDim2.fromOffset(inner - 6, RIB_H)
		name.TextXAlignment = Enum.TextXAlignment.Right
	end
	score.Size = UDim2.fromOffset(scoreW, RIB_H)
	-- Your side: a warm-white rule under the wing (not colour alone).
	local mine = panel(parent, "Mine", x + 6, RIB_H + 3, v - 12, 4, WHITE)
	mine.Visible = false
	return { root = w, name = name, score = score, mine = mine }
end

local function clockPanel(parent: Instance, x: number, v: number): TextLabel
	local c = panel(parent, "Clock", x, -3, v, RIB_H + 6, NAVY)
	local t = text(c, "Time", HEAVY, 40, WHITE)
	local s = (RIB_H + 6) * SLANT
	t.Position = UDim2.fromOffset(s / 2, 0)
	t.Size = UDim2.fromOffset(v, RIB_H + 6)
	t.TextScaled = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 40
	limit.Parent = t
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 9), UDim.new(0, 9)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
	pad.Parent = t
	return t
end

local function buildRibbon(parent: Instance)
	ribbon = frame(parent, "ScoreRibbon", NAVY, 1)
	ribbon.AnchorPoint = Vector2.new(0.5, 0)
	ribbonScale = Instance.new("UIScale")
	ribbonScale.Parent = ribbon

	-- Two sides: stripes, wing, clock, wing, stripes (mid-height spans, design units).
	layout2 = frame(ribbon, "Two", NAVY, 1)
	layout2.Size = UDim2.fromScale(1, 1)
	local x = 0
	local function step(v: number, gap: number): number
		local at = x
		x += v + gap
		return at
	end
	table.insert(stripes2, sliver(layout2, step(7, 5), 6, 7, RIB_H - 12, CYAN))
	table.insert(stripes2, sliver(layout2, step(7, 7), 0, 7, RIB_H, CYAN))
	table.insert(wings2, wing(layout2, step(236, 4), 236, true, 30, 40))
	clock2 = clockPanel(layout2, step(150, 4), 150)
	table.insert(wings2, wing(layout2, step(236, 7), 236, false, 30, 40))
	table.insert(stripes2, sliver(layout2, step(7, 5), 0, 7, RIB_H, CYAN))
	table.insert(stripes2, sliver(layout2, step(7, 0), 6, 7, RIB_H - 12, CYAN))
	ribbonWidth = x + RIB_H * SLANT

	-- Four teams: four compact wings around the clock.
	layout4 = frame(ribbon, "Four", NAVY, 1)
	layout4.Size = UDim2.fromScale(1, 1)
	x = (ribbonWidth - RIB_H * SLANT - (4 * 128 + 140 + 4 * 4)) / 2
	table.insert(wings4, wing(layout4, step(128, 4), 128, true, 20, 34))
	table.insert(wings4, wing(layout4, step(128, 4), 128, true, 20, 34))
	clock4 = clockPanel(layout4, step(140, 4), 140)
	table.insert(wings4, wing(layout4, step(128, 4), 128, false, 20, 34))
	table.insert(wings4, wing(layout4, step(128, 0), 128, false, 20, 34))

	ribbon.Size = UDim2.fromOffset(ribbonWidth, RIB_H + 8)
end

local function setWing(w: Wing, name: string, score: number, color: Color3, mine: boolean)
	paint(w.root, color:Lerp(NAVY, 0.18))
	w.name.Text = string.upper(name)
	w.score.Text = tostring(score)
	w.mine.Visible = mine
end

-- FFA: your score against the leader (or, when you lead, the nearest challenger; "TIED" on a tie).
local function ffaPair(scores: { HudView.Score }): (HudView.Score?, HudView.Score?, string)
	local me: HudView.Score? = nil
	local best: HudView.Score? = nil
	for _, s in scores do
		if s.mine then
			me = s
		elseif not best or s.score > best.score then
			best = s
		end
	end
	if not me then
		return nil, nil, ""
	end
	if not best then
		return me, nil, ""
	end
	local tag = if best.score > me.score then "LEADER" elseif best.score == me.score then "TIED" else "NEXT"
	return me, best, tag
end

local function paintStripes(left: Color3, right: Color3)
	paint(stripes2[1], left)
	paint(stripes2[2], left)
	paint(stripes2[3], right)
	paint(stripes2[4], right)
end

-- "1:42" -> "01:42" (stable width, like the reference); other clock text as is.
local function clockText(t: string): string
	return if string.match(t, "^%d:%d%d$") then "0" .. t else t
end

local function updateRibbon(view: HudView.View)
	local n = #view.scores
	ribbon.Visible = view.active and n > 0
	if not ribbon.Visible then
		return
	end
	local four = not view.ffa and n > 2
	layout2.Visible = not four
	layout4.Visible = four
	if four then
		clock4.Text = clockText(view.clock)
		for i, w in wings4 do
			local s = view.scores[i]
			w.root.Visible = s ~= nil
			w.mine.Visible = false
			if s then
				setWing(w, s.label, s.score, s.color, s.mine)
			end
		end
	elseif view.ffa then
		clock2.Text = clockText(view.clock)
		local me, other, tag = ffaPair(view.scores)
		if me then
			setWing(wings2[1], "YOU", me.score, me.color, true)
		end
		wings2[2].root.Visible = other ~= nil
		if other then
			setWing(wings2[2], tag .. " " .. other.label, other.score, other.color, false)
		end
		paintStripes(if me then me.color else WHITE, if other then other.color else WHITE)
	else
		clock2.Text = clockText(view.clock)
		local a, b = view.scores[1], view.scores[2]
		setWing(wings2[1], a.label, a.score, a.color, a.mine)
		wings2[2].root.Visible = b ~= nil
		if b then
			setWing(wings2[2], b.label, b.score, b.color, b.mine)
		end
		paintStripes(a.color, if b then b.color else WHITE)
	end
	local base = baseScale(gui)
	ChatClear.place(gui, ribbon, ribbonScale, ribbonWidth, 8)
	ribbonScale.Scale = math.min(base, ribbonScale.Scale)
end

-- Possession chip and hint (non-carriers) -----------------------------------------------------------

local CHIP_V, CHIP_H = 300, 30
local function buildChip(parent: Instance)
	chip = frame(parent, "Possession", NAVY, 1)
	chip.AnchorPoint = Vector2.new(0.5, 0)
	chip.Size = UDim2.fromOffset(CHIP_V + CHIP_H * SLANT, CHIP_H + 30)
	chipScale = Instance.new("UIScale")
	chipScale.Parent = chip
	local body = panel(chip, "Body", 0, 0, CHIP_V - 70, CHIP_H, NAVY, 0.08)
	chipDot = frame(body, "Core", P.CoreGold)
	chipDot.AnchorPoint = Vector2.new(0, 0.5)
	chipDot.Position = UDim2.fromOffset(CHIP_H * SLANT / 2 + 10, CHIP_H / 2)
	chipDot.Size = UDim2.fromOffset(14, 14)
	round(chipDot)
	chipText = text(body, "Text", HEAVY, 16, WHITE)
	chipText.Position = UDim2.fromOffset(CHIP_H * SLANT / 2 + 30, 0)
	chipText.Size = UDim2.fromOffset(CHIP_V - 70 - 36, CHIP_H)
	chipText.TextXAlignment = Enum.TextXAlignment.Left
	chipText.TextTruncate = Enum.TextTruncate.AtEnd
	local tbox = panel(chip, "Time", CHIP_V - 66, 0, 66, CHIP_H, GUN, 0.05)
	chipTime = text(tbox, "Secs", HEAVY, 17, WHITE)
	chipTime.Position = UDim2.fromOffset(CHIP_H * SLANT / 2, 0)
	chipTime.Size = UDim2.fromOffset(66, CHIP_H)
	chipTime.RichText = true

	hint = text(parent, "Hint", BOLD, 15, WHITE)
	hint.AnchorPoint = Vector2.new(0.5, 0)
	hint.Size = UDim2.fromOffset(700, 20)
	hint.TextStrokeTransparency = 0.5
end

local function fuseColor(left: number, duration: number): Color3
	local k = 12 / math.max(duration, 0.1) -- thresholds are for a 12 s fuse; scale with the real one
	if left <= 2 / k then
		return RED
	elseif left <= 4 / k then
		return P.Orange
	elseif left <= 7 / k then
		return YELLOW
	end
	return WHITE
end

local function updateChip(view: HudView.View, top: number)
	local p = view.possession
	local f = view.fuse
	local show = view.active and not view.carrying and f ~= nil and (p == "team" or p == "enemy" or p == "loose")
	chip.Visible = show
	local base = baseScale(gui)
	chipScale.Scale = base
	chip.Position = UDim2.new(0.5, 0, 0, top)
	if show and f then
		if p == "loose" then
			chipText.Text = "BOMB LOOSE - GRAB IT"
			chipTime.Text = ("❚❚ %s<font size=\"12\">s</font>"):format(fmtFuse(f.left))
		else
			local who = if view.carrierName then string.upper(view.carrierName) else "?"
			chipText.Text = (if p == "team" then "TEAM: " else "ENEMY: ") .. who
			chipTime.Text = ("%s<font size=\"12\">s</font>"):format(fmtFuse(f.left))
		end
		chipText.TextColor3 = if p == "enemy" then RED:Lerp(WHITE, 0.25) else WHITE
		chipTime.TextColor3 = if p == "loose" then STEEL:Lerp(WHITE, 0.6) else fuseColor(f.left, f.duration)
	end
	hint.Visible = view.active and not view.carrying and view.hint ~= ""
	hint.Text = view.hint
	hint.Position = UDim2.new(0.5, 0, 0, top + (if show then (CHIP_H + 6) * base else 0))
end

-- Fuse ring ---------------------------------------------------------------------------------------

local RING_D, SEGMENTS = 150, 12
local TILE_V, TILE_H, TILE_GAP = 150, 92, 10
local function buildFuse(parent: Instance)
	fuseBox = frame(parent, "Fuse", NAVY, 1)
	fuseBox.AnchorPoint = Vector2.new(0.5, 0.5)
	fuseBox.Position = UDim2.fromScale(0.5, 0.675)
	fuseBox.Size = UDim2.fromOffset(RING_D, RING_D)
	fuseScale = Instance.new("UIScale")
	fuseScale.Parent = fuseBox
	local disc = frame(fuseBox, "Disc", NAVY, 0.06)
	disc.Size = UDim2.fromScale(1, 1)
	round(disc)
	local inner = frame(fuseBox, "Inner", GUN, 0.2)
	inner.AnchorPoint = Vector2.new(0.5, 0.5)
	inner.Position = UDim2.fromScale(0.5, 0.5)
	inner.Size = UDim2.fromOffset(RING_D - 52, RING_D - 52)
	round(inner)
	-- Twelve segments clockwise from twelve o'clock, each a short bar tangent to the ring.
	local r = RING_D / 2 - 12
	local arc = 2 * r * math.sin(math.rad(360 / SEGMENTS / 2 - 2.2))
	for i = 1, SEGMENTS do
		local a = math.rad((i - 0.5) * 360 / SEGMENTS)
		local back = bar(fuseBox, RING_D / 2 + r * math.sin(a), RING_D / 2 - r * math.cos(a), arc, 12, math.deg(a), STEEL)
		local fill = frame(back, "Fill", WHITE)
		fill.Size = UDim2.fromScale(1, 1)
		table.insert(segs, { back = back, fill = fill })
	end
	fuseNum = text(fuseBox, "Secs", HEAVY, 40, WHITE)
	fuseNum.Size = UDim2.fromScale(1, 1)
	fuseNum.RichText = true
	-- Under two seconds: a red "!" badge on the ring (a symbol, not colour alone).
	fuseWarn = frame(fuseBox, "Warn", RED)
	fuseWarn.AnchorPoint = Vector2.new(0.5, 0.5)
	fuseWarn.Position = UDim2.fromOffset(RING_D - 14, 16)
	fuseWarn.Size = UDim2.fromOffset(28, 28)
	round(fuseWarn)
	local bang = text(fuseWarn, "Bang", HEAVY, 22, WHITE)
	bang.Size = UDim2.fromScale(1, 1)
	bang.Text = "!"
	-- The banner under the ring.
	local bannerV, bannerH = 250, 30
	local banner = panel(fuseBox, "Banner", (RING_D - bannerV) / 2, RING_D + 6, bannerV, bannerH, NAVY, 0.04)
	local bt = text(banner, "Text", HEAVY, 19, WHITE)
	bt.Position = UDim2.fromOffset(bannerH * SLANT / 2, 0)
	bt.Size = UDim2.fromOffset(bannerV, bannerH)
	bt.Text = "YOU HAVE THE BOMB"
end

local function updateFuse(view: HudView.View)
	local f = view.fuse
	local show = view.active and view.carrying and f ~= nil
	fuseBox.Visible = show
	if not show or not f then
		return
	end
	local color = fuseColor(f.left, f.duration)
	local frac = math.clamp(f.left / math.max(f.duration, 0.1), 0, 1) * SEGMENTS
	for i, s in segs do
		local k = math.clamp(frac - (i - 1), 0, 1)
		s.fill.Visible = k > 0
		s.fill.Size = UDim2.fromScale(k, 1)
		s.fill.BackgroundColor3 = color
	end
	fuseNum.Text = ("%s<font size=\"22\">s</font>"):format(fmtFuse(f.left))
	fuseNum.TextColor3 = color
	local critical = f.left <= 2 * f.duration / 12
	fuseWarn.Visible = critical
	local pulse = if critical and not view.reducedMotion and not f.paused then 1 + 0.035 * math.abs(math.sin(view.now * 9)) else 1
	local base = baseScale(gui)
	fuseScale.Scale = base * pulse
	-- Near the reference's 67.5 % height, but always clear of the ability tiles (ring + banner).
	local screenH = gui.AbsoluteSize.Y
	local tilesTop = screenH - math.floor(screenH * 0.06) - (if tilesRow.Visible then TILE_H * base else 0)
	local y = math.min(screenH * 0.675, tilesTop - (RING_D / 2 + 6 + 30 + 12) * base)
	fuseBox.Position = UDim2.new(0.5, 0, 0, y)
end

-- Ability tiles -----------------------------------------------------------------------------------

local ICON = 44

local function icons(parent: Frame, ink: { GuiObject }): { [string]: Frame }
	local out: { [string]: Frame } = {}
	local function holder(name: string): Frame
		local h = frame(parent, name, NAVY, 1)
		h.AnchorPoint = Vector2.new(0.5, 0)
		h.Position = UDim2.new(0.5, 7, 0, 10)
		h.Size = UDim2.fromOffset(ICON, ICON)
		out[name] = h
		return h
	end
	local function add(f: GuiObject)
		table.insert(ink, f)
	end
	-- Hammer: a handle and a head.
	local hammer = holder("Swing")
	add(bar(hammer, 19, 27, 5, 32, 45, WHITE))
	add(bar(hammer, 30, 14, 26, 12, 45, WHITE))
	-- Bash (carrying): the energy core.
	local core = holder("Bash")
	local ball = bar(core, 22, 24, 26, 26, 0, WHITE)
	round(ball)
	add(ball)
	add(bar(core, 32, 9, 4, 10, 35, WHITE))
	-- Shield: a crest on a point.
	local shield = holder("Parry")
	add(bar(shield, 22, 15, 28, 16, 0, WHITE))
	add(bar(shield, 22, 23, 20, 20, 45, WHITE))
	-- Dash: two chevrons.
	local dash = holder("Dash")
	for _, x in { 15, 29 } do
		add(bar(dash, x, 16, 5, 16, -45, WHITE))
		add(bar(dash, x, 27, 5, 16, 45, WHITE))
	end
	return out
end

local function buildTile(parent: Instance, id: string, x: number): Tile
	local s = TILE_H * SLANT
	local tileRoot = frame(parent, id, NAVY, 1)
	tileRoot.Position = UDim2.fromOffset(x - s / 2, 0)
	tileRoot.Size = UDim2.fromOffset(TILE_V + s, TILE_H)
	local scale = Instance.new("UIScale")
	scale.Parent = tileRoot
	local body = panel(tileRoot, "Body", s / 2, 0, TILE_V, TILE_H, GUN, 0.04)
	-- Cooldown fill rises from the bottom: a parallelogram on the same edges, recut as it grows.
	body.ZIndex = 1
	local fill = panel(tileRoot, "Fill", s / 2, TILE_H - 1, TILE_V, 1, STEEL)
	fill.ZIndex = 2
	local ink: { GuiObject } = {}
	local content = frame(tileRoot, "Content", NAVY, 1)
	content.ZIndex = 3
	content.Position = UDim2.fromOffset(s / 2, 0)
	content.Size = UDim2.fromOffset(TILE_V, TILE_H)
	local ic = icons(content, ink)
	local title = text(content, "Title", HEAVY, 22, WHITE)
	title.Position = UDim2.fromOffset(-s / 2 + 6, TILE_H - 34)
	title.Size = UDim2.fromOffset(TILE_V, 26)
	local key = text(content, "Key", BOLD, 12, WHITE)
	key.Position = UDim2.fromOffset(TILE_H * SLANT / 2 + 4, 6)
	key.Size = UDim2.fromOffset(TILE_V - 20, 14)
	key.TextXAlignment = Enum.TextXAlignment.Right
	key.TextTransparency = 0.3
	local secs = text(content, "Secs", HEAVY, 30, WHITE)
	secs.AnchorPoint = Vector2.new(0.5, 0)
	secs.Position = UDim2.new(0.5, 6, 0, 12)
	secs.Size = UDim2.fromOffset(TILE_V, 40)
	-- Padlock: a body and a shackle, beside the icon.
	local lock = frame(content, "Lock", NAVY, 1)
	lock.Position = UDim2.new(0.5, 22, 0, 30)
	lock.Size = UDim2.fromOffset(16, 22)
	local lockBody = frame(lock, "Body", WHITE)
	lockBody.Position = UDim2.fromOffset(0, 9)
	lockBody.Size = UDim2.fromOffset(16, 13)
	round(lockBody, UDim.new(0, 3))
	local shackle = frame(lock, "Shackle", WHITE, 1)
	shackle.Position = UDim2.fromOffset(3, 0)
	shackle.Size = UDim2.fromOffset(10, 14)
	round(shackle, UDim.new(0, 5))
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2.5
	stroke.Color = WHITE
	stroke.Parent = shackle
	table.insert(ink, lockBody)
	return {
		root = tileRoot,
		body = body,
		fill = fill,
		fillH = 0,
		ink = ink,
		title = title,
		key = key,
		secs = secs,
		lock = lock,
		shackle = stroke,
		icons = ic,
		scale = scale,
		lastState = "",
		popAt = 0,
	}
end

local function buildTiles(parent: Instance)
	local s = TILE_H * SLANT
	local width = 3 * TILE_V + 2 * TILE_GAP + s
	tilesRow = frame(parent, "Abilities", NAVY, 1)
	tilesRow.AnchorPoint = Vector2.new(0.5, 1)
	tilesRow.Position = UDim2.new(0.5, 0, 1, -40)
	tilesRow.Size = UDim2.fromOffset(width, TILE_H)
	tilesScale = Instance.new("UIScale")
	tilesScale.Parent = tilesRow
	for i, id in { "Parry", "Swing", "Dash" } do -- Parry left, Swing in the middle (Rowan's pick)
		tiles[id] = buildTile(tilesRow, id, s / 2 + (i - 1) * (TILE_V + TILE_GAP))
	end
end

local function setFill(t: Tile, k: number, color: Color3)
	local h = math.floor(TILE_H * math.clamp(k, 0, 1) + 0.5)
	paint(t.fill, color)
	t.fill.Visible = h > 0
	if h ~= t.fillH and h > 0 then
		t.fillH = h
		-- A bottom strip of height h on the body's edges: its bottom-left corner is the body's.
		t.fill.Position = UDim2.fromOffset(0, TILE_H - h)
		shape(t.fill, TILE_V, h)
	end
end

local function updateTile(t: Tile, a: HudView.Ability, now: number)
	local st = a.state
	local isParry = a.id == "Parry"
	local inkColor = WHITE
	local bodyColor = GUN
	local fillK, fillColor = 0, STEEL
	t.secs.Text = ""
	if st == "ready" then
		bodyColor = if isParry then CYAN else GUN:Lerp(STEEL, 0.35)
		inkColor = if isParry then NAVY else WHITE
	elseif st == "locked" then
		bodyColor = CHARCOAL
		inkColor = Color3.fromRGB(150, 156, 166)
	elseif st == "off" then
		bodyColor = CHARCOAL
		inkColor = Color3.fromRGB(95, 100, 110)
	else -- cooldown, missed, recovering: the fill climbs back as it recovers
		bodyColor = NAVY
		inkColor = Color3.fromRGB(150, 156, 166)
		fillK = 1 - a.left / math.max(a.total, 0.05)
		fillColor = if st == "missed" then RED:Lerp(NAVY, 0.55) elseif st == "recovering" then P.Orange:Lerp(NAVY, 0.55) else STEEL
		t.secs.Text = ("%.1f"):format(a.left)
		t.secs.TextColor3 = if st == "missed" then RED else WHITE
	end
	-- Pressed: the tile pops when it goes from ready to a cooldown.
	if st ~= t.lastState then
		if t.lastState == "ready" and (st == "cooldown" or st == "missed") then
			t.popAt = now
		end
		t.lastState = st
	end
	local pop = math.max(0, 1 - (now - t.popAt) / 0.18)
	t.scale.Scale = 1 + 0.08 * pop
	paint(t.body, bodyColor:Lerp(WHITE, 0.5 * pop))
	setFill(t, fillK, fillColor)
	for _, f in t.ink do
		f.BackgroundColor3 = inkColor
	end
	t.shackle.Color = inkColor
	t.lock.Visible = st == "locked"
	t.title.TextColor3 = inkColor
	t.title.Text = if st == "missed" then "MISSED" elseif st == "off" then a.title .. " OFF" else a.title
	t.key.TextColor3 = inkColor
	t.key.Text = if st == "ready" then a.key else ""
	-- The icon: hammer, or the core while carrying (BASH); hidden behind the seconds while cooling.
	local cooling = t.secs.Text ~= ""
	for name, ic in t.icons do
		local want = if a.id == "Swing" then (if a.title == "BASH" then "Bash" else "Swing") else a.id
		ic.Visible = name == want and not cooling
	end
end

local function updateTiles(view: HudView.View)
	-- On touch the existing action buttons already show these; don't duplicate them.
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	tilesRow.Visible = view.showAbilities and not touch
	if not tilesRow.Visible then
		return
	end
	local base = baseScale(gui)
	tilesScale.Scale = base
	tilesRow.Position = UDim2.new(0.5, 0, 1, -math.floor(gui.AbsoluteSize.Y * 0.06))
	for _, a in view.abilities do
		local t = tiles[a.id]
		if t then
			updateTile(t, a, view.now)
		end
	end
end

-- Goal markers ------------------------------------------------------------------------------------

local function buildMarker(parent: Instance): Marker
	local m = frame(parent, "GoalMarker", NAVY, 1)
	m.AnchorPoint = Vector2.new(0.5, 1)
	m.Size = UDim2.fromOffset(100, 48)
	local scale = Instance.new("UIScale")
	scale.Name = "Scale"
	scale.Parent = m
	local tag = panel(m, "Tag", 18, 0, 70, 26, NAVY, 0.04)
	local t = text(tag, "Text", HEAVY, 17, WHITE)
	t.Position = UDim2.fromOffset(26 * SLANT / 2, 0)
	t.Size = UDim2.fromOffset(70, 26)
	t.Text = "SCORE"
	bar(m, 45, 37, 4, 15, -50, CYAN)
	bar(m, 55, 37, 4, 15, 50, CYAN)
	m.Visible = false
	return { root = m }
end

local function updateMarkers(view: HudView.View)
	local cam = Workspace.CurrentCamera
	local inset = GuiService:GetGuiInset()
	local screen = gui.AbsoluteSize
	local base = baseScale(gui)
	for i, m in markers do
		local pos = view.goals[i]
		local shown = false
		if pos and cam and view.carrying and view.active then
			local p, onScreen = cam:WorldToViewportPoint(pos + Vector3.new(0, 7, 0))
			if p.Z > 0 then
				local x = math.clamp(p.X - inset.X, 50, screen.X - 50)
				local y = math.clamp(p.Y - inset.Y, 120, screen.Y - 60)
				m.root.Position = UDim2.fromOffset(x, y)
				shown = true
				local s = m.root:FindFirstChild("Scale") :: UIScale
				s.Scale = base * (if onScreen then 1 else 0.8)
			end
		end
		m.root.Visible = shown
	end
end

-- Module API ----------------------------------------------------------------------------------------

function HudClaude.mount(screenGui: ScreenGui)
	gui = screenGui
	root = frame(screenGui, "HudClaude", NAVY, 1)
	root.Size = UDim2.fromScale(1, 1)
	root.Visible = false
	buildRibbon(root)
	buildChip(root)
	buildFuse(root)
	buildTiles(root)
	for _ = 1, 4 do
		table.insert(markers, buildMarker(root))
	end
end

function HudClaude.setVisible(on: boolean)
	if root and root.Visible ~= on then
		root.Visible = on
	end
end

function HudClaude.update(view: HudView.View)
	updateRibbon(view)
	local top = 8 + (RIB_H + 16) * ribbonScale.Scale
	updateChip(view, if ribbon.Visible then top else 8)
	updateFuse(view)
	updateTiles(view)
	updateMarkers(view)
end

return HudClaude
