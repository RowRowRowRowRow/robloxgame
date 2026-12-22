--!strict
-- One ability's page in the ABILITIES window (MenuUi.openAbilities): its art and a live diagram on a
-- stage, what it does, four facts, and the buy bar pinned at the foot. The previous and next arrows step
-- through the shop. A new snapshot only repaints the buy bar, so the diagram never restarts.
-- Positions are menu design pixels, before the window's UIScale.
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local AbilityRules = require(Shared.Rules.AbilityRules)
local LockerRules = require(Shared.Rules.LockerRules)
local AbilityDemo = require(script.Parent.AbilityDemo)
local AbilityShop = require(script.Parent.AbilityShop)
local Controls = require(script.Parent.Controls)
local Fx = require(script.Parent.Fx)
local K = require(script.Parent.CoreKit)
local Progress = require(script.Parent.ProgressUi)
local ShieldFx = require(script.Parent.ShieldFx)
local State = require(script.Parent.State)

local items: { [string]: any } = Config.Progress.Items

local Detail = {}
Detail.HEIGHT = 524 -- the grid and the page share it, so the window doesn't jump
Detail.MIN_HEIGHT = 236

local POP = Config.HammerSkins.Showcase -- the locker's pop
local PURE = Color3.new(1, 1, 1)
local TOP, PAD = 70, 16 -- header height, side margin
local LINE = 1.12 -- the description's LineHeight
local LEAN = 14 -- degrees: the Core Plate slant
local ANSWER_TIME = 4 -- seconds to wait for the server before the button comes back
local NOTE_TIME = 5
local PARTY_TIME = 1.1 -- "UNLOCKED!" stands this long, then the button says EQUIP
local BURST_TIME, SHARDS = 0.7, 16
local SHAKE_TIME = 0.36
local SHEEN_EVERY, SHEEN_TIME = 3.4, 0.75
-- How far two slanted plates' boxes overlap to leave an even gap between their faces.
local NEST: { [number]: number } = { [52] = 19, [92] = 27 }

-- Each stage takes the main colour of its icon. Neighbours in the shop always differ.
local TINTS: { [string]: Color3 } = {
	dash = K.BLUE, blink = K.VIOLET, grapple = K.BLUE, shockwave = K.ORANGE, rewind = K.BLUE, barricade = K.ORANGE,
	pad = K.BLUE, tether = K.GOLD, slick = K.VIOLET, throw = K.BLUE, mine = K.ORANGE,
}

export type Page = {
	focus: () -> (), -- gamepad: select the main action
	back: () -> (),
	stop: () -> string, -- take the page down; returns the ability it was showing
}

-- What the buy bar shows: the card's status, or a step in between.
type Mode = AbilityShop.Status | "buying" | "equipping" | "unlocked"

-- Pieces --------------------------------------------------------------------------------------------

-- A one-line label that shrinks to its box's height, never above `size` (squeeze fits the width).
local function caption(parent: Instance, name: string, font: Font, size: number, color: Color3, outline: number?): TextLabel
	local t = K.text(parent, name, font, size, color, outline)
	t.TextScaled = true
	t.TextWrapped = false
	t.ZIndex = 3
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = size
	limit.Parent = t
	return t
end

local function measure(value: string, font: Enum.Font, size: number, width: number?): Vector2
	return TextService:GetTextSize(value, size, font, Vector2.new(width or 4000, 4000))
end

-- Without wrapping, TextScaled only fits a caption's height. This caps its size so it fits `width` too.
local function squeeze(t: TextLabel, font: Enum.Font, size: number, width: number)
	local limit = t:FindFirstChildOfClass("UITextSizeConstraint") :: UITextSizeConstraint
	local wide = measure(t.Text, font, size).X * 1.06
	limit.MaxTextSize = math.max(8, math.floor(size * math.min(1, width / math.max(1, wide))))
end

-- A round-ended line centred on (x, y).
local function line(parent: Instance, x: number, y: number, long: number, thick: number, angle: number, color: Color3)
	local f = K.box(parent, "Line", color)
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	K.at(f, x, y, long, thick)
	f.Rotation = angle
	K.corner(f)
end

local function glyph(parent: GuiObject, name: string, size: number): Frame
	local f = K.box(parent, name)
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromOffset(size, size)
	f.ZIndex = 3
	return f
end

-- dir: -1 points left, 1 points right.
local function chevron(parent: GuiObject, dir: number, size: number, color: Color3): Frame
	local f = glyph(parent, "Chevron", size)
	local long, thick = size * 0.72, size * 0.24
	for _, side in { -1, 1 } do
		line(f, size / 2, size / 2 + side * 0.354 * (long - thick), long, thick, -45 * dir * side, color)
	end
	return f
end

local function tick(parent: GuiObject, size: number, color: Color3): Frame
	local f = glyph(parent, "Tick", size)
	line(f, size * 0.25, size * 0.66, size * 0.48, size * 0.21, 45, color)
	line(f, size * 0.62, size * 0.5, size * 0.92, size * 0.21, -50, color)
	return f
end

-- A slanted plate that is a button: focus lifts it, a press sinks its face into its lip.
type Button = {
	plate: K.Plate, hit: TextButton,
	x: number, y: number, w: number,
	color: Color3, painted: Color3?, lift: number,
	live: boolean, -- answers to a press
}

local function makeButton(parent: GuiObject, name: string, h: number): Button
	local plate = K.plate(parent, name .. "Plate", 0, 0, 100, h)
	local hit = K.hit(parent, name) -- beside the plate: it stays put while the plate moves
	return { plate = plate, hit = hit, x = 0, y = 0, w = 0, color = K.STEEL, painted = nil, lift = 0, live = false }
end

-- cut: what a neighbouring plate nests into on the left and right, kept out of the hit area.
local function placeButton(b: Button, x: number, y: number, w: number, cutLeft: number, cutRight: number)
	b.x, b.y, b.w = x, y, w
	K.at(b.hit, x + cutLeft, y, w - cutLeft - cutRight, b.plate.h)
	b.plate.root.Size = UDim2.fromOffset(w, K.PAD + b.plate.h + K.LIP)
	b.plate.face.Size = UDim2.fromOffset(w, b.plate.h)
end

local function setButton(b: Button, visible: boolean, usable: boolean, live: boolean)
	b.plate.root.Visible, b.hit.Visible = visible, visible
	b.hit.Selectable, b.hit.Interactable, b.hit.Active = usable, usable, usable
	b.live = live
end

local function stepButton(b: Button, dt: number, still: boolean, shake: number, glow: number)
	local plate = b.plate
	if not plate.root.Visible then
		return
	end
	local down = b.live and b.hit.GuiState == Enum.GuiState.Press
	local focus = b.live and (b.hit.GuiState == Enum.GuiState.Hover or GuiService.SelectedObject == b.hit)
	local goal = if focus and not down then -3 else 0
	b.lift = if still then 0 else b.lift + (goal - b.lift) * math.min(1, dt * 22)
	plate.root.Position = UDim2.fromOffset(b.x + shake, b.y - K.PAD + b.lift)
	local sink = if down then 3 else 0
	plate.fill.Position, plate.hi.Position = UDim2.fromOffset(0, sink), UDim2.fromOffset(0, sink)
	plate.face.Position = UDim2.fromOffset(0, K.PAD + sink)
	local color = if down then b.color:Lerp(K.NAVY, 0.16) elseif focus then b.color:Lerp(PURE, 0.25) else b.color
	color = color:Lerp(PURE, glow)
	if color ~= b.painted then
		b.painted = color
		K.paint(plate, color)
	end
end

-- A band of light that crosses a plate at the plate's own slant, so it never pokes past the ends.
local function sheen(b: Button): Frame
	local h = b.plate.h
	local clip = K.box(b.plate.face, "Sheen")
	clip.Position, clip.Size = UDim2.fromOffset(0, K.INK), UDim2.new(1, 0, 1, -2 * K.INK) -- inside the outline
	clip.ClipsDescendants = true
	local band = K.box(clip, "Band", PURE, 1)
	band.AnchorPoint = Vector2.new(0.5, 0.5)
	band.Size = UDim2.fromOffset(h * 0.45, h * 1.4)
	band.Rotation = LEAN
	local fade = Instance.new("UIGradient")
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.35), NumberSequenceKeypoint.new(1, 1),
	})
	fade.Parent = band
	return band
end

local function stepSheen(band: Frame, b: Button, t: number, on: boolean)
	local across = (t % SHEEN_EVERY) / SHEEN_TIME
	band.Visible = on and across < 1
	if band.Visible then
		local edge = b.plate.h * 0.45
		band.Position = UDim2.new(0, edge + (b.w - 2 * edge) * across, 0.5, 0)
		band.BackgroundTransparency = 1 - math.sin(across * math.pi) -- in and out at the ends
	end
end

-- The stage's paint: a lit side for the icon, a bright slash at `split` (0 to 1) and a dark side for
-- the diagram. One leaning gradient with hard stops, so the stage's round corners clip it.
local function backdrop(tint: Color3, split: number): ColorSequence
	local lit, dark = K.NAVY:Lerp(tint, 0.4), K.NAVY:Lerp(tint, 0.12)
	local bands: { { at: number, color: Color3 } } = {
		{ at = 0, color = lit },
		{ at = split * 0.24, color = lit:Lerp(tint, 0.2) },
		{ at = split * 0.42, color = lit },
		{ at = split - 0.012, color = tint },
		{ at = split, color = dark },
		{ at = split + (1 - split) * 0.55, color = K.NAVY:Lerp(tint, 0.2) },
		{ at = split + (1 - split) * 0.7, color = dark },
	}
	local points = {}
	for i, band in bands do
		local after = bands[i + 1]
		table.insert(points, ColorSequenceKeypoint.new(band.at, band.color))
		table.insert(points, ColorSequenceKeypoint.new(if after then after.at - 0.001 else 1, band.color))
	end
	return ColorSequence.new(points)
end

-- The buy bar -----------------------------------------------------------------------------------------

-- Plate heights for a w x h window: one plate of 92, or 52 on short screens. Without the coins there are
-- two, the locked price and GET COINS: side by side, or stacked at 52 where it's narrow but not short.
local function sizes(w: number, h: number): (number, number, boolean)
	local tall, wide = h >= 440, w >= 444
	return if tall then 92 else 52, if tall and wide then 92 else 52, not wide and (tall or (w < 340 and h >= 300))
end

local function barHeight(w: number, h: number, short: boolean): number
	local main, pair, stacked = sizes(w, h)
	local rows = if short and stacked then 2 * pair + K.LIP + 6 else main
	return 38 + rows + K.LIP + 5
end

local function makeBar(parent: GuiObject, main: number, pair: number)
	local root = K.box(parent, "BuyBar", K.NAVY)
	K.corner(root, 12)
	local edge = K.stroke(root, K.STEEL, 2)
	-- The line above the plate.
	local left = caption(root, "Balance", K.BOLD, 14, K.WHITE)
	left.TextXAlignment = Enum.TextXAlignment.Left
	local right = caption(root, "After", K.BOLD, 14, K.GOLD)
	right.TextXAlignment = Enum.TextXAlignment.Right
	local note = caption(root, "Note", K.BOLD, 14, K.ORANGE)
	note.TextWrapped = true
	-- Not enough coins: the orange tag and how far along you are.
	local tag, tagText = K.tag(root, "NotEnough", 4, 5, 100, "NOT ENOUGH COINS", K.ORANGE, K.NAVY)
	tagText.Position, tagText.Size = UDim2.fromOffset(15, 3), UDim2.new(1, -30, 1, -6)
	tagText.TextScaled, tagText.TextWrapped = true, false
	local tagLimit = Instance.new("UITextSizeConstraint")
	tagLimit.MaxTextSize = 17
	tagLimit.Parent = tagText
	local track = K.box(root, "Coins", K.STEEL)
	K.corner(track)
	local fill = K.box(track, "Fill", K.GOLD)
	K.corner(fill)
	local count = caption(track, "Count", K.HEAVY, 13, K.WHITE, 2)
	local purse = K.icon(root, "coin", 24)

	local buy = makeButton(root, "Action", main)
	local face = buy.plate.face
	local locked = makeButton(root, "Locked", pair)
	local get = makeButton(root, "GetCoins", pair)
	local word = caption(get.plate.face, "Word", K.HEAVY, if pair == 92 then 24 else 19, K.NAVY)
	word.Text = "GET COINS"
	local lead = K.text(face, "Word", K.HEAVY, 36, K.NAVY)
	local price = K.text(face, "Price", K.ROUND, 42, K.NAVY)
	for _, t in { lead, price } do
		t.TextXAlignment, t.TextWrapped, t.ZIndex = Enum.TextXAlignment.Left, false, 3
	end
	local shine = { sheen(buy), sheen(get) }
	return {
		root = root, edge = edge, left = left, right = right, note = note,
		tag = tag, tagText = tagText, track = track, fill = fill, count = count, purse = purse,
		buy = buy, lead = lead, price = price, shine = shine,
		coin = K.icon(face, "coin", if main == 92 then 60 else 32, nil, Vector2.new(0.5, 0.5)),
		check = tick(face, if main == 92 then 34 else 22, K.NAVY),
		locked = locked, lock = K.icon(locked.plate.face, "lock", if pair == 92 then 56 else 34),
		cost = caption(locked.plate.face, "Price", K.ROUND, if pair == 92 then 34 else 22, K.WHITE),
		costCoin = K.icon(locked.plate.face, "coin", if pair == 92 then 28 else 20),
		need = caption(locked.plate.face, "Need", K.BOLD, if pair == 92 then 17 else 13, K.WHITE),
		get = get, getCoin = K.icon(get.plate.face, "coin", if pair == 92 then 44 else 26), word = word,
	}
end

type Bar = typeof(makeBar(nil :: any, 92, 92))

-- The page --------------------------------------------------------------------------------------------

-- body and close: the window's body and its X. onBack returns to the grid, onCoins opens the coin shop.
function Detail.mount(body: Frame, panel: Frame, close: TextButton, first: string, onBack: () -> (), onCoins: () -> ()): Page
	local ids = AbilityShop.order()
	local id = first
	local card = AbilityShop.card(id)
	local tint = K.BLUE
	local mode: Mode = card.status
	local pending: ("buy" | "equip")? = nil
	local refusal: string? = nil -- what the server said since the request
	local note: string? = nil
	local sentAt, notedAt, shownAt, unlockedAt, shakenAt = 0, 0, 0, -math.huge, -math.huge
	local slideFrom = 1
	local filled = 0 -- how full the coin bar is drawn
	local top = TOP -- header height now: less on a phone held sideways
	local stopDemo: (() -> ())? = nil
	local demoKey = ""
	local shards: { { frame: Frame, dir: Vector2, spin: number } } = {}

	local root = K.box(body, "AbilityPage")
	root.Size = UDim2.fromScale(1, 1)

	-- Header: back, name and role. The window's own X stays at the right.
	local backPlate = K.panel(root, "BackPlate", 13, 9, 48, 48, K.WHITE, 8)
	K.panelColor(backPlate, K.WHITE:Lerp(Color3.new(), 0.18), 21, K.WHITE) -- two-tone like the X
	chevron(backPlate.face, -1, 24, K.NAVY)
	local back = K.hit(root, "Back")
	K.at(back, 13, 9, 48, 48)
	local title = caption(root, "Name", K.HEAVY, 30, K.WHITE)
	title.TextXAlignment = Enum.TextXAlignment.Left
	local role, roleText = K.tag(root, "Role", 68, 37, 90, "", K.BLUE, K.NAVY)

	-- Everything between the header and the buy bar scrolls if it has to.
	local info = Instance.new("ScrollingFrame")
	info.Name = "Info"
	info.BackgroundTransparency, info.BorderSizePixel = 1, 0
	info.ScrollBarThickness, info.ScrollBarImageColor3 = 5, K.DIM
	info.ScrollingDirection = Enum.ScrollingDirection.Y
	info.Selectable = false
	info.Parent = root

	local stage = K.box(info, "Stage", PURE)
	stage.ClipsDescendants = true
	K.corner(stage, 12)
	K.stroke(stage, K.NAVY, K.INK)
	local paint = Instance.new("UIGradient")
	paint.Rotation = LEAN
	paint.Parent = stage
	local marks: { Frame } = {} -- the tile's charge marks, larger
	for i = 1, 3 do
		marks[i] = K.box(stage, "Charge", K.BLUE)
		K.at(marks[i], 4 + i * 9, 9, 5, 14)
		marks[i].Rotation = LEAN
	end
	local glows: { Frame } = {}
	for i = 1, 2 do
		glows[i] = K.box(stage, "Glow", K.BLUE, 0.86)
		glows[i].AnchorPoint = Vector2.new(0.5, 0.5)
		K.corner(glows[i])
	end
	local socket = K.box(stage, "Socket", K.NAVY)
	socket.AnchorPoint = Vector2.new(0.5, 0.5)
	K.corner(socket)
	local ring = Instance.new("UIGradient") -- a glint that travels round the socket
	ring.Parent = K.stroke(socket, PURE, 3)
	local icon = Instance.new("ImageLabel")
	icon.Name = "Art"
	icon.BackgroundTransparency = 1
	icon.ScaleType = Enum.ScaleType.Fit
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.ZIndex = 4
	icon.Parent = stage
	local iconScale = Instance.new("UIScale")
	iconScale.Parent = icon
	local screen = K.box(stage, "Screen", K.NAVY, 0.25)
	screen.ClipsDescendants = true
	K.corner(screen, 10)
	local screenEdge = K.stroke(screen, K.STEEL, 1.5)
	local flash = K.box(stage, "Flash", PURE, 1)
	flash.Size = UDim2.fromScale(1, 1)
	flash.ZIndex = 7
	K.corner(flash, 12)

	local function arrow(name: string, dir: number)
		local plate = K.box(stage, name .. "Plate", K.NAVY, 0.2)
		plate.AnchorPoint = Vector2.new(0.5, 0.5)
		plate.Size = UDim2.fromOffset(30, 44)
		plate.ZIndex = 5
		K.corner(plate, 8)
		chevron(plate, dir, 20, K.WHITE)
		return { plate = plate, hit = K.hit(stage, name), dir = dir, x = 0, y = 0 }
	end
	local previous, following = arrow("Previous", -1), arrow("Next", 1)
	local arrows = { previous, following }
	local row = K.box(stage, "Pips") -- where you are in the shop
	row.AnchorPoint = Vector2.new(0.5, 0.5)
	row.Size = UDim2.fromOffset(#ids * 11 - 6, 9)
	local pips: { Frame } = {}
	for i in ids do
		pips[i] = K.box(row, "Pip", K.STEEL)
		K.at(pips[i], (i - 1) * 11, 0, 5, 9)
		pips[i].Rotation = LEAN
	end

	local words = K.text(info, "Description", K.BOLD, 16, K.WHITE)
	words.TextWrapped, words.LineHeight = true, LINE
	words.TextXAlignment = Enum.TextXAlignment.Left -- centred in height: the block fits the longest one
	local facts = {}
	for i = 1, 4 do
		local chip = K.box(info, "Fact" .. i, K.NAVY)
		K.corner(chip, 8)
		local mark = K.box(chip, "Mark", K.BLUE)
		K.at(mark, 8, 9, 4, 24)
		mark.Rotation = LEAN
		local value = caption(chip, "Value", K.ROUND, 18, K.WHITE)
		local label = caption(chip, "Label", K.BOLD, 11, K.DIM)
		value.Position, value.Size = UDim2.fromOffset(20, 4), UDim2.new(1, -24, 0, 20)
		label.Position, label.Size = UDim2.fromOffset(20, 25), UDim2.new(1, -24, 0, 12)
		value.TextXAlignment, label.TextXAlignment = Enum.TextXAlignment.Left, Enum.TextXAlignment.Left
		facts[i] = { chip = chip, mark = mark, value = value, label = label }
	end
	local usage = K.text(info, "Usage", K.BOLD, 12, K.DIM)
	usage.TextWrapped = true
	usage.TextXAlignment, usage.TextYAlignment = Enum.TextXAlignment.Left, Enum.TextYAlignment.Top

	local bar: Bar? = nil

	-- Buying and equipping ---------------------------------------------------------------------------

	local refresh: () -> ()

	local function refuse(why: string)
		pending = nil
		note, notedAt, shakenAt = why, os.clock(), os.clock()
		Fx.ui("Denied")
		refresh()
	end

	local function act()
		if mode == "buy" or mode == "owned" then
			local action: "buy" | "equip" = if mode == "buy" then "buy" else "equip"
			pending, sentAt, refusal, note = action, os.clock(), nil, nil
			AbilityShop.request(action, id)
			refresh()
		end
	end

	local function denied()
		shakenAt = os.clock()
		Fx.ui("Denied")
	end

	local function clearShards()
		for _, s in shards do
			s.frame:Destroy()
		end
		table.clear(shards)
	end

	-- ProgressUi has already played CoinBuy for this snapshot (RewardCues), so there's no sound here.
	local function celebrate()
		unlockedAt = os.clock()
		clearShards()
		if ShieldFx.reducedMotion() then
			return
		end
		for i = 1, SHARDS do
			local f = K.box(stage, "Shard", if i % 3 == 0 then PURE elseif i % 3 == 1 then K.GOLD else tint)
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.ZIndex = 3
			K.corner(f, 2)
			local angle = (i + math.random() * 0.6) / SHARDS * math.pi * 2
			local reach = 0.7 + math.random() * 0.6
			shards[i] = { frame = f, dir = Vector2.new(math.cos(angle), math.sin(angle)) * reach, spin = math.deg(angle) }
		end
	end

	-- The bar, built again only when its plates change height.
	local function barFor(main: number, pair: number): Bar
		local old = bar
		if old and old.buy.plate.h == main and old.locked.plate.h == pair then
			return old
		elseif old then
			old.root:Destroy()
		end
		local made = makeBar(root, main, pair)
		made.buy.hit.Activated:Connect(act)
		made.locked.hit.Activated:Connect(denied)
		made.get.hit.Activated:Connect(onCoins)
		bar = made
		return made
	end

	-- Lays out and paints the buy bar for `mode`, and gives the rest of the height to the scroll.
	local function drawBar()
		local W, H = panel.Size.X.Offset, panel.Size.Y.Offset
		local main, pair, stacked = sizes(W, H)
		local b = barFor(main, pair)
		local short = mode == "short"
		local w, h = W - 16, barHeight(W, H, short)
		K.at(b.root, 8, H - 8 - h, w, h)
		info.Position = UDim2.fromOffset(0, top)
		info.Size = UDim2.fromOffset(W, math.max(0, H - 8 - h - 5 - top))
		b.edge.Color = if short then K.ORANGE elseif mode == "equipped" or mode == "unlocked" then K.GREEN
			elseif mode == "buy" or mode == "buying" then K.GOLD elseif mode == "owned" or mode == "equipping" then K.BLUE else K.STEEL

		-- The line above.
		local coins: number = if Progress.state and Progress.state.loaded then Progress.state.coins else 0
		local noted = note ~= nil and not short
		local forSale = mode == "buy" or mode == "buying"
		b.left.Visible, b.right.Visible = not short and not noted, forSale and not noted
		b.note.Visible, b.note.Text = noted, note or ""
		b.left.Text = if forSale then ("You have %s coins"):format(Progress.format(coins))
			elseif mode == "unlocked" then "It's yours!"
			elseif mode == "owned" or mode == "equipping" then "It's yours. Equip it to use it."
			elseif mode == "equipped" then "This is your ability right now."
			elseif mode == "source" then "This one is never sold. Get it from:" else "Loading your progress..."
		b.right.Text = ("%s left after"):format(Progress.format(math.max(0, coins - card.price)))
		local half = if forSale then (w - 34) / 2 else w - 28
		K.at(b.left, 14, 9, half, 20)
		K.at(b.right, w - 14 - half, 9, half, 20)
		squeeze(b.left, Enum.Font.GothamBold, 14, half)
		squeeze(b.right, Enum.Font.GothamBold, 14, half)
		K.at(b.note, 12, 3, w - 24, 32)
		b.tag.root.Visible, b.track.Visible, b.purse.Visible = short, short, short
		if short then
			local tagW = math.min(math.ceil(measure("NOT ENOUGH COINS", Enum.Font.GothamBlack, 17).X * 1.06) + 30, w - 92)
			b.tag.root.Size = UDim2.fromOffset(tagW, b.tag.root.Size.Y.Offset)
			b.tag.face.Size = UDim2.fromOffset(tagW, 26)
			K.at(b.purse, tagW + 6, 6, 24, 24)
			K.at(b.track, tagW + 18, 10, w - tagW - 30, 16)
			b.count.Text = ("%s / %s"):format(Progress.format(coins), Progress.format(card.price))
			b.count.Position, b.count.Size = UDim2.fromOffset(12, 0), UDim2.new(1, -16, 1, 0)
			b.count.ZIndex = 4
			squeeze(b.tagText, Enum.Font.GothamBlack, 17, tagW - 26)
			squeeze(b.count, Enum.Font.GothamBlack, 13, w - tagW - 48)
		end

		-- The plates.
		local busy = mode == "buying" or mode == "equipping"
		local live = mode == "buy" or mode == "owned"
		-- The waiting button keeps the gamepad's selection (its press does nothing), so mashing A can't
		-- land on another button and the selection is still there for EQUIP.
		setButton(b.buy, not short, live or busy or mode == "unlocked", live)
		setButton(b.locked, short, short, false) -- a press only shakes it
		setButton(b.get, short, short, short)
		local full = w - 8
		if short then
			if stacked then
				placeButton(b.locked, 4, 38, full, 0, 0)
				placeButton(b.get, 4, 38 + pair + K.LIP + 6, full, 0, 0)
			else
				local nest = NEST[pair]
				local getW = math.floor(math.min(math.max(full * 0.4, 164), full * 0.5))
				placeButton(b.locked, 4, 38, full - getW + nest, 0, nest / 2)
				placeButton(b.get, 4 + full - getW, 38, getW, nest / 2, 0)
			end
			b.locked.color, b.get.color = K.STEEL:Lerp(K.LOCKED, 0.45), K.GOLD
			local x = if pair == 92 then 28 else 18
			local lock = b.lock.Size.X.Offset
			b.lock.Position = UDim2.fromOffset(x, (pair - lock) / 2)
			x += lock + 8
			local cost, need = b.cost, b.need
			local coin = b.costCoin.Size.X.Offset
			local room = b.locked.w - x - (if pair == 92 then 34 else 18)
			b.costCoin.Position = UDim2.fromOffset(x, if pair == 92 then 15 else 6)
			K.at(cost, x + coin + 4, if pair == 92 then 11 else 4, room - coin - 4, if pair == 92 then 36 else 24)
			K.at(need, x, if pair == 92 then 53 else 30, room, if pair == 92 then 20 else 15)
			cost.TextXAlignment, need.TextXAlignment = Enum.TextXAlignment.Left, Enum.TextXAlignment.Left
			cost.Text = Progress.format(card.price)
			need.Text = ("You need %s more"):format(Progress.format(card.coinsShort))
			squeeze(cost, Enum.Font.FredokaOne, if pair == 92 then 34 else 22, room - coin - 4)
			squeeze(need, Enum.Font.GothamBold, if pair == 92 then 17 else 13, room)
			if pair == 92 then -- each row follows the slant: the foot of the plate sits further left
				b.getCoin.Position = UDim2.fromOffset(b.get.w / 2 - 18, 8)
				K.at(b.word, 18, 54, b.get.w - 44, 26)
				squeeze(b.word, Enum.Font.GothamBlack, 24, b.get.w - 44)
			else
				local wordW = math.min(b.get.w - 66, 124)
				local at = (b.get.w - wordW - 30) / 2
				b.getCoin.Position = UDim2.fromOffset(at, 13)
				K.at(b.word, at + 30, 13, wordW, 26)
				squeeze(b.word, Enum.Font.GothamBlack, 19, wordW)
			end
		else
			placeButton(b.buy, 4, 38, full, 0, 0)
			b.buy.color = if mode == "buy" then K.GOLD elseif mode == "buying" then K.GOLD:Lerp(K.STEEL, 0.55)
				elseif mode == "owned" then K.BLUE elseif mode == "equipping" then K.BLUE:Lerp(K.STEEL, 0.55)
				elseif mode == "equipped" or mode == "unlocked" then K.GREEN
				elseif mode == "source" then K.STEEL else K.LOCKED
			local ink = if mode == "loading" then K.DIM elseif mode == "source" then K.WHITE else K.NAVY
			local lead = if mode == "buy" then "BUY" elseif mode == "buying" then "BUYING..."
				elseif mode == "owned" then "EQUIP" elseif mode == "equipping" then "EQUIPPING..."
				elseif mode == "unlocked" then "UNLOCKED!" else card.label
			-- One centred row: [tick] word [coin price].
			local priced, ticked = mode == "buy", mode == "equipped"
			local big = main == 92
			local coin, check = if big then 60 else 32, b.check.Size.X.Offset
			local size, priceSize = if big then 44 else 26, if big then 52 else 30
			local function widths(): (number, number)
				return math.ceil(measure(lead, Enum.Font.GothamBlack, size).X * 1.06),
					if priced then math.ceil(measure(card.label, Enum.Font.FredokaOne, priceSize).X * 1.04) else 0
			end
			local leadW, priceW = widths()
			local gaps = if priced then 24 elseif ticked then check + 12 else 0
			local fit = (full - (if big then 76 else 44) - gaps) / (leadW + priceW + (if priced then coin else 0))
			if fit < 1 then
				size, priceSize, coin = math.floor(size * fit), math.floor(priceSize * fit), math.floor(coin * fit)
				leadW, priceW = widths()
			end
			local extra = gaps + (if priced then coin else 0)
			local x = (full - leadW - priceW - extra) / 2
			b.check.Visible, b.coin.Visible, b.price.Visible = ticked, priced, priced
			if ticked then
				b.check.Position = UDim2.fromOffset(x + check / 2, main / 2)
				x += check + 12
			end
			b.lead.Text, b.lead.TextSize, b.lead.TextColor3 = lead, size, ink
			K.at(b.lead, x, 0, leadW + 4, main)
			if priced then
				x += leadW + 18
				K.at(b.coin, x + coin / 2, main / 2, coin, coin)
				b.price.Text, b.price.TextSize = card.label, priceSize
				K.at(b.price, x + coin + 6, 0, priceW + 4, main)
			end
		end
	end

	-- What a gamepad lands on: the way forward, or the way out.
	local function best(): TextButton
		local b = bar
		if b and mode == "short" then
			return b.get.hit
		end
		return if b and b.buy.hit.Selectable then b.buy.hit else back
	end

	local function links()
		local b = bar
		if not b then
			return
		end
		local function link(hit: TextButton, up: GuiObject?, down: GuiObject, left: GuiObject, right: GuiObject)
			hit.NextSelectionUp, hit.NextSelectionDown = up, down
			hit.NextSelectionLeft, hit.NextSelectionRight = left, right
		end
		local before, after, locked, get = previous.hit, following.hit, b.locked.hit, b.get.hit
		local action = best()
		local below = if b.locked.y == b.get.y then get else locked -- stacked: the locked plate comes first
		link(back, close.NextSelectionUp, before, back, close)
		link(before, back, if mode == "short" then locked else action, before, after)
		link(after, close, if mode == "short" then below else action, before, after)
		link(b.buy.hit, before, b.buy.hit, before, after)
		if below == get then
			link(locked, before, locked, locked, get)
			link(get, after, get, locked, get)
		else
			link(locked, before, get, before, after)
			link(get, locked, get, before, after)
		end
		close.NextSelectionLeft, close.NextSelectionDown = back, after
	end

	refresh = function()
		local selected = GuiService.SelectedObject
		local inBar = selected ~= nil and bar ~= nil and selected:IsDescendantOf(bar.root)
		mode = if os.clock() - unlockedAt < PARTY_TIME then "unlocked" elseif pending == "buy" then "buying"
			elseif pending == "equip" then "equipping" else card.status
		drawBar()
		links()
		-- Never leave the selection on something that can't be pressed, or that a new layout removed.
		if inBar and selected and not (selected.Parent and selected:IsA("TextButton") and selected.Visible and selected.Selectable) then
			GuiService.SelectedObject = best()
		end
	end

	local function update()
		local before = card.status
		card = AbilityShop.card(id)
		local now = card.status
		if (now == "owned" or now == "equipped") and (before == "buy" or before == "short" or before == "source") then
			pending = nil
			celebrate()
		elseif pending == "buy" and (refusal or now ~= "buy") or pending == "equip" and refusal then
			refuse(refusal or "That didn't go through. Try again.")
			return
		elseif pending == "equip" and now ~= "owned" then
			pending = nil
		end
		-- A snapshot about something else (a quest, a friend) leaves a request waiting.
		refresh()
	end

	-- Layout and content -----------------------------------------------------------------------------

	-- under: on narrow phones the arrows sit under the art, beside the pips. A short stage has no pips.
	local function layoutStage(w: number, h: number, under: boolean)
		local low = h < 120
		local foot, side = if under then 46 elseif low then 0 else 18, if under then 10 else 46
		row.Visible = under or not low
		for _, f in marks do
			f.Visible = under or not low
		end
		local d = math.floor(math.clamp(h - foot - (if low then 14 else 16), 54, if under then 84 else 128))
		local cx, cy = side + 8 + d / 2, (h - foot) / 2 + (if low then 0 else 3)
		K.at(socket, cx, cy, d, d)
		for i, glow in glows do
			glow.Position = socket.Position
			glow.Size = UDim2.fromOffset(d * (1.06 + i * 0.13), d * (1.06 + i * 0.13))
		end
		icon.Size = UDim2.fromOffset(d * 1.1, d * 1.1)
		-- The slash leans past the socket's edge and clear of the screen's corner.
		local lean = math.rad(LEAN)
		local slash = side + d + 14
		local x = math.floor(slash + h / 2 * math.tan(lean) + 9)
		local gap = if low then 5 else 9
		local sw, sh = math.floor(w - side - x), math.floor(h - foot - (if low then 2 * gap else gap))
		K.at(screen, x, gap, sw, sh)
		-- Where the slash falls along the leaning gradient, which runs from corner to corner.
		local split = 0.5 + (slash - w / 2) * math.cos(lean) / (w * math.cos(lean) + h * math.sin(lean))
		paint.Color = backdrop(tint, math.clamp(split, 0.2, 0.7))
		for _, a in arrows do
			local left = a.dir < 0
			a.x, a.y = if left then 24 else w - 24, if under then h - 24 else cy
			if under then
				K.at(a.hit, if left then 2 else w - 46, h - 45, 44, 44)
			else
				K.at(a.hit, if left then 0 else w - 44, 0, 44, h)
			end
		end
		row.Position = if under then UDim2.fromOffset(w / 2, h - 23) else UDim2.fromOffset(x + sw / 2, h - 9)
		-- The diagram is drawn for one size, so only a new ability or a resize starts it again.
		local key = ("%s %d %d"):format(id, sw, sh)
		if key ~= demoKey then
			demoKey = key
			if stopDemo then
				stopDemo()
			end
			stopDemo = AbilityDemo.mount(screen, id, sw, sh)
		end
	end

	local function layout()
		local W, H = panel.Size.X.Offset, panel.Size.Y.Offset
		local tall, wide = H >= 440, W >= 444
		local w = W - 2 * PAD
		local under = w < 300 or (tall and not wide)
		-- A phone held sideways: the role goes beside the name and everything tightens, so the whole
		-- description still shows above the buy bar.
		local tight = H < 340 and not under
		top = if tight then 60 else TOP
		local roleW = role.root.Size.X.Offset
		local nameW = W - 70 - 74 - (if tight then roleW + 10 else 0)
		K.at(title, 70, if tight then 17 else 6, nameW, 30)
		squeeze(title, Enum.Font.GothamBlack, 29, nameW)
		if tight then
			local limit = title:FindFirstChildOfClass("UITextSizeConstraint") :: UITextSizeConstraint
			local long = measure(title.Text, Enum.Font.GothamBlack, limit.MaxTextSize).X * 1.06
			role.root.Position = UDim2.fromOffset(math.ceil(70 + math.min(long, nameW) + 10), 19 - K.PAD)
		else
			role.root.Position = UDim2.fromOffset(68, 37 - K.PAD)
		end
		usage.Text = if Controls.touch() then ("Uses the %s button. Can't be used while carrying the bomb."):format(Controls.label("Dash"))
			else ("Uses your Dash button (%s). Can't be used while carrying the bomb."):format(Controls.label("Dash"))
		words.TextSize = if tall then 16 elseif tight then 14 else 15
		-- Room for the longest description, so the stage keeps one size from ability to ability.
		local wordsH = 0
		for _, other in ids do
			wordsH = math.max(wordsH, measure(items[other].detail, Enum.Font.GothamBold, words.TextSize, w - 14).Y)
		end
		wordsH = math.ceil(wordsH * LINE) + 2
		local usageH = measure(usage.Text, Enum.Font.GothamBold, 12, w - 14).Y + 2
		local columns = if wide then 4 else 2
		local chipW = (w - (columns - 1) * 8) / columns
		local chipsH = if wide then 42 else 92
		-- Sized against the tallest bar: a change of state must not resize the stage either.
		local room = H - 8 - barHeight(W, H, true) - 5 - top
		local rest = 4 + 8 + wordsH + (if tall then 7 + chipsH + 7 + usageH + 3 else 0) -- short: the facts wait below the fold
		local stageH = math.floor(math.clamp(room - rest, if under then 160 elseif tall then 132 elseif tight then 68 else 84, 190))
		stage.Size = UDim2.fromOffset(w, stageH)
		layoutStage(w, stageH, under)
		local y = 4 + stageH + (if tight then 4 else 8)
		K.at(words, PAD + 2, y, w - 4, wordsH)
		y += wordsH + 7
		for i, fact in facts do
			K.at(fact.chip, PAD + (i - 1) % columns * (chipW + 8), y + (i - 1) // columns * 50, chipW, 42)
		end
		y += chipsH + 7
		K.at(usage, PAD + 2, y, w - 4, usageH)
		info.CanvasSize = UDim2.fromOffset(0, y + usageH + 3)
		refresh()
	end

	local function show(which: string, from: number)
		id, card = which, AbilityShop.card(which)
		tint = TINTS[id] or K.BLUE
		pending, refusal, note, unlockedAt, shakenAt = nil, nil, nil, -math.huge, -math.huge
		shownAt, slideFrom, filled = os.clock(), from, 0
		clearShards()
		title.Text, roleText.Text = string.upper(card.name), card.role
		local roleW = math.ceil(measure(card.role, Enum.Font.GothamBlack, 13).X * 1.06) + 32
		role.root.Size, role.face.Size = UDim2.fromOffset(roleW, role.root.Size.Y.Offset), UDim2.fromOffset(roleW, 26)
		K.paint(role, tint)
		icon.Image, words.Text = card.icon, card.detail
		screenEdge.Color = K.STEEL:Lerp(tint, 0.45)
		for _, f in marks do
			f.BackgroundColor3 = tint
		end
		for _, f in glows do
			f.BackgroundColor3 = tint
		end
		ring.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, tint), ColorSequenceKeypoint.new(0.4, tint),
			ColorSequenceKeypoint.new(0.5, PURE), ColorSequenceKeypoint.new(0.6, tint), ColorSequenceKeypoint.new(1, tint),
		})
		for i, other in ids do
			pips[i].BackgroundColor3 = if other == id then tint else K.STEEL
		end
		local found = AbilityRules.facts(Config.Combat, Config.Abilities, id)
		for i, fact in facts do
			local it = found[i]
			fact.chip.Visible = it ~= nil
			if it then
				fact.value.Text, fact.label.Text = it.value, it.label
				fact.mark.BackgroundColor3 = tint
			end
		end
		info.CanvasPosition = Vector2.zero
		layout()
	end

	-- Motion --------------------------------------------------------------------------------------------

	local function step(dt: number)
		local now = os.clock()
		local still = ShieldFx.reducedMotion()
		if pending and now - sentAt > ANSWER_TIME then
			refuse("No answer yet. Try again.")
		elseif mode == "unlocked" and now - unlockedAt >= PARTY_TIME then
			refresh() -- UNLOCKED! becomes EQUIP
		elseif note and now - notedAt > NOTE_TIME then
			note = nil
			refresh()
		end
		local b = bar
		if not b then
			return
		end
		local t, party = now - shownAt, now - unlockedAt
		-- Entrance: the stage slides in from the side you're heading to and the icon pops.
		local slide = if still then 0 else (1 - math.min(1, t / 0.26)) ^ 3 * 44 * slideFrom
		stage.Position = UDim2.fromOffset(PAD + slide, 4)
		iconScale.Scale = if still then 1 else LockerRules.pop(POP, math.min(t, party))
		-- Idle: the icon floats, its glow breathes and a glint goes round the socket.
		local beat = if still then 0 else math.sin(t * 2.2)
		icon.Position = socket.Position + UDim2.fromOffset(0, beat * 3)
		for i, glow in glows do
			glow.BackgroundTransparency = 0.72 + i * 0.07 - beat * 0.04
		end
		ring.Rotation = if still then 45 else (t * 80) % 360
		local pressed = back.GuiState == Enum.GuiState.Press
		local lit = back.GuiState == Enum.GuiState.Hover or GuiService.SelectedObject == back
		backPlate.root.Position = UDim2.fromOffset(13, 9 + (if still then 0 elseif pressed then 3 elseif lit then -2 else 0))
		for _, a in arrows do
			local focus = a.hit.GuiState == Enum.GuiState.Hover or GuiService.SelectedObject == a.hit
			local down = a.hit.GuiState == Enum.GuiState.Press
			a.plate.BackgroundColor3 = if focus or down then K.STEEL else K.NAVY
			a.plate.Position = UDim2.fromOffset(a.x + (if down and not still then a.dir * 3 else 0), a.y)
		end
		-- Unlocked: a flash and a burst of shards.
		local glare = if still then 0 else math.max(0, 1 - party / 0.4)
		flash.BackgroundTransparency = 1 - glare * 0.8
		if #shards > 0 then
			local k = party / BURST_TIME
			if k >= 1 then
				clearShards()
			end
			local d = socket.Size.X.Offset
			for _, s in shards do
				local out = d * 0.45 + (1 - (1 - k) ^ 3) * d
				s.frame.Position = socket.Position + UDim2.fromOffset(s.dir.X * out, s.dir.Y * out)
				s.frame.Size = UDim2.fromOffset(16 * (1 - k) + 3, 5)
				s.frame.Rotation = s.spin
				s.frame.BackgroundTransparency = k ^ 2
			end
		end
		-- The buy bar.
		local shaken = (now - shakenAt) / SHAKE_TIME
		local shake = if still or shaken >= 1 then 0 else math.sin(shaken * 20) * 7 * (1 - shaken)
		stepButton(b.buy, dt, still, shake, glare)
		stepButton(b.locked, dt, still, shake, 0)
		stepButton(b.get, dt, still, 0, if still or shaken >= 1 then 0 else (1 - shaken) * 0.6) -- look here
		stepSheen(b.shine[1], b.buy, t, not still and mode == "buy")
		stepSheen(b.shine[2], b.get, t, not still)
		if mode == "short" then
			local goal = math.clamp(1 - card.coinsShort / math.max(1, card.price), 0, 1)
			filled = if still then goal else filled + (goal - filled) * math.min(1, dt * 6)
			b.fill.Size = UDim2.fromScale(filled, 1)
		end
	end

	local function turn(dir: number)
		local at = table.find(ids, id) or 1
		show(ids[(at - 1 + dir) % #ids + 1], dir)
	end
	for _, a in arrows do
		a.hit.Activated:Connect(function()
			turn(a.dir)
		end)
	end
	back.Activated:Connect(onBack)

	show(first, 1)
	step(0)
	local connections = {
		RunService.RenderStepped:Connect(step),
		Progress.changed.Event:Connect(update),
		panel:GetPropertyChangedSignal("Size"):Connect(layout),
		Controls.onChanged(layout), -- the Dash button's name
		State.changed.Event:Connect(function(kind: string)
			if kind == "binds" then
				layout()
			elseif kind == "notify" and pending then -- why it was refused; the snapshot comes right after
				local last = State.notifications[#State.notifications]
				refusal = if last then last.text else nil
			end
		end),
	}

	local function focus()
		if Controls.gamepad() then
			GuiService.SelectedObject = best()
		end
	end
	focus()

	return {
		focus = focus,
		back = onBack,
		stop = function(): string
			for _, connection in connections do
				connection:Disconnect()
			end
			table.clear(connections)
			if stopDemo then
				stopDemo()
				stopDemo = nil
			end
			close.NextSelectionLeft, close.NextSelectionDown = nil, nil
			root:Destroy()
			return id
		end,
	}
end

return Detail
