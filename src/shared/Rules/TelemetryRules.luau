--!strict
-- Pure telemetry maths: victim classification, a counter tally and the derived rates.
-- No Roblox APIs; time is passed in. The server wiring is server/Telemetry.luau.

local TelemetryRules = {}

export type VictimState = {
	windingUp: boolean,
	recoveryUntil: number,
	stunnedUntil: number,
	parryLockUntil: number, -- missed-parry lockout (no actions)
	parrySlowUntil: number,
	parryReady: boolean, -- the Parry cooldown is up
	carrying: boolean,
}

export type Counters = { [string]: number }

-- A count that changes now and then (the real players in a match), averaged over time.
export type Level = { value: number, since: number, startedAt: number, area: number }

-- `all` counts every event; `humans` only those whose subject is a human player (the subject is
-- the actor for swings/parries/dashes/kills, the victim for deaths and victim classes).
export type Tally = {
	all: Counters,
	humans: Counters,
	holds: { number },
	humanHolds: { number },
	chains: { number },
	humanChains: { number },
}

TelemetryRules.VICTIM_CLASSES = { "winding", "recovering", "stunned", "parryLocked", "parrySlowed", "parryCooldown", "carrying", "exposed" }

-- What the victim was doing when a hammer hit landed. First match wins.
function TelemetryRules.classifyVictim(s: VictimState, t: number): string
	if s.windingUp then
		return "winding"
	elseif s.recoveryUntil > t then
		return "recovering"
	elseif s.stunnedUntil > t then
		return "stunned"
	elseif s.parryLockUntil > t then
		return "parryLocked"
	elseif s.parrySlowUntil > t then
		return "parrySlowed"
	elseif not s.parryReady then
		return "parryCooldown"
	elseif s.carrying then
		return "carrying"
	end
	return "exposed"
end

-- Is `now` within `window` seconds after `since`? (since == nil: never happened.)
function TelemetryRules.withinWindow(since: number?, now: number, window: number): boolean
	return since ~= nil and now >= since and now - since <= window
end

function TelemetryRules.expireBlocks(blocks: { [string]: number }, now: number, window: number)
	for attacker, blockedAt in blocks do
		if now - blockedAt > window then
			blocks[attacker] = nil
		end
	end
end

function TelemetryRules.takeBlock(blocks: { [string]: number }, attacker: string, now: number, window: number): boolean
	local blockedAt = blocks[attacker]
	blocks[attacker] = nil
	return TelemetryRules.withinWindow(blockedAt, now, window)
end

function TelemetryRules.median(list: { number }): number?
	local n = #list
	if n == 0 then
		return nil
	end
	local sorted = table.clone(list)
	table.sort(sorted)
	if n % 2 == 1 then
		return sorted[(n + 1) // 2]
	end
	return (sorted[n // 2] + sorted[n // 2 + 1]) / 2
end

function TelemetryRules.newLevel(value: number, t: number): Level
	return { value = value, since = t, startedAt = t, area = 0 }
end

function TelemetryRules.setLevel(level: Level, value: number, t: number)
	level.area += level.value * math.max(0, t - level.since)
	level.value, level.since = value, t
end

-- The average from the start until `t` (the value itself if no time has passed).
function TelemetryRules.averageLevel(level: Level, t: number): number
	local span = t - level.startedAt
	if span <= 0 then
		return level.value
	end
	return (level.area + level.value * math.max(0, t - level.since)) / span
end

function TelemetryRules.new(): Tally
	return { all = {}, humans = {}, holds = {}, humanHolds = {}, chains = {}, humanChains = {} }
end

-- Count an event. `isBot` is the subject's kind.
function TelemetryRules.add(tally: Tally, isBot: boolean, key: string, n: number?)
	local amount = n or 1
	tally.all[key] = (tally.all[key] or 0) + amount
	if not isBot then
		tally.humans[key] = (tally.humans[key] or 0) + amount
	end
end

function TelemetryRules.addHold(tally: Tally, isBot: boolean, duration: number, cause: string)
	table.insert(tally.holds, duration)
	if not isBot then
		table.insert(tally.humanHolds, duration)
	end
	TelemetryRules.add(tally, isBot, "holdEnd_" .. cause)
end

function TelemetryRules.addChain(tally: Tally, isBot: boolean, length: number)
	table.insert(tally.chains, length)
	if not isBot then
		table.insert(tally.humanChains, length)
	end
end

local function maximum(list: { number }): number?
	local largest = list[1]
	for _, value in list do
		largest = math.max(largest, value)
	end
	return largest
end

local function ratio(a: number?, b: number?): number?
	if not b or b <= 0 then
		return nil
	end
	return (a or 0) / b
end

-- Derived rates for one counter set. A rate with nothing to divide by is left out (nil).
function TelemetryRules.rates(c: Counters): { [string]: number }
	local out: { [string]: number? } = {}
	local hammerDeaths = 0
	for _, class in TelemetryRules.VICTIM_CLASSES do
		hammerDeaths += c["victim_" .. class] or 0
	end
	out.hitRate = ratio(c.swingsHit, c.swings)
	out.whiffRate = ratio(c.swingsWhiff, c.swings)
	out.parriedRate = ratio(c.swingsParried, c.swings)
	out.killsPerSwing = ratio(c.kills, c.swings)
	out.parryBlockRate = ratio(c.parryBlocks, c.parries)
	out.parryMissRate = ratio(c.parryMisses, c.parries)
	out.missPunishRate = ratio(c.missesPunished, c.parryMisses)
	out.counterKillRate = ratio(c.counterKills, c.parryBlocks)
	out.exposedKillShare = ratio(c.victim_exposed, hammerDeaths)
	out.spawnCampShare = ratio(c.spawnCampDeaths, c.deaths)
	out.fastTimeShare = ratio(c.fastTime, c.aliveTime)
	out.dashDodgeRate = ratio(c.dashDodges, c.dashes)
	return out :: any
end

-- New players who leave before their first match is over (the "First match quit" funnel): step i is reached by those
-- who lasted `at` seconds from its kick-off, so the drop after a step is everyone who left in that stretch. Changing the
-- times or the wording below splits the charts: old and new events can't be compared.
TelemetryRules.QUIT_FUNNEL = "First match quit"
TelemetryRules.QUIT_STEPS = {
	{ at = 0, name = "Quit" },
	{ at = 20, name = "Lasted 20 s" },
	{ at = 60, name = "Lasted 1 min" },
	{ at = 120, name = "Lasted 2 min" },
	{ at = 180, name = "Lasted 3 min" },
}

-- The last of QUIT_STEPS someone who left after `seconds` had reached.
function TelemetryRules.quitStep(seconds: number): number
	local step = 1
	for i, s in TelemetryRules.QUIT_STEPS do
		if seconds >= s.at then
			step = i
		end
	end
	return step
end

-- How far `side` is ahead of the best other side (negative: behind). A side that hasn't scored may be missing.
function TelemetryRules.lead(goals: { [string]: number }, side: string): number
	local best = 0
	for other, n in goals do
		if other ~= side then
			best = math.max(best, n)
		end
	end
	return (goals[side] or 0) - best
end

-- How their match was going, as the event's three custom fields. lead: nil if they weren't in a match any more (sent to
-- the lobby for standing still or by an admin, or it was stopped).
function TelemetryRules.quitFields(kos: number, deaths: number, lead: number?): (string, string, string)
	local score = if not lead then "not in the match"
		elseif lead > 0 then "winning"
		elseif lead == 0 then "level"
		elseif lead > -3 then "losing by 1 or 2"
		else "losing by 3 or more"
	return "K.O.s - " .. (if kos == 0 then "0" elseif kos < 3 then "1 or 2" else "3 or more"),
		"Deaths - " .. (if deaths == 0 then "0" elseif deaths < 3 then "1 or 2" elseif deaths < 6 then "3 to 5" else "6 or more"),
		"Score - " .. score
end

local function copy(c: Counters): Counters
	return table.clone(c)
end

function TelemetryRules.summarize(tally: Tally)
	return {
		counts = copy(tally.all),
		rates = TelemetryRules.rates(tally.all),
		humanCounts = copy(tally.humans),
		humanRates = TelemetryRules.rates(tally.humans),
		chainMedian = TelemetryRules.median(tally.chains),
		chainMax = maximum(tally.chains),
		humanChainMedian = TelemetryRules.median(tally.humanChains),
		humanChainMax = maximum(tally.humanChains),
		holds = {
			count = #tally.holds,
			median = TelemetryRules.median(tally.holds),
			humanCount = #tally.humanHolds,
			humanMedian = TelemetryRules.median(tally.humanHolds),
		},
	}
end

return TelemetryRules
