--!strict
-- Shared pieces for Claude's two UI versions (UiToybox, UiJumbotron). Both follow the game's own UI
-- language (MenuUi, ProgressUi, RoundStats): rounded gunmetal panels, coloured outlines, FredokaOne
-- for big text and numbers, GothamBlack/GothamBold for small text, Config.Palette colours.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)

local P = Config.Palette
local Kit = {}

Kit.P = P
Kit.GUN = P.Gunmetal
Kit.DEEP = P.Gunmetal:Lerp(Color3.new(0, 0, 0), 0.35) -- screen glass, lips
Kit.STEEL = P.Gunmetal:Lerp(P.WarmWhite, 0.25)
Kit.DIM = P.Gunmetal:Lerp(P.WarmWhite, 0.5)
Kit.WHITE = P.WarmWhite
Kit.GOLD = P.CoreGold
Kit.RED = P.DangerRed

-- Design reference: a 720 px tall screen. Never shrink below 0.75 so text stays readable.
function Kit.scaleFor(gui: ScreenGui): number
	return math.clamp(gui.AbsoluteSize.Y / 720, 0.75, 1.25)
end

function Kit.box(parent: Instance, name: string, color: Color3?, transparency: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color or P.Gunmetal
	f.BackgroundTransparency = if color then (transparency or 0) else 1
	f.Parent = parent
	return f
end

function Kit.at(f: GuiObject, x: number, y: number, w: number, h: number): GuiObject
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(w, h)
	return f
end

function Kit.corner(f: GuiObject, r: number?): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = if r then UDim.new(0, r) else UDim.new(1, 0)
	c.Parent = f
	return c
end

function Kit.stroke(f: GuiObject, color: Color3, thickness: number, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = f
	return s
end

-- A gradient on a UIStroke or frame through several colours, evenly spaced (team-split outlines).
function Kit.gradient(parent: Instance, colors: { Color3 }, rotation: number?): UIGradient
	local g = Instance.new("UIGradient")
	local keys = {}
	if #colors == 1 then
		keys = { ColorSequenceKeypoint.new(0, colors[1]), ColorSequenceKeypoint.new(1, colors[1]) }
	else
		for i, c in colors do
			local t = (i - 1) / (#colors - 1)
			table.insert(keys, ColorSequenceKeypoint.new(t, c))
		end
	end
	g.Color = ColorSequence.new(keys)
	g.Rotation = rotation or 0
	g.Parent = parent
	return g
end

function Kit.text(parent: Instance, name: string, font: Enum.Font, size: number, color: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Font = font
	t.TextSize = size
	t.TextColor3 = color
	t.Text = ""
	t.Size = UDim2.fromScale(1, 1)
	t.Parent = parent
	return t
end

-- A dark outline on text, like the game's big FredokaOne callouts.
function Kit.outline(t: TextLabel, color: Color3?, thickness: number?)
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.Color = color or Kit.DEEP
	s.Thickness = thickness or 2
	s.Parent = t
end

function Kit.dot(parent: Instance, x: number, y: number, d: number, color: Color3): Frame
	local f = Kit.box(parent, "Dot", color)
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(d, d)
	Kit.corner(f)
	return f
end

-- A bar centred at (x, y), rotated.
function Kit.bar(parent: Instance, x: number, y: number, w: number, h: number, deg: number, color: Color3, round: boolean?): Frame
	local f = Kit.box(parent, "Bar", color)
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(w, h)
	f.Rotation = deg
	if round then
		Kit.corner(f, math.floor(math.min(w, h) / 2))
	end
	return f
end

-- Action icons drawn from frames inside a 40 x 40 box. Returns the holder and its ink parts.
function Kit.icon(parent: Instance, kind: string): (Frame, { Frame })
	local h = Kit.box(parent, kind)
	h.Size = UDim2.fromOffset(40, 40)
	local ink: { Frame } = {}
	local function add(f: Frame)
		table.insert(ink, f)
	end
	if kind == "Swing" then -- hammer
		add(Kit.bar(h, 17, 25, 6, 28, 45, Kit.WHITE, true))
		local head = Kit.bar(h, 27, 13, 24, 13, 45, Kit.WHITE)
		Kit.corner(head, 3)
		add(head)
	elseif kind == "Bash" then -- the core
		add(Kit.dot(h, 20, 22, 24, Kit.WHITE))
		add(Kit.bar(h, 30, 8, 4, 9, 35, Kit.WHITE, true))
	elseif kind == "Parry" then -- shield: a rounded crest on a point
		local top = Kit.bar(h, 20, 14, 26, 16, 0, Kit.WHITE)
		Kit.corner(top, 5)
		add(top)
		local tip = Kit.bar(h, 20, 22, 19, 19, 45, Kit.WHITE)
		Kit.corner(tip, 4)
		add(tip)
	else -- dash: two chevrons
		for _, x in { 13, 26 } do
			add(Kit.bar(h, x, 15, 5, 15, -45, Kit.WHITE, true))
			add(Kit.bar(h, x, 25, 5, 15, 45, Kit.WHITE, true))
		end
	end
	return h, ink
end

-- A small padlock (body + shackle) in a 16 x 20 box.
function Kit.padlock(parent: Instance): (Frame, Frame, UIStroke)
	local lock = Kit.box(parent, "Lock")
	lock.Size = UDim2.fromOffset(16, 20)
	local body = Kit.box(lock, "Body", Kit.WHITE)
	Kit.at(body, 0, 8, 16, 12)
	Kit.corner(body, 3)
	local shackle = Kit.box(lock, "Shackle")
	Kit.at(shackle, 3, 0, 10, 13)
	Kit.corner(shackle, 5)
	local s = Kit.stroke(shackle, Kit.WHITE, 2.5)
	return lock, body, s
end

-- Mode identity for the vote: colours (team dots) and a short size line.
function Kit.modeColors(mode: string): { Color3 }
	local m = (Config.Modes :: any)[mode]
	if m and m.teams then
		local out = {}
		for _, team in m.teams do
			local t = (Config.Teams :: any)[team]
			table.insert(out, if t then t.color else Kit.WHITE)
		end
		return out
	end
	return { P.Violet }
end

function Kit.modeSize(mode: string): string
	local m = (Config.Modes :: any)[mode]
	if not m or not m.teams then
		return "Every player for themselves"
	end
	local parts = {}
	for _ in m.teams do
		table.insert(parts, tostring(m.teamSize))
	end
	return table.concat(parts, " v ")
end

function Kit.modeLabel(mode: string): string
	local m = (Config.Modes :: any)[mode]
	return if m then m.label else mode
end

-- "1:42" -> "01:42" for a stable-width clock.
function Kit.clock(t: string): string
	return if string.match(t, "^%d:%d%d$") then "0" .. t else t
end

-- Fuse colour steps for a fuse of `duration` (thresholds tuned for the 12 s baseline).
function Kit.fuseColor(left: number, duration: number): Color3
	local k = math.max(duration, 0.1) / 12
	if left <= 2 * k then
		return Kit.RED
	elseif left <= 4 * k then
		return P.Orange
	end
	return Kit.GOLD
end

return Kit
