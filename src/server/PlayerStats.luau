--!strict
-- Lifetime stats and the lobby's RUSH LEGENDS board (2026-12-12 evening sprint, part 9).
-- Real players only (bots never count): every K.O., win, goal and block (Match's leaderstats bump) and each
-- finished match, steal, assist and slam K.O. (Progress, at match end) adds to
-- the player's unsaved increments, which are merged into their DataStore record (keyed by user ID)
-- with UpdateAsync, so a player in two servers, or a save racing a new K.O., never loses a count.
-- Saves retry with back-off and run every SaveInterval, when the player leaves, and at shutdown.
-- After each save the totals go into one OrderedDataStore per stat, and every RefreshInterval the
-- board reads the top BoardTop players of each. In between, this server's own players are laid over that
-- page as their stats change, so a win shows within seconds. Each client draws and scrolls the lists itself
-- (client/LegendsBoard), from attributes on the board's part. Without DataStore access (Studio without API
-- access, an outage) everything keeps working on this server's session numbers, and the board says so.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserService = game:GetService("UserService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local LifetimeRules = require(Shared.Rules.LifetimeRules)

type Totals = LifetimeRules.Totals

local PlayerStats = {}

local L = Config.Lifetime
local P = Config.Palette

-- level: from the progress profile (Progress calls setLevel); 0 until it loads. published: the highest level
-- put on the level board from this server.
type Entry = { saved: Totals, pending: Totals, saving: boolean, level: number, published: number }
local entries: { [Player]: Entry } = {}
local drawBoard: () -> () -- below: redraw the board soon (stats changed)
local online = true -- false after a DataStore call fails for good: the board shows this server only
local store: DataStore? = nil
local boards: { [string]: OrderedDataStore } = {}

local function key(userId: number): string
	return "u_" .. userId
end

-- Studio without API access, or an unpublished place: DataStores can't work on this server at all.
local function noAccess(err: any): boolean
	local e = tostring(err)
	return e:find("StudioAccessToApisNotAllowed") ~= nil
		or e:find("access to APIs is not allowed") ~= nil
		or e:find("publish") ~= nil
		or e:find("403") ~= nil
end

-- Run `fn` (a DataStore call) with retries; returns ok and the result. With no access at all the
-- server switches to offline mode (session numbers only).
local function retry(label: string, fn: () -> any): (boolean, any)
	local lastErr: any = nil
	for attempt = 1, L.Retries do
		local ok, res = pcall(fn)
		if ok then
			return true, res
		end
		lastErr = res
		if noAccess(res) then
			online = false
			break
		end
		task.wait(LifetimeRules.retryDelay(attempt, L.RetryBase, L.RetryCap))
	end
	warn(("[BombRush] lifetime stats: %s failed: %s"):format(label, tostring(lastErr)))
	return false, lastErr
end

local function entryFor(player: Player): Entry
	local e = entries[player]
	if not e then
		e = { saved = LifetimeRules.zero(), pending = LifetimeRules.zero(), saving = false, level = 0, published = 0 }
		entries[player] = e
	end
	return e
end

-- This player's lifetime totals as known now (saved plus unsaved).
function PlayerStats.totals(player: Player): Totals
	local e = entryFor(player)
	return LifetimeRules.merge(e.saved, e.pending)
end

-- A board column's value for this player: a lifetime total, or the level.
local function valueOf(player: Player, field: string): number
	if field == "level" then
		return entryFor(player).level
	end
	return (PlayerStats.totals(player) :: any)[field] or 0
end

-- The totals as attributes (BR_Life_<field>), for the client's STATS panel.
local function mirror(player: Player)
	if player.Parent then
		local t = PlayerStats.totals(player)
		for _, f in LifetimeRules.FIELDS do
			player:SetAttribute("BR_Life_" .. f, (t :: any)[f])
		end
	end
end

-- Count one stat (a LifetimeRules field) for a real player.
function PlayerStats.add(player: Player?, field: string, n: number?)
	if not player or not player.Parent then
		return
	end
	local e = entryFor(player)
	if (e.pending :: any)[field] ~= nil then
		(e.pending :: any)[field] += n or 1
		mirror(player)
		drawBoard()
	end
end

local function load(player: Player)
	local e = entryFor(player)
	local s = store
	if not s or not online then
		return
	end
	local ok, res = retry("load " .. player.UserId, function()
		return s:GetAsync(key(player.UserId))
	end)
	if ok then
		e.saved = LifetimeRules.normalize(res)
		mirror(player)
		drawBoard()
	end
end

-- Put the totals on the ordered boards. Only ever upward, so an older publish finishing late can't
-- overwrite a newer total. Best effort: the next save publishes again.
local function publish(player: Player, totals: Totals)
	for field, board in boards do
		local value = (totals :: any)[field] :: number?
		if value == nil then
			continue -- the level board: setLevel publishes it
		end
		local ok, err = pcall(function()
			board:UpdateAsync(tostring(player.UserId), function(old)
				return math.max(if type(old) == "number" then old else 0, value)
			end)
		end)
		if not ok then
			warn(("[BombRush] lifetime board %s: %s"):format(field, tostring(err)))
		end
	end
end

type Row = LifetimeRules.Rank
-- Each stat's last global page (nil: none read, so the board shows this server's players only).
local pages: { [string]: { Row } } = {}

-- Write this player's unsaved increments (if any). Yields.
local function save(player: Player)
	local e = entries[player]
	local s = store
	if not e or e.saving or LifetimeRules.isEmpty(e.pending) or not s or not online then
		return
	end
	e.saving = true
	local snapshot = LifetimeRules.copy(e.pending)
	local opId = HttpService:GenerateGUID(false) -- one per save: a retry that already committed is skipped
	local ok, res = retry("save " .. player.UserId, function()
		return s:UpdateAsync(key(player.UserId), function(old)
			return LifetimeRules.apply(old, snapshot, opId, L.KeepOps)
		end)
	end)
	e.saving = false
	if ok then
		LifetimeRules.subtract(e.pending, snapshot)
		e.saved = LifetimeRules.normalize(res)
		-- Into the page in hand too, so the row stays when the player leaves before the next page read.
		for field, page in pages do
			local row = { id = player.UserId, name = player.DisplayName, value = if field == "level" then e.level else (e.saved :: any)[field] }
			pages[field] = LifetimeRules.board(page, { row }, L.BoardTop)
		end
		drawBoard()
		publish(player, e.saved)
	end
end

-- The player's current level (Progress: on every send for this server's board, and with saved = true once
-- the XP behind it is written). Only a saved level goes on the global level board, so a failed save can't
-- leave an unearned level there (the board only ever goes up). An unpublished level is tried again on
-- each later call.
function PlayerStats.setLevel(player: Player, level: number, saved: boolean?)
	if not player.Parent then
		return
	end
	local e = entryFor(player)
	if level ~= e.level then
		e.level = level
		drawBoard()
	end
	local board = boards.level
	if saved and board and online and level > e.published then
		e.published = level
		task.spawn(function()
			local ok, err = pcall(function()
				board:UpdateAsync(tostring(player.UserId), function(old)
					return math.max(if type(old) == "number" then old else 0, level)
				end)
			end)
			if not ok then
				e.published = 0 -- try again on the next change
				warn(("[BombRush] lifetime board level: %s"):format(tostring(err)))
			end
		end)
	end
end

-- The board ----------------------------------------------------------------------------------------

local COLUMNS = { "kos", "wins", "level" }
local boardPart: Part? = nil
local NO_NAME = "Player"
local names: { [number]: string } = {} -- display names, as live rows show them

-- Look up the display names of `ids` that aren't known yet, in one request, the first NameLimit of them. False if
-- some are still missing (more than that, or the request failed): they are tried again next time. Yields.
local function learnNames(ids: { number }): boolean
	local missing: { number } = {}
	local asked: { [number]: boolean } = {}
	local all = true
	for _, id in ids do
		if not names[id] and not asked[id] then
			if #missing >= L.NameLimit then
				all = false
				break
			end
			asked[id] = true
			table.insert(missing, id)
		end
	end
	if #missing == 0 then
		return true
	end
	local ok, infos = pcall(function()
		return UserService:GetUserInfosByUserIdsAsync(missing)
	end)
	if not ok then
		warn("[BombRush] lifetime board names: " .. tostring(infos))
		return false
	end
	for _, info in infos do
		names[info.Id] = info.DisplayName
	end
	for _, id in missing do
		names[id] = names[id] or NO_NAME -- answered without this one: the account is gone
	end
	return all
end

local function label(parent: Instance, text: string, pos: UDim2, size: UDim2, color: Color3, font: Enum.Font, align: Enum.TextXAlignment?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position, l.Size = pos, size
	l.Font = font
	l.Text = text
	l.TextScaled = true
	l.TextColor3 = color
	l.TextXAlignment = align or Enum.TextXAlignment.Center
	l.Parent = parent
	return l
end

-- The podiums ---------------------------------------------------------------------------------------
-- The top three by Config.Lifetime.Podiums.Field (wins) stand on the leaderboard's podiums as their own
-- avatars (still, anchored, non-colliding; not combatants), with their name and count on a plaque.

type Slot = { plaque: SurfaceGui, name: TextLabel, value: TextLabel, id: number?, avatar: Model?, gen: number, loadingGen: number? }
local slots: { Slot } = {}
local podiumFolder: Folder? = nil

-- The player's avatar as a still R15 model standing at `spot` facing `facing`, or nil. Yields.
local function avatar(userId: number, spot: Vector3, facing: Vector3): Model?
	local ok, model = pcall(function()
		local desc = Players:GetHumanoidDescriptionFromUserId(userId)
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then
		warn(("[BombRush] podium avatar %d: %s"):format(userId, tostring(model)))
		return nil
	end
	local m = model :: Model
	local humanoid = m:FindFirstChildOfClass("Humanoid")
	local root = m:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root then
		m:Destroy()
		return nil
	end
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath = false
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch = true, false, false, false
		elseif d:IsA("LocalScript") or d:IsA("Script") then
			d:Destroy() -- the Animate script: the figure stands still
		end
	end
	m.PrimaryPart = root
	local at = spot + Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0)
	m:PivotTo(CFrame.lookAt(at, at + facing))
	m.Name = "PodiumAvatar"
	return m
end

-- A plaque on the front of each podium carries the name and count (a label over the
-- avatar's head would cover the board behind it).
local function buildPodiums(lobby: Model)
	local c = L.Podiums
	local folder = Instance.new("Folder")
	folder.Name = "Podiums"
	for rank, spot in c.Spots do
		local plaque = Instance.new("Part")
		plaque.Name = "PodiumPlaque" .. rank
		plaque.Anchored, plaque.CanCollide, plaque.CanQuery, plaque.CanTouch, plaque.CastShadow = true, false, false, false, false
		plaque.Transparency = 1
		plaque.Size = Vector3.new(c.PlaqueSize.X, c.PlaqueSize.Y, 0.05)
		local at = Vector3.new(spot.X, c.PlaqueHeight, spot.Z) + c.Facing * c.PlaqueOffset
		plaque.CFrame = CFrame.lookAt(at, at + c.Facing) * CFrame.Angles(math.rad(c.PlaqueTilt), 0, 0)
		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Front
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 60
		sg.LightInfluence = 0
		sg.Brightness = 1.4
		sg.Enabled = false
		local name = label(sg, "", UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.6), P.WarmWhite, Enum.Font.GothamBold)
		name.TextStrokeTransparency = 0.5
		local value = label(sg, "", UDim2.fromScale(0, 0.6), UDim2.fromScale(1, 0.4), P.CoreGold, Enum.Font.FredokaOne)
		value.TextStrokeTransparency = 0.5
		sg.Parent = plaque
		plaque.Parent = folder
		slots[rank] = { plaque = sg, name = name, value = value, gen = 0 }
	end
	folder.Parent = lobby
	podiumFolder = folder
end

-- Put the top rows on the podiums. A podium loads a new avatar when its player changes, or again
-- when an earlier load failed; loads run in their own threads (gen drops a stale one).
local function showPodiums(rows: { Row })
	local c = L.Podiums
	for rank, slot in slots do
		local row = rows[rank]
		slot.plaque.Enabled = row ~= nil
		slot.name.Text = if row then row.name else ""
		slot.value.Text = if row then ("%d %s"):format(row.value, c.Unit) else ""
		local id = if row then row.id else nil
		if id ~= slot.id then
			slot.id = id
			slot.gen += 1
			if slot.avatar then
				slot.avatar:Destroy()
				slot.avatar = nil
			end
		end
		if id and not slot.avatar and slot.loadingGen ~= slot.gen then
			local gen = slot.gen
			slot.loadingGen = gen
			task.spawn(function()
				local m = avatar(id, c.Spots[rank], c.Facing)
				if slot.loadingGen == gen then
					slot.loadingGen = nil
				end
				if m and slot.gen == gen and podiumFolder then
					m.Parent = podiumFolder
					slot.avatar = m
				elseif m then
					m:Destroy() -- the podium changed hands while this one loaded
				end
			end)
		end
	end
end

-- The board's part on the lobby leaderboard's screen in `lobby` (Config.Lifetime.Board). It only carries the
-- lists (`share`); each client draws them on it.
function PlayerStats.buildBoard(lobby: Model)
	local b = L.Board
	local part = Instance.new("Part")
	part.Name = "LegendsBoard"
	part.Anchored, part.CanCollide, part.CanTouch, part.CastShadow = true, false, false, false
	part.CanQuery = true -- or the lists on it would get no input
	part.Transparency = 1
	part.Size = Vector3.new(b.Size.X, b.Size.Y, 0.1)
	part.CFrame = CFrame.lookAt(b.Centre, b.Centre + b.Facing)
	boardPart = part
	part.Parent = lobby
	buildPodiums(lobby)
end

-- Give the clients one column, best first: BR_Rows_<field>, a JSON list of { name, value }.
local function share(field: string, rows: { Row })
	if boardPart then
		local list = table.create(#rows)
		for i, row in rows do
			list[i] = { row.name, row.value } :: { any }
		end
		boardPart:SetAttribute("BR_Rows_" .. field, HttpService:JSONEncode(list))
	end
end

-- Show the last global pages with this server's players' current totals over them.
local function draw()
	local everyGlobal = true
	for _, field in COLUMNS do
		local live: { Row } = {}
		for _, p in Players:GetPlayers() do
			table.insert(live, { id = p.UserId, name = p.DisplayName, value = valueOf(p, field) })
		end
		everyGlobal = everyGlobal and pages[field] ~= nil
		local rows = LifetimeRules.board(pages[field] or {}, live, L.BoardTop)
		share(field, rows)
		if field == L.Podiums.Field then
			showPodiums(rows)
		end
	end
	if boardPart then
		boardPart:SetAttribute("BR_Global", everyGlobal) -- false: this server's players only
	end
end

local drawing = false
drawBoard = function()
	if not drawing then
		drawing = true
		task.delay(L.DrawDelay, function()
			drawing = false
			draw()
		end)
	end
end

-- Read the global pages again, then redraw. A failed read keeps the last page. False if some names are
-- still missing. Yields.
local function refresh(): boolean
	local read: { [string]: { Row } } = {}
	for _, field in COLUMNS do
		local board = boards[field]
		if online and board then
			local ok, page = pcall(function()
				return (board :: OrderedDataStore):GetSortedAsync(false, L.BoardTop):GetCurrentPage()
			end)
			if not ok and noAccess(page) then
				online = false
			elseif ok then
				local rows: { Row } = {}
				for _, item in page do
					local id = tonumber(item.key)
					if id and item.value > 0 then
						table.insert(rows, { id = id, name = NO_NAME, value = item.value })
					end
				end
				read[field] = rows
			end
		end
	end
	-- Names for the best ranks of every column first: any that must wait are far down a list. A column that couldn't
	-- be read keeps its page, which may still be missing some.
	local ids: { number } = {}
	for rank = 1, L.BoardTop do
		for _, field in COLUMNS do
			local rows = read[field] or pages[field]
			if rows and rows[rank] then
				table.insert(ids, rows[rank].id)
			end
		end
	end
	local named = learnNames(ids)
	for _, field in COLUMNS do
		local rows = read[field] or pages[field]
		if rows then
			for _, row in rows do
				row.name = names[row.id] or row.name
			end
			-- Over the page in hand, not instead of it: a save may have finished while this one was read.
			pages[field] = LifetimeRules.board(pages[field] or {}, rows, L.BoardTop)
		end
	end
	draw()
	return named
end

function PlayerStats.start()
	if L.Enabled then
		local ok, res = pcall(function()
			return DataStoreService:GetDataStore(L.Store)
		end)
		if ok then
			store = res
			for field, name in L.Boards do
				local okB, b = pcall(function()
					return DataStoreService:GetOrderedDataStore(name)
				end)
				if okB then
					boards[field] = b
				end
			end
		else
			online = false
			warn("[BombRush] lifetime stats offline: " .. tostring(res))
		end
	else
		online = false
	end

	local function joined(player: Player)
		entryFor(player)
		task.spawn(load, player)
	end
	Players.PlayerAdded:Connect(joined)
	for _, p in Players:GetPlayers() do
		joined(p)
	end
	-- Wait for a save in flight, then write what's left (increments made meanwhile included).
	local function flush(player: Player)
		local e = entries[player]
		local t0 = os.clock()
		while e and e.saving and os.clock() - t0 < 30 do
			task.wait(0.1)
		end
		save(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		drawBoard()
		flush(player)
		entries[player] = nil
	end)
	game:BindToClose(function()
		local left = 0
		for player in entries do
			left += 1
			task.spawn(function()
				flush(player)
				left -= 1
			end)
		end
		local t0 = os.clock()
		while left > 0 and os.clock() - t0 < 25 do
			task.wait(0.2)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(L.SaveInterval)
			for player in entries do
				task.spawn(save, player)
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(if refresh() then L.RefreshInterval else L.NameRetry)
		end
	end)
end

return PlayerStats
