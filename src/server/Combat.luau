--!strict
-- Server-authoritative swing / parry / dash resolution.
-- Players and bots both come through here; clients only send intents.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local CombatRules = require(Shared.Rules.CombatRules)
local Combatant = require(script.Parent.Combatant)

type Combatant = Combatant.Combatant

local FxRemote = Net.unreliable("Fx_Play")

-- The match exposes just what combat needs (avoids a require cycle with Match).
export type MatchContext = {
	isLive: (self: any) -> boolean,
	isEnemy: (self: any, a: Combatant, b: Combatant) -> boolean,
	combatants: (self: any) -> { Combatant },
	carrier: (self: any) -> Combatant?,
	dropBomb: (self: any, now: number) -> (),
}

local Combat = {}

local CC = Config.Combat

local function fx(kind: string, position: Vector3, extra: any?)
	FxRemote:FireAllClients(kind, position, extra)
end

local function horizontal(v: Vector3): Vector3?
	local flat = Vector3.new(v.X, 0, v.Z)
	if flat.Magnitude < 1e-3 then
		return nil
	end
	return flat.Unit
end

local function canAct(match: MatchContext, c: Combatant, now: number): boolean
	return match:isLive() and c:isValid() and not c:isStunned(now)
end

-- lookDir: aim direction claimed by the client (nil for bots: use facing).
function Combat.swing(match: MatchContext, attacker: Combatant, lookDir: Vector3?, now: number): boolean
	if not canAct(match, attacker, now) then
		return false
	end
	local isCarrier = match:carrier() == attacker
	if isCarrier and not CC.CarrierCanSwing then
		return false
	end
	if not attacker.cooldowns:use("Swing", now, CC.SwingCooldown) then
		return false
	end
	attacker:sendCooldown("Swing", now)

	local root = attacker.root :: BasePart
	local aim = (lookDir and horizontal(lookDir)) or horizontal(root.CFrame.LookVector) or Vector3.new(0, 0, -1)
	local origin = root.Position
	fx("swing", origin + aim * 3, { dir = aim, model = attacker.model })

	local rewind = if attacker.player
		then CombatRules.rewindTime(attacker:ping(), Config.LagComp.InterpolationDelay, Config.LagComp.MaxRewind)
		else 0

	-- Gather everyone the swing reaches first, then resolve it once (see CombatRules.resolveSwing).
	local targets: { Combatant } = {}
	local infos: { CombatRules.SwingTarget } = {}
	for _, target in match:combatants() do
		if target == attacker or not target:isValid() or not match:isEnemy(attacker, target) then
			continue
		end
		local current = (target.root :: BasePart).Position
		local past: Vector3? = if rewind > 0 then target.history:at(now - rewind) else nil
		local hit = CombatRules.inSwingCone(origin, aim, current, CC.SwingRange, CC.SwingHalfAngle)
			or (past ~= nil and CombatRules.inSwingCone(origin, aim, past, CC.SwingRange, CC.SwingHalfAngle))
		if hit then
			table.insert(targets, target)
			table.insert(infos, { parrying = target:isParrying(now), distance = (current - origin).Magnitude })
		end
	end

	local outcome, parrierIndex = CombatRules.resolveSwing(infos)
	if outcome == "parried" then
		-- Parried: the attacker is stunned and bounced back; nobody in the swing is hit.
		local parrier = targets[parrierIndex :: number]
		local current = (parrier.root :: BasePart).Position
		attacker:stun(now, CC.ParryStun)
		local x, y, z = CombatRules.knockbackVector(current, origin, CC.ParryKnockback, 12)
		attacker:knockback(now, Vector3.new(x, y, z), CC.KnockbackDuration)
		parrier.parryUntil = 0
		if CC.ParryRefundOnSuccess then
			parrier.cooldowns:reset("Parry")
			parrier:sendCooldown("Parry", now)
		end
		fx("parry", current, parrier.name)
		return true
	end

	for _, target in targets do
		local current = (target.root :: BasePart).Position
		local x, y, z = CombatRules.knockbackVector(origin, current, CC.SwingKnockback, CC.SwingKnockbackUp)
		target:knockback(now, Vector3.new(x, y, z), CC.KnockbackDuration)
		fx("hit", current)
		if match:carrier() == target then
			if now - target.lastHitAt > CC.CarrierHitMemory then
				target.carrierHits = 0
			end
			target.carrierHits += 1
			target.lastHitAt = now
			if target.carrierHits >= CC.CarrierHitsToDrop then
				target.carrierHits = 0
				match:dropBomb(now)
			end
		end
	end
	return true
end

function Combat.parry(match: MatchContext, c: Combatant, now: number): boolean
	if not canAct(match, c, now) then
		return false
	end
	if not c.cooldowns:use("Parry", now, CC.ParryCooldown) then
		return false
	end
	c.parryUntil = now + CC.ParryWindow + CombatRules.parryAllowance(c:ping(), CC.ParryLatencyAllowanceMax)
	c:sendCooldown("Parry", now)
	fx("parryStart", (c.root :: BasePart).Position)
	return true
end

function Combat.dash(match: MatchContext, c: Combatant, moveDir: Vector3?, now: number): boolean
	if not canAct(match, c, now) then
		return false
	end
	if match:carrier() == c and not CC.CarrierCanDash then
		return false
	end
	if not c.cooldowns:use("Dash", now, CC.DashCooldown) then
		return false
	end
	c:sendCooldown("Dash", now)
	local root = c.root :: BasePart
	local dir = (moveDir and horizontal(moveDir)) or horizontal(root.CFrame.LookVector) or Vector3.new(0, 0, -1)
	c:knockback(now, dir * CC.DashSpeed, CC.DashDuration)
	fx("dash", root.Position)
	return true
end

return Combat
