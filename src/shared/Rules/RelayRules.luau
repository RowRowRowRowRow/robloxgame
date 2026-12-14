--!strict
-- The Relay (docs/PROGRESSION_CODEX.md section 2): credit for the teammates who set up a goal.
--   steal -> score: you knock out the enemy carrier, and a teammate makes the very next pickup within
--                   StealWindow seconds and scores on that carry.
--   clear -> score: during the scoring carry you knock out an enemy within Radius studs of your
--                   carrier, at most Window seconds before the goal.
--   shield -> score: during the scoring carry you block a swing within Radius studs of your carrier,
--                    at most Window seconds before the goal.
-- Pure. The caller (server/Progress) feeds events in order with the distance to the current carrier
-- already measured. One credit per helper per goal (the first qualifying kind is kept); the scorer
-- never helps themselves.

local RelayRules = {}

export type Helper = { id: string, kind: string, t: number }
export type State = {
	carrierId: string?,
	carrierSide: string?,
	helpers: { [string]: Helper },
	steal: Helper?, -- a carrier K.O. waiting for the killer's team to pick the bomb up
	stealSide: string?,
}

function RelayRules.new(): State
	return { carrierId = nil, carrierSide = nil, helpers = {}, steal = nil, stealSide = nil }
end

local function clearCarry(s: State)
	s.carrierId, s.carrierSide = nil, nil
	s.helpers = {}
end

-- `id` (on `side`) picked the bomb up at `t`.
function RelayRules.pickup(cfg: any, s: State, id: string, side: string, t: number)
	clearCarry(s)
	s.carrierId, s.carrierSide = id, side
	local steal = s.steal
	if steal and s.stealSide == side and steal.id ~= id and t - steal.t <= cfg.StealWindow then
		s.helpers[steal.id] = steal
	end
	s.steal, s.stealSide = nil, nil
end

-- `killerId` (on `killerSide`) knocked out `victimId` at `t`. `distToCarrier` is the victim's distance
-- from the current carrier (nil if nobody carries).
function RelayRules.knockout(cfg: any, s: State, killerId: string, killerSide: string, victimId: string, distToCarrier: number?, t: number)
	if victimId == s.carrierId then
		if killerSide ~= s.carrierSide then
			s.steal = { id = killerId, kind = "steal", t = t }
			s.stealSide = killerSide
		end
		clearCarry(s)
		return
	end
	if s.carrierId and killerSide == s.carrierSide and killerId ~= s.carrierId and distToCarrier and distToCarrier <= cfg.Radius then
		local h = s.helpers[killerId]
		if not h then
			s.helpers[killerId] = { id = killerId, kind = "clear", t = t }
		elseif h.kind ~= "steal" then
			h.kind, h.t = "clear", t -- the latest play near the carrier counts for the window
		end
	end
end

-- `id` (on `side`) blocked a swing at `t`, `distToCarrier` from the carrier.
function RelayRules.block(cfg: any, s: State, id: string, side: string, distToCarrier: number?, t: number)
	if s.carrierId and side == s.carrierSide and id ~= s.carrierId and distToCarrier and distToCarrier <= cfg.Radius then
		local h = s.helpers[id]
		if not h then
			s.helpers[id] = { id = id, kind = "shield", t = t }
		elseif h.kind ~= "steal" then
			h.kind, h.t = "shield", t
		end
	end
end

-- The carrier lost the bomb without being knocked out (dropped, rescued): the carry's helpers are
-- gone, but a steal waiting for its pickup stays.
function RelayRules.drop(s: State)
	clearCarry(s)
end

-- The bomb exploded or was reset (no carrier; any pending steal is cancelled).
function RelayRules.reset(s: State)
	clearCarry(s)
	s.steal, s.stealSide = nil, nil
end

-- The carrier scored at `t`: the helpers credited, sorted by id. Resets the state.
function RelayRules.goal(cfg: any, s: State, scorerId: string, t: number): { Helper }
	local out: { Helper } = {}
	if scorerId == s.carrierId then
		for id, h in s.helpers do
			if id ~= scorerId and (h.kind == "steal" or t - h.t <= cfg.Window) then
				table.insert(out, h)
			end
		end
	end
	table.sort(out, function(a, b)
		return a.id < b.id
	end)
	RelayRules.reset(s)
	return out
end

return RelayRules
