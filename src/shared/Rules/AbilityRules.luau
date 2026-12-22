--!strict
-- Pure maths for the dash-slot abilities that leave something in the world or act at range
-- (server/Abilities, shared/AbilityMotion). Vectors are anything with numeric X/Y/Z fields.

export type Vec = { X: number, Y: number, Z: number }
export type Flat = { X: number, Z: number }
export type Sample = { t: number, pos: any }

local AbilityRules = {}

local function length(x: number, z: number): number
	return math.sqrt(x * x + z * z)
end

-- The detail page --------------------------------------------------------------------------------

export type Fact = { label: string, value: string }

local function number(n: number): string
	return (string.format("%.2f", n):gsub("%.?0+$", ""))
end

local function seconds(n: number): string
	return number(n) .. " s"
end

local function studs(n: number): string
	return number(n) .. " studs"
end

local function windup(n: number): string
	return if n == 0 then "NONE" else seconds(n)
end

-- The two facts that set each ability apart: a = its Config.Abilities entry, c = Config.Combat.
local SPECIAL: { [string]: (a: any, c: any) -> (string, string, string, string) } = {
	dash = function(_, c)
		return "DODGE", seconds(c.DashInvulnerability), "BURST", seconds(c.DashDuration)
	end,
	blink = function(a)
		return "RANGE", studs(a.Distance), "WIND-UP", windup(a.Windup)
	end,
	grapple = function(a)
		return "RANGE", studs(a.Range), "ON A MISS", seconds(a.MissCooldown)
	end,
	shockwave = function(a)
		return "RADIUS", studs(a.Radius), "WIND-UP", windup(a.Windup)
	end,
	rewind = function(a)
		return "GOES BACK", seconds(a.Age), "WIND-UP", windup(a.Windup)
	end,
	barricade = function(a)
		return "LASTS", seconds(a.Duration), "BREAKS IN", number(a.Hits) .. (if a.Hits == 1 then " HIT" else " HITS")
	end,
	pad = function(a)
		return "LASTS", seconds(a.Duration), "AREA", studs(a.Radius)
	end,
	tether = function(a)
		return "RANGE", studs(a.Range), "HOLDS", seconds(a.Duration)
	end,
	slick = function(a)
		return "SPILLS FOR", seconds(a.TrailTime), "LASTS", seconds(a.Duration)
	end,
	throw = function(a)
		return "RANGE", studs(a.Range), "ON A HIT", seconds(a.HitCooldown)
	end,
	mine = function(a)
		return "CHARGES", number(a.Charges), "ROOTS FOR", seconds(a.Root)
	end,
}

-- Four facts about ability `id`, read from the tunables so the page never drifts from the game.
-- combat = Config.Combat, abilities = Config.Abilities (Dash's numbers are in combat). {}: unknown.
function AbilityRules.facts(combat: any, abilities: any, id: string): { Fact }
	local special = SPECIAL[id]
	local spec = abilities[id]
	if not special or (id ~= "dash" and not spec) then
		return {}
	end
	local label2, value2, label3, value3 = special(spec, combat)
	-- As Combat.onKO: the dash switch, unless the ability opts out.
	local reset = combat.DashResetOnKO and not (spec and spec.ResetOnKO == false)
	return {
		{ label = "COOLDOWN", value = seconds(if id == "dash" then combat.DashCooldown else spec.Cooldown) },
		{ label = label2, value = value2 },
		{ label = label3, value = value3 },
		{ label = "K.O. RESET", value = if reset then "YES" else "NO" },
	}
end

-- Rewind ------------------------------------------------------------------------------------------

-- Remember where someone was, at most every `every` seconds, for the last `keep` seconds. One older
-- sample stays, so there is always one at or before `keep` seconds ago.
function AbilityRules.record(trail: { Sample }, t: number, pos: any, every: number, keep: number)
	local last = trail[#trail]
	if last and t - last.t < every then
		return
	end
	table.insert(trail, { t = t, pos = pos })
	while #trail > 1 and t - trail[2].t >= keep do
		table.remove(trail, 1)
	end
end

-- Where a rewind lands: the newest sample at least `age` seconds old, or the oldest one when they
-- haven't been around that long. Samples `blocked` (something now stands there) are skipped for later
-- ones. nil: nothing at least `minAge` old to go back to.
function AbilityRules.rewindTo(trail: { Sample }, now: number, age: number, minAge: number, blocked: ((any) -> boolean)?): any?
	local first = 1
	for i, s in trail do
		if now - s.t >= age then
			first = i
		end
	end
	for i = first, #trail do
		local s = trail[i]
		if now - s.t < minAge then
			return nil
		end
		if not (blocked and blocked(s.pos)) then
			return s.pos
		end
	end
	return nil
end

-- Shapes ------------------------------------------------------------------------------------------

-- Is `p` over a wall centred on `c`, `width` across and `depth` thick, facing `facing` (a horizontal
-- unit vector), grown by `pad` all round? Also returns which side of it `p` is on (1: in front).
function AbilityRules.inWall(p: Vec, c: Vec, facing: Flat, width: number, depth: number, pad: number): (boolean, number)
	local dx, dz = p.X - c.X, p.Z - c.Z
	local ahead = dx * facing.X + dz * facing.Z
	local across = dx * -facing.Z + dz * facing.X
	return math.abs(ahead) <= depth / 2 + pad and math.abs(across) <= width / 2 + pad, if ahead >= 0 then 1 else -1
end

-- Feet at `feetY` standing on something flat and round (a pad, a slick, a mine)?
function AbilityRules.onDisc(p: Vec, feetY: number, c: Vec, radius: number, height: number): boolean
	return length(p.X - c.X, p.Z - c.Z) <= radius and math.abs(feetY - c.Y) <= height
end

-- Does something flying from `a` to `b` pass within `radius` of a body at `p` that reaches `half`
-- studs above and below it? Returns how far along (0..1) it is closest, or nil.
function AbilityRules.sweep(a: Vec, b: Vec, p: Vec, radius: number, half: number): number?
	local dx, dy, dz = b.X - a.X, b.Y - a.Y, b.Z - a.Z
	local len2 = dx * dx + dy * dy + dz * dz
	local f = if len2 > 0 then math.clamp(((p.X - a.X) * dx + (p.Y - a.Y) * dy + (p.Z - a.Z) * dz) / len2, 0, 1) else 0
	local ox, oz = a.X + dx * f - p.X, a.Z + dz * f - p.Z
	local oy = math.max(0, math.abs(a.Y + dy * f - p.Y) - half)
	return if ox * ox + oy * oy + oz * oz <= radius * radius then f else nil
end

-- Angle in radians between an aim and the way to a target (both 3D, any length).
function AbilityRules.angleTo(aim: Vec, to: Vec): number
	local la = math.sqrt(aim.X * aim.X + aim.Y * aim.Y + aim.Z * aim.Z)
	local lt = math.sqrt(to.X * to.X + to.Y * to.Y + to.Z * to.Z)
	if la < 1e-6 or lt < 1e-6 then
		return 0
	end
	return math.acos(math.clamp((aim.X * to.X + aim.Y * to.Y + aim.Z * to.Z) / (la * lt), -1, 1))
end

-- Forced movement ---------------------------------------------------------------------------------

-- One step on oil: the velocity only drifts toward `wish` (the stick times walking speed) by
-- `grip` studs/s per second, so you keep sliding the way you were going.
function AbilityRules.glide(vel: Flat, wish: Flat, grip: number, maxSpeed: number, dt: number): Flat
	local dx, dz = wish.X - vel.X, wish.Z - vel.Z
	local gap = length(dx, dz)
	local step = math.min(gap, grip * dt)
	local x, z = vel.X, vel.Z
	if gap > 0 then
		x, z = x + dx / gap * step, z + dz / gap * step
	end
	local speed = length(x, z)
	if speed > maxSpeed then
		x, z = x / speed * maxSpeed, z / speed * maxSpeed
	end
	return { X = x, Z = z }
end

-- The chain: `offset` is from the holder to the held. They move as they `wish`, but outward no faster
-- than `gain` times the slack left: it eases to a stop at `chain` studs, and beyond that draws them in
-- (at most `maxPull`). Moving round the holder or toward them is always free.
function AbilityRules.leash(offset: Flat, wish: Flat, chain: number, gain: number, maxPull: number): Flat
	local dist = length(offset.X, offset.Z)
	if dist < 1e-3 then
		return wish
	end
	local ux, uz = offset.X / dist, offset.Z / dist
	local out = wish.X * ux + wish.Z * uz
	local cut = math.max(0, out - math.max(-maxPull, (chain - dist) * gain))
	return { X = wish.X - ux * cut, Z = wish.Z - uz * cut }
end

return AbilityRules
