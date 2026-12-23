--!strict
-- Progression (docs/PROGRESSION_COMPARISON.md, the merged MVP): XP and levels, coins, the match
-- payout, first win of the day, daily quests, buying and equipping.
-- Pure: no Roblox APIs. The tunables come in as `cfg` (Config.Progress on the server; the tests pass
-- their own). The server (server/Progress.luau) owns the saved profile and calls these.

local ProgressRules = {}

-- done: target reached; claimed: its coins and XP were collected (the player presses CLAIM).
export type Quest = { kind: string, target: number, progress: number, coins: number, xp: number, done: boolean, claimed: boolean }
export type Daily = { day: number, firstWin: boolean, quests: { Quest }, rerolled: boolean,
	played: number, paid: { [string]: boolean }, casePaid: boolean }
-- item: given for good, or ifOwned extra coins to a player who already has it. case: "premium" adds one
-- unopened Premium Case (a calendar day's prize).
export type Reward = { kind: string, key: string, day: number, coins: number, xp: number, item: string?, ifOwned: number?, case: string? }
export type CoinPack = { id: string, coins: number, productId: number, label: string }
export type Profile = {
	settings: { [string]: any }?, -- validated separately by SettingsRules
	v: number,
	xp: number,
	coins: number,
	owned: { [string]: boolean },
	equipped: { ability: string, skin: string },
	daily: Daily,
	calendarDay: number, -- UTC day last paid, independent of the rotating daily block
	calendarStep: number, -- last paid step, zero for a new profile
	redeemed: { [string]: boolean },
	cases: { free: number, premium: number }, -- unopened: earned Hammer Cases, bought Premium Cases
	receipts: { string }, -- confirmed PurchaseIds, oldest first
	relays: number, -- lifetime Relay credits (as helper)
	tutorial: boolean, -- finished the tutorial, or was playing before there was one
	tutorialOffered: boolean, -- has seen the popup that offers it: once is enough
}

-- What happened to one player in one match (server/Progress tallies it from Match's events).
export type Summary = {
	friends: number, -- confirmed at match end, including for deferred payouts
	coinPass: boolean?, -- ownership at match end, nil during the short server retry
	finished: boolean, -- in the roster at the end and active enough (else nothing is paid)
	won: boolean,
	kos: number,
	steals: number,
	blocks: number,
	goals: number,
	relays: number, -- Relay credits as the helper
	assists: number, -- teammates' K.O.s set up by a bash
	pickups: number,
	slamKos: number,
	botKos: number, -- of `kos`, how many were bots (paid at cfg.BotKoFactor)
}

-- One line of the results screen.
export type Line = { label: string, coins: number, xp: number }

export type Report = {
	lines: { Line },
	baseCoins: number, -- finish, win and capped actions
	coinPass: boolean?, -- once decided, even a repeated confirmation cannot pay twice
	coins: number,
	xp: number,
	levelBefore: number,
	levelAfter: number,
	xpBefore: number, -- total XP before and after (the client animates the bar from these)
	xpAfter: number,
	rewards: { { level: number, coins: number } },
	quests: { { kind: string, coins: number, xp: number } }, -- quests finished by this match
	firstWin: boolean,
	cases: number, -- free Hammer Cases earned (levels, all daily quests)
}

ProgressRules.VERSION = 1

function ProgressRules.emptySummary(): Summary
	return { friends = 0, coinPass = false, finished = false, won = false, kos = 0, steals = 0, blocks = 0, goals = 0, relays = 0, assists = 0, pickups = 0, slamKos = 0, botKos = 0 }
end

-- One display clock for all reward rows and XP segments. Skipping seeks to the
-- same endpoint as natural completion, without running any payout code.
function ProgressRules.rewardFrame(cfg: any, report: Report, elapsed: number, skip: boolean): (number, number, number, boolean)
	local rows = #report.lines
	local gained = report.levelAfter - report.levelBefore
	local barTime = elapsed - rows * cfg.RewardRowTime
	local lastTime = barTime - gained * cfg.RewardLevelTime
	if skip or lastTime >= cfg.RewardFillTime then
		return rows, report.levelAfter, 1, true
	end
	if barTime < 0 then
		return math.floor(elapsed / cfg.RewardRowTime), report.levelBefore, 0, false
	end
	if lastTime < 0 then
		local segment = barTime / cfg.RewardLevelTime
		return rows, report.levelBefore + math.floor(segment), segment % 1, false
	end
	return rows, report.levelAfter, lastTime / cfg.RewardFillTime, false
end

-- Levels ---------------------------------------------------------------------------------------------

-- XP from `level` to the next: cfg.FirstLevelXp for level 1, then cfg.LevelBase + cfg.LevelStep per
-- level, capped at cfg.LevelCap.
function ProgressRules.xpToNext(cfg: any, level: number): number
	if level <= 1 then
		return cfg.FirstLevelXp
	end
	return math.min(cfg.LevelBase + cfg.LevelStep * (level - 2), cfg.LevelCap)
end

-- The level reached with `xp` in total, the XP into that level and the XP it needs.
function ProgressRules.level(cfg: any, xp: number): (number, number, number)
	local level, left = 1, math.max(0, xp)
	while true do
		local need = ProgressRules.xpToNext(cfg, level)
		if left < need then
			return level, left, need
		end
		left -= need
		level += 1
	end
end

-- The place in `list` (ordered by `at`, the first at level 1) of the last milestone reached at `level`.
function ProgressRules.milestone(list: { any }, level: number): number
	local found = 1
	for i, m in list do
		if level >= m.at then
			found = i
		end
	end
	return found
end

-- The coins for reaching `level`.
function ProgressRules.levelReward(cfg: any, level: number): number
	return math.min(cfg.LevelCoinsBase + cfg.LevelCoinsStep * level, cfg.LevelCoinsCap)
end

-- Profiles -------------------------------------------------------------------------------------------

local function newDaily(day: number): Daily
	return { day = day, firstWin = false, quests = {}, rerolled = false, played = 0, paid = {}, casePaid = false }
end

local function freeCases(cfg: any, key: string): number
	return if cfg.Cases then cfg.Cases[key] else 0
end

function ProgressRules.new(cfg: any): Profile
	local owned = {}
	for _, id in cfg.StarterItems do
		owned[id] = true
	end
	return {
		v = ProgressRules.VERSION,
		xp = 0,
		coins = 0,
		owned = owned,
		equipped = { ability = cfg.DefaultAbility, skin = cfg.DefaultSkin },
		daily = newDaily(-1),
		calendarDay = -1,
		calendarStep = 0,
		redeemed = {},
		cases = { free = freeCases(cfg, "FreeStart"), premium = 0 },
		receipts = {},
		relays = 0,
		tutorial = false,
		tutorialOffered = false,
	}
end

local function num(v: any): number
	return if type(v) == "number" and v == v and v >= 0 and v < 1e12 then math.floor(v) else 0
end

-- Is this developer product one Premium Case? Never also a coin pack (a duplicated id sells nothing).
-- Is this product id also a Robux item listing (cfg.ItemProducts)? Then no other catalogue may claim it.
local function listedItem(cfg: any, productId: number): boolean
	if type(cfg.ItemProducts) == "table" then
		for _, row in cfg.ItemProducts do
			if type(row) == "table" and row.productId == productId then
				return true
			end
		end
	end
	return false
end

function ProgressRules.casePack(cfg: any, productId: any): boolean
	local id = cfg.Cases and cfg.Cases.premium.productId
	if type(productId) ~= "number" or productId <= 0 or productId % 1 ~= 0 or productId ~= id then
		return false
	end
	for _, pack in cfg.CoinPacks do
		if pack.productId == productId then
			return false
		end
	end
	return not listedItem(cfg, productId)
end

-- Only developer product ids from the configured catalog can fund a deposit.
-- Fail closed on duplicate ids as well as disabled or malformed packs.
function ProgressRules.coinPack(cfg: any, productId: any): CoinPack?
	if type(productId) ~= "number" or productId <= 0 or productId % 1 ~= 0 or type(cfg.CoinPacks) ~= "table" then
		return nil
	end
	local match: CoinPack? = nil
	for _, pack in cfg.CoinPacks do
		if type(pack) == "table" and pack.productId == productId then
			if match or num(pack.coins) == 0 or num(pack.coins) ~= pack.coins then
				return nil
			end
			match = pack
		end
	end
	if (cfg.Cases and cfg.Cases.premium.productId == productId) or listedItem(cfg, productId) then
		return nil
	end
	return match
end

-- The Robux item listing (cfg.ItemProducts) for this product id, if it names a real item and no other grant.
function ProgressRules.itemPack(cfg: any, productId: any): { item: string, productId: number }?
	if type(productId) ~= "number" or productId <= 0 or productId % 1 ~= 0 or type(cfg.ItemProducts) ~= "table" then
		return nil
	end
	local match = nil
	for _, row in cfg.ItemProducts do
		if type(row) == "table" and row.productId == productId then
			if match or type(row.item) ~= "string" or not cfg.Items[row.item] then
				return nil
			end
			match = row
		end
	end
	if match and cfg.Cases and cfg.Cases.premium.productId == productId then
		return nil
	end
	if match and type(cfg.CoinPacks) == "table" then
		for _, pack in cfg.CoinPacks do
			if type(pack) == "table" and pack.productId == productId then
				return nil -- one id, two grants: sell neither
			end
		end
	end
	return match
end

function ProgressRules.validPurchaseId(id: any): boolean
	return type(id) == "string" and #id > 0 and #id <= 128 and not id:find("[^!-~]")
end

-- No XP, quest credit or match multipliers. The same operation runs on the private
-- save image and, only once confirmed, on the live balance.
function ProgressRules.depositPurchase(cfg: any, p: Profile, productId: any, purchaseId: any): boolean
	local pack = ProgressRules.coinPack(cfg, productId)
	local case = ProgressRules.casePack(cfg, productId)
	local listing = ProgressRules.itemPack(cfg, productId)
	if not (pack or case or listing) or not ProgressRules.validPurchaseId(purchaseId) or table.find(p.receipts, purchaseId) then
		return false
	end
	if listing then
		p.owned[listing.item] = true -- buying an owned item again still clears the receipt
	elseif pack then
		local balance = p.coins + pack.coins
		if num(balance) ~= balance then
			return false -- a balance that would not survive normalization
		end
		p.coins = balance
	else
		p.cases.premium += 1 -- opened separately, so a dropped connection can't lose it
	end
	table.insert(p.receipts, purchaseId)
	if #p.receipts > cfg.ReceiptLimit then
		table.remove(p.receipts, 1)
	end
	return true
end

-- String keys keep a partially claimed track a dictionary on both Roblox transports.
-- Is this claim one of the rewards marked `big` (the louder claim sound)?
function ProgressRules.bigReward(cfg: any, r: Reward): boolean
	if r.kind == "calendar" then
		local row = cfg.Calendar[tonumber(r.key)]
		return row ~= nil and row.big == true
	elseif r.kind == "playtime" then
		for _, row in cfg.Playtime do
			if ProgressRules.milestoneKey(row.seconds) == r.key then
				return row.big == true
			end
		end
	end
	return false
end

function ProgressRules.milestoneKey(seconds: number): string
	return "t" .. seconds
end

-- A stored profile (or nil, or anything malformed) as a clean one. Unknown items are dropped and a
-- missing or unowned equipped item falls back to the default.
function ProgressRules.normalize(cfg: any, raw: any): Profile
	local p = ProgressRules.new(cfg)
	if type(raw) ~= "table" then
		return p
	end
	p.xp, p.coins, p.relays = num(raw.xp), num(raw.coins), num(raw.relays)
	p.tutorial = raw.tutorial ~= false -- missing: saved before the tutorial, so not a new player
	p.tutorialOffered = raw.tutorialOffered == true
	if type(raw.owned) == "table" then
		for id, has in raw.owned do
			if has == true and cfg.Items[id] then
				p.owned[id] = true
			end
		end
	end
	if type(raw.equipped) == "table" then
		local a, s = raw.equipped.ability, raw.equipped.skin
		-- Only an owned ability stays equipped (old records may hold an unowned former trial).
		if type(a) == "string" and p.owned[a] and cfg.Items[a] and cfg.Items[a].kind == "ability" then
			p.equipped.ability = a
		end
		if type(s) == "string" and p.owned[s] and cfg.Items[s].kind == "skin" then
			p.equipped.skin = s
		end
	end
	if type(raw.cases) == "table" then -- missing on profiles from before cases: they keep the starting ones
		p.cases.free, p.cases.premium = num(raw.cases.free), num(raw.cases.premium)
	end
	if type(raw.calendarDay) == "number" and raw.calendarDay >= 0 then
		p.calendarDay = num(raw.calendarDay)
		p.calendarStep = math.min(num(raw.calendarStep), #cfg.Calendar)
	end
	-- Keep receipts even for retired codes. Never depend on the current catalog for this.
	if type(raw.redeemed) == "table" then
		for key, paid in raw.redeemed do
			if type(key) == "string" and paid == true then
				p.redeemed[key] = true
			end
		end
	end
	-- Scan back from the newest. Bad entries and duplicates consume no slots.
	if type(raw.receipts) == "table" then
		local seen: { [string]: boolean } = {}
		for i = #raw.receipts, 1, -1 do
			local id = raw.receipts[i]
			if ProgressRules.validPurchaseId(id) and not seen[id] then
				table.insert(p.receipts, 1, id)
				seen[id] = true
				if #p.receipts >= cfg.ReceiptLimit then
					break
				end
			end
		end
	end
	local d = raw.daily
	if type(d) == "table" and type(d.day) == "number" then
		p.daily = newDaily(math.floor(d.day))
		if type(d.played) == "number" and d.played >= 0 and d.played <= 86400 then
			p.daily.played = d.played -- preserve fractions across short sessions
		end
		if type(d.paid) == "table" then
			for _, milestone in cfg.Playtime do
				local key = ProgressRules.milestoneKey(milestone.seconds)
				p.daily.paid[key] = d.paid[key] == true
			end
		end
		p.daily.firstWin, p.daily.rerolled = d.firstWin == true, d.rerolled == true
		p.daily.casePaid = d.casePaid == true
		if type(d.quests) == "table" then
			for _, q in d.quests do
				if type(q) == "table" and type(q.kind) == "string" and cfg.Quests[q.kind] then
					table.insert(p.daily.quests, {
						kind = q.kind,
						target = math.max(1, num(q.target)),
						progress = num(q.progress),
						coins = num(q.coins),
						xp = num(q.xp),
						done = q.done == true,
						-- Saves from before claiming paid done quests at once.
						claimed = q.done == true and q.claimed ~= false,
					})
				end
			end
		end
	end
	return p
end

-- Offer this player the tutorial? Only to someone new, and only once, whatever they answer.
function ProgressRules.offerTutorial(p: Profile): boolean
	return not p.tutorial and not p.tutorialOffered
end

-- They finished the tutorial. Returns the coins it paid: once per profile, then none.
function ProgressRules.finishTutorial(cfg: any, p: Profile): number
	if p.tutorial then
		return 0
	end
	p.tutorial = true
	p.coins += cfg.TutorialCoins
	return cfg.TutorialCoins
end

-- Days ------------------------------------------------------------------------------------------------

-- The UTC day number of server time `t` (seconds).
function ProgressRules.day(t: number): number
	return math.floor(t / 86400)
end

-- A small deterministic generator (the same quests for a player all day, on any server).
local function rng(seed: number): () -> number
	local s = seed % 2147483647
	if s <= 0 then
		s += 2147483646
	end
	return function(): number
		s = (s * 48271) % 2147483647
		return s / 2147483647
	end
end

-- Today's quests for a player: one from each difficulty in cfg.QuestTiers order, picked by
-- (day, userId, salt). Kinds in `exclude` are skipped where the tier has another choice.
function ProgressRules.rollQuests(cfg: any, day: number, userId: number, salt: number?, exclude: { [string]: boolean }?): { Quest }
	local r = rng(day * 7919 + userId * 104729 + (salt or 0) * 15485863 + 1)
	local quests: { Quest } = {}
	for _, tier in cfg.QuestTiers do
		local pool, fallback = {}, {}
		for kind, q in cfg.Quests do
			if q.tier == tier then
				table.insert(fallback, kind)
				if not (exclude and exclude[kind]) then
					table.insert(pool, kind)
				end
			end
		end
		if #pool == 0 then
			pool = fallback
		end
		table.sort(pool)
		if #pool > 0 then
			local kind = pool[math.floor(r() * #pool) + 1]
			local q = cfg.Quests[kind]
			table.insert(quests, { kind = kind, target = q.target, progress = 0, coins = q.coins, xp = q.xp, done = false, claimed = false })
		end
	end
	return quests
end

-- Bring the daily block up to `day` (new quests, first win available again). True if it changed.
-- Never goes back: a late payout from yesterday counts toward today's block.
function ProgressRules.rollDay(cfg: any, p: Profile, day: number, userId: number): boolean
	if p.daily.day >= day then
		return false
	end
	p.daily = newDaily(day)
	p.daily.quests = ProgressRules.rollQuests(cfg, day, userId)
	return true
end

-- The cursor belongs to the live session only. Never count time between sessions, nor any after
-- `activeUntil` (the last accepted action plus cfg.ActiveWindow), if given.
-- Include just the part of the interval after midnight, even if a match rolled the day first.
function ProgressRules.advance(cfg: any, p: Profile, userId: number, cursor: number, now: number, activeUntil: number?): (number, boolean)
	if now < cursor then
		return cursor, false
	end
	local changed = ProgressRules.rollDay(cfg, p, ProgressRules.day(now), userId)
	local start = math.max(cursor, p.daily.day * 86400)
	p.daily.played = math.min(86400, p.daily.played + math.max(0, math.min(now, activeUntil or now) - start))
	return now, changed
end

-- The client also uses this to draw the track. Keep day seven visible until tomorrow.
function ProgressRules.calendar(cfg: any, step: number, last: number, day: number): (number, boolean)
	if last >= day then
		return step, false
	end
	return step % #cfg.Calendar + 1, true
end

-- Replace today's unfinished quests once a day (the free reroll). Finished ones stay.
function ProgressRules.reroll(cfg: any, p: Profile, userId: number): boolean
	if p.daily.rerolled then
		return false
	end
	local current = {}
	for _, q in p.daily.quests do
		current[q.kind] = true
	end
	local fresh = ProgressRules.rollQuests(cfg, p.daily.day, userId, 1, current)
	for i, q in p.daily.quests do
		if not q.done and fresh[i] then
			p.daily.quests[i] = fresh[i]
		end
	end
	p.daily.rerolled = true
	return true
end

-- Can `p` use ability `id` (owned)?
function ProgressRules.canUseAbility(cfg: any, p: Profile, id: string): boolean
	local item = cfg.Items[id]
	if not item or item.kind ~= "ability" then
		return false
	end
	return p.owned[id] == true
end

-- The match payout ---------------------------------------------------------------------------------

-- How far a match moves each quest stat (cfg.Quests[kind].stat).
local QUEST_COUNTS: { [string]: (Summary) -> number } = {
	play = function(s)
		return if s.finished then 1 else 0
	end,
	win = function(s)
		return if s.finished and s.won then 1 else 0
	end,
	kos = function(s)
		return s.kos
	end,
	blocks = function(s)
		return s.blocks
	end,
	goals = function(s)
		return s.goals
	end,
	steals = function(s)
		return s.steals
	end,
	relays = function(s)
		return s.relays
	end,
	slamKos = function(s)
		return s.slamKos
	end,
}
ProgressRules.QUEST_COUNTS = QUEST_COUNTS

-- Coins and XP for a match, as result lines. Action rows (K.O.s, steals, blocks, goals, Relays, assists) are
-- each capped per match (cfg.Pay[row].cap) and together at cfg.ActionCoinCap / ActionXpCap; bot K.O.s
-- pay cfg.BotKoFactor. Nothing is paid unless the match was finished.
function ProgressRules.payout(cfg: any, s: Summary): { Line }
	local lines: { Line } = {}
	if not s.finished then
		return lines
	end
	local P = cfg.Pay
	table.insert(lines, { label = "Match played", coins = P.finish.coins, xp = P.finish.xp })
	local actionCoins, actionXp = 0, 0
	-- worth: how many full-price ones `count` pays as, if not all of them pay in full
	local function action(label: string, row: any, count: number, worth: number?)
		local n = math.min(count, row.cap)
		if n <= 0 then
			return
		end
		local c = math.floor(row.coins * (worth or n) + 0.5)
		local x = math.floor(row.xp * (worth or n) + 0.5)
		c = math.max(0, math.min(c, cfg.ActionCoinCap - actionCoins))
		x = math.max(0, math.min(x, cfg.ActionXpCap - actionXp))
		if c <= 0 and x <= 0 then
			return
		end
		actionCoins += c
		actionXp += x
		table.insert(lines, { label = label, coins = c, xp = x })
	end
	-- Human and bot K.O.s share one cap (human ones first: they pay more) and one line, which doesn't say who was a bot.
	local humanKos = math.min(math.max(0, s.kos - s.botKos), P.ko.cap)
	local botKos = math.min(s.botKos, P.ko.cap - humanKos)
	action(("K.O.s x%d"):format(humanKos + botKos), P.ko, humanKos + botKos, humanKos + botKos * cfg.BotKoFactor)
	action(("Steals x%d"):format(s.steals), P.steal, s.steals)
	action(("Blocks x%d"):format(s.blocks), P.block, s.blocks)
	action(("Goals x%d"):format(s.goals), P.goal, s.goals)
	action(("Relays x%d"):format(s.relays), P.relay, s.relays)
	action(("Assists x%d"):format(s.assists), P.assist, s.assists)
	if s.won then
		table.insert(lines, { label = "Win", coins = P.win.coins, xp = P.win.xp })
	end
	return lines
end

-- The coins and XP from the action rows alone (no finish or win), as the match stands: the reward pops
-- show the change in these, so they match the final payout.
function ProgressRules.actionTotals(cfg: any, s: Summary): (number, number)
	local probe = table.clone(s)
	probe.finished, probe.won = true, false
	local c, x = 0, 0
	for i, l in ProgressRules.payout(cfg, probe) do
		if i > 1 then -- line 1 is "Match played"
			c += l.coins
			x += l.xp
		end
	end
	return c, x
end

local function total(lines: { Line }): (number, number)
	local c, x = 0, 0
	for _, l in lines do
		c += l.coins
		x += l.xp
	end
	return c, x
end

-- Add coins and XP to a profile, granting every level crossed. Returns the level rewards.
local function grant(cfg: any, p: Profile, coins: number, xp: number): { { level: number, coins: number } }
	local before = ProgressRules.level(cfg, p.xp)
	p.coins += coins
	p.xp += xp
	local after = ProgressRules.level(cfg, p.xp)
	local rewards = {}
	for lv = before + 1, after do
		local c = ProgressRules.levelReward(cfg, lv)
		p.coins += c
		if cfg.Cases and lv <= cfg.Cases.FreeLevelMax then
			p.cases.free += freeCases(cfg, "FreePerLevel")
		end
		table.insert(rewards, { level = lv, coins = c })
	end
	return rewards
end

-- Resolve the request without granting anything. Only the server supplies the clock,
-- the connection time in p.daily, and the private code definitions.
function ProgressRules.reward(cfg: any, p: Profile, codes: any, now: number, kind: string, value: any, day: number?): (Reward?, string)
	local today = ProgressRules.day(now)
	local key, row
	if kind == "code" then
		if type(value) ~= "string" or #value > cfg.CodeMaxBytes then
			return nil, "invalid"
		end
		key = string.upper(string.match(value, "^%s*(.-)%s*$") or "")
		row = codes[key]
		if key == "" or not row then
			return nil, "invalid"
		elseif p.redeemed[key] then
			return nil, "used"
		elseif row.expiresAt and now >= row.expiresAt then
			return nil, "expired"
		end
	else
		-- A delayed double-click at rollover must not claim the next day.
		if day ~= today or p.daily.day ~= today or type(value) ~= "number" or value % 1 ~= 0 then
			return nil, "retry"
		end
		if kind == "calendar" then
			local step, available = ProgressRules.calendar(cfg, p.calendarStep, p.calendarDay, today)
			if not available or value ~= step then
				return nil, "used"
			end
			key, row = tostring(step), cfg.Calendar[step]
		elseif kind == "playtime" then
			row = cfg.Playtime[value]
			if not row or p.daily.played < row.seconds then
				return nil, "retry"
			end
			key = ProgressRules.milestoneKey(row.seconds)
			if p.daily.paid[key] then
				return nil, "used"
			end
		else
			return nil, "invalid"
		end
	end
	return { kind = kind, key = key, day = today, coins = row.coins, xp = row.xp, item = row.item, ifOwned = row.ifOwned,
		case = if row.case == "premium" then "premium" else nil }, "paid"
end

-- Apply to a private save image, then to the live profile only after the write succeeds.
-- A match may have paid or midnight may have passed while the write yielded. Grant
-- against the current balance and never stamp yesterday's milestone on the new day.
-- Returns the coins, the item and the case given (nothing for a repeat).
function ProgressRules.deposit(cfg: any, p: Profile, r: Reward): (number, string?, string?)
	if r.kind == "code" then
		if p.redeemed[r.key] then
			return 0, nil
		end
		p.redeemed[r.key] = true
	elseif r.kind == "calendar" then
		if p.calendarDay >= r.day then
			return 0, nil
		end
		p.calendarStep, p.calendarDay = tonumber(r.key) :: number, r.day
	elseif r.kind == "playtime" then
		if p.daily.day == r.day then
			if p.daily.paid[r.key] then
				return 0, nil
			end
			p.daily.paid[r.key] = true
		end
	else
		return 0, nil
	end
	local coins, item = r.coins, r.item
	if item and (p.owned[item] or not cfg.Items[item]) then
		coins += r.ifOwned or 0
		item = nil
	end
	if item then
		p.owned[item] = true
	end
	if r.case == "premium" then
		p.cases.premium += 1
	end
	grant(cfg, p, coins, r.xp)
	return coins, item, r.case
end

function ProgressRules.friendPercent(cfg: any, friends: number): number
	return math.clamp(friends * cfg.FriendPercent, 0, cfg.FriendPercentCap)
end

-- Both a known owner and a late confirmation get one extra copy of the same
-- base. Never replay the match, advance a quest or award XP on confirmation.
function ProgressRules.resolveCoinPass(p: Profile, report: Report, owned: boolean): boolean
	if report.coinPass ~= nil then
		return false
	end
	report.coinPass = owned
	if not owned or report.baseCoins <= 0 then
		return false
	end
	local bonus = report.baseCoins
	table.insert(report.lines, { label = "2x coins", coins = bonus, xp = 0 })
	report.coins += bonus
	p.coins += bonus
	return true
end

-- Apply a finished match to a profile (on `day`): payout, first win of the day, daily quests and level
-- rewards. Mutates `p`; returns the report the results screen shows.
function ProgressRules.applyMatch(cfg: any, p: Profile, s: Summary, day: number, userId: number): Report
	ProgressRules.rollDay(cfg, p, day, userId)
	local lines = ProgressRules.payout(cfg, s)
	local baseCoins, baseXp = total(lines)
	local firstWin = false
	if s.finished and s.won and not p.daily.firstWin then
		firstWin = true
		p.daily.firstWin = true
		table.insert(lines, { label = "FIRST WIN OF THE DAY x2", coins = baseCoins, xp = baseXp })
	end
	-- Round once after capped actions and first win, before quests and level grants.
	local percent = ProgressRules.friendPercent(cfg, s.friends)
	if s.finished and percent > 0 then
		local base = total(lines)
		table.insert(lines, {
			label = ("Friend boost +%d%%"):format(percent),
			coins = math.floor(base * percent / 100 + 0.5),
			xp = 0,
		})
	end
	local quests = {}
	if s.finished then
		for _, q in p.daily.quests do
			local def = cfg.Quests[q.kind]
			local count = def and QUEST_COUNTS[def.stat]
			if not q.done and count then
				q.progress = math.min(q.target, q.progress + count(s))
				if q.progress >= q.target then
					q.done = true
					table.insert(quests, { kind = q.kind, coins = q.coins, xp = q.xp }) -- paid on claim
				end
			end
		end
	end
	p.relays += s.relays
	local casesBefore = p.cases.free
	local coins, xp = total(lines)
	local before = ProgressRules.level(cfg, p.xp)
	local xpBefore = p.xp
	local rewards = grant(cfg, p, coins, xp)
	local after = ProgressRules.level(cfg, p.xp)
	local report: Report = {
		lines = lines,
		baseCoins = baseCoins,
		coinPass = nil,
		coins = coins,
		xp = xp,
		levelBefore = before,
		levelAfter = after,
		xpBefore = xpBefore,
		xpAfter = p.xp,
		rewards = rewards,
		quests = quests,
		firstWin = firstWin,
		cases = p.cases.free - casesBefore,
	}
	if s.coinPass ~= nil then
		ProgressRules.resolveCoinPass(p, report, s.coinPass)
	end
	return report
end

-- Collect a finished quest's coins and XP (quest `index` in today's list). Claiming the last of
-- today's quests also gives the once-a-day free case. Returns ok and the level rewards.
function ProgressRules.claimQuest(cfg: any, p: Profile, index: number): (boolean, { { level: number, coins: number } }?)
	local q = p.daily.quests[index]
	if not q or not q.done or q.claimed then
		return false, nil
	end
	q.claimed = true
	local rewards = grant(cfg, p, q.coins, q.xp)
	local left = 0
	for _, other in p.daily.quests do
		left += if other.claimed then 0 else 1
	end
	if left == 0 and not p.daily.casePaid then
		p.daily.casePaid = true
		p.cases.free += freeCases(cfg, "FreePerQuests")
	end
	return true, rewards
end

-- The shop -----------------------------------------------------------------------------------------

-- Accounts in cfg.UnlockAll own every item, including ones added later.
function ProgressRules.grantAll(cfg: any, p: Profile, userId: number)
	if cfg.UnlockAll and cfg.UnlockAll[userId] then
		for id in cfg.Items do
			p.owned[id] = true
		end
	end
end

-- Buy `id` for its price. Returns ok and a reason ("owned", "unknown", "coins", "level").
function ProgressRules.buy(cfg: any, p: Profile, id: string): (boolean, string?)
	local item = cfg.Items[id]
	if not item or not item.price then
		return false, "unknown"
	end
	if p.owned[id] then
		return false, "owned"
	end
	if item.level and ProgressRules.level(cfg, p.xp) < item.level then
		return false, "level"
	end
	if p.coins < item.price then
		return false, "coins"
	end
	p.coins -= item.price
	p.owned[id] = true
	return true, nil
end

-- An admin's gift (server/Admin): `coins`, or an item for good. Returns ok and a reason ("unknown", "owned", "full").
function ProgressRules.gift(cfg: any, p: Profile, coins: number?, id: string?): (boolean, string?)
	if id then
		if not cfg.Items[id] then
			return false, "unknown"
		elseif p.owned[id] then
			return false, "owned"
		end
		p.owned[id] = true
		return true, nil
	end
	if type(coins) ~= "number" or coins < 1 or num(coins) ~= coins then
		return false, "unknown"
	end
	local balance = p.coins + coins
	if num(balance) ~= balance then
		return false, "full" -- a balance that would not survive normalization
	end
	p.coins = balance
	return true, nil
end

-- Equip an owned skin or ability.
function ProgressRules.equip(cfg: any, p: Profile, id: string): boolean
	local item = cfg.Items[id]
	if not item then
		return false
	end
	if item.kind == "ability" then
		if not ProgressRules.canUseAbility(cfg, p, id) then
			return false
		end
		p.equipped.ability = id
		return true
	elseif item.kind == "skin" then
		if not p.owned[id] then
			return false
		end
		p.equipped.skin = id
		return true
	end
	return false
end

-- The ability a player actually uses this match: the equipped one if owned, else the default.
function ProgressRules.activeAbility(cfg: any, p: Profile): string
	local a = p.equipped.ability
	if ProgressRules.canUseAbility(cfg, p, a) then
		return a
	end
	return cfg.DefaultAbility
end

return ProgressRules
