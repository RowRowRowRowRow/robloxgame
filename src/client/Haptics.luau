--!strict
-- Vibration on phones and gamepads for the moments that matter to you: landing a K.O., being knocked out, a parry,
-- your shield going, a goal, a blast close by. Devices without a motor ignore it. Off with the Camera shake setting.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local State = require(script.Parent.State)

local player = Players.LocalPlayer
local H = Config.Haptics

local Haptics = {}

local effects: { [string]: HapticEffect } = {}
local lastAt = 0

-- `kind`: a key of Config.Haptics.Kinds.
function Haptics.play(kind: string)
	local keys = (H.Kinds :: any)[kind]
	local now = os.clock()
	if not keys or not State.settings.shake or now - lastAt < H.Gap then
		return
	end
	lastAt = now
	local effect = effects[kind]
	if not effect then
		effect = Instance.new("HapticEffect")
		effect.Name = "BR_Haptic_" .. kind
		effect.Type = Enum.HapticEffectType.Custom
		local wave = {}
		for _, key in keys do
			table.insert(wave, FloatCurveKey.new(key[1], key[2], Enum.KeyInterpolationMode.Linear))
		end
		effect:SetWaveformKeys(wave)
		effect.Parent = Workspace
		effects[kind] = effect
	end
	effect:Play()
end

function Haptics.start()
	local function onCue(kind: string, position: Vector3, extra: any)
		local me = player.Character
		if not me then
			return
		end
		if kind == "goal" then
			if State.inMatch() then
				Haptics.play("Goal")
			end
		elseif kind == "explode" then
			local root = me:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") and typeof(position) == "Vector3" and (root.Position - position).Magnitude < H.BlastRange then
				Haptics.play("Blast")
			end
		elseif type(extra) ~= "table" then
			return
		elseif kind == "eliminate" then
			if extra.model == me then
				Haptics.play("KnockedOut")
			elseif extra.byUserId == player.UserId then
				Haptics.play("Hit")
			end
		elseif kind == "parry" and (extra.parrier == me or extra.attacker == me) then
			Haptics.play("Parry")
		elseif kind == "shieldHit" and extra.model == me then
			Haptics.play("Shield")
		end
	end
	Net.event("Fx_Cue").OnClientEvent:Connect(onCue)
	Net.unreliable("Fx_Play").OnClientEvent:Connect(onCue)
end

return Haptics
