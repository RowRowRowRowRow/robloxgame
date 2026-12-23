--!strict
-- Simple server-side bots: fill empty slots so matches work with 1 human.
-- Deliberately beatable; they exist for testing and low-population servers.
-- Human-like (Config.Bots): each bot has a skill; reactions take human time and vary; they lapse,
-- misaim, misjudge reach, dodge the wrong way and guess-parry; paths wander, they weave near enemies,
-- hop, and dash to chase the carrier.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local CombatRules = require(Shared.Rules.CombatRules)
local PressRules = require(Shared.Rules.PressRules)
local PressSurface = require(Shared.PressSurface)
local AbilityMotion = require(Shared.AbilityMotion)
local BotRules = require(Shared.Rules.BotRules)
local MovementRules = require(Shared.Rules.MovementRules)
local Net = require(Shared.Net)
local Combatant = require(script.Parent.Combatant)
local Combat = require(script.Parent.Combat)

local Telemetry = require(script.Parent.Telemetry)
local CueRemote = Net.event("Fx_Cue")

type Skid = {
	root: BasePart,
	attachment: Attachment,
	constraint: LinearVelocity,
	speed: number,
	dir: MovementRules.Dir,
	lastStepAt: number,
}

type Combatant = Combatant.Combatant

type Brain = {
	role: BotRules.Role?, -- this round's job (team modes); nil until dealt
	skill: number, -- 0 clumsy .. 1 sharp, rolled at spawn
	wanderSide: number, -- current sideways drift of the path, studs
	wanderAt: number, -- when to pick a new drift
	strafeSign: number, -- weaving direction near an enemy (+1 / -1)
	strafeAt: number, -- when to switch it
	reachGuess: number, -- the reach this bot believes it has against its current target
	reachAt: number, -- when to judge it again
	moveTarget: Vector3?,
	opening: Vector3?,
	openingRound: number?,
	diversion: { Vector3 }?, -- points still to pass on the way to the goal
	carryingSince: number?,
	progressPos: Vector3?,
	progressAt: number?,
	recoverUntil: number?,
	escape: Vector3?,
	-- Steering (2026-12-12): the bot walks along `heading`, turned toward moveTarget every frame by
	-- at most turnRate rad/s (curves and overshoot instead of instant turns), and stands still until
	-- hesitateUntil (a beat to take in a new goal, or a moment's doubt).
	heading: Vector3,
	turnRate: number,
	steerAt: number,
	hesitateUntil: number,
	lastWant: Vector3?,
	swayPhase: number, -- a slow left-right sway of the heading: nobody runs a perfectly straight line
	swayPeriod: number,
	skid: Skid?,
	nextThink: number,
	targetId: string?,
	reactAt: number,
	bashReactAt: number?,
	-- Wind-ups aimed at us, each answered at its own reaction time if that same swing is still coming.
	reactions: { Reaction },
	-- After a successful parry: swing back at this attacker at counterAt.
	counterAt: number?,
	counterTarget: Combatant?,
}

type Reaction = { at: number, attacker: Combatant, swingAt: number }

local Bots = {}

local brains: { [Combatant]: Brain } = {}
local counter = 0
local round = 0 -- kick-offs so far: rotates which bot guards
local freeSince: number? = nil -- since when the bomb has been there for the taking (nil: held or away)
local rng = Random.new()

-- One finished rig per colour, kept out of the world and copied for every bot body. Building a rig from a description
-- takes the server several times longer than copying one, and a match start or a goal reset needs several at once.
local rigs: { [string]: Model } = {}

-- Bots wear no layered clothing and are never rescaled, so what a rig carries for those (WrapTargets, and the original
-- size and position of every part and attachment) would only be more to send to every phone on each respawn.
local function trim(model: Model)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.AutomaticScalingEnabled = false -- before the originals go: it would write them back
	end
	for _, d in model:GetDescendants() do
		if d:IsA("WrapTarget") or (d:IsA("Vector3Value") and (d.Name == "OriginalSize" or d.Name == "OriginalPosition")) then
			d:Destroy()
		end
	end
end

local function buildModel(color: Color3): Model?
	local key = color:ToHex()
	if rigs[key] then
		return rigs[key]:Clone()
	end
	local desc = Instance.new("HumanoidDescription")
	desc.HeadColor = color
	desc.TorsoColor = color
	desc.LeftArmColor = color
	desc.RightArmColor = color
	desc.LeftLegColor = color:Lerp(Color3.new(0, 0, 0), 0.4)
	desc.RightLegColor = color:Lerp(Color3.new(0, 0, 0), 0.4)
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if not ok then
		warn("[Bots] could not build rig:", model)
		return nil
	end
	trim(model :: Model)
	rigs[key] = model :: Model
	return (model :: Model):Clone()
end

-- Build a fresh body for `c` in `folder` and bind it.
local function giveBody(c: Combatant, folder: Folder)
	local model = buildModel(c.color)
	if not model then
		return
	end
	model.Name = c.name
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
		humanoid.BreakJointsOnDeath = false
	end
	-- Hammer, armour and tags go on before the body enters the world: afterwards each of those hundreds of changes
	-- is also a physics and replication update.
	c:attach(model)
	model.Parent = folder
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root:SetNetworkOwner(nil) -- server simulates bots so it can apply knockback directly
	end
end

-- Give any combatant a bot body (the practice dummy uses this). Yields while the rig builds.
Bots.giveBody = giveBody

local names = table.clone(Config.Bots.Names)
rng:Shuffle(names)
local nameAt = 0
local levels: { [string]: number } = {}

-- A name nobody in the server has, and the level that goes with it on the name tag.
local function persona(): (string, number)
	local taken: { [string]: boolean } = {}
	for c in brains do
		taken[string.lower(c.name)] = true
	end
	for _, player in Players:GetPlayers() do
		taken[string.lower(player.Name)], taken[string.lower(player.DisplayName)] = true, true
	end
	local name, at = BotRules.pickName(names, nameAt, taken)
	nameAt = at
	levels[name] = levels[name] or BotRules.level(Config.Bots.Level, rng:NextNumber())
	return name, levels[name]
end

function Bots.spawn(folder: Folder, side: string, color: Color3): Combatant
	counter += 1
	local name, level = persona()
	local c = Combatant.new("B" .. counter, name, nil, side, color)
	c.level = level
	giveBody(c, folder)
	local B = Config.Bots
	brains[c] = {
		skill = rng:NextNumber(B.Skill[1], B.Skill[2]),
		wanderSide = 0,
		wanderAt = 0,
		strafeSign = if rng:NextNumber() < 0.5 then -1 else 1,
		strafeAt = 0,
		reachGuess = Config.Bots.SwingRange,
		reachAt = 0,
		nextThink = 0,
		targetId = nil,
		reactAt = 0,
		reactions = {},
		heading = Vector3.zero,
		turnRate = 0,
		steerAt = 0,
		hesitateUntil = 0,
		swayPhase = rng:NextNumber(0, 2 * math.pi),
		swayPeriod = rng:NextNumber(B.SwayPeriod[1], B.SwayPeriod[2]),
	}
	local brain = brains[c]
	brain.turnRate = BotRules.bySkill(B.TurnRate, brain.skill) * rng:NextNumber(0.85, 1.15)
	return c
end

local function clearSkidDriver(brain: Brain?)
	local skid = brain and brain.skid
	if brain and skid then
		skid.constraint:Destroy()
		skid.attachment:Destroy()
		brain.skid = nil
	end
end

-- Replace a dead bot's body with a new one (players are respawned by Roblox instead).
function Bots.respawn(c: Combatant, folder: Folder)
	clearSkidDriver(brains[c])
	if c.model then
		c.model:Destroy()
	end
	giveBody(c, folder)
	local brain = brains[c]
	if brain then
		brain.progressPos, brain.escape, brain.opening = nil, nil, nil
		brain.moveTarget = nil
		brain.heading = Vector3.zero -- a new body starts fresh
		brain.lastWant = nil
		brain.targetId = nil
		brain.reactions = {}
		brain.counterAt, brain.counterTarget = nil, nil
	end
end

function Bots.despawn(c: Combatant)
	clearSkidDriver(brains[c])
	brains[c] = nil
	if c.model then
		c.model:Destroy()
	end
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- A standard normal draw (Box-Muller).
local function gaussian(): number
	local u1 = math.max(rng:NextNumber(), 1e-9)
	return math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * rng:NextNumber())
end

-- How long this bot takes to react to something it sees.
local function reactionDelay(brain: Brain): number
	return BotRules.reactionDelay(brain.skill, gaussian(), Config.Bots)
end

-- A skill-scaled chance (Config gives the skill-1 value).
local function chance(brain: Brain, base: number): number
	return BotRules.scaledChance(base, brain.skill, Config.Bots.LowSkillFactor)
end

-- `dir` turned by this bot's aim error.
local function misaim(brain: Brain, dir: Vector3): Vector3
	local r = BotRules.rotateFlat(dir, gaussian() * BotRules.bySkill(Config.Bots.AimError, brain.skill))
	return Vector3.new(r.X, r.Y, r.Z)
end

-- The nearest goal `c` can score in: any but their own team's (any at all in free-for-all).
local function goalFor(match: any, c: Combatant, pos: Vector3): Vector3
	local best: Vector3 = match.pitch.centre
	local bestDist = math.huge
	for owner, box in match.pitch.goals do
		if match.mode ~= "FFA" and owner == c.side then
			continue
		end
		local d = flat(box.center - pos).Magnitude
		if d < bestDist then
			best, bestDist = box.center, d
		end
	end
	return best
end

-- The goal `c`'s own team defends (nil in free-for-all).
local function ownGoal(match: any, c: Combatant): Vector3?
	local pad = if match.mode ~= "FFA" then match.pitch.goals[c.side] else nil
	return if pad then pad.center else nil
end

-- A kick-off (match start, or everyone back after a goal): the next think deals the roles again.
function Bots.newRound()
	round += 1
	freeSince = nil
	for _, brain in brains do
		brain.role = nil
		brain.opening, brain.progressPos, brain.escape = nil, nil, nil
	end
end

-- Deal this round's roles to every bot on `c`'s team.
local function dealRoles(match: any, c: Combatant)
	local team: { Brain } = {}
	local humans = 0
	for _, other in match:combatants() do
		if other.side == c.side then
			if other.player then
				humans += 1
			elseif brains[other] then
				table.insert(team, brains[other])
			end
		end
	end
	for i, role in BotRules.roles(#team, humans, round) do
		team[i].role = role
	end
end

-- Where a defender or support bot goes instead of chasing the play, or nil to act like an attacker.
local function rolePost(match: any, c: Combatant, brain: Brain, pos: Vector3, carrier: Combatant?, enemy: Combatant?, t: number): Vector3?
	local B = Config.Bots
	local home = ownGoal(match, c)
	if not B.Roles or not home or carrier == c then
		return nil
	end
	if not brain.role then
		dealRoles(match, c)
	end
	if brain.role == "attack" then
		return nil
	end
	local holder = if carrier then carrier:position() else nil
	local ball: Vector3 = holder
		or (if match.bomb.state == "Respawning" then match.pitch.centre else match.bombPart.Position)
	local ballHome = flat(ball - home).Magnitude
	local theirs = carrier ~= nil and match:isEnemy(c, carrier)
	if brain.role == "defend" then
		local epos = if enemy then enemy:position() else nil
		local intruder = epos ~= nil and flat(epos - home).Magnitude <= B.EngageRadius
		if ballHome <= B.EngageRadius and (theirs or carrier == nil) then
			return nil -- the play is at our goal: fight for it
		end
		if freeSince and BotRules.guardLeaves(t - freeSince, B.GuardPatience) then
			return nil
		end
		if intruder and flat((epos :: Vector3) - pos).Magnitude <= B.SwingRange * B.GuardChase then
			return epos
		end
		local p = BotRules.toward(home, ball, B.GuardDistance)
		return Vector3.new(p.X, pos.Y, p.Z)
	end
	-- Support.
	if theirs and holder then
		-- Cut the carrier off on its way to our goal instead of trailing it. Close by, just attack.
		if flat(holder - pos).Magnitude <= B.SwingRange then
			return nil
		end
		local p = BotRules.toward(holder, goalFor(match, carrier :: Combatant, holder), B.InterceptLead)
		return Vector3.new(p.X, pos.Y, p.Z)
	elseif carrier == nil and flat(ball - pos).Magnitude > B.SupportGrab then
		local p = BotRules.toward(ball, home, B.SupportDistance)
		-- At its spot and nobody has taken the bomb: go and get it.
		if flat(Vector3.new(p.X, pos.Y, p.Z) - pos).Magnitude > B.SupportArrive then
			return Vector3.new(p.X, pos.Y, p.Z)
		end
	end
	return nil
end

local origin = Config.Halls.Presses.origin
local function visible(match: any, from: Vector3, to: Vector3): boolean
	return not match.pitch or not match.pitch.graph or PressRules.clear(Config.Presses, from - origin, to - origin, 0)
end

local function safe(pos: Vector3, offset: Vector3): boolean
	return PressRules.safe(Config.Presses, pos - origin, pos + offset - origin)
end

local function route(match: any, brain: Brain, pos: Vector3, target: Vector3, t: number): Vector3
	local graph, p = match.pitch.graph, Config.Presses
	if brain.openingRound ~= round then
		brain.openingRound = round
		local via = PressRules.opening(p, pos - origin, brain.role, round)
		brain.opening = if via then origin + Vector3.new(via.X, via.Y, via.Z) else nil
	end
	if brain.opening then
		if match.bomb.state ~= "AtCentre" or flat(brain.opening - pos).Magnitude <= p.LookAhead then
			brain.opening = nil
		else
			target = brain.opening
		end
	end
	if brain.escape and t < (brain.recoverUntil or 0) then
		target = brain.escape
	elseif not brain.progressPos or flat(pos - brain.progressPos).Magnitude >= p.StallTravel
		or flat(target - pos).Magnitude < Config.Bots.ArriveDistance then
		brain.progressPos, brain.progressAt = pos, t
	elseif t - (brain.progressAt or t) >= p.StallTime then
		-- A shove into a corner or a crowd: back out toward a clear node,
		-- release the opening assignment and replan after the sidestep.
		local n = PressRules.escape(graph, pos - origin, p.LookAhead)
		if n then
			target = origin + Vector3.new(n.X, n.Y, n.Z)
		end
		brain.diversion = nil
		brain.escape, brain.recoverUntil = target, t + p.RecoveryTime
		brain.progressPos, brain.opening, brain.hesitateUntil = nil, nil, 0
		brain.heading = Vector3.zero
	end
	local n = PressRules.waypoint(graph, pos - origin, target - origin)
	return origin + Vector3.new(n.X, n.Y, n.Z)
end

local function carrierRoute(match: any, brain: Brain, pos: Vector3, goal: Vector3, enemy: Combatant?, t: number): Vector3
	local p = Config.Presses
	if brain.carryingSince ~= match.bomb.carryStartedAt then
		brain.carryingSince = match.bomb.carryStartedAt
		brain.diversion = nil
		local threat = if enemy then enemy:position() else nil
		if threat and flat(threat - pos).Magnitude <= p.DetourThreat then
			local n = PressRules.diversion(p, pos - origin, threat - origin, goal - origin,
				rng:NextNumber(), rng:NextNumber(), match.bomb:fuseAt(t),
				Config.Movement.WalkSpeed * Config.Movement.CarrierSpeedMultiplier)
			if n then
				local via = {}
				for i, v in n do
					via[i] = origin + Vector3.new(v.X, v.Y, v.Z)
				end
				brain.diversion = via
			end
		end
	end
	local via = brain.diversion
	if via and flat(via[1] - pos).Magnitude < p.LookAhead then
		table.remove(via, 1)
	end
	if via and (#via == 0 or match.bomb:fuseAt(t) <= p.FuseReserve) then
		brain.diversion, via = nil, nil
	end
	return if via then via[1] else goal
end

-- weave: an enemy to weave sideways against while walking (nil: just a wandering path).
local function moveTo(match: any, brain: Brain, _humanoid: Humanoid, pos: Vector3, target: Vector3, t: number?, weave: Vector3?)
	local pitch = match.pitch
	if pitch.graph then
		target = route(match, brain, pos, pitch.clamp(target), t or brain.steerAt)
	end
	local planned = target
	if t then
		local B = Config.Bots
		local side = 0
		if weave and flat(weave - pos).Magnitude <= B.StrafeRange then
			-- Near an enemy: weave left and right instead of walking a straight line at it.
			if t >= brain.strafeAt then
				brain.strafeSign = -brain.strafeSign
				brain.strafeAt = t + rng:NextNumber(B.StrafeSwitch[1], B.StrafeSwitch[2])
			end
			side = brain.strafeSign * B.StrafeAmplitude
		elseif flat(target - pos).Magnitude > B.WanderMinDistance then
			-- Far away: a path that drifts a little, like someone steering with a thumb or a mouse.
			if t >= brain.wanderAt then
				brain.wanderSide = rng:NextNumber(-B.WanderRadius, B.WanderRadius)
				brain.wanderAt = t + rng:NextNumber(B.WanderInterval[1], B.WanderInterval[2])
			end
			side = brain.wanderSide
		end
		if side ~= 0 then
			local p = BotRules.sidestep(pos, target, side)
			target = Vector3.new(p.X, target.Y, p.Z)
			if pitch.clamp then
				target = pitch.clamp(target)
			end
		end
	end
	if pitch.graph and (not safe(pos, target - pos) or flat(planned - pos).Magnitude < Config.Bots.SwayMinDistance) then
		target = planned
	end
	if pitch.plusHalfWidth and pitch.plusHalfLength then
		local waypoint = BotRules.plusWaypoint(pitch.centre, pitch.plusHalfWidth, pitch.plusHalfLength, pos, pitch.clamp(target))
		target = Vector3.new(waypoint.X, pos.Y, waypoint.Z)
	end
	local moveTarget = Vector3.new(target.X, pos.Y, target.Z)
	brain.moveTarget = moveTarget
	-- A new goal in a very different direction: a beat to take it in, as a player would (and now
	-- and then a moment's doubt on the way). Steering (steer) does the walking.
	if t then
		local B = Config.Bots
		local want = flat(moveTarget - pos)
		local last = brain.lastWant
		if want.Magnitude > 1e-3 then
			if last and last.Magnitude > 1e-3 and want.Unit:Dot(last.Unit) < math.cos(B.HesitateTurn)
				and rng:NextNumber() < BotRules.bySkill(B.HesitateChance, brain.skill)
			then
				brain.hesitateUntil = t + reactionDelay(brain) * B.HesitateScale
			elseif rng:NextNumber() < B.DoubtChance then
				brain.hesitateUntil = t + rng:NextNumber(B.Doubt[1], B.Doubt[2])
			end
			brain.lastWant = want
		end
	end
end

-- Walk along the bot's heading, turned toward its move target by at most its turn rate. Every
-- frame (Bots.think), except while it skids (the skid driver steers) or stands still.
local function steer(match: any, c: Combatant, brain: Brain, humanoid: Humanoid, t: number)
	local dt = math.clamp(t - brain.steerAt, 0, 0.25)
	brain.steerAt = t
	local pos = c:position()
	local target = brain.moveTarget
	if not pos or not target or t < brain.hesitateUntil then
		humanoid:Move(Vector3.zero)
		return
	end
	local want = flat(target - pos)
	if want.Magnitude < (if match.pitch.graph then Config.Presses.WaypointRadius else Config.Bots.ArriveDistance) then
		humanoid:Move(Vector3.zero)
		return
	end
	if want.Magnitude > Config.Bots.SwayMinDistance then
		local sway = Config.Bots.SwayAngle * math.sin(brain.swayPhase + 2 * math.pi * t / brain.swayPeriod)
		local r = BotRules.rotateFlat(want, sway)
		want = Vector3.new(r.X, 0, r.Z)
	end
	-- Close in, aim straight at it (a limited turn could circle a small goal ring forever).
	local maxTurn = if want.Magnitude < Config.Bots.SnapDistance then math.pi else brain.turnRate * dt
	local h = BotRules.steer(brain.heading, want, maxTurn)
	brain.heading = Vector3.new(h.X, 0, h.Z)
	if match.pitch.graph and not safe(pos, brain.heading * Config.Presses.LookAhead) then
		local direct = flat(target - pos).Unit
		brain.heading = if safe(pos, direct * math.min(Config.Presses.LookAhead, want.Magnitude)) then direct else Vector3.zero
	end
	humanoid:Move(brain.heading)
end

local function stepSkid(match: any, c: Combatant, brain: Brain, t: number)
	local skid = brain.skid
	if not skid then
		return
	end
	local root = skid.root
	if not c:isSkidding(t) or not match:isLive() or not c:isValid() or c:isStunned(t)
		or c.root ~= root or root.Anchored or skid.constraint.Parent ~= root
		or root:FindFirstChild("KnockbackVelocity") or match:carrier() == c
	then
		clearSkidDriver(brain)
		match:endSkid(c, t, true)
		return
	end

	local target = brain.moveTarget
	local offset = if target then flat(target - root.Position) else Vector3.zero
	local wantDir = if offset.Magnitude > 0 then offset.Unit else nil
	local cfg = Config.Skid
	local dt = t - skid.lastStepAt
	local oiled = c.humanoid and AbilityMotion.slickUnder(root, c.humanoid, c.side) -- as client/SkidClient
	skid.speed, skid.dir = MovementRules.skidStep(skid.speed, skid.dir, wantDir, dt, false, cfg, nil,
		if oiled then Config.Abilities.slick.Grip else nil)
	skid.lastStepAt = t
	if MovementRules.skidOver(skid.speed, t - c.skidStartedAt, cfg)
		or (match.pitch.graph and (offset.Magnitude < Config.Bots.SnapDistance
			or not safe(root.Position, Vector3.new(skid.dir.X, 0, skid.dir.Z) * Config.Presses.LookAhead))) then
		clearSkidDriver(brain)
		match:endSkid(c, t, true)
	else
		skid.constraint.PlaneVelocity = Vector2.new(skid.dir.X * skid.speed, skid.dir.Z * skid.speed)
		if match.pitch.graph and c.humanoid then
			PressSurface.skid(root, c.humanoid, skid.constraint.PlaneVelocity, dt)
		end
	end
end

-- Match.playerSkid is a player remote handler. Use the same Combatant transition locally.
local function tryStartSkid(c: Combatant, brain: Brain, pos: Vector3, isCarrier: boolean, t: number)
	local root, target = c.root, brain.moveTarget
	if not root or not target or c.skidUntil > 0 or root.Anchored or root:FindFirstChild("KnockbackVelocity")
		or c:isSkidBlocked(t) or c:isWindingUp() or c:isRecovering(t) or c:isParryLocked(t) or c:isParrying(t)
	then
		return
	end

	local cfg = Config.Skid
	local velocity = flat(root.AssemblyLinearVelocity)
	local offset = flat(target - pos)
	local speed, distance = velocity.Magnitude, offset.Magnitude
	local alignment = if speed > 0 and distance > 0 then velocity.Unit:Dot(offset.Unit) else -1
	if not BotRules.shouldSkid(
		isCarrier, c.cooldowns:ready("Skid", t), speed, distance, alignment, rng:NextNumber(), cfg.MinEntrySpeed, Config.Bots
	) then
		return
	end

	local entry, boosted = MovementRules.skidEntry(speed, c.cooldowns:ready("SkidBoost", t), false, cfg)
	if not entry then
		return
	end
	local dir = velocity.Unit
	local attachment = Instance.new("Attachment")
	attachment.Name = "SkidAttachment"
	attachment.Parent = root
	local constraint = Instance.new("LinearVelocity")
	constraint.Name = "SkidVelocity"
	constraint.Attachment0 = attachment
	constraint.RelativeTo = Enum.ActuatorRelativeTo.World
	constraint.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	constraint.PrimaryTangentAxis = Vector3.xAxis
	constraint.SecondaryTangentAxis = Vector3.zAxis
	constraint.PlaneVelocity = Vector2.new(dir.X * entry, dir.Z * entry)
	constraint.MaxForce = math.huge
	constraint.Parent = root
	brain.skid = {
		root = root,
		attachment = attachment,
		constraint = constraint,
		speed = entry,
		dir = { X = dir.X, Z = dir.Z },
		lastStepAt = t,
	}

	c:startGroundSkid(t, false)
	if boosted then
		c.cooldowns:use("SkidBoost", t, cfg.BoostCooldown)
	end
	Telemetry.skid(c)
	CueRemote:FireAllClients("skid", pos, { model = c.model, active = true })
end

local function nearestEnemy(match: any, c: Combatant, from: Vector3, observer: Vector3?): (Combatant?, number)
	local best: Combatant? = nil
	local bestDist = math.huge
	for _, other in match:combatants() do
		if other ~= c and other:isValid() and match:isEnemy(c, other) then
			local p = other:position()
			if p then
				local d = flat(p - from).Magnitude
				if d < bestDist and visible(match, observer or from, p) then
					best, bestDist = other, d
				end
			end
		end
	end
	return best, bestDist
end

-- Swing at `target` once it has been in range, roughly in front of us, for a human-ish reaction time.
local function trySwingAt(match: any, c: Combatant, brain: Brain, target: Combatant?, t: number)
	if not target then
		brain.targetId = nil
		return
	end
	local pos, tpos, root = c:position(), target:position(), c.root
	if not pos or not tpos or not root then
		return
	end
	local offset = flat(tpos - pos)
	-- A new target: see it, react, and judge the reach (sometimes too long: a whiff).
	local lungeMax = Config.Combat.MomentumLungeSpeed * Config.Combat.MomentumLungeDuration
	if brain.targetId ~= target.id then
		if offset.Magnitude > Config.Bots.SwingRange + 3 + lungeMax or offset.Magnitude < 1e-3 then
			brain.targetId = nil
			return
		end
		brain.targetId = target.id
		brain.reactAt = t + reactionDelay(brain)
		brain.reachGuess = Config.Bots.SwingRange + gaussian() * BotRules.bySkill(Config.Bots.RangeError, brain.skill)
		brain.reachAt = t + rng:NextNumber(0.6, 1.2)
		return
	end
	-- Out of a skid or a dash the swing lunges (Combat.swing), so it reaches further.
	local CC = Config.Combat
	local momentum = CombatRules.hasMomentum(c:isSkidding(t), t, c.skidEndedAt, c.dashUntil, CC.MomentumGrace)
	local reach = brain.reachGuess + (if momentum then CC.MomentumLungeSpeed * CC.MomentumLungeDuration else 0)
	if offset.Magnitude > reach or offset.Magnitude < 1e-3 then
		if offset.Magnitude > Config.Bots.SwingRange + 3 + CC.MomentumLungeSpeed * CC.MomentumLungeDuration then
			brain.targetId = nil
		elseif t >= brain.reachAt then
			-- Judge the distance again (a short guess must not stop it swinging for good).
			brain.reachGuess = Config.Bots.SwingRange + gaussian() * BotRules.bySkill(Config.Bots.RangeError, brain.skill)
			brain.reachAt = t + rng:NextNumber(0.6, 1.2)
		end
		return
	end
	local facing = flat(root.CFrame.LookVector)
	local inFront = facing.Magnitude > 1e-3 and facing.Unit:Dot(offset.Unit) >= math.cos(Config.Bots.AttackAngle)
	if t >= brain.reactAt and inFront and not target:isInvulnerable(t) then
		if Combat.swing(match, c, misaim(brain, offset.Unit), t) then
			-- Next swing at this target needs a fresh look.
			brain.targetId = nil
		end
	end
end

-- The nearest enemy in swing range that's visibly punishable (stunned after a parry, recovering
-- from a whiff, locked out or slowed by a missed parry). Others are handled by the normal targeting below.
local function punishTarget(match: any, c: Combatant, from: Vector3, t: number): Combatant?
	local best: Combatant? = nil
	local bestDist = Config.Bots.SwingRange
	for _, other in match:combatants() do
		if other == c or not match:isEnemy(c, other) or other:isInvulnerable(t) then
			continue
		end
		if not (other:isStunned(t) or other:isRecovering(t) or other:isParryLocked(t) or other:isParrySlowed(t)) then
			continue
		end
		local p = other:position()
		local d = if p then flat(p - from).Magnitude else math.huge
		if p and d <= bestDist and visible(match, from, p) then
			best, bestDist = other, d
		end
	end
	return best
end

-- An enemy started a wind-up: every bot inside its (slightly widened) locked cone schedules a reaction.
Combat.onWindup = function(match: any, attacker: Combatant, aim: Vector3, t: number)
	local apos = attacker:position()
	if not apos then
		return
	end
	local bash = attacker.swingKind == "bash"
	-- A lunging strike (a bash, or a hammer swing with momentum) reaches its lunge plus its cone.
	local from, to = attacker.swingFrom, attacker.swingOrigin
	local reach = (if bash then Config.Bash.Range else Config.Combat.SwingRange) + Config.Bots.DefendRangeMargin
	local halfAngle = if bash then Config.Bash.HalfAngle else Config.Combat.SwingHalfAngle
	-- A player's hammer aim has a pitch: a swing aimed over a bot's head isn't a threat (widened a little).
	local vPitch = if bash then nil else attacker.swingPitch
	local vHalf = Config.Combat.SwingVerticalHalfAngle + math.rad(10)
	for _, c in match:combatants() do
		local brain = brains[c]
		if c.player or not brain or c == attacker or not match:isEnemy(attacker, c) then
			continue
		end
		local pos = c:position()
		local slamAt = if attacker.swingKind == "slam" then to else nil
		local threatened = pos ~= nil
			and (if slamAt
				then CombatRules.inSlamRadius(slamAt, pos :: Vector3, attacker.slamRadius + Config.Bots.DefendRangeMargin, Config.Combat.SlamHeight)
			elseif from and to
				then CombatRules.lungeConeOrigin(from, to, aim, pos :: Vector3, reach, halfAngle, vPitch, vHalf, Config.Combat.SwingBodyHalfHeight) ~= nil
				else CombatRules.inSwingCone(apos, aim, pos :: Vector3, reach, halfAngle, vPitch, vHalf, Config.Combat.SwingBodyHalfHeight))
		if threatened and pos and visible(match, pos, apos) then
			if rng:NextNumber() < BotRules.bySkill(Config.Bots.LapseChance, brain.skill) then
				continue -- didn't see it coming
			end
			-- A slam's wind-up is long: parry near its end, not the moment it starts (the parry
			-- window would run out first). Aim for the middle of the window at the impact.
			local at = t + reactionDelay(brain)
			if slamAt then
				at = math.max(at, attacker.swingResolveAt - Config.Combat.ParryWindow * 0.5)
			end
			table.insert(brain.reactions, {
				at = at,
				attacker = attacker,
				swingAt = attacker.swingResolveAt,
			})
		end
	end
end

-- Answer one wind-up: parry (ParryChance), else dash sideways out of the cone (DodgeChance), else nothing.
-- A carrier can do neither (by default): it bashes the attacker instead, which lands first and cancels
-- the swing if the attacker is in reach.
local function react(match: any, c: Combatant, brain: Brain, attacker: Combatant, t: number)
	if match:carrier() == c then
		local pos, apos = c:position(), attacker:position()
		-- Only at an attacker the bash can reach (its cone plus its lunge, measured flat like the bash
		-- itself): a hammer can now threaten from twice that.
		local bashReach = Config.Bash.Range + Config.Bash.LungeSpeed * Config.Bash.LungeDuration
		if pos and apos and flat(apos - pos).Magnitude <= bashReach and rng:NextNumber() < chance(brain, Config.Bots.ParryChance)
			and Combat.bash(match, c, misaim(brain, flat(apos - pos)), t)
		then
			return
		end
		-- Bash not available: a carrier may still parry if the switches allow it (Combat.parry
		-- checks); it can't dash.
		Combat.parry(match, c, t)
		return
	end
	-- A parry roll that fails on cooldown falls through to the dodge roll.
	if rng:NextNumber() < chance(brain, Config.Bots.ParryChance) and Combat.parry(match, c, t) then
		return
	end
	if rng:NextNumber() >= chance(brain, Config.Bots.DodgeChance) then
		return
	end
	local pos, apos = c:position(), attacker:position()
	if not pos or not apos then
		return
	end
	local aim = attacker.swingDir
	local side = Vector3.new(-aim.Z, 0, aim.X)
	local offset = (pos - apos):Dot(side)
	local sign = if math.abs(offset) > 0.1 then math.sign(offset) else (if rng:NextNumber() < 0.5 then -1 else 1)
	if rng:NextNumber() < BotRules.bySkill(Config.Bots.WrongDodgeChance, brain.skill) then
		sign = -sign -- panicked the wrong way
	end
	local dir = side * sign
	if match.pitch and match.pitch.graph then
		local delta = dir * (Config.Combat.DashSpeed * Config.Combat.DashDuration)
		if not safe(pos, delta) then
			if not safe(pos, -delta) then
				return
			end
			dir = -dir
		end
	end
	Combat.dash(match, c, dir, t)
end

-- Answer every pending wind-up whose reaction time has come, each against its own attacker.
-- Runs every frame so the reaction time isn't rounded up to the think interval.
local function defend(match: any, c: Combatant, brain: Brain, t: number)
	local list = brain.reactions
	local i = 1
	while i <= #list do
		local r = list[i]
		if t < r.at then
			i += 1
			continue
		end
		-- Skip a swing that already resolved or was cancelled (a new one has a new resolve time).
		if r.attacker.swingResolveAt ~= r.swingAt then
			table.remove(list, i)
		elseif c:isStunned(t) then
			-- Like a human mashing the key: try again the moment the stun ends.
			r.at = c.stunnedUntil
			i += 1
		else
			table.remove(list, i)
			local pos, apos = c:position(), r.attacker:position()
			if pos and apos and visible(match, pos, apos) then
				react(match, c, brain, r.attacker, t)
			end
		end
	end
end

-- A bot's parry blocked a swing: like a human, counter straight away instead of waiting for a think tick.
Combat.onParried = function(_match: any, parrier: Combatant, attacker: Combatant, t: number)
	local brain = brains[parrier]
	if parrier.player or not brain or rng:NextNumber() >= chance(brain, Config.Bots.CounterChance) then
		return
	end
	brain.counterAt = t + reactionDelay(brain)
	brain.counterTarget = attacker
end

-- Fire a due counter-swing at the attacker's current position. Combat.swing refuses it if the bot
-- can't act (winding up, recovering, carrying, stunned); then it's simply skipped.
local function counterAttack(match: any, c: Combatant, brain: Brain, t: number)
	local at, target = brain.counterAt, brain.counterTarget
	if not at or t < at then
		return
	end
	brain.counterAt, brain.counterTarget = nil, nil
	local pos, tpos = c:position(), target and target:position()
	if target and target:isValid() and pos and tpos and visible(match, pos, tpos) and flat(tpos - pos).Magnitude > 1e-3 then
		Combat.swing(match, c, misaim(brain, flat(tpos - pos).Unit), t)
	end
end

-- Testing knob: blind parry spam when an enemy is close and parry is ready.
local function maybeSpamParry(match: any, c: Combatant, enemyDist: number, t: number)
	local spam = Config.Bots.ParrySpamChance
	if spam <= 0 or enemyDist > Config.Combat.SwingRange + Config.Bots.DefendRangeMargin then
		return
	end
	if c.cooldowns:ready("Parry", t) and rng:NextNumber() < spam then
		Combat.parry(match, c, t)
	end
end

-- The nearest enemy within Bots.BashRange and Bots.BashAngle of the bot's facing.
local function bashTarget(match: any, c: Combatant, pos: Vector3): Vector3?
	local root = c.root
	local look = if root then flat(root.CFrame.LookVector) else Vector3.zero
	if look.Magnitude < 1e-3 then
		return nil
	end
	local best: Vector3? = nil
	local bestDist = Config.Bots.BashRange
	for _, other in match:combatants() do
		local p = if other ~= c and other:isValid() and match:isEnemy(c, other) then other:position() else nil
		local to = if p then flat(p - pos) else Vector3.zero
		local d = to.Magnitude
		if p and d > 0 and d <= bestDist and look.Unit:Dot(to.Unit) >= math.cos(Config.Bots.BashAngle) and visible(match, pos, p) then
			best, bestDist = p, d
		end
	end
	return best
end

-- A carrier with an enemy close in front of it shoves it away with Bomb Bash, after a human-ish
-- reaction delay. Enemies behind are outrun, not bashed.
local function maybeBash(match: any, c: Combatant, brain: Brain, pos: Vector3, t: number)
	local epos = bashTarget(match, c, pos)
	if not epos or not c.cooldowns:ready("Bash", t) then
		brain.bashReactAt = nil
		return
	end
	local reactAt = brain.bashReactAt
	if not reactAt then
		brain.bashReactAt = t + reactionDelay(brain)
	elseif t >= reactAt then
		brain.bashReactAt = nil
		Combat.bash(match, c, misaim(brain, flat(epos - pos)), t)
	end
end

-- A guess: an enemy is close and squared up, so parry before seeing any wind-up. Usually wrong,
-- and the missed parry costs (as it does a human who guesses).
local function maybePanicParry(match: any, c: Combatant, brain: Brain, enemy: Combatant?, enemyDist: number, dt: number, t: number)
	if not enemy or match:carrier() == c or enemyDist > Config.Combat.SwingRange + Config.Bots.DefendRangeMargin then
		return
	end
	local epos, eroot, pos = enemy:position(), enemy.root, c:position()
	if not epos or not eroot or not pos or not c.cooldowns:ready("Parry", t) then
		return
	end
	local look, to = flat(eroot.CFrame.LookVector), flat(pos - epos)
	if look.Magnitude < 1e-3 or to.Magnitude < 1e-3 or look.Unit:Dot(to.Unit) < math.cos(math.rad(45)) then
		return -- not facing us
	end
	if rng:NextNumber() < BotRules.bySkill(Config.Bots.PanicParryRate, brain.skill) * dt then
		Combat.parry(match, c, t)
	end
end

-- Hop now and then while running, as players do.
local function maybeHop(c: Combatant, humanoid: Humanoid, t: number)
	if c.skidUntil > 0 or c:isWindingUp() or c:isRecovering(t) or rng:NextNumber() >= Config.Bots.JumpChance then
		return
	end
	-- Velocity, not MoveDirection: that stays 0 on the server for a MoveTo-driven bot.
	local root = c.root
	local speed = if root then flat(root.AssemblyLinearVelocity).Magnitude else 0
	if speed > 6 and humanoid.FloorMaterial ~= Enum.Material.Air then
		humanoid.Jump = true
	end
end

-- Chasing an enemy carrier that's a few studs out of reach: dash at it.
local function maybeChaseDash(match: any, c: Combatant, brain: Brain, carrier: Combatant?, pos: Vector3, t: number)
	if not carrier or carrier == c or not match:isEnemy(c, carrier) or not c.cooldowns:ready("Dash", t) then
		return
	end
	if match.pitch.plusHalfWidth then
		return -- the plus arena's inner corners would block a straight dash; walking routes round them
	end
	local cpos = carrier:position()
	local to = if cpos then flat(cpos - pos) else Vector3.zero
	local range = Config.Bots.ChaseDash
	if to.Magnitude < range[1] or to.Magnitude > range[2] then
		return
	end
	if rng:NextNumber() < chance(brain, Config.Bots.ChaseDashChance) then
		local dir = misaim(brain, to.Unit)
		if cpos and visible(match, pos, cpos) and (not match.pitch.graph or safe(pos, dir * (Config.Combat.DashSpeed * Config.Combat.DashDuration))) then
			Combat.dash(match, c, dir, t)
		end
	end
end

function Bots.think(match: any, t: number)
	local bombState = match.bomb.state
	if match:isLive() and (bombState == "AtCentre" or bombState == "Loose") then
		freeSince = freeSince or t
	else
		freeSince = nil
	end
	for _, c in match:combatants() do
		if c.player then
			continue
		end
		local brain = brains[c]
		if not brain then
			continue
		end
		defend(match, c, brain, t)
		counterAttack(match, c, brain, t)
		stepSkid(match, c, brain, t)
		local h = c.humanoid
		if h and not brain.skid and match:isLive() and c:isValid() and not c:isStunned(t) then
			steer(match, c, brain, h, t)
		end
		if t < brain.nextThink then
			continue
		end
		local interval = Config.Bots.ThinkInterval
		local dt = rng:NextNumber(interval[1], interval[2])
		brain.nextThink = t + dt

		local humanoid = c.humanoid
		local pos = c:position()
		if not humanoid or not pos or not c:isValid() then
			continue
		end
		if not match:isLive() or c:isStunned(t) then
			brain.moveTarget = nil
			humanoid:Move(Vector3.zero)
			continue
		end

		local carrier = match:carrier()
		local enemy, enemyDist = nearestEnemy(match, c, pos)
		local prey = if carrier ~= c then punishTarget(match, c, pos, t) else nil
		maybeSpamParry(match, c, enemyDist, t)
		maybePanicParry(match, c, brain, enemy, enemyDist, dt, t)
		-- An enemy nearby that isn't what we're going for: weave against it on the way.
		local weave = if enemy and enemy ~= carrier then enemy:position() else nil

		local post = rolePost(match, c, brain, pos, carrier, enemy, t)
		brain.moveTarget = nil
		if prey then
			-- Someone near us is stunned or recovering: close in and take the free hit.
			local ppos = prey:position() or pos
			brain.opening = nil
			moveTo(match, brain, humanoid, pos, ppos)
		elseif post then
			moveTo(match, brain, humanoid, pos, post, t, weave)
		elseif carrier == c then
			local goal = goalFor(match, c, pos)
			-- Final approach: straight at the ring's centre (a weave or drift could stop it just
			-- outside the small ring).
			local final = flat(goal - pos).Magnitude <= Config.Goal.Radius * 3
			local dest = if match.pitch.graph then carrierRoute(match, brain, pos, goal, enemy, t) else goal
			moveTo(match, brain, humanoid, pos, dest, if final then nil else t, if final then nil else weave)
			maybeBash(match, c, brain, pos, t)
		elseif carrier == nil then
			local bombPos: Vector3 = if match.bomb.state == "Respawning" then match.pitch.centre else match.bombPart.Position
			moveTo(match, brain, humanoid, pos, bombPos, t, weave)
		elseif match:isEnemy(c, carrier) then
			local cpos = carrier:position()
			if cpos then
				-- Lead the carrier slightly toward the goal they're running at.
				local lead = goalFor(match, carrier, cpos)
				local offset = flat(lead - cpos)
				local intercept = if offset.Magnitude > 0 then cpos + offset.Unit * 3 else cpos
				moveTo(match, brain, humanoid, pos, intercept, t, weave)
				maybeChaseDash(match, c, brain, carrier, pos, t)
			end
		else
			-- Escort: body-block the enemy closest to our carrier.
			local cpos = carrier:position() or pos
			local threat = nearestEnemy(match, carrier, cpos, pos)
			local tpos = if threat then threat:position() else nil
			local goTo = tpos or cpos
			moveTo(match, brain, humanoid, pos, goTo, t)
		end

		if carrier == c then
			brain.targetId = nil
		else
			local enemyCarrier = if carrier and carrier:isValid() and match:isEnemy(c, carrier) then carrier else nil
			local carrierPos = if enemyCarrier then enemyCarrier:position() else nil
			local carrierDist = if carrierPos and visible(match, pos, carrierPos) then flat(carrierPos - pos).Magnitude else math.huge
			-- Candidates a little beyond the true reach (a misjudged reach can whiff), plus a momentum
			-- lunge's reach only when this bot has momentum (else a far carrier would be picked over a
			-- near enemy it could actually hit).
			local CC = Config.Combat
			local momentum = CombatRules.hasMomentum(c:isSkidding(t), t, c.skidEndedAt, c.dashUntil, CC.MomentumGrace)
			local lungeReach = if momentum then CC.MomentumLungeSpeed * CC.MomentumLungeDuration else 0
			local target = BotRules.attackTarget(enemyCarrier, carrierDist, enemy, enemyDist, Config.Bots.SwingRange + 3 + lungeReach)
			trySwingAt(match, c, brain, target, t)
		end

		-- Think-tick combat may have ended the skid after the frame step above.
		if c.skidUntil == 0 then
			clearSkidDriver(brain)
		end
		if not match.pitch.graph or not c.root or safe(pos, flat(c.root.AssemblyLinearVelocity) * dt) then
			tryStartSkid(c, brain, pos, carrier == c, t)
		end
		maybeHop(c, humanoid, t) -- after the skid check, so a hop never starts with a ground skid
	end
end

return Bots
