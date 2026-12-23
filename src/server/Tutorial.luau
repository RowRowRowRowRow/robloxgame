--!strict
-- The optional tutorial: a new player is asked once, by a popup in the lobby (client/TutorialOffer), and only a yes
-- brings them here: about a minute in a private lane (TutorialRoom), paid once with Config.Progress.TutorialCoins.
-- Walk, jump, slide, knock someone out, parry, dash past someone, grab the bomb, bash someone, score
-- (Rules/TutorialRules). Every hit is the real Combat code. The lane only makes sure it can't go wrong: an enemy's
-- hammer is held in the air until the right button is pressed, aim is helped, and nobody can knock the player out.
--
-- A lesson is a practice room for one: it inherits server/Practice (the bomb, the carrier, the slide, the upkeep of the
-- player's body) and puts the steps where the dummy's sparring goes. Clients see State.practice as in practice, plus
-- Tutorial_State.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local TutorialRules = require(Shared.Rules.TutorialRules)

local Bots = require(script.Parent.Bots)
local Combat = require(script.Parent.Combat)
local Combatant = require(script.Parent.Combatant)
local Match = require(script.Parent.Match)
local Practice = require(script.Parent.Practice) :: any
local Progress = require(script.Parent.Progress)
local Telemetry = require(script.Parent.Telemetry)
local TutorialRoom = require(script.Parent.TutorialRoom)

type Combatant = Combatant.Combatant

local T = Config.Tutorial
local CC = Config.Combat
local StateRemote = Net.event("Tutorial_State")
local OfferRemote = Net.event("Tutorial_Offer")
local SkidEndRemote = Net.event("Move_SkidEnd")
local FxRemote = Net.unreliable("Fx_Play")
local CueRemote = Net.event("Fx_Cue")

local function now(): number
	return workspace:GetServerTimeNow()
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

----------------------------------------------------------------------------
-- One player's lesson

local Lesson: any = setmetatable({}, { __index = Practice })
Lesson.__index = Lesson

function Lesson.new(player: Player, character: Model, origin: Vector3, lobbySpawn: Vector3, step: string): any
	local t = now()
	local room = TutorialRoom.build(origin, lobbySpawn)
	local bombPart = Match.makeBombPart(room.model)
	bombPart.Name = "PracticeBomb" -- clients draw it as the practice room's
	bombPart.CFrame = CFrame.new(room.bombSpot)
	local c = Combatant.new("TU" .. player.UserId, player.DisplayName, player, "Blue", Config.Palette.Blue)
	local self = setmetatable({
		-- What Practice's methods use
		room = room,
		list = { c },
		byPlayer = { [player] = c },
		bombPart = bombPart,
		bombState = "AtSpot",
		returnAt = 0,
		lastDropAt = 0,
		down = {},
		diedConns = {},
		lastJoin = {},
		-- The lesson
		player = player,
		me = c,
		progress = TutorialRules.new(t, step),
		enemies = {} :: { [string]: Combatant }, -- by the step they are for
		ready = false, -- the step's button is sure to work now
		frozen = false, -- an enemy's hammer is held in the air, waiting for the player's answer
		frozenAt = 0,
		answeredAt = nil :: number?,
		doneAt = 0,
		coins = nil :: number?, -- what finishing paid
		over = false, -- finished (or out of time): the manager sends them to the lobby
		closed = false,
	}, Lesson)
	for _, earlier in TutorialRules.STEPS do
		if earlier == step then
			break
		end
		room.open(earlier, true)
	end
	c:attach(character)
	self:_moveSpawn()
	c:teleport(t, room.spawn, room.goal.center)
	local humanoid = c.humanoid
	if humanoid then
		self.diedConns[player] = humanoid.Died:Connect(function()
			self:leave(player, false)
		end)
	end
	self:_staff()
	self:_send(nil)
	self:_notify(c, true)
	return self
end

-- The ragdoll group stands on the floor but never touches a player.
local function walkThrough(model: Model)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CollisionGroup = "Ragdoll"
		end
	end
end

-- What this player's client shows. praise: the step just finished.
function Lesson._send(self: any, praise: string?)
	if not self.player.Parent then
		return
	end
	local step = TutorialRules.step(self.progress)
	local enemy: Combatant? = self.enemies[step]
	local at = self.room.at
	StateRemote:FireClient(self.player, {
		step = step,
		index = self.progress.index,
		ready = self.ready,
		frozen = self.frozen,
		praise = praise,
		coins = self.coins,
		enemy = enemy and enemy.model,
		target = if step == "walk" then at(T.Walk)
			elseif step == "jump" then at(T.Hurdle + 5)
			elseif step == "slide" then at(T.Doors.slide - 1)
			elseif step == "dash" then at(T.DashTo)
			elseif step == "grab" then self.room.bombSpot
			elseif step == "score" then self.room.goal.center
			else nil,
	})
end

function Lesson._moveSpawn(self: any)
	local s = (T.Starts :: any)[TutorialRules.step(self.progress)]
	if s then
		self.room.spawn = self.room.at(s, 3)
	end
end

function Lesson._next(self: any, t: number)
	local finished = TutorialRules.step(self.progress)
	if not TutorialRules.advance(self.progress, t) then
		return
	end
	self.room.open(finished)
	self.ready, self.frozen, self.answeredAt = false, false, nil
	self:_moveSpawn()
	Telemetry.tutorial(self.player, finished)
	if TutorialRules.step(self.progress) == TutorialRules.DONE then
		self.doneAt = t + T.DoneTime
		self.coins = Progress.tutorialOver(self.player, true)
	end
	self:_staff()
	self:_send(finished)
end

-- Enemies are built two steps ahead of when they're needed and cleared away one step after, so a lane never holds
-- more than a few bodies.
function Lesson._staff(self: any)
	local index = self.progress.index
	for i, step in TutorialRules.STEPS do
		local spot = (T.Enemies :: any)[step]
		local enemy: Combatant? = self.enemies[step]
		if not spot then
			continue
		elseif enemy and index > i + 1 then
			self.enemies[step] = nil
			self:_remove(enemy)
		elseif not enemy and index <= i and i - index <= 2 then
			local e = Combatant.new("TE" .. self.player.UserId .. step, "Dummy", nil, "Orange", Config.Palette.Orange)
			self.enemies[step] = e
			task.spawn(function()
				Bots.giveBody(e, self.room.enemies) -- yields the first time a rig is built
				if self.closed or self.enemies[step] ~= e then
					self:_remove(e)
					return
				end
				self:_place(e, step, spot)
			end)
		end
	end
end

function Lesson._remove(self: any, enemy: Combatant)
	local i = table.find(self.list, enemy)
	if i then
		table.remove(self.list, i)
	end
	if enemy.model then
		enemy.model:Destroy()
	end
end

-- Blocked or bashed, it has done its job: out of the player's way at once, gone after a moment of seeing stars.
function Lesson._retire(self: any, enemy: Combatant, t: number)
	if enemy.model then
		walkThrough(enemy.model)
	end
	enemy:stun(t, 60)
	task.delay(T.ClearAfter, function()
		local at = enemy:position()
		if not self.closed and at then
			self:_fx("respawn", at)
		end
		self:_remove(enemy)
	end)
end

function Lesson._place(self: any, enemy: Combatant, step: string, spot: number)
	local model, root = enemy.model, enemy.root
	if not model or not root then
		return -- the rig didn't build: the step is skipped (_dummyThink)
	end
	enemy:teleport(now(), self.room.at(spot, 3), self.room.at(spot - 10))
	root.Anchored = step == "swing" or step == "dash" -- these two stand still
	if step == "dash" then
		walkThrough(model) -- you dash through them, not into them
	end
	table.insert(self.list, enemy)
	if TutorialRules.step(self.progress) == step then
		self:_send(nil) -- the arrow can find it now
	end
end

----------------------------------------------------------------------------
-- Practice's hooks, for a room of one

function Lesson.isEnemy(_self: any, a: Combatant, b: Combatant): boolean
	return (a.player == nil) ~= (b.player == nil)
end

-- Knockouts and goals here are nobody else's business.
function Lesson._fx(self: any, kind: string, pos: Vector3, extra: any?)
	if self.player.Parent then
		FxRemote:FireClient(self.player, kind, pos, extra)
	end
end

function Lesson._cue(self: any, kind: string, pos: Vector3, extra: any?)
	if self.player.Parent then
		CueRemote:FireClient(self.player, kind, pos, extra)
	end
end

function Lesson._desiredSpeed(self: any, c: Combatant, t: number): number
	return if self.frozen then 0 else Practice._desiredSpeed(self, c, t)
end

-- Only the enemies can be knocked out.
function Lesson.eliminate(self: any, c: Combatant, t: number, cause: string, distance: number?, by: Combatant?)
	if c.player or not c:isValid() then
		return
	end
	self:_koCue(c, cause, distance, by)
	c:resetCombatState()
	self:_fling(c, cause, by)
	if c == self.enemies.swing then
		self:_next(t)
	end
end

function Lesson._score(self: any, carrier: Combatant, t: number)
	if TutorialRules.step(self.progress) ~= "score" then
		return -- past a locked door: a cheat, and finishing pays
	end
	Practice._score(self, carrier, t)
	self.returnAt = math.huge -- the bomb doesn't come back
	self:_next(t)
end

function Lesson.leave(self: any, player: Player, toLobby: boolean)
	if self.closed then
		return
	end
	self.closed = true
	Practice.leave(self, player, toLobby)
	if player.Parent then
		StateRemote:FireClient(player, nil)
	end
	self.room.model:Destroy() -- the enemies and the bomb are in it
end

----------------------------------------------------------------------------
-- What the player presses. Anything that isn't this step's button does nothing (the client greys it out too).

function Lesson._allows(self: any, action: string): boolean
	return TutorialRules.allows(TutorialRules.step(self.progress), action, self.ready)
end

function Lesson.playerSwing(self: any, player: Player, lookDir: Vector3?)
	if not self:_allows("Swing") then
		return
	end
	-- In reach, it goes where the enemy is, wherever the camera points.
	local enemy: Combatant? = self.enemies[TutorialRules.step(self.progress)]
	local from, to = self.me:position(), enemy and enemy:position()
	if self.ready and from and to then
		lookDir = flat(to - from)
	end
	Practice.playerSwing(self, player, lookDir)
end

function Lesson.playerParry(self: any, _player: Player)
	if self.frozen and self:_allows("Parry") then
		self:_answer(now())
	end
end

function Lesson.playerDash(self: any, _player: Player, _moveDir: Vector3?)
	if self.frozen and self:_allows("Dash") then
		self:_answer(now())
	end
end

function Lesson.playerWallKick() end -- not taught, and off on the client

function Lesson.playerSkid(self: any, player: Player, active: boolean, phase: string?)
	if active and not phase and not self:_allows("Skid") then
		SkidEndRemote:FireClient(player)
		return
	end
	Practice.playerSkid(self, player, active, phase) -- one already running plays out
end

----------------------------------------------------------------------------
-- The held swing: the enemy winds up, and time stops until the player answers it.

function Lesson._freeze(self: any, enemy: Combatant, t: number)
	local c: Combatant = self.me
	local from, to = enemy:position(), c:position()
	local model, root, humanoid = enemy.model, enemy.root, enemy.humanoid
	if not from or not to or not model or not root or not humanoid then
		return
	end
	local aim = flat(to - from)
	if aim.Magnitude < 0.1 then
		aim = -Vector3.zAxis
	end
	humanoid:Move(Vector3.zero)
	root.Anchored = true
	model:PivotTo(CFrame.lookAt(from, from + aim))
	-- Whatever the player was in the middle of ends here, so the answer can't be refused.
	self:endSkid(c, t, true)
	c:resetCombatState()
	for _, action in { "Parry", "Dash" } do
		c.cooldowns:reset(action)
		c:sendCooldown(action, t)
	end
	c:sendReadyAt("Recovery", 0)
	c:sendReadyAt("ParrySlow", 0)
	if Combat.swing(self, enemy, aim, t) then
		enemy.swingResolveAt = math.huge -- it hangs there
		self.frozen, self.frozenAt = true, t
	end
end

-- The player pressed the button: time runs again, and it works.
function Lesson._answer(self: any, t: number)
	local c: Combatant = self.me
	local step = TutorialRules.step(self.progress)
	local enemy: Combatant? = self.enemies[step]
	local from, to = enemy and enemy:position(), c:position()
	if not enemy or not from or not to then
		return
	end
	self.frozen, self.ready, self.answeredAt = false, false, t
	self:_send(nil) -- before the block or the dash: the client lets go of the body first
	-- The rest of the swing: from the raised hammer, where the client holds it, or from wherever it had got to.
	local left = math.max(CC.SwingWindup - (t - self.frozenAt), CC.SwingWindup - Config.Swing.WindupTime)
	enemy.swingResolveAt = t + left
	if step == "parry" then
		local root = enemy.root
		if root then
			root.Anchored = false -- the block bounces them back
		end
		if flat(to - from).Magnitude > 0.1 then
			enemy.swingDir = flat(to - from).Unit
		end
		Combat.parry(self, c, t)
		c.parryUntil = math.max(c.parryUntil, t + left + T.ParryMargin)
	else
		-- All the way past, whichever way they were facing.
		local path = flat(self.room.at(T.DashTo) - to)
		if path.Magnitude < 1 then
			path = Vector3.zAxis
		end
		Combat.dash(self, c, path, t)
		c.dashInvulnUntil = t + left + T.ParryMargin
		c:knockback(t, path.Unit * CC.DashSpeed, path.Magnitude / CC.DashSpeed, true)
	end
end

----------------------------------------------------------------------------
-- The steps. Each runs every frame while it's the current one, and returns whether its button works right now.
-- `s`: how far along the lane the player is; `gap`: studs to this step's enemy.

local RUN: { [string]: (self: any, t: number, s: number, gap: number, enemy: Combatant?) -> boolean } = {}

-- Too long at something that takes a knack (jumping, sliding): the lane lets them by.
local function stuck(self: any, t: number): boolean
	return t - self.progress.stepAt >= T.HelpAfter
end

local function standing(self: any): boolean
	local c: Combatant = self.me
	local root, humanoid = c.root, c.humanoid
	return root ~= nil and humanoid ~= nil
		and root.Position.Y - self.room.origin.Y < humanoid.HipHeight + root.Size.Y / 2 + 0.6
end

function RUN.walk(self, t, s)
	if s >= T.Walk - 4 then
		self:_next(t)
	end
	return true
end

function RUN.jump(self, t, s)
	if s > T.Hurdle + T.HurdleDepth then
		self:_next(t)
	elseif stuck(self, t) then
		self.room.lowerHurdle()
	end
	return true
end

function RUN.slide(self, t)
	if self.me.skidUntil > 0 or stuck(self, t) then
		self:_next(t)
	end
	return true
end

function RUN.swing(_self, _t, _s, gap)
	return gap <= T.SwingReach
end

function RUN.parry(self, t, s, gap, enemy)
	if self.answeredAt then
		if enemy and enemy:isStunned(t) or t - self.answeredAt > 1 then
			if enemy then
				self:_retire(enemy, t)
			end
			self:_next(t)
		end
		return false
	elseif self.frozen then
		return true -- for as long as it takes
	end
	local humanoid = enemy and enemy.humanoid
	local from, to = enemy and enemy:position(), self.me:position()
	if not enemy or not humanoid or not from or not to then
		return false
	end
	-- It comes to you, once you're through the door.
	if s <= T.Doors.swing + 1 then
		humanoid:Move(Vector3.zero)
	elseif gap > T.AttackAt then
		enemy:setWalkSpeed(T.EnemySpeed)
		humanoid:Move(flat(to - from).Unit)
	elseif standing(self) then
		self:_freeze(enemy, t)
	end
	return self.frozen
end

function RUN.dash(self, t, s, _gap, enemy)
	if self.answeredAt then
		if s > T.Enemies.dash + 4 or t - self.answeredAt > 1 then
			self:_next(t)
		end
		return false
	elseif self.frozen then
		return true
	end
	if enemy and s >= T.Enemies.dash - T.DashAt and standing(self) then
		self:_freeze(enemy, t)
	end
	return self.frozen
end

function RUN.grab(self, t)
	if self.carrierC == self.me then
		self:_next(t)
	end
	return true
end

function RUN.bash(self, t, _s, gap, enemy)
	if enemy and enemy.bashedBy then
		self:_retire(enemy, t)
		self:_next(t)
		return false
	end
	return gap <= T.BashReach
end

function RUN.score()
	return true
end

RUN[TutorialRules.DONE] = function(self, t)
	if t >= self.doneAt then
		self.over = true
	end
	return false
end

-- Practice.update calls this where its dummy decides whether to swing.
function Lesson._dummyThink(self: any, t: number)
	local pos = self.me:position()
	if not pos or not self.me:isValid() then
		return
	end
	local step = TutorialRules.step(self.progress)
	local enemy: Combatant? = self.enemies[step]
	local at = if enemy and enemy:isValid() then enemy:position() else nil
	if (T.Enemies :: any)[step] and not at and t - self.progress.stepAt > T.NoShow then
		self:_next(t) -- the enemy never turned up (its rig failed to build): don't leave them waiting
		return
	end
	local ready = RUN[step](self, t, pos.Z - self.room.origin.Z, if at then flat(at - pos).Magnitude else math.huge, if at then enemy else nil)
	if TutorialRules.step(self.progress) == step and ready ~= self.ready then
		self.ready = ready
		self:_send(nil)
	end
	if TutorialRules.expired(self.progress, t, T.MaxTime, T.StuckTime) then
		self.over = true
	end
end

----------------------------------------------------------------------------
-- Who gets one

local Tutorial = {}

local lessons: { [Player]: any } = {}
local slots: { [number]: Player } = {} -- which lane is whose
local deciding: { [Player]: boolean } = {} -- their profile is still loading
local toAsk: { [Player]: boolean } = {} -- new: gets the popup as soon as they stand in the lobby
local asked: { [Player]: { closesAt: number, shown: boolean } } = {} -- the popup is theirs until then (os.clock()); shown: they see it
local due: { [Player]: string } = {} -- said yes: still to do it, from this step on
local bodySeen: { [Player]: { body: Model, at: number } } = {}
local lobbyAt = Vector3.zero
local isPlaying: (Player) -> boolean -- Tutorial.start

-- The lesson this player is in, if any. It takes the same player* calls as Match and Practice.
function Tutorial.lesson(player: Player?): any
	return player and lessons[player]
end

-- In a lesson, waiting for one, being asked, or we don't know yet whether to ask: not to be put in a match.
function Tutorial.busy(player: Player): boolean
	return lessons[player] ~= nil or due[player] ~= nil or asked[player] ~= nil or toAsk[player] == true or deciding[player] == true
end

local function finish(player: Player, toLobby: boolean)
	local lesson = lessons[player]
	lessons[player] = nil
	for slot, owner in slots do
		if owner == player then
			slots[slot] = nil
		end
	end
	if lesson then
		lesson:leave(player, toLobby)
	end
end

-- Whatever happens to them next (a match) comes first: no popup, out of the lane, and it isn't started again this time.
-- Someone still to be asked (a slow profile) is asked when they're back in the lobby.
function Tutorial.cancel(player: Player)
	if asked[player] or due[player] then
		if asked[player] then
			OfferRemote:FireClient(player, false)
		end
		asked[player], due[player] = nil, nil
		finish(player, false)
		Progress.tutorialOver(player, false)
	end
end

local function ask(player: Player)
	toAsk[player], asked[player] = nil, { closesAt = os.clock() + T.OfferTime, shown = false }
	OfferRemote:FireClient(player, true)
end

-- Their device shows the popup (it waits for a panel they had open). Only now is their one offer used up.
function Tutorial.shown(player: Player)
	local offer = asked[player]
	if offer and not offer.shown then
		offer.shown, offer.closesAt = true, os.clock() + T.OfferTime
		Progress.tutorialOffered(player)
		Telemetry.tutorial(player, TutorialRules.OFFERED)
	end
end

-- What they said to the popup. Counts once, and only while it is up.
function Tutorial.answer(player: Player, yes: boolean)
	local offer = asked[player]
	if not offer or not offer.shown then
		return
	end
	asked[player] = nil
	if yes then
		due[player] = TutorialRules.STEPS[1]
		Telemetry.tutorial(player, TutorialRules.ACCEPTED)
	else
		Progress.tutorialOver(player, false)
	end
end

local function begin(player: Player, character: Model, step: string)
	local slot = 1
	while slots[slot] do
		slot += 1
	end
	slots[slot] = player
	lessons[player] = Lesson.new(player, character, T.Origin + Vector3.new((slot - 1) * T.Spacing, 0, 0), lobbyAt, step)
end

local function joined(player: Player)
	deciding[player] = true
	local t0 = os.clock()
	while player.Parent and Progress.isNew(player) == nil do
		if os.clock() - t0 >= T.DecideWithin then
			deciding[player] = nil -- slow to load: don't keep them from playing. If they are new, the popup waits for the lobby
		end
		task.wait(0.1)
	end
	if player.Parent and Progress.isNew(player) then
		Telemetry.onboarding(player, TutorialRules.JOINED) -- before any ad and the loading: leaving there shows in the funnel
		toAsk[player] = true
	end
	deciding[player] = nil
end

-- In the lobby, with a body to move and the game in front of them. Roblox still places a new body on its spawn just
-- after it appears: wait that out. And only once their device has loaded the game and shown any ad before it.
local function settled(player: Player): boolean
	local character = player.Character
	if not character or isPlaying(player) then
		return false
	end
	local seen = bodySeen[player]
	if not seen or seen.body ~= character then
		seen = { body = character, at = os.clock() }
		bodySeen[player] = seen
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return player.Presence == Enum.PlayerPresence.Connected and os.clock() - seen.at >= T.BodyDelay
		and humanoid ~= nil and humanoid.Health > 0 and character:FindFirstChild("HumanoidRootPart") ~= nil
end

function Tutorial.update(dt: number)
	for player, lesson in lessons do
		if not lesson.closed then
			lesson:update(dt)
		end
		if lesson.closed or player.Character ~= lesson.me.model then -- they reset, or got a new body
			due[player] = TutorialRules.resume(TutorialRules.step(lesson.progress))
			if due[player] == TutorialRules.DONE then
				due[player] = nil
			end
			finish(player, false)
		elseif lesson.over then
			due[player] = nil
			finish(player, true)
			Progress.tutorialOver(player, false) -- out of time; does nothing if they finished
		end
	end
	for player in toAsk do
		if settled(player) then
			ask(player)
		end
	end
	for player, offer in asked do
		if os.clock() >= offer.closesAt then
			Tutorial.cancel(player) -- never shown: they are asked on their next visit
		end
	end
	for player, step in due do
		if not lessons[player] and settled(player) then
			begin(player, player.Character :: Model, step)
		end
	end
end

-- playing: is this player in a match or practice right now?
function Tutorial.start(lobbySpawn: Vector3, playing: (Player) -> boolean)
	lobbyAt, isPlaying = lobbySpawn, playing
	if not T.Enabled then
		return
	end
	Players.PlayerAdded:Connect(joined)
	for _, player in Players:GetPlayers() do
		task.spawn(joined, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		Tutorial.cancel(player)
		deciding[player], toAsk[player], bodySeen[player] = nil, nil, nil
	end)
end

return Tutorial
