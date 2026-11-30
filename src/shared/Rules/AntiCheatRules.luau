--!strict
-- Pure movement plausibility checks. Vectors are anything with numeric X/Y/Z fields.

export type Vec = { X: number, Y: number, Z: number }

local AntiCheatRules = {}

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
