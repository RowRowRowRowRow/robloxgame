--!strict
-- Per-match telemetry for comparing playtests (baseline vs. later combat/movement passes).
-- Match and Combat call these functions directly at the event points; nothing here changes
-- gameplay. Only combatants registered at match start (or backfilled into it) are recorded, so
-- practice-room combat (a different roster) is ignored. At match end it prints one
-- `[Telemetry] <json>` line, sets workspace attribute Telemetry_Last and appends to
-- Telemetry_History (a JSON array of the last Config.Telemetry.HistorySize matches). It also sends the match's
-- average number of real players to the Creator Hub (custom event MatchRealPlayers), the number that says when
-- bots can go; Roblox ignores events from Studio.

local AnalyticsService = game:GetService("AnalyticsService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local TelemetryRules = require(Shared.Rules.TelemetryRules)
local TutorialRules = require(Shared.Rules.TutorialRules)
local Combatant = require(script.Parent.Combatant)

type Combatant = Combatant.Combatant

type Rec = {
	id: string,
	isBot: boolean,
	swings: number,
	kills: number,
	deaths: number,
	fastTime: number,
	aliveTime: number,
	skidLands: number?, -- nil until a skid starts
	lastPos: Vector3?,
	lastT: number,
	pingSum: number,
	pingN: number,
	pingNext: number,
	protectedPrev: boolean,
	protectEndedAt: number?,
	missAt: number?, -- when this combatant's parry window last closed without blocking
	blocks: { [string]: number }, -- last block time by attacker id
}

local TC = Config.Telemetry
-- Attribute strings are capped (about 64 KB); keep history under that.
local MAX_HISTORY_CHARS = 60000

local Telemetry = {}

local active = false
local mode = ""
local startedAt = 0
local tally = TelemetryRules.new()
local recs: { [Combatant]: Rec } = {}
local order: { Rec } = {}
local holder: Combatant? = nil
local holdStart = 0
local realPlayers = TelemetryRules.newLevel(0, 0)
local reporter: Player? = nil -- a real player of this match: Roblox files every event under one
local map = ""
local playing: { [Player]: string } = {} -- the real players in the match right now, and their side
local goals: { [string]: number } = {} -- by side, this match
-- How far down each funnel a new player is, since they joined.
local reached: { [Player]: number } = {} -- onboarding
local learned: { [Player]: number } = {} -- the tutorial
-- How it has gone for each real player since the kick-off of the match they haven't finished yet. Kept for everyone: a
-- slow profile says only later that they are new.
local unfinished: { [Player]: { since: number, kos: number, deaths: number } } = {}

local function newRec(c: Combatant): Rec
	return {
		id = c.id,
		isBot = c.player == nil,
		swings = 0,
		kills = 0,
		deaths = 0,
		fastTime = 0,
		aliveTime = 0,
		lastPos = nil,
		lastT = 0,
		pingSum = 0,
		pingN = 0,
		pingNext = 0,
		protectedPrev = false,
		protectEndedAt = nil,
		missAt = nil,
		blocks = {},
	}
end

-- Start recording a match with this roster.
function Telemetry.begin(matchMode: string, mapName: string, t: number, roster: { Combatant })
	if not TC.Enabled then
		return
	end
	active = true
	mode = matchMode
	map = mapName
	reporter = nil
	playing, goals = {}, {}
	realPlayers = TelemetryRules.newLevel(0, t)
	startedAt = t
	tally = TelemetryRules.new()
	recs = {}
	order = {}
	holder = nil
	for _, c in roster do
		Telemetry.register(c)
	end
	Telemetry.roster(roster, t)
end

-- Someone joined or left the match: how many of `roster` are real players from now on.
function Telemetry.roster(roster: { Combatant }, t: number)
	if not active then
		return
	end
	playing = {}
	local count = 0
	for _, c in roster do
		if c.player then
			playing[c.player] = c.side
			count += 1
			reporter = c.player
		end
	end
	TelemetryRules.setLevel(realPlayers, count, t)
	if mode == "FFA" then -- a side goes when its player does (MatchRules.removeSide), its goals too
		local kept = {}
		for _, c in roster do
			kept[c.side] = goals[c.side]
		end
		goals = kept
	end
end

-- A combatant joined the match (backfilled bot, or a player who took a bot's place).
function Telemetry.register(c: Combatant)
	if active and not recs[c] then
		local r = newRec(c)
		recs[c] = r
		table.insert(order, r)
		if c.player then
			unfinished[c.player] = unfinished[c.player] or { since = os.clock(), kos = 0, deaths = 0 }
			Telemetry.onboarding(c.player, TutorialRules.FIRST_MATCH)
			Telemetry.onboarding(c.player, TutorialRules.SECOND_MATCH) -- only once they have finished the first
		end
	end
end

function Telemetry.swing(c: Combatant)
	local r = recs[c]
	if r then
		r.swings += 1
		TelemetryRules.add(tally, r.isBot, "swings")
	end
end

-- outcome: "hit" (victims = how many it eliminated), "whiff" or "parried".
function Telemetry.swingOutcome(c: Combatant, outcome: string, victims: number)
	local r = recs[c]
	if not r then
		return
	end
	if outcome == "hit" then
		TelemetryRules.add(tally, r.isBot, "swingsHit")
		TelemetryRules.add(tally, r.isBot, "victimsHit", victims)
	elseif outcome == "whiff" then
		TelemetryRules.add(tally, r.isBot, "swingsWhiff")
	else
		TelemetryRules.add(tally, r.isBot, "swingsParried")
	end
end

function Telemetry.parry(c: Combatant)
	local r = recs[c]
	if r then
		TelemetryRules.add(tally, r.isBot, "parries")
	end
end

-- `first`: the first attacker this parrier blocked this frame (one parry = one block in the rate).
function Telemetry.parryBlock(parrier: Combatant, attacker: Combatant, t: number, first: boolean)
	local r = recs[parrier]
	if r then
		if first then
			TelemetryRules.add(tally, r.isBot, "parryBlocks")
		end
		r.blocks[attacker.id] = t
	end
end

function Telemetry.parryMiss(c: Combatant, t: number)
	local r = recs[c]
	if r then
		TelemetryRules.add(tally, r.isBot, "parryMisses")
		r.missAt = t
	end
end

function Telemetry.dash(c: Combatant)
	local r = recs[c]
	if r then
		TelemetryRules.add(tally, r.isBot, "dashes")
	end
end

-- A swing skipped `target` only because its dash was still invulnerable.
function Telemetry.dashDodge(target: Combatant)
	local r = recs[target]
	if r then
		TelemetryRules.add(tally, r.isBot, "dashDodges")
	end
end

function Telemetry.skid(c: Combatant)
	local r = recs[c]
	if r then
		r.skidLands = 0
		TelemetryRules.add(tally, r.isBot, "skids")
	end
end

function Telemetry.skidPhase(c: Combatant, phase: string)
	local r = recs[c]
	local lands = if r then r.skidLands else nil
	if not r or lands == nil then
		return
	end
	if phase == "jump" then
		TelemetryRules.add(tally, r.isBot, "slideJumps")
	else
		r.skidLands = lands + 1
		TelemetryRules.add(tally, r.isBot, "slideLands")
	end
end

function Telemetry.skidEnd(c: Combatant)
	local r = recs[c]
	local lands = if r then r.skidLands else nil
	if r and lands ~= nil then
		TelemetryRules.addChain(tally, r.isBot, lands)
		r.skidLands = nil
	end
end

function Telemetry.holdStart(c: Combatant, t: number)
	if recs[c] then
		holder = c
		holdStart = t
	end
end

-- cause: drop, goal, explosion, eliminated or matchEnd. No-op when nobody holds the bomb.
function Telemetry.holdEnd(cause: string, t: number)
	local c = holder
	if not c then
		return
	end
	holder = nil
	local r = recs[c]
	if r then
		TelemetryRules.addHold(tally, r.isBot, t - holdStart, cause)
	end
end

function Telemetry.goal(c: Combatant, t: number)
	local r = recs[c]
	if r then
		TelemetryRules.add(tally, r.isBot, "goals")
		goals[c.side] = (goals[c.side] or 0) + 1
	end
	Telemetry.holdEnd("goal", t)
end

-- Call before the victim's combat state is reset. `by` is the credited attacker (nil for explosions).
function Telemetry.eliminate(c: Combatant, by: Combatant?, cause: string, t: number)
	local r = recs[c]
	if not r then
		return
	end
	r.deaths += 1
	TelemetryRules.add(tally, r.isBot, "deaths")
	local mine = if c.player then unfinished[c.player] else nil
	if mine then
		mine.deaths += 1
	end
	if cause == "hammer" then
		local class = TelemetryRules.classifyVictim({
			windingUp = c:isWindingUp(),
			recoveryUntil = c.recoveryUntil,
			stunnedUntil = c.stunnedUntil,
			parryLockUntil = c.parryLockUntil,
			parrySlowUntil = c.parrySlowUntil,
			parryReady = c.cooldowns:ready("Parry", t),
			carrying = c.carrying,
		}, t)
		TelemetryRules.add(tally, r.isBot, "victim_" .. class)
		if TelemetryRules.withinWindow(r.missAt, t, TC.MissPunishWindow) then
			TelemetryRules.add(tally, r.isBot, "missesPunished")
		end
		if TelemetryRules.withinWindow(r.protectEndedAt, t, TC.SpawnCampWindow) then
			TelemetryRules.add(tally, r.isBot, "spawnCampDeaths")
		end
		local br = if by then recs[by] else nil
		if by and br then
			br.kills += 1
			TelemetryRules.add(tally, br.isBot, "kills")
			local theirs = if by.player then unfinished[by.player] else nil
			if theirs then
				theirs.kos += 1
			end
			if TelemetryRules.takeBlock(br.blocks, c.id, t, TC.CounterKillWindow) then
				TelemetryRules.add(tally, br.isBot, "counterKills")
			end
		end
	else
		TelemetryRules.add(tally, r.isBot, "explosionDeaths")
	end
	r.missAt = nil
	table.clear(r.blocks)
	r.protectEndedAt = nil
	r.lastPos = nil
	if holder == c then
		Telemetry.holdEnd("eliminated", t)
	end
end

-- Once per frame per living combatant during Live play: time alive, time moving fast, spawn
-- protection end, ping. No allocations.
function Telemetry.sample(c: Combatant, t: number, pos: Vector3)
	local r = recs[c]
	if not r then
		return
	end
	TelemetryRules.expireBlocks(r.blocks, t, TC.CounterKillWindow)
	local protected = t < c.spawnProtectUntil
	if protected then
		r.protectEndedAt = nil
	elseif r.protectedPrev then
		r.protectEndedAt = t
	end
	r.protectedPrev = protected

	local last = r.lastPos
	local dt = t - r.lastT
	-- Skip gaps (pauses, respawns): they aren't continuous movement.
	if last and dt > 0 and dt <= 0.25 then
		r.aliveTime += dt
		local speed = math.sqrt((pos.X - last.X) ^ 2 + (pos.Z - last.Z) ^ 2) / dt
		if speed > TC.FastSpeed and speed < TC.MaxSampleSpeed then
			r.fastTime += dt
		end
	end
	r.lastPos, r.lastT = pos, t

	if not r.isBot and t >= r.pingNext then
		r.pingNext = t + TC.PingInterval
		r.pingSum += c:ping()
		r.pingN += 1
	end
end

local function round(x: number, places: number): number
	local m = 10 ^ places
	return math.floor(x * m + 0.5) / m
end

-- Round every number in a flat table (keeps the JSON short).
local function rounded(src: { [string]: number }, places: number): { [string]: number }
	local out = {}
	for k, v in src do
		out[k] = round(v, places)
	end
	return out
end

local function publish(summary: any)
	local json = HttpService:JSONEncode(summary)
	print("[Telemetry] " .. json)
	workspace:SetAttribute("Telemetry_Last", json)

	local history: { any } = {}
	local previous = workspace:GetAttribute("Telemetry_History")
	if type(previous) == "string" then
		local ok, decoded = pcall(HttpService.JSONDecode, HttpService, previous)
		if ok and type(decoded) == "table" then
			history = decoded
		end
	end
	table.insert(history, summary)
	while #history > TC.HistorySize do
		table.remove(history, 1)
	end
	local encoded = HttpService:JSONEncode(history)
	while #encoded > MAX_HISTORY_CHARS and #history > 1 do
		table.remove(history, 1)
		encoded = HttpService:JSONEncode(history)
	end
	workspace:SetAttribute("Telemetry_History", encoded)
end

-- One event per match. Its value is the average; the first field, that average as a whole number, gives the
-- spread ("what does a typical match have?"), which an average over all matches hides.
local function report(average: number, completed: boolean)
	local player = reporter
	if not player then
		return
	end
	local Field = Enum.AnalyticsCustomFieldKeys
	local ok, err = pcall(function()
		AnalyticsService:LogCustomEvent(player, "MatchRealPlayers", average, {
			[Field.CustomField01.Name] = ("Real players - %d"):format(math.max(1, round(average, 0))),
			[Field.CustomField02.Name] = "Map - " .. map,
			[Field.CustomField03.Name] = if completed then "Ended - finished" else "Ended - cut short",
		})
	end)
	if not ok then
		warn("[BombRush] MatchRealPlayers event failed: " .. tostring(err))
	end
end

-- A new player did `name`, a step of the Creator Hub's onboarding funnel (TutorialRules.FUNNEL). Anything but their next
-- step is ignored, so callers needn't check who is new or what was logged before.
function Telemetry.onboarding(player: Player, name: string)
	local number = TutorialRules.funnelStep(TutorialRules.FUNNEL, reached[player] or 0, name)
	if not number or not player.Parent then
		return
	end
	reached[player] = number -- even if the call fails: Roblox fills the gap when their next step is logged
	local ok, err = pcall(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, number, name)
	end)
	if not ok then
		warn("[BombRush] onboarding funnel event failed: " .. tostring(err))
	end
	if name == TutorialRules.JOINED and playing[player] then
		Telemetry.onboarding(player, TutorialRules.FIRST_MATCH) -- their profile was slow: they are in it already
	end
end

-- The same for the tutorial's own funnel (TutorialRules.LESSON_FUNNEL). It is offered once per player, so their user id
-- is the funnel's session.
function Telemetry.tutorial(player: Player, name: string)
	local number = TutorialRules.funnelStep(TutorialRules.LESSON_FUNNEL, learned[player] or 0, name)
	if not number or not player.Parent then
		return
	end
	learned[player] = number
	local ok, err = pcall(function()
		AnalyticsService:LogFunnelStepEvent(player, "Tutorial", tostring(player.UserId), number, name)
	end)
	if not ok then
		warn("[BombRush] tutorial funnel event failed: " .. tostring(err))
	end
end

-- `player` is leaving the server. Call it before the match lets go of them: it wants their side and the score. A new
-- player whose first match isn't over goes into the "First match quit" funnel (TelemetryRules.QUIT_STEPS). It's a funnel
-- and not a custom event because on 2026-12-23 the live game's funnel events arrived and its custom ones hadn't.
function Telemetry.left(player: Player)
	local first = unfinished[player]
	local step = TutorialRules.FUNNEL[reached[player] or 0]
	reached[player], learned[player], unfinished[player] = nil, nil, nil
	if not first or step ~= TutorialRules.FIRST_MATCH then
		return
	end
	local side = playing[player]
	local lead = if side then TelemetryRules.lead(goals, side) else nil
	local Field = Enum.AnalyticsCustomFieldKeys
	local fields = {}
	fields[Field.CustomField01.Name], fields[Field.CustomField02.Name], fields[Field.CustomField03.Name] =
		TelemetryRules.quitFields(first.kos, first.deaths, lead)
	local ok, err = pcall(function()
		-- Every step up to the last, not just that one: each brings its name to the chart.
		for i = 1, TelemetryRules.quitStep(os.clock() - first.since) do
			AnalyticsService:LogFunnelStepEvent(player, TelemetryRules.QUIT_FUNNEL, tostring(player.UserId), i,
				TelemetryRules.QUIT_STEPS[i].name, fields)
		end
	end)
	if not ok then
		warn("[BombRush] first match quit event failed: " .. tostring(err))
	end
end

-- End of the match (completed = it ran to a result). Safe to call again: only the first counts.
function Telemetry.finish(t: number, completed: boolean, winner: string?)
	if not active then
		return
	end
	Telemetry.holdEnd("matchEnd", t)
	-- Match end also closes any remaining slide chains.
	for c in recs do
		Telemetry.skidEnd(c)
	end
	active = false
	local average = round(TelemetryRules.averageLevel(realPlayers, t), 1)
	report(average, completed)
	reporter = nil
	if completed then
		for player in playing do
			Telemetry.onboarding(player, TutorialRules.MATCH_DONE)
			unfinished[player] = nil
		end
	end
	playing = {}

	local players, bots = 0, 0
	local perCombatant = {}
	for _, r in order do
		TelemetryRules.add(tally, r.isBot, "fastTime", r.fastTime)
		TelemetryRules.add(tally, r.isBot, "aliveTime", r.aliveTime)
		if r.isBot then
			bots += 1
		else
			players += 1
		end
		table.insert(perCombatant, {
			id = r.id,
			isBot = r.isBot,
			swings = r.swings,
			kills = r.kills,
			deaths = r.deaths,
			fastTime = round(r.fastTime, 1),
			aliveTime = round(r.aliveTime, 1),
			avgPingMs = if r.pingN > 0 then round(r.pingSum / r.pingN * 1000, 0) else nil,
		})
	end

	local s = TelemetryRules.summarize(tally)
	local holds: any = {}
	holds.count = s.holds.count
	holds.humanCount = s.holds.humanCount
	holds.median = s.holds.median
	holds.humanMedian = s.holds.humanMedian
	publish({
		v = 1,
		mode = mode,
		completed = completed,
		winner = winner,
		duration = round(t - startedAt, 1),
		players = players, -- everyone who played any of it...
		bots = bots,
		realPlayers = average, -- ...and the average number of real players at once
		-- counts: events by the actor (swings, kills...) or victim (deaths, victim_*); humanCounts: the human subset.
		counts = rounded(s.counts, 1),
		humanCounts = rounded(s.humanCounts, 1),
		rates = rounded(s.rates, 3),
		humanRates = rounded(s.humanRates, 3),
		chainMedian = s.chainMedian,
		chainMax = s.chainMax,
		humanChainMedian = s.humanChainMedian,
		humanChainMax = s.humanChainMax,
		holds = rounded(holds, 2),
		combatants = perCombatant,
	})
end

return Telemetry
