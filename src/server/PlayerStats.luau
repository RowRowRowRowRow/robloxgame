--!strict
-- Lifetime stats and the lobby's RUSH LEGENDS board (2026-12-12 evening sprint, part 9).
-- Real players only (bots never count): every K.O., win and goal (Match's leaderstats bump) adds to
-- the player's unsaved increments, which are merged into their DataStore record (keyed by user ID)
-- with UpdateAsync, so a player in two servers, or a save racing a new K.O., never loses a count.
-- Saves retry with back-off and run every SaveInterval, when the player leaves, and at shutdown.
-- After each save the totals go into one OrderedDataStore per stat, and every RefreshInterval the
-- board shows the top names (not IDs) of each. Without DataStore access (Studio without API access,
-- an outage) everything keeps working on this server's session numbers, and the board says so.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local LifetimeRules = require(Shared.Rules.LifetimeRules)

type Totals = LifetimeRules.Totals

local PlayerStats = {}

local L = Config.Lifetime
local P = Config.Palette

type Entry = { saved: Totals, pending: Totals, saving: boolean }
local entries: { [Player]: Entry } = {}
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
		e = { saved = LifetimeRules.zero(), pending = LifetimeRules.zero(), saving = false }
		entries[player] = e
	end
	return e
end

-- This player's lifetime totals as known now (saved plus unsaved).
function PlayerStats.totals(player: Player): Totals
	local e = entryFor(player)
	return LifetimeRules.merge(e.saved, e.pending)
end

-- Count one stat ("kos", "wins" or "goals") for a real player.
function PlayerStats.add(player: Player?, field: string, n: number?)
	if not player or not player.Parent then
		return
	end
	local e = entryFor(player)
	if (e.pending :: any)[field] ~= nil then
		(e.pending :: any)[field] += n or 1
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
	end
end

-- Put the totals on the ordered boards. Only ever upward, so an older publish finishing late can't
-- overwrite a newer total. Best effort: the next save publishes again.
local function publish(player: Player, totals: Totals)
	for field, board in boards do
		local value = (totals :: any)[field] :: number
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
		publish(player, e.saved)
	end
end

-- The board ----------------------------------------------------------------------------------------

local COLUMNS = { { field = "kos", title = "K.O.s" }, { field = "wins", title = "WINS" }, { field = "goals", title = "GOALS" } }
type Row = { name: TextLabel, value: TextLabel }
local columnLabels: { [string]: { Row } } = {}
local footer: TextLabel? = nil
local names: { [number]: string } = {}

local function nameOf(userId: number): string
	if names[userId] then
		return names[userId]
	end
	local p = Players:GetPlayerByUserId(userId)
	local ok, n = pcall(function()
		return if p then p.DisplayName else Players:GetNameFromUserIdAsync(userId)
	end)
	if ok and type(n) == "string" then
		names[userId] = n -- only successful lookups are kept; a failed one is tried again next time
		return n
	end
	return "Player"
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

-- Build the live board on the lobby leaderboard's screen in `lobby` (Config.Lifetime.Board).
function PlayerStats.buildBoard(lobby: Model)
	local b = L.Board
	local part = Instance.new("Part")
	part.Name = "LegendsBoard"
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Transparency = 1
	part.Size = Vector3.new(b.Size.X, b.Size.Y, 0.1)
	part.CFrame = CFrame.lookAt(b.Centre, b.Centre + b.Facing)
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 40 -- (the row text size below assumes 40)
	sg.LightInfluence = 0
	sg.Brightness = 1.4
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = P.Gunmetal:Lerp(Color3.new(0, 0, 0), 0.35)
	bg.BorderSizePixel = 0
	bg.Parent = sg
	for _, col in COLUMNS do
		local z = b.Zones[col.field]
		local column = Instance.new("Frame")
		column.BackgroundTransparency = 1
		column.Position = UDim2.fromScale(z[1], z[2])
		column.Size = UDim2.fromScale(z[3], z[4])
		column.Parent = bg
		label(column, col.title, UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.2), P.CoreGold, Enum.Font.FredokaOne)
		-- Each row: rank and name on the left (cut short if too long), the count on the right, all at
		-- one text size so a long name doesn't shrink its row.
		local rows: { Row } = {}
		local h = 0.78 / L.BoardRows * 0.86
		local px = math.floor(h * z[4] * b.Size.Y * 40 * 0.72)
		for r = 1, L.BoardRows do
			local y = 0.22 + (r - 1) * (0.78 / L.BoardRows)
			local name = label(column, "", UDim2.fromScale(0, y), UDim2.fromScale(0.68, h), P.WarmWhite, Enum.Font.GothamBold, Enum.TextXAlignment.Left)
			local value = label(column, "", UDim2.fromScale(0.68, y), UDim2.fromScale(0.32, h), P.CoreGold, Enum.Font.GothamBold, Enum.TextXAlignment.Right)
			for _, l in { name, value } do
				l.TextScaled = false
				l.TextSize = px
				l.TextTruncate = Enum.TextTruncate.AtEnd
			end
			table.insert(rows, { name = name, value = value })
		end
		columnLabels[col.field] = rows
	end
	local nz = b.Zones.note
	local note = label(bg, "", UDim2.fromScale(nz[1], nz[2]), UDim2.fromScale(nz[3], nz[4]), P.WarmWhite, Enum.Font.Gotham)
	note.TextWrapped = true
	footer = note
	sg.Parent = part
	part.Parent = lobby
end

local function show(field: string, rows: { { name: string, value: number } })
	local labels = columnLabels[field]
	if not labels then
		return
	end
	for r, l in labels do
		local row = rows[r]
		l.name.Text = if row then ("%d. %s"):format(r, row.name) else ""
		l.value.Text = if row then tostring(row.value) else ""
	end
end

-- Refresh the board: the global top players, or this server's players while offline. Yields.
local function refresh()
	local everyGlobal = true
	for _, col in COLUMNS do
		local rows: { { name: string, value: number } } = {}
		local board = boards[col.field]
		local got = false
		if online and board then
			local ok, page = pcall(function()
				return (board :: OrderedDataStore):GetSortedAsync(false, L.BoardRows):GetCurrentPage()
			end)
			if not ok and noAccess(page) then
				online = false
			elseif ok then
				got = true
				for _, item in page do
					local id = tonumber(item.key)
					if id and item.value > 0 then
						table.insert(rows, { name = nameOf(id), value = item.value })
					end
				end
			end
		end
		if not got then
			everyGlobal = false
			for _, p in Players:GetPlayers() do
				local v = (PlayerStats.totals(p) :: any)[col.field]
				if v > 0 then
					table.insert(rows, { name = p.DisplayName, value = v })
				end
			end
			table.sort(rows, function(a, b)
				return a.value > b.value
			end)
		end
		show(col.field, rows)
	end
	if footer then
		footer.Text = if everyGlobal then "All-time leaders  ·  real players only" else "This server only  ·  lifetime stats offline"
	end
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
			refresh()
			task.wait(L.RefreshInterval)
		end
	end)
end

return PlayerStats
