--!strict
-- Server-authoritative swing / bash / parry / dash resolution.
-- Players and bots both come through here; clients only send intents.
-- A swing is committed: the press starts a wind-up (aim locked), and the hit resolves
-- Combat.SwingWindup later in Combat.step. A hit eliminates; a miss leaves the attacker recovering.
-- The carrier's Bomb Bash is the same kind of committed strike (swingKind "bash", Config.Bash):
-- parried and missed like a swing, but a hit knocks back and stuns instead of eliminating.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local CombatRules = require(Shared.Rules.CombatRules)
local PressSurface = require(Shared.PressSurface)
local Combatant = require(script.Parent.Combatant)
local Telemetry = require(script.Parent.Telemetry)
local Abilities = require(script.Parent.Abilities)

type Combatant = Combatant.Combatant

local FxRemote = Net.unreliable("Fx_Play")
local CueRemote = Net.event("Fx_Cue")
local KickRefusedRemote = Net.event("Move_WallKickRefused")

-- Effects players react to go over the reliable Fx_Cue; the rest are cosmetic and may drop.
local CUES = { skid = true, swing = true, swingCancel = true, parryStart = true, parry = true, parryMiss = true, whiff = true, bash = true, parryCancel = true, slamImpact = true, wallKick = true, blinkStart = true, shockwaveStart = true, shockwave = true, shieldHit = true,
	-- server/Abilities: cues that start or stop something on the client, or that players answer.
	rewindStart = true, tetherStart = true, tether = true, tetherEnd = true, throwStart = true, throw = true, throwEnd = true, throwHit = true,
	padLaunch = true, mineSnap = true }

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
	goalPads: (self: any) -> { { center: Vector3, radius: number } },
}

local Combat = {}

-- Called when a wind-up starts (Bots uses it to react; set there to avoid a require cycle).
Combat.onWindup = nil :: ((match: MatchContext, attacker: Combatant, aim: Vector3, now: number) -> ())?
-- Called when `parrier` blocks `attacker`'s swing (Bots uses it to counter-attack).
Combat.onParried = nil :: ((match: MatchContext, parrier: Combatant, attacker: Combatant, now: number) -> ())?
-- Every parry block (match stats; Combat.onParried is the bots' own hook).
Combat.onBlock = nil :: ((parrier: Combatant, attacker: Combatant, now: number) -> ())?

local CC = Config.Combat
local CB = Config.Bash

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
		and not c:isParryLocked(now) and c.pendingAbility == nil -- a dash-slot ability's wind-up commits you too
end

-- Parry allowed at all for `c` right now (Config switches).
local function parryAllowed(match: MatchContext, c: Combatant): boolean
	return CC.ParryEnabled and (CC.CarrierCanParry or match:carrier() ~= c)
end

-- Raycast params hitting only the arena's solid parts (direct children; character rigs are
-- separate models): walls block swings and stop a bash lunge.
local function arenaRayParams(match: MatchContext): RaycastParams
	if match:arenaModel().Name == "Presses" then
		local cached = PressSurface.params(Config.Halls.Presses.origin)
		if cached then
			return cached
		end
	end
	local solids: { Instance } = {}
	for _, child in match:arenaModel():GetChildren() do
		if child:IsA("BasePart") and child.CanCollide then
			table.insert(solids, child)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = solids
	params.RespectCanCollide = true
	return params
end

-- Preserve the original flat-pitch wall gap. On Presses account for body width as well.
local function travel(match: MatchContext, from: Vector3, dir: Vector3, distance: number): number
	local params = arenaRayParams(match)
	if match:arenaModel().Name == "Presses" then
		return PressSurface.travel(from, dir * distance, params)
	end
	local wall = workspace:Raycast(from, dir * (distance + 1.5), params)
	return if wall then math.max(0, wall.Distance - 1.5) else distance
end

-- Fix the start, middle and end now. The server sees a client-owned
-- character behind its actual position when the lunge resolves.
local function startLunge(match: MatchContext, c: Combatant, from: Vector3, aim: Vector3, speed: number, duration: number, now: number): number
	local reach = if c:isRooted(now) then 0 else speed * duration -- a snare holds the feet, not the arms
	local lunge = travel(match, from, aim, reach)
	c.swingFrom = from
	c.swingOrigin = from + aim * lunge
	if lunge > 0.05 then
		c:knockback(now, aim * speed, lunge / speed, true) -- stops where it was aimed
	end
	return lunge
end

-- Where a momentum lunge starts: the end of a dash that just finished (the server knows it), else
-- the server's view pushed ahead along the replicated velocity (the client's lead over the server),
-- capped. Wall-clamped.
local function momentumStart(match: MatchContext, c: Combatant, root: BasePart, now: number): Vector3
	local here = root.Position
	if c.dashEndPos and c.dashUntil > 0 and now - c.dashUntil <= CC.MomentumGrace then
		if workspace:Raycast(here, c.dashEndPos - here, arenaRayParams(match)) then -- a press, or a barricade raised meanwhile
			return here
		end
		return c.dashEndPos
	end
	local v = root.AssemblyLinearVelocity
	local ahead = Vector3.new(v.X, 0, v.Z) * CC.MomentumLagComp
	if ahead.Magnitude > CC.MomentumLagMax then
		ahead = ahead.Unit * CC.MomentumLagMax
	end
	if ahead.Magnitude < 0.05 then
		return here
	end
	return here + ahead.Unit * travel(match, here, ahead.Unit, ahead.Magnitude)
end

-- lookDir: aim direction claimed by the client (nil for bots: use facing). Starts the wind-up.
-- Slam: a swing pressed while airborne in a slide-jump. Lifts the attacker, and comes down
-- Combat.SlamWindup later on a point fixed now, killing everyone within its radius (CombatRules.slamRadius, from speed).
local function slam(match: MatchContext, attacker: Combatant, lookDir: Vector3?, now: number): boolean
	if not canAct(match, attacker, now)
		or (attacker:isParrying(now) and not attacker.parryRefunded)
		or attacker:isDashing(now)
		or (match:carrier() == attacker and not CC.CarrierCanSwing)
	then
		return false
	end
	local root = attacker.root :: BasePart
	local aim = (lookDir and horizontal(lookDir)) or horizontal(root.CFrame.LookVector) or Vector3.new(0, 0, -1)
	local arena = arenaRayParams(match)
	local presses = match:arenaModel().Name == "Presses"
	local from = momentumStart(match, attacker, root, now)
	local distance = travel(match, from, aim, CC.SlamForward * CC.SlamLiftTime)
	local ahead = from + aim * distance
	local standing = (attacker.humanoid and attacker.humanoid.HipHeight or 2) + root.Size.Y / 2
	local lift = Vector3.yAxis * (CC.SlamLift * CC.SlamLiftTime)
	local floor = workspace:Raycast(ahead + (if presses then lift else Vector3.yAxis * 2), -Vector3.yAxis * 60, arena)
	-- Validate before spending the cooldown or showing a tell. The clipped
	-- drift also drives the actual lift, so the body doesn't push into a lip.
	if presses and (not floor or floor.Normal.Y < 0.7
		or workspace:Spherecast(from, Config.Presses.BodyRadius, ahead + lift - from, arena)
		or workspace:Raycast(root.Position, from - root.Position, arena)) then
		return false
	end
	local landing = if floor then floor.Position + Vector3.yAxis * standing else ahead
	if not attacker.cooldowns:use("Swing", now, CC.SlamCooldown) then
		return false
	end
	attacker:sendCooldown("Swing", now)
	if attacker:isParrying(now) then
		attacker.parryUntil = now
		attacker.parryPending = false
	end
	match:endSkid(attacker, now, true)
	attacker:unprotect()
	Telemetry.swing(attacker)
	attacker.swingDir = aim
	attacker.swingKind = "slam"
	attacker.swingFrom, attacker.swingOrigin = nil, landing
	-- Bigger the faster they came in: the replicated velocity, but no more than the distance the
	-- server actually saw them cover lately (a modified client can report any velocity), capped by
	-- SlamMaxRadius.
	local vel = root.AssemblyLinearVelocity
	local speed = math.min(Vector3.new(vel.X, 0, vel.Z).Magnitude, attacker:recentSpeed(now))
	attacker.slamRadius = CombatRules.slamRadius(speed, CC)
	attacker.swingResolveAt = now + CC.SlamWindup
	attacker:knockback(now, aim * (if presses then distance / CC.SlamLiftTime else CC.SlamForward) + Vector3.new(0, CC.SlamLift, 0), CC.SlamLiftTime, true)
	-- Then the drive down: SlamDropTime before it resolves, straight down fast enough to cover the
	-- worst-case height (start above the landing, the lift, the coast after it, plus a margin), so the
	-- attacker reaches the floor by impact. Hitting the floor early just stops them there.
	local resolveAt = attacker.swingResolveAt
	local dropDelay = CC.SlamWindup - CC.SlamDropTime
	local coast = math.max(0, dropDelay - CC.SlamLiftTime)
	local coastRise = math.max(0, CC.SlamLift * coast - 0.5 * workspace.Gravity * coast * coast)
	local height = math.max(0, from.Y - landing.Y) + CC.SlamLift * CC.SlamLiftTime + coastRise
	-- A player's client gets the drop up to SlamDropLatency late, so the speed covers it in what's left.
	local dropSpeed = (height + CC.SlamDropMargin) / math.max(0.05, CC.SlamDropTime - CC.SlamDropLatency)
	task.delay(dropDelay, function()
		if attacker.swingKind == "slam" and attacker.swingResolveAt == resolveAt and attacker:isValid() then
			attacker:knockback(now + dropDelay, Vector3.new(0, -dropSpeed, 0), CC.SlamDropTime, true)
		end
	end)
	fx("swing", root.Position, {
		dir = aim,
		model = attacker.model,
		windup = CC.SlamWindup,
		side = attacker.side,
		kind = "slam",
		landing = landing,
		presses = presses,
		floorY = landing.Y - standing, -- where to draw the warning (a client ray could hit a character)
		radius = attacker.slamRadius,
	})
	if Combat.onWindup then
		Combat.onWindup(match, attacker, aim, now)
	end
	return true
end

-- A wall kick (the client predicted it: it owns its physics). Checked here: free to act, not
-- mid-dash or parrying, a near-vertical arena wall within reach of where the server sees them
-- (plus a lag allowance from their speed), and the cooldown. Accepted: the skid ends, they count as
-- airborne (a swing is a slam; parry and dash wait for the landing) and everyone gets the cue.
-- Refused at the wall or cooldown: their horizontal speed is stopped (a kick off nothing).
function Combat.wallKick(match: MatchContext, c: Combatant, normal: Vector3, now: number): boolean
	local WK = Config.WallKick
	local root = c.root
	if not root then
		return false
	end
	-- Every refusal stops the predicted kick (its carried momentum would otherwise run to the landing).
	local function refuse()
		c:knockback(now, Vector3.zero, 0, true)
		local player = c.player
		if player and player.Parent then
			KickRefusedRemote:FireClient(player)
		end
		return false
	end
	if not canAct(match, c, now) or c:isDashing(now) or c:isParrying(now) or c:isRooted(now) then
		return refuse()
	end
	local n = Vector3.new(normal.X, 0, normal.Z)
	if n.Magnitude < 0.8 or math.abs(normal.Y) > 0.45 then
		return refuse() -- not a wall
	end
	n = n.Unit
	-- One kick per airtime (updateKickAir ends it on landing), and the cooldown.
	-- (The cooldown is spent only on an accepted kick: a press just out of the server's reach must
	-- not lock out the next one.)
	if c:isKickAirborne(now) or not c.cooldowns:ready("WallKick", now) then
		return refuse()
	end
	local v = root.AssemblyLinearVelocity
	local reach = WK.ServerReach + WK.LagComp * Vector3.new(v.X, 0, v.Z).Magnitude
	local params = arenaRayParams(match)
	local contact: Vector3? = nil
	for _, dy in { 0, 1.5, -1.5 } do
		local hit = workspace:Raycast(root.Position + Vector3.new(0, dy, 0), -n * reach, params)
		if hit and hit.Instance.Name ~= "PressRamp" and math.abs(hit.Normal.Y) < 0.45 and hit.Normal:Dot(n) > 0.7 then
			contact = hit.Position
			break
		end
	end
	if not contact then
		return refuse()
	end
	c.cooldowns:use("WallKick", now, WK.Cooldown)
	match:endSkid(c, now, false) -- the client already ended its own
	c.wallKickAt = now
	c.kickAirUntil = now + WK.AirTime
	fx("wallKick", contact :: Vector3, { model = c.model, normal = n, carrier = match:carrier() == c })
	return true
end

-- Drop a wind-up in progress (a fall-rescue teleport) and tell clients, so its telegraph and any
-- slam warning go away. A slam's lift is stopped too, so it can't carry on after a teleport.
function Combat.cancelWindup(c: Combatant, now: number)
	if not c:isWindingUp() then
		return
	end
	if c.swingKind == "slam" then
		c:knockback(now, Vector3.zero, 0, true)
	end
	c:cancelSwing()
	local pos = c:position()
	if pos then
		fx("swingCancel", pos, { model = c.model })
	end
end

function Combat.swing(match: MatchContext, attacker: Combatant, lookDir: Vector3?, now: number): boolean
	if attacker:isSlamAirborne(now) then
		return slam(match, attacker, lookDir, now) -- out of a slide-jump: the big slam
	end
	-- An active parry window must not cover your own wind-up, and a swing can't ride a dash
	-- (the dash outlasts its own invulnerability), so the telegraphed reach is the real one.
	if not canAct(match, attacker, now)
		or (attacker:isParrying(now) and not attacker.parryRefunded)
		or attacker:isDashing(now)
		or attacker:isSlideAirborne(now) -- a stale jump flag the server can't confirm: no swing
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
	-- Momentum: out of a skid, or just after one or a dash, the swing lunges (decided before the
	-- skid is ended below).
	local momentum = CombatRules.hasMomentum(attacker:isSkidding(now), now, attacker.skidEndedAt, attacker.dashUntil, CC.MomentumGrace)
	match:endSkid(attacker, now, true) -- the skid hands over to the wind-up (and its lunge)
	attacker:unprotect() -- attacking ends spawn protection
	Telemetry.swing(attacker)

	local root = attacker.root :: BasePart
	local aim = (lookDir and horizontal(lookDir)) or horizontal(root.CFrame.LookVector) or Vector3.new(0, 0, -1)
	attacker.swingDir = aim
	-- A player's aim has a pitch (where their camera points): the hit check uses it; a player's swing
	-- sent without an aim counts as level. Bots aim flat and skip the check.
	attacker.swingPitch = if not attacker.player then nil
		elseif lookDir and lookDir.Magnitude > 1e-3 then math.clamp(CombatRules.pitchOf(lookDir), -CC.SwingMaxPitch, CC.SwingMaxPitch)
		else 0
	attacker.swingKind = "hammer"
	attacker.swingFrom, attacker.swingOrigin = nil, nil
	attacker.swingResolveAt = now + CC.SwingWindup
	local lunge = 0
	if momentum then
		local from = momentumStart(match, attacker, root, now)
		lunge = startLunge(match, attacker, from, aim, CC.MomentumLungeSpeed, CC.MomentumLungeDuration, now)
	end
	-- The telegraph: everyone sees the wind-up start (and how far it lunges), so a defender can answer it.
	fx("swing", root.Position, { dir = aim, model = attacker.model, windup = CC.SwingWindup, side = attacker.side, lunge = lunge })
	if Combat.onWindup then
		Combat.onWindup(match, attacker, aim, now)
	end
	return true
end

-- Snapshot one due swing: who's in its cone right now (attacker's position now, the aim locked at
-- the press, targets at their current server positions). No rewind: the locked aim already absorbs
-- attacker lag, and rewinding would let a swing land on a defender who already walked out of the cone.
local function gather(match: MatchContext, attacker: Combatant, now: number, arenaRay: RaycastParams): ({ Combatant }, CombatRules.SimSwing)
	local aim = attacker.swingDir
	local bash = attacker.swingKind == "bash"
	-- A lunging strike (a bash, or a hammer swing with momentum) checks along its lunge (start,
	-- middle, end), fixed at the press: the attacker's own client moves it, so the server's view of
	-- it still lags behind the lunge when it resolves.
	local from, to = attacker.swingFrom, attacker.swingOrigin
	local lunge = from ~= nil and to ~= nil -- a bash, or a hammer swing with momentum (a slam has only `to`)
	local here = (attacker.root :: BasePart).Position
	local range = if bash then CB.Range else CC.SwingRange
	local halfAngle = if bash then CB.HalfAngle else CC.SwingHalfAngle
	local pitch = if bash then nil else attacker.swingPitch
	local vHalf, body = CC.SwingVerticalHalfAngle, CC.SwingBodyHalfHeight
	local targets: { Combatant } = {}
	local infos: { CombatRules.SimTarget } = {}
	for _, target in match:combatants() do
		local troot = target.root
		if target == attacker or not troot or not match:isEnemy(attacker, target) then
			continue
		end
		local current = troot.Position
		local origin: Vector3? = nil
		if attacker.swingKind == "slam" then
			-- All round the landing point (checked from a little above it for walls).
			local landing = to :: Vector3
			if CombatRules.inSlamRadius(landing, current, attacker.slamRadius, CC.SlamHeight) then
				origin = landing + Vector3.new(0, 1, 0)
			end
		elseif lunge then
			local o = CombatRules.lungeConeOrigin(from :: Vector3, to :: Vector3, aim, current, range, halfAngle, pitch, vHalf, body)
			origin = if o then Vector3.new(o.X, o.Y, o.Z) else nil -- the midpoint comes back as a plain table
		elseif CombatRules.inSwingCone(here, aim, current, range, halfAngle, pitch, vHalf, body) then
			origin = here
		end
		if origin then
			if workspace:Raycast(origin, current - origin, arenaRay)
				or (lunge and workspace:Raycast(here, origin - here, arenaRay)) then
				continue
			end
			if now < target.dashInvulnUntil then
				Telemetry.dashDodge(target) -- skipped (at least) because of the dash
			end
			table.insert(targets, target)
			table.insert(infos, {
				id = target.id,
				-- A window opened before picking up the bomb stops blocking once you carry it.
				parrying = target:isParrying(now) and parryAllowed(match, target),
				distance = (current - origin).Magnitude,
				invulnerable = target:isInvulnerable(now),
				shielded = target.shieldHits > 0,
			})
		end
	end
	return targets, { attacker = attacker.id, targets = infos, lethal = not bash } -- a slam is lethal
end

-- `parrier` blocked `attacker`'s swing or ability: the attacker is stunned. The window stays open to
-- its normal end, so a second attacker resolving inside it is blocked too. Only the first block
-- refunds the cooldown; any block clears the pending miss.
local function block(match: MatchContext, parrier: Combatant, attacker: Combatant, now: number, stun: number)
	attacker:stun(now, stun)
	attacker:sendReadyAt("Recovery", attacker.stunnedUntil)
	local first = not parrier.parryRefunded
	Telemetry.parryBlock(parrier, attacker, now, first)
	if Combat.onBlock then
		Combat.onBlock(parrier, attacker, now)
	end
	parrier.parryPending = false
	if first then
		parrier.parryRefunded = true
		if CC.ParryRefundOnSuccess then
			parrier.cooldowns:reset("Parry")
			parrier:sendCooldown("Parry", now)
		end
	end
	local at = (parrier.root :: BasePart).Position
	fx("parry", at, { parrier = parrier.model, attacker = attacker.model, stun = stun })
	-- Bots answer a block with a counter-swing: only worth it within reach (not a throw from afar).
	local from = attacker:position()
	if Combat.onParried and from and (from - at).Magnitude <= CC.SwingRange + CC.SlamMaxRadius then
		Combat.onParried(match, parrier, attacker, now)
	end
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
		-- Stunned, dead, out of Live play, or holding the bomb (carriers can't swing). A bash needs
		-- the bomb: it's cancelled if the carrier lost it during the wind-up.
		local isCarrier = match:carrier() == c
		local carrierBlocked = if c.swingKind == "bash" then not isCarrier else (not CC.CarrierCanSwing and isCarrier)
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
			arenaRay = arenaRayParams(match)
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
	local bashed: { { attacker: Combatant, target: Combatant } } = {}
	local shielded: { [Combatant]: Combatant } = {} -- the first attacker to hit each shield this frame
	for i, attacker in due do
		attacker.swingResolveAt = 0
		local result = outcomes[i]
		local origin = (attacker.root :: BasePart).Position
		local isBash = attacker.swingKind == "bash"
		-- A hammer that comes down breaks the enemy barricades, mines and pads in reach (the hits were
		-- decided above, so nobody behind a barricade is hit by the swing that breaks it).
		local broke = not isBash and result.outcome ~= "parried" and Abilities.strike(match, attacker, attacker.swingOrigin or origin)
		if result.outcome == "parried" then
			if not isBash then
				Telemetry.swingOutcome(attacker, "parried", 0)
			end
			-- Parried: the attacker is stunned and bounced back; nobody in the swing is hit.
			local parrier = byId[result.parrier :: string]
			local current = (parrier.root :: BasePart).Position
			local isSlam = attacker.swingKind == "slam"
			block(match, parrier, attacker, now, if isSlam then CC.SlamParryStun else CC.ParryStun)
			local x, y, z = CombatRules.knockbackVector(current, origin, CC.ParryKnockback, 12)
			attacker:knockback(now, Vector3.new(x, y, z), CC.KnockbackDuration)
		elseif result.outcome == "whiff" then
			if not isBash then
				Telemetry.swingOutcome(attacker, "whiff", 0)
			end
			if broke then
				continue -- it hit something: no whiff recovery
			end
			attacker.recoveryUntil = now + (if isBash then CB.WhiffRecovery
				elseif attacker.swingKind == "slam" then CC.SlamWhiffRecovery
				else CC.WhiffRecovery)
			attacker:sendReadyAt("Recovery", attacker.recoveryUntil)
			fx("whiff", origin, { model = attacker.model, kind = attacker.swingKind })
		elseif result.outcome == "hit" then
			for _, id in result.hit do
				table.insert(bashed, { attacker = attacker, target = byId[id] })
			end
		else
			Telemetry.swingOutcome(attacker, "hit", #result.eliminated)
			-- Credit (and distance) go to the first swing that took each victim out.
			for _, info in swings[i].targets do
				if table.find(result.eliminated, info.id) and hitBy[info.id] == nil then
					hitDistance[info.id] = info.distance
					hitBy[info.id] = attacker
				elseif info.shielded and table.find(result.hit, info.id) then
					local target = byId[info.id]
					shielded[target] = shielded[target] or attacker
				end
			end
		end
	end

	-- Slam impacts land on the ground whatever happened (unless parried): everyone sees them.
	for i, attacker in due do
		if attacker.swingKind == "slam" and outcomes[i].outcome ~= "parried" and attacker.swingOrigin then
			local humanoid, root = attacker.humanoid, attacker.root
			local standing = if humanoid and root then humanoid.HipHeight + root.Size.Y / 2 else 3
			fx("slamImpact", attacker.swingOrigin, {
				model = attacker.model,
				radius = attacker.slamRadius,
				floorY = attacker.swingOrigin.Y - standing,
			})
		end
	end

	-- 3. Bash hits: knocked back and stunned (skipped for anyone a hammer takes out this frame).
	for _, b in bashed do
		local target = b.target
		if table.find(eliminatedIds, target.id) or not target:isValid() then
			continue
		end
		local from = (b.attacker.root :: BasePart).Position
		local at = (target.root :: BasePart).Position
		match:endSkid(target, now, true)
		target:stun(now, CB.Stun)
		target.bashedBy = { by = b.attacker, at = now }
		target:sendReadyAt("Recovery", target.stunnedUntil)
		local x, y, z = CombatRules.knockbackVector(from, at, CB.Knockback, CB.Lift)
		target:knockback(now, Vector3.new(x, y, z), CB.KnockbackDuration)
		fx("bash", at, { attacker = b.attacker.model, model = target.model, stun = CB.Stun })
	end

	-- Hits on the carrier's shield: it takes one hit however many landed this frame, the bomb stays.
	for target, attacker in shielded do
		target:hitShield(now)
		if target:isShieldSlowed(now) then
			match:endSkid(target, now, true) -- a slide ignores walk speed, so it would skip the slow
		end
		fx("shieldHit", (target.root :: BasePart).Position, {
			model = target.model,
			attacker = attacker.model,
			left = target.shieldHits,
		})
	end

	-- 4. Eliminations last, so an attacker taken out this frame still landed its own swing.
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
		if not parryAllowed(match, c) then
			continue -- picked up the bomb mid-window: the window just ends, no miss penalty
		end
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
-- Abilities in the dash slot (Config.Abilities; docs/PROGRESSION_COMPARISON.md). Dash is the default;
-- the others replace it for players who own one (Combat.abilityOf, set by the server
-- entry from server/Progress). They share the "Dash" cooldown slot, so the HUD, the K.O. refresh and
-- the goal refresh work the same for all of them. Bots use Dash.
Combat.abilityOf = function(_c: Combatant): string
	return "dash"
end

local AB = Config.Abilities

-- Where a blink lands, relative to `root`. A teleport has no physics to stop it, so walk the path in
-- StepLength pieces: stop at anything that blocks the body at shin, chest or head height, climb
-- ramps, and settle back down after a crest.
local function blinkOffset(root: BasePart, humanoid: Humanoid?, dir: Vector3, spec: any, params: RaycastParams): Vector3
	local radius = Config.Presses.BodyRadius
	local standing = (if humanoid then humanoid.HipHeight else 2) + root.Size.Y / 2
	local from = root.Position
	local pos, left = from, spec.Distance
	while left > 1e-3 do
		local step = math.min(spec.StepLength, left)
		local go = PressSurface.travel(pos, dir * step, params)
		local head = workspace:Raycast(pos + Vector3.new(0, spec.HeadHeight, 0), dir * (step + radius), params)
		if head then
			go = math.min(go, math.max(0, head.Distance - radius))
		end
		local shin = workspace:Raycast(pos + Vector3.new(0, spec.StepHeight - standing, 0), dir * (step + radius), params)
		if shin and shin.Normal.Y < 0.5 then -- a wall or ledge, not a ramp
			go = math.min(go, math.max(0, shin.Distance - radius))
		end
		local at = pos + dir * go
		local floor = workspace:Raycast(at, Vector3.new(0, -standing, 0), params)
		local rise = if floor then standing - floor.Distance else 0
		if rise > spec.StepHeight then
			break
		end
		pos = at + Vector3.new(0, rise, 0)
		left -= go
		if go < step - 1e-3 then
			break
		end
	end
	local climbed = pos.Y - from.Y
	if climbed > 0 then
		local floor = workspace:Raycast(pos, Vector3.new(0, -(standing + climbed), 0), params)
		pos -= Vector3.new(0, if floor then math.max(0, floor.Distance - standing) else climbed, 0)
	end
	return pos - from
end

-- Fire the wind-up abilities whose time has come (Blink, Shockwave).
local function resolveAbilities(match: MatchContext, now: number)
	for _, c in match:combatants() do
		local pending = c.pendingAbility
		if not pending or now < pending.at then
			continue
		end
		c.pendingAbility = nil
		local root = c.root
		if not c:isValid() or not root or not match:isLive() or c:isStunned(now) or match:carrier() == c then
			continue -- knocked out, stunned, picked up the bomb or play stopped during the wind-up: it fizzles
		end
		if c:isRooted(now) and AB[pending.kind].Breaks then
			continue -- snared during the wind-up: no moving out of it
		end
		local from = root.Position
		if pending.kind == "blink" then
			local B = AB.blink
			local offset = blinkOffset(root, c.humanoid, pending.dir, B, arenaRayParams(match))
			if offset.Magnitude > 0.5 then
				c:hop(now, offset)
				c.dashUntil = now
				c.dashEndPos = nil -- no momentum lunge from a predicted end point
			end
			fx("blink", from, { model = c.model, to = from + offset })
		elseif pending.kind == "shockwave" then
			local S = AB.shockwave
			for _, other in match:combatants() do
				local oroot = other.root
				if other == c or not other:isValid() or not oroot or not match:isEnemy(c, other) or other:isInvulnerable(now) then
					continue
				end
				local off = oroot.Position - from
				local flat = Vector3.new(off.X, 0, off.Z)
				if flat.Magnitude <= S.Radius and math.abs(off.Y) <= S.Height
					and (match:arenaModel().Name ~= "Presses" or not workspace:Raycast(from, off, arenaRayParams(match)))
				then
					local dir = if flat.Magnitude > 0.1 then flat.Unit else (horizontal(root.CFrame.LookVector) or Vector3.new(0, 0, -1))
					match:endSkid(other, now, true)
					other:knockback(now, dir * S.PushSpeed + Vector3.new(0, S.Lift, 0), S.PushTime)
				end
			end
			fx("shockwave", from, { model = c.model, radius = S.Radius })
		else
			Abilities.resolve(match, c, pending, now)
		end
	end
end

-- Use `c`'s dash-slot ability `kind` (not Dash). The caller has checked it may act and isn't carrying.
local function useAbility(match: MatchContext, c: Combatant, kind: string, moveDir: Vector3?, now: number): boolean
	local root = c.root :: BasePart
	local spec = AB[kind]
	if kind == "grapple" then
		-- Hook the first wall or floor along the aim (the client sends the camera's look for Grapple),
		-- pitched at most MaxPitch up or MaxPitchDown down.
		if not c.cooldowns:ready("Dash", now) then
			return false
		end
		local aim = if moveDir and moveDir.Magnitude > 0.01 then moveDir.Unit else root.CFrame.LookVector
		local flatAim = horizontal(aim) or horizontal(root.CFrame.LookVector) or Vector3.new(0, 0, -1)
		local maxPitch = math.rad(spec.MaxPitch)
		local pitch = math.clamp(math.asin(math.clamp(aim.Y, -1, 1)), -math.rad(spec.MaxPitchDown), maxPitch)
		aim = flatAim * math.cos(pitch) + Vector3.new(0, math.sin(pitch), 0)
		local origin = root.Position + Vector3.new(0, 1.5, 0)
		local hit = workspace:Raycast(origin, aim * spec.Range, arenaRayParams(match))
		if hit and hit.Position.Y - root.Position.Y > spec.MaxRise then
			hit = nil -- too high: no hooking onto the dressing above the pitch
		end
		if not hit then
			c.cooldowns:use("Dash", now, spec.MissCooldown)
			c:sendCooldown("Dash", now)
			fx("grappleMiss", origin, { model = c.model, to = origin + aim * spec.Range })
			return false
		end
		if not c.cooldowns:use("Dash", now, spec.Cooldown) then
			return false
		end
		c:sendCooldown("Dash", now)
		match:endSkid(c, now, true)
		local target = hit.Position - aim * 2 + hit.Normal * 1.5 -- stop short, off the surface
		local delta = target - root.Position
		local dist = delta.Magnitude
		if dist < 1 then
			fx("grapple", origin, { model = c.model, to = hit.Position, duration = 0 })
			return true
		end
		local travelDist = if match:arenaModel().Name == "Presses" then travel(match, root.Position, delta.Unit, dist) else dist
		local time = math.min(travelDist / spec.Speed, spec.MaxTime)
		c:knockback(now, delta.Unit * spec.Speed + Vector3.new(0, spec.Lift, 0), time, true)
		c.dashUntil = now + time
		c.dashEndPos = nil -- the reel can be blocked: no momentum lunge from a predicted end point
		Telemetry.dash(c)
		fx("grapple", origin, { model = c.model, to = hit.Position, duration = time })
		return true
	end
	if kind ~= "blink" and kind ~= "shockwave" then
		if not Abilities.use(match, c, kind, moveDir, now) then
			return false
		end
		Telemetry.dash(c)
		return true
	end
	if not c.cooldowns:use("Dash", now, spec.Cooldown) then
		return false
	end
	c:sendCooldown("Dash", now)
	match:endSkid(c, now, true)
	Telemetry.dash(c)
	if kind == "blink" then
		local dir = (moveDir and horizontal(moveDir)) or horizontal(root.CFrame.LookVector) or Vector3.new(0, 0, -1)
		c.pendingAbility = { kind = "blink", at = now + spec.Windup, dir = dir }
		if spec.Windup > 0 then
			fx("blinkStart", root.Position, { model = c.model, windup = spec.Windup })
		end
		return true
	elseif kind == "shockwave" then
		c.pendingAbility = { kind = "shockwave", at = now + spec.Windup, dir = Vector3.zero }
		fx("shockwaveStart", root.Position, { model = c.model, radius = spec.Radius, windup = spec.Windup })
		return true
	end
	return false
end

Abilities.setup({ fx = fx, arenaParams = arenaRayParams, block = block })

-- Take down everything abilities left in this match (it is closing).
function Combat.clearAbilities(match: MatchContext, now: number)
	Abilities.clear(match, now)
end

-- A buffered parry was raised (Match counts it as an action, like a direct one).
Combat.onBufferedParry = nil :: ((c: Combatant) -> ())?

function Combat.step(match: MatchContext, now: number)
	for _, c in match:combatants() do
		if c.parryBufferedUntil > 0 then
			if now > c.parryBufferedUntil or not match:isLive() or not parryAllowed(match, c) then
				c.parryBufferedUntil = 0
			elseif Combat.parry(match, c, now, true) and Combat.onBufferedParry then
				Combat.onBufferedParry(c)
			end
		end
	end
	resolveSwings(match, now)
	resolveAbilities(match, now)
	Abilities.step(match, now)
	checkParryMisses(match, now)
end

-- buffered: a retry of an early press (Combat.step), which must not extend its own buffer.
function Combat.parry(match: MatchContext, c: Combatant, now: number, buffered: boolean?): boolean
	-- Pressing parry while your own window is open is refused, so a refund can't extend a window.
	if not parryAllowed(match, c) or not canAct(match, c, now) or c:isParrying(now) or c:isSlideAirborne(now)
		or c:isKickAirborne(now) -- no parry in the air after a wall kick: land first
		or not c.cooldowns:use("Parry", now, CC.ParryCooldown)
	then
		if c.player and not buffered and match:isLive() and parryAllowed(match, c)
			and not c:isParrying(now) and not c:isWindingUp()
		then
			c.parryBufferedUntil = now + CC.ParryServerBuffer
		end
		return false
	end
	c.parryBufferedUntil = 0
	local window = CC.ParryWindow + CombatRules.parryAllowance(c:ping(), CC.ParryLatencyAllowanceMax)
	match:endSkid(c, now, true) -- a parry plants your feet: it ends the skid
	Abilities.slip(match, c, now) -- a parry breaks a tether
	c.parryUntil = now + window
	c.parryRefunded = false
	Telemetry.parry(c)
	c.parryPending = true -- cleared by a block; otherwise Combat.step applies the miss slow at the window end
	c:sendCooldown("Parry", now)
	fx("parryStart", (c.root :: BasePart).Position, { model = c.model, window = window })
	return true
end

-- `c` just picked up the bomb. If carriers can't parry, an open parry window ends here (no miss
-- penalty), so it can't block a bash or come back if the bomb is dropped again.
function Combat.onPickup(c: Combatant, now: number)
	if (CC.ParryEnabled and CC.CarrierCanParry) or not c:isParrying(now) then
		return
	end
	c.parryUntil = now
	c.parryPending = false
	local pos = c:position()
	if pos then
		fx("parryCancel", pos, { model = c.model })
	end
end

-- Bomb Bash (the carrier's attack, on the swing input): starts a short telegraphed wind-up; Combat.step resolves it.
-- lookDir: aim claimed by the client (nil for bots: use facing).
function Combat.bash(match: MatchContext, c: Combatant, lookDir: Vector3?, now: number): boolean
	if match:carrier() ~= c
		or not canAct(match, c, now)
		or (c:isParrying(now) and not c.parryRefunded)
		or c:isDashing(now) -- e.g. picked the bomb up mid-dash: no bash at dash speed
		or c:isSlideAirborne(now) -- a bash after a wall kick is allowed (the kick's airtime isn't checked)
	then
		return false
	end
	if not c.cooldowns:use("Bash", now, CB.Cooldown) then
		return false
	end
	c:sendCooldown("Bash", now)
	if c:isParrying(now) then
		-- A counter-bash after a block closes the window, as a counter-swing does.
		c.parryUntil = now
		c.parryPending = false
	end
	match:endSkid(c, now, true)
	c:unprotect()
	local root = c.root :: BasePart
	local aim = (lookDir and horizontal(lookDir)) or horizontal(root.CFrame.LookVector) or Vector3.new(0, 0, -1)
	c.swingDir = aim
	c.swingKind = "bash"
	c.swingResolveAt = now + CB.Windup
	-- The shoulder-first lunge; the bash resolves along it.
	local lunge = startLunge(match, c, root.Position, aim, CB.LungeSpeed, CB.LungeDuration, now)
	if lunge <= 0.05 then
		-- Blocked by a wall: no lunge, so stop them anyway (a wall kick's carried momentum would
		-- otherwise move them away from where the bash resolves).
		c:knockback(now, Vector3.zero, 0, true)
	end
	fx("swing", root.Position, { dir = aim, model = c.model, windup = CB.Windup, side = c.side, kind = "bash", lunge = lunge })
	if Combat.onWindup then
		Combat.onWindup(match, c, aim, now)
	end
	return true
end

-- Make `c`'s dash ready now (with all its charges, if the ability in the slot has them), and tell its player.
function Combat.refreshDash(c: Combatant, now: number)
	c.cooldowns:reset("Dash")
	c:sendCooldown("Dash", now)
	local kind = Combat.abilityOf(c)
	if AB[kind] and AB[kind].Charges then
		c.cooldowns:reset(kind)
		c:sendCharges(kind)
	end
end

-- A hammer K.O. by `killer`: its dash is ready again (Config.Combat.DashResetOnKO), unless the ability
-- in that slot opts out (Config.Abilities ResetOnKO).
function Combat.onKO(killer: Combatant, now: number)
	local spec = AB[Combat.abilityOf(killer)]
	if CC.DashResetOnKO and not (spec and spec.ResetOnKO == false) then
		Combat.refreshDash(killer, now)
	end
end

function Combat.dash(match: MatchContext, c: Combatant, moveDir: Vector3?, now: number): boolean
	if not canAct(match, c, now) or c:isKickAirborne(now) or c:isRooted(now) then -- no dash in the air after a wall kick
		return false
	end
	if match:carrier() == c and not CC.CarrierCanDash then
		return false
	end
	local kind = Combat.abilityOf(c)
	if kind ~= "dash" and AB[kind] then
		local used = useAbility(match, c, kind, moveDir, now)
		if used and AB[kind].Breaks then
			Abilities.slip(match, c, now)
		end
		return used
	end
	if not c.cooldowns:use("Dash", now, CC.DashCooldown) then
		return false
	end
	c:sendCooldown("Dash", now)
	match:endSkid(c, now, true) -- the dash takes over from the skid
	Abilities.slip(match, c, now) -- a dash breaks a tether
	c.dashInvulnUntil = now + CC.DashInvulnerability
	c.dashUntil = CombatRules.dashEnd(now, CC.DashInvulnerability, CC.DashDuration)
	Telemetry.dash(c)
	local root = c.root :: BasePart
	local dir = (moveDir and horizontal(moveDir)) or horizontal(root.CFrame.LookVector) or Vector3.new(0, 0, -1)
	-- Where it ends (stopped short of a wall): a momentum swing right after starts its lunge there.
	local length = CC.DashSpeed * CC.DashDuration
	local distance = travel(match, root.Position, dir, length)
	c.dashEndPos = root.Position + dir * distance
	local blocked = match:arenaModel().Name == "Presses" and distance < length
	c:knockback(now, dir * CC.DashSpeed, if blocked then distance / CC.DashSpeed else CC.DashDuration, blocked)
	fx("dash", root.Position, { model = c.model })
	return true
end

return Combat
