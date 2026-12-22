--!strict
-- What the UI needs to know about the screen it is on: its size, and whether it is a TV across the room.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local C = require(ReplicatedStorage:WaitForChild("Shared").Config).Screens

local Screen = {}

-- A ScreenGui's size, kept by its own change signal. Reading AbsoluteSize straight after changing any UI makes
-- Roblox lay the whole screen out again on the spot. The HUD did that several times a frame, and it was the most
-- expensive thing the client did: per-frame code asks here instead.
local sizes: { [ScreenGui]: Vector2 } = setmetatable({}, { __mode = "k" }) :: any
function Screen.size(gui: ScreenGui): Vector2
	local size = sizes[gui]
	if not size then
		size = gui.AbsoluteSize
		sizes[gui] = size
		gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			sizes[gui] = gui.AbsoluteSize
		end)
	end
	return size :: Vector2
end

-- A console on a TV: seen from the couch, so text and buttons are bigger.
function Screen.tv(): boolean
	return GuiService.ViewportDisplaySize == Enum.DisplaySize.Large
end

-- How much bigger everything is drawn than on a desk (1 there).
function Screen.scale(): number
	return if Screen.tv() then C.TvScale else 1
end

-- Extra space (pixels) to keep from the left and right edges: many TVs cut off the outer few percent.
function Screen.edge(gui: ScreenGui): number
	return if Screen.tv() then math.floor(Screen.size(gui).X * C.TvEdge) else 0
end

return Screen
