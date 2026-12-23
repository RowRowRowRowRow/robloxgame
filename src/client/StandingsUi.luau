--!strict
-- STANDINGS: our own player list. Everyone in the server with this session's wins, goals and K.O.s (leaderstats).
-- Roblox's list is off for good (init.client) and no key brings up either one: this one shows by itself during the
-- intermission, and never in a match, in practice or under a menu.
-- It opens as it stood after the last intermission, then the match's results come in: changed numbers flash and the
-- plates slide to their new places. Nothing here runs per frame, and nothing at all while it's hidden.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local StandingsRules = require(Shared.Rules.StandingsRules)
local K = require(script.Parent.CoreKit)
local LevelBadge = require(script.Parent.LevelBadge)
local ProgressUi = require(script.Parent.ProgressUi)
local Screen = require(script.Parent.Screen)
local ShieldFx = require(script.Parent.ShieldFx)
local State = require(script.Parent.State)

local StandingsUi = {}
local me = Players.LocalPlayer

-- Design pixels, before the board's scale.
local WIDTH, HEAD, PITCH = 372, 36, 51
local TILE_W, CARD_X = 48, 41 -- the slants of a place's tile and its card run side by side
local CARD_W = WIDTH - CARD_X
local COLUMNS = { { "wins", "WINS" }, { "goals", "GOALS" }, { "kos", "K.O.s" } }
local COLUMN_X, COLUMN_W = 192, 43 -- on a card
local MAX_ROWS, MAX_TALL = 8, 0.55 -- at most this much of the screen's height
local TOP, SIDE = 8, 12 -- from the top bar and the screen's right edge
local NOTICE_TALL = 68 -- the quest and gift notice (TopBar) drops in here: the board makes room
local HOLD = 0.7 -- seconds as it stood before, once the plates are in
local FLASH = 1.2
local OTHERS = K.WHITE:Lerp(K.DIM, 0.3)
local STEP = 0.045 -- between one plate sliding in and the next
local MOVE = TweenInfo.new(0.42, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

type Entry = StandingsRules.Entry & { player: Player }
type Tile = { plate: K.Plate, number: TextLabel, move: TextLabel }
type Card = {
	plate: K.Plate, y: number, picture: ImageLabel, name: TextLabel, level: TextLabel, role: TextLabel,
	mine: Frame, cells: { [string]: TextLabel }, values: { [string]: number }, owner: Player?,
}

local function stat(player: Player, name: string): number
	local folder = player:FindFirstChild("leaderstats")
	local value = folder and folder:FindFirstChild(name)
	return if value and value:IsA("IntValue") then value.Value else 0
end

local function stripe(parent: Instance, color: Color3, x: number, h: number): Frame
	local f = K.box(parent, "Stripe", color)
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.new(0, x, 0.5, 0)
	f.Size = UDim2.fromOffset(4, h)
	f.Rotation = 14
	K.corner(f, 2)
	return f
end

local function newTile(parent: Instance, slot: number): Tile
	local plate = K.plate(parent, "Place" .. slot, 0, HEAD + (slot - 1) * PITCH, TILE_W, 44, K.GUN_HI)
	local number = K.text(plate.face, "Number", K.HEAVY, 20, K.WHITE)
	local move = K.text(plate.face, "Move", K.HEAVY, 13, K.GREEN)
	K.at(move, 0, 26, TILE_W - 6, 14)
	return { plate = plate, number = number, move = move }
end

local function newCard(parent: Instance): Card
	local plate = K.plate(parent, "Card", CARD_X, HEAD, CARD_W, 44)
	local face = plate.face
	local picture = Instance.new("ImageLabel")
	picture.Name = "Picture"
	picture.BackgroundColor3, picture.BorderSizePixel = K.STEEL, 0
	K.at(picture, 21, 6, 32, 32)
	K.corner(picture, 8)
	K.stroke(picture, K.NAVY, 2)
	picture.Parent = face
	local name = K.text(face, "PlayerName", K.HEAVY, 16, K.WHITE)
	K.at(name, 61, 4, COLUMN_X - 65, 21)
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.TextTruncate = Enum.TextTruncate.AtEnd
	local under = K.box(face, "Under")
	K.at(under, 61, 25, COLUMN_X - 65, 14)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = under
	local function tag(tagName: string, order: number): TextLabel
		local t = K.text(under, tagName, K.HEAVY, 11, K.DIM)
		t.LayoutOrder, t.AutomaticSize, t.Size = order, Enum.AutomaticSize.X, UDim2.fromOffset(0, 14)
		return t
	end
	local level, role = tag("Level", 1), tag("Role", 2)
	local cells: { [string]: TextLabel } = {}
	for i, column in COLUMNS do
		local cell = K.text(face, column[1], K.HEAVY, 18, K.WHITE)
		K.at(cell, COLUMN_X + (i - 1) * COLUMN_W, 0, COLUMN_W, 44)
		cells[column[1]] = cell
	end
	local mine = stripe(face, K.WHITE, 13, 30)
	return {
		plate = plate, y = HEAD, picture = picture, name = name, level = level, role = role, mine = mine,
		cells = cells, values = {}, owner = nil,
	}
end

function StandingsUi.start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "BombRushStandings"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 4 -- under REWARDS and every menu
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	local playerGui = me:WaitForChild("PlayerGui")
	gui.Parent = playerGui

	local root = K.box(gui, "Board")
	root.AnchorPoint = Vector2.new(1, 0)
	local rootScale = Instance.new("UIScale")
	rootScale.Parent = root

	local header = K.plate(root, "Header", 0, 0, WIDTH, 26, K.NAVY)
	stripe(header.face, K.ORANGE, 17, 16)
	stripe(header.face, K.BLUE, 25, 16)
	local title = K.text(header.face, "Title", K.HEAVY, 15, K.WHITE)
	K.at(title, 37, 0, 150, 26)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Text = "STANDINGS"
	for i, column in COLUMNS do
		local label = K.text(header.face, column[2], K.BOLD, 11, K.DIM)
		K.at(label, CARD_X + COLUMN_X + (i - 1) * COLUMN_W, 0, COLUMN_W, 26)
		label.Text = column[2]
	end

	local tiles: { Tile } = {}
	local cards: { [Player]: Card } = {}
	local spare: { Card } = {}
	local seen: { [Player]: Entry } = {} -- as last drawn
	local places: { [Player]: number } = {}
	local moved: { [Player]: number } = {} -- places gained (or lost) in the last match
	local leaving: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any -- GetPlayers can still list them
	local rows = MAX_ROWS

	local function slide(f: Frame, x: number, y: number, wait: number, enter: boolean)
		local to = UDim2.fromOffset(x, y - K.PAD)
		if ShieldFx.reducedMotion() then
			f.Position = to
			return
		end
		if enter then
			f.Position = UDim2.fromOffset(x + WIDTH + 40, y - K.PAD)
		end
		TweenService:Create(f, TweenInfo.new(MOVE.Time, MOVE.EasingStyle, MOVE.EasingDirection, 0, false, wait), { Position = to }):Play()
	end

	local function release(player: Player)
		local card = cards[player]
		if card then
			cards[player] = nil
			card.owner = nil
			card.plate.root.Visible = false
			table.insert(spare, card)
		end
	end

	-- Write one player's line. New numbers flash gold, unless the card was someone else's until now.
	local function write(card: Card, entry: Entry)
		local player = entry.player
		local fresh = card.owner ~= player
		card.owner = player
		local own = player == me
		if fresh then
			card.picture.Image = ("rbxthumb://type=AvatarHeadShot&id=%d&w=100&h=100"):format(math.max(player.UserId, 1))
			card.name.Text = entry.name
			card.name.TextColor3 = if own then K.WHITE else OTHERS
			card.mine.Visible = own
			K.paint(card.plate, if own then K.STEEL else K.GUN)
		end
		local level = player:GetAttribute("BR_Level")
		card.level.Visible = typeof(level) == "number" and level > 0
		if typeof(level) == "number" and level > 0 then
			card.level.Text = "LVL " .. level
			LevelBadge.letter(card.level, level)
			card.level.TextSize = math.floor(LevelBadge.style(level).size * 0.75)
		end
		local role = player:GetAttribute("BR_Role")
		local style = if role then (Config.RoleStyles :: any)[role] else nil
		card.role.Visible = style ~= nil
		if style then
			card.role.Text, card.role.TextColor3 = string.upper(role :: any), style.from
		end
		for key, cell in card.cells do
			local value = (entry :: any)[key] :: number
			local before = card.values[key]
			if fresh or value ~= before then
				card.values[key] = value
				cell.Text = tostring(value)
				local color = if value > 0 then K.WHITE else K.DIM
				if fresh or value < before or ShieldFx.reducedMotion() then
					cell.TextColor3 = color
				else
					cell.TextColor3 = K.GOLD
					TweenService:Create(cell, TweenInfo.new(FLASH, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextColor3 = color }):Play()
				end
			end
		end
	end

	-- live: with the numbers as they are now, else as last drawn. enter: every plate slides in from the edge.
	-- before: the places to draw the arrows from.
	local function draw(live: boolean, enter: boolean, before: { [Player]: number }?)
		local list: { Entry } = {}
		for _, player in Players:GetPlayers() do
			if leaving[player] then
				continue
			end
			local entry = if live then nil else seen[player]
			table.insert(list, entry or {
				player = player, name = player.DisplayName,
				wins = stat(player, "Wins"), goals = stat(player, "Goals"), kos = stat(player, "K.O.s"),
			})
		end
		table.sort(list, StandingsRules.before :: any)
		table.clear(places)
		for i, entry in list do
			local player = entry.player
			places[player], seen[player] = i, entry
			if before then
				moved[player] = if before[player] then before[player] - i else 0
			end
		end
		local shown = StandingsRules.places(#list, places[me] or 0, rows)
		local keep: { [Player]: boolean } = {}
		for _, place in shown do
			keep[list[place].player] = true
		end
		for player in cards do
			if not keep[player] then
				release(player)
			end
		end
		for slot, place in shown do
			local entry = list[place]
			local y, wait = HEAD + (slot - 1) * PITCH, if enter then slot * STEP else 0
			local tile = tiles[slot]
			if not tile then
				tile = newTile(root, slot)
				tiles[slot] = tile
			end
			tile.plate.root.Visible = true
			if enter then
				slide(tile.plate.root, 0, y, wait, true)
			end
			local first = place == 1 and entry.wins + entry.goals + entry.kos > 0
			local gained = moved[entry.player] or 0
			K.paint(tile.plate, if first then K.GOLD else K.GUN_HI)
			tile.number.Text = tostring(place)
			tile.number.TextColor3 = if first then K.NAVY else K.WHITE
			K.at(tile.number, 0, 0, TILE_W, if gained ~= 0 then 32 else 44)
			tile.move.Visible = gained ~= 0
			tile.move.Text = (if gained > 0 then "▲" else "▼") .. math.abs(gained)
			tile.move.TextColor3 = if first then K.NAVY elseif gained > 0 then K.GREEN else K.DIM

			local card = cards[entry.player]
			local new = card == nil
			if not card then
				card = table.remove(spare) or newCard(root)
				cards[entry.player] = card
				card.plate.root.Visible = true
			end
			write(card, entry)
			if new or enter or card.y ~= y then
				card.plate.root.ZIndex = if y < card.y then 3 else 2 -- the one going up passes over
				slide(card.plate.root, CARD_X, y, wait, new or enter)
				card.y = y
			end
		end
		for slot = #shown + 1, #tiles do
			tiles[slot].plate.root.Visible = false
		end
	end

	local notice: GuiObject? = nil
	local function rest(): UDim2
		local room = if notice and notice.Visible then NOTICE_TALL * Screen.scale() else 0
		return UDim2.new(1, -SIDE - Screen.edge(gui), 0, TOP + room)
	end
	local function fit()
		local tall = Screen.size(gui).Y
		rootScale.Scale = math.clamp(tall / 720 * 0.82, 0.75, 1.05) * Screen.scale()
		rows = math.clamp(math.floor((tall * MAX_TALL / rootScale.Scale - HEAD) / PITCH), 3, MAX_ROWS)
		root.Size = UDim2.fromOffset(WIDTH, HEAD + rows * PITCH)
		root.Position = rest()
	end

	local open, entered = false, false
	local holding = false -- still showing the standings from before the match
	local turn = 0 -- counts intermissions, so a late thread knows its own is over

	local function comeIn()
		turn += 1
		local mine = turn
		holding = next(seen) ~= nil
		draw(not holding, true)
		if not holding then
			return
		end
		task.delay(#tiles * STEP + MOVE.Time + HOLD, function()
			while turn == mine and ProgressUi.rewardsVisible() do -- it covers the middle of the screen: look there first
				task.wait(0.25)
			end
			if turn ~= mine then
				return
			end
			holding = false
			draw(true, false, table.clone(places))
		end)
	end

	local function sync()
		local vote = State.vote
		local live = vote ~= nil and vote.active == true and not State.inMatch() and not State.inPractice()
		if not live and entered then
			entered, holding = false, false
			turn += 1
			table.clear(moved)
		end
		local now = live and not State.overlayOpen
		if now == open then
			return
		end
		open = now
		gui.Enabled = open
		if not open then
			return
		end
		fit()
		if entered then
			draw(not holding, false) -- back from a menu
		else
			entered = true
			comeIn()
		end
	end

	local queued = false
	local function queue()
		if not open or queued then
			return
		end
		queued = true
		task.defer(function()
			queued = false
			if open then
				draw(not holding, false)
			end
		end)
	end
	local function watch(player: Player)
		player:GetAttributeChangedSignal("BR_Level"):Connect(queue)
		player:GetAttributeChangedSignal("BR_Role"):Connect(queue)
		local folder = player:WaitForChild("leaderstats", 30)
		if folder then
			for _, value in folder:GetChildren() do
				if value:IsA("IntValue") then
					value.Changed:Connect(queue)
				end
			end
		end
		queue()
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		task.spawn(watch, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		leaving[player] = true
		release(player)
		seen[player], places[player], moved[player] = nil, nil, nil
		queue()
	end)

	local function resize()
		if open then
			fit()
			draw(not holding, false)
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	GuiService:GetPropertyChangedSignal("ViewportDisplaySize"):Connect(resize)
	local menu = playerGui:FindFirstChild("BombRushMenu")
	local popup = menu and menu:FindFirstChild("GiftNotice")
	if popup and popup:IsA("GuiObject") then
		notice = popup
		popup:GetPropertyChangedSignal("Visible"):Connect(function()
			if open then
				TweenService:Create(root, MOVE, { Position = rest() }):Play()
			end
		end)
	end
	State.changed.Event:Connect(function(kind: string)
		if kind == "vote" or kind == "match" or kind == "practice" or kind == "visibility" then
			sync()
		end
	end)
	sync()
end

return StandingsUi
