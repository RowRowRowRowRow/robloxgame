--!strict
-- A rack of core sockets. The slanted ticket at the foot is the ability's status; a press anywhere on
-- the tile opens its page (AbilityDetail).
local Shop = require(script.Parent.AbilityShop)
local K = require(script.Parent.CoreKit)
local Icons = require(script.Parent.Icons)
local ShieldFx = require(script.Parent.ShieldFx)

local Skin = {}
local GAP = 14
local ACTION = 44

local function label(parent: Instance, value: string, font: Font, size: number, ink: Color3,
	x: number, y: number, w: number, h: number)
	local t = K.text(parent, "Label", font, size, ink)
	K.at(t, x, y, w, h)
	t.Text = value
	t.TextScaled = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = size
	limit.Parent = t
end

-- The tile lifts and lights up; its hit area stays put.
local function bind(hit: TextButton, run: () -> (), panel: K.Panel)
	hit.Activated:Connect(run)
	local rest = panel.stroke.Color
	local selected = false
	local function update()
		local down = hit.GuiState == Enum.GuiState.Press
		local focus = down or selected or hit.GuiState == Enum.GuiState.Hover
		local lift = if ShieldFx.reducedMotion() or not focus then 0 elseif down then 2 else -3
		panel.root.Position = UDim2.fromOffset(0, lift)
		panel.stroke.Color = if focus then K.WHITE else rest
	end
	hit:GetPropertyChangedSignal("GuiState"):Connect(update)
	hit.SelectionGained:Connect(function()
		selected = true
		update()
	end)
	hit.SelectionLost:Connect(function()
		selected = false
		update()
	end)
end

-- The ticket's colour and ink.
local function colors(status: Shop.Status): (Color3, Color3)
	if status == "equipped" then
		return K.GREEN, K.NAVY
	elseif status == "owned" then
		return K.BLUE, K.NAVY
	elseif status == "buy" then
		return K.GOLD, K.NAVY
	elseif status == "loading" then
		return K.LOCKED, K.DIM
	end
	return K.STEEL, K.WHITE
end

local function tile(content: ScrollingFrame, card: Shop.Card, open: (string) -> (), x: number, y: number, w: number, h: number)
	local active, short = card.status == "equipped", card.status == "short"
	local slot = K.box(content, card.id)
	K.at(slot, x, y, w, h + K.LIP)
	local panel = K.panel(slot, "Tile", 0, 0, w, h, K.CARD, 13, 7)
	local face = panel.face
	if active then
		panel.stroke.Color = K.GREEN
		K.panelColor(panel, K.GUN, 7, K.GREEN)
	end

	-- A recessed circular socket with a pair of diagonal charge marks.
	local top = 6
	local size = h - ACTION - 22 - top
	local socket = K.box(face, "Socket", K.NAVY)
	K.at(socket, (w - size) / 2, top, size, size)
	K.corner(socket)
	K.stroke(socket, if active then K.GREEN else K.STEEL, 2)
	for i = 0, 1 do
		local tick = K.box(face, "Charge", if active then K.GREEN else K.STEEL)
		K.at(tick, 6 + i * 6, top + 7, 4, 12)
		tick.Rotation = 14
	end
	local icon = Instance.new("ImageLabel")
	icon.BackgroundTransparency = 1
	icon.ScaleType = Enum.ScaleType.Fit
	icon.Image = card.icon
	K.at(icon, -3, -3, size + 6, size + 6)
	icon.Parent = socket
	if short then -- out of reach: the art goes dark behind a lock, the price below stays bright
		icon.ImageColor3 = K.DIM:Lerp(K.STEEL, 0.4)
		local lock = math.floor(size * 0.46)
		K.icon(face, "lock", lock, UDim2.fromOffset((w + size) / 2 - lock * 0.8, top + size - lock))
	end
	label(face, card.short, K.ROUND, 22, K.WHITE, 4, h - ACTION - 21, w - 8, 22)

	local tint, ink = colors(card.status)
	local ticket = K.plate(face, "Ticket", 0, h - ACTION + 7, w, 26, tint)
	local price = card.status == "buy" or short
	if price then
		Icons.image(ticket.face, "coin", 21, UDim2.fromOffset(11, 3)).ImageTransparency = if short then 0.32 else 0
	end
	local left = if price then 33 else 10
	label(ticket.face, card.label, K.HEAVY, if price then 16 else 14, ink, left, 2, w - left - 10, 22)

	bind(K.hit(slot, "Main"), function()
		open(card.id)
	end, panel)
end

function Skin.build(content: ScrollingFrame, cards: { Shop.Card }, opts: Shop.Opts): number
	local width = opts.width
	local columns = math.clamp(math.floor(width / 104), 1, if opts.narrow then 3 else 4)
	local pitch = width / columns
	local w = pitch - GAP
	local h = math.floor(w * 0.72) + ACTION + 28
	local y = 9
	local rowHeight = h + K.LIP + GAP
	for i, card in cards do
		local col = (i - 1) % columns
		local row = math.floor((i - 1) / columns)
		tile(content, card, opts.open, GAP / 2 + col * pitch, y + row * rowHeight, w, h)
	end
	return y + math.ceil(#cards / columns) * rowHeight
end

return Skin
