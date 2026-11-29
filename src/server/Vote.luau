--!strict
-- Lobby vote. Whenever the pitch is free and someone is in the lobby, everyone not in a match gets
-- Config.Vote.Duration seconds to vote TEAM 3v3 or FREE-FOR-ALL (they can change their vote until
-- time runs out). Then everyone in the lobby, up to the mode's player cap, starts a match of the
-- winning mode; bots fill the empty slots. When the match ends they're back in the lobby and the
-- next vote opens.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local VoteRules = require(Shared.Rules.VoteRules)

local Match = require(script.Parent.Match)

local MODES: { string } = { "Team", "FFA" }

local VoteStateRemote = Net.event("Vote_State")

local Vote = {}

local match: Match.Match? = nil
local active = false
local endsAt = 0
local votes: { [Player]: string } = {}
local lastMode: string? = nil

-- Everyone in the server who isn't playing in the current match.
local function lobbyPlayers(): { Player }
	local list = {}
	for _, player in Players:GetPlayers() do
		if match and not match:combatantFor(player) then
			table.insert(list, player)
		end
	end
	return list
end

local function snapshot(): { [string]: any }
	local byUser: { [string]: string } = {}
	for player, mode in votes do
		byUser[tostring(player.UserId)] = mode
	end
	return {
		active = active,
		endsAt = endsAt,
		counts = VoteRules.tally(votes, MODES),
		votes = byUser,
	}
end

local function broadcast()
	VoteStateRemote:FireAllClients(snapshot())
end

local function stop()
	if active then
		active = false
		votes = {}
		broadcast()
	end
end

-- A player picked (or changed) their vote. Validated by the caller for type; checked here for state.
function Vote.cast(player: Player, mode: string)
	if not active or not table.find(MODES, mode) then
		return
	end
	if match and match:combatantFor(player) then
		return
	end
	if votes[player] == mode then
		return
	end
	votes[player] = mode
	broadcast()
end

-- Current vote state for a late joiner.
function Vote.sync(player: Player)
	VoteStateRemote:FireClient(player, snapshot())
end

function Vote.removePlayer(player: Player)
	if votes[player] then
		votes[player] = nil
		broadcast()
	end
end

function Vote.start(m: Match.Match)
	match = m
	task.spawn(function()
		while true do
			task.wait(Config.Vote.PollInterval)
			if not m:isIdle() then
				stop()
				continue
			end
			local lobby = lobbyPlayers()
			if #lobby == 0 then
				stop()
				continue
			end
			local t = workspace:GetServerTimeNow()
			if not active then
				active = true
				endsAt = t + Config.Vote.Duration
				votes = {}
				broadcast()
				continue
			end
			if t >= endsAt then
				local mode = VoteRules.winner(VoteRules.tally(votes, MODES), MODES, lastMode)
				local cap = (Config.Modes :: any)[mode].maxPlayers
				local chosen = table.move(lobby, 1, math.min(cap, #lobby), 1, {})
				active = false
				votes = {}
				broadcast()
				lastMode = mode
				m:start(mode :: Match.Mode, chosen)
			end
		end
	end)
end

return Vote
