--!strict
-- Pure movement maths for the Skid: no Roblox APIs, vectors as plain { X, Z } tables.
-- The owning client simulates the skid (it owns its character physics); the server only gates start and end.

local MovementRules = {}

export type Dir = { X: number, Z: number }

export type SkidConfig = {
	MinEntrySpeed: number,
	Boost: number,
	MaxSpeed: number,
	CarrierMaxSpeed: number,
	Friction: number,
	EndSpeed: number,
	MaxDuration: number,
	TurnRate: number,
	CarrierTurnRate: number,
	TurnSpeedLoss: number,
}

local function maxSpeed(isCarrier: boolean, cfg: SkidConfig): number
	return if isCarrier then cfg.CarrierMaxSpeed else cfg.MaxSpeed
end

-- nil if the skid can't start (too slow). Otherwise the entry speed, and whether the boost was used.
function MovementRules.skidEntry(horizSpeed: number, boostReady: boolean, isCarrier: boolean, cfg: SkidConfig): (number?, boolean)
	if horizSpeed < cfg.MinEntrySpeed then
		return nil, false
	end
	local speed = horizSpeed + (if boostReady then cfg.Boost else 0)
	return math.min(speed, maxSpeed(isCarrier, cfg)), boostReady
end

-- One frame. dir and wantDir are unit { X, Z }; wantDir may be nil (keep going straight).
-- Turning towards wantDir is limited by the turn rate and costs speed; friction then bleeds speed.
function MovementRules.skidStep(
	speed: number,
	dir: Dir,
	wantDir: Dir?,
	dt: number,
	isCarrier: boolean,
	cfg: SkidConfig
): (number, Dir)
	local newDir = dir
	local turned = 0
	if wantDir then
		local cross = dir.X * wantDir.Z - dir.Z * wantDir.X
		local dot = dir.X * wantDir.X + dir.Z * wantDir.Z
		local angle = math.atan2(cross, dot) -- signed, -pi..pi
		local rate = if isCarrier then cfg.CarrierTurnRate else cfg.TurnRate
		turned = math.min(math.abs(angle), rate * dt)
		if turned > 0 then
			local a = if angle >= 0 then turned else -turned
			local c, s = math.cos(a), math.sin(a)
			newDir = { X = dir.X * c - dir.Z * s, Z = dir.X * s + dir.Z * c }
		end
	end
	local out = speed - cfg.Friction * dt
	out *= math.max(0, 1 - cfg.TurnSpeedLoss * turned / (math.pi / 2))
	out = math.clamp(out, 0, maxSpeed(isCarrier, cfg))
	return out, newDir
end

function MovementRules.skidOver(speed: number, elapsed: number, cfg: SkidConfig): boolean
	return speed < cfg.EndSpeed or elapsed >= cfg.MaxDuration
end

return MovementRules
