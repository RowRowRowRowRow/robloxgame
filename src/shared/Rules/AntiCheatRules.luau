--!strict
-- Pure movement plausibility checks. Vectors are anything with numeric X/Y/Z fields.

export type Vec = { X: number, Y: number, Z: number }

export type Impulse = { startedAt: number, endsAt: number, speed: number }

local AntiCheatRules = {}

-- Each new velocity replaces the previous one. Only its overlap with the
-- sample interval can add distance above the ordinary speed cap.
function AntiCheatRules.impulseAllowance(impulses: { Impulse }, from: number, to: number, cap: number): number
	local extra = 0
	for i, impulse in impulses do
		local nextImpulse = impulses[i + 1]
		local endsAt = if nextImpulse then math.min(impulse.endsAt, nextImpulse.startedAt) else impulse.endsAt
		local overlap = math.max(0, math.min(to, endsAt) - math.max(from, impulse.startedAt))
		extra += overlap * math.max(0, impulse.speed - cap)
	end
	return extra
end

function AntiCheatRules.pruneImpulses(impulses: { Impulse }, before: number)
	while #impulses > 0 and impulses[1].endsAt <= before do
		table.remove(impulses, 1)
	end
end

-- Did a move from `prev` to `cur` cover more horizontal ground than `maxSpeed` allows in `elapsed`
-- seconds, plus `tolerance` studs? `elapsed` is capped at `maxGap` so a combatant that stood still
-- (or whose updates stalled) can't bank time for one big jump, while replication bursts after a
-- short stall still pass.
function AntiCheatRules.tooFar(prev: Vec, cur: Vec, elapsed: number, maxSpeed: number, maxGap: number, tolerance: number): boolean
	local dx, dz = cur.X - prev.X, cur.Z - prev.Z
	local allowed = maxSpeed * math.clamp(elapsed, 0, maxGap) + tolerance
	return dx * dx + dz * dz > allowed * allowed
end

return AntiCheatRules
