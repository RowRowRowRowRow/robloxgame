--!strict
-- Progression on the server (Config.Progress; Rules/ProgressRules, Rules/RelayRules): each real
-- player's saved profile (XP, coins, owned and equipped items, today's quests), the coin and XP pops
-- during a match, the payout at the end, and the shop requests.
--
-- Saving: one record per player in Config.Progress.Store, key "u_<userId>": { profile, lock }. A
-- server takes the lock only when it is absent or expired, with a fresh token, and every later write
-- (saves renew it; the last one on leave releases it) checks that token exactly, so a server that has
-- lost its claim can never overwrite progress made elsewhere. Each save writes a deep copy taken
-- before it yields; changes made during a save are saved right after. Leaving and shutdown share one
-- finalize per player that waits for the save in flight, retries, and releases once.
-- While a profile is still loading (another server is finishing with it) the player plays on; match
-- payouts wait in a queue and are applied when it loads. Without DataStore access (Studio without
-- API access) everything works in memory and the player is told progress isn't saved.
--
-- Match code calls the on* hooks; they ignore bots and anything outside a running match.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local PolicyService = game:GetService("PolicyService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local PromoCodes = require(script.Parent.PromoCodes)
local PlayerStats = require(script.Parent.PlayerStats)
local CaseRules = require(Shared.Rules.CaseRules)
local ProgressRules = require(Shared.Rules.ProgressRules)
local SettingsRules = require(Shared.Rules.SettingsRules)
local RelayRules = require(Shared.Rules.RelayRules)

type Profile = ProgressRules.Profile
type Summary = ProgressRules.Summary

local C = Config.Progress
local Progress = {}

local StateRemote = Net.event("Progress_State")
local PopRemote = Net.event("Progress_Pop")
local ClaimResult = Net.event("Progress_ClaimResult")
local ReportRemote = Net.event("Progress_Report")
local NotifyRemote = Net.event("Notify")
local CaseResult = Net.event("Case_Result")

local rng = Random.new()
local rarities: { string } = {}
for i, tier in Config.HammerSkins.Rarities do
	rarities[i] = tier.title
end

type Purchase = { productId: number, purchaseId: string }
type Payout = { summary: Summary, day: number, report: ProgressRules.Report? }

type Session = {
	profile: Profile,
	loaded: boolean, -- the saved profile has been read (or there is nothing to read)
	saving: boolean, -- this server holds the lock and may write
	token: string?, -- this server's lock token
	dirty: boolean,
	cursor: number, -- last server timestamp counted, never saved
	activeUntil: number, -- playtime counts up to here (Config.Progress.ActiveWindow)
	shownUntil: number, -- the activeUntil the client was last told
	claim: ProgressRules.Reward?, -- reserved until a locked save confirms the balance AND receipt
	bought: number, -- Robux purchases confirmed this session (the client's purchase sound)
	purchases: { Purchase }, -- unconfirmed, retained across ambiguous writes
	saveFailed: boolean, -- close the shop until a locked write succeeds again
	busy: boolean, -- a save is in flight
	gone: boolean, -- the player left
	finalized: boolean,
	finalizing: boolean,
	friends: { [Player]: boolean }, -- confirmed pairs only, scoped to these sessions
	restricted: boolean?, -- no paid random items (PolicyService). nil while unknown: treated as restricted
	coinPass: boolean?, -- session only. nil while ownership is unknown
	passChecks: { [Payout]: number }, -- deadlines for matches still checking ownership
	pending: { Payout }, -- payouts waiting for the profile to load
	learner: boolean?, -- to be offered the tutorial, being asked, or in it; never saved
	trial: string?, -- an Exclusive being tried in practice (Progress.setTrial); never saved
}
local sessions: { [Player]: Session } = {}
local store: DataStore? = nil
local noAccess = false -- DataStores refused outright (Studio without API access): nothing to protect

local REASONS: { [string]: string } = {
	coins = "Not enough coins yet.",
	level = "You need a higher level for that.",
	owned = "You already own that.",
	claiming = "Your daily reward is already delivering that.",
	notsaved = "Your progress isn't being saved right now, so the shop is closed. Try again soon.",
	loading = "Your progress is still loading.",
	changed = "That case was already opened.",
	restricted = "Paid cases aren't available for your account. Earned cases still open.",
	playing = "You can open cases in the lobby.",
}

local function key(userId: number): string
	return "u_" .. userId
end

local function today(): number
	return ProgressRules.day(workspace:GetServerTimeNow())
end

local function deepCopy(v: any): any
	if type(v) ~= "table" then
		return v
	end
	local out = {}
	for k, x in v do
		out[k] = deepCopy(x)
	end
	return out
end

local function isNoAccess(err: any): boolean
	local e = tostring(err)
	return e:find("StudioAccessToApisNotAllowed") ~= nil or e:find("access to APIs is not allowed") ~= nil or e:find("403") ~= nil
end

local function advance(player: Player, s: Session): boolean
	if s.gone or not s.loaded then
		return false
	end
	local changed
	s.cursor, changed = ProgressRules.advance(C, s.profile, player.UserId, s.cursor, workspace:GetServerTimeNow(), s.activeUntil)
	return changed
end

-- The profile is there to use. Without DataStores nobody can be told from a new player: no tutorial then.
local function ready(s: Session, saved: boolean)
	local p = s.profile
	if Config.Tutorial.Force then
		p.tutorial, p.tutorialOffered = false, false
	end
	s.learner = Config.Tutorial.Enabled and (saved or Config.Tutorial.Force) and ProgressRules.offerTutorial(p)
	s.loaded = true
end

-- The state the client shows: level, coins, items, quests, save health.
local function snapshot(s: Session): any
	local p = s.profile
	local level, into, need = ProgressRules.level(C, p.xp)
	local quests = {}
	for _, q in p.daily.quests do
		local def = C.Quests[q.kind]
		table.insert(quests, { label = def and def.label or q.kind, progress = q.progress, target = q.target, coins = q.coins, xp = q.xp, done = q.done, claimed = q.claimed })
	end
	return {
		level = level,
		xp = p.xp,
		relays = p.relays,
		xpInto = into,
		xpNeed = need,
		coins = p.coins,
		cases = { free = p.cases.free, premium = p.cases.premium, paid = s.restricted == false },
		coinPass = s.coinPass,
		bought = s.bought,
		owned = p.owned,
		equipped = p.equipped,
		trial = s.trial,
		active = ProgressRules.activeAbility(C, p),
		quests = quests,
		day = p.daily.day,
		played = p.daily.played,
		asOf = s.cursor,
		countUntil = s.activeUntil, -- the playtime clock stops here unless extended
		paid = p.daily.paid,
		calendarDay = p.calendarDay,
		calendarStep = p.calendarStep,
		rerolled = p.daily.rerolled,
		firstWinUsed = p.daily.firstWin,
		loaded = s.loaded,
		newcomer = s.learner == true, -- the tutorial's popup comes first: no others yet
		settings = s.profile.settings,
		saving = s.saving and not s.saveFailed,
		offline = noAccess,
	}
end

local function send(player: Player)
	local s = sessions[player]
	if s and not s.gone and player.Parent then
		advance(player, s)
		s.shownUntil = s.activeUntil
		local state = snapshot(s)
		if s.loaded then
			PlayerStats.setLevel(player, state.level) -- this server's RUSH LEGENDS level column
			player:SetAttribute("BR_Level", state.level) -- the badge by their name (client/Nameplates)
		end
		StateRemote:FireClient(player, state)
	end
end

local function friendCount(s: Session): number
	local n = 0
	for _ in s.friends do
		n += 1
	end
	return n
end

local function refreshBadge(player: Player, s: Session)
	player:SetAttribute("BR_FriendPercent", ProgressRules.friendPercent(C, friendCount(s)))
end

-- Check each pair off the match thread, asking again if Roblox's lookup fails. A late answer cannot
-- revive a departed pair.
local function checkPair(player: Player, s: Session, other: Player, peer: Session)
	local ok, friends = false, false
	for try = 1, C.FriendCheckTries do
		ok, friends = pcall(function()
			return player:IsFriendsWithAsync(other.UserId)
		end)
		if s.gone or peer.gone or sessions[player] ~= s or sessions[other] ~= peer then
			return
		end
		if ok then
			break
		elseif try < C.FriendCheckTries then
			task.wait(C.FriendCheckRetry)
		end
	end
	if not ok or not friends or s.gone or peer.gone or sessions[player] ~= s or sessions[other] ~= peer then
		return
	end
	s.friends[other] = true
	peer.friends[player] = true
	refreshBadge(player, s)
	refreshBadge(other, peer)
end

local function lockIsLive(old: any, now: number): boolean
	local lock = type(old) == "table" and old.lock
	return type(lock) == "table" and type(lock.expires) == "number" and lock.expires >= now
end

local function ownsLock(old: any, token: string?): boolean
	local lock = type(old) == "table" and old.lock
	return token ~= nil and type(lock) == "table" and lock.token == token
end

-- Saving ---------------------------------------------------------------------------------------------

-- Write the profile (release: give up the lock). Serialized per player: a call during a save marks
-- the profile dirty and the running save writes again. Returns false if the write failed. Yields.
local function save(player: Player, s: Session, release: boolean?): boolean
	local st = store
	if not st or not s.saving then
		return true
	end
	if s.busy then
		s.dirty = true
		return true
	end
	s.busy = true
	local okAll = true
	repeat
		s.dirty = false
		advance(player, s)
		local data = deepCopy(s.profile)
		local claim = s.claim
		if claim then
			-- Always stage from the unpaid live profile, even after a timeout where
			-- UpdateAsync may actually have committed. Retries write the same receipt.
			ProgressRules.deposit(C, data, claim)
		end
		-- Freeze the current prefix. Receipts arriving during UpdateAsync belong to
		-- the next write. Re-stage this prefix from the unpaid balance on timeout.
		local count = #s.purchases
		local before, casesBefore = data.coins, data.cases.premium
		for i = 1, count do
			local purchase = s.purchases[i]
			ProgressRules.depositPurchase(C, data, purchase.productId, purchase.purchaseId)
		end
		local token = s.token
		local lost = false
		local ok, result = pcall(function()
			return st:UpdateAsync(key(player.UserId), function(old)
				if not ownsLock(old, token) then
					lost = true
					return nil
				end
				return { profile = data, lock = if release and not s.dirty then nil else { token = token, expires = os.time() + C.LockSeconds } }
			end)
		end)
		if not ok or (not lost and not result) then
			okAll = false
			s.dirty = true
			if not s.saveFailed then
				s.saveFailed = true
				send(player)
			end
			warn(("[BombRush] progress save %d failed: %s"):format(player.UserId, tostring(result)))
			break
		elseif lost then
			okAll = false
			s.saving = false -- another server owns this profile now: never write again here
			warn(("[BombRush] progress %d: lost the save lock; not saving here"):format(player.UserId))
			send(player)
			if player.Parent and not s.gone then
				NotifyRemote:FireClient(player, "Your progress is open on another server and isn't being saved here.")
			end
			break
		end
		local recovered = s.saveFailed
		PlayerStats.setLevel(player, (ProgressRules.level(C, data.xp)), true) -- written: may go on the global board
		local givenCoins, givenItem, givenCase = 0, nil :: string?, nil :: string?
		s.saveFailed = false
		if claim then
			s.claim = nil
			givenCoins, givenItem, givenCase = ProgressRules.deposit(C, s.profile, claim)
		end
		if count > 0 then
			-- Only purchases write receipts. Preserve any match pay or spending
			-- that changed the live balance while the write yielded.
			s.profile.coins += data.coins - before
			s.profile.cases.premium += data.cases.premium - casesBefore
			s.profile.receipts = table.clone(data.receipts)
			s.bought += count
			for i = 1, count do
				local listing = ProgressRules.itemPack(C, s.purchases[i].productId)
				if listing then
					s.profile.owned[listing.item] = true -- the saved copy has it; keep the live one in step
				end
			end
			for _ = 1, count do
				table.remove(s.purchases, 1)
			end
		end
		if recovered or claim or count > 0 then
			send(player)
			if claim and player.Parent and not s.gone then
				ClaimResult:FireClient(player, claim.kind, "paid", givenCoins, claim.xp, ProgressRules.bigReward(C, claim), givenItem, givenCase)
			end
		end
	until not s.dirty
	s.busy = false
	return okAll
end

-- Only MarketplaceService calls this. Never acknowledge a queued write on the
-- strength of save()'s return value: a busy writer may have only set dirty.
function Progress.processReceipt(info: any): Enum.ProductPurchaseDecision
	local retry = Enum.ProductPurchaseDecision.NotProcessedYet
	if type(info) ~= "table" or type(info.PlayerId) ~= "number" or info.PlayerId % 1 ~= 0
		or not ProgressRules.validPurchaseId(info.PurchaseId)
		or not (ProgressRules.coinPack(C, info.ProductId) or ProgressRules.casePack(C, info.ProductId)
			or ProgressRules.itemPack(C, info.ProductId))
	then
		return retry
	end
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local s = player and sessions[player]
	if not player or not player.Parent or not s or s.gone or not s.loaded or not s.saving or not store or noAccess or not s.token then
		return retry
	end
	local id = info.PurchaseId
	local fresh = not table.find(s.profile.receipts, id)
	if fresh then
		local queued = false
		for _, purchase in s.purchases do
			if purchase.purchaseId == id then
				queued = true
				break
			end
		end
		if not queued then
			if #s.purchases >= C.ReceiptLimit then
				return retry
			end
			table.insert(s.purchases, { productId = info.ProductId, purchaseId = id })
		end
		if not queued or not s.busy then
			save(player, s)
		end
		while s.busy and not s.gone and not table.find(s.profile.receipts, id) do
			task.wait()
		end
	end
	if s.gone or not player.Parent or sessions[player] ~= s or not s.saving or not table.find(s.profile.receipts, id) then
		return retry
	end
	if fresh and ProgressRules.casePack(C, info.ProductId) then
		-- The credit is saved; show what was in it now. If this can't open, the credit waits at the case.
		task.defer(Progress.openCase, player, "premium", "credit", 1)
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

-- May this player open a case right now? Set by init: not while a match has them.
Progress.canOpenCase = function(_player: Player): boolean
	return true
end

-- Roll on the server, then tell the client what it got (the reel is only for show). Never yields before
-- the profile holds both the cost and the hammers, and refuses to spend what can't be saved.
function Progress.openCase(player: Player, kind: string, pay: string, count: number)
	local s = sessions[player]
	if not s or s.gone or not player.Parent then
		return
	end
	local results, why = nil, nil :: string?
	if not s.loaded then
		why = "loading"
	elseif not noAccess and (not s.saving or s.saveFailed) then
		why = "notsaved"
	elseif not Progress.canOpenCase(player) then
		why = "playing"
	else
		results, why = CaseRules.open(C, rarities, s.profile, kind, pay, count, s.restricted, function()
			return rng:NextNumber()
		end)
	end
	if results then
		s.dirty = true
		task.spawn(save, player, s)
	elseif why and REASONS[why] then
		NotifyRemote:FireClient(player, REASONS[why])
	end
	send(player)
	CaseResult:FireClient(player, kind, pay, results)
end

-- Roblox says per player whether paid random items are allowed. Unknown counts as not allowed.
local function checkPolicy(player: Player, s: Session)
	for attempt = 1, C.Cases.PolicyTries do
		local ok, info = pcall(function()
			return PolicyService:GetPolicyInfoForPlayerAsync(player)
		end)
		if s.gone or not player.Parent then
			return
		end
		if ok and type(info) == "table" and type(info.ArePaidRandomItemsRestricted) == "boolean" then
			s.restricted = info.ArePaidRandomItemsRestricted
			send(player)
			return
		end
		task.wait(C.Cases.PolicyRetry * attempt)
	end
end

-- The last save when a player leaves or the server shuts down: once per session, waits for a save in
-- flight, retries, and releases the lock. Yields.
local function finalize(player: Player, s: Session)
	if s.finalized then
		return
	end
	if s.finalizing then
		while not s.finalized do
			task.wait(0.1)
		end
		return
	end
	s.finalizing = true
	local t0 = os.clock()
	while s.busy and os.clock() - t0 < 25 do
		task.wait(0.1)
	end
	if s.busy then
		-- A save still hasn't returned: the lock stays until it expires (Config.Progress.LockSeconds).
		warn(("[BombRush] progress %d: a save is still running at leave; the lock will expire"):format(player.UserId))
		s.finalized = true
		return
	end
	for attempt = 1, 3 do
		if not s.saving or save(player, s, true) then
			break
		end
		task.wait(attempt)
	end
	s.finalized = true
end

-- Coin pass ----------------------------------------------------------------------------------------

-- The profile and pass can load in either order. Always pay the ordinary match as
-- soon as the profile is ready. Only hold its display while round stats are up.
local function applyPayout(player: Player, s: Session, item: Payout)
	local report = ProgressRules.applyMatch(C, s.profile, item.summary, item.day, player.UserId)
	if s.passChecks[item] then
		item.report = report
	elseif not s.gone and player.Parent then
		ReportRemote:FireClient(player, report)
	end
end

local function finishPassCheck(player: Player, s: Session, item: Payout, owned: boolean)
	local deadline = s.passChecks[item]
	if not deadline or s.gone or sessions[player] ~= s then
		return -- already decided, or the player left
	end
	s.passChecks[item] = nil
	local eligible = owned and os.clock() <= deadline
	item.summary.coinPass = eligible
	local report = item.report
	if not report then
		return -- still queued for profile load. applyPayout will use this decision.
	end
	if ProgressRules.resolveCoinPass(s.profile, report, eligible) then
		s.dirty = true
		task.spawn(save, player, s)
	end
	if player.Parent then
		ReportRemote:FireClient(player, report)
	end
end

local function setCoinPass(player: Player, s: Session, owned: boolean, purchased: boolean)
	if sessions[player] ~= s or s.gone or s.coinPass == true then
		return -- in particular, a stale false cannot undo a purchase
	end
	s.coinPass = owned
	for item in s.passChecks do
		-- A purchase now counts for a running match, never one that already ended.
		finishPassCheck(player, s, item, owned and not purchased)
	end
	send(player)
end

-- Retry with backoff until Roblox gives a definite answer. At match end a
-- separate short retry can run even if the join lookup is still yielding.
local function checkCoinPass(player: Player, s: Session, deadline: number?)
	local pass = C.CoinPass
	local delaySeconds = pass.retrySeconds
	while not s.gone and sessions[player] == s and s.coinPass == nil do
		if deadline and os.clock() >= deadline then
			return
		end
		local ok, owned = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.passId)
		end)
		if ok and type(owned) == "boolean" then
			if s.coinPass == nil then
				setCoinPass(player, s, owned, false)
			end
			return
		end
		if deadline and os.clock() + delaySeconds >= deadline then
			return
		end
		task.wait(delaySeconds)
		delaySeconds = math.min(delaySeconds * 2, pass.maxRetrySeconds)
	end
end

local function applyPending(player: Player, s: Session)
	for _, item in s.pending do -- original day, friend count and pass decision
		applyPayout(player, s, item)
	end
	table.clear(s.pending)
end

-- Load (and lock) a player's profile, retrying while another server still holds it. Yields.
local function load(player: Player, s: Session)
	local st = store
	if not st or noAccess then
		ready(s, false)
		return
	end
	local attempt = 0
	while not s.gone do
		attempt += 1
		local token = HttpService:GenerateGUID(false)
		local loaded: any, held = nil, false
		local ok, err = pcall(function()
			st:UpdateAsync(key(player.UserId), function(old)
				local now = os.time()
				if lockIsLive(old, now) then
					held = true
					return nil -- another server is still working with it
				end
				held = false
				loaded = if type(old) == "table" then old.profile else nil
				return { profile = loaded, lock = { token = token, expires = now + C.LockSeconds } }
			end)
		end)
		if ok and not held then
			s.token = token
			s.saving = true
			s.profile = ProgressRules.normalize(C, loaded)
			ProgressRules.grantAll(C, s.profile, player.UserId)
			s.profile.settings = SettingsRules.load(Config.Settings, if type(loaded) == "table" then loaded.settings else nil)
			applyPending(player, s)
			ProgressRules.rollDay(C, s.profile, today(), player.UserId)
			s.cursor = workspace:GetServerTimeNow() -- connection time starts with the loaded profile
			ready(s, true)
			s.dirty = true
			if s.gone then
				save(player, s, true) -- left while loading: save what was earned and give the lock back
			else
				task.spawn(save, player, s)
			end
			return
		elseif not ok then
			warn(("[BombRush] progress load %d failed: %s"):format(player.UserId, tostring(err)))
			if isNoAccess(err) then
				noAccess = true
				applyPending(player, s)
				ready(s, false) -- in memory only
				return
			end
		end
		task.wait(math.min(2 ^ math.min(attempt, 5), 30))
	end
end

-- Match hooks --------------------------------------------------------------------------------------

type Tally = { summary: Summary, actions: number, ability: string }
local tallies: { [Player]: Tally } = {}
local relay = RelayRules.new()
local live = false
local carrier: any = nil -- who holds the bomb (for the Relay distance checks)

local function tallyFor(c: any): Tally?
	local player = c and c.player
	return if player then tallies[player] else nil
end

-- Change `c`'s match summary with `change` and pop what it's worth: the change in this match's action
-- payout (ProgressRules.actionTotals), so pops add up to the final payout and stop at its caps.
local function count(c: any, label: string, change: (Summary) -> ())
	local tally = tallyFor(c)
	if not tally then
		return
	end
	local c0, x0 = ProgressRules.actionTotals(C, tally.summary)
	change(tally.summary)
	local c1, x1 = ProgressRules.actionTotals(C, tally.summary)
	if c1 > c0 or x1 > x0 then
		PopRemote:FireClient(c.player, { label = label, coins = c1 - c0, xp = x1 - x0 })
	end
end

-- The ability is fixed on entry. Changes in Abilities take effect next match.
local function newTally(s: Session): Tally
	return { summary = ProgressRules.emptySummary(), actions = 0, ability = ProgressRules.activeAbility(C, s.profile) }
end

function Progress.matchStart(roster: { any })
	table.clear(tallies)
	relay = RelayRules.new()
	carrier = nil
	live = true
	for _, c in roster do
		local s = c.player and sessions[c.player]
		if s then
			tallies[c.player] = newTally(s)
		end
	end
end

-- A combatant joined a running match (late join or a bot swapped for a player).
function Progress.joined(c: any)
	local s = c.player and sessions[c.player]
	if live and s and not tallies[c.player] then
		tallies[c.player] = newTally(s)
	end
end

-- A player left a running match: what they did in it so far pays nothing. They may join it again (Match.joinLate),
-- and until then practice must not count towards it.
function Progress.left(player: Player)
	tallies[player] = nil
end

-- The player did something real, in a match or practice: their playtime runs for ActiveWindow more.
function Progress.active(player: Player?)
	local s = player and sessions[player]
	if not player or not s or s.gone then
		return
	end
	local t = workspace:GetServerTimeNow()
	if t >= s.activeUntil then
		advance(player, s) -- settle the old window first, so the idle gap is never counted
	end
	s.activeUntil = t + C.ActiveWindow
	-- The client runs its own clock up to the end it was told, so renew that well before it passes.
	if s.loaded and s.shownUntil - t < C.ActiveWindow / 2 then
		send(player)
	end
end

-- The server accepted an action from the player (swing, parry, dash): counts toward the activity check.
function Progress.onAction(c: any)
	Progress.active(c.player)
	local tally = live and tallyFor(c)
	if tally then
		tally.actions += 1
	end
end

function Progress.onPickup(c: any, t: number)
	Progress.active(c.player)
	if not live then
		return
	end
	RelayRules.pickup(C.Relay, relay, c.id, c.side, t)
	carrier = c
	local tally = tallyFor(c)
	if tally then
		tally.actions += 1
		tally.summary.pickups += 1
	end
end

-- `by` knocked out `victim` with the hammer (slam: the slam did it).
function Progress.onKO(by: any, victim: any, slam: boolean, t: number)
	if not live then
		return
	end
	local wasCarrier = carrier ~= nil and carrier == victim
	local dist: number? = nil
	if carrier and not wasCarrier then
		local a, b = carrier:position(), victim:position()
		if a and b then
			dist = (a - b).Magnitude
		end
	end
	RelayRules.knockout(C.Relay, relay, by.id, by.side, victim.id, dist, t)
	if wasCarrier then
		carrier = nil
	end
	local isBot = victim.player == nil
	count(by, if wasCarrier then "STEAL" else "K.O.", function(s)
		s.kos += 1
		if isBot then
			s.botKos += 1
		end
		if slam then
			s.slamKos += 1
		end
		if wasCarrier then
			s.steals += 1
		end
	end)
	if tallyFor(by) then -- lifetime stats, at once (a player who leaves before the end keeps them)
		if slam then
			PlayerStats.add(by.player, "slamKos")
		end
		if wasCarrier then
			PlayerStats.add(by.player, "steals")
		end
	end
end

-- `basher`'s Bomb Bash set up a teammate's K.O.
function Progress.onAssist(basher: any)
	if not live then
		return
	end
	count(basher, "ASSIST", function(s)
		s.assists += 1
	end)
	if tallyFor(basher) then
		PlayerStats.add(basher.player, "assists")
	end
end

-- `parrier` blocked a swing.
function Progress.onBlock(parrier: any, t: number)
	if not live then
		return
	end
	local dist: number? = nil
	if carrier then
		local a, b = carrier:position(), parrier:position()
		if a and b then
			dist = (a - b).Magnitude
		end
	end
	RelayRules.block(C.Relay, relay, parrier.id, parrier.side, dist, t)
	count(parrier, "BLOCK", function(s)
		s.blocks += 1
	end)
end

-- The carrier lost the bomb without a K.O. (dropped, rescued, left): a pending steal survives.
function Progress.onDrop()
	RelayRules.drop(relay)
	carrier = nil
end

-- The bomb exploded or was reset.
function Progress.onBombReset()
	RelayRules.reset(relay)
	carrier = nil
end

-- `scorer` scored. `byId` maps combatant ids to combatants (to find the Relay helpers).
function Progress.onGoal(scorer: any, byId: { [string]: any }, t: number)
	if not live then
		return
	end
	count(scorer, "GOAL", function(s)
		s.goals += 1
	end)
	carrier = nil
	for _, h in RelayRules.goal(C.Relay, relay, scorer.id, t) do
		count(byId[h.id], "RELAY", function(s)
			s.relays += 1
		end)
	end
end

-- The match ended (completed: played to a result; winnerSide nil on a draw). `roster` is who is in it
-- now: only they are paid, and only if they did at least Config.Progress.MinActions accepted things.
function Progress.matchEnd(roster: { any }, winnerSide: string?, completed: boolean)
	if not live then
		return
	end
	live = false
	carrier = nil
	local day = today()
	for _, c in roster do
		local player = c.player
		local tally = player and tallies[player]
		local s = player and sessions[player]
		if player and tally and s then
			local sum = tally.summary
			sum.friends = friendCount(s)
			sum.finished = completed and tally.actions >= C.MinActions
			sum.won = winnerSide ~= nil and c.side == winnerSide
			-- Lifetime matches: everyone still in at the end of a completed match, the same players Match
			-- counts a win for (steals, assists and slam K.O.s are counted as they happen).
			if completed then
				PlayerStats.add(player, "matches")
			end
			sum.coinPass = if sum.finished then s.coinPass else false
			local item: Payout = { summary = sum, day = day }
			if sum.coinPass == nil then
				local seconds = C.CoinPass.resultWait
				local deadline = os.clock() + seconds
				s.passChecks[item] = deadline
				-- A hung ownership call must not hold the results screen indefinitely.
				task.delay(seconds, finishPassCheck, player, s, item, false)
				task.defer(checkCoinPass, player, s, deadline)
			end
			if s.loaded then
				advance(player, s)
				applyPayout(player, s, item)
				s.dirty = true
				task.spawn(save, player, s)
			else
				-- A blank profile can falsely award first win. Report once the actual balance is known.
				table.insert(s.pending, item)
			end
			send(player)
		end
	end
	table.clear(tallies)
end

-- The ability a combatant uses: in a match, the one they entered with; elsewhere (practice) the
-- current choice. Bots and anyone without a profile: the default.
function Progress.ability(player: Player?): string
	local tally = live and player and tallies[player]
	if tally then
		return tally.ability
	end
	local s = player and sessions[player]
	if not s then
		return C.DefaultAbility
	end
	return ProgressRules.activeAbility(C, s.profile)
end

-- Is this player to be offered the tutorial (or in it already)? nil while their profile loads.
function Progress.isNew(player: Player): boolean?
	local s = sessions[player]
	return if s and s.loaded then s.learner == true else nil
end

-- They are looking at the popup now. Saved at once: it never comes back, whatever they answer.
function Progress.tutorialOffered(player: Player)
	local s = sessions[player]
	if s and s.loaded and not s.gone then
		s.profile.tutorialOffered = true
		s.dirty = true
		task.spawn(save, player, s)
	end
end

-- Skipped, finished or out of time: the tutorial is behind them. Returns the coins finishing it paid (saved with the
-- fact that they finished, so it can't pay twice).
function Progress.tutorialOver(player: Player, finished: boolean): number
	local s = sessions[player]
	if not s or not s.loaded or s.gone or not s.learner then
		return 0
	end
	s.learner = false
	local coins = 0
	if finished then
		coins = ProgressRules.finishTutorial(C, s.profile)
		s.dirty = true
		task.spawn(save, player, s)
	end
	send(player)
	return coins
end

-- The hammer skin a player shows: one being tried in practice, else the equipped one.
function Progress.skin(player: Player?): string
	local s = player and sessions[player]
	return if s then s.trial or s.profile.equipped.skin else C.DefaultSkin
end

-- Can this item be tried in practice? Robux-listed Exclusives only.
function Progress.tryable(id: any): boolean
	if type(id) ~= "string" or not C.Items[id] then
		return false
	end
	for _, row in C.ItemProducts do
		if row.item == id then
			return true
		end
	end
	return false
end

-- Lend a skin for practice (nil ends it). Session only; the hammer picks it up on its next refresh.
function Progress.setTrial(player: Player, id: string?)
	local s = sessions[player]
	if s and s.trial ~= id then
		s.trial = id
		send(player)
	end
end

-- Requests from the client (validated in init.server.luau): "buy" / "equip" an item id,
-- "reroll" today's quests, "claimquest" a finished quest (id = its index), or "sync" (send the snapshot).
function Progress.request(player: Player, action: string, id: string?): (boolean, string?)
	local s = sessions[player]
	if not s then
		return false, "loading"
	end
	if action == "sync" then
		send(player)
		return true, nil
	end
	local ok, why = false, nil
	if not s.loaded then
		why = "loading"
	else
		advance(player, s)
		local spends = action == "buy" or action == "reroll" or action == "claimquest"
		if spends and not s.saving and not noAccess then
			why = "notsaved" -- never spend what we can't save
		elseif action == "buy" and s.claim and s.claim.item == id then
			why = "claiming" -- a daily reward is already delivering it
		elseif action == "buy" and id then
			ok, why = ProgressRules.buy(C, s.profile, id)
		elseif action == "equip" and id then
			ok = ProgressRules.equip(C, s.profile, id)
		elseif action == "reroll" then
			ok = ProgressRules.reroll(C, s.profile, player.UserId)
		elseif action == "claimquest" and id then
			local index = tonumber(id)
			if index and index % 1 == 0 then
				ok = ProgressRules.claimQuest(C, s.profile, index)
			end
		end
	end
	if ok then
		s.dirty = true
		task.spawn(save, player, s)
	elseif why and REASONS[why] then
		NotifyRemote:FireClient(player, REASONS[why])
	end
	send(player)
	return ok, why
end

local GIFT_REASONS: { [string]: string } = {
	owned = "They already own that.",
	unknown = "There's no such item.",
	full = "They have too many coins already.",
}

-- An admin's gift (server/Admin has checked the admin and the amount). Refused when it couldn't be saved.
function Progress.give(player: Player, coins: number?, id: string?): (boolean, string?)
	local s = sessions[player]
	if not s or s.gone or not s.loaded then
		return false, "Their progress is still loading. Try again in a moment."
	elseif not s.saving or s.saveFailed then
		return false, "Their progress isn't saving right now, so they can't be given anything."
	end
	local ok, why = ProgressRules.gift(C, s.profile, coins, id)
	if not ok then
		return false, GIFT_REASONS[why or "unknown"]
	end
	s.dirty = true
	task.spawn(save, player, s)
	send(player)
	return true, nil
end

-- What the admin panel shows about a player. nil fields while their progress loads.
function Progress.info(player: Player): { level: number?, coins: number?, owned: { [string]: boolean }? }
	local s = sessions[player]
	if not s or not s.loaded then
		return {}
	end
	return { level = (ProgressRules.level(C, s.profile.xp)), coins = s.profile.coins, owned = s.profile.owned }
end

-- Reject concurrent requests before yielding. Never expose an unconfirmed grant, even
-- in Studio without API access. A failed write keeps its reservation through autosave
-- or leave. The same request may retry it, but cannot reserve a second payout.
function Progress.claim(player: Player, kind: string, value: any, day: number?)
	local s = sessions[player]
	local function reply(status: string)
		if player.Parent and s and not s.gone then
			ClaimResult:FireClient(player, kind, status, 0, 0)
		end
	end
	if not s or not s.loaded or not s.saving or s.busy or s.gone or not store then
		reply("retry")
		return
	end
	advance(player, s)
	local reward, status = ProgressRules.reward(C, s.profile, PromoCodes, s.cursor, kind, value, day)
	if not reward then
		send(player)
		reply(status)
		return
	end
	local pending = s.claim
	if pending and (pending.kind ~= kind or pending.key ~= reward.key or pending.day ~= reward.day) then
		reply("retry")
		return
	end
	s.claim = pending or reward
	save(player, s)
	if s.claim then
		reply("retry")
	end
end

-- Coalesce changes in memory. The existing autosave and final save serialize the
-- latest preferences alongside progression, without a store write per slider tick.
function Progress.settings(player: Player, values: any)
	local s = sessions[player]
	if s and s.loaded and not s.gone then
		local clean = SettingsRules.validate(Config.Settings, values)
		if clean then
			s.profile.settings = clean
		end
	end
end

-- Lifecycle ----------------------------------------------------------------------------------------

function Progress.start()
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		local s = sessions[player]
		if s and purchased and passId > 0 and passId == C.CoinPass.passId then
			s.bought += 1
			setCoinPass(player, s, true, true)
		end
	end)
	if C.Enabled then
		local ok, res = pcall(function()
			return DataStoreService:GetDataStore(C.Store)
		end)
		if ok then
			store = res
		else
			warn("[BombRush] progress offline: " .. tostring(res))
		end
	end
	local function joined(player: Player)
		if sessions[player] then
			return
		end
		local s: Session = {
			friends = {},
			restricted = nil,
			coinPass = if C.CoinPass.passId > 0 then nil else false,
			passChecks = {},
			profile = ProgressRules.new(C),
			loaded = false,
			saving = false,
			token = nil,
			dirty = false,
			cursor = workspace:GetServerTimeNow(),
			activeUntil = 0,
			shownUntil = 0,
			claim = nil,
			bought = 0,
			purchases = {},
			saveFailed = false,
			busy = false,
			gone = false,
			finalized = false,
			finalizing = false,
			pending = {},
		}
		ProgressRules.grantAll(C, s.profile, player.UserId)
		ProgressRules.rollDay(C, s.profile, today(), player.UserId)
		sessions[player] = s
		if s.coinPass == nil then
			task.defer(checkCoinPass, player, s)
		end
		task.defer(checkPolicy, player, s)
		for other, peer in sessions do
			if other ~= player and not peer.gone then
				task.defer(checkPair, player, s, other, peer)
			end
		end
		task.spawn(function()
			load(player, s)
			send(player)
		end)
	end
	Players.PlayerAdded:Connect(joined)
	for _, p in Players:GetPlayers() do
		joined(p)
	end
	Players.PlayerRemoving:Connect(function(player)
		local s = sessions[player]
		if not s then
			return
		end
		advance(player, s)
		s.gone = true
		for other in s.friends do
			local peer = sessions[other]
			if peer and not peer.gone then
				peer.friends[player] = nil
				refreshBadge(other, peer)
			end
		end
		table.clear(s.friends)
		tallies[player] = nil
		finalize(player, s)
		sessions[player] = nil
	end)
	game:BindToClose(function()
		local left = 0
		for player, s in sessions do
			left += 1
			task.spawn(function()
				advance(player, s)
				s.gone = true
				finalize(player, s)
				left -= 1
			end)
		end
		local t0 = os.clock()
		while left > 0 and os.clock() - t0 < 25 do
			task.wait(0.2)
		end
	end)
	-- Autosave (also renews the lock) and the daily rollover.
	task.spawn(function()
		while true do
			task.wait(C.SaveInterval)
			for player, s in sessions do
				if s.gone then
					continue
				end
				if advance(player, s) then
					send(player)
				end
				if s.saving then
					s.dirty = true
					task.spawn(save, player, s)
				end
			end
		end
	end)
end

return Progress
