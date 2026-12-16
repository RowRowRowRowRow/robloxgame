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
	Net.event("Knockback").OnClientEvent:Connect(function(velocity: Vector3, duration: number, stop: boolean?)
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 then
			return -- a knocked-out body belongs to the server's ragdoll fling
		end
		if root and typeof(velocity) == "Vector3" and typeof(duration) == "number" then
			SkidClient.stop(true)
			Knockback.apply(root, velocity, math.clamp(duration, 0, 1), stop == true)
		end
	end)
	-- On death, drop any forced velocity still running on our root (a knockback or the skid), so it
	-- can't fight the K.O. ragdoll's fling and pull the root out of the body.
	local function watch(character: Model)
		local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
		if not humanoid then
			return
		end
		humanoid.Died:Connect(function()
			SkidClient.stop(false)
			local root = character:FindFirstChild("HumanoidRootPart")
			if root then
				for _, name in { "KnockbackVelocity", "SkidVelocity", "AbilityVelocity" } do
					local lv = root:FindFirstChild(name)
					if lv then
						lv:Destroy()
					end
				end
			end
		end)
	end
	Players.LocalPlayer.CharacterAdded:Connect(watch)
	if Players.LocalPlayer.Character then
		task.spawn(watch, Players.LocalPlayer.Character)
	end
end

return KnockbackClient
