--!strict
-- Pure lobby-vote logic: which mode the next match plays, and when the vote can stop early.

local VoteRules = {}

-- Random integer in [1, n]; injectable so tests are deterministic.
export type Rand = (n: number) -> number

local function defaultRand(n: number): number
	return math.random(1, n)
end

-- An idle returnee still needs a ballot so they can vote their way back in.
function VoteRules.participation(inMatch: boolean, manual: boolean, idle: boolean): (boolean, boolean)
	local audience = not inMatch and not manual
	return audience, audience and not idle
end

-- Casting closes at the deadline even if the server has yet to end the vote.
function VoteRules.canCast(active: boolean, locked: boolean, now: number, endsAt: number): boolean
	return active and not locked and now < endsAt
end

-- Votes per mode. `votes` maps any voter key to a mode; votes for unknown modes are ignored.
function VoteRules.tally(votes: { [any]: string }, modes: { string }): { [string]: number }
	local counts: { [string]: number } = {}
	for _, mode in modes do
		counts[mode] = 0
	end
	for _, mode in votes do
		if counts[mode] ~= nil then
			counts[mode] += 1
		end
	end
	return counts
end

-- Modes sharing the highest count, in `modes` order.
local function leaders(counts: { [string]: number }, modes: { string }): { string }
	local best = -1
	for _, mode in modes do
		best = math.max(best, counts[mode] or 0)
	end
	local tied: { string } = {}
	for _, mode in modes do
		if (counts[mode] or 0) == best then
			table.insert(tied, mode)
		end
	end
	return tied
end

-- The mode with the most votes. On a tie (including nobody voting) the mode that was played last
-- is left out; if more than one mode is still tied (or it's the first game), pick at random.
function VoteRules.winner(counts: { [string]: number }, modes: { string }, lastMode: string?, rand: Rand?): string
	local tied = leaders(counts, modes)
	if #tied == 1 then
		return tied[1]
	end
	local pool: { string } = {}
	for _, mode in tied do
		if mode ~= lastMode then
			table.insert(pool, mode)
		end
	end
	if #pool == 0 then
		pool = tied
	end
	return pool[(rand or defaultRand)(#pool)]
end

-- Is the result already certain, whatever the `remaining` voters who haven't voted yet do?
-- The worst case for the leader is every remaining vote going to one rival. If that rival could
-- only tie, the tie-break settles it, so it's certain only if the tie-break is guaranteed to favour
-- the leader (the rival was the mode played last). Everyone has voted (remaining 0): certain.
function VoteRules.decided(counts: { [string]: number }, modes: { string }, remaining: number, lastMode: string?): boolean
	if remaining <= 0 then
		return true
	end
	-- Nobody has voted yet: nothing is decided (with a single mode this would otherwise lock at once
	-- and start a match nobody asked for).
	local any = false
	for _, mode in modes do
		if (counts[mode] or 0) > 0 then
			any = true
		end
	end
	if not any then
		return false
	end
	local tied = leaders(counts, modes)
	if #tied ~= 1 then
		return false
	end
	local leader = tied[1]
	local lead = counts[leader] or 0
	for _, mode in modes do
		if mode ~= leader then
			local best = (counts[mode] or 0) + remaining
			if best > lead then
				return false
			elseif best == lead and mode ~= lastMode then
				return false
			end
		end
	end
	return true
end

-- Who plays the next match: everyone in the lobby, except players in the practice room who didn't
-- vote (they opted out by staying). Keeps the lobby's order. `lobby` holds any keys (players in the game).
function VoteRules.matchPlayers<T>(lobby: { T }, practising: { [T]: boolean }, votes: { [T]: any }): { T }
	local chosen: { T } = {}
	for _, key in lobby do
		if not practising[key] or votes[key] ~= nil then
			table.insert(chosen, key)
		end
	end
	return chosen
end

return VoteRules
