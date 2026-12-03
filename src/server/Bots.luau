--!strict
-- Simple server-side bots: fill empty slots so matches work with 1 human.
-- Deliberately beatable; they exist for testing and low-population servers.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local CombatRules = require(Shared.Rules.CombatRules)
local BotRules = require(Shared.Rules.BotRules)
local Combatant = require(script.Parent.Combatant)
local Combat = require(script.Parent.Combat)

type Combatant = Combatant.Combatant

type Brain = {
	nextThink: number,
	targetId: string?,
	reactAt: number,
	burnReactAt: number?,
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
local rng = Random.new()

local function buildModel(color: Color3): Model?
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
	return model :: Model
end

-- Build a fresh body for `c` in `folder` and bind it.
local function giveBody(c: Combatant, folder: Folder)
	local model = buildModel(c.color)
	if not model then
		return
	end
	model.Name = c.name
	model.Parent = folder
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
		humanoid.BreakJointsOnDeath = false
	end
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root:SetNetworkOwner(nil) -- server simulates bots so it can apply knockback directly
	end
	c:attach(model)
end

-- Give any combatant a bot body (the practice dummy uses this). Yields while the rig builds.
Bots.giveBody = giveBody

function Bots.spawn(folder: Folder, side: string, color: Color3): Combatant
	counter += 1
	local names = Config.Bots.Names
	local name = names[((counter - 1) % #names) + 1] .. " (bot)"
	local c = Combatant.new("B" .. counter, name, nil, side, color)
	giveBody(c, folder)
	brains[c] = { nextThink = 0, targetId = nil, reactAt = 0, reactions = {} }
	return c
end

-- Replace a dead bot's body with a new one (players are respawned by Roblox instead).
function Bots.respawn(c: Combatant, folder: Folder)
	if c.model then
		c.model:Destroy()
	end
	giveBody(c, folder)
	local brain = brains[c]
	if brain then
		brain.targetId = nil
		brain.reactions = {}
		brain.counterAt, brain.counterTarget = nil, nil
	end
end

function Bots.despawn(c: Combatant)
	brains[c] = nil
	if c.model then
		c.model:Destroy()
	end
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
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

local function moveTo(match: any, humanoid: Humanoid, pos: Vector3, target: Vector3)
	local pitch = match.pitch
	if pitch.plusHalfWidth and pitch.plusHalfLength then
		local waypoint = BotRules.plusWaypoint(pitch.centre, pitch.plusHalfWidth, pitch.plusHalfLength, pos, pitch.clamp(target))
		humanoid:MoveTo(Vector3.new(waypoint.X, pos.Y, waypoint.Z))
	else
		humanoid:MoveTo(Vector3.new(target.X, pos.Y, target.Z))
	end
end

local function nearestEnemy(match: any, c: Combatant, from: Vector3): (Combatant?, number)
	local best: Combatant? = nil
	local bestDist = math.huge
	for _, other in match:combatants() do
		if other ~= c and other:isValid() and match:isEnemy(c, other) then
			local p = other:position()
			if p then
				local d = flat(p - from).Magnitude
				if d < bestDist then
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
	if offset.Magnitude > Config.Bots.SwingRange or offset.Magnitude < 1e-3 then
		brain.targetId = nil
		return
	end
	if brain.targetId ~= target.id then
		brain.targetId = target.id
		local r = Config.Bots.ReactionTime
		brain.reactAt = t + rng:NextNumber(r[1], r[2])
		return
	end
	local facing = flat(root.CFrame.LookVector)
	local inFront = facing.Magnitude > 1e-3 and facing.Unit:Dot(offset.Unit) >= math.cos(Config.Bots.AttackAngle)
	if t >= brain.reactAt and inFront and not target:isInvulnerable(t) then
		Combat.swing(match, c, offset, t)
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
		if d <= bestDist then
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
	local reach = Config.Combat.SwingRange + Config.Bots.DefendRangeMargin
	for _, c in match:combatants() do
		local brain = brains[c]
		if c.player or not brain or c == attacker or not match:isEnemy(attacker, c) then
			continue
		end
		local pos = c:position()
		if pos and CombatRules.inSwingCone(apos, aim, pos, reach, Config.Combat.SwingHalfAngle) then
			local r = Config.Bots.ReactionTime
			table.insert(brain.reactions, {
				at = t + rng:NextNumber(r[1], r[2]),
				attacker = attacker,
				swingAt = attacker.swingResolveAt,
			})
		end
	end
end

-- Answer one wind-up: parry (ParryChance), else dash sideways out of the cone (DodgeChance), else nothing.
local function react(match: any, c: Combatant, attacker: Combatant, t: number)
	-- A parry roll that fails on cooldown falls through to the dodge roll.
	if rng:NextNumber() < Config.Bots.ParryChance and Combat.parry(match, c, t) then
		return
	end
	if rng:NextNumber() >= Config.Bots.DodgeChance then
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
	Combat.dash(match, c, side * sign, t)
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
			react(match, c, r.attacker, t)
		end
	end
end

-- A bot's parry blocked a swing: like a human, counter straight away instead of waiting for a think tick.
Combat.onParried = function(_match: any, parrier: Combatant, attacker: Combatant, t: number)
	local brain = brains[parrier]
	if parrier.player or not brain or rng:NextNumber() >= Config.Bots.CounterChance then
		return
	end
	local r = Config.Bots.ReactionTime
	brain.counterAt = t + rng:NextNumber(r[1], r[2])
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
	if target and target:isValid() and pos and tpos then
		Combat.swing(match, c, tpos - pos, t)
	end
end

-- Testing knob: blind parry spam when an enemy is close and parry is ready.
local function maybeSpamParry(match: any, c: Combatant, enemyDist: number, t: number)
	local chance = Config.Bots.ParrySpamChance
	if chance <= 0 or enemyDist > Config.Combat.SwingRange + Config.Bots.DefendRangeMargin then
		return
	end
	if c.cooldowns:ready("Parry", t) and rng:NextNumber() < chance then
		Combat.parry(match, c, t)
	end
end

-- A carrier with an enemy close behind it burns fuse to sprint, after a human-ish reaction delay.
local function maybeBurn(match: any, c: Combatant, brain: Brain, enemyDist: number, t: number)
	local fuseAfter = match.bomb:fuseAt(t) - Config.Burn.FuseCost
	if enemyDist > Config.Bots.BurnRange or fuseAfter < Config.Bots.BurnMinFuseLeft or not c.cooldowns:ready("Burn", t) then
		brain.burnReactAt = nil
		return
	end
	local reactAt = brain.burnReactAt
	if not reactAt then
		local r = Config.Bots.ReactionTime
		brain.burnReactAt = t + rng:NextNumber(r[1], r[2])
	elseif t >= reactAt then
		brain.burnReactAt = nil
		match:tryBurn(c, t)
	end
end

function Bots.think(match: any, t: number)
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
		if t < brain.nextThink then
			continue
		end
		brain.nextThink = t + Config.Bots.ThinkInterval

		local humanoid = c.humanoid
		local pos = c:position()
		if not humanoid or not pos or not c:isValid() then
			continue
		end
		if not match:isLive() or c:isStunned(t) then
			humanoid:MoveTo(pos)
			continue
		end

		local carrier = match:carrier()
		local enemy, enemyDist = nearestEnemy(match, c, pos)
		local prey = if carrier ~= c then punishTarget(match, c, pos, t) else nil
		maybeSpamParry(match, c, enemyDist, t)

		if prey then
			-- Someone near us is stunned or recovering: close in and take the free hit.
			local ppos = prey:position() or pos
			moveTo(match, humanoid, pos, ppos)
		elseif carrier == c then
			local goal = goalFor(match, c, pos)
			moveTo(match, humanoid, pos, goal)
			maybeBurn(match, c, brain, enemyDist, t)
		elseif carrier == nil then
			local bombPos: Vector3 = if match.bomb.state == "Respawning" then match.pitch.centre else match.bombPart.Position
			moveTo(match, humanoid, pos, bombPos)
		elseif match:isEnemy(c, carrier) then
			local cpos = carrier:position()
			if cpos then
				-- Lead the carrier slightly toward the goal they're running at.
				local lead = goalFor(match, carrier, cpos)
				local offset = flat(lead - cpos)
				local intercept = if offset.Magnitude > 0 then cpos + offset.Unit * 3 else cpos
				moveTo(match, humanoid, pos, intercept)
			end
		else
			-- Escort: body-block the enemy closest to our carrier.
			local cpos = carrier:position() or pos
			local threat = nearestEnemy(match, carrier, cpos)
			local tpos = if threat then threat:position() else nil
			local goTo = tpos or cpos
			moveTo(match, humanoid, pos, goTo)
		end

		if carrier == c then
			brain.targetId = nil
		else
			local enemyCarrier = if carrier and carrier:isValid() and match:isEnemy(c, carrier) then carrier else nil
			local carrierPos = if enemyCarrier then enemyCarrier:position() else nil
			local carrierDist = if carrierPos then flat(carrierPos - pos).Magnitude else math.huge
			local target = BotRules.attackTarget(enemyCarrier, carrierDist, enemy, enemyDist, Config.Bots.SwingRange)
			trySwingAt(match, c, brain, target, t)
		end
	end
end

return Bots
