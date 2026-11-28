--!strict
-- Latest server snapshots, shared by client controllers.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)

local State = {
	match = nil :: { [string]: any }?,
	bomb = nil :: { [string]: any }?,
	cooldownReadyAt = {} :: { [string]: number },
	notifications = {} :: { { text: string, at: number } },
	changed = Instance.new("BindableEvent"),
}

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

function State.amCarrier(): boolean
	local b = State.bomb
	return b ~= nil and b.state == "Carried" and b.carrierUserId == Players.LocalPlayer.UserId
end

Net.event("Match_State").OnClientEvent:Connect(function(snapshot)
	State.match = snapshot
	State.changed:Fire("match")
end)

Net.event("Bomb_State").OnClientEvent:Connect(function(bomb)
	State.bomb = bomb
	State.changed:Fire("bomb")
end)

Net.event("Cooldown").OnClientEvent:Connect(function(action: string, readyAt: number)
	State.cooldownReadyAt[action] = readyAt
	State.changed:Fire("cooldown")
end)

Net.event("Notify").OnClientEvent:Connect(function(text: string)
	table.insert(State.notifications, { text = text, at = os.clock() })
	State.changed:Fire("notify")
end)

return State
