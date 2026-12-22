--!strict
-- Broadcast-style match screens, from the server's snapshot (Match._statsPayload):
--  * VS intro during the countdown: the sides facing off, with their players.
--  * ROUND STATS at Results: every player's line (eliminations, goals, steals, assists, parries, deaths, points), grouped
--    by side in team colours, and an awards strip (MVP, FINISHER, ...).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local State = require(script.Parent.State)
local Fx = require(script.Parent.Fx)
local Icons = require(script.Parent.Icons)
local CoreKit = require(script.Parent.CoreKit)
local Screen = require(script.Parent.Screen)

local Palette = Config.Palette
local player = Players.LocalPlayer

local RoundStats = {}

local INTRO_TIME = 2.8 -- seconds the VS intro stays up (the countdown is longer)
local PANEL_W = 780
local ROW_H = 34

type Side = { side: string, label: string, color: Color3 }

local function sidesOf(m: any): { Side }
	local out: { Side } = {}
	for _, s in m.scores or {} do
		table.insert(out, {
			side = s.side,
			label = s.label or s.side,
			color = if typeof(s.color) == "Color3" then s.color else Palette.WarmWhite,
		})
	end
	return out
end

local function text(parent: Instance, value: string, size: UDim2, pos: UDim2, font: Enum.Font, color: Color3?): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = size
	t.Position = pos
	t.Font = font
	t.Text = value
	t.TextScaled = true
	t.TextColor3 = color or Palette.WarmWhite
	t.Parent = parent
	return t
end

local function corner(f: GuiObject, r: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 8)
	c.Parent = f
end

local function stroke(f: GuiObject, color: Color3, thickness: number, transparency: number?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = f
end

-- Keep a fixed-size design on any screen: shrink it to fit.
local function fitScale(gui: ScreenGui, scale: UIScale, w: number, h: number)
	local function update()
		local size = gui.AbsoluteSize
		if size.X > 0 and size.Y > 0 then
			scale.Scale = math.min(Screen.scale(), (size.X - 24) / w, (size.Y - 24) / h)
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
	update()
end

function RoundStats.start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "BombRushRoundStats"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.IgnoreGuiInset = true
	gui.Parent = player:WaitForChild("PlayerGui")

	---------------------------------------------------------------------------
	-- VS intro
	local intro = Instance.new("Frame")
	intro.Name = "VsIntro"
	intro.AnchorPoint = Vector2.new(0.5, 0.5)
	intro.Position = UDim2.fromScale(0.5, 0.42)
	intro.Size = UDim2.fromOffset(900, 300)
	intro.BackgroundTransparency = 1
	intro.Visible = false
	intro.Parent = gui
	local introScale = Instance.new("UIScale")
	introScale.Parent = intro
	fitScale(gui, introScale, 900, 300)

	local introShownFor: any = nil -- the countdown (its phaseEndsAt) the intro was shown for

	-- Rebuilt for each countdown inside its own frame (the UIScale on `intro` must survive).
	local introBody: Frame? = nil

	local function showIntro(m: any)
		if introBody then
			introBody:Destroy()
		end
		local body = Instance.new("Frame")
		body.BackgroundTransparency = 1
		body.Size = UDim2.fromScale(1, 1)
		body.Parent = intro
		introBody = body
		local sides = sidesOf(m)
		local rows = if m.stats then m.stats.rows else {}
		local function namesOf(side: string): string
			local names = {}
			for _, r in rows do
				if r.side == side then
					table.insert(names, r.name)
				end
			end
			return table.concat(names, "\n")
		end
		if #sides == 2 then
			-- Two sides: slanted neon bars from the corners, names under each, VS in the middle.
			for i, s in sides do
				local left = i == 1
				local bar = Instance.new("Frame")
				bar.AnchorPoint = Vector2.new(0.5, 0.5)
				bar.Size = UDim2.fromOffset(520, 6)
				bar.Position = UDim2.new(if left then 0.18 else 0.82, 0, if left then 0.12 else 0.88, 0)
				bar.Rotation = -32
				bar.BackgroundColor3 = s.color
				bar.BorderSizePixel = 0
				bar.Parent = body
				local panel = Instance.new("Frame")
				panel.Size = UDim2.fromOffset(330, 92)
				panel.AnchorPoint = Vector2.new(0.5, 0.5)
				panel.Position = UDim2.new(if left then 0.27 else 0.73, 0, 0.36, 0)
				panel.BackgroundColor3 = Palette.Gunmetal
				panel.BackgroundTransparency = 0.15
				panel.Parent = body
				corner(panel, 14)
				stroke(panel, s.color, 3)
				text(panel, string.upper(s.label), UDim2.new(1, -24, 0.7, 0), UDim2.new(0, 12, 0.15, 0), Enum.Font.FredokaOne, s.color)
				local names = text(body, namesOf(s.side), UDim2.fromOffset(300, 110), UDim2.new(if left then 0.27 else 0.73, -150, 0.56, 0), Enum.Font.GothamBold)
				names.TextScaled = false
				names.TextSize = 22
				names.TextYAlignment = Enum.TextYAlignment.Top
			end
			local vs = text(body, "VS", UDim2.fromOffset(150, 110), UDim2.new(0.5, -75, 0.36, -55), Enum.Font.FredokaOne, Palette.CoreGold)
			local vsStroke = Instance.new("UIStroke")
			vsStroke.Color = Palette.Gunmetal
			vsStroke.Thickness = 4
			vsStroke.Parent = vs
		else
			-- Free-for-all or four teams: a title and everyone's name in their colour.
			local title = if m.mode == "FFA" then "FREE-FOR-ALL" else "4 TEAMS"
			text(body, title, UDim2.fromOffset(600, 90), UDim2.new(0.5, -300, 0.1, 0), Enum.Font.FredokaOne, Palette.CoreGold)
			local list = Instance.new("Frame")
			list.BackgroundTransparency = 1
			list.Size = UDim2.fromOffset(860, 150)
			list.Position = UDim2.new(0.5, -430, 0.45, 0)
			list.Parent = body
			local layout = Instance.new("UIGridLayout")
			layout.CellSize = UDim2.fromOffset(200, 40)
			layout.CellPadding = UDim2.fromOffset(12, 10)
			layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			layout.Parent = list
			for _, s in sides do
				local chip = Instance.new("TextLabel")
				chip.BackgroundColor3 = Palette.Gunmetal
				chip.BackgroundTransparency = 0.15
				chip.Font = Enum.Font.GothamBlack
				chip.TextScaled = true
				chip.TextColor3 = s.color
				local names = namesOf(s.side):gsub("\n", ", ")
				chip.Text = if names ~= "" then names else s.label
				chip.Parent = list
				corner(chip, 8)
				stroke(chip, s.color, 2)
			end
		end
		intro.Visible = true
		introScale.Scale = introScale.Scale * 0.85
		local target = introScale.Scale / 0.85
		TweenService:Create(introScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = target }):Play()
		local shownAt = os.clock()
		task.delay(INTRO_TIME, function()
			if os.clock() - shownAt >= INTRO_TIME - 0.05 then
				intro.Visible = false
			end
		end)
	end

	---------------------------------------------------------------------------
	-- ROUND STATS
	local panel = Instance.new("Frame")
	panel.Name = "RoundStats"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.BackgroundColor3 = Palette.Gunmetal
	panel.BackgroundTransparency = 0.02
	panel.Visible = false
	panel.Parent = gui
	corner(panel, 14)
	stroke(panel, CoreKit.NAVY, CoreKit.INK)
	local panelScale = Instance.new("UIScale")
	panelScale.Parent = panel
	local panelH = 400
	local function fitPanel()
		local size = gui.AbsoluteSize
		if size.X > 0 and size.Y > 0 then
			panelScale.Scale = math.min(Screen.scale(), (size.X - 24) / PANEL_W, (size.Y - 24) / panelH)
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitPanel)

	local COLUMNS = {
		{ key = "kos", label = "E" },
		{ key = "goals", label = "G" },
		{ key = "steals", label = "S" },
		{ key = "assists", label = "A" },
		{ key = "blocks", label = "P" },
		{ key = "deaths", label = "D" },
		{ key = "score", label = "PTS" },
	}
	local NAME_W = 300
	local COL_W = (PANEL_W - 40 - NAME_W) / #COLUMNS

	local function row(parent: Instance, y: number, r: any, color: Color3, mine: boolean)
		local f = Instance.new("Frame")
		f.Size = UDim2.fromOffset(PANEL_W - 40, ROW_H)
		f.Position = UDim2.fromOffset(20, y)
		-- Core Plate: a navy row with a slanted side-colour stripe; yours outlined warm white.
		f.BackgroundColor3 = CoreKit.NAVY
		f.Parent = parent
		corner(f, 6)
		if mine then
			stroke(f, Palette.WarmWhite, 3)
		end
		local stripe = Instance.new("Frame")
		stripe.BorderSizePixel = 0
		stripe.BackgroundColor3 = color
		stripe.Position = UDim2.fromOffset(12, 7)
		stripe.Size = UDim2.fromOffset(7, ROW_H - 14)
		stripe.Rotation = 14
		stripe.Parent = f
		corner(stripe, 2)
		local suffix = if r.isBot and not string.find(r.name, "(bot)", 1, true) then "  (bot)" else ""
		local name = text(f, r.name .. suffix, UDim2.fromOffset(NAME_W - 40, ROW_H - 10), UDim2.fromOffset(32, 5), Enum.Font.GothamBlack)
		name.TextXAlignment = Enum.TextXAlignment.Left
		for i, col in COLUMNS do
			local v = r[col.key]
			local cell = text(f, tostring(if typeof(v) == "number" then math.floor(v) else 0), UDim2.fromOffset(COL_W, ROW_H - 10), UDim2.fromOffset(NAME_W + (i - 1) * COL_W, 5), Enum.Font.GothamBlack)
			if col.key == "score" then
				cell.Font = Enum.Font.FredokaOne
				cell.TextColor3 = Palette.CoreGold
			end
		end
	end

	local shownResultsFor: string? = nil
	local celebratedFor: string? = nil

	-- Rebuilt for each results phase inside its own frame (the UIScale on `panel` must survive).
	local panelBody: Frame? = nil

	local function showResults(m: any)
		if panelBody then
			panelBody:Destroy()
		end
		local body = Instance.new("Frame")
		body.BackgroundTransparency = 1
		body.Size = UDim2.fromScale(1, 1)
		body.Parent = panel
		panelBody = body
		local stats = m.stats
		local rows = stats.rows or {}
		local awards = stats.awards or {}
		local sides = sidesOf(m)
		local colorOf: { [string]: Color3 } = {}
		for _, s in sides do
			colorOf[s.side] = s.color
		end
		local myId = "P" .. player.UserId

		local y = 14
		text(body, "ROUND STATS", UDim2.fromOffset(PANEL_W - 40, 40), UDim2.fromOffset(20, y), Enum.Font.FredokaOne, Palette.CoreGold)
		y += 44
		if typeof(m.message) == "string" then
			text(body, m.message, UDim2.fromOffset(PANEL_W - 40, 28), UDim2.fromOffset(20, y), Enum.Font.GothamBlack)
			y += 34
		end
		for i, col in COLUMNS do
			text(body, col.label, UDim2.fromOffset(COL_W, 20), UDim2.fromOffset(20 + NAME_W + (i - 1) * COL_W, y), Enum.Font.GothamBlack)
		end
		y += 24
		-- Team modes: grouped by side (in score order); free-for-all: one list, best first.
		local grouped = #sides >= 2 and m.mode ~= "FFA"
		local order: { string } = {}
		if grouped then
			for _, s in sides do
				table.insert(order, s.side)
			end
		else
			table.insert(order, "*")
		end
		for _, side in order do
			for _, r in rows do
				if side == "*" or r.side == side then
					local mine = r.id == myId
					row(body, y, r, colorOf[r.side] or Palette.Violet, mine)
					y += ROW_H + 6
				end
			end
			if grouped then
				y += 8
			end
		end
		local key = text(body, "E Eliminations   G Goals   S Steals   A Assists   P Parries   D Deaths   PTS Points",
			UDim2.fromOffset(PANEL_W - 40, 19), UDim2.fromOffset(20, y), Enum.Font.GothamBold)
		key.TextScaled = false
		key.TextSize = 16
		y += 26
		-- Awards strip.
		if #awards > 0 then
			y += 6
			local cardW = math.floor((PANEL_W - 40 - 12 * (#awards - 1)) / #awards)
			for i, a in awards do
				local who = "?"
				local whoColor = Palette.WarmWhite
				for _, r in rows do
					if r.id == a.id then
						who = r.name
						whoColor = colorOf[r.side] or whoColor
					end
				end
				local card = Instance.new("Frame")
				card.Size = UDim2.fromOffset(cardW, 84)
				card.Position = UDim2.fromOffset(20 + (i - 1) * (cardW + 12), y)
				card.BackgroundColor3 = CoreKit.CARD
				card.Parent = body
				corner(card, 10)
				stroke(card, CoreKit.NAVY, CoreKit.INK)
				local iconName = Icons.award[a.title]
				if iconName then
					Icons.image(card, iconName, 44, UDim2.new(1, -4, 0, 4), Vector2.new(1, 0))
				end
				text(card, a.title, UDim2.new(1, if iconName then -56 else -16, 0, 28), UDim2.fromOffset(8, 6), Enum.Font.FredokaOne, Palette.CoreGold)
				text(card, who, UDim2.new(1, if iconName then -56 else -16, 0, 24), UDim2.fromOffset(8, 34), Enum.Font.GothamBlack, whoColor:Lerp(Palette.WarmWhite, 0.2))
				local d = text(card, a.detail, UDim2.new(1, -16, 0, 16), UDim2.fromOffset(8, 60), Enum.Font.GothamBold)
				d.TextTransparency = 0.25
			end
			y += 84
		end
		y += 16
		panel.Size = UDim2.fromOffset(PANEL_W, y)
		panelH = y
		fitPanel()
		panel.Visible = true
		local target = panelScale.Scale
		panelScale.Scale = target * 0.9
		TweenService:Create(panelScale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = target }):Play()
	end

	local function syncFlag()
		State.matchScreenUp = intro.Visible or panel.Visible
	end
	intro:GetPropertyChangedSignal("Visible"):Connect(syncFlag)
	panel:GetPropertyChangedSignal("Visible"):Connect(syncFlag)

	State.changed.Event:Connect(function(kind: string)
		if kind ~= "match" and kind ~= "practice" then
			return
		end
		local m = State.match
		-- Players who stayed in practice aren't shown the match screens.
		if not m or State.inPractice() then
			intro.Visible = false
			panel.Visible = false
			shownResultsFor = nil -- rebuilt if we come back during the same results
			return
		end
		-- Intro: once per countdown (phaseEndsAt identifies it).
		if m.state == "Countdown" and m.stats then
			local key = m.phaseEndsAt
			if key ~= introShownFor then
				introShownFor = key
				showIntro(m)
			end
		elseif m.state ~= "Countdown" then
			intro.Visible = false
		end
		-- Results: built once per results phase.
		if m.state == "Results" and m.stats and m.stats.rows then
			local key = tostring(m.phaseEndsAt)
			if key ~= shownResultsFor then
				shownResultsFor = key
				showResults(m)
			end
			-- We won: a little celebration (hops and confetti on us), once per results phase. Checked on
			-- every Results snapshot: the winner can arrive a snapshot after the panel.
			local mySide = State.mySide()
			if celebratedFor ~= key and mySide and m.stats.winner == mySide then
				do
					local character = player.Character
					local humanoid = character and character:FindFirstChildOfClass("Humanoid")
					local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
					if humanoid and root and humanoid.Health > 0 then
						celebratedFor = key -- only once it plays (a K.O.'d winner retries on the next snapshot)
						local color = Palette.CoreGold
						for _, s in m.scores or {} do
							if s.side == mySide and typeof(s.color) == "Color3" then
								color = s.color
							end
						end
						Fx.confetti(root.Position, color, 30)
						for k = 0, 2 do
							task.delay(0.3 + k * 0.75, function()
								if humanoid.Parent and humanoid.Health > 0 and player.Character == character then
									humanoid.Jump = true
								end
							end)
						end
					end
				end
			end
		else
			shownResultsFor = nil
			panel.Visible = false
		end
	end)
end

return RoundStats
