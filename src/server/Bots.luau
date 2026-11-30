--!strict
-- Simple server-side bots: fill empty slots so matches work with 1 human.
-- Deliberately beatable; they exist for testing and low-population servers.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Combatant = require(script.Parent.Combatant)
local Combat = require(script.Parent.Combat)

type Combatant = Combatant.Combatant

type Brain = {
	nextThink: number,
	targetId: string?,
	reactAt: number,
	burnReactAt: number?,
}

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

function Bots.spawn(folder: Folder, side: string, color: Color3): Combatant
	counter += 1
	local names = Config.Bots.Names
	local name = names[((counter - 1) % #names) + 1] .. " (bot)"
	local c = Combatant.new("B" .. counter, name, nil, side, color)
	giveBody(c, folder)
	brains[c] = { nextThink = 0, targetId = nil, reactAt = 0 }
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

-- Swing at `target` once it has been in range for a human-ish reaction time.
local function trySwingAt(match: any, c: Combatant, brain: Brain, target: Combatant?, t: number)
	if not target then
		return
	end
	local pos, tpos = c:position(), target:position()
	if not pos or not tpos then
		return
	end
	if flat(tpos - pos).Magnitude > Config.Bots.SwingRange then
		brain.targetId = nil
		return
	end
	if brain.targetId ~= target.id then
		brain.targetId = target.id
		local r = Config.Bots.ReactionTime
		brain.reactAt = t + rng:NextNumber(r[1], r[2])
		return
	end
	if t >= brain.reactAt then
		Combat.swing(match, c, tpos - pos, t)
	end
end

-- Parry when an enemy is close and facing us (bots can't see the swing coming, so they guess).
local function maybeParry(match: any, c: Combatant, enemy: Combatant?, dist: number, t: number)
	if not enemy or dist > 7 then
		return
	end
	local pos, epos = c:position(), enemy:position()
	local eroot = enemy.root
	if not pos or not epos or not eroot then
		return
	end
	local toUs = flat(pos - epos)
	if toUs.Magnitude < 1e-3 then
		return
	end
	local facing = flat(eroot.CFrame.LookVector)
	if facing.Magnitude > 0 and facing.Unit:Dot(toUs.Unit) > 0.5 then
		if rng:NextNumber() < Config.Bots.ParryChance * (Config.Bots.ThinkInterval / 0.5) then
			Combat.parry(match, c, t)
		end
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
		if not brain or t < brain.nextThink then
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

		if carrier == c then
			local goal = goalFor(match, c, pos)
			humanoid:MoveTo(Vector3.new(goal.X, pos.Y, goal.Z))
			maybeParry(match, c, enemy, enemyDist, t)
			maybeBurn(match, c, brain, enemyDist, t)
		elseif carrier == nil then
			local bombPos: Vector3 = if match.bomb.state == "Respawning" then match.pitch.centre else match.bombPart.Position
			humanoid:MoveTo(Vector3.new(bombPos.X, pos.Y, bombPos.Z))
			trySwingAt(match, c, brain, enemy, t)
			maybeParry(match, c, enemy, enemyDist, t)
		elseif match:isEnemy(c, carrier) then
			local cpos = carrier:position()
			if cpos then
				-- Lead the carrier slightly toward the goal they're running at.
				local lead = goalFor(match, carrier, cpos)
				local intercept = cpos + flat(lead - cpos).Unit * 3
				humanoid:MoveTo(Vector3.new(intercept.X, pos.Y, intercept.Z))
			end
			trySwingAt(match, c, brain, carrier, t)
			if brain.targetId ~= carrier.id then
				trySwingAt(match, c, brain, enemy, t)
			end
			maybeParry(match, c, enemy, enemyDist, t)
		else
			-- Escort: body-block the enemy closest to our carrier.
			local cpos = carrier:position() or pos
			local threat = nearestEnemy(match, carrier, cpos)
			local tpos = if threat then threat:position() else nil
			local goTo = tpos or cpos
			humanoid:MoveTo(Vector3.new(goTo.X, pos.Y, goTo.Z))
			trySwingAt(match, c, brain, threat or enemy, t)
			maybeParry(match, c, enemy, enemyDist, t)
		end
	end
end

return Bots
