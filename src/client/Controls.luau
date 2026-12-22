--!strict
-- Which input device the player is using (UserInputService.PreferredInput, which follows them when
-- they switch) and the on-screen name of each action's key for it (saved binds or Config.Controls.Labels), so every
-- hint shows the right button: keyboard and mouse, gamepad or touch.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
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

-- Studio's device emulator has no gamepad: the LocalPlayer attribute BR_TestDevice stands in for one there.
local STUDIO = RunService:IsStudio()
local test: any = nil
if STUDIO then
	local function read()
		test = Players.LocalPlayer:GetAttribute("BR_TestDevice")
	end
	read()
	Players.LocalPlayer:GetAttributeChangedSignal("BR_TestDevice"):Connect(read)
end

function Controls.device(): Device
	if test == "Gamepad" or test == "Touch" or test == "KeyboardAndMouse" then
		return test
	end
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

-- What the connected pad itself calls a button that Config.Controls.Labels names (A, B, X, Y, R2, L1...): Roblox
-- reports it (GetStringForKeyCode): "ButtonCross" on PlayStation, "ButtonRT" for R2 on Xbox. Unknown pads keep ours.
local PAD: { [string]: Enum.KeyCode } = {
	A = Enum.KeyCode.ButtonA, B = Enum.KeyCode.ButtonB, X = Enum.KeyCode.ButtonX, Y = Enum.KeyCode.ButtonY,
	L1 = Enum.KeyCode.ButtonL1, L2 = Enum.KeyCode.ButtonL2, L3 = Enum.KeyCode.ButtonL3,
	R1 = Enum.KeyCode.ButtonR1, R2 = Enum.KeyCode.ButtonR2, R3 = Enum.KeyCode.ButtonR3,
}
function Controls.padName(label: string): string
	local key = PAD[label]
	local name = if key then UserInputService:GetStringForKeyCode(key) else ""
	return string.match(name, "^Button(%w+)$") or label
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
	return if Controls.gamepad() then Controls.padName(l.Gamepad) else l[Controls.device()]
end

-- Call `fn` whenever the player switches device.
function Controls.onChanged(fn: () -> ()): RBXScriptConnection
	if STUDIO then
		Players.LocalPlayer:GetAttributeChangedSignal("BR_TestDevice"):Connect(fn)
	end
	return UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(fn)
end

return Controls
