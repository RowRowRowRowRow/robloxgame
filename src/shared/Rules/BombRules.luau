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

-- Fuse left at time `now`, accounting for time burned during the current carry.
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

-- Bank burned fuse time and leave the Carried state.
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

-- Carrier spends `cost` seconds of fuse (e.g. for a speed burst). Refused unless `id` carries the
-- bomb and at least `minAfter` seconds of fuse would remain.
function BombRules.burn(self: Bomb, id: string, cost: number, minAfter: number, now: number): boolean
	if self.state ~= "Carried" or self.carrier ~= id then
		return false
	end
	if self:fuseAt(now) - cost < minAfter then
		return false
	end
	self.fuseRemaining -= cost
	return true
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
