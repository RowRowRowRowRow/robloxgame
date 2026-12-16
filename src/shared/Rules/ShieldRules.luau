--!strict
-- Presentation only. One record per continuous BombCarrier tag, never across pickups.
local ShieldRules = {}

export type State = {
	hits: number,
	hitAt: number?,
	lostAt: number?,
	cueLeft: number?,
	cueUntil: number,
	attacker: boolean,
	heard: boolean,
}

-- nil hides the display. A tagged body with no attribute is already exposed.
function ShieldRules.read(capacity: number, tagged: boolean, attribute: any): number?
	if capacity <= 0 or not tagged then
		return nil
	end
	return if type(attribute) == "number" and attribute > 0 then attribute else 0
end

function ShieldRules.new(hits: number): State
	return { hits = hits, cueUntil = 0, attacker = false, heard = false }
end

-- A cue may lead replication. Never spend a charge from a cue alone.
function ShieldRules.cue(s: State, left: number, attacker: boolean, expires: number)
	if left >= 0 and left <= s.hits and (not s.cueLeft or left <= s.cueLeft) then
		s.cueLeft = left
		s.cueUntil = expires
		s.attacker = attacker
	end
end

-- Returns whether to start an impact and whether the local attacker should hear the break.
function ShieldRules.step(s: State, hits: number, now: number, dropWait: number): (boolean, boolean)
	-- A delayed cue from the previous carry mustn't arm a later drop.
	if now > s.cueUntil then
		s.cueLeft = nil
	end
	if hits > s.hits then
		s.hitAt, s.cueLeft, s.heard = nil, nil, false
	end
	if hits == 0 and s.hits > 0 and s.cueLeft ~= 0 then
		-- Drops clear the attribute just before removing the tag.
		s.lostAt = s.lostAt or now
		if now - s.lostAt < dropWait then
			return false, false
		end
	end
	if hits > 0 then
		s.lostAt = nil
	end
	local matched = s.cueLeft == hits
	local impact = hits < s.hits or (matched and not s.hitAt)
	if impact then
		s.hitAt = s.lostAt or now
	end
	s.hits = hits
	local sound = hits == 0 and matched and s.attacker and not s.heard
	if sound then
		s.heard = true
	end
	if s.cueLeft and s.cueLeft >= hits then
		s.cueLeft = nil
	end
	return impact, sound
end

function ShieldRules.slowLeft(hitAt: number?, now: number, duration: number): number
	return if hitAt and duration > 0 then math.clamp(1 - (now - hitAt) / duration, 0, 1) else 0
end

return ShieldRules
