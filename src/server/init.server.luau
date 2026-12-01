--!strict
-- Bomb Rush grey-box server entry point.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local CombatRules = require(Shared.Rules.CombatRules)

local World = require(script.World)
local Match = require(script.Match)
local Vote = require(script.Vote)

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
local pitches = {
	Rect = World.buildRectPitch(Vector3.zero, teamColors), -- Free-for-all and 2 Teams
	Plus = World.buildPlusPitch(Vector3.new(400, 0, 0), teamColors), -- 4 Teams
}
local lobby = World.buildLobby()
local match = Match.new(pitches, lobby)

Vote.start(match)

RunService.Heartbeat:Connect(function(dt)
	match:update(dt)
end)

----------------------------------------------------------------------------
-- Remote handlers: validate types and rate-limit before anything reaches gameplay.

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
	if allowed(player, "Combat_Swing") then
		match:playerSwing(player, asDirection(lookDir))
	end
end)

Net.event("Combat_Parry").OnServerEvent:Connect(function(player)
	if allowed(player, "Combat_Parry") then
		match:playerParry(player)
	end
end)

Net.event("Combat_Dash").OnServerEvent:Connect(function(player, moveDir)
	if allowed(player, "Combat_Dash") then
		match:playerDash(player, asDirection(moveDir))
	end
end)

Net.event("Move_Skid").OnServerEvent:Connect(function(player, active)
	if typeof(active) == "boolean" and allowed(player, "Move_Skid") then
		match:playerSkid(player, active)
	end
end)

Net.event("Lobby_Vote").OnServerEvent:Connect(function(player, mode)
	if typeof(mode) == "string" and allowed(player, "Lobby_Vote") then
		Vote.cast(player, mode)
	end
end)

----------------------------------------------------------------------------
-- Player lifecycle

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(character)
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
	match:removePlayer(player)
	Vote.removePlayer(player)
	for key in limiter.buckets do
		if key:sub(1, #tostring(player.UserId) + 1) == tostring(player.UserId) .. ":" then
			limiter.buckets[key] = nil
		end
	end
end)

print("[BombRush] grey-box server ready")
