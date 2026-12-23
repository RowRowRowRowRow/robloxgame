--!strict
-- Bomb Rush grey-box server entry point.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local CombatRules = require(Shared.Rules.CombatRules)

local ArtAssets = require(script.ArtAssets)
local World = require(script.World)
local Hall = require(script.Hall)
local Gear = require(script.Gear)
local PlayerStats = require(script.PlayerStats)
local Progress = require(script.Progress)
local Match = require(script.Match)
local Combat = require(script.Combat)
local Vote = require(script.Vote)
local Practice = require(script.Practice)
local Tutorial = require(script.Tutorial)
local Admin = require(script.Admin)
local Telemetry = require(script.Telemetry)

-- Install the one developer product callback before the yielding asset loads.
MarketplaceService.ProcessReceipt = Progress.processReceipt

-- Eliminated players (hammer hit, explosion, reset) come back after the same delay as bots.
Players.RespawnTime = Config.Match.RespawnDelay

-- Create every remote before anything else touches them.
for _, name in Net.ClientToServer do
	Net.event(name)
end

local teamColors: { [string]: Color3 } = {}
for name, team in Config.Teams do
	teamColors[name] = team.color
end
World.setupLighting()
workspace.Gravity = Config.Movement.Gravity -- replicates to every client
local lobby = World.buildLobby() -- first, so early players have the spawn while the art loads
ArtAssets.load() -- the art-sprint models (yields for the downloads; the pitches below use them)
Gear.load() -- the contestant armour (yields; Combatant.attach puts it on)
local pitches = {
	Presses = World.buildPressesPitch(Config.Halls.Presses.origin, teamColors),
	Rect = World.buildRectPitch(Vector3.zero, teamColors), -- Free-for-all and 2 Teams
	Plus = World.buildPlusPitch(Vector3.new(400, 0, 0), teamColors), -- 4 Teams
}
local match = Match.new(pitches, lobby)
local practiceRoom = World.buildPractice(lobby)
World.dressVenues(lobby, practiceRoom)
World.buildCases(lobby)
for _, venue in { "Rect", "Presses", "Plus", "Lobby", "Practice" } do
	local hall = Hall.build(venue) -- the indoor halls around every venue (after ArtAssets.load)
	if venue == "Lobby" or venue == "Practice" then
		World.toneDown(hall.model, if venue == "Lobby" then hall.art else nil) -- like LobbyDecor below: colours already chosen
	end
end
-- After dressVenues and buildCases: the case stands are in it. The lobby art's colours are already chosen for the game's light.
World.toneDown(lobby.model, lobby.model:FindFirstChild("LobbyDecor"))
World.toneDown(practiceRoom.model)
local practice = Practice.new(practiceRoom)
PlayerStats.buildBoard(lobby.model) -- the RUSH LEGENDS board, live
PlayerStats.start() -- lifetime K.O.s, wins, goals and blocks (DataStores; offline-safe)
Progress.start() -- levels, coins, quests and items (DataStores; offline-safe)
Combat.abilityOf = function(c) -- the dash slot: each player's equipped ability (bots, and in the tutorial: Dash)
	return if Tutorial.lesson(c.player) then Config.Progress.DefaultAbility else Progress.ability(c.player)
end

-- Players in practice must be out of it before a match places them.
match.beforeStart = function(players)
	for _, player in players do
		practice:leave(player, false)
		Tutorial.cancel(player)
	end
end

-- Someone training keeps training until the next match; anyone else in the lobby joins the running one (Vote).
match.isBusy = function(player)
	return practice:has(player)
end

-- New players may learn the game first, in a lane of their own: not in a match while they are asked, or in it.
match.isLearning = Tutorial.busy
Tutorial.start(lobby.spawn, function(player)
	return match:combatantFor(player) ~= nil or practice:has(player)
end)

Vote.start(match)

RunService.Heartbeat:Connect(function(dt)
	match:update(dt)
	practice:update(dt)
	Tutorial.update(dt)
end)

----------------------------------------------------------------------------
-- Remote handlers: validate types and rate-limit before anything reaches gameplay.

-- Where a player's actions go: their tutorial, the practice room or the match. All take the same player* calls.
local function venue(player: Player): any
	return Tutorial.lesson(player) or (if practice:has(player) then practice else match)
end

-- In the lobby with nothing on: free to go and practise.
local function idle(player: Player): boolean
	return not practice:has(player) and not Tutorial.busy(player) and match:combatantFor(player) == nil
end

local limiter = CombatRules.RateLimiter.new()

local function allowed(player: Player, remote: string): boolean
	local limit = (Config.RateLimit :: any)[remote] or Config.RateLimit.Default
	return limiter:allow(tostring(player.UserId) .. ":" .. remote, limit, os.clock())
end

local function asDirection(v: any): Vector3?
	if typeof(v) ~= "Vector3" then
		return nil
	end
	local vec = v :: Vector3
	if vec.Magnitude ~= vec.Magnitude or vec.Magnitude > 1e4 then -- NaN / absurd
		return nil
	end
	return vec
end

Net.event("Combat_Swing").OnServerEvent:Connect(function(player, lookDir)
	local direction = asDirection(lookDir)
	if (lookDir == nil or direction ~= nil) and allowed(player, "Combat_Swing") then
		venue(player):playerSwing(player, direction)
	end
end)

Net.event("Combat_Parry").OnServerEvent:Connect(function(player)
	if allowed(player, "Combat_Parry") then
		venue(player):playerParry(player)
	end
end)

Net.event("Combat_Dash").OnServerEvent:Connect(function(player, moveDir)
	local direction = asDirection(moveDir)
	if (moveDir == nil or direction ~= nil) and allowed(player, "Combat_Dash") then
		venue(player):playerDash(player, direction)
	end
end)

Net.event("Move_Skid").OnServerEvent:Connect(function(player, active, phase)
	if phase ~= nil and phase ~= "jump" and phase ~= "land" then
		return
	end
	if typeof(active) == "boolean" and allowed(player, "Move_Skid") then
		venue(player):playerSkid(player, active, phase)
	end
end)

Net.event("Move_WallKick").OnServerEvent:Connect(function(player, normal)
	if typeof(normal) == "Vector3" and normal.Magnitude == normal.Magnitude and normal.Magnitude < 2
		and allowed(player, "Move_WallKick")
	then
		venue(player):playerWallKick(player, normal)
	end
end)

Net.event("Progress_Settings").OnServerEvent:Connect(function(player, values)
	if typeof(values) == "table" and allowed(player, "Progress_Settings") then
		Progress.settings(player, values)
	end
end)

-- Abilities, hammer skins, quests and sync. No Robux product requests here.
local PROGRESS_ACTIONS = { buy = true, equip = true, reroll = true, claimquest = true, sync = true }
Net.event("Progress_Request").OnServerEvent:Connect(function(player, action, id)
	if typeof(action) ~= "string" or not PROGRESS_ACTIONS[action] then
		return
	end
	if id ~= nil and (typeof(id) ~= "string" or #id > 32) then
		return
	end
	if allowed(player, "Progress_Request") then
		Progress.request(player, action, id)
	end
end)

-- Hammer cases. The server rolls; the client only says which case and what its sign said it would use.
Progress.canOpenCase = function(player)
	return match:combatantFor(player) == nil
end
Net.event("Case_Open").OnServerEvent:Connect(function(player, kind, pay, count)
	if (kind == "hammer" or kind == "premium") and (pay == "free" or pay == "coins" or pay == "credit")
		and typeof(count) == "number" and allowed(player, "Case_Open")
	then
		Progress.openCase(player, kind, pay, count)
	end
end)

-- One rate bucket across all claims, including malformed attempts. No client amounts or clocks.
Net.event("Progress_Claim").OnServerEvent:Connect(function(player, kind, value, day)
	if not allowed(player, "Progress_Claim") then
		return
	end
	if kind == "code" then
		if typeof(value) ~= "string" or #value > Config.Progress.CodeMaxBytes or day ~= nil then
			Net.event("Progress_ClaimResult"):FireClient(player, kind, "invalid", 0, 0)
			return
		end
	elseif kind == "calendar" or kind == "playtime" then
		local rows = if kind == "calendar" then Config.Progress.Calendar else Config.Progress.Playtime
		if typeof(value) ~= "number" or value % 1 ~= 0 or not rows[value]
			or typeof(day) ~= "number" or day % 1 ~= 0 then
			return
		end
	else
		return
	end
	Progress.claim(player, kind, value, day)
end)

Net.event("Lobby_Afk").OnServerEvent:Connect(function(player, enabled)
	if typeof(enabled) == "boolean" and allowed(player, "Lobby_Afk") then
		Vote.setAfk(player, enabled)
	end
end)

Net.event("Lobby_Vote").OnServerEvent:Connect(function(player, mode)
	if Config.Vote.Enabled and typeof(mode) == "string" and allowed(player, "Lobby_Vote") then
		Vote.cast(player, mode)
	end
end)

-- The admin panel. Any client can fire this, so only its shape is checked here: server/Admin decides
-- from the sender's own user id whether they may, for every request.
Net.event("Admin_Request").OnServerEvent:Connect(function(player, action, req)
	if typeof(action) == "string" and typeof(req) == "table" and allowed(player, "Admin_Request") then
		Admin.request(player, action, req)
	end
end)
Admin.start(match, practice, function(player)
	return allowed(player, "Admin_Request")
end)

----------------------------------------------------------------------------
-- Practice portals: the entry in the lobby joins (unless you're in the match), the exit leaves.

local function playerFromHit(hit: BasePart): Player?
	local model = hit:FindFirstAncestorOfClass("Model")
	return if model then Players:GetPlayerFromCharacter(model) else nil
end

practiceRoom.entry.Touched:Connect(function(hit)
	local player = playerFromHit(hit)
	if player and idle(player) then
		practice:join(player)
	end
end)

-- The menu's PRACTICE button does what the portals do.
Net.event("Lobby_Practice").OnServerEvent:Connect(function(player, join)
	if typeof(join) ~= "boolean" or not allowed(player, "Lobby_Practice") then
		return
	end
	if join and idle(player) then
		practice:join(player)
	elseif not join and practice:has(player) then
		practice:leave(player, true)
	end
end)

-- The tutorial popup: it is on their screen, or one of its two buttons.
Net.event("Tutorial_Answer").OnServerEvent:Connect(function(player, what)
	if not allowed(player, "Tutorial_Answer") then
		return
	end
	if what == "shown" then
		Tutorial.shown(player)
	elseif what == "yes" or what == "no" then
		Tutorial.answer(player, what == "yes")
	end
end)

-- TRY IT on a featured Exclusive's page: lend the skin and join practice (or swap it in if already there).
Net.event("Shop_Try").OnServerEvent:Connect(function(player, id)
	if not Progress.tryable(id) or not allowed(player, "Shop_Try") or match:combatantFor(player) ~= nil or Tutorial.busy(player) then
		return
	end
	Progress.setTrial(player, id)
	if not practice:has(player) then
		practice:join(player)
		if not practice:has(player) then
			Progress.setTrial(player, nil) -- the join was refused (cooldown, no character)
		end
	end
end)

practiceRoom.exit.Touched:Connect(function(hit)
	local player = playerFromHit(hit)
	if player and practice:has(player) then
		practice:leave(player, true)
	end
end)

----------------------------------------------------------------------------
-- Player lifecycle

-- Session totals (Match bumps them), shown by client/StandingsUi. Roblox's own player list is off.
local function addLeaderstats(player: Player)
	local folder = Instance.new("Folder")
	folder.Name = "leaderstats"
	for _, name in { "Wins", "Goals", "K.O.s" } do
		local v = Instance.new("IntValue")
		v.Name = name
		v.Parent = folder
	end
	folder.Parent = player
end

local function onPlayerAdded(player: Player)
	addLeaderstats(player)
	player.CharacterAdded:Connect(function(character)
		practice:leave(player, false) -- a respawn always starts in the lobby
		match:onCharacterAdded(player, character)
	end)
	task.defer(function()
		match:syncPlayer(player)
		Vote.sync(player)
	end)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end

Players.PlayerRemoving:Connect(function(player)
	Telemetry.left(player) -- first: it reads the match they're leaving
	match:removePlayer(player)
	practice:removePlayer(player)
	Vote.removePlayer(player)
	for key in limiter.buckets do
		if key:sub(1, #tostring(player.UserId) + 1) == tostring(player.UserId) .. ":" then
			limiter.buckets[key] = nil
		end
	end
end)

print("[BombRush] grey-box server ready")
