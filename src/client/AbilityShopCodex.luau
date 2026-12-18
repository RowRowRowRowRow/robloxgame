--!strict
-- A rack of core sockets. The slanted ticket at the foot carries the main action.
local Shop = require(script.Parent.AbilityShop)
local K = require(script.Parent.CoreKit)
local Icons = require(script.Parent.Icons)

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

-- Keep the hit area stationary as the visible plate moves.
local function bind(b: TextButton, run: (() -> ())?, plate: K.Plate, tint: Color3)
	b.Selectable = run ~= nil
	b.Interactable = run ~= nil
	b.Active = run ~= nil
	if not run then
		return
	end
	b.Activated:Connect(run)
	local origin = plate.root.Position
	local selected = false
	local function update()
		local down = b.GuiState == Enum.GuiState.Press
		local focus = selected or b.GuiState == Enum.GuiState.Hover
		local lift = if down then 3 elseif focus then -2 else 0
		plate.root.Position = origin + UDim2.fromOffset(0, lift)
		K.paint(plate, if down then tint:Lerp(K.NAVY, 0.15) elseif focus then tint:Lerp(K.WHITE, 0.24) else tint)
	end
	b:GetPropertyChangedSignal("GuiState"):Connect(update)
	b.SelectionGained:Connect(function()
		selected = true
		update()
	end)
	b.SelectionLost:Connect(function()
		selected = false
		update()
	end)
end

local function colors(card: Shop.Card): (Color3, Color3)
	local status = card.status
	if status == "equipped" then
		return K.GREEN, K.NAVY
	elseif not card.run then
		return K.LOCKED, K.DIM
	elseif status == "pick" then
		return K.ORANGE, K.NAVY
	elseif status == "owned" then
		return K.BLUE, K.NAVY
	elseif status == "buy" then
		return K.GOLD, K.NAVY
	elseif status == "short" then
		return K.STEEL, K.GOLD:Lerp(K.DIM, 0.45)
	end
	return K.STEEL, K.WHITE
end

local function tile(content: ScrollingFrame, card: Shop.Card, x: number, y: number, w: number, h: number)
	local active = card.status == "equipped" or card.onTrial
	local panel = K.panel(content, card.id, x, y, w, h, K.CARD, 13, 7)
	local face = panel.face
	if active then
		panel.stroke.Color = K.GREEN
		K.panelColor(panel, K.GUN, 7, K.GREEN)
	end

	-- A recessed circular socket with a pair of diagonal charge marks.
	local top = if card.trial then 22 else 6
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
	label(face, card.short, K.ROUND, 19, K.WHITE, 4, h - ACTION - 21, w - 8, 22)

	local tint, ink = colors(card)
	local ticket = K.plate(face, "Ticket", 0, h - ACTION + 7, w, 26, tint)
	local price = card.status == "buy" or card.status == "short"
	if price then
		local coin = Icons.image(ticket.face, "coin", 21, UDim2.fromOffset(11, 3))
		coin.ImageTransparency = if card.status == "short" then 0.32 else 0
	end
	local left = if price then 33 else 10
	local text = if card.status == "pick" then "FREE PICK" else card.label
	label(ticket.face, text, K.HEAVY, if price then 16 else 14, ink, left, 2, w - left - 10, 22)

	local main = K.hit(panel.root, "Main")
	if card.trial then
		K.at(main, 0, h - ACTION, w, ACTION)
		local trialTint = if card.onTrial then K.GREEN else K.VIOLET
		local tag = K.plate(face, "Trial", 0, -4, w, 26, trialTint)
		local action = if card.onTrial then "EQUIPPED" else "TRY"
		label(tag.face, action, K.HEAVY, 13, K.NAVY, 10, 0, w - 20, 14)
		label(tag.face, "FREE TODAY", K.BOLD, 10, K.NAVY, 8, 14, w - 16, 11)
		local trial = K.hit(panel.root, "Try")
		K.at(trial, 0, 0, w, h - ACTION)
		bind(trial, card.try, tag, trialTint)
	end
	bind(main, card.run, ticket, tint)
end

function Skin.build(content: ScrollingFrame, cards: { Shop.Card }, opts: Shop.Opts): number
	local width = opts.width
	local columns = math.clamp(math.floor(width / 104), 1, if opts.narrow then 3 else 4)
	local pitch = width / columns
	local w = pitch - GAP
	local h = math.floor(w * 0.72) + ACTION + 28
	local y = 9
	if opts.pickLevel then
		local note = "Pick one free ability at level " .. opts.pickLevel .. "!"
		label(content, note, K.BOLD, 16, K.ORANGE, 7, y, width - 14, 22)
		y += 32
	end
	local rowHeight = h + K.LIP + GAP
	for i, card in cards do
		local col = (i - 1) % columns
		local row = math.floor((i - 1) / columns)
		tile(content, card, GAP / 2 + col * pitch, y + row * rowHeight, w, h)
	end
	return y + math.ceil(#cards / columns) * rowHeight
end

return Skin
