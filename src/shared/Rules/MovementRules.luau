--!strict
-- Pure movement maths for the Skid: no Roblox APIs, vectors as plain { X, Z } tables.
-- The owning client simulates the skid (it owns its character physics); the server only gates skid phases.

local MovementRules = {}

export type Dir = { X: number, Z: number }

export type SkidConfig = {
	MinEntrySpeed: number,
	Boost: number,
	CarrierBoost: number,
	MaxSpeed: number,
	CarrierMaxSpeed: number,
	Friction: number,
	EndSpeed: number,
	MaxDuration: number,
	CarrierMaxDuration: number,
	JumpRetention: number,
	AirTurnRate: number,
	CarrierAirTurnRate: number,
	JumpCooldown: number,
	CarrierJumpCooldown: number,
	LandWindow: number,
	LandBoost: number,
	CarrierLandBoost: number,
	MaxAirTime: number,
	AirborneHeight: number,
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
	local boost = if isCarrier then cfg.CarrierBoost else cfg.Boost
	local speed = horizSpeed + (if boostReady then boost else 0)
	return math.min(speed, maxSpeed(isCarrier, cfg)), boostReady
end

-- One frame. dir and wantDir are unit { X, Z }; wantDir may be nil (keep going straight).
-- Turning towards wantDir is limited by the turn rate and costs speed; friction then bleeds speed.
-- grip: on oil, the most sideways studs/s per second a turn may add (Config.Abilities.slick.Grip).
function MovementRules.skidStep(
	speed: number,
	dir: Dir,
	wantDir: Dir?,
	dt: number,
	isCarrier: boolean,
	cfg: SkidConfig,
	airborne: boolean?,
	grip: number?
): (number, Dir)
	local newDir = dir
	local turned = 0
	if wantDir then
		local cross = dir.X * wantDir.Z - dir.Z * wantDir.X
		local dot = dir.X * wantDir.X + dir.Z * wantDir.Z
		local angle = math.atan2(cross, dot) -- signed, -pi..pi
		local rate = if airborne
			then (if isCarrier then cfg.CarrierAirTurnRate else cfg.AirTurnRate)
			else (if isCarrier then cfg.CarrierTurnRate else cfg.TurnRate)
		if grip then
			rate = math.min(rate, grip / math.max(speed, 1))
		end
		turned = math.min(math.abs(angle), rate * dt)
		if turned > 0 then
			local a = if angle >= 0 then turned else -turned
			local c, s = math.cos(a), math.sin(a)
			newDir = { X = dir.X * c - dir.Z * s, Z = dir.X * s + dir.Z * c }
		end
	end
	local out = if airborne then speed else speed - cfg.Friction * dt
	out *= math.max(0, 1 - cfg.TurnSpeedLoss * turned / (math.pi / 2))
	out = math.clamp(out, 0, maxSpeed(isCarrier, cfg))
	return out, newDir
end

function MovementRules.skidOver(speed: number, elapsed: number, cfg: SkidConfig, isCarrier: boolean?, airborne: boolean?): boolean
	local duration = if isCarrier then cfg.CarrierMaxDuration else cfg.MaxDuration
	return not airborne and (speed < cfg.EndSpeed or elapsed >= duration)
end

function MovementRules.skidJump(speed: number, sinceStart: number, isCarrier: boolean, cfg: SkidConfig): number?
	local cooldown = if isCarrier then cfg.CarrierJumpCooldown else cfg.JumpCooldown
	if sinceStart < cooldown then
		return nil
	end
	return math.min(speed * cfg.JumpRetention, maxSpeed(isCarrier, cfg))
end

function MovementRules.skidLand(speed: number, isCarrier: boolean, cfg: SkidConfig): number
	local boost = if isCarrier then cfg.CarrierLandBoost else cfg.LandBoost
	return math.min(speed + boost, maxSpeed(isCarrier, cfg))
end

function MovementRules.inLandWindow(sinceLand: number, cfg: SkidConfig): boolean
	return sinceLand >= 0 and sinceLand <= cfg.LandWindow
end

function MovementRules.airborne(heightAboveStand: number?, cfg: SkidConfig): boolean
	return heightAboveStand == nil or heightAboveStand > cfg.AirborneHeight
end

----------------------------------------------------------------------------
-- Wall kick: jump again in the air next to a wall and you kick off it. The kick is built from your
-- speed: the faster you come in, the faster you leave (up to a cap; the carrier's is lower). You
-- keep part of your speed along the wall and are pushed away from it, so it reads as a redirect.

export type WallKickConfig = {
	BaseSpeed: number,
	SpeedScale: number,
	MaxSpeed: number,
	CarrierBaseSpeed: number,
	CarrierSpeedScale: number,
	CarrierMaxSpeed: number,
	UpSpeed: number,
	UpScale: number,
	MaxUp: number,
	CarrierUpSpeed: number,
	CarrierMaxUp: number,
	AlongKeep: number,
	MinPushFraction: number,
	MaxAwayFraction: number,
}

-- `vel`: incoming horizontal velocity; `normal`: the wall's horizontal unit normal (out of the wall).
-- Returns the outgoing horizontal velocity and the upward speed, or nil if you're moving away from
-- the wall (more than MaxAwayFraction of your speed): a jump press then does nothing.
function MovementRules.wallKick(vel: Dir, normal: Dir, isCarrier: boolean, cfg: WallKickConfig): (Dir?, number)
	local speed = math.sqrt(vel.X * vel.X + vel.Z * vel.Z)
	local into = vel.X * normal.X + vel.Z * normal.Z -- > 0: moving away from the wall
	if speed > 1 and into > cfg.MaxAwayFraction * speed then
		return nil, 0
	end
	local target = if isCarrier
		then math.min(cfg.CarrierBaseSpeed + cfg.CarrierSpeedScale * speed, cfg.CarrierMaxSpeed)
		else math.min(cfg.BaseSpeed + cfg.SpeedScale * speed, cfg.MaxSpeed)
	local up = if isCarrier
		then math.min(cfg.CarrierUpSpeed + cfg.UpScale * speed, cfg.CarrierMaxUp)
		else math.min(cfg.UpSpeed + cfg.UpScale * speed, cfg.MaxUp)
	-- Along the wall: what you had, partly kept; away from it: at least MinPushFraction of the kick.
	local ax, az = vel.X - into * normal.X, vel.Z - into * normal.Z
	local alongMag = math.sqrt(ax * ax + az * az) * cfg.AlongKeep
	local minPush = cfg.MinPushFraction * target
	local push = math.sqrt(math.max(target * target - alongMag * alongMag, minPush * minPush))
	alongMag = math.sqrt(math.max(0, target * target - push * push))
	local aLen = math.sqrt(ax * ax + az * az)
	local ux, uz = if aLen > 1e-6 then ax / aLen else 0, if aLen > 1e-6 then az / aLen else 0
	return { X = ux * alongMag + normal.X * push, Z = uz * alongMag + normal.Z * push }, up
end

-- Air momentum after a wall kick: the kick's horizontal speed is carried until the landing instead of
-- the Humanoid's air control snapping it to walking speed. Each step bleeds AirDrag studs/s per second
-- (never under `floor`, never speeding up to it) and turns `dir` toward `wantDir` (the stick) at up to
-- turnRate rad/s, but only when the stick is within AirSteerAngle of the motion: you still hold
-- forward into the wall you kicked off, and that must not brake or turn you back into it.
export type KickAirConfig = { AirDrag: number, AirSteerAngle: number }

function MovementRules.kickAirStep(
	speed: number,
	dir: Dir,
	wantDir: Dir?,
	dt: number,
	turnRate: number,
	floor: number,
	cfg: KickAirConfig
): (number, Dir)
	local newDir = dir
	if wantDir then
		local cross = dir.X * wantDir.Z - dir.Z * wantDir.X
		local dot = dir.X * wantDir.X + dir.Z * wantDir.Z
		local angle = math.atan2(cross, dot)
		local turned = math.min(math.abs(angle), turnRate * dt)
		if math.abs(angle) <= cfg.AirSteerAngle and turned > 0 then
			local a = if angle >= 0 then turned else -turned
			local c, s = math.cos(a), math.sin(a)
			newDir = { X = dir.X * c - dir.Z * s, Z = dir.X * s + dir.Z * c }
		end
	end
	local out = speed - cfg.AirDrag * dt
	if out < floor then
		out = math.min(speed, floor)
	end
	return out, newDir
end

return MovementRules
