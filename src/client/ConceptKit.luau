--!strict
-- Geometry and type shared by Circuit Broadcast and Core Workshop.
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config)
local ChatClear = require(script.Parent.ChatClear)
local P = Config.Palette
local Kit = {}
Kit.steel = P.Gunmetal:Lerp(P.WarmWhite, 0.22)
Kit.muted = P.Gunmetal:Lerp(P.WarmWhite, 0.68)
Kit.italic = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic)
Kit.bold = Font.fromEnum(Enum.Font.GothamBold)
Kit.black = Font.fromEnum(Enum.Font.GothamBlack)
Kit.round = Font.fromEnum(Enum.Font.FredokaOne)

function Kit.box(parent: Instance, name: string, x: number, y: number, w: number, h: number, color: Color3?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(w, h)
	f.BackgroundColor3 = color or P.Gunmetal
	f.BackgroundTransparency = if color then 0 else 1
	f.Parent = parent
	return f
end

function Kit.label(parent: Instance, x: number, y: number, w: number, h: number, font: Font, size: number, color: Color3, value: string): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Position = UDim2.fromOffset(x, y)
	t.Size = UDim2.fromOffset(w, h)
	t.FontFace = font
	t.TextColor3 = color
	t.Text = value
	t.TextScaled = true
	t.TextWrapped = false
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = size
	limit.Parent = t
	t.Parent = parent
	return t
end

function Kit.dot(parent: Instance, x: number, y: number, d: number, color: Color3): Frame
	local f = Kit.box(parent, "Dot", x, y, d, d, color)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = f
	return f
end

-- Cut just the end caps at their centre diagonals. The central span stays solid at any width.
function Kit.ribbon(parent: Instance, x: number, y: number, w: number, h: number, color: Color3)
	local root = Kit.box(parent, "Ribbon", x, y, w, h)
	local run = math.ceil(h * 0.25)
	local parts = { Kit.box(root, "Span", run, 0, w - 2 * run, h, color) }
	for i = 0, 1 do
		local cap = Kit.box(root, "Cut", i * (w - run), 0, run, h, color)
		local g = Instance.new("UIGradient")
		g.Rotation = math.deg(math.atan(run / h))
		g.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1 - i),
			NumberSequenceKeypoint.new(0.497, 1 - i),
			NumberSequenceKeypoint.new(0.503, i),
			NumberSequenceKeypoint.new(1, i),
		})
		g.Parent = cap
		table.insert(parts, cap)
	end
	return root, function(c: Color3)
		for _, part in parts do
			part.BackgroundColor3 = c
		end
	end
end

function Kit.plate(parent: Instance, x: number, y: number, w: number, h: number)
	local rim = Kit.box(parent, "Plate", x, y, w, h, Kit.steel)
	Kit.box(rim, "Inset", 2, 2, w - 4, h - 5, P.Gunmetal)
	for _, at in { 5, w - 9 } do
		Kit.dot(rim, at, 5, 4, Kit.muted)
	end
	return rim
end

function Kit.scale(root: Frame, anchorY: number)
	root.AnchorPoint = Vector2.new(0.5, anchorY)
	local scale = Instance.new("UIScale")
	scale.Parent = root
	return scale
end

-- On narrow devices give up symmetry before shrinking the controls below a useful size.
function Kit.place(gui: ScreenGui, root: Frame, scale: UIScale, width: number)
	ChatClear.place(gui, root, scale, width, 6)
	local screen = gui.AbsoluteSize
	local target = math.clamp(screen.Y / 720, 0.8, 1)
	if scale.Scale < target then
		local chat = ChatClear.corner(gui.Parent :: Instance)
		local edge = if chat and chat.Y > 6 then chat.X + 10 else 10
		if chat and screen.X - edge - 10 < width * 0.6 then
			-- A portrait chat can occupy the full width. Use the space below it.
			root.Position = UDim2.new(0.5, 0, 0, chat.Y + 10)
			scale.Scale = math.min(target, math.max(0, screen.X - 20) / width)
			return
		end
		target = math.min(target, math.max(0, screen.X - edge - 10) / width)
		root.Position = UDim2.fromOffset(math.max(screen.X / 2, edge + width * target / 2), 6)
	end
	scale.Scale = target
end

return Kit
