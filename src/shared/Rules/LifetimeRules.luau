--!strict
-- Lifetime player stats (server/PlayerStats.luau): K.O.s, wins, goals, blocks (parried swings), matches finished,
-- steals (carrier K.O.s), assists and slam K.O.s summed over every match a
-- real player has played. Pure: the DataStore record is normalised here, unsaved increments are
-- merged into it in one UpdateAsync (so two servers saving the same player never lose a count), and
-- the retry back-off is computed here.

local LifetimeRules = {}

export type Totals = { kos: number, wins: number, goals: number, blocks: number, matches: number, steals: number,
	assists: number, slamKos: number }
export type Rank = { id: number, name: string, value: number } -- one leaderboard row

LifetimeRules.FIELDS = { "kos", "wins", "goals", "blocks", "matches", "steals", "assists", "slamKos" }

function LifetimeRules.zero(): Totals
	return { kos = 0, wins = 0, goals = 0, blocks = 0, matches = 0, steals = 0, assists = 0, slamKos = 0 }
end

-- A stored record (or nil, or anything malformed) as clean totals: whole numbers, never negative.
function LifetimeRules.normalize(raw: any): Totals
	local t = LifetimeRules.zero()
	if type(raw) == "table" then
		for _, f in LifetimeRules.FIELDS do
			local v = raw[f]
			if type(v) == "number" and v == v and v > 0 and v < math.huge then
				(t :: any)[f] = math.floor(v)
			end
		end
	end
	return t
end

-- The saved totals plus the unsaved increments (a new table).
function LifetimeRules.merge(saved: Totals, pending: Totals): Totals
	local t = LifetimeRules.zero()
	for _, f in LifetimeRules.FIELDS do
		(t :: any)[f] = ((saved :: any)[f] or 0) + ((pending :: any)[f] or 0)
	end
	return t
end

-- Take `saved` (a snapshot that was written) off `pending`, keeping increments made meanwhile.
function LifetimeRules.subtract(pending: Totals, saved: Totals)
	for _, f in LifetimeRules.FIELDS do
		(pending :: any)[f] = math.max(0, ((pending :: any)[f] or 0) - ((saved :: any)[f] or 0))
	end
end

function LifetimeRules.isEmpty(t: Totals): boolean
	for _, f in LifetimeRules.FIELDS do
		if ((t :: any)[f] or 0) ~= 0 then
			return false
		end
	end
	return true
end

function LifetimeRules.copy(t: Totals): Totals
	return LifetimeRules.merge(t, LifetimeRules.zero())
end

-- The new DataStore record after applying the increments `snapshot`, saved as operation `opId`. A
-- retried UpdateAsync whose first try did commit (its reply was lost) finds `opId` among the record's
-- recent operations and changes nothing, so a retry never counts twice. Keeps the last `keep` IDs.
function LifetimeRules.apply(old: any, snapshot: Totals, opId: string, keep: number): { [string]: any }
	local ops: { string } = {}
	if type(old) == "table" and type(old.ops) == "table" then
		for _, id in old.ops do
			if type(id) == "string" then
				table.insert(ops, id)
			end
		end
	end
	local totals = LifetimeRules.normalize(old)
	if not table.find(ops, opId) then
		totals = LifetimeRules.merge(totals, snapshot)
		table.insert(ops, opId)
	end
	while #ops > keep do
		table.remove(ops, 1)
	end
	local record: { [string]: any } = { ops = ops }
	-- Keep counters this version doesn't know (written by a newer server) instead of erasing them.
	if type(old) == "table" then
		for k, v in old do
			if type(k) == "string" and k ~= "ops" and type(v) == "number" then
				record[k] = v
			end
		end
	end
	for _, f in LifetimeRules.FIELDS do
		record[f] = (totals :: any)[f]
	end
	return record
end

-- The rows to show: the last global page with this server's players' current totals laid over it, so a
-- new goal shows at once instead of at the next page read. One row per player (the higher value:
-- totals only go up, and either source can be behind), best first, at most `limit`, no zeros.
function LifetimeRules.board(global: { Rank }, live: { Rank }, limit: number): { Rank }
	local byId: { [number]: Rank } = {}
	for _, list in { global, live } do
		for _, row in list do
			local seen = byId[row.id]
			if row.value > 0 and (not seen or row.value >= seen.value) then
				byId[row.id] = row
			end
		end
	end
	local out: { Rank } = {}
	for _, row in byId do
		table.insert(out, row)
	end
	table.sort(out, function(a, b)
		return if a.value ~= b.value then a.value > b.value else a.id < b.id
	end)
	for i = #out, limit + 1, -1 do
		out[i] = nil
	end
	return out
end

-- Seconds to wait before retry `attempt` (1, 2, ...): doubling from `base`, capped at `cap`.
function LifetimeRules.retryDelay(attempt: number, base: number, cap: number): number
	return math.min(cap, base * 2 ^ (attempt - 1))
end

return LifetimeRules
