--!strict
-- One match at a time, on the arena its mode uses: owns combatants, the physical bomb, scoring,
-- AFK checks and state broadcasts.
-- Pure timing/scoring logic lives in Shared.Rules (MatchRules, BombRules); this file wires it to the world.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Teams = game:GetService("Teams")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local MapRules = require(Shared.Rules.MapRules)
local PressRules = require(Shared.Rules.PressRules)
local MatchRules = require(Shared.Rules.MatchRules)
local BombRules = require(Shared.Rules.BombRules)
local LateJoinRules = require(Shared.Rules.LateJoinRules)
local SpawnRules = require(Shared.Rules.SpawnRules)
local CombatRules = require(Shared.Rules.CombatRules)
local AntiCheatRules = require(Shared.Rules.AntiCheatRules)
local StatsRules = require(Shared.Rules.StatsRules)

local World = require(script.Parent.World)
local Combatant = require(script.Parent.Combatant)
local Combat = require(script.Parent.Combat)
local Bots = require(script.Parent.Bots)
local Telemetry = require(script.Parent.Telemetry)
local PlayerStats = require(script.Parent.PlayerStats)
local Progress = require(script.Parent.Progress)

type Combatant = Combatant.Combatant

local MatchStateRemote = Net.event("Match_State")
local BombStateRemote = Net.event("Bomb_State")
local NotifyRemote = Net.event("Notify")
local AfkRemote = Net.event("Afk_Warning")
local SkidEndRemote = Net.event("Move_SkidEnd")
local FxRemote = Net.unreliable("Fx_Play")
local CueRemote = Net.event("Fx_Cue") -- reliable: cues players act on

export type Mode = "FFA" | "Team2" | "Team4"

local function isTeamMode(mode: Mode): boolean
	return mode ~= "FFA"
end

-- Palette team colours plus extra hues for bigger free-for-alls. No red (danger) or gold (core).
local FFA_COLORS = {
	Config.Palette.Orange,
	Config.Palette.Blue,
	Config.Palette.Green,
	Config.Palette.Violet,
	Color3.fromRGB(255, 92, 200), -- hot pink
	Color3.fromRGB(40, 225, 175), -- mint
}
local Match = {}
Match.__index = Match

export type Match = typeof(setmetatable(
	{} :: {
		pitch: World.Pitch, -- the arena of the current (or last) match
		mapCursor: number,
		pitches: { [string]: World.Pitch },
		lobby: World.Lobby,
		mode: Mode,
		botsEnabled: boolean,
		rules: MatchRules.Match,
		bomb: BombRules.Bomb,
		bombPart: Part,
		bombWeld: Weld?,
		highlightedCarrier: Combatant?,
		roster: { Combatant },
		byPlayer: { [Player]: Combatant },
		message: string?,
		lastBroadcast: number,
		acLast: { [Combatant]: { pos: Vector3, t: number, strikes: number } },
		-- Each side's scoreboard label and colour, fixed at match start (survives the player leaving).
		sideInfo: { [string]: { label: string, color: Color3 } },
		generation: number, -- bumped per match start, so deferred work can tell its match is gone
		onFinished: (() -> ())?,
		onAfk: ((Player) -> ())?, -- a player was sent to the lobby for being AFK
		beforeStart: (({ Player }) -> ())?, -- called with the players just before they're placed (Practice lets them go)
		resetSlot: { [Combatant]: number }, -- everyone's own spawn from the last kick-off or goal reset
		sitOut: { [number]: boolean }, -- user ids an admin sent to the lobby: not back in this match, even by rejoining the server
		isBusy: ((Player) -> boolean)?, -- in the practice room: left there until the next match, not pulled into this one
		isLearning: ((Player) -> boolean)?, -- being asked about the tutorial, or in it: not put in any match until that's done
		connections: { RBXScriptConnection },
		stats: StatsRules.Stats?, -- this match's (or the last one's) round stats
		finisherId: string?, -- who scored the match-winning goal
		winnerSide: string?, -- the last match's winner (nil: draw or not over)
		lastScorer: Combatant?,
	},
	Match
))

-- The running match's stats (one match at a time), for hooks that have no match handy.
local liveStats: StatsRules.Stats? = nil

-- Session totals of wins, goals and K.O.s, for the intermission standings (leaderstats; client/StandingsUi).
-- These and blocks also count toward the player's lifetime stats (PlayerStats; real players only: bots have none).
local LIFETIME_FIELD = { ["K.O.s"] = "kos", Wins = "wins", Goals = "goals", Blocks = "blocks" }
local function bumpLeaderstat(player: Player?, name: string)
	local folder = player and player:FindFirstChild("leaderstats")
	local value = folder and folder:FindFirstChild(name)
	if value and value:IsA("IntValue") then
		value.Value += 1
	end
	local field = LIFETIME_FIELD[name]
	if field then
		PlayerStats.add(player, field)
	end
end

Combat.onBlock = function(parrier: Combatant, _attacker: Combatant, t: number)
	Progress.onBlock(parrier, t)
	local row = liveStats and liveStats.rows[parrier.id]
	if liveStats and row and row.side == parrier.side then -- not a practice parry by someone who left this match
		StatsRules.add(liveStats, parrier.id, "blocks", 1)
		bumpLeaderstat(parrier.player, "Blocks")
	end
end

Combat.onBufferedParry = function(c: Combatant)
	Progress.onAction(c)
end

local function now(): number
	return workspace:GetServerTimeNow()
end

local function getTeam(name: string): Team
	local existing = Teams:FindFirstChild(name)
	if existing then
		return existing :: Team
	end
	local t = Instance.new("Team")
	t.Name = name
	t.TeamColor = BrickColor.new((Config.Teams :: any)[name].brick)
	t.AutoAssignable = false
	t.Parent = Teams
	return t
end

local function makeBombPart(parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = "Bomb"
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(2.6, 2.6, 2.6)
	p.Color = Color3.fromRGB(25, 25, 25)
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	local light = Instance.new("PointLight")
	light.Color = Config.Palette.CoreGold
	light.Range = 12
	light.Brightness = 2
	light.Parent = p
	local outline = Instance.new("Highlight")
	outline.Name = "Outline"
	outline.FillTransparency = 1
	outline.OutlineColor = Config.Highlight.BombOutline
	outline.OutlineTransparency = 0
	outline.DepthMode = Enum.HighlightDepthMode.Occluded
	outline.Parent = p

	-- Highlight outlines have a fixed hairline width, so the thick rim is a bright, unlit disc
	-- slightly wider than the bomb, always facing the camera and centred on it. The bomb's
	-- front half covers the middle, leaving a glowing ring around its edge that scales with distance.
	local diameter = p.Size.X + Config.Highlight.BombOutlineThickness * 2
	local ring = Instance.new("BillboardGui")
	ring.Name = "OutlineRing"
	ring.Size = UDim2.fromScale(diameter, diameter) -- scale units are studs
	ring.AlwaysOnTop = false -- depth-tested, so the bomb itself hides the centre
	ring.LightInfluence = 0
	ring.Brightness = Config.Highlight.BombOutlineBrightness
	ring.Adornee = p
	local disc = Instance.new("Frame")
	disc.Size = UDim2.fromScale(1, 1)
	disc.BackgroundColor3 = Config.Highlight.BombOutline
	disc.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = disc
	disc.Parent = ring
	ring.Parent = p

	p.Parent = parent
	return p
end

-- Show or hide the bomb together with its outline.
local function setBombVisible(p: Part, visible: boolean)
	p.Transparency = if visible then 0 else 1
	local outline = p:FindFirstChild("Outline") :: Highlight?
	if outline then
		outline.Enabled = visible
	end
	local ring = p:FindFirstChild("OutlineRing") :: BillboardGui?
	if ring then
		ring.Enabled = visible
	end
end

-- Weld the bomb in front of the carrier, held in both arms (clients pose the arms round it;
-- the hammer is hidden while carrying). It hangs off the upper torso with a fixed offset, so it
-- moves with the arms when the body bobs, jumps or leans back in a skid. Returns the weld, or nil
-- with no body.
local function weldBombToCarrier(p: Part, c: Combatant): Weld?
	local model, root = c.model, c.root
	if not model or not root then
		return nil
	end
	local torso = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso")
	local anchor: BasePart = if torso and torso:IsA("BasePart") then torso else root
	setBombVisible(p, true)
	p.Anchored = false
	local weld = Instance.new("Weld")
	weld.Part0 = anchor
	weld.Part1 = p
	weld.C0 = Config.Bomb.CarryOffset
	weld.Parent = p
	return weld
end

-- Shared with Practice, so its bomb looks and is held the same.
Match.makeBombPart = makeBombPart
Match.setBombVisible = setBombVisible
Match.weldBombToCarrier = weldBombToCarrier

-- pitches: arenas by name ("Rect", "Presses", "Plus"); each mode says which one it uses (Config.Modes).
function Match.new(pitches: { [string]: World.Pitch }, lobby: World.Lobby): Match
	local self = setmetatable({
		mapCursor = 1,
		pitch = pitches.Rect or pitches.Presses,
		pitches = pitches,
		lobby = lobby,
		mode = "Team2" :: Mode,
		botsEnabled = true, -- an admin can turn them off for this server (setBots)
		rules = MatchRules.new(Config.Match),
		bomb = BombRules.new(Config.Bomb),
		bombPart = makeBombPart(workspace), -- not inside an arena: it moves to whichever is in use
		bombWeld = nil :: Weld?,
		highlightedCarrier = nil :: Combatant?,
		roster = {},
		byPlayer = {},
		message = nil :: string?,
		lastBroadcast = 0,
		acLast = {},
		-- Bumped each time a bot's respawn is scheduled, so a superseded one (the goal reset brought
		-- the bot back early) does nothing. botRespawning: a body is being built right now.
		botRespawnSeq = {} :: { [Combatant]: number },
		botRespawning = {} :: { [Combatant]: boolean },
		botRespawnPending = {} :: { [Combatant]: boolean }, -- a respawn is scheduled and hasn't run yet
		resetSlot = {},
		sideInfo = {},
		stats = nil :: StatsRules.Stats?,
		finisherId = nil :: string?,
		winnerSide = nil :: string?,
		lastScorer = nil :: Combatant?,
		generation = 0,
		onFinished = nil :: (() -> ())?,
		onAfk = nil :: ((Player) -> ())?,
		beforeStart = nil :: (({ Player }) -> ())?,
		sitOut = {},
		isBusy = nil :: ((Player) -> boolean)?,
		isLearning = nil :: ((Player) -> boolean)?,
		connections = {},
	}, Match)
	self:_placeBombAtCentre()
	return self
end

----------------------------------------------------------------------------
-- MatchContext (used by Combat and Bots)

function Match.arenaModel(self: Match): Model
	return self.pitch.model
end

function Match.isLive(self: Match): boolean
	return self.rules.state == "Live"
end

function Match.isEnemy(_self: Match, a: Combatant, b: Combatant): boolean
	return a.side ~= b.side
end

function Match.combatants(self: Match): { Combatant }
	return self.roster
end

function Match.carrier(self: Match): Combatant?
	local id = self.bomb.carrier
	if not id then
		return nil
	end
	for _, c in self.roster do
		if c.id == id then
			return c
		end
	end
	return nil
end

-- The goal rings, for abilities that must not be built on one.
function Match.goalPads(self: Match): { World.GoalPad }
	local pads = {}
	for _, pad in self.pitch.goals do
		table.insert(pads, pad)
	end
	return pads
end

function Match.isIdle(self: Match): boolean
	return self.rules.state == "Idle"
end

function Match.combatantFor(self: Match, player: Player): Combatant?
	return self.byPlayer[player]
end

----------------------------------------------------------------------------
-- Bomb physical representation

function Match._clearWeld(self: Match)
	if self.bombWeld then
		self.bombWeld:Destroy()
		self.bombWeld = nil
	end
end

function Match._placeBombAt(self: Match, position: Vector3)
	self:_clearWeld()
	local p = self.bombPart
	p.Anchored = true
	setBombVisible(p, true)
	p.CFrame = CFrame.new(position)
end

function Match._placeBombAtCentre(self: Match)
	self:_placeBombAt(self.pitch.centre)
end

function Match._hideBomb(self: Match)
	self:_clearWeld()
	self.bombPart.Anchored = true
	setBombVisible(self.bombPart, false)
	self.bombPart.CFrame = CFrame.new(self.pitch.centre + Vector3.new(0, -20, 0))
end

function Match._attachBombTo(self: Match, c: Combatant)
	if not c.root then
		return
	end
	self:_clearWeld()
	self.bombWeld = weldBombToCarrier(self.bombPart, c)
end

function Match.dropBomb(self: Match, t: number)
	local carrier = self:carrier()
	local ev = self.bomb:drop(t)
	if not ev then
		return
	end
	Telemetry.holdEnd("drop", t)
	Progress.onDrop() -- after a K.O. (handled first) this keeps the pending steal
	local pos = if carrier then carrier:position() else nil
	local pitch = self.pitch
	local drop = pitch.clamp(pos or pitch.centre)
	if pitch.graph then
		local origin = Vector3.new(pitch.centre.X, pitch.floorY, pitch.centre.Z)
		-- A rejected move or disconnect drops at the last validated sample.
		local last = if carrier then carrier.acFramePos else nil
		local spot = PressRules.drop(pitch.graph.layout, pitch.clamp(last or drop) - origin)
		drop = origin + Vector3.new(spot.X, spot.Y, spot.Z)
	else
		drop = Vector3.new(drop.X, pitch.floorY + 1.5, drop.Z)
	end
	self:_placeBombAt(drop)
	FxRemote:FireAllClients("drop", drop)
	self:_broadcastBomb(t)
end

----------------------------------------------------------------------------
-- Setup / teardown

function Match._addCombatant(self: Match, c: Combatant)
	table.insert(self.roster, c)
	Telemetry.register(c) -- no-op before the match starts recording
	if self.stats then
		StatsRules.ensure(self.stats, c.id, c.name, c.side, c.player == nil)
	end
	Progress.joined(c) -- no-op before the match starts
	if c.player then
		self.byPlayer[c.player] = c
	end
	Telemetry.roster(self.roster, now())
end

function Match._spawnPoint(self: Match, c: Combatant, index: number): (Vector3, Vector3)
	if isTeamMode(self.mode) then
		local list = self.pitch.teamSpawns[c.side]
		return list[((index - 1) % #list) + 1], self.pitch.centre
	end
	local list = self.pitch.ffaSpawns
	return list[((index - 1) % #list) + 1], self.pitch.centre
end

-- Where `c` comes into the running match. Before a kick-off or between goals everyone stands on their own spawn, so
-- it's the one the reset kept for them (or, for a newcomer, one kept for nobody). In play, one with nobody near it.
-- Never blindly random: that put players inside a teammate.
function Match._spawnFor(self: Match, c: Combatant): (Vector3, Vector3)
	local state = self.rules.state
	local lined = state == "Countdown" or state == "GoalPause"
	local slot = if lined then self.resetSlot[c] else nil
	if not slot then
		local bodies: { Vector3 } = {}
		for _, other in self.roster do
			if other == c then
				continue
			end
			local pos = if other:isValid() then other:position() else nil
			if pos then
				table.insert(bodies, pos)
			end
			if lined and self.resetSlot[other] then
				table.insert(bodies, (self:_spawnPoint(other, self.resetSlot[other]))) -- theirs, even if they aren't back yet
			end
		end
		local spawns = if isTeamMode(self.mode) then self.pitch.teamSpawns[c.side] else self.pitch.ffaSpawns
		slot = SpawnRules.pick(spawns :: any, bodies :: any, Config.Match.SpawnClearance, math.random())
		if lined then
			self.resetSlot[c] = slot
		end
	end
	return self:_spawnPoint(c, slot :: number)
end

function Match._teleport(self: Match, c: Combatant, t: number, pos: Vector3, look: Vector3)
	c:teleport(t, pos, look)
	local rec = self.acLast[c]
	if rec and c.acFramePos then
		rec.pos, rec.t = c.acFramePos, t
	end
end

-- The goal reset: everyone back to a spawn. The knocked-out come back now instead of waiting
-- out their respawn timer (their K.O. body was being teleported to the spawn instead, which
-- looked like a bot standing where none should be, while the player sat on the K.O. screen).
-- Everyone's dash is ready again (Config.Combat.DashResetOnGoal).
function Match._respawnAll(self: Match, t: number)
	Bots.newRound()
	local counters: { [string]: number } = {}
	local revived = 0
	self.resetSlot = {}
	for i, c in self.roster do
		if Config.Combat.DashResetOnGoal then
			Combat.refreshDash(c, t)
		end
		local key = if isTeamMode(self.mode) then c.side else "ffa"
		counters[key] = (counters[key] or 0) + 1
		local idx = if isTeamMode(self.mode) then counters[key] else i
		self.resetSlot[c] = idx
		if not c:isValid() then
			-- One new body at a time: several in the same frame stall the server, and every phone.
			self:_reviveNow(c, revived * Config.Match.BodyStagger)
			revived += 1
			continue
		end
		local pos, look = self:_spawnPoint(c, idx)
		Combat.cancelWindup(c, t) -- clients drop its telegraph and any slam warning
		self:endSkid(c, t, true)
		self:_teleport(c, t, pos, look)
		c:resetCombatState()
	end
end

-- Bring a knocked-out combatant back immediately (goal reset). Players get a new character,
-- which onCharacterAdded places and protects; their pending timed respawn then sees the new
-- character and does nothing. Bots get a new body after `delay` seconds (never later than the goal pause
-- allows); their pending one is superseded. Both come back at their own spawn (_spawnFor).
function Match._reviveNow(self: Match, c: Combatant, delay: number)
	local player = c.player
	if player then
		local body = c.model
		task.spawn(function()
			if player.Parent and self.byPlayer[player] == c and (player.Character == body or player.Character == nil) then
				player:LoadCharacter()
			end
		end)
		return
	end
	if self.botRespawning[c] then
		return -- already building a body; it's placed at a spawn when done
	end
	self:_scheduleBotRespawn(c, delay)
end

-- The one way a bot respawn is scheduled: supersedes any earlier one (seq) and marks it pending,
-- so the per-frame check doesn't queue another.
function Match._scheduleBotRespawn(self: Match, c: Combatant, delay: number)
	local seq = (self.botRespawnSeq[c] or 0) + 1
	self.botRespawnSeq[c] = seq
	self.botRespawnPending[c] = true
	task.delay(delay, function()
		self:_respawnBot(c, seq)
	end)
end

-- Build a new body for a knocked-out bot and put it at a spawn (_spawnFor), unless the match ended or a
-- newer respawn superseded this one (seq). Yields while the body builds.
function Match._respawnBot(self: Match, c: Combatant, seq: number)
	if self.botRespawnSeq[c] == seq then
		self.botRespawnPending[c] = nil -- this one runs now (or finds nothing to do)
	end
	local state = self.rules.state
	if state == "Idle" or state == "Results" or not table.find(self.roster, c) or self.botRespawnSeq[c] ~= seq
		or self.botRespawning[c] or c:isValid()
	then
		return
	end
	self.botRespawning[c] = true
	Bots.respawn(c, self.pitch.botFolder)
	self.botRespawning[c] = nil
	-- Building the body yields: the match may have ended meanwhile, so don't leave it standing there.
	if self.rules.state == "Idle" or self.rules.state == "Results" or not table.find(self.roster, c) then
		Bots.despawn(c)
		return
	end
	if not c:isValid() then
		-- The rig failed to build: try again shortly rather than leave the bot out of play.
		self:_scheduleBotRespawn(c, 1)
		return
	end
	local spawnPos, look = self:_spawnFor(c)
	self:_teleport(c, now(), spawnPos, look)
	c:resetCombatState()
	c:protect(now(), Config.Combat.SpawnProtection)
end

-- Vote previews the same choice that start resolves before building bodies.
function Match.nextMap(self: Match, mode: Mode): (string?, number)
	local cfg = (Config.Modes :: any)[mode]
	if cfg.maps then
		local id, cursor = MapRules.peek(cfg.maps, self.mapCursor, self.pitches, Config.ForceMap)
		if id then
			return id, cursor
		end
	end
	return if self.pitches[cfg.pitch] then cfg.pitch else nil, self.mapCursor
end

function Match.start(self: Match, mode: Mode, players: { Player })
	local map, nextCursor = self:nextMap(mode)
	if not map then
		return
	end
	local modeCfg = (Config.Modes :: any)[mode]
	self.generation += 1
	self.mode = mode
	self.pitch = self.pitches[map]
	self.roster = {}
	self.byPlayer = {}
	self.acLast = {}
	self.sideInfo = {}
	self.message = nil
	self.sitOut = {} -- an admin's "send to lobby" lasted for that match only
	for _, player in Players:GetPlayers() do
		player:SetAttribute("BR_SitOut", nil)
	end

	local sides: { string } = {}
	if isTeamMode(mode) then
		-- Deal players round the teams, then fill every team up to its size with bots.
		sides = table.clone(modeCfg.teams)
		for _, side in sides do
			self.sideInfo[side] = { label = side, color = (Config.Teams :: any)[side].color }
		end
		for i, player in players do
			local side = sides[((i - 1) % #sides) + 1]
			local c = Combatant.new("P" .. player.UserId, player.DisplayName, player, side, (Config.Teams :: any)[side].color)
			self:_addCombatant(c)
			player.Team = getTeam(side)
			player.Neutral = false
		end
		-- Building a bot yields, and a human can leave meanwhile: recount the roster until every side is full.
		local function emptiest(): string?
			local n: { [string]: number } = {}
			for _, c in self.roster do
				n[c.side] = (n[c.side] or 0) + 1
			end
			for _, side in sides do
				if (n[side] or 0) < modeCfg.teamSize then
					return side
				end
			end
			return nil
		end
		local side = emptiest()
		while side and self.botsEnabled and self:_humanCount() > 0 do
			local bot = Bots.spawn(self.pitch.botFolder, side, (Config.Teams :: any)[side].color)
			if not self.botsEnabled then -- turned off while its body was built
				Bots.despawn(bot)
				break
			end
			self:_addCombatant(bot)
			task.wait(Config.Match.BodyStagger) -- one body at a time: together they froze the server and every screen
			side = emptiest()
		end
	else
		local colorIndex = 0
		local function nextColor(): Color3
			colorIndex += 1
			return FFA_COLORS[((colorIndex - 1) % #FFA_COLORS) + 1]
		end
		for _, player in players do
			local id = "P" .. player.UserId
			local c = Combatant.new(id, player.DisplayName, player, id, nextColor())
			self:_addCombatant(c)
			self.sideInfo[id] = { label = c.name, color = c.color }
		end
		-- Recounted each time, as above: a human can leave between two bots.
		while #self.roster < Config.Modes.FFA.minCombatants and self.botsEnabled and self:_humanCount() > 0 do
			local c = Bots.spawn(self.pitch.botFolder, "", nextColor())
			if not self.botsEnabled then
				Bots.despawn(c)
				break
			end
			c.side = c.id
			self:_addCombatant(c)
			self.sideInfo[c.id] = { label = c.name, color = c.color }
			task.wait(Config.Match.BodyStagger)
		end
	end

	-- Only now, so nobody waits in the practice room without a hammer while the bots are built.
	-- Not `players`: someone sent to the lobby meanwhile may have gone back into practice.
	if self.beforeStart then
		local still = {}
		for player in self.byPlayer do
			table.insert(still, player)
		end
		self.beforeStart(still)
	end

	-- Building bots yields (rules are still Idle meanwhile). If every human left in that time,
	-- don't run a bots-only match: tidy up and stay Idle so the lobby vote carries on.
	if self:_humanCount() == 0 then
		self:_cleanup()
		return
	end

	local t = now()
	for _, c in self.roster do
		if not isTeamMode(mode) then
			table.insert(sides, c.side)
		end
		local player = c.player
		if player then
			if player.Character then
				c:attach(player.Character)
			end
		end
	end

	self.mapCursor = nextCursor
	self:_kickOff(sides, t)
end

-- 0-0, a full clock and the countdown, for the roster as it stands.
function Match._kickOff(self: Match, sides: { string }, t: number)
	self.bomb:reset()
	self:_placeBombAtCentre()
	self.rules:start(sides, t)
	self:_respawnAll(t)
	Telemetry.begin(self.mode, self.pitch.name, t, self.roster)
	self.stats = StatsRules.new()
	self.winnerSide = nil
	self.finisherId = nil
	self.lastScorer = nil
	liveStats = self.stats
	for _, c in self.roster do
		StatsRules.ensure(self.stats, c.id, c.name, c.side, c.player == nil)
	end
	Progress.matchStart(self.roster)
	self:_broadcast(t)
	self:_broadcastBomb(t)
end

-- Admin tools (server/Admin) -----------------------------------------------------------------------

-- Start the running match over with the same players. Nothing is paid for the part already played.
function Match.restart(self: Match): boolean
	local state = self.rules.state
	if state == "Idle" or state == "Results" then
		return false
	end
	local t = now()
	Telemetry.finish(t, false, nil)
	Combat.clearAbilities(self :: any, t)
	Progress.matchEnd(self.roster, nil, false)
	self.message = nil
	self:_kickOff(self.rules.sides, t)
	return true
end

-- Stop the running match with no result: everyone back to the lobby.
function Match.abort(self: Match): boolean
	if self.rules.state == "Idle" then
		return false
	end
	local t = now()
	for _, c in self.roster do -- mid-swing or mid-slide: clients must drop what they predicted
		if c:isValid() then
			Combat.cancelWindup(c, t)
			self:endSkid(c, t, true)
			c:resetCombatState()
		end
	end
	self.rules:forfeit(nil, t)
	self.rules.state = "Idle"
	self:_cleanup()
	return true
end

-- Bots on or off in this server, at once. Turned back on, they fill a team match straight away and a
-- free-for-all from the next one.
function Match.setBots(self: Match, on: boolean)
	if self.botsEnabled == on then
		return
	end
	self.botsEnabled = on
	local state = self.rules.state
	if state == "Results" then
		return -- the bodies go with the match
	elseif not on then -- while Idle too: a match may be filling up
		local t = now()
		for i = #self.roster, 1, -1 do
			local c = self.roster[i]
			if not c.player then
				self:_removeBot(c, t)
			end
		end
		if state ~= "Idle" then
			self:_broadcast(t)
		end
	elseif state ~= "Idle" and isTeamMode(self.mode) then
		local k = 0
		for _, side in self.rules.sides do
			for _ = self:_sideCount(side) + 1, (Config.Modes :: any)[self.mode].teamSize do
				task.delay(k * Config.Match.BodyStagger, function()
					self:_backfill(side)
				end)
				k += 1
			end
		end
	end
end

-- Take a bot out of the match for good, its line in the round stats included.
function Match._removeBot(self: Match, c: Combatant, t: number)
	if c:isValid() then
		Combat.cancelWindup(c, t) -- clients drop its telegraph and any slam warning
	end
	self:_takeOut(c, t)
	self.botRespawnSeq[c], self.botRespawnPending[c] = nil, nil
	if self.stats then
		StatsRules.remove(self.stats, c.id)
	end
	Bots.despawn(c)
end

function Match._sideCount(self: Match, side: string): number
	local n = 0
	for _, c in self.roster do
		n += if c.side == side then 1 else 0
	end
	return n
end

-- Back to the lobby (spread out a little so a full match doesn't land in one heap). A player who
-- is dead right now needs nothing: Roblox respawns them at the lobby spawn.
function Match._returnPlayerToLobby(self: Match, player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character and humanoid and humanoid.Health > 0 then
		local offset = Vector3.new(math.random(-8, 8), 0, math.random(-4, 4))
		character:PivotTo(CFrame.new(self.lobby.spawn + offset) * CFrame.Angles(0, math.pi, 0)) -- facing the bays
		humanoid.WalkSpeed = 16
	end
	player.Team = nil
	player.Neutral = true
	AfkRemote:FireClient(player, nil) -- clear any AFK warning
end

function Match._cleanup(self: Match)
	Telemetry.finish(now(), false, nil) -- no-op if the match already finished with a result
	Combat.clearAbilities(self :: any, now())
	Progress.matchEnd(self.roster, nil, false) -- no-op if it already ended with a result (abandoned: nothing paid)
	local gone = 0
	for _, c in self.roster do
		local player = c.player
		if player then
			c:detachVisuals()
			if player.Parent then
				self:_returnPlayerToLobby(player)
			end
		else
			-- The bots go one by one: all at once, their hundreds of parts froze the server for a quarter of a second.
			gone += 1
			task.delay(gone * Config.Match.BodyStagger, Bots.despawn, c)
		end
	end
	self.roster = {}
	self.byPlayer = {}
	self.acLast = {}
	self.resetSlot = {}
	self.botRespawnSeq = {}
	self.botRespawning = {}
	self.botRespawnPending = {}
	self.bomb:reset()
	self:_placeBombAtCentre()
	self.message = nil
	self:_broadcast(now())
	self:_broadcastBomb(now())
	if self.onFinished then
		self.onFinished()
	end
end

-- Take a combatant off the roster: drop the bomb, end the skid, and in a free-for-all remove their side.
function Match._takeOut(self: Match, c: Combatant, t: number)
	if self:carrier() == c then
		self:dropBomb(t)
	end
	self:endSkid(c, t, true) -- sent to the lobby mid-match: the client must drop its predicted skid
	c:detachVisuals()
	if c.player then
		self.byPlayer[c.player] = nil
		Progress.left(c.player)
	end
	local idx = table.find(self.roster, c)
	if idx then
		table.remove(self.roster, idx)
	end
	self.acLast[c] = nil
	Telemetry.roster(self.roster, t)
	local state = self.rules.state
	if not isTeamMode(self.mode) and state ~= "Idle" and state ~= "Results" then
		self.rules:removeSide(c.side)
	end
end

-- Take a player out of the match (they left the server, or were sent to the lobby).
function Match.removePlayer(self: Match, player: Player)
	local c = self.byPlayer[player]
	if not c then
		return
	end
	self:_takeOut(c, now())
	local state = self.rules.state
	if self:_humanCount() == 0 then
		self:abort() -- no humans left: end immediately
	elseif isTeamMode(self.mode) and state ~= "Idle" and state ~= "Results" then
		self:_backfill(c.side)
	end
end

function Match._humanCount(self: Match): number
	local humans = 0
	for _, c in self.roster do
		if c.player then
			humans += 1
		end
	end
	return humans
end

-- Team modes: a bot takes the slot of a player who left mid-match. Building the body yields, so
-- re-check the match afterwards and discard the bot if that match is over.
function Match._backfill(self: Match, side: string)
	if not self.botsEnabled then
		return
	end
	local generation = self.generation
	task.spawn(function()
		local bot = Bots.spawn(self.pitch.botFolder, side, (Config.Teams :: any)[side].color)
		local state = self.rules.state
		if self.generation ~= generation or state == "Idle" or state == "Results" or self:_humanCount() == 0
			or not self.botsEnabled or self:_sideCount(side) >= (Config.Modes :: any)[self.mode].teamSize -- turned off and on meanwhile
		then
			Bots.despawn(bot)
			return
		end
		self:_addCombatant(bot)
		local pos, look = self:_spawnFor(bot)
		local t = now()
		self:_teleport(bot, t, pos, look)
		bot:resetCombatState()
		bot:protect(t, Config.Combat.SpawnProtection)
	end)
end

-- The bot on `side` that makes way for a player.
function Match._spareBot(self: Match, side: string): Combatant?
	local bots, list = {}, {}
	local bombPos = self.bombPart.Position
	for _, c in self.roster do
		if c.side == side and not c.player then
			local pos = c:position()
			table.insert(bots, c)
			table.insert(list, {
				carrying = self:carrier() == c,
				down = not c:isValid(),
				distance = if pos then (pos - bombPos).Magnitude else 0,
			})
		end
	end
	local i = LateJoinRules.bot(list)
	return if i then bots[i] else nil
end

-- Put a player from the lobby into the running team match, in place of a bot (or in an empty slot). False if
-- it's too late, there's no room, or they have no body yet: Vote asks again on its next poll.
function Match.joinLate(self: Match, player: Player): boolean
	local rules = self.rules
	local t = now()
	if self.sitOut[player.UserId] then
		player:SetAttribute("BR_SitOut", true) -- for the HUD, if they left the server and came back
		return false
	end
	if not Config.LateJoin.Enabled or not isTeamMode(self.mode) or self.byPlayer[player]
		or not LateJoinRules.open(rules.state, rules:timeLeft(t), rules.suddenDeath, rules.pendingWinner ~= nil, Config.LateJoin.MinTimeLeft)
	then
		return false
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 or not character:FindFirstChild("HumanoidRootPart") then
		return false
	end

	local humans: { [string]: number } = {}
	for _, c in self.roster do
		if c.player then
			humans[c.side] = (humans[c.side] or 0) + 1
		end
	end
	local options = {}
	for _, side in rules.sides do
		table.insert(options, { side = side, humans = humans[side] or 0, score = rules.scores[side] or 0 })
	end
	local id = "P" .. player.UserId
	local row = self.stats and self.stats.rows[id]
	local teamSize = (Config.Modes :: any)[self.mode].teamSize
	local side = LateJoinRules.side(options, teamSize, if row then row.side else nil)
	if not side then
		return false
	end
	if self:_sideCount(side) >= teamSize then
		local bot = self:_spareBot(side)
		if not bot then
			return false -- its only bot is carrying the bomb
		end
		self:_removeBot(bot, t)
	end

	local c = Combatant.new(id, player.DisplayName, player, side, (Config.Teams :: any)[side].color)
	self:_addCombatant(c)
	player.Team = getTeam(side)
	player.Neutral = false
	c:attach(character)
	local pos, look = self:_spawnFor(c)
	self:_teleport(c, t, pos, look)
	c:resetCombatState()
	c:protect(t, Config.Combat.SpawnProtection)
	NotifyRemote:FireClient(player, ("You're in! You're on %s."):format(string.upper(self:_sideLabel(side))))
	self:_broadcast(t)
	return true
end

-- Send a player who's still in the server back to the lobby mid-match. sitOut: they stay there until the next
-- match (an admin sent them), instead of joining this one again.
function Match.sendToLobby(self: Match, player: Player, message: string?, sitOut: boolean?)
	if not self.byPlayer[player] then
		return
	end
	if sitOut then
		self.sitOut[player.UserId] = true
		player:SetAttribute("BR_SitOut", true)
	end
	self:removePlayer(player)
	if player.Parent then
		self:_returnPlayerToLobby(player)
		if message then
			NotifyRemote:FireClient(player, message)
		end
	end
end

-- A player in this match respawned (after being eliminated, or a reset): rebind, put them back on
-- the pitch and give them spawn protection.
function Match.onCharacterAdded(self: Match, player: Player, character: Model)
	local c = self.byPlayer[player]
	if not c then
		return
	end
	if self:carrier() == c then
		self:dropBomb(now())
	end
	c:attach(character)
	self.acLast[c] = nil
	c:resetCombatState()
	c:protect(now(), Config.Combat.SpawnProtection)
	task.defer(function()
		if self.byPlayer[player] == c and c.model == character then
			local pos, look = self:_spawnFor(c)
			self:_teleport(c, now(), pos, look)
		end
	end)
end

----------------------------------------------------------------------------
-- Per-frame update

-- A combatant's side colour as the scoreboard shows it (team colour, or its own colour in FFA).
function Match._sideColor(self: Match, c: Combatant): Color3
	local info = self.sideInfo[c.side]
	return if info then info.color else c.color
end

function Match._sideLabel(self: Match, side: string): string
	local info = self.sideInfo[side]
	return if info then info.label else side
end

function Match._handleRuleEvents(self: Match, events: { MatchRules.Event }, t: number)
	for _, ev in events do
		if ev.kind == "LiveStarted" then
			self.message = "GO!"
		elseif ev.kind == "PauseEnded" then
			self.message = "GO!"
			self.bomb:reset()
			self:_placeBombAtCentre()
			self:_broadcastBomb(t)
		elseif ev.kind == "SuddenDeath" then
			self.message = "SUDDEN DEATH - next goal wins!"
		elseif ev.kind == "MatchEnded" then
			local winner = (ev :: any).winner :: string?
			self.message = if winner then (self:_sideLabel(winner) .. " WINS!") else "DRAW"
			Telemetry.finish(t, true, winner)
			local scorer = self.lastScorer
			self.finisherId = if winner and (ev :: any).reason == "Goals" and scorer and scorer.side == winner
				then scorer.id
				else nil
			self.winnerSide = winner
			Progress.matchEnd(self.roster, winner, true)
			if winner then
				for _, c in self.roster do
					if c.side == winner then
						bumpLeaderstat(c.player, "Wins")
						-- Winning bots celebrate with a few hops (players' own clients do theirs).
						local humanoid = c.humanoid
						if not c.player and humanoid then
							for k = 0, 2 do
								task.delay(0.4 + k * 0.75, function()
									if humanoid.Parent and humanoid.Health > 0 then
										humanoid.Jump = true
									end
								end)
							end
						end
					end
				end
			end
			for _, c in self.roster do
				self:endSkid(c, t, true)
			end
			self:_hideBomb()
			self.bomb:reset()
			self:_broadcastBomb(t)
		elseif ev.kind == "ResultsEnded" then
			self:_cleanup()
			return
		end
		self:_broadcast(t)
	end
end

function Match._scoreGoal(self: Match, carrier: Combatant, t: number)
	Telemetry.goal(carrier, t)
	local fuseLeft = self.bomb:fuseAt(t)
	self.bomb:score(t)
	local pos = carrier:position() or self.pitch.centre
	FxRemote:FireAllClients("goal", pos, carrier.color)
	if fuseLeft <= Config.Match.PhotoFinishFuse then
		CueRemote:FireAllClients("photoFinish", pos, {
			fuseLeft = math.floor(fuseLeft * 10 + 0.5) / 10,
			scorer = carrier.name,
			color = self:_sideColor(carrier),
		})
	end
	self:_hideBomb()
	self:_broadcastBomb(t)
	local events = self.rules:goal(carrier.side, t)
	if self.stats then
		StatsRules.add(self.stats, carrier.id, "goals", 1)
	end
	bumpLeaderstat(carrier.player, "Goals")
	local byId = {}
	for _, c in self.roster do
		byId[c.id] = c
	end
	Progress.onGoal(carrier, byId, t)
	self.lastScorer = carrier -- FINISHER, if MatchEnded confirms this goal won it
	self.message = carrier.name .. " SCORES!"
	self:_broadcast(t)
	self:_handleRuleEvents(events, t)
	if self.rules.state == "GoalPause" then
		self:_respawnAll(t)
	end
end

function Match._explode(self: Match, carrierId: string, t: number)
	Progress.onBombReset()
	local carrier: Combatant? = nil
	for _, c in self.roster do
		if c.id == carrierId then
			carrier = c
		end
	end
	Telemetry.holdEnd("explosion", t)
	local center = (carrier and carrier:position()) or self.bombPart.Position
	self:_hideBomb()
	FxRemote:FireAllClients("explode", center, Config.Bomb.ExplosionRadius)
	for _, c in self.roster do
		local pos = c:position()
		if pos and (pos - center).Magnitude <= Config.Bomb.ExplosionRadius then
			self:endSkid(c, t, true) -- the blast takes over their movement
			-- The carrier is knocked out below and its body flung by the K.O. ragdoll. A knockback here
			-- (forced velocity on the root) fought the ragdoll: it tore the root from the body, which
			-- then fell through the floor.
			if c ~= carrier and c:isValid() then -- a body already knocked out is the ragdoll's
				local x, y, z = CombatRules.knockbackVector(center, pos, Config.Bomb.ExplosionKnockback * 0.6, 45)
				c:knockback(t, Vector3.new(x, y, z), Config.Combat.KnockbackDuration)
			end
		end
	end
	if carrier then
		self:eliminate(carrier, t, "explosion")
	end
	self:_broadcastBomb(t)
end

-- The one way out of play: a hammer hit or holding the bomb when it explodes. The victim drops
-- the bomb if carrying, dies, and is back after Match.RespawnDelay with spawn protection. Players
-- come back through Roblox's own respawn (Players.RespawnTime is the same delay, and
-- onCharacterAdded puts them back on the pitch); bots get a new body here.
-- distance: attacker-victim distance for hammer hits (cosmetic, for the client).
-- by: the attacker credited in the kill feed (nil for explosions).
function Match.eliminate(
	self: Match,
	c: Combatant,
	t: number,
	cause: "hammer" | "explosion",
	distance: number?,
	by: Combatant?
)
	if not c:isValid() or c:isGod() then
		return -- already down, or can't be (even by the bomb going off in their hands)
	end
	local pos = c:position() :: Vector3
	local delay = Config.Match.RespawnDelay
	local respawnAt = t + delay + Config.Match.PlayerRespawnGrace
	Telemetry.eliminate(c, by, cause, t)
	if self.stats then
		StatsRules.add(self.stats, c.id, "deaths", 1)
		local credited = if cause == "hammer" and by and by ~= c then by else nil
		-- A same-frame trade: an attacker already knocked out this frame gets the K.O. but no streak.
		local streaker = if credited and credited:isValid() then credited else nil
		local streak = StatsRules.knockout(self.stats, if streaker then streaker.id else nil, c.id)
		if cause == "explosion" then
			StatsRules.add(self.stats, c.id, "booms", 1)
		elseif credited then
			StatsRules.add(self.stats, credited.id, "kos", 1)
			if self:carrier() == c then
				StatsRules.add(self.stats, credited.id, "steals", 1)
			end
			local call = StatsRules.streakCall(streak)
			if call then
				CueRemote:FireAllClients("streak", pos, {
					call = call,
					count = streak,
					name = credited.name,
					color = self:_sideColor(credited),
				})
			end
		end
	end
	if cause == "hammer" and by and by ~= c then
		Progress.onKO(by, c, by.swingKind == "slam", t)
		bumpLeaderstat(by.player, "K.O.s")
		Combat.onKO(by, t)
		-- A teammate's Bomb Bash set this up: they get an assist.
		local bash = c.bashedBy
		if bash and CombatRules.bashAssist(bash.by.id, bash.by.side, by.id, by.side, bash.at, t, Config.Bash.AssistWindow) then
			if self.stats then
				StatsRules.add(self.stats, bash.by.id, "assists", 1)
			end
			Progress.onAssist(bash.by)
		end
	end
	CueRemote:FireAllClients("eliminate", pos, {
		model = c.model,
		cause = cause,
		distance = distance,
		by = if by then by.name else nil,
		byUserId = if by and by.player then by.player.UserId else nil, -- the killer's own "KO" toast
		byColor = if by then self:_sideColor(by) else nil,
		respawnAt = if c.player then respawnAt else nil,
		victim = c.name,
		victimColor = self:_sideColor(c),
	})
	if self:carrier() == c then
		self:dropBomb(t)
	end
	self:endSkid(c, t, true)
	c:resetCombatState()
	local source = if by then by:position() else nil
	local fx, fy, fz = CombatRules.deathFling(pos, source, cause, Config.Ragdoll, math.random() * 2 * math.pi)
	c:kill(Vector3.new(fx, fy, fz))
	if c.player then
		local text = if cause == "explosion"
			then "BOOM! You were holding the bomb. Back in %ds."
			else "Knocked out! Back in %ds."
		NotifyRemote:FireClient(c.player, text:format(delay))
		-- Respawn explicitly: the K.O. ragdoll takes the body over from the player's client, and
		-- Roblox's own respawn then never sees the death (the player stayed dead). Skipped if Roblox
		-- did respawn them, or they left. Not tied to the match: a player knocked out just before the
		-- match ends must still come back (onCharacterAdded places them in the match or the lobby).
		-- A short grace after the delay: if Roblox's respawn does fire, it lands first and the check
		-- below sees the new character (no double spawn).
		local player, body = c.player, c.model
		task.delay(math.max(0, respawnAt - now()), function()
			if player.Parent and (player.Character == body or player.Character == nil) then
				player:LoadCharacter()
			end
		end)
		return
	end
	-- Skipped if the match ended (or a new one started) while the bot was down, or a goal reset
	-- already brought it back.
	self:_scheduleBotRespawn(c, delay)
end

-- Team modes: any goal but your own team's. Free-for-all: any goal. Standing on its ring.
local function insideEnemyGoal(self: Match, c: Combatant, _pos: Vector3): boolean
	local team = isTeamMode(self.mode)
	local root = c.root
	if not root then
		return false
	end
	for owner, pad in self.pitch.goals do
		if not (team and owner == c.side) and World.onGoal(pad, root, c.humanoid) then
			return true
		end
	end
	return false
end

-- An impossible move: drop the bomb if carrying (never let it score) and count a strike.
function Match._strike(self: Match, c: Combatant, t: number, what: string)
	local rec = self.acLast[c]
	if not rec then
		local pos = c:position() or Vector3.zero
		rec = { pos = pos, t = t, strikes = 0 }
		self.acLast[c] = rec
	end
	rec.strikes += 1
	if self:carrier() == c then
		self:dropBomb(t)
	end
	if rec.strikes >= Config.AntiCheat.StrikesToFlag then
		warn(("[AntiCheat] %s %s (%d strikes)"):format(c.name, what, rec.strikes))
	end
end

-- Sampled speed check. Carriers have a much lower cap (they can't dash).
function Match._antiCheat(self: Match, c: Combatant, t: number)
	if not c.player then
		return
	end
	local pos = c:position()
	if not pos then
		return
	end
	local rec = self.acLast[c]
	if not rec then
		self.acLast[c] = { pos = pos, t = t, strikes = 0 }
		c.acShift = Vector3.zero
		return
	end
	local dt = t - rec.t
	if dt < Config.AntiCheat.SampleInterval then
		return
	end
	local base = rec.pos + c.acShift -- a hop the server made (Combatant.hop) isn't travel
	c.acShift = Vector3.zero
	local speed = (Vector3.new(pos.X, 0, pos.Z) - Vector3.new(base.X, 0, base.Z)).Magnitude / dt
	local cap = if self:carrier() == c then Config.AntiCheat.CarrierMaxSpeed else Config.AntiCheat.MaxSpeed
	local extra = AntiCheatRules.impulseAllowance(c.acImpulses, rec.t, t, cap)
	rec.pos, rec.t = pos, t
	AntiCheatRules.pruneImpulses(c.acImpulses, t - Config.AntiCheat.CarrierFrameMaxGap)
	if speed > cap + extra / dt then
		self:_strike(c, t, ("moving at %.0f studs/s"):format(speed))
	end
end

-- Per-frame carrier check, run before the goal check: the sampled check above can miss a carrier
-- that sets its position straight into a goal between samples. Server teleports reset the stored
-- position (Combatant.teleport), so they never trip it.
function Match._carrierFrameCheck(self: Match, c: Combatant, t: number)
	local graph = self.pitch.graph
	if not c.player and not graph then
		return
	end
	local pos = c:position()
	if not pos then
		return
	end
	local prev = c.acFramePos
	if not prev then
		c.acFramePos, c.acFrameT = pos, t
		return
	end
	if prev == pos then
		return -- no new movement replicated this frame; keep the time of the last real move
	end
	local AC = Config.AntiCheat
	local jumped = false
	if self:carrier() == c and c.player then
		local from = math.max(c.acFrameT, t - AC.CarrierFrameMaxGap)
		local extra = AntiCheatRules.impulseAllowance(c.acImpulses, from, t, AC.CarrierMaxSpeed)
		jumped = AntiCheatRules.tooFar(prev, pos, t - from, AC.CarrierMaxSpeed, AC.CarrierFrameMaxGap, AC.CarrierFrameTolerance + extra)
	end
	if graph and self:carrier() == c then
		local o = Config.Halls.Presses.origin
		local dt = math.clamp(t - c.acFrameT, 0, AC.CarrierFrameMaxGap)
		jumped = jumped or not PressRules.validTravel(graph.layout, prev - o, pos - o, dt, AC.CarrierFrameTolerance, Config.Movement.Gravity)
			or math.abs(pos.X - o.X) > Config.Rectangle.Length / 2 or math.abs(pos.Z - o.Z) > Config.Rectangle.Width / 2
	end
	if jumped then
		self:_strike(c, t, ("carrier jumped %.0f studs in one frame"):format((pos - prev).Magnitude))
	end
	c.acFramePos, c.acFrameT = pos, t
end

-- Reset a player's AFK clock (they moved or did something) and clear any warning.
function Match._markActive(_self: Match, c: Combatant)
	c.afkIdle = 0
	if c.afkWarned then
		c.afkWarned = false
		if c.player then
			AfkRemote:FireClient(c.player, nil)
		end
	end
end

-- Advance a player's AFK clock. Only live play counts, alive and not stunned; moving under their
-- own power resets it, being knocked around (movementExemptUntil) doesn't. Returns true when
-- they've been idle long enough to be sent to the lobby.
function Match._trackAfk(self: Match, c: Combatant, t: number, dt: number): boolean
	if not c.player then
		return false
	end
	local pos = c:position()
	local last = c.afkLastPos
	c.afkLastPos = pos
	if c.afkWarned then
		-- The clock stops during pauses, so the kick time moves; keep the warning's countdown honest.
		local kickAt = t + (Config.Afk.KickAfter - c.afkIdle)
		if math.abs(kickAt - c.afkSentKickAt) > 0.25 then
			c.afkSentKickAt = kickAt
			AfkRemote:FireClient(c.player :: Player, kickAt)
		end
	end
	if not pos or not last or self.rules.state ~= "Live" or not c:isValid() or c:isStunned(t) then
		return false
	end
	local speed = Vector3.new(pos.X - last.X, 0, pos.Z - last.Z).Magnitude / math.max(dt, 1e-3)
	if speed >= Config.Afk.MoveSpeed and t > c.movementExemptUntil then
		self:_markActive(c)
		return false
	end
	c.afkIdle += dt
	if c.afkIdle >= Config.Afk.KickAfter then
		return true
	elseif c.afkIdle >= Config.Afk.WarnAfter and not c.afkWarned then
		c.afkWarned = true
		c.afkSentKickAt = t + (Config.Afk.KickAfter - c.afkIdle)
		AfkRemote:FireClient(c.player :: Player, c.afkSentKickAt)
	end
	return false
end

function Match._desiredSpeed(self: Match, c: Combatant, t: number): number
	local state = self.rules.state
	if state ~= "Live" or c:isStunned(t) or c:isRooted(t) then
		return 0
	end
	local walk = Config.Movement.WalkSpeed
	-- Committed-action slows (wind-up, whiff recovery, missed parry): the lowest one applies, no stacking.
	local penalty = CombatRules.speedPenalty(c:isWindingUp(), c:isRecovering(t), c:isParrySlowed(t), Config.Combat)
	penalty = math.min(penalty, c:abilitySpeed(t))
	if self:carrier() == c then
		return walk * CombatRules.carrierSpeed(Config.Movement.CarrierSpeedMultiplier, penalty,
			c:isShieldSlowed(t), Config.Bomb.ShieldBreakSpeedMultiplier)
	end
	return walk * penalty
end

function Match.update(self: Match, dt: number)
	if self.rules.state == "Idle" then
		return
	end
	local t = now()

	-- A death outside Match.eliminate (Roblox's Reset button): counts as a death and ends the streak,
	-- once per body.
	if self.stats and self.rules.state ~= "Results" then -- the finished round's stats stay as shown
		for _, c in self.roster do
			local model, humanoid = c.model, c.humanoid
			if model and humanoid and not c.knockedOut and c.resetCountedFor ~= model
				and (humanoid.Health <= 0 or humanoid:GetState() == Enum.HumanoidStateType.Dead)
			then
				c.resetCountedFor = model
				StatsRules.add(self.stats, c.id, "deaths", 1)
				StatsRules.knockout(self.stats, nil, c.id)
			end
		end
	end

	-- Time holding the bomb, for the round stats.
	local holder = self:carrier()
	if holder and self.stats and self.rules.state == "Live" then
		StatsRules.add(self.stats, holder.id, "carry", dt)
	end

	local afk: { Player } = {}
	for _, c in self.roster do
		if self:_trackAfk(c, t, dt) then
			table.insert(afk, c.player :: Player)
		end
		if c.endedSkidAirUntil > 0 then
			c:updateEndedSkidAir(t)
		end
		c:updateKickAir(t)
		c:recordMotion(t)
		-- Skid expiry, and anything that makes it impossible (stun, death, play stopping).
		if c.skidUntil > 0 and (t >= c.skidUntil or c:isStunned(t) or not c:isValid() or self.rules.state ~= "Live") then
			self:endSkid(c, t, true)
		end
		if c:isValid() then
			c:setWalkSpeed(self:_desiredSpeed(c, t))
			self:_carrierFrameCheck(c, t) -- every frame, before this frame's goal check below
			self:_antiCheat(c, t)
			if self.rules.state == "Live" then
				local tpos = c:position()
				if tpos then
					Telemetry.sample(c, t, tpos)
				end
			end
			-- Fell out somehow: put them back.
			local pos = c:position()
			if pos and pos.Y < self.pitch.floorY - 25 then
				if self:carrier() == c then
					self:dropBomb(t)
				end
				local spawnPos, look = self:_spawnFor(c)
				Combat.cancelWindup(c, t)
				self:_teleport(c, t, spawnPos, look)
				c:forgetMomentum()
			end
		elseif not c.player and not self.botRespawnPending[c] and not self.botRespawning[c]
			and self.rules.state ~= "Results"
		then
			-- A bot out of play with no respawn coming (it died some other way than a K.O., or its
			-- body was destroyed): bring it back after the usual delay.
			self:_scheduleBotRespawn(c, Config.Match.RespawnDelay)
		end
	end

	for _, player in afk do
		self:sendToLobby(player, "You were sent back to the lobby for being AFK.")
		if self.onAfk then
			self.onAfk(player)
		end
	end
	if self.rules.state == "Idle" then
		return -- the last human went AFK and the match ended
	end

	self:_handleRuleEvents(self.rules:update(t), t)
	if self.rules.state == "Idle" then
		return
	end

	if self.rules.state == "Live" then
		local bev = self.bomb:update(t)
		if bev and bev.kind == "Exploded" then
			self:_explode((bev :: any).carrier, t)
		elseif bev and bev.kind == "Respawned" then
			self:_placeBombAtCentre()
			FxRemote:FireAllClients("respawn", self.pitch.centre)
			self:_broadcastBomb(t)
		end

		local carrier = self:carrier()
		if carrier then
			local pos = carrier:position()
			if not carrier:isValid() then
				self:dropBomb(t)
			elseif pos and insideEnemyGoal(self, carrier, pos) then
				self:_scoreGoal(carrier, t)
			end
		elseif self.bomb.state == "AtCentre" or self.bomb.state == "Loose" then
			-- Server-side proximity pickup (not Touched, which clients can spoof).
			local bombPos = self.bombPart.Position
			local best: Combatant? = nil
			local bestDist = math.huge
			local reach = Config.Bomb.PickupRadius + 2 -- the root sits ~2 studs above the bomb
			for _, c in self.roster do
				local pos = c:position()
				-- Not mid-swing or recovering either: walking onto the bomb mustn't cancel a committed
				-- swing or skip its whiff recovery.
				local committed = c:isWindingUp() or c:isRecovering(t)
				if pos and c:isValid() and not c:isStunned(t) and not committed and self.bomb:canPickUp(c.id, t) then
					local d = (pos - bombPos).Magnitude
					local graph = self.pitch.graph
					local o = Config.Halls.Presses.origin
					if d <= reach and d < bestDist and (not graph or PressRules.clear(graph.layout, pos - o, bombPos - o, graph.layout.RootClearance)) then
						best, bestDist = c, d
					end
				end
			end
			if best then
				self.bomb:pickUp(best.id, t)
				Combat.onPickup(best, t)
				Progress.onPickup(best, t)
				Telemetry.holdStart(best, t)
				self:_attachBombTo(best)
				FxRemote:FireAllClients("pickup", bombPos, { color = best.color, model = best.model })
				self:_broadcastBomb(t)
			end
		end
	end

	-- Resolve due wind-ups (and cancel any left over once play stops being Live).
	Combat.step(self :: any, t)
	Bots.think(self, t)

	if t - self.lastBroadcast > 1 then
		self:_broadcast(t)
	end
end

----------------------------------------------------------------------------
-- Broadcasts

function Match.snapshot(self: Match, t: number): { [string]: any }
	local scores = {}
	for _, side in self.rules.sides do
		local info = self.sideInfo[side]
		local color: Color3? = if info then info.color else nil
		table.insert(scores, { side = side, label = self:_sideLabel(side), score = self.rules.scores[side], color = color })
	end
	local sidesByPlayer = {}
	for player, c in self.byPlayer do
		sidesByPlayer[tostring(player.UserId)] = c.side
	end
	local timeLeft = self.rules:timeLeft(t)
	return {
		state = self.rules.state,
		mode = self.mode,
		pitch = self.pitch.name,
		scores = scores,
		timeLeft = timeLeft,
		liveEndsAt = if self.rules.state == "Live" and not self.rules.suddenDeath then t + timeLeft else nil,
		phaseEndsAt = self.rules.phaseEndsAt,
		suddenDeath = self.rules.suddenDeath,
		message = self.message,
		sidesByPlayer = sidesByPlayer,
		serverTime = t,
		stats = self:_statsPayload(),
	}
end

-- The ROUND STATS screen and the VS intro: every combatant's line, best first, and at Results the
-- awards. Only sent in the two phases that show it (Countdown, Results): it's the biggest part of the
-- snapshot, which goes out at least once a second. It doesn't say who is a bot: players aren't told.
function Match._statsPayload(self: Match): { [string]: any }?
	local stats = self.stats
	local state = self.rules.state
	if not stats or (state ~= "Countdown" and state ~= "Results") then
		return nil
	end
	local rows = {}
	for _, r in StatsRules.sorted(stats) do
		table.insert(rows, {
			id = r.id,
			name = r.name,
			side = r.side,
			goals = r.goals,
			kos = r.kos,
			steals = r.steals,
			assists = r.assists,
			blocks = r.blocks,
			deaths = r.deaths,
			score = StatsRules.score(r),
		})
	end
	return {
		rows = rows,
		awards = if self.rules.state == "Results" then StatsRules.awards(stats, self.finisherId) else nil,
		winner = if self.rules.state == "Results" then self.winnerSide else nil,
	}
end

function Match._broadcast(self: Match, t: number)
	self.lastBroadcast = t
	MatchStateRemote:FireAllClients(self:snapshot(t))
end

-- Move the carrier glow to whoever holds the bomb now (or remove it).
function Match._syncCarrierHighlight(self: Match)
	local carrier = self:carrier()
	local previous = self.highlightedCarrier
	if carrier == previous then
		return
	end
	if previous then
		previous:setCarrying(false)
	end
	if carrier then
		carrier:setCarrying(true)
	end
	self.highlightedCarrier = carrier
end

-- Every bomb state change goes through here, so the carrier highlight stays in sync too.
function Match._broadcastBomb(self: Match, t: number)
	self:_syncCarrierHighlight()
	BombStateRemote:FireAllClients(self:_bombPayload(t))
end

function Match._bombPayload(self: Match, t: number): { [string]: any }
	local carrier = self:carrier()
	return {
		state = self.bomb.state,
		carrierName = if carrier then carrier.name else nil,
		carrierUserId = if carrier and carrier.player then carrier.player.UserId else nil,
		fuseEndsAt = self.bomb:fuseEndsAt(t),
		fuseRemaining = self.bomb:fuseAt(t),
		fuseDuration = Config.Bomb.FuseDuration,
		serverTime = t,
	}
end

-- Send current state to one player (late joiners).
function Match.syncPlayer(self: Match, player: Player)
	local t = now()
	MatchStateRemote:FireClient(player, self:snapshot(t))
	BombStateRemote:FireClient(player, self:_bombPayload(t))
end

-- Combat entry points for players (bots call Combat directly).
function Match.playerSwing(self: Match, player: Player, lookDir: Vector3?)
	local c = self.byPlayer[player]
	if c then
		self:_markActive(c)
		-- The carrier's attack is Bomb Bash (it can't swing the hammer).
		local accepted = if self:carrier() == c
			then Combat.bash(self :: any, c, lookDir, now())
			else Combat.swing(self :: any, c, lookDir, now())
		if accepted then
			Progress.onAction(c) -- the progression activity check counts accepted actions only
		end
	end
end

function Match.playerWallKick(self: Match, player: Player, normal: Vector3)
	local c = self.byPlayer[player]
	if c then
		self:_markActive(c)
		Combat.wallKick(self :: any, c, normal, now())
	end
end

function Match.playerParry(self: Match, player: Player)
	local c = self.byPlayer[player]
	if c then
		self:_markActive(c)
		if Combat.parry(self :: any, c, now()) then
			Progress.onAction(c)
		end
	end
end

-- End a skid server-side: clear it, start the Skid cooldown, tell everyone to stop the sparks and
-- (notify) the owner to stop its predicted skid. No-op if not skidding.
function Match.endSkid(_self: Match, c: Combatant, t: number, notify: boolean)
	if c.skidUntil <= 0 then
		return
	end
	c:clearSkid(t)
	Telemetry.skidEnd(c)
	c.cooldowns:use("Skid", t, Config.Skid.Cooldown)
	c:sendCooldown("Skid", t)
	local pos = c:position()
	if pos then
		CueRemote:FireAllClients("skid", pos, { model = c.model, active = false })
	end
	local player = c.player
	if notify and player and player.Parent then
		SkidEndRemote:FireClient(player)
	end
end

-- active=true: start a skid if allowed (else tell the client to stop its predicted one). The speed
-- itself is simulated by the client (it owns its physics); the server gates the state and cooldowns.
-- active=false: the player released the key.
function Match.playerSkid(self: Match, player: Player, active: boolean, phase: string?)
	local c = self.byPlayer[player]
	if not c then
		if active and phase then
			SkidEndRemote:FireClient(player)
		end
		return
	end
	self:_markActive(c)
	local t = now()
	if not active then
		self:endSkid(c, t, false)
		return
	end
	if not phase and c.skidUntil > 0 then
		return -- already skidding
	end
	local S = Config.Skid
	local isCarrier = self:carrier() == c
	local ok = self:isLive()
		and c:isValid()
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
			Telemetry.skidPhase(c, phase)
			CueRemote:FireAllClients("skid", pos, { model = c.model, active = true, phase = phase })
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
	Telemetry.skid(c)
	CueRemote:FireAllClients("skid", pos, { model = c.model, active = true })
end

-- dir: the move direction (only a direction, validated as such). Carriers can't dash (Combat.dash
-- refuses them); their Bomb Bash is on the swing input.
function Match.playerDash(self: Match, player: Player, dir: Vector3?)
	local c = self.byPlayer[player]
	if c then
		self:_markActive(c)
		if Combat.dash(self :: any, c, dir, now()) then
			Progress.onAction(c)
		end
	end
end

return Match
