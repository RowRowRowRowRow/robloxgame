--!strict
-- Lobby intermission at the top of the screen, in place of the vote panel (VoteUi, unused for now):
--   a cream "Intermission" plate with corner brackets, and under it a dark timer chip with a
--   stopwatch and the seconds left ("0:12"). Shown while the server's lobby countdown runs
--   (State.vote.active) and you're not in a match or AFK. The server picks the mode when it ends.
-- The block stays top-centre and scales down to clear the chat window (see ChatClear).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local ChatClear = require(script.Parent.ChatClear)
local State = require(script.Parent.State)
local ProgressUi = require(script.Parent.ProgressUi)

local Palette = Config.Palette
local player = Players.LocalPlayer

local IntermissionUi = {}

local TOP = 6
local PLATE_W, PLATE_H = 300, 72
local CHIP_W, CHIP_H = 120, 36
local GAP = 10
local WIDTH = PLATE_W

local CREAM = Palette.WarmWhite:Lerp(Color3.new(1, 1, 1), 0.55)
local INK = Palette.Gunmetal:Lerp(Color3.new(0, 0, 0), 0.45)
local TAN = Palette.WarmWhite:Lerp(Palette.Orange, 0.3):Lerp(Palette.Gunmetal, 0.2)
local CHIP = Palette.Gunmetal:Lerp(Color3.new(0, 0, 0), 0.5)
local BOLD = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold)

local function frame(parent: Instance, name: string, size: UDim2, pos: UDim2, color: Color3, transparency: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Size = size
	f.Position = pos
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency or 0
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

-- Four L-shaped corner brackets inset `inset` px inside `parent`.
local function brackets(parent: GuiObject, color: Color3, arm: number, thick: number, inset: number)
	for _, c in { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) } do
		local holder = frame(parent, "Bracket", UDim2.fromOffset(arm, arm),
			UDim2.new(c.X, if c.X == 0 then inset else -inset, c.Y, if c.Y == 0 then inset else -inset), color, 1)
		holder.AnchorPoint = c
		holder.ZIndex = 3
		local h = frame(holder, "H", UDim2.fromOffset(arm, thick), UDim2.fromScale(0, c.Y), color)
		h.AnchorPoint = Vector2.new(0, c.Y)
		h.ZIndex = 3
		local v = frame(holder, "V", UDim2.fromOffset(thick, arm), UDim2.fromScale(c.X, 0), color)
		v.AnchorPoint = Vector2.new(c.X, 0)
		v.ZIndex = 3
	end
end

-- A small stopwatch: ring, crown on top, one hand.
local function stopwatch(parent: Instance, size: number, color: Color3): Frame
	local root = frame(parent, "Stopwatch", UDim2.fromOffset(size, size), UDim2.new(0, 12, 0.5, 1), color, 1)
	root.AnchorPoint = Vector2.new(0, 0.5)
	local ring = frame(root, "Ring", UDim2.fromOffset(size - 2, size - 2), UDim2.fromOffset(1, 2), color, 1)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = ring
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 2.5
	stroke.Parent = ring
	local crown = frame(root, "Crown", UDim2.fromOffset(6, 3), UDim2.new(0.5, 0, 0, -2), color)
	crown.AnchorPoint = Vector2.new(0.5, 0)
	local hand = frame(ring, "Hand", UDim2.fromOffset(2.5, (size - 2) * 0.34), UDim2.fromScale(0.5, 0.5), color)
	hand.AnchorPoint = Vector2.new(0.5, 1)
	return root
end

function IntermissionUi.start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "BombRushIntermission"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	local root = frame(gui, "Root", UDim2.fromOffset(WIDTH, PLATE_H + GAP + CHIP_H), UDim2.new(0.5, 0, 0, TOP), CREAM, 1)
	root.AnchorPoint = Vector2.new(0.5, 0)
	local rootScale = Instance.new("UIScale")
	rootScale.Parent = root

	local plate = frame(root, "Plate", UDim2.fromOffset(PLATE_W, PLATE_H), UDim2.fromScale(0.5, 0), CREAM)
	plate.AnchorPoint = Vector2.new(0.5, 0)
	brackets(plate, TAN, 16, 3, 7)
	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.Size = UDim2.fromScale(1, 1)
	title.FontFace = BOLD
	title.TextSize = 46
	title.TextColor3 = INK
	title.Text = "Intermission"
	title.ZIndex = 2
	title.Parent = plate

	local chip = frame(root, "Timer", UDim2.fromOffset(CHIP_W, CHIP_H), UDim2.new(0.5, 0, 0, PLATE_H + GAP), CHIP, 0.15)
	chip.AnchorPoint = Vector2.new(0.5, 0)
	brackets(chip, TAN, 9, 2, 3)
	stopwatch(chip, 18, TAN)
	local time = Instance.new("TextLabel")
	time.Name = "Time"
	time.BackgroundTransparency = 1
	time.Position = UDim2.fromOffset(36, 0)
	time.Size = UDim2.new(1, -44, 1, 0)
	time.FontFace = BOLD
	time.TextSize = 24
	time.TextColor3 = TAN
	time.TextXAlignment = Enum.TextXAlignment.Center
	time.ZIndex = 2
	time.Parent = chip

	RunService.RenderStepped:Connect(function()
		local live = State.vote
		local open = not player:GetAttribute("BR_Afk") and live ~= nil and live.active == true and not State.inMatch()
		gui.Enabled = open and not State.overlayOpen
		-- One writer for the camera's lobby cursor flag: nothing here needs the cursor, only rewards.
		State.voteOpen = ProgressUi.rewardsVisible()
		if not gui.Enabled or not live then
			return
		end
		ChatClear.place(gui, root, rootScale, WIDTH, TOP)
		local left = math.max(0, math.ceil((live.endsAt or 0) - Workspace:GetServerTimeNow()))
		time.Text = ("%d:%02d"):format(left // 60, left % 60)
	end)
end

return IntermissionUi
