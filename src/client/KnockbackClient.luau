--!strict
-- Applies server-ordered knockback/dash to our own character (we own its physics).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Knockback = require(Shared.Knockback)
local SkidClient = require(script.Parent.SkidClient)

local KnockbackClient = {}

function KnockbackClient.start()
	Net.event("Knockback").OnClientEvent:Connect(function(velocity: Vector3, duration: number)
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and typeof(velocity) == "Vector3" and typeof(duration) == "number" then
			SkidClient.stop(true)
			Knockback.apply(root, velocity, math.clamp(duration, 0, 1))
		end
	end)
end

return KnockbackClient
