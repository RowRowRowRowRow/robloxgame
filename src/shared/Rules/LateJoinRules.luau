--!strict
-- Pure rules for joining a match that's already running, in place of a bot (server Match.joinLate and Vote).

local LateJoinRules = {}

export type Side = { side: string, humans: number, score: number }
export type Bot = { carrying: boolean, down: boolean, distance: number }

-- Can someone still join? Not in the closing seconds, in sudden death, or once the winning goal is in
-- (decided): the next match is moments away.
function LateJoinRules.open(state: string, timeLeft: number, suddenDeath: boolean, decided: boolean, minTimeLeft: number): boolean
	if state ~= "Countdown" and state ~= "Live" and state ~= "GoalPause" then
		return false
	end
	return not suddenDeath and not decided and timeLeft >= minTimeLeft
end

-- The side a newcomer plays for: the one they were on already (`previous`: they left and came back, so nobody
-- can hop to the winners), else the fewest players, then the lower score, then the first listed. nil: every
-- side is full of players.
function LateJoinRules.side(sides: { Side }, teamSize: number, previous: string?): string?
	local best: Side? = nil
	for _, s in sides do
		if s.humans < teamSize then
			if s.side == previous then
				return s.side
			end
			if not best or s.humans < best.humans or (s.humans == best.humans and s.score < best.score) then
				best = s
			end
		end
	end
	return if best then best.side else nil
end

-- Which of a side's bots makes way (its index): one that's knocked out, else the furthest from the bomb, so
-- nobody sees it go. Never the bomb's carrier: the bomb would drop. nil: none can right now.
function LateJoinRules.bot(bots: { Bot }): number?
	local best: number? = nil
	for i, b in bots do
		if not b.carrying then
			local current = if best then bots[best] else nil
			if not current or (b.down and not current.down)
				or (b.down == current.down and b.distance > current.distance)
			then
				best = i
			end
		end
	end
	return best
end

return LateJoinRules
