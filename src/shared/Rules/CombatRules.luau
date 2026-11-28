--!strict
-- Pure combat math. Vectors are anything with numeric X/Y/Z fields
-- (Roblox Vector3 at runtime, plain tables in Lune tests).

export type Vec = { X: number, Y: number, Z: number }

local CombatRules = {}

-- Is `targetPos` inside the attacker's horizontal swing cone?
function CombatRules.inSwingCone(attackerPos: Vec, attackerLook: Vec, targetPos: Vec, range: number, halfAngle: number): boolean
	local dx = targetPos.X - attackerPos.X
	local dz = targetPos.Z - attackerPos.Z
	local dy = targetPos.Y - attackerPos.Y
	if math.abs(dy) > range then
		return false
	end
	local dist = math.sqrt(dx * dx + dz * dz)
	if dist > range then
		return false
	end
	if dist < 1.5 then
		return true -- point-blank: always a hit regardless of facing
	end
	local lx, lz = attackerLook.X, attackerLook.Z
	local llen = math.sqrt(lx * lx + lz * lz)
	if llen < 1e-6 then
		return false
	end
	local cosAngle = (dx * lx + dz * lz) / (dist * llen)
	return cosAngle >= math.cos(halfAngle)
end

export type SwingTarget = { parrying: boolean, distance: number }

-- Decide what one swing does to the targets inside its cone. A swing is all-or-nothing:
-- if anyone it would hit is parrying, the nearest parrier blocks it and nobody is hit
-- (otherwise a parried attacker could still fumble the carrier standing next to the parrier,
-- and two parriers would stun/bounce the attacker twice).
-- Returns ("parried", index of the parrier) or ("hit", nil).
function CombatRules.resolveSwing(targets: { SwingTarget }): ("parried" | "hit", number?)
	local best: number? = nil
	for i, t in targets do
		if t.parrying and (best == nil or t.distance < targets[best].distance) then
			best = i
		end
	end
	if best then
		return "parried", best
	end
	return "hit", nil
end

-- How far back in time to check a target's position for a hit claimed by an attacker with `ping` (round trip, seconds).
function CombatRules.rewindTime(ping: number, interpolationDelay: number, maxRewind: number): number
	return math.clamp(ping / 2 + interpolationDelay, 0, maxRewind)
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
