--!strict
-- Latest server snapshots, shared by client controllers.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local SettingsRules = require(Shared.Rules.SettingsRules)
local TutorialRules = require(Shared.Rules.TutorialRules)
local Net = require(Shared.Net)

local State = {
	match = nil :: { [string]: any }?,
	bomb = nil :: { [string]: any }?,
	vote = nil :: { [string]: any }?, -- latest lobby vote (see Vote.luau on the server)
	voteOpen = false, -- the vote panel is on screen (shift lock steps aside so you can click)
	afkKickAt = nil :: number?, -- server time you'll be sent to the lobby for being AFK, if warned
	practice = nil :: { active: boolean, carrying: boolean? }?, -- last Practice_State
	lesson = nil :: { [string]: any }?, -- last Tutorial_State: in the first-join tutorial (State.practice is on too)
	cooldownReadyAt = {} :: { [string]: number },
	goalSweepUntil = 0, -- os.clock() until which Fx's GOAL! sweep is up (Hud hides its centre text)
	matchScreenUp = false, -- intro or round stats cover the HUD centre
	menuOpen = false, -- cursor mode, including the top bar in a match
	overlayOpen = false, -- dropdown or panel occupies the play surface
	settings = SettingsRules.defaults(Config.Settings),
	notifications = {} :: { { text: string, at: number } },
	changed = Instance.new("BindableEvent"),
}

-- Eliminations for the kill feed and the victim's "knocked out by" line (set by Fx).
State.lastKill = nil :: { by: string?, cause: string, at: number }?
function State.pushKill(entry: { [string]: any })
	if State.lesson then
		return -- somebody else's match
	end
	if entry.mine then
		State.lastKill = { by = entry.by, cause = entry.cause, at = os.clock() }
	end
	State.changed:Fire("kill", entry)
end

function State.mySide(): string?
	local m = State.match
	if not m or not m.sidesByPlayer then
		return nil
	end
	return m.sidesByPlayer[tostring(Players.LocalPlayer.UserId)]
end

function State.inMatch(): boolean
	local m = State.match
	return m ~= nil and m.state ~= "Idle" and State.mySide() ~= nil
end

function State.inPractice(): boolean
	local p = State.practice
	return p ~= nil and p.active == true
end

-- Is this action ("Swing", "Parry", "Dash", "Skid", "WallKick") open to you? Only the tutorial locks any: all but the
-- one it is teaching.
function State.canUse(action: string): boolean
	local lesson = State.lesson
	return lesson == nil or TutorialRules.allows(lesson.step, action, lesson.ready == true)
end

function State.amCarrier(): boolean
	local p = State.practice
	if p and p.active and p.carrying then
		return true
	end
	local b = State.bomb
	return b ~= nil and b.state == "Carried" and b.carrierUserId == Players.LocalPlayer.UserId
end

Net.event("Match_State").OnClientEvent:Connect(function(snapshot)
	local before = State.match
	local wasIn = State.inMatch()
	-- A new match, or joining one that's running, gives us a fresh combatant: the last one's cooldowns don't apply.
	local inIt = snapshot and snapshot.sidesByPlayer and snapshot.sidesByPlayer[tostring(Players.LocalPlayer.UserId)] ~= nil
	if inIt and (not wasIn or (snapshot.state == "Countdown" and not (before and before.state == "Countdown"))) then
		table.clear(State.cooldownReadyAt)
		State.changed:Fire("cooldown")
	end
	State.match = snapshot
	State.changed:Fire("match")
end)

Net.event("Practice_State").OnClientEvent:Connect(function(practice)
	-- Joining or leaving practice swaps our combatant (fresh cooldowns on the server).
	local wasActive = State.practice and State.practice.active
	if practice and practice.active ~= wasActive then
		table.clear(State.cooldownReadyAt)
		State.changed:Fire("cooldown")
	end
	State.practice = practice
	State.changed:Fire("practice")
	State.changed:Fire("bomb") -- carry state may have changed (BASH title)
end)

Net.event("Tutorial_State").OnClientEvent:Connect(function(lesson)
	State.lesson = lesson
	State.changed:Fire("lesson")
end)

Net.event("Bomb_State").OnClientEvent:Connect(function(bomb)
	State.bomb = bomb
	State.changed:Fire("bomb")
end)

Net.event("Cooldown").OnClientEvent:Connect(function(action: string, readyAt: number)
	State.cooldownReadyAt[action] = readyAt
	State.changed:Fire("cooldown")
end)

Net.event("Vote_State").OnClientEvent:Connect(function(vote)
	State.vote = vote
	State.changed:Fire("vote")
end)

Net.event("Afk_Warning").OnClientEvent:Connect(function(kickAt: number?)
	State.afkKickAt = if typeof(kickAt) == "number" then kickAt else nil
	State.changed:Fire("afk")
end)

Net.event("Notify").OnClientEvent:Connect(function(text: string)
	table.insert(State.notifications, { text = text, at = os.clock() })
	State.changed:Fire("notify")
end)

return State
