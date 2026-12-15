--!strict
-- Which input device the player is using (UserInputService.PreferredInput, which follows them when
-- they switch) and the on-screen name of each action's key for it (saved binds or Config.Controls.Labels), so every
-- hint shows the right button: keyboard and mouse, gamepad or touch.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)

local State = require(script.Parent.State)
local Controls = {}
local short: { [string]: string } = {
	MouseButton1 = "LMB", MouseButton2 = "RMB", MouseButton3 = "MMB",
	LeftControl = "Ctrl", LeftAlt = "Alt",
}

function Controls.key(action: string): string
	local key = State.settings.binds[action]
	return short[key] or key
end

function Controls.input(action: string): any
	local key = State.settings.binds[action]
	return if key:sub(1, 5) == "Mouse" then (Enum.UserInputType :: any)[key] else (Enum.KeyCode :: any)[key]
end

function Controls.matches(action: string, input: InputObject): boolean
	local key = Controls.input(action)
	return input.KeyCode == key or input.UserInputType == key
end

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

-- A PlayStation pad's names for the face buttons that Config.Controls.Labels calls A, B, X and Y.
-- Roblox reports the connected pad's own name (GetStringForKeyCode); other pads keep the letter.
local FACE = { A = Enum.KeyCode.ButtonA, B = Enum.KeyCode.ButtonB, X = Enum.KeyCode.ButtonX, Y = Enum.KeyCode.ButtonY }
local PLAYSTATION = { ButtonCross = "Cross", ButtonCircle = "Circle", ButtonSquare = "Square", ButtonTriangle = "Triangle" }
local function padName(label: string): string
	local key = FACE[label]
	return if key then PLAYSTATION[UserInputService:GetStringForKeyCode(key)] or label else label
end

-- The key name for `action` (a key of Config.Controls.Labels) on the current device.
function Controls.label(action: string): string
	if Controls.device() == "KeyboardAndMouse" and State.settings.binds[action] then
		local alt = action .. "Alt"
		return Controls.key(action) .. (if State.settings.binds[alt] then "/" .. Controls.key(alt) else "")
	end
	local l = (Config.Controls.Labels :: any)[action]
	if not l then
		return action
	end
	return if Controls.gamepad() then padName(l.Gamepad) else l[Controls.device()]
end

-- Call `fn` whenever the player switches device.
function Controls.onChanged(fn: () -> ()): RBXScriptConnection
	return UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(fn)
end

return Controls
