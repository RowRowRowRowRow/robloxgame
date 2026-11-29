--!strict
-- Pure lobby-vote logic: which mode the next match plays.

local VoteRules = {}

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

-- The mode with the most votes. On a tie (including nobody voting) the mode that did NOT play
-- last wins, so the modes take turns instead of one starving the other; with no history, the
-- first tied mode in `modes` wins.
function VoteRules.winner(counts: { [string]: number }, modes: { string }, lastMode: string?): string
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
	for _, mode in tied do
		if mode ~= lastMode then
			return mode
		end
	end
	return tied[1]
end

return VoteRules
