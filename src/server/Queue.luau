--!strict
-- Lobby queue pads. Stand on a pad; when the pitch is free and the pad has been occupied
-- for Config.Queue.StartDelay seconds, a match starts with those players (bots fill the rest).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local QueueRules = require(Shared.Rules.QueueRules)

local World = require(script.Parent.World)
local Match = require(script.Parent.Match)

local Queue = {}

type PadState = { mode: Match.Mode, part: BasePart, label: TextLabel?, since: number? }

local function playersOnPad(pad: BasePart, match: Match.Match): { Player }
	local result = {}
	local half = pad.Size / 2
	for _, player in Players:GetPlayers() do
		if match:combatantFor(player) then
			continue
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local d = pad.CFrame:PointToObjectSpace(root.Position)
			if math.abs(d.X) <= half.X and math.abs(d.Z) <= half.Z and d.Y > -1 and d.Y < 8 then
				table.insert(result, player)
			end
		end
	end
	return result
end

function Queue.start(lobby: World.Lobby, match: Match.Match)
	local pads: { PadState } = {
		{ mode = "Team", part = lobby.pads.Team, since = nil },
		{ mode = "FFA", part = lobby.pads.FFA, since = nil },
	}
	for _, pad in pads do
		local gui = pad.part:FindFirstChild("Label")
		pad.label = gui and gui:FindFirstChild("Text") :: TextLabel?
	end

	local titles = { Team = "TEAM 3v3", FFA = "FREE-FOR-ALL" }
	local lastMode: string? = nil

	task.spawn(function()
		while true do
			task.wait(Config.Queue.PollInterval)
			local t = workspace:GetServerTimeNow()
			local waitingByPad: { { Player } } = {}
			for i, pad in pads do
				local waiting = playersOnPad(pad.part, match)
				waitingByPad[i] = waiting
				local title = titles[pad.mode]
				if not match:isIdle() then
					pad.since = nil
					if pad.label then
						pad.label.Text = title .. "\nmatch in progress (" .. #waiting .. " waiting)"
					end
				elseif #waiting == 0 then
					pad.since = nil
					if pad.label then
						pad.label.Text = title .. "\nstand here to play"
					end
				else
					pad.since = pad.since or t
					local left = Config.Queue.StartDelay - (t - (pad.since :: number))
					if pad.label then
						pad.label.Text = ("%s\n%d waiting - starting in %d"):format(title, #waiting, math.max(0, math.ceil(left)))
					end
				end
			end

			-- One pitch: when several pads are ready, pick fairly (see QueueRules.choosePad).
			local index = if match:isIdle() then QueueRules.choosePad(pads :: any, t, Config.Queue.StartDelay, lastMode) else nil
			if index then
				local pad = pads[index]
				local waiting = waitingByPad[index]
				local cap = (Config.Modes :: any)[pad.mode].maxPlayers
				local chosen = table.move(waiting, 1, math.min(cap, #waiting), 1, {})
				for _, other in pads do
					other.since = nil -- the other pad restarts its countdown after this match
				end
				lastMode = pad.mode
				match:start(pad.mode, chosen, pad.part)
			end
		end
	end)
end

return Queue
