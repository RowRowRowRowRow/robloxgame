--!strict
-- Which input device the player is using (UserInputService.PreferredInput, which follows them when
-- they switch) and the on-screen name of each action's key for it (Config.Controls.Labels), so every
-- hint shows the right button: keyboard and mouse, gamepad or touch.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)

local Controls = {}

export type Device = "KeyboardAndMouse" | "Gamepad" | "Touch"

function Controls.device(): Device
	local p = UserInputService.PreferredInput
	if p == Enum.PreferredInput.Gamepad then
		return "Gamepad"
	elseif p == Enum.PreferredInput.Touch then
		return "Touch"
	end
	return "KeyboardAndMouse"
end

function Controls.gamepad(): boolean
	return Controls.device() == "Gamepad"
end

function Controls.touch(): boolean
	return Controls.device() == "Touch"
end

-- The key name for `action` (a key of Config.Controls.Labels) on the current device.
function Controls.label(action: string): string
	local l = (Config.Controls.Labels :: any)[action]
	return if l then l[Controls.device()] else action
end

-- Call `fn` whenever the player switches device.
function Controls.onChanged(fn: () -> ()): RBXScriptConnection
	return UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(fn)
end

return Controls
