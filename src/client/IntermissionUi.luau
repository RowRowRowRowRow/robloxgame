--!strict
-- Lobby intermission at the top of the screen, in place of the vote panel (VoteUi, unused for now).
-- A broadcast-style "between rounds" bar in the scrap-tech look (docs/art-direction.md):
--   [core badge]  INTERMISSION              (orange stripes left, blue stripes right)
--      12         NEXT UP  ·  2 TEAMS  ·  RECT
--                 [=========fuse burning down======*        ]
-- The badge is an energy core with the seconds left; it gives a kick each second. The fuse bar
-- burns from right to left with a spark at its tip and turns danger red for the last seconds.
-- Shown while the server's lobby countdown runs (State.vote.active) and you're not in a match or
-- AFK; the server picks the mode when it ends. Stays top-centre and clears the chat (ChatClear).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local ChatClear = require(script.Parent.ChatClear)
local State = require(script.Parent.State)
local ProgressUi = require(script.Parent.ProgressUi)

local P = Config.Palette
local player = Players.LocalPlayer

local IntermissionUi = {}

local TOP = 8
local BADGE = 78 -- core badge diameter
local PLATE_W, PLATE_H = 360, 70
local OVERLAP = 22 -- how far the badge sits over the plate's left end
local WIDTH = BADGE + PLATE_W - OVERLAP
local FUSE_H = 6
local RED_AT = 3 -- seconds left when the fuse and badge turn danger red

local DARK = P.Gunmetal:Lerp(Color3.new(0, 0, 0), 0.35)
local MUTED = P.WarmWhite:Lerp(P.Gunmetal, 0.4)
local TITLE = Font.fromEnum(Enum.Font.FredokaOne)
local SMALL = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)

local function frame(parent: Instance, name: string, color: Color3, transparency: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency or 0
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

local function round(f: GuiObject, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = f
end

local function label(parent: Instance, name: string, font: Font, size: number, color: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.FontFace = font
	t.TextSize = size
	t.TextColor3 = color
	t.Parent = parent
	return t
end

-- A parallelogram leaning right, `v` px wide at mid-height and `h` tall: one frame cut on both edges
-- by one gradient (UIGradient rotates through the frame's centre; same method as HudClaude's slivers).
local SLANT = 0.34 -- the HUD's slant: horizontal run per unit of height
local function sliver(parent: Instance, color: Color3, transparency: number, v: number, h: number): Frame
	local s = h * SLANT
	local w = v + s
	local f = frame(parent, "Stripe", color, transparency)
	f.Size = UDim2.fromOffset(w, h)
	local r = math.atan(s / h)
	local c = math.cos(r)
	local length = math.min(w / c, h / math.sin(r))
	local t1 = 0.5 - (v / 2) * c / length
	local t2 = 1 - t1
	local g = Instance.new("UIGradient")
	g.Rotation = math.deg(r)
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(t1 - 0.004, 1),
		NumberSequenceKeypoint.new(t1 + 0.004, 0),
		NumberSequenceKeypoint.new(t2 - 0.004, 0),
		NumberSequenceKeypoint.new(t2 + 0.004, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	g.Parent = f
	return f
end

-- Two slanted team stripes at one end of the plate, full height.
local function stripes(plate: Instance, color: Color3, right: boolean)
	for i = 0, 1 do
		local s = sliver(plate, color, i * 0.45, 9, PLATE_H)
		local x = 10 + i * 14
		s.AnchorPoint = Vector2.new(if right then 1 else 0, 0)
		s.Position = if right then UDim2.new(1, -x, 0, 0) else UDim2.fromOffset(x + OVERLAP, 0)
	end
end

function IntermissionUi.start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "BombRushIntermission"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	local root = frame(gui, "Root", DARK, 1)
	root.AnchorPoint = Vector2.new(0.5, 0)
	root.Size = UDim2.fromOffset(WIDTH, BADGE)
	local rootScale = Instance.new("UIScale")
	rootScale.Parent = root

	-- The plate: gunmetal, a core-gold trim line along the top, team stripes at both ends.
	local plate = Instance.new("CanvasGroup")
	plate.Name = "Plate"
	plate.BackgroundColor3 = P.Gunmetal
	plate.BorderSizePixel = 0
	plate.AnchorPoint = Vector2.new(0, 0.5)
	plate.Position = UDim2.new(0, BADGE - OVERLAP, 0.5, 0)
	plate.Size = UDim2.fromOffset(PLATE_W, PLATE_H)
	plate.Parent = root
	round(plate, UDim.new(0, 8))
	local trim = frame(plate, "Trim", P.CoreGold)
	trim.Size = UDim2.new(1, 0, 0, 3)
	stripes(plate, P.Orange, false)
	stripes(plate, P.Blue, true)

	local textLeft = OVERLAP + 44
	local textW = PLATE_W - textLeft - 44
	local title = label(plate, "Title", TITLE, 32, P.WarmWhite)
	title.Text = "INTERMISSION"
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Position = UDim2.fromOffset(textLeft, 5)
	title.Size = UDim2.fromOffset(textW, 34)
	local sub = label(plate, "Next", SMALL, 13, MUTED)
	sub.TextXAlignment = Enum.TextXAlignment.Left
	sub.Position = UDim2.fromOffset(textLeft + 2, 37)
	sub.Size = UDim2.fromOffset(textW, 14)

	-- The fuse: a dark track, a gold fill that burns down to the left, a spark at its tip.
	local track = frame(plate, "Fuse", DARK)
	track.Position = UDim2.fromOffset(textLeft + 2, PLATE_H - FUSE_H - 9)
	track.Size = UDim2.fromOffset(textW - 20, FUSE_H) -- stops short of the blue stripes
	round(track, UDim.new(0.5, 0))
	local fill = frame(track, "Fill", P.CoreGold)
	fill.Size = UDim2.fromScale(1, 1)
	round(fill, UDim.new(0.5, 0))
	local spark = frame(track, "Spark", P.WarmWhite)
	spark.AnchorPoint = Vector2.new(0.5, 0.5)
	spark.Size = UDim2.fromOffset(12, 12)
	spark.Position = UDim2.fromScale(1, 0.5)
	spark.ZIndex = 2
	round(spark, UDim.new(0.5, 0))
	local glow = Instance.new("UIStroke")
	glow.Color = P.CoreGold
	glow.Thickness = 3
	glow.Transparency = 0.35
	glow.Parent = spark

	-- The core badge: a gold ring round a dark core, the seconds in the middle.
	local badge = frame(root, "Core", DARK)
	badge.Size = UDim2.fromOffset(BADGE, BADGE)
	badge.ZIndex = 3
	round(badge, UDim.new(0.5, 0))
	local ring = Instance.new("UIStroke")
	ring.Color = P.CoreGold
	ring.Thickness = 5
	ring.Parent = badge
	local inner = frame(badge, "Inner", P.Gunmetal)
	inner.AnchorPoint = Vector2.new(0.5, 0.5)
	inner.Position = UDim2.fromScale(0.5, 0.5)
	inner.Size = UDim2.fromOffset(BADGE - 16, BADGE - 16)
	inner.ZIndex = 3
	round(inner, UDim.new(0.5, 0))
	local innerRing = Instance.new("UIStroke")
	innerRing.Color = P.CoreGold
	innerRing.Thickness = 1.5
	innerRing.Transparency = 0.6
	innerRing.Parent = inner
	local seconds = label(badge, "Seconds", TITLE, 38, P.CoreGold)
	seconds.Size = UDim2.fromScale(1, 1)
	seconds.ZIndex = 4
	local badgeScale = Instance.new("UIScale")
	badgeScale.Parent = badge

	local kick = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local shown = -1

	RunService.RenderStepped:Connect(function()
		local live = State.vote
		local open = not player:GetAttribute("BR_Afk") and live ~= nil and live.active == true and not State.inMatch()
		gui.Enabled = open and not State.overlayOpen
		-- One writer for the camera's lobby cursor flag: nothing here needs the cursor, only rewards.
		State.voteOpen = ProgressUi.rewardsVisible()
		if not gui.Enabled or not live then
			shown = -1
			return
		end
		ChatClear.place(gui, root, rootScale, WIDTH, TOP)

		local remaining = math.max(0, (live.endsAt or 0) - Workspace:GetServerTimeNow())
		local left = math.ceil(remaining)
		local danger = left <= RED_AT
		local hot = if danger then P.DangerRed else P.CoreGold
		local frac = math.clamp(remaining / Config.Vote.Duration, 0, 1)
		fill.Size = UDim2.fromScale(frac, 1)
		fill.BackgroundColor3 = hot
		spark.Position = UDim2.fromScale(frac, 0.5)
		spark.Visible = frac > 0
		glow.Color = hot
		ring.Color = hot
		innerRing.Color = hot
		seconds.TextColor3 = hot
		if left ~= shown then
			shown = left
			seconds.Text = tostring(left)
			badgeScale.Scale = if danger then 1.22 else 1.1
			TweenService:Create(badgeScale, kick, { Scale = 1 }):Play()
		end

		local mode = (Config.Modes :: any)[Config.ModeOrder[1]]
		local mapName = live.nextMap and (Config.MapNames :: any)[live.nextMap]
		local parts = { "NEXT UP" }
		if #Config.ModeOrder == 1 and mode then
			table.insert(parts, string.upper(mode.label))
		end
		if mapName then
			table.insert(parts, string.upper(mapName))
		end
		sub.Text = table.concat(parts, "  ·  ")
	end)
end

return IntermissionUi
