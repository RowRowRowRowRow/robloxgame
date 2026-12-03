--!strict
-- Server-authoritative swing / parry / dash resolution.
-- Players and bots both come through here; clients only send intents.
-- A swing is committed: the press starts a wind-up (aim locked), and the hit resolves
-- Combat.SwingWindup later in Combat.step. A hit eliminates; a miss leaves the attacker recovering.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local CombatRules = require(Shared.Rules.CombatRules)
local Combatant = require(script.Parent.Combatant)
local Telemetry = require(script.Parent.Telemetry)

type Combatant = Combatant.Combatant

local FxRemote = Net.unreliable("Fx_Play")
local CueRemote = Net.event("Fx_Cue")

-- Effects players react to go over the reliable Fx_Cue; the rest are cosmetic and may drop.
local CUES = { skid = true, swing = true, swingCancel = true, parryStart = true, parry = true, parryMiss = true, whiff = true }

-- The match exposes just what combat needs (avoids a require cycle with Match).
export type MatchContext = {
	arenaModel: (self: any) -> Model,
	isLive: (self: any) -> boolean,
	isEnemy: (self: any, a: Combatant, b: Combatant) -> boolean,
	combatants: (self: any) -> { Combatant },
	carrier: (self: any) -> Combatant?,
	dropBomb: (self: any, now: number) -> (),
	eliminate: (self: any, c: Combatant, now: number, cause: string, distance: number?, by: Combatant?) -> (),
	endSkid: (self: any, c: Combatant, now: number, notify: boolean) -> (),
}

local Combat = {}

-- Called when a wind-up starts (Bots uses it to react; set there to avoid a require cycle).
Combat.onWindup = nil :: ((match: MatchContext, attacker: Combatant, aim: Vector3, now: number) -> ())?
-- Called when `parrier` blocks `attacker`'s swing (Bots uses it to counter-attack).
Combat.onParried = nil :: ((match: MatchContext, parrier: Combatant, attacker: Combatant, now: number) -> ())?

local CC = Config.Combat

local function fx(kind: string, position: Vector3, extra: any?)
	if CUES[kind] then
		CueRemote:FireAllClients(kind, position, extra)
	else
		FxRemote:FireAllClients(kind, position, extra)
	end
end

local function horizontal(v: Vector3): Vector3?
	local flat = Vector3.new(v.X, 0, v.Z)
	if flat.Magnitude < 1e-3 then
		return nil
	end
	return flat.Unit
end

-- Free to start an action: not stunned, mid-swing, recovering from a whiff or locked out by a missed parry.
local function canAct(match: MatchContext, c: Combatant, now: number): boolean
	return match:isLive() and c:isValid() and not c:isStunned(now) and not c:isWindingUp() and not c:isRecovering(now)
		and not c:isParryLocked(now)
end

-- lookDir: aim direction claimed by the client (nil for bots: use facing). Starts the wind-up.
function Combat.swing(match: MatchContext, attacker: Combatant, lookDir: Vector3?, now: number): boolean
	-- An active parry window must not cover your own wind-up, and a swing can't ride a dash
	-- (the dash outlasts its own invulnerability), so the telegraphed reach is the real one.
	if not canAct(match, attacker, now)
		or (attacker:isParrying(now) and not attacker.parryRefunded)
		or attacker:isDashing(now)
		or attacker:isSlideAirborne(now)
	then
		return false
	end
	-- A window that already blocked something closes when the counter starts, so the wind-up is never covered.
	local closesWindow = attacker:isParrying(now)
	local isCarrier = match:carrier() == attacker
	if isCarrier and not CC.CarrierCanSwing then
		return false
	end
	if not attacker.cooldowns:use("Swing", now, CC.SwingCooldown) then
		return false
	end
	attacker:sendCooldown("Swing", now)
	if closesWindow then
		attacker.parryUntil = now
		attacker.parryPending = false
	end
	match:endSkid(attacker, now, true) -- back to wind-up speed, no lunge from the skid
	attacker:unprotect() -- attacking ends spawn protection
	Telemetry.swing(attacker)

	local root = attacker.root :: BasePart
	local aim = (lookDir and horizontal(lookDir)) or horizontal(root.CFrame.LookVector) or Vector3.new(0, 0, -1)
	attacker.swingDir = aim
	attacker.swingResolveAt = now + CC.SwingWindup
	-- The telegraph: everyone sees the wind-up start, so a defender can answer it.
	fx("swing", root.Position, { dir = aim, model = attacker.model, windup = CC.SwingWindup, side = attacker.side })
	if Combat.onWindup then
		Combat.onWindup(match, attacker, aim, now)
	end
	return true
end

-- Snapshot one due swing: who's in its cone right now (attacker's position now, the aim locked at
-- the press, targets at their current server positions). No rewind: the locked aim already absorbs
-- attacker lag, and rewinding would let a swing land on a defender who already walked out of the cone.
local function gather(match: MatchContext, attacker: Combatant, now: number, arenaRay: RaycastParams): ({ Combatant }, CombatRules.SimSwing)
	local origin = (attacker.root :: BasePart).Position
	local aim = attacker.swingDir
	local targets: { Combatant } = {}
	local infos: { CombatRules.SimTarget } = {}
	for _, target in match:combatants() do
		local troot = target.root
		if target == attacker or not troot or not match:isEnemy(attacker, target) then
			continue
		end
		local current = troot.Position
		if CombatRules.inSwingCone(origin, aim, current, CC.SwingRange, CC.SwingHalfAngle) then
			if workspace:Raycast(origin, current - origin, arenaRay) then
				continue
			end
			if now < target.dashInvulnUntil then
				Telemetry.dashDodge(target) -- skipped (at least) because of the dash
			end
			table.insert(targets, target)
			table.insert(infos, {
				id = target.id,
				parrying = target:isParrying(now),
				distance = (current - origin).Magnitude,
				invulnerable = target:isInvulnerable(now),
			})
		end
	end
	return targets, { attacker = attacker.id, targets = infos }
end

-- Cancel wind-ups that can no longer land, then resolve every due one together.
-- All outcomes are decided from one snapshot before any is applied (CombatRules.resolveSimultaneous),
-- so same-frame trades don't depend on roster order.
local function resolveSwings(match: MatchContext, now: number)
	local arenaRay: RaycastParams? = nil
	local live = match:isLive()
	local due: { Combatant } = {}
	for _, c in match:combatants() do
		if not c:isWindingUp() then
			continue
		end
		-- Stunned, dead, out of Live play, or holding the bomb (carriers can't swing).
		local carrierBlocked = not CC.CarrierCanSwing and match:carrier() == c
		if not live or not c:isValid() or c:isStunned(now) or carrierBlocked then
			c:cancelSwing()
			-- Tell clients so the telegraph stops: defenders shouldn't parry (and risk a missed-parry
			-- slow) against a swing that will never land.
			local pos = c:position()
			if pos then
				fx("swingCancel", pos, { model = c.model })
			end
		elseif now >= c.swingResolveAt then
			table.insert(due, c)
		end
	end
	if #due == 0 then
		return
	end

	-- 1. Snapshot every due swing before anything changes.
	local swings: { CombatRules.SimSwing } = {}
	local byId: { [string]: Combatant } = {}
	for _, attacker in due do
		if not arenaRay then
			-- Arena solids are direct children. Character rigs are separate models.
			local solids: { Instance } = {}
			for _, child in match:arenaModel():GetChildren() do
				if child:IsA("BasePart") and child.CanCollide then
					table.insert(solids, child)
				end
			end
			arenaRay = RaycastParams.new()
			arenaRay.FilterType = Enum.RaycastFilterType.Include
			arenaRay.FilterDescendantsInstances = solids
			arenaRay.RespectCanCollide = true
		end
		local targets, swing = gather(match, attacker, now, arenaRay)
		table.insert(swings, swing)
		for _, t in targets do
			byId[t.id] = t
		end
	end
	local outcomes, eliminatedIds = CombatRules.resolveSimultaneous(swings)

	-- 2. Apply parries and whiffs.
	local hitDistance: { [string]: number } = {}
	local hitBy: { [string]: Combatant } = {}
	for i, attacker in due do
		attacker.swingResolveAt = 0
		local result = outcomes[i]
		local origin = (attacker.root :: BasePart).Position
		if result.outcome == "parried" then
			Telemetry.swingOutcome(attacker, "parried", 0)
			-- Parried: the attacker is stunned and bounced back; nobody in the swing is hit.
			local parrier = byId[result.parrier :: string]
			local current = (parrier.root :: BasePart).Position
			attacker:stun(now, CC.ParryStun)
			attacker:sendReadyAt("Recovery", attacker.stunnedUntil)
			local x, y, z = CombatRules.knockbackVector(current, origin, CC.ParryKnockback, 12)
			attacker:knockback(now, Vector3.new(x, y, z), CC.KnockbackDuration)
			-- The window stays open to its normal end, so a second attacker resolving inside it is
			-- blocked too. Only the first block refunds the cooldown; any block clears the pending miss.
			local first = not parrier.parryRefunded
			Telemetry.parryBlock(parrier, attacker, now, first)
			parrier.parryPending = false
			if first then
				parrier.parryRefunded = true
				if CC.ParryRefundOnSuccess then
					parrier.cooldowns:reset("Parry")
					parrier:sendCooldown("Parry", now)
				end
			end
			fx("parry", current, { parrier = parrier.model, attacker = attacker.model, stun = CC.ParryStun })
			if Combat.onParried then
				Combat.onParried(match, parrier, attacker, now)
			end
		elseif result.outcome == "whiff" then
			Telemetry.swingOutcome(attacker, "whiff", 0)
			attacker.recoveryUntil = now + CC.WhiffRecovery
			attacker:sendReadyAt("Recovery", attacker.recoveryUntil)
			fx("whiff", origin, { model = attacker.model })
		else
			Telemetry.swingOutcome(attacker, "hit", #result.eliminated)
			-- Credit (and distance) go to the first swing that took each victim out.
			for _, info in swings[i].targets do
				if table.find(result.eliminated, info.id) and hitBy[info.id] == nil then
					hitDistance[info.id] = info.distance
					hitBy[info.id] = attacker
				end
			end
		end
	end

	-- 3. Eliminations last, so an attacker taken out this frame still landed its own swing.
	for _, id in eliminatedIds do
		match:eliminate(byId[id], now, "hammer", hitDistance[id], hitBy[id])
	end
end

-- A parry window that closed without blocking anything: lock the parrier out of actions and slow
-- them, both from the window end.
-- Runs after swing resolution so a block landing on the window's last frame still counts.
local function checkParryMisses(match: MatchContext, now: number)
	for _, c in match:combatants() do
		if not CombatRules.parryMissed(c.parryPending, c.parryUntil, now) then
			continue
		end
		c.parryPending = false
		Telemetry.parryMiss(c, now)
		local lockoutEnd, slowEnd = CombatRules.parryMissPenalty(c.parryUntil, CC.ParryMissLockout, CC.ParryMissSlow)
		c.parryLockUntil = lockoutEnd
		c.parrySlowUntil = slowEnd
		c:sendReadyAt("Recovery", lockoutEnd) -- the client greys out actions on Recovery
		c:sendReadyAt("ParrySlow", slowEnd)
		local pos = c:position()
		if pos then
			fx("parryMiss", pos, { model = c.model, duration = CC.ParryMissSlow, lockout = CC.ParryMissLockout, side = c.side })
		end
	end
end

-- Per-frame (Heartbeat, via Match.update).
function Combat.step(match: MatchContext, now: number)
	resolveSwings(match, now)
	checkParryMisses(match, now)
end

function Combat.parry(match: MatchContext, c: Combatant, now: number): boolean
	-- Pressing parry while your own window is open is refused, so a refund can't extend a window.
	if not canAct(match, c, now) or c:isParrying(now) or c:isSlideAirborne(now) then
		return false
	end
	if not c.cooldowns:use("Parry", now, CC.ParryCooldown) then
		return false
	end
	local window = CC.ParryWindow + CombatRules.parryAllowance(c:ping(), CC.ParryLatencyAllowanceMax)
	match:endSkid(c, now, true) -- a parry plants your feet: it ends the skid
	c.parryUntil = now + window
	c.parryRefunded = false
	Telemetry.parry(c)
	c.parryPending = true -- cleared by a block; otherwise Combat.step applies the miss slow at the window end
	c:sendCooldown("Parry", now)
	fx("parryStart", (c.root :: BasePart).Position, { model = c.model, window = window })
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
	match:endSkid(c, now, true) -- the dash takes over from the skid
	c.dashInvulnUntil = now + CC.DashInvulnerability
	c.dashUntil = CombatRules.dashEnd(now, CC.DashInvulnerability, CC.DashDuration)
	Telemetry.dash(c)
	local root = c.root :: BasePart
	local dir = (moveDir and horizontal(moveDir)) or horizontal(root.CFrame.LookVector) or Vector3.new(0, 0, -1)
	c:knockback(now, dir * CC.DashSpeed, CC.DashDuration)
	fx("dash", root.Position)
	return true
end

return Combat
