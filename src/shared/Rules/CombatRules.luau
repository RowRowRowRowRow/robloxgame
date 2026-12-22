--!strict
-- Pure combat math. Vectors are anything with numeric X/Y/Z fields
-- (Roblox Vector3 at runtime, plain tables in Lune tests).

export type Vec = { X: number, Y: number, Z: number }

local CombatRules = {}

-- Is `targetPos` inside the attacker's swing cone? No point-blank exception: standing close must
-- not guarantee a hit, so a target beside or behind the attacker is missed. Horizontally: within
-- `range` and `halfAngle` of the look. Vertically: within `range` up or down and, when `pitch` (the
-- aim's angle above the horizontal, radians) is given, some part of the target's body (its root
-- +- `bodyHalf` studs) within `vHalfAngle` of it: look down at someone below you to hit them, up at
-- someone above. Aiming at a close target's head or feet counts.
function CombatRules.inSwingCone(
	attackerPos: Vec,
	attackerLook: Vec,
	targetPos: Vec,
	range: number,
	halfAngle: number,
	pitch: number?,
	vHalfAngle: number?,
	bodyHalf: number?
): boolean
	local dx = targetPos.X - attackerPos.X
	local dz = targetPos.Z - attackerPos.Z
	local dy = targetPos.Y - attackerPos.Y
	local dist = math.sqrt(dx * dx + dz * dz)
	if dist > range or dist < 1e-6 then
		return false -- out of reach, or exactly on top of the attacker (no direction to test)
	end
	-- Reach is 3D: only the part of the body (root +- bodyHalf) within `range` of the attacker
	-- counts, so a target above or below can't be hit from farther away.
	local half = bodyHalf or 0
	local reachY = math.sqrt(range * range - dist * dist) -- the reachable height at this distance
	local lowY, highY = math.max(dy - half, -reachY), math.min(dy + half, reachY)
	if lowY > highY then
		return false
	end
	local lx, lz = attackerLook.X, attackerLook.Z
	local llen = math.sqrt(lx * lx + lz * lz)
	if llen < 1e-6 then
		return false
	end
	local cosAngle = (dx * lx + dz * lz) / (dist * llen)
	if cosAngle < math.cos(halfAngle) then
		return false
	end
	if pitch and vHalfAngle then
		local low, high = math.atan2(lowY, dist), math.atan2(highY, dist) -- the reachable part only
		return pitch >= low - vHalfAngle and pitch <= high + vHalfAngle
	end
	return true
end

-- The pitch (radians above the horizontal) of an aim vector.
function CombatRules.pitchOf(dir: Vec): number
	local h = math.sqrt(dir.X * dir.X + dir.Z * dir.Z)
	return math.atan2(dir.Y, h)
end

-- A strike that moves the attacker (Bomb Bash's lunge from `from` to `to`): is `targetPos` in the
-- cone checked from the start, middle or end of the lunge? Checking only the end would miss a
-- defender standing right in front at the press (behind the end point). Returns the origin it was
-- found from (the nearest one), or nil.
function CombatRules.lungeConeOrigin(
	from: Vec,
	to: Vec,
	look: Vec,
	targetPos: Vec,
	range: number,
	halfAngle: number,
	pitch: number?,
	vHalfAngle: number?,
	bodyHalf: number?
): Vec?
	local mid = { X = (from.X + to.X) / 2, Y = (from.Y + to.Y) / 2, Z = (from.Z + to.Z) / 2 }
	local best: Vec? = nil
	local bestDist = math.huge
	for _, origin in { from, mid, to } do
		if CombatRules.inSwingCone(origin, look, targetPos, range, halfAngle, pitch, vHalfAngle, bodyHalf) then
			local dx, dz = targetPos.X - origin.X, targetPos.Z - origin.Z
			local d = dx * dx + dz * dz
			if d < bestDist then
				best, bestDist = origin, d
			end
		end
	end
	return best
end

-- A slam hits all round where it lands: within `radius` horizontally and `height` vertically.
-- The slam's radius from the attacker's horizontal speed at the press: bigger the faster you come in.
export type SlamRadiusConfig = { SlamRadius: number, SlamRadiusPerSpeed: number, SlamRadiusMinSpeed: number, SlamMaxRadius: number }

function CombatRules.slamRadius(speed: number, cfg: SlamRadiusConfig): number
	local extra = math.max(0, speed - cfg.SlamRadiusMinSpeed) * cfg.SlamRadiusPerSpeed
	return math.min(cfg.SlamRadius + extra, cfg.SlamMaxRadius)
end

function CombatRules.inSlamRadius(center: Vec, target: Vec, radius: number, height: number): boolean
	local dx, dz = target.X - center.X, target.Z - center.Z
	return math.abs(target.Y - center.Y) <= height and dx * dx + dz * dz <= radius * radius
end

-- invulnerable: dashing, spawn-protected or dead at resolve time (the swing passes through them).
export type SwingTarget = { parrying: boolean, distance: number, invulnerable: boolean? }
export type SwingOutcome = "parried" | "eliminated" | "whiff"

-- Decide what one resolved swing does to the targets inside its cone. A swing is all-or-nothing:
-- if any vulnerable target is parrying, the nearest parrier blocks it and nobody is eliminated
-- (otherwise a parried attacker could still take out the carrier standing next to the parrier,
-- and two parriers would stun/bounce the attacker twice). With only invulnerable targets (or
-- none) it's a whiff, so dashing through a swing earns the attacker its recovery.
-- Returns (outcome, index of the parrier or nil, indices of eliminated targets).
function CombatRules.resolveSwing(targets: { SwingTarget }): (SwingOutcome, number?, { number })
	local best: number? = nil
	local hit: { number } = {}
	for i, t in targets do
		if t.invulnerable then
			continue
		end
		table.insert(hit, i)
		if t.parrying and (best == nil or t.distance < targets[best].distance) then
			best = i
		end
	end
	if best then
		return "parried", best, {}
	end
	if #hit == 0 then
		return "whiff", nil, hit
	end
	return "eliminated", nil, hit
end

-- shielded: the bomb carrier's shield is up (a lethal hit reaches it, but doesn't knock it out).
export type SimTarget = { id: string, parrying: boolean, distance: number, invulnerable: boolean?, shielded: boolean? }
-- lethal = false: a non-lethal strike (the carrier's Bomb Bash). It is parried and whiffs like a
-- swing, but the targets it reaches are only "hit" (knocked back and stunned), never eliminated.
export type SimSwing = { attacker: string, targets: { SimTarget }, lethal: boolean? }
-- outcome "hit" is a non-lethal strike that reached someone: `hit` holds them, `eliminated` is empty.
export type SimOutcome = { outcome: SwingOutcome | "hit", parrier: string?, eliminated: { string }, hit: { string } }

-- Resolve every swing that lands in the same frame against one snapshot (taken before any of
-- them is applied), so roster order gives no advantage: two attackers in each other's cones both
-- go down, and an attacker eliminated this frame still lands its own swing.
-- Returns each swing's outcome (same order) and the de-duplicated list of eliminated ids.
function CombatRules.resolveSimultaneous(swings: { SimSwing }): ({ SimOutcome }, { string })
	local outcomes: { SimOutcome } = {}
	local eliminated: { string } = {}
	local seen: { [string]: boolean } = {}
	for _, swing in swings do
		local outcome, parrierIndex, hit = CombatRules.resolveSwing(swing.targets)
		local lethal = swing.lethal ~= false
		local ids: { string } = {}
		for _, i in hit do
			local id = swing.targets[i].id
			table.insert(ids, id)
			if lethal and not swing.targets[i].shielded and not seen[id] then
				seen[id] = true
				table.insert(eliminated, id)
			end
		end
		local parrier = if parrierIndex then swing.targets[parrierIndex].id else nil
		if lethal then
			-- A shielded target (the bomb carrier) is hit but not knocked out; the caller breaks the shield.
			local out: { string } = {}
			for _, i in hit do
				if not swing.targets[i].shielded then
					table.insert(out, swing.targets[i].id)
				end
			end
			table.insert(outcomes, { outcome = outcome, parrier = parrier, eliminated = out, hit = ids })
		else
			local kind = if outcome == "eliminated" then "hit" else outcome
			table.insert(outcomes, { outcome = kind, parrier = parrier, eliminated = {}, hit = ids })
		end
	end
	return outcomes, eliminated
end

-- A parry window that ended without blocking anything (pending is cleared by a successful block).
function CombatRules.parryMissed(pending: boolean, parryUntil: number, now: number): boolean
	return pending and now > parryUntil
end

-- The cost of a parry window that closed without blocking: no actions until `lockoutEnd`, slowed
-- until `slowEnd` (both counted from the window end, so the slow also covers the lockout).
function CombatRules.parryMissPenalty(parryUntil: number, lockout: number, slow: number): (number, number)
	return parryUntil + lockout, parryUntil + slow
end

-- A swing started now carries momentum (and lunges): mid-skid, or within `grace` seconds of a skid
-- ending (`skidEndedAt`) or a dash ending (`dashUntil`, its end time; swings are refused during it).
function CombatRules.hasMomentum(skidding: boolean, now: number, skidEndedAt: number, dashUntil: number, grace: number): boolean
	if skidding then
		return true
	end
	if skidEndedAt > 0 and now >= skidEndedAt and now - skidEndedAt <= grace then
		return true
	end
	return dashUntil > 0 and now >= dashUntil and now - dashUntil <= grace
end

-- When a dash is over: swings can't start before it, even once its invulnerability has ended.
function CombatRules.dashEnd(now: number, invulnerability: number, duration: number): number
	return now + math.max(invulnerability, duration)
end

export type PenaltyConfig = {
	WindupSpeedMultiplier: number,
	RecoverySpeedMultiplier: number,
	ParryMissSpeedMultiplier: number,
}

-- Movement multiplier from committed-action penalties. They don't stack: the lowest single
-- multiplier applies (1 when none do). The caller multiplies it into the base (walk/carrier) speed.
function CombatRules.speedPenalty(windingUp: boolean, recovering: boolean, parrySlowed: boolean, cfg: PenaltyConfig): number
	local m = 1
	if windingUp then
		m = math.min(m, cfg.WindupSpeedMultiplier)
	end
	if recovering then
		m = math.min(m, cfg.RecoverySpeedMultiplier)
	end
	if parrySlowed then
		m = math.min(m, cfg.ParryMissSpeedMultiplier)
	end
	return m
end

-- The carrier's walk multiplier: its `boost` times the committed-action `penalty`, capped at
-- `brokenCap` while it is staggered by its shield breaking (the slows don't stack: the lowest wins).
function CombatRules.carrierSpeed(boost: number, penalty: number, staggered: boolean, brokenCap: number): number
	local m = boost * penalty
	return if staggered then math.min(m, brokenCap) else m
end

-- Does a bash at `bashedAt` earn its basher an assist on this K.O.? Only for a different player on the
-- killer's side (never in FFA, where everyone is their own side), within `window` seconds.
function CombatRules.bashAssist(basherId: string, basherSide: string, killerId: string, killerSide: string, bashedAt: number, now: number, window: number): boolean
	return basherId ~= killerId and basherSide == killerSide and now - bashedAt <= window
end

-- Extra parry window granted to compensate the defender's latency.
function CombatRules.parryAllowance(ping: number, maxAllowance: number): number
	return math.clamp(ping / 2, 0, maxAllowance)
end

-- Knockback velocity pushing `target` away from `source`, horizontal plus a vertical pop.
function CombatRules.knockbackVector(source: Vec, target: Vec, horizontal: number, up: number): (number, number, number)
	local dx = target.X - source.X
	local dz = target.Z - source.Z
	local len = math.sqrt(dx * dx + dz * dz)
	if len < 1e-3 then
		dx, dz, len = 1, 0, 1
	end
	return dx / len * horizontal, up, dz / len * horizontal
end

-- The velocity a body is flung with when it's knocked out (cosmetic ragdoll). A hammer hit throws
-- it away from the attacker; an explosion throws it up and out. With no usable direction (no
-- source, or the body at the source, as for the carrier the bomb goes off on) the horizontal part
-- goes along `angle` (radians in the XZ plane; the caller passes a random one), default +X.
-- cfg: Config.Ragdoll.
function CombatRules.deathFling(
	victim: Vec,
	source: Vec?,
	cause: string,
	cfg: { HitFling: number, HitLift: number, ExplosionFling: number, ExplosionLift: number },
	angle: number?
): (number, number, number)
	local horizontal = if cause == "explosion" then cfg.ExplosionFling else cfg.HitFling
	local up = if cause == "explosion" then cfg.ExplosionLift else cfg.HitLift
	local dx = if source then victim.X - source.X else 0
	local dz = if source then victim.Z - source.Z else 0
	if dx * dx + dz * dz < 1e-6 then
		local a = angle or 0
		return math.cos(a) * horizontal, up, math.sin(a) * horizontal
	end
	return CombatRules.knockbackVector(source :: Vec, victim, horizontal, up)
end

----------------------------------------------------------------------------
-- Cooldowns: per-key ready times.

local Cooldowns = {}
Cooldowns.__index = Cooldowns

export type Cooldowns = typeof(setmetatable({} :: { readyAt: { [string]: number } }, Cooldowns))

function Cooldowns.new(): Cooldowns
	return setmetatable({ readyAt = {} }, Cooldowns)
end

function Cooldowns.ready(self: Cooldowns, key: string, now: number): boolean
	return now >= (self.readyAt[key] or 0)
end

-- Starts the cooldown if ready; returns whether the action is allowed.
function Cooldowns.use(self: Cooldowns, key: string, now: number, duration: number): boolean
	if not self:ready(key, now) then
		return false
	end
	self.readyAt[key] = now + duration
	return true
end

-- An ability with charges: each use spends one, and they come back one at a time, one per `duration`.
-- The ready time alone says how many are left (chargesLeft): give it a key of its own.
function Cooldowns.useCharge(self: Cooldowns, key: string, now: number, duration: number, max: number): boolean
	if not self:ready(key, now) then
		return false
	end
	self.readyAt[key] = math.max(self.readyAt[key] or 0, now - (max - 1) * duration) + duration
	return true
end

-- Charges left at `now` for a ready time set by useCharge, and the seconds until the next one is back
-- (0 when full).
function CombatRules.chargesLeft(readyAt: number, now: number, duration: number, max: number): (number, number)
	local left = math.clamp(math.floor((now - readyAt) / duration) + 1, 0, max)
	return left, if left >= max then 0 else readyAt + left * duration - now
end

-- Not ready before `untilT`, whatever it was (a thrown hammer can't be swung). Never shortens.
function Cooldowns.hold(self: Cooldowns, key: string, untilT: number)
	self.readyAt[key] = math.max(self.readyAt[key] or 0, untilT)
end

-- A wait until `from` ends at `untilT` instead (a throw that hit). Any other wait stands: one that was
-- reset or started again meanwhile.
function Cooldowns.release(self: Cooldowns, key: string, from: number, untilT: number)
	if self.readyAt[key] == from then
		self.readyAt[key] = math.min(from, untilT)
	end
end

function Cooldowns.reset(self: Cooldowns, key: string)
	self.readyAt[key] = 0
end

function Cooldowns.remaining(self: Cooldowns, key: string, now: number): number
	return math.max(0, (self.readyAt[key] or 0) - now)
end

CombatRules.Cooldowns = Cooldowns

----------------------------------------------------------------------------
-- RateLimiter: token bucket per key, refills `perSecond` tokens each second.

local RateLimiter = {}
RateLimiter.__index = RateLimiter

export type RateLimiter = typeof(setmetatable(
	{} :: { buckets: { [string]: { tokens: number, last: number } } },
	RateLimiter
))

function RateLimiter.new(): RateLimiter
	return setmetatable({ buckets = {} }, RateLimiter)
end

function RateLimiter.allow(self: RateLimiter, key: string, perSecond: number, now: number): boolean
	local b = self.buckets[key]
	if not b then
		b = { tokens = perSecond, last = now }
		self.buckets[key] = b
	end
	b.tokens = math.min(perSecond, b.tokens + (now - b.last) * perSecond)
	b.last = now
	if b.tokens >= 1 then
		b.tokens -= 1
		return true
	end
	return false
end

CombatRules.RateLimiter = RateLimiter

return CombatRules
