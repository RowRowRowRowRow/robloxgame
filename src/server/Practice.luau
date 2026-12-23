--!strict
-- The practice room: a lobby activity with one goal, a bomb and a training dummy. Implements
-- Combat's MatchContext for its own combatants, so swing, parry, dash and skid are the match code
-- unchanged. No fuse, no anti-cheat, no AFK and no match rules; players here never enter Match's roster.
-- server/Tutorial's lessons inherit from it and replace some methods, so call methods through `self`.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local CombatRules = require(Shared.Rules.CombatRules)

local World = require(script.Parent.World)
local Combatant = require(script.Parent.Combatant)
local Combat = require(script.Parent.Combat)
local Bots = require(script.Parent.Bots)
local Match = require(script.Parent.Match)
local Progress = require(script.Parent.Progress)

type Combatant = Combatant.Combatant

local PracticeStateRemote = Net.event("Practice_State")
local SkidEndRemote = Net.event("Move_SkidEnd")
local FxRemote = Net.unreliable("Fx_Play")
local CueRemote = Net.event("Fx_Cue")

local PC = Config.Practice
local PLAYER_SIDE = "Practice"
local DUMMY_SIDE = "Dummy"
local LOBBY_WALK_SPEED = 16 -- Roblox default, as Match._returnPlayerToLobby restores

local rng = Random.new()

local Practice = {}
Practice.__index = Practice

export type Practice = typeof(setmetatable(
	{} :: {
		room: World.PracticeRoom,
		list: { Combatant }, -- players in the room, then the dummy
		byPlayer: { [Player]: Combatant },
		dummy: Combatant,
		botFolder: Folder,
		bombPart: Part,
		bombWeld: Weld?,
		bombState: "AtSpot" | "Carried" | "Loose" | "Scored",
		carrierC: Combatant?,
		returnAt: number, -- Scored: the bomb is back at its spot at this time
		lastDropper: Combatant?,
		lastDropAt: number,
		down: { [Combatant]: boolean }, -- players the dummy K.O.'d, waiting to be put back
		dummyDown: boolean,
		sparring: boolean,
		sparringBillboard: BillboardGui,
		nextSwingAt: number,
		diedConns: { [Player]: RBXScriptConnection },
		lastJoin: { [Player]: number },
	},
	Practice
))

local function now(): number
	return workspace:GetServerTimeNow()
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Put `c`'s body back at `pos`, facing `lookAt`.
local function place(c: Combatant, t: number, pos: Vector3, lookAt: Vector3)
	c:teleport(t, pos, lookAt)
end

function Practice.new(room: World.PracticeRoom): Practice
	local folder = Instance.new("Folder")
	folder.Name = "Dummies"
	folder.Parent = room.model

	local bombPart = Match.makeBombPart(room.model)
	bombPart.Name = "PracticeBomb"
	bombPart.CFrame = CFrame.new(room.bombSpot)

	local dummy = Combatant.new("Dummy", "Dummy", nil, DUMMY_SIDE, Config.Palette.WarmWhite)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "SparringState"
	billboard.Size = PC.SparringLabelSize
	billboard.StudsOffsetWorldSpace = PC.SparringLabelOffset
	billboard.Enabled = PC.DummySwings
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Config.Palette.DangerRed
	label.Text = "SPARRING"
	label.Parent = billboard

	local self = setmetatable({
		room = room,
		list = { dummy },
		byPlayer = {},
		dummy = dummy,
		botFolder = folder,
		bombPart = bombPart,
		bombWeld = nil :: Weld?,
		bombState = "AtSpot" :: "AtSpot" | "Carried" | "Loose" | "Scored",
		carrierC = nil :: Combatant?,
		returnAt = 0,
		lastDropper = nil :: Combatant?,
		lastDropAt = 0,
		down = {},
		dummyDown = false,
		sparring = PC.DummySwings,
		sparringBillboard = billboard,
		nextSwingAt = 0,
		diedConns = {},
		lastJoin = {},
	}, Practice)

	room.sparringPrompt.Triggered:Connect(function(player)
		if self:has(player) then
			self:_toggleSparring()
		end
	end)

	-- Building the rig yields, so don't hold up server start. Same path as a respawn, so a rig that
	-- fails to build is retried.
	self.dummyDown = true
	task.spawn(function()
		self:_respawnDummy()
	end)
	return self
end

-- Effects and cues: everyone sees the room's.
function Practice._fx(_self: Practice, kind: string, pos: Vector3, extra: any?)
	FxRemote:FireAllClients(kind, pos, extra)
end

function Practice._cue(_self: Practice, kind: string, pos: Vector3, extra: any?)
	CueRemote:FireAllClients(kind, pos, extra)
end

function Practice._standDummy(self: Practice)
	local dummy = self.dummy
	place(dummy, now(), self.room.dummySpot, self.room.spawn)
	if dummy.root then
		dummy.root.Anchored = true -- a target that stands still
		self.sparringBillboard.Parent = dummy.root
	end
end

function Practice._toggleSparring(self: Practice)
	local dummy = self.dummy
	local on = not self.sparring
	self.sparring = on
	self.room.sparringPrompt.ActionText = if on then "Turn off" else "Turn on"
	self.sparringBillboard.Enabled = on

	if not on and dummy:isWindingUp() then
		dummy:cancelSwing()
		local pos = dummy:position()
		if pos then
			self:_cue("swingCancel", pos, { model = dummy.model })
		end
	end
	for player in self.byPlayer do
		if player.Parent then
			CueRemote:FireClient(player, "sparring", self.room.dummySpot, { on = on })
		end
	end
end

----------------------------------------------------------------------------
-- MatchContext (used by Combat)

function Practice.arenaModel(self: Practice): Model
	return self.room.model
end

function Practice.isLive(_self: Practice): boolean
	return true
end

-- Players are never enemies of each other; the dummy is everyone's enemy.
function Practice.isEnemy(_self: Practice, a: Combatant, b: Combatant): boolean
	return (a.side == DUMMY_SIDE) ~= (b.side == DUMMY_SIDE)
end

function Practice.combatants(self: Practice): { Combatant }
	return self.list
end

function Practice.carrier(self: Practice): Combatant?
	return self.carrierC
end

function Practice.goalPads(self: Practice): { World.GoalPad }
	return { self.room.goal }
end

function Practice.has(self: Practice, player: Player): boolean
	return self.byPlayer[player] ~= nil
end

----------------------------------------------------------------------------
-- Bomb

function Practice._notify(self: Practice, c: Combatant, active: boolean)
	local player = c.player
	if player and player.Parent then
		PracticeStateRemote:FireClient(player, { active = active, carrying = active and self.carrierC == c })
	end
end

function Practice._setCarrier(self: Practice, c: Combatant?)
	local previous = self.carrierC
	if previous == c then
		return
	end
	self.carrierC = c
	if previous then
		previous:setCarrying(false)
		if self.byPlayer[previous.player :: Player] == previous then
			self:_notify(previous, true)
		end
	end
	if c then
		c:setCarrying(true)
		self:_notify(c, true)
	end
end

function Practice._clearWeld(self: Practice)
	if self.bombWeld then
		self.bombWeld:Destroy()
		self.bombWeld = nil
	end
end

function Practice._placeBomb(self: Practice, position: Vector3)
	self:_clearWeld()
	local p = self.bombPart
	p.Anchored = true
	Match.setBombVisible(p, true)
	p.CFrame = CFrame.new(position)
end

function Practice._attachBomb(self: Practice, c: Combatant)
	if not c.root then
		return
	end
	self:_clearWeld()
	self.bombWeld = Match.weldBombToCarrier(self.bombPart, c)
end

-- Drop where the carrier stands (a K.O., leaving, or falling out of the room).
function Practice.dropBomb(self: Practice, t: number)
	local carrier = self.carrierC
	if not carrier then
		return
	end
	local pos = carrier:position() or self.room.bombSpot
	local drop = self.room.clamp(pos)
	drop = Vector3.new(drop.X, self.room.bombSpot.Y, drop.Z)
	self.lastDropper, self.lastDropAt = carrier, t
	self.bombState = "Loose"
	self:_setCarrier(nil)
	self:_placeBomb(drop)
	self:_fx("drop", drop)
end

function Practice._score(self: Practice, carrier: Combatant, t: number)
	local pos = carrier:position() or self.room.goal.center
	self:_fx("goal", pos, carrier.color)
	self:_setCarrier(nil)
	self:_clearWeld()
	self.bombPart.Anchored = true
	Match.setBombVisible(self.bombPart, false)
	self.bombPart.CFrame = CFrame.new(self.room.bombSpot + Vector3.new(0, -20, 0))
	self.bombState = "Scored"
	self.returnAt = t + PC.ScoreResetDelay
end

function Practice._updateBomb(self: Practice, t: number)
	if self.bombState == "Scored" then
		if t >= self.returnAt then
			self.bombState = "AtSpot"
			self:_placeBomb(self.room.bombSpot)
			self:_fx("respawn", self.room.bombSpot)
		end
		return
	end

	local carrier = self.carrierC
	if carrier then
		local pos = carrier:position()
		if not carrier:isValid() then
			self:dropBomb(t)
		elseif pos and carrier.root and World.onGoal(self.room.goal, carrier.root, carrier.humanoid) then
			self:_score(carrier, t)
		end
		return
	end

	-- Server-side proximity pickup, the same rules as Match (not mid-swing or recovering).
	local bombPos = self.bombPart.Position
	local reach = Config.Bomb.PickupRadius + 2 -- the root sits ~2 studs above the bomb
	local best: Combatant? = nil
	local bestDist = math.huge
	for _, c in self.list do
		local pos = c:position()
		if not c.player or not pos or not c:isValid() or self.down[c] then
			continue
		end
		local committed = c:isWindingUp() or c:isRecovering(t)
		local justDropped = c == self.lastDropper and t - self.lastDropAt < Config.Bomb.RepickupCooldown
		if not c:isStunned(t) and not committed and not justDropped then
			local d = (pos - bombPos).Magnitude
			if d <= reach and d < bestDist then
				best, bestDist = c, d
			end
		end
	end
	if best then
		self.bombState = "Carried"
		Combat.onPickup(best, t)
		Progress.active(best.player)
		self:_attachBomb(best)
		self:_setCarrier(best)
		self:_fx("pickup", bombPos, { color = best.color, model = best.model })
	end
end

----------------------------------------------------------------------------
-- Combat hooks

function Practice.endSkid(self: Practice, c: Combatant, t: number, notify: boolean)
	if c.skidUntil <= 0 then
		return
	end
	c:clearSkid(t)
	c.cooldowns:use("Skid", t, Config.Skid.Cooldown)
	c:sendCooldown("Skid", t)
	local pos = c:position()
	if pos then
		self:_cue("skid", pos, { model = c.model, active = false })
	end
	local player = c.player
	if notify and player and player.Parent then
		SkidEndRemote:FireClient(player)
	end
end

-- The normal K.O. cue: the effects and the kill feed.
function Practice._koCue(self: Practice, c: Combatant, cause: string, distance: number?, by: Combatant?)
	self:_cue("eliminate", c:position() :: Vector3, {
		practice = true,
		model = c.model,
		cause = cause,
		distance = distance,
		by = if by then by.name else nil,
		byUserId = if by and by.player then by.player.UserId else nil,
		byColor = if by then by.color else nil,
		victim = c.name,
		victimColor = c.color,
	})
end

-- Knock a dummy's body down, away from `by`.
function Practice._fling(_self: Practice, c: Combatant, cause: string, by: Combatant?)
	if c.root then
		c.root.Anchored = false -- a dummy stands anchored; let it fall
	end
	local source = if by then by:position() else nil
	local fx, fy, fz = CombatRules.deathFling(c:position() :: Vector3, source, cause, Config.Ragdoll, math.random() * 2 * math.pi)
	c:kill(Vector3.new(fx, fy, fz))
end

-- A hammer hit. The dummy goes down and comes back; a player isn't really killed, they're put back at
-- the spawn after PlayerResetDelay. Both fire the normal K.O. cue (K.O. fx and kill feed).
function Practice.eliminate(
	self: Practice,
	c: Combatant,
	t: number,
	cause: string,
	distance: number?,
	by: Combatant?
)
	if not c:isValid() or self.down[c] or c:isGod() then
		return
	end
	if cause == "hammer" and by and by ~= c then
		Combat.onKO(by, t)
	end
	self:_koCue(c, cause, distance, by)
	if self.carrierC == c then
		self:dropBomb(t)
	end
	self:endSkid(c, t, true)
	c:resetCombatState()

	if c == self.dummy then
		self.dummyDown = true
		self:_fling(c, cause, by)
		task.delay(PC.DummyRespawn, function()
			self:_respawnDummy()
		end)
		return
	end

	-- Frozen and untouchable until put back.
	self.down[c] = true
	c:stun(t, PC.PlayerResetDelay)
	c.spawnProtectUntil = t + PC.PlayerResetDelay
	local player = c.player :: Player
	task.delay(PC.PlayerResetDelay, function()
		if self.byPlayer[player] ~= c then
			return
		end
		self.down[c] = nil
		if c:isValid() then
			local t2 = now()
			place(c, t2, self.room.spawn, self.room.goal.center)
			c:resetCombatState()
			c:protect(t2, Config.Combat.SpawnProtection)
		end
	end)
end

function Practice._respawnDummy(self: Practice)
	local dummy = self.dummy
	self.sparringBillboard.Parent = nil -- keep it when the old rig is destroyed
	Bots.respawn(dummy, self.botFolder) -- yields while the new body builds
	if not dummy:isValid() then
		-- The rig failed to build: try again shortly (dummyDown stays set) rather than lose the dummy.
		task.delay(1, function()
			self:_respawnDummy()
		end)
		return
	end
	self:_standDummy()
	dummy:resetCombatState()
	dummy:protect(now(), Config.Combat.SpawnProtection)
	self.dummyDown = false
	self.nextSwingAt = now() + PC.DummySwingInterval
end

----------------------------------------------------------------------------
-- Joining and leaving

local function characterAlive(player: Player): (Model?, Humanoid?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character and humanoid and humanoid.Health > 0 and character:FindFirstChild("HumanoidRootPart") then
		return character, humanoid
	end
	return nil, nil
end

function Practice.join(self: Practice, player: Player)
	local t = now()
	if self.byPlayer[player] or t - (self.lastJoin[player] or -math.huge) < PC.JoinCooldown then
		return
	end
	local character = characterAlive(player)
	if not character then
		return
	end
	self.lastJoin[player] = t
	local c = Combatant.new("PR" .. player.UserId, player.DisplayName, player, PLAYER_SIDE, Config.Palette.Violet)
	c:attach(character)
	-- Insert before the dummy so the dummy stays last.
	table.insert(self.list, #self.list, c)
	self.byPlayer[player] = c
	place(c, t, self.room.spawn, self.room.goal.center)
	c:protect(t, Config.Combat.SpawnProtection)
	local humanoid = c.humanoid
	if humanoid then
		self.diedConns[player] = humanoid.Died:Connect(function()
			self:leave(player, false)
		end)
	end
	self:_notify(c, true)
end

-- toLobby: carry them to the lobby spawn (the exit portal). Otherwise leave the body where it is
-- (a match is about to place it, or they died or respawned and Roblox has already moved them).
function Practice.leave(self: Practice, player: Player, toLobby: boolean)
	local c = self.byPlayer[player]
	if not c then
		return
	end
	local t = now()
	self.lastJoin[player] = t
	if self.carrierC == c then
		self:dropBomb(t)
	end
	self:endSkid(c, t, true)
	if c:isValid() then
		c:knockback(t, Vector3.zero, 0, true) -- a dash or a push still running must not carry on in the match or the lobby
	end
	c:resetCombatState()
	c:detachVisuals()
	c:unprotect()
	self.down[c] = nil
	self.byPlayer[player] = nil
	local idx = table.find(self.list, c)
	if idx then
		table.remove(self.list, idx)
	end
	local conn = self.diedConns[player]
	if conn then
		conn:Disconnect()
		self.diedConns[player] = nil
	end

	Progress.setTrial(player, nil) -- a tried Exclusive goes back when you leave practice
	if player.Parent then
		local character, humanoid = characterAlive(player)
		if character and humanoid then
			if toLobby then
				local offset = Vector3.new(math.random(-8, 8), 0, math.random(-4, 4))
				character:PivotTo(CFrame.new(self.room.lobbySpawn + offset) * CFrame.Angles(0, math.pi, 0)) -- facing the bays
			end
			humanoid.WalkSpeed = LOBBY_WALK_SPEED
		end
		PracticeStateRemote:FireClient(player, { active = false, carrying = false })
	end
end

-- The player left the server: forget everything about them.
function Practice.removePlayer(self: Practice, player: Player)
	self:leave(player, false)
	self.lastJoin[player] = nil
end

----------------------------------------------------------------------------
-- Player actions (same signatures as Match's)

function Practice.playerSwing(self: Practice, player: Player, lookDir: Vector3?)
	local c = self.byPlayer[player]
	if c then
		-- The carrier's attack is Bomb Bash (it can't swing the hammer).
		local accepted = if self.carrierC == c
			then Combat.bash(self :: any, c, lookDir, now())
			else Combat.swing(self :: any, c, lookDir, now())
		if accepted then
			Progress.active(player)
		end
	end
end

function Practice.playerWallKick(self: Practice, player: Player, normal: Vector3)
	local c = self.byPlayer[player]
	if c then
		Combat.wallKick(self :: any, c, normal, now())
	end
end

function Practice.playerParry(self: Practice, player: Player)
	local c = self.byPlayer[player]
	if c then
		if Combat.parry(self :: any, c, now()) then
			Progress.active(player)
		end
	end
end

function Practice.playerDash(self: Practice, player: Player, moveDir: Vector3?)
	local c = self.byPlayer[player]
	if not c then
		return
	end
	if Combat.dash(self :: any, c, moveDir, now()) then -- refuses the carrier; its bash is on the swing input
		Progress.active(player)
	end
end

function Practice.playerSkid(self: Practice, player: Player, active: boolean, phase: string?)
	local c = self.byPlayer[player]
	if not c then
		if active and phase then
			SkidEndRemote:FireClient(player)
		end
		return
	end
	local t = now()
	if not active then
		self:endSkid(c, t, false)
		return
	end
	if not phase and c.skidUntil > 0 then
		return -- already skidding
	end
	local S = Config.Skid
	local isCarrier = self.carrierC == c
	local ok = c:isValid()
		and not self.down[c]
		and not c:isStunned(t)
		and not c:isWindingUp()
		and not c:isRecovering(t)
		and not c:isParryLocked(t) -- missed-parry lockout
		and not c:isParrying(t) -- a parry holds your ground
		and not c:isSkidBlocked(t) -- snared, chained or slowed by an ability
		and not c:isShieldSlowed(t) -- a slide would skip the broken-shield slow
		and c.cooldowns:ready("Skid", t)
		and (S.CarrierCanSkid or not isCarrier)
	local pos = c:position()
	if phase then
		if ok and pos and c:continueSkid(t, isCarrier, phase) then
			self:_cue("skid", pos, { model = c.model, active = true, phase = phase })
		elseif c.skidUntil > 0 then
			self:endSkid(c, t, true)
		else
			SkidEndRemote:FireClient(player)
		end
		return
	end
	if not ok or not pos then
		SkidEndRemote:FireClient(player)
		return
	end
	c:startGroundSkid(t, isCarrier)
	if c.cooldowns:use("SkidBoost", t, S.BoostCooldown) then
		c:sendCooldown("SkidBoost", t)
	end
	self:_cue("skid", pos, { model = c.model, active = true })
end

----------------------------------------------------------------------------
-- Per-frame update

-- Same rules as Match._desiredSpeed, with no state gate.
function Practice._desiredSpeed(self: Practice, c: Combatant, t: number): number
	if c:isStunned(t) or c:isRooted(t) then
		return 0
	end
	local walk = Config.Movement.WalkSpeed
	local penalty = CombatRules.speedPenalty(c:isWindingUp(), c:isRecovering(t), c:isParrySlowed(t), Config.Combat)
	penalty = math.min(penalty, c:abilitySpeed(t))
	if self.carrierC == c then
		return walk * CombatRules.carrierSpeed(Config.Movement.CarrierSpeedMultiplier, penalty,
			c:isShieldSlowed(t), Config.Bomb.ShieldBreakSpeedMultiplier)
	end
	return walk * penalty
end

-- The dummy turns to the nearest valid player in reach and swings at it now and then.
function Practice._dummyThink(self: Practice, t: number)
	local dummy = self.dummy
	local root = dummy.root
	if not self.sparring or self.dummyDown or not root or not dummy:isValid() or t < self.nextSwingAt then
		return
	end
	if dummy:isWindingUp() or dummy:isStunned(t) or dummy:isRecovering(t) then
		return
	end
	local reach = Config.Combat.SwingRange + 2
	local best: Combatant? = nil
	local bestDist = reach
	for _, c in self.list do
		local pos = c:position()
		if c ~= self.dummy and pos and c:isValid() and not c:isInvulnerable(t) then
			local d = flat(pos - root.Position).Magnitude
			if d <= bestDist then
				best, bestDist = c, d
			end
		end
	end
	local target = best and best:position()
	if not best or not target then
		return
	end
	local offset = flat(target - root.Position)
	if offset.Magnitude < 1e-3 then
		return
	end
	local here = root.Position
	local model = dummy.model
	if not model then
		return
	end
	model:PivotTo(CFrame.lookAt(here, here + offset)) -- face them so the telegraph points at them
	if Combat.swing(self :: any, dummy, offset, t) then
		local jitter = PC.DummySwingJitter
		self.nextSwingAt = t + PC.DummySwingInterval + rng:NextNumber(-jitter, jitter)
	end
end

function Practice.update(self: Practice, _dt: number)
	local t = now()

	for _, c in self.list do
		if not c.player then
			continue
		end
		if c.endedSkidAirUntil > 0 then
			c:updateEndedSkidAir(t)
		end
		c:updateKickAir(t)
		c:recordMotion(t)
		-- Skid expiry, and anything that makes it impossible.
		if c.skidUntil > 0 and (t >= c.skidUntil or c:isStunned(t) or not c:isValid()) then
			self:endSkid(c, t, true)
		end
		if c:isValid() then
			c:setWalkSpeed(self:_desiredSpeed(c, t))
			-- Fell out somehow: back to the spawn.
			local pos = c:position()
			if pos and pos.Y < -25 then
				if self.carrierC == c then
					self:dropBomb(t)
				end
				Combat.cancelWindup(c, t)
				place(c, t, self.room.spawn, self.room.goal.center)
				c:forgetMomentum()
			end
		end
	end

	self:_updateBomb(t)
	self:_dummyThink(t)
	Combat.step(self :: any, t)
end

return Practice
