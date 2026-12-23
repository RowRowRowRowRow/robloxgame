--!strict
-- Lobby vote. Whenever the pitch is free and someone is in the lobby, everyone there gets
-- Config.Vote.Duration seconds to vote for the next mode (Free-for-all, 2 Teams or 4 Teams) and can
-- change their vote until it locks. It locks early as soon as no remaining voter could change the
-- result, then starts Config.Vote.LockedDelay later. Everyone in the lobby or the practice room, up to the
-- mode's cap, plays; bots fill the rest. Players sent back for being AFK sit out until they move or vote.
-- Anyone who reaches the lobby while a match runs joins it in place of a bot (Match.joinLate).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local VoteRules = require(Shared.Rules.VoteRules)

local Match = require(script.Parent.Match)

local MODES: { string } = Config.ModeOrder
local AFK_CLEAR_DISTANCE = 4 -- studs an AFK-flagged player must walk in the lobby to rejoin matches

local VoteStateRemote = Net.event("Vote_State")

local Vote = {}

local match: Match.Match? = nil
local active = false
local locked = false
local winner: string? = nil
local endsAt = 0
local ballotDeadline = 0
local votes: { [Player]: string } = {}
local lastMode: string? = nil
local afk: { [Player]: { pos: Vector3? } } = {} -- sent back for being AFK; sitting out matches

local function rootPosition(player: Player): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return if root then root.Position else nil
end

-- Who'll play the next match: anyone (practising too) not in a match and not sitting out as AFK. Nor anyone whose
-- device is still loading or showing them Roblox's ad before the game (they join once they can see it), nor a new
-- player in the tutorial.
local function eligiblePlayers(): ({ Player }, boolean)
	local audience = false
	local list = {}
	for _, player in Players:GetPlayers() do
		if player.Presence ~= Enum.PlayerPresence.Connected or (match and match.isLearning and match.isLearning(player)) then
			continue
		end
		local present, eligible = VoteRules.participation(match == nil or match:combatantFor(player) ~= nil,
			player:GetAttribute("BR_Afk") == true, afk[player] ~= nil)
		audience = audience or present
		if eligible then
			table.insert(list, player)
		end
	end
	return list, audience
end

local function snapshot(): { [string]: any }
	local byUser: { [string]: string } = {}
	for player, mode in votes do
		byUser[tostring(player.UserId)] = mode
	end
	return {
		active = active,
		nextMap = if match then match:nextMap("Team2") else nil,
		endsAt = endsAt,
		locked = locked,
		winner = winner,
		counts = VoteRules.tally(votes, MODES),
		votes = byUser,
	}
end

local function broadcast()
	VoteStateRemote:FireAllClients(snapshot())
end

local lockedEligible: { [Player]: boolean }? = nil

local function stop()
	lockedEligible = nil
	if active then
		active, locked, winner = false, false, nil
		votes = {}
		broadcast()
	end
end

-- Reserve the chosen roster before Match:start can yield while spawning bots.
local starting: { [Player]: boolean } = {}
function Vote.setAfk(player: Player, enabled: boolean)
	if not match or starting[player] or match:combatantFor(player) or (player:GetAttribute("BR_Afk") == true) == enabled then
		return
	end
	player:SetAttribute("BR_Afk", enabled)
	afk[player] = nil
	if enabled then
		if lockedEligible then
			lockedEligible[player] = nil
		end
		local voted = votes[player] ~= nil
		votes[player] = nil
		local eligible, audience = eligiblePlayers()
		if not audience or (locked and #eligible == 0) then
			stop()
		elseif voted then
			if locked then
				-- Withdraw a deciding vote too. Never extend the original deadline by toggling.
				locked, lockedEligible, winner = false, nil, nil
				endsAt = ballotDeadline
			end
			broadcast()
		end
		Net.event("Notify"):FireClient(player, "AFK is on. You'll sit out matches until you turn it off.")
	end
end

-- A player picked (or changed) their vote. The caller checks the type; this checks the state.
function Vote.cast(player: Player, mode: string)
	if not VoteRules.canCast(active, locked, workspace:GetServerTimeNow(), endsAt) or not table.find(MODES, mode) then
		return
	end
	if player:GetAttribute("BR_Afk") or (match and match:combatantFor(player)) then
		return
	end
	afk[player] = nil -- voting proves they're back
	if votes[player] == mode then
		return
	end
	votes[player] = mode
	broadcast()
end

-- Sent back from a match for being AFK: skip them until they move or vote.
function Vote.markAfk(player: Player)
	afk[player] = { pos = nil }
end

-- Current vote state for a late joiner.
function Vote.sync(player: Player)
	VoteStateRemote:FireClient(player, snapshot())
end

function Vote.removePlayer(player: Player)
	afk[player] = nil
	if not locked and votes[player] then
		votes[player] = nil
		broadcast()
	end
end

-- Clear the AFK flag of anyone who has walked a few studs since being sent back.
local function updateAfk()
	for player, rec in afk do
		local pos = rootPosition(player)
		if not pos then
			continue
		end
		if not rec.pos then
			rec.pos = pos
		elseif Vector3.new(pos.X - rec.pos.X, 0, pos.Z - rec.pos.Z).Magnitude >= AFK_CLEAR_DISTANCE then
			afk[player] = nil
		end
	end
end

-- While a match runs: everyone who could play it joins, Config.LateJoin.Delay seconds after we first see them.
local waiting: { [Player]: number } = {} -- since when
local function joinRunning(m: Match.Match, t: number)
	local eligible = eligiblePlayers()
	for player in waiting do
		if not table.find(eligible, player) then
			waiting[player] = nil
		end
	end
	for _, player in eligible do
		if m.isBusy and m.isBusy(player) then
			waiting[player] = nil
			continue
		end
		local since = waiting[player] or t
		waiting[player] = since
		if t - since >= Config.LateJoin.Delay then
			m:joinLate(player) -- refused for now? asked again on the next poll
		end
	end
end

function Vote.start(m: Match.Match)
	match = m
	m.onAfk = Vote.markAfk
	task.spawn(function()
		while true do
			task.wait(Config.Vote.PollInterval)
			updateAfk()
			if not m:isIdle() then
				stop()
				joinRunning(m, workspace:GetServerTimeNow())
				continue
			end
			table.clear(waiting)
			local eligible, audience = eligiblePlayers()
			if not audience then
				stop()
				continue
			end
			local t = workspace:GetServerTimeNow()
			if not active then
				active, locked, winner = true, false, nil
				ballotDeadline = t + Config.Vote.Duration
				endsAt = ballotDeadline
				votes = {}
				broadcast()
				continue
			end

			local changed = false
			if not locked then
				-- Only eligible players' votes count until the ballot locks.
				local cast = 0
				for player in votes do
					if table.find(eligible, player) then
						cast += 1
					else
						votes[player] = nil
						changed = true
					end
				end
				local counts = VoteRules.tally(votes, MODES)
				if #eligible > 0 and VoteRules.decided(counts, MODES, #eligible - cast, lastMode) then
					locked = true
					lockedEligible = {}
					for _, player in eligible do
						lockedEligible[player] = true
					end
					winner = VoteRules.winner(counts, MODES, lastMode)
					endsAt = math.min(endsAt, t + Config.Vote.LockedDelay)
					changed = true
				end
			end
			if changed then
				broadcast()
			end

			if t >= endsAt then
				local mode = winner or VoteRules.winner(VoteRules.tally(votes, MODES), MODES, lastMode)
				local cap = (Config.Modes :: any)[mode].maxPlayers
				-- A locked ballot only takes players who were eligible when it locked (someone joining in
				-- the last seconds shouldn't be pulled straight into a mode they never saw).
				if lockedEligible then
					local kept = {}
					for _, player in eligible do
						if lockedEligible[player] then
							table.insert(kept, player)
						end
					end
					eligible = kept
				end
				lockedEligible = nil
				local chosen = table.move(eligible, 1, math.min(cap, #eligible), 1, {})
				active, locked, winner = false, false, nil
				votes = {}
				broadcast()
				-- Nobody left to play: no match (a bots-only one must not start); the loop opens a fresh
				-- vote on its next poll.
				if #chosen > 0 then
					lastMode = mode
					for _, player in chosen do
						starting[player] = true
					end
					for _, player in Players:GetPlayers() do
						if player:GetAttribute("BR_Afk") then
							Net.event("Notify"):FireClient(player, "AFK is on. You're sitting out this match.")
						end
					end
					m:start(mode :: Match.Mode, chosen)
					table.clear(starting)
				end
			end
		end
	end)
end

return Vote
