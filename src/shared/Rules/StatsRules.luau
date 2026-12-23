--!strict
-- Per-match player stats and end-of-round awards (the ROUND STATS screen). Pure: no Roblox APIs.
-- Match feeds events in (StatsRules.add); the snapshot carries the rows and, at Results, the awards.

export type Row = {
	id: string,
	name: string,
	side: string,
	isBot: boolean,
	goals: number,
	kos: number, -- enemies knocked out with the hammer
	steals: number, -- of those, enemies knocked out while carrying the bomb
	assists: number, -- enemies you bashed that a teammate then knocked out
	blocks: number, -- swings and bashes parried
	deaths: number,
	booms: number, -- blown up holding the bomb
	carry: number, -- seconds holding the bomb
	streak: number, -- K.O.s since this player was last knocked out
	bestStreak: number,
}

export type Award = { id: string, title: string, detail: string }

export type Stats = { rows: { [string]: Row }, order: { string } }

local StatsRules = {}

function StatsRules.new(): Stats
	return { rows = {}, order = {} }
end

-- Add a combatant (idempotent: a rejoin keeps its row).
function StatsRules.ensure(stats: Stats, id: string, name: string, side: string, isBot: boolean): Row
	local row = stats.rows[id]
	if row then
		row.side = side
		return row
	end
	local new: Row = {
		id = id,
		name = name,
		side = side,
		isBot = isBot,
		goals = 0,
		kos = 0,
		steals = 0,
		assists = 0,
		blocks = 0,
		deaths = 0,
		booms = 0,
		carry = 0,
		streak = 0,
		bestStreak = 0,
	}
	stats.rows[id] = new
	table.insert(stats.order, id)
	return new
end

-- Forget a combatant taken out of the match for good (an admin turned the bots off).
function StatsRules.remove(stats: Stats, id: string)
	local index = table.find(stats.order, id)
	if index then
		table.remove(stats.order, index)
		stats.rows[id] = nil
	end
end

-- Add `n` to a numeric field of `id`'s row; ignored for anyone not in this match (practice).
function StatsRules.add(stats: Stats, id: string, field: string, n: number)
	local row = stats.rows[id] :: any
	if row and type(row[field]) == "number" then
		row[field] += n
	end
end

-- `byId` knocked out `victimId`: the K.O. counts toward a streak, the victim's ends. Returns the
-- attacker's streak now (0 if they aren't in the match).
function StatsRules.knockout(stats: Stats, byId: string?, victimId: string): number
	local victim = stats.rows[victimId]
	if victim then
		victim.streak = 0
	end
	local by = if byId then stats.rows[byId] else nil
	if not by or byId == victimId then
		return 0
	end
	by.streak += 1
	by.bestStreak = math.max(by.bestStreak, by.streak)
	return by.streak
end

-- What the announcer calls a streak of `n` K.O.s (nil below 2).
function StatsRules.streakCall(n: number): string?
	if n >= 5 then
		return "UNSTOPPABLE!"
	elseif n == 4 then
		return "RAMPAGE!"
	elseif n == 3 then
		return "TRIPLE K.O.!"
	elseif n == 2 then
		return "DOUBLE K.O.!"
	end
	return nil
end

-- One number for ordering and MVP: scoring matters most, then taking the bomb off people, K.O.s,
-- parries, assists and carrying. Blowing yourself up costs a little.
function StatsRules.score(row: Row): number
	return row.goals * 100 + row.steals * 30 + row.kos * 20 + row.blocks * 15 + row.assists * 10 + math.floor(row.carry * 2) - row.booms * 10
end

-- Rows, best first (score, then goals, then fewer deaths, then name).
function StatsRules.sorted(stats: Stats): { Row }
	local list: { Row } = {}
	for _, id in stats.order do
		table.insert(list, stats.rows[id])
	end
	table.sort(list, function(a, b)
		local sa, sb = StatsRules.score(a), StatsRules.score(b)
		if sa ~= sb then
			return sa > sb
		elseif a.goals ~= b.goals then
			return a.goals > b.goals
		elseif a.deaths ~= b.deaths then
			return a.deaths < b.deaths
		end
		return a.name < b.name
	end)
	return list
end

local function best(list: { Row }, value: (Row) -> number, minimum: number): Row?
	local top: Row? = nil
	local topValue = minimum - 1e-9
	for _, row in list do
		local v = value(row)
		if v > topValue then
			top, topValue = row, v
		end
	end
	return top
end

local function plural(n: number, one: string, many: string): string
	return ("%d %s"):format(n, if n == 1 then one else many)
end

-- The awards strip, at most `limit` (default 4), each title once: MVP, the winning goal, then the
-- standout stat lines. finisherId: who scored the match-winning goal (nil if it ended on time).
function StatsRules.awards(stats: Stats, finisherId: string?, limit: number?): { Award }
	local list = StatsRules.sorted(stats)
	local out: { Award } = {}
	local function push(row: Row?, title: string, detail: string)
		if row and #out < (limit or 4) then
			table.insert(out, { id = row.id, title = title, detail = detail })
		end
	end
	local mvp = best(list, StatsRules.score, 1)
	if mvp then
		push(mvp, "MVP", ("%d points"):format(StatsRules.score(mvp)))
	end
	if finisherId and stats.rows[finisherId] then
		push(stats.rows[finisherId], "FINISHER", "Winning goal")
	end
	local thief = best(list, function(r)
		return r.steals
	end, 1)
	if thief then
		push(thief, "BOMB THIEF", plural(thief.steals, "carrier K.O.", "carrier K.O.s"))
	end
	local wall = best(list, function(r)
		return r.blocks
	end, 2)
	if wall then
		push(wall, "THE WALL", plural(wall.blocks, "parry", "parries"))
	end
	local runner = best(list, function(r)
		return r.carry
	end, 8)
	if runner then
		push(runner, "BALL HOG", ("%ds with the bomb"):format(math.floor(runner.carry)))
	end
	local fire = best(list, function(r)
		return r.bestStreak
	end, 3)
	if fire then
		push(fire, "ON FIRE", ("%d K.O.s in a row"):format(fire.bestStreak))
	end
	local boom = best(list, function(r)
		return r.booms
	end, 1)
	if boom then
		push(boom, "KABOOM", plural(boom.booms, "self-destruct", "self-destructs"))
	end
	return out
end

return StatsRules
