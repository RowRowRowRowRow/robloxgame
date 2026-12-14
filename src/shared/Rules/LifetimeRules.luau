--!strict
-- Lifetime player stats (server/PlayerStats.luau): K.O.s, wins and goals summed over every match a
-- real player has played. Pure: the DataStore record is normalised here, unsaved increments are
-- merged into it in one UpdateAsync (so two servers saving the same player never lose a count), and
-- the retry back-off is computed here.

local LifetimeRules = {}

export type Totals = { kos: number, wins: number, goals: number }

LifetimeRules.FIELDS = { "kos", "wins", "goals" }

function LifetimeRules.zero(): Totals
	return { kos = 0, wins = 0, goals = 0 }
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
		(t :: any)[f] = (saved :: any)[f] + (pending :: any)[f]
	end
	return t
end

-- Take `saved` (a snapshot that was written) off `pending`, keeping increments made meanwhile.
function LifetimeRules.subtract(pending: Totals, saved: Totals)
	for _, f in LifetimeRules.FIELDS do
		(pending :: any)[f] = math.max(0, (pending :: any)[f] - (saved :: any)[f])
	end
end

function LifetimeRules.isEmpty(t: Totals): boolean
	return t.kos == 0 and t.wins == 0 and t.goals == 0
end

function LifetimeRules.copy(t: Totals): Totals
	return { kos = t.kos, wins = t.wins, goals = t.goals }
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
	return { kos = totals.kos, wins = totals.wins, goals = totals.goals, ops = ops }
end

-- Seconds to wait before retry `attempt` (1, 2, ...): doubling from `base`, capped at `cap`.
function LifetimeRules.retryDelay(attempt: number, base: number, cap: number): number
	return math.min(cap, base * 2 ^ (attempt - 1))
end

return LifetimeRules
