--!strict
-- Pure bomb state machine: no Roblox APIs, so it runs under Lune tests.
-- Time is always passed in (seconds), never read from a clock.

export type BombState = "AtCentre" | "Carried" | "Loose" | "Respawning"

export type BombConfig = {
	FuseDuration: number,
	FuseResetsOnPickup: boolean,
	RepickupCooldown: number,
	RespawnDelay: number,
}

export type Event =
	{ kind: "PickedUp", carrier: string }
	| { kind: "Dropped", carrier: string }
	| { kind: "Exploded", carrier: string }
	| { kind: "Scored", carrier: string }
	| { kind: "Respawned" }

local BombRules = {}
BombRules.__index = BombRules

-- Is a carrier standing on a goal ring? `centre` is the ring's centre on the floor; `rootPos` the
-- carrier's root; `standHeight` how high the root sits above the floor when standing. On it: within
-- `radius` horizontally, and the root no more than `tolerance` above standing height (a jump over
-- the ring doesn't score) nor far below the floor.
function BombRules.onGoalPad(
	centre: { X: number, Y: number, Z: number },
	radius: number,
	rootPos: { X: number, Y: number, Z: number },
	standHeight: number,
	tolerance: number
): boolean
	local dx, dz = rootPos.X - centre.X, rootPos.Z - centre.Z
	if dx * dx + dz * dz > radius * radius then
		return false
	end
	local above = rootPos.Y - centre.Y
	return above <= standHeight + tolerance and above >= standHeight - 2.5
end

export type Bomb = typeof(setmetatable(
	{} :: {
		cfg: BombConfig,
		state: BombState,
		carrier: string?,
		fuseRemaining: number,
		carryStartedAt: number?,
		respawnAt: number?,
		lastLoser: string?,
		lastLoserUntil: number,
	},
	BombRules
))

function BombRules.new(cfg: BombConfig): Bomb
	local self = setmetatable({
		cfg = cfg,
		state = "AtCentre" :: BombState,
		carrier = nil :: string?,
		fuseRemaining = cfg.FuseDuration,
		carryStartedAt = nil :: number?,
		respawnAt = nil :: number?,
		lastLoser = nil :: string?,
		lastLoserUntil = 0,
	}, BombRules)
	return self
end

-- Fuse left at time `now`, counting down while carried.
function BombRules.fuseAt(self: Bomb, now: number): number
	if self.state == "Carried" and self.carryStartedAt then
		return math.max(0, self.fuseRemaining - (now - self.carryStartedAt))
	end
	return self.fuseRemaining
end

-- Server time at which the fuse hits zero, if currently carried.
function BombRules.fuseEndsAt(self: Bomb, now: number): number?
	if self.state == "Carried" then
		return now + self:fuseAt(now)
	end
	return nil
end

function BombRules.canPickUp(self: Bomb, id: string, now: number): boolean
	if self.state ~= "AtCentre" and self.state ~= "Loose" then
		return false
	end
	if self.lastLoser == id and now < self.lastLoserUntil then
		return false
	end
	return true
end

function BombRules.pickUp(self: Bomb, id: string, now: number): Event?
	if not self:canPickUp(id, now) then
		return nil
	end
	if self.cfg.FuseResetsOnPickup then
		self.fuseRemaining = self.cfg.FuseDuration
	end
	self.state = "Carried"
	self.carrier = id
	self.carryStartedAt = now
	return { kind = "PickedUp", carrier = id }
end

-- Bank the fuse used during this carry and leave the Carried state.
function BombRules._endCarry(self: Bomb, now: number)
	self.fuseRemaining = self:fuseAt(now)
	self.carryStartedAt = nil
end

function BombRules.drop(self: Bomb, now: number): Event?
	if self.state ~= "Carried" then
		return nil
	end
	local carrier = self.carrier :: string
	self:_endCarry(now)
	self.state = "Loose"
	self.carrier = nil
	self.lastLoser = carrier
	self.lastLoserUntil = now + self.cfg.RepickupCooldown
	return { kind = "Dropped", carrier = carrier }
end

function BombRules._startRespawn(self: Bomb, now: number)
	self.state = "Respawning"
	self.carrier = nil
	self.carryStartedAt = nil
	self.fuseRemaining = self.cfg.FuseDuration
	self.respawnAt = now + self.cfg.RespawnDelay
	self.lastLoser = nil
end

function BombRules.score(self: Bomb, now: number): Event?
	if self.state ~= "Carried" then
		return nil
	end
	local carrier = self.carrier :: string
	self:_startRespawn(now)
	return { kind = "Scored", carrier = carrier }
end

-- Advance time. Returns an event if the fuse ran out or the bomb respawned.
function BombRules.update(self: Bomb, now: number): Event?
	if self.state == "Carried" and self:fuseAt(now) <= 0 then
		local carrier = self.carrier :: string
		self:_startRespawn(now)
		return { kind = "Exploded", carrier = carrier }
	end
	if self.state == "Respawning" and self.respawnAt and now >= self.respawnAt then
		self.state = "AtCentre"
		self.respawnAt = nil
		return { kind = "Respawned" }
	end
	return nil
end

-- Hard reset (new match / after goal pause).
function BombRules.reset(self: Bomb)
	self.state = "AtCentre"
	self.carrier = nil
	self.carryStartedAt = nil
	self.respawnAt = nil
	self.fuseRemaining = self.cfg.FuseDuration
	self.lastLoser = nil
	self.lastLoserUntil = 0
end

return BombRules
