--!strict
-- Pure bot navigation and target choice.

type Point = { X: number, Y: number, Z: number }

local BotRules = {}

-- The playable plus is the union of two perpendicular rectangles. If both
-- endpoints share an arm the entire segment fits by convexity. Otherwise,
-- check whether it enters the second arm before leaving the first.
function BotRules.plusWaypoint(centre: Point, halfWidth: number, halfLength: number, start: Point, target: Point): Point
	local sx, sz = start.X - centre.X, start.Z - centre.Z
	local tx, tz = target.X - centre.X, target.Z - centre.Z
	local startX = math.abs(sx) <= halfLength and math.abs(sz) <= halfWidth
	local startZ = math.abs(sz) <= halfLength and math.abs(sx) <= halfWidth
	local targetX = math.abs(tx) <= halfLength and math.abs(tz) <= halfWidth
	local targetZ = math.abs(tz) <= halfLength and math.abs(tx) <= halfWidth
	if (startX and targetX) or (startZ and targetZ) then
		return target
	end
	if startZ and targetX then
		sx, sz = sz, sx
		tx, tz = tz, tx
	elseif not (startX and targetZ) then
		return centre
	end

	local edgeZ = if tz > 0 then halfWidth else -halfWidth
	local exit = (edgeZ - sz) / (tz - sz)
	local exitX = sx + (tx - sx) * exit
	return if math.abs(exitX) <= halfWidth then target else centre
end

function BotRules.attackTarget<T>(carrier: T?, carrierDistance: number, nearest: T?, nearestDistance: number, range: number): T?
	if carrier and carrierDistance <= range then
		return carrier
	end
	return if nearestDistance <= range then nearest else nil
end

function BotRules.shouldSkid(
	isCarrier: boolean,
	cooldownReady: boolean,
	speed: number,
	distance: number,
	alignment: number,
	roll: number,
	minSpeed: number,
	cfg: { SkidMinDistance: number, SkidMaxTurn: number, SkidChance: number }
): boolean
	return not isCarrier
		and cooldownReady
		and speed >= minSpeed
		and distance > cfg.SkidMinDistance
		and alignment >= math.cos(cfg.SkidMaxTurn)
		and roll < cfg.SkidChance
end

-- The next of `names` after `cursor` (going round) that isn't in `taken` (lower case), and its place in the list. With
-- every name taken, just the next one.
function BotRules.pickName(names: { string }, cursor: number, taken: { [string]: boolean }): (string, number)
	for step = 1, #names do
		local i = (cursor + step - 1) % #names + 1
		if not taken[string.lower(names[i])] then
			return names[i], i
		end
	end
	local i = cursor % #names + 1
	return names[i], i
end

-- The level on a bot's name tag: within `range`, mostly near its low end. roll: 0 to 1.
function BotRules.level(range: { number }, roll: number): number
	return math.floor(range[1] + (range[2] - range[1]) * roll * roll + 0.5)
end

-- Human-like bots: a { skill 0, skill 1 } pair interpolated by a bot's skill (0..1).
function BotRules.bySkill(pair: { number }, skill: number): number
	local k = math.clamp(skill, 0, 1)
	return pair[1] + (pair[2] - pair[1]) * k
end

-- A chance given for a skill-1 bot, scaled down to `lowFactor` of it at skill 0.
function BotRules.scaledChance(chance: number, skill: number, lowFactor: number): number
	local k = math.clamp(skill, 0, 1)
	return chance * (lowFactor + (1 - lowFactor) * k)
end

-- Reaction delay for a bot of `skill`, given a standard-normal draw `z`: the mean slides from
-- ReactionSlow (skill 0) to ReactionFast (skill 1), spread by ReactionSpread, clamped.
function BotRules.reactionDelay(
	skill: number,
	z: number,
	cfg: { ReactionSlow: number, ReactionFast: number, ReactionSpread: number, ReactionMin: number, ReactionMax: number }
): number
	local mean = BotRules.bySkill({ cfg.ReactionSlow, cfg.ReactionFast }, skill)
	return math.clamp(mean + z * cfg.ReactionSpread, cfg.ReactionMin, cfg.ReactionMax)
end

-- Rotate a horizontal direction by `angle` radians about the vertical (aim error). Y is kept.
function BotRules.rotateFlat(dir: Point, angle: number): Point
	local c, s = math.cos(angle), math.sin(angle)
	return { X = dir.X * c - dir.Z * s, Y = dir.Y, Z = dir.X * s + dir.Z * c }
end

-- Human-like steering (2026-12-12): turn the flat unit heading `heading` toward the flat direction
-- `desired` by at most `maxTurn` radians, the way a player turns with a mouse or stick instead of
-- snapping. A zero heading or desired direction just takes the other one (or keeps the heading).
function BotRules.steer(heading: Point, desired: Point, maxTurn: number): Point
	local dl = math.sqrt(desired.X * desired.X + desired.Z * desired.Z)
	if dl < 1e-6 then
		return heading
	end
	local dx, dz = desired.X / dl, desired.Z / dl
	local hl = math.sqrt(heading.X * heading.X + heading.Z * heading.Z)
	if hl < 1e-6 then
		return { X = dx, Y = 0, Z = dz }
	end
	local hx, hz = heading.X / hl, heading.Z / hl
	local angle = math.atan2(hx * dz - hz * dx, hx * dx + hz * dz) -- signed, from heading to desired
	if math.abs(angle) <= maxTurn then
		return { X = dx, Y = 0, Z = dz }
	end
	return BotRules.rotateFlat({ X = hx, Y = 0, Z = hz }, math.sign(angle) * maxTurn)
end

-- Where to walk: `target`, pushed sideways (perpendicular to the path from `from`) by `side`
-- studs. Used for wandering paths and weaving. A zero-length path is returned unchanged.
function BotRules.sidestep(from: Point, target: Point, side: number): Point
	local dx, dz = target.X - from.X, target.Z - from.Z
	local len = math.sqrt(dx * dx + dz * dz)
	if len < 1e-6 or side == 0 then
		return target
	end
	return { X = target.X + (-dz / len) * side, Y = target.Y, Z = target.Z + (dx / len) * side }
end

export type Role = "defend" | "support" | "attack"

-- The jobs of a team's `bots` bots, dealt again each round (`round` rotates who gets which, so the
-- same bot doesn't guard all match). `humans` teammates count as attackers. A lone bot with no
-- human teammate attacks; from two players up one bot guards the goal, and from three one supports.
function BotRules.roles(bots: number, humans: number, round: number): { Role }
	local out: { Role } = {}
	for _ = 1, bots do
		table.insert(out, "attack")
	end
	local size = bots + humans
	if bots >= 1 and size >= 2 then
		out[round % bots + 1] = "defend"
	end
	if bots >= 2 and size >= 3 then
		out[(round + 1) % bots + 1] = "support"
	end
	return out
end

-- A guard stays home while the play is elsewhere, unless the bomb has lain free for `patience`
-- seconds: then nobody else is going for it (idle teammates), so the guard does.
function BotRules.guardLeaves(freeFor: number, patience: number): boolean
	return freeFor >= patience
end

-- The point `distance` studs from `from` toward `to` (flat; never past `to`).
function BotRules.toward(from: Point, to: Point, distance: number): Point
	local dx, dz = to.X - from.X, to.Z - from.Z
	local len = math.sqrt(dx * dx + dz * dz)
	if len <= distance or len < 1e-6 then
		return { X = to.X, Y = from.Y, Z = to.Z }
	end
	return { X = from.X + dx / len * distance, Y = from.Y, Z = from.Z + dz / len * distance }
end

return BotRules
