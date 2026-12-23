--!strict
-- Top-centre lobby countdown. A slanted timer tile ticks beside the title and optional
-- map name. The fuse drains on server time and turns red with the tile at three seconds.
-- It sits at the very top edge of the screen, between Roblox's buttons and the top bar (`place`).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)
local ChatClear = require(script.Parent.ChatClear)
local Screen = require(script.Parent.Screen)
local State = require(script.Parent.State)
local ProgressUi = require(script.Parent.ProgressUi)

local IntermissionUi = {}
local player = Players.LocalPlayer
local P = Config.Palette

local TOP, WIDTH, HEIGHT = 2, 404, 88
local GAP = 10 -- to the buttons on either side
local MAX_TALL, MIN_SCALE = 0.15, 0.5 -- at most this much of the screen's height, so the lobby stays in view
local SLANT = 0.34
local RED_AT = 3
local PLACE_EVERY = 0.25 -- seconds between looks at the space it has
local DRAW_EVERY = 1 / 15 -- the fuse moves 11 px a second, and each change redraws the whole ribbon
local STEEL = P.Gunmetal:Lerp(P.WarmWhite, 0.18)
local HEAVY = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic)
local BOLD = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)

local function box(parent: Instance, name: string, color: Color3, x: number, y: number, w: number, h: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(w, h)
	f.Parent = parent
	return f
end

-- x and v describe the visible span at mid-height. As in HudClaude, the gradient
-- spans the centre line clipped to the box. Keep both cuts inside that span.
local function sliver(parent: Instance, name: string, color: Color3, x: number, y: number, v: number, h: number): Frame
	local run = h * SLANT
	local w = v + run
	local f = box(parent, name, color, x - run / 2, y, w, h)
	local r = math.atan(SLANT)
	local length = math.min(w / math.cos(r), h / math.sin(r))
	local a = 0.5 - v * math.cos(r) / (2 * length)
	local edge = 0.4 / length
	local g = Instance.new("UIGradient")
	g.Rotation = math.deg(r)
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(a - edge, 1),
		NumberSequenceKeypoint.new(a + edge, 0),
		NumberSequenceKeypoint.new(1 - a - edge, 0),
		NumberSequenceKeypoint.new(1 - a + edge, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	g.Parent = f
	return f
end

-- Two opaque, overlapping cuts give a continuous face wider than one gradient can span.
local function plate(parent: Instance, name: string, color: Color3, x: number, y: number, w: number, h: number)
	local half = w / 2
	sliver(parent, name, color, x, y, half + 1, h)
	sliver(parent, name, color, x + half - 1, y, half + 1, h)
end

local function label(parent: Instance, name: string, font: Font, size: number, color: Color3, x: number, y: number, w: number): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromOffset(x, y)
	t.Size = UDim2.fromOffset(w, size + 6)
	t.FontFace = font
	t.TextSize = size
	t.TextColor3 = color
	t.Text = ""
	t.Parent = parent
	return t
end

-- Centre the ribbon on the screen's top edge, as large as fits between Roblox's own buttons on the left and our
-- top bar (client/TopBar) on the right. If it reaches below the top bar it also keeps clear of the chat window.
local function place(playerGui: Instance, gui: ScreenGui, root: GuiObject, scale: UIScale)
	local screen = Screen.size(gui)
	local middle = gui.AbsolutePosition.X + screen.X / 2
	local inset = GuiService.TopbarInset
	local half = math.min(screen.X / 2, middle - inset.Min.X)
	local bar = playerGui:FindFirstChild("BombRushTopBar")
	local strip = bar and bar:FindFirstChild("Strip")
	if strip and strip:IsA("GuiObject") then
		local left = strip.AbsolutePosition.X
		local hint = strip:FindFirstChild("MouseHint")
		if hint and hint:IsA("TextLabel") and hint.Visible then
			left = math.min(left, hint.AbsolutePosition.X + hint.AbsoluteSize.X - hint.TextBounds.X)
		end
		half = math.min(half, left - middle)
	end
	local k = math.min(Screen.scale(), 2 * (half - GAP) / WIDTH, screen.Y * MAX_TALL / HEIGHT)
	local above = (inset.Max.Y - TOP) / HEIGHT -- this size stays level with the top bar
	local chat = if k > above then ChatClear.corner(playerGui) else nil
	if chat then
		k = math.min(k, math.max(above, 2 * (middle - chat.X - GAP) / WIDTH))
	end
	root.Position = UDim2.new(0.5, 0, 0, TOP)
	scale.Scale = math.max(k, MIN_SCALE)
end

function IntermissionUi.start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "BombRushIntermission"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.Enabled = false
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets -- up beside Roblox's top buttons, clear of notches
	local playerGui = player:WaitForChild("PlayerGui")
	gui.Parent = playerGui

	local root = box(gui, "Root", P.Gunmetal, 0, 0, WIDTH, HEIGHT)
	root.BackgroundTransparency = 1
	root.AnchorPoint = Vector2.new(0.5, 0)
	local rootScale = Instance.new("UIScale")
	rootScale.Parent = root

	local ribbon = Instance.new("CanvasGroup")
	ribbon.Name = "Ribbon"
	ribbon.BackgroundTransparency = 1
	ribbon.Size = UDim2.fromScale(1, 1)
	ribbon.Parent = root

	-- Stepped metal chassis with a narrow machined bevel and a soft upper highlight.
	plate(ribbon, "Backplate", P.Gunmetal, 15, 9, 375, 72)
	plate(ribbon, "Bevel", STEEL, 17, 6, 371, 69)
	plate(ribbon, "Face", P.Gunmetal, 19, 8, 367, 65)

	local sheen = box(ribbon, "Highlight", P.WarmWhite, 111, 8, 254, 45)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Transparency = NumberSequence.new(0.88, 1)
	gradient.Parent = sheen

	-- Team colours bookend the broadcast ribbon.
	sliver(ribbon, "Orange", P.Orange, 19, 8, 8, 65)
	sliver(ribbon, "Blue", P.Blue, 378, 8, 8, 65)
	sliver(ribbon, "BlueInset", P.Blue:Lerp(P.Gunmetal, 0.48), 369, 8, 5, 65)

	-- Optical centres follow the slant of the surrounding chassis.
	local title = label(ribbon, "Title", HEAVY, 29, P.WarmWhite, 245, 26, 240)
	title.Text = "INTERMISSION"
	local outline = Instance.new("UIStroke")
	outline.Color = P.Gunmetal
	outline.Thickness = 1.5
	outline.Parent = title

	local map = label(ribbon, "Map", BOLD, 15, P.WarmWhite:Lerp(P.Gunmetal, 0.18), 238, 49, 234)

	-- The moving tip stays continuous under the fixed divisions.
	local track = box(ribbon, "Fuse", STEEL, 121, 62, 228, 5)
	local fill = box(track, "Charge", P.CoreGold, 0, 0, 228, 5)
	for i = 1, 11 do
		sliver(track, "Divider", P.Gunmetal, i * 19 - 1, 0, 2, 5)
	end

	local glow = sliver(track, "Glow", P.CoreGold, 0, 0, 12, 9)
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	local tip = sliver(track, "Tip", P.WarmWhite, 0, 0, 3, 7)
	tip.AnchorPoint = Vector2.new(0.5, 0.5)

	-- The timer projects above and below the ribbon. Only the digits move on a tick.
	sliver(ribbon, "Socket", P.Gunmetal, 30, 0, 88, 86)
	sliver(ribbon, "Lip", STEEL, 32, 0, 84, 80)
	local tile = sliver(ribbon, "Timer", P.CoreGold, 35, 3, 78, 74)
	local glint = sliver(ribbon, "Glint", P.WarmWhite, 44, 4, 74, 26)
	glint.BackgroundTransparency = 0.84

	local seconds = label(ribbon, "Seconds", HEAVY, 46, P.Gunmetal, 73, 40, 82)
	local scale = Instance.new("UIScale")
	scale.Parent = seconds

	-- Reuse both tweens across countdowns, including overlay interruptions.
	local enter = TweenService:Create(ribbon, TweenInfo.new(0.24, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
		Position = UDim2.fromOffset(0, 0),
		GroupTransparency = 0,
	})
	local tickTween = TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Scale = 1,
	})
	local shown = -1
	local placeAt, drawAt = 0, 0

	RunService.RenderStepped:Connect(function()
		local live = State.vote
		local open = not player:GetAttribute("BR_Afk") and live ~= nil and live.active == true and not State.inMatch() and not State.lesson
		gui.Enabled = open and not State.overlayOpen
		-- Only the rewards screen needs the lobby cursor.
		State.voteOpen = ProgressUi.rewardsVisible()
		if not gui.Enabled or not live then
			shown = -1
			return
		end
		local now = os.clock()
		if now >= placeAt or shown == -1 then
			placeAt = now + PLACE_EVERY
			place(playerGui, gui, root, rootScale)
		end
		if now < drawAt and shown ~= -1 then
			return
		end
		drawAt = now + DRAW_EVERY

		if shown == -1 then
			enter:Cancel()
			ribbon.Position = UDim2.fromOffset(0, -14)
			ribbon.GroupTransparency = 1
			enter:Play()
		end

		local mapName = live.nextMap and (Config.MapNames :: any)[live.nextMap]
		map.Visible = type(mapName) == "string" and mapName ~= ""
		map.Text = if map.Visible then string.upper(mapName) else ""
		title.Position = if map.Visible then UDim2.fromOffset(245, 26) else UDim2.fromOffset(242, 35)

		local remaining = math.max(0, (live.endsAt or 0) - Workspace:GetServerTimeNow())
		local left = math.ceil(remaining)
		local frac = math.clamp(remaining / Config.Vote.Duration, 0, 1)
		fill.Size = UDim2.fromScale(frac, 1)
		tip.Position = UDim2.fromScale(frac, 0.5)
		glow.Position = tip.Position
		tip.Visible = frac > 0
		glow.Visible = tip.Visible
		glow.BackgroundTransparency = 0.65 + 0.15 * math.cos(remaining * math.pi * 2)

		if left ~= shown then
			shown = left
			local danger = left <= RED_AT
			local hot = if danger then P.DangerRed else P.CoreGold
			tile.BackgroundColor3 = hot
			fill.BackgroundColor3 = hot
			glow.BackgroundColor3 = hot
			seconds.Text = tostring(left)
			tickTween:Cancel()
			scale.Scale = if danger then 1.12 else 1.07
			tickTween:Play()
		end
	end)
end

return IntermissionUi
