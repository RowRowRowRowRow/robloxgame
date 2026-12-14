--!strict
-- Pure match state machine: Idle -> Countdown -> Live <-> GoalPause -> Results -> Idle.
-- "Sides" are team names in Team mode, or combatant ids in FFA mode.

export type MatchState = "Idle" | "Countdown" | "Live" | "GoalPause" | "Results"

export type MatchConfig = {
	GoalsToWin: number,
	MatchDuration: number,
	CountdownDuration: number,
	GoalPauseDuration: number,
	ResultsDuration: number,
}

export type Event =
	{ kind: "LiveStarted" }
	| { kind: "Goal", side: string }
	| { kind: "SuddenDeath" }
	| { kind: "MatchEnded", winner: string?, reason: "Goals" | "Time" | "Forfeit" }
	| { kind: "PauseEnded" }
	| { kind: "ResultsEnded" }

local MatchRules = {}
MatchRules.__index = MatchRules

export type Match = typeof(setmetatable(
	{} :: {
		cfg: MatchConfig,
		state: MatchState,
		sides: { string },
		scores: { [string]: number },
		suddenDeath: boolean,
		phaseEndsAt: number, -- countdown/pause/results end time
		liveRemaining: number, -- seconds of live time left (paused outside Live)
		liveResumedAt: number?,
		winner: string?,
		pendingWinner: string?,
	},
	MatchRules
))

function MatchRules.new(cfg: MatchConfig): Match
	return setmetatable({
		cfg = cfg,
		state = "Idle" :: MatchState,
		sides = {},
		scores = {},
		suddenDeath = false,
		phaseEndsAt = 0,
		liveRemaining = cfg.MatchDuration,
		liveResumedAt = nil :: number?,
		winner = nil :: string?,
		pendingWinner = nil :: string?,
	}, MatchRules)
end

function MatchRules.start(self: Match, sides: { string }, now: number)
	self.state = "Countdown"
	self.sides = table.clone(sides)
	self.scores = {}
	for _, side in sides do
		self.scores[side] = 0
	end
	self.suddenDeath = false
	self.winner = nil
	self.pendingWinner = nil
	self.liveRemaining = self.cfg.MatchDuration
	self.liveResumedAt = nil
	self.phaseEndsAt = now + self.cfg.CountdownDuration
end

function MatchRules.addSide(self: Match, side: string)
	if self.scores[side] == nil then
		table.insert(self.sides, side)
		self.scores[side] = 0
	end
end

function MatchRules.removeSide(self: Match, side: string)
	local index = table.find(self.sides, side)
	if index then
		table.remove(self.sides, index)
		self.scores[side] = nil
	end
	if self.pendingWinner == side then
		self.pendingWinner = nil
	end
end

function MatchRules.timeLeft(self: Match, now: number): number
	if self.state == "Live" and self.liveResumedAt then
		return math.max(0, self.liveRemaining - (now - self.liveResumedAt))
	end
	return self.liveRemaining
end

function MatchRules._pauseClock(self: Match, now: number)
	self.liveRemaining = self:timeLeft(now)
	self.liveResumedAt = nil
end

function MatchRules._resume(self: Match, now: number)
	self.state = "Live"
	self.liveResumedAt = now
end

-- Unique leader, or nil if tied at the top.
function MatchRules.leader(self: Match): string?
	local best: string? = nil
	local bestScore = -1
	local tied = false
	for _, side in self.sides do
		local s = self.scores[side]
		if s > bestScore then
			best, bestScore, tied = side, s, false
		elseif s == bestScore then
			tied = true
		end
	end
	if tied then
		return nil
	end
	return best
end

function MatchRules._end(self: Match, winner: string?, reason: "Goals" | "Time" | "Forfeit", now: number): Event
	self:_pauseClock(now)
	self.state = "Results"
	self.winner = winner
	self.pendingWinner = nil
	self.phaseEndsAt = now + self.cfg.ResultsDuration
	return { kind = "MatchEnded", winner = winner, reason = reason }
end

function MatchRules.goal(self: Match, side: string, now: number): { Event }
	if self.state ~= "Live" or self.scores[side] == nil then
		return {}
	end
	self.scores[side] += 1
	local events: { Event } = { { kind = "Goal", side = side } }
	if self.suddenDeath or self.scores[side] >= self.cfg.GoalsToWin then
		self.pendingWinner = side
	end
	self:_pauseClock(now)
	self.state = "GoalPause"
	self.phaseEndsAt = now + self.cfg.GoalPauseDuration
	return events
end

-- End immediately (e.g. everyone on one side left).
function MatchRules.forfeit(self: Match, winner: string?, now: number): Event?
	if self.state == "Idle" or self.state == "Results" then
		return nil
	end
	return self:_end(winner, "Forfeit", now)
end

function MatchRules.update(self: Match, now: number): { Event }
	local events: { Event } = {}
	if self.state == "Countdown" and now >= self.phaseEndsAt then
		self:_resume(now)
		table.insert(events, { kind = "LiveStarted" })
	elseif self.state == "GoalPause" and now >= self.phaseEndsAt then
		local winner = self.pendingWinner
		if winner then
			table.insert(events, self:_end(winner, "Goals", now))
		else
			self:_resume(now)
			table.insert(events, { kind = "PauseEnded" })
		end
	elseif self.state == "Live" and not self.suddenDeath and self:timeLeft(now) <= 0 then
		local winner = self:leader()
		if winner then
			table.insert(events, self:_end(winner, "Time", now))
		else
			self:_pauseClock(now)
			self.suddenDeath = true
			table.insert(events, { kind = "SuddenDeath" })
		end
	elseif self.state == "Results" and now >= self.phaseEndsAt then
		self.state = "Idle"
		table.insert(events, { kind = "ResultsEnded" })
	end
	return events
end

return MatchRules
