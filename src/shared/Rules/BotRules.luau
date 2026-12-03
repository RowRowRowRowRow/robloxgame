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

return BotRules
