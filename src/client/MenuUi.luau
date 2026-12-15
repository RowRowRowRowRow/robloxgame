--!strict
-- The lobby menu: a rail of buttons on the left edge (LOCKER, PRACTICE, HOW TO PLAY, SETTINGS, STATS) and
-- the panels they open. Shown outside matches (lobby and practice). M toggles it; an open panel
-- frees the mouse (State.menuOpen, CameraController). Touch players tap the buttons directly.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local State = require(script.Parent.State)
local HowToPlay = require(script.Parent.HowToPlay)
local Controls = require(script.Parent.Controls)
local ProgressUi = require(script.Parent.ProgressUi)
local Icons = require(script.Parent.Icons)
local CoreKit = require(script.Parent.CoreKit)

local Palette = Config.Palette
local player = Players.LocalPlayer
local PracticeRemote = Net.event("Lobby_Practice")
local ProgressRemote = Net.event("Progress_Request")

local MenuUi = {}

local RAIL_W, BUTTON_H, GAP = 190, 46, 12
local PANEL_W, PANEL_H = 420, 330
local TITLE_ICONS = { SETTINGS = "settings", STATS = "stats", LOCKER = "locker" }

local function corner(f: GuiObject, r: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 10)
	c.Parent = f
end

local function stroke(f: GuiObject, color: Color3, thickness: number, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = f
	return s
end

local function text(parent: Instance, value: string, size: UDim2, pos: UDim2, font: Enum.Font, color: Color3?, textSize: number?): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = size
	t.Position = pos
	t.Font = font
	t.Text = value
	t.TextColor3 = color or Palette.WarmWhite
	if textSize then
		t.TextSize = textSize
	else
		t.TextScaled = true
	end
	t.Parent = parent
	return t
end

-- Core Plate two-tone: the colour on top (the highlight band), a step darker below.
local function twoTone(f: GuiObject)
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.44, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.441, Color3.new(0.82, 0.82, 0.82)),
		ColorSequenceKeypoint.new(1, Color3.new(0.82, 0.82, 0.82)),
	})
	g.Parent = f
end

-- The navy lip under a Core Plate piece (a child sitting just below its outline).
local function lip(f: GuiObject, r: number)
	local l = Instance.new("Frame")
	l.Name = "Lip"
	l.BorderSizePixel = 0
	l.BackgroundColor3 = CoreKit.NAVY
	l.AnchorPoint = Vector2.new(0.5, 0)
	l.Position = UDim2.new(0.5, 0, 1, CoreKit.INK - 2)
	l.Size = UDim2.new(1, -math.floor(r * 0.8), 0, CoreKit.LIP + 1)
	l.Parent = f
	corner(l, 3)
end

-- A Core Plate button. `filled`: the plate is `color` with dark or light ink to suit it (panel actions);
-- otherwise a gunmetal plate with warm-white text (the rail).
local function button(parent: Instance, label: string, size: UDim2, pos: UDim2, color: Color3, filled: boolean?): TextButton
	local solid = filled ~= false
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = pos
	b.BackgroundColor3 = if solid then color else CoreKit.GUN_HI
	b.BackgroundTransparency = 0
	b.AutoButtonColor = true
	b.FontFace = CoreKit.HEAVY
	local lum = 0.3 * color.R + 0.59 * color.G + 0.11 * color.B
	b.TextColor3 = if solid and lum > 0.45 then CoreKit.NAVY else Palette.WarmWhite
	b.TextSize = 18
	b.Text = label
	b.Parent = parent
	corner(b, 8)
	stroke(b, CoreKit.NAVY, CoreKit.INK)
	twoTone(b)
	lip(b, 8)
	return b
end

function MenuUi.start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "BombRushMenu"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 8
	gui.Parent = player:WaitForChild("PlayerGui")

	---------------------------------------------------------------------------
	-- Rail
	local rail = Instance.new("Frame")
	rail.Name = "Rail"
	rail.AnchorPoint = Vector2.new(0, 0.5)
	rail.Position = UDim2.new(0, 14, 0.5, 0)
	rail.Size = UDim2.fromOffset(RAIL_W, 5 * (BUTTON_H + GAP) + 30)
	rail.BackgroundTransparency = 1
	rail.Parent = gui
	local railScale = Instance.new("UIScale")
	railScale.Parent = rail

	local hint = text(rail, "", UDim2.fromOffset(RAIL_W, 22), UDim2.fromOffset(0, 0), Enum.Font.GothamBlack, Palette.CoreGold, 16)
	hint.TextXAlignment = Enum.TextXAlignment.Left
	local function showHint()
		hint.Text = ("[%s] MENU"):format(Controls.label("Menu"))
		hint.Visible = not Controls.touch()
	end
	showHint()
	Controls.onChanged(showHint)

	ProgressUi.badge(rail, UDim2.fromOffset(0, -86)) -- level, XP and coins above the rail

	local entries = {
		{ key = "locker", label = "LOCKER", color = Palette.Green, icon = "locker" },
		{ key = "practice", label = "PRACTICE", color = Palette.Violet, icon = "practice" },
		{ key = "help", label = "HOW TO PLAY", color = Palette.CoreGold, icon = "core" },
		{ key = "settings", label = "SETTINGS", color = Palette.Blue, icon = "settings" },
		{ key = "stats", label = "STATS", color = Palette.Orange, icon = "stats" },
	}
	local buttons: { [string]: TextButton } = {}
	for i, e in entries do
		local b = button(rail, e.label, UDim2.fromOffset(RAIL_W, BUTTON_H), UDim2.fromOffset(0, 28 + (i - 1) * (BUTTON_H + GAP)), e.color, false)
		-- UIPadding moves children too, so the icon sits at -padding + 4 to land 4 px from the edge.
		Icons.image(b, e.icon, BUTTON_H - 6, UDim2.new(0, 4 - (BUTTON_H + 2), 0.5, 0), Vector2.new(0, 0.5))
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, BUTTON_H + 2)
		pad.Parent = b
		-- The padding moves and narrows the lip too: undo it.
		local l = b:FindFirstChild("Lip") :: Frame?
		if l then
			l.Position = UDim2.new(0.5, -(BUTTON_H + 2) / 2, 1, CoreKit.INK - 2)
			l.Size = UDim2.new(1, BUTTON_H + 2 - 6, 0, CoreKit.LIP + 1)
		end
		b.TextXAlignment = Enum.TextXAlignment.Left
		b.TextSize = 16
		buttons[e.key] = b
	end

	---------------------------------------------------------------------------
	-- Panel (one at a time, rebuilt per open)
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	-- Below the top-centre vote panel, beside the rail.
	panel.AnchorPoint = Vector2.new(0, 0)
	panel.Position = UDim2.new(0, 14 + RAIL_W + 16, 0.47, 0)
	panel.Size = UDim2.fromOffset(PANEL_W, PANEL_H)
	panel.BackgroundColor3 = Palette.Gunmetal
	panel.BackgroundTransparency = 0
	panel.Visible = false
	panel.Parent = gui
	corner(panel, 14)
	stroke(panel, CoreKit.NAVY, CoreKit.INK)
	lip(panel, 14)
	do -- a thin highlight band along the top
		local band = Instance.new("Frame")
		band.Name = "Band"
		band.BorderSizePixel = 0
		band.BackgroundColor3 = CoreKit.GUN_HI
		band.Size = UDim2.new(1, 0, 0, 14)
		band.Parent = panel
		corner(band, 14)
		local cover = Instance.new("Frame")
		cover.BorderSizePixel = 0
		cover.BackgroundColor3 = Palette.Gunmetal
		cover.Position = UDim2.fromOffset(0, 8)
		cover.Size = UDim2.new(1, 0, 0, 6)
		cover.Parent = band
	end
	local panelScale = Instance.new("UIScale")
	panelScale.Parent = panel
	local body: Frame? = nil
	local openKey: string? = nil

	local function fit()
		local s = gui.AbsoluteSize
		if s.X > 0 and s.Y > 0 then
			local k = math.min(1, (s.X - 40) / (RAIL_W + PANEL_W + 50), (s.Y * 0.5 - 16) / PANEL_H)
			railScale.Scale = k
			panelScale.Scale = k
			panel.Position = UDim2.new(0, 14 + (RAIL_W + 16) * k, 0.47, 0)
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()

	-- Gamepad: menus are driven by UI selection (the stick moves between buttons, A presses).
	local function selectIn(container: Instance)
		if not Controls.gamepad() then
			return
		end
		local first: GuiObject? = nil
		for _, d in container:GetDescendants() do
			if d:IsA("TextButton") and d.Visible then
				if d.Text ~= "X" then
					GuiService.SelectedObject = d
					return
				end
				first = first or d
			end
		end
		GuiService.SelectedObject = first
	end
	local function selectionIn(container: Instance): boolean
		local s = GuiService.SelectedObject
		return s ~= nil and s:IsDescendantOf(container)
	end

	local function closePanel()
		openKey = nil
		panel.Visible = false
		if body then
			body:Destroy()
			body = nil
		end
		if State.menuOpen and not selectionIn(rail) then
			selectIn(rail)
		end
	end

	local function newBody(title: string, _color: Color3): Frame
		if body then
			body:Destroy()
		end
		local b = Instance.new("Frame")
		b.BackgroundTransparency = 1
		b.Size = UDim2.fromScale(1, 1)
		b.Parent = panel
		body = b
		local t = text(b, title, UDim2.new(1, -80, 0, 30), UDim2.fromOffset(20, 18), Enum.Font.GothamBlack, Palette.WarmWhite, 26)
		t.FontFace = CoreKit.HEAVY
		t.TextXAlignment = Enum.TextXAlignment.Left
		local icon = TITLE_ICONS[title]
		if icon then
			Icons.image(b, icon, 38, UDim2.fromOffset(18, 14))
			t.Position = UDim2.fromOffset(64, 18)
		end
		local close = button(b, "X", UDim2.fromOffset(36, 36), UDim2.new(1, -48, 0, 14), Palette.WarmWhite)
		close.Activated:Connect(closePanel)
		panel.Visible = true
		task.defer(selectIn, b) -- once the rows are built
		return b
	end

	-- A labelled row with a value and one or two buttons.
	local function settingRow(parent: Frame, y: number, name: string, value: () -> string, actions: { { label: string, run: () -> () } })
		local l = text(parent, name, UDim2.fromOffset(170, 30), UDim2.fromOffset(24, y), Enum.Font.GothamBold, nil, 17)
		l.TextXAlignment = Enum.TextXAlignment.Left
		local v = text(parent, value(), UDim2.fromOffset(80, 30), UDim2.fromOffset(190, y), Enum.Font.GothamBlack, Palette.CoreGold, 18)
		for i, a in actions do
			local b = button(parent, a.label, UDim2.fromOffset(52, 32), UDim2.fromOffset(PANEL_W - 24 - i * 58 + 6, y - 1), Palette.Blue)
			b.Activated:Connect(function()
				a.run()
				v.Text = value()
			end)
		end
	end

	local function onOff(b: boolean): string
		return if b then "ON" else "OFF"
	end

	local function openSettings()
		local b = newBody("SETTINGS", Palette.Blue)
		local st = State.settings
		settingRow(b, 80, "Sound volume", function()
			return ("%d%%"):format(math.floor(st.volume * 100 + 0.5))
		end, {
			{ label = "+", run = function()
				st.volume = math.min(1, st.volume + 0.1)
			end },
			{ label = "-", run = function()
				st.volume = math.max(0, st.volume - 0.1)
			end },
		})
		settingRow(b, 130, "Camera shake", function()
			return onOff(st.shake)
		end, { { label = "SWAP", run = function()
			st.shake = not st.shake
		end } })
		settingRow(b, 180, "Control hints", function()
			return onOff(st.hints)
		end, { { label = "SWAP", run = function()
			st.hints = not st.hints
		end } })
		settingRow(b, 230, "View", function()
			return if st.firstPerson then "1ST" else "3RD"
		end, { { label = "SWAP", run = function()
			st.firstPerson = not st.firstPerson
		end } })
		local note = text(b, "Mouse sensitivity is in the Roblox menu (Esc).", UDim2.new(1, -48, 0, 40), UDim2.fromOffset(24, 290), Enum.Font.GothamBold, nil, 14)
		note.TextWrapped = true
		note.TextTransparency = 0.3
	end

	local function openStats()
		local b = newBody("STATS", Palette.Orange)
		local ls = player:FindFirstChild("leaderstats")
		local y = 80
		for _, name in { "Wins", "Goals", "K.O.s" } do
			local v = ls and ls:FindFirstChild(name)
			local value = if v and v:IsA("IntValue") then v.Value else 0
			local l = text(b, string.upper(name), UDim2.fromOffset(200, 40), UDim2.fromOffset(40, y), Enum.Font.GothamBlack, nil, 22)
			l.TextXAlignment = Enum.TextXAlignment.Left
			local n = text(b, tostring(value), UDim2.fromOffset(120, 40), UDim2.new(1, -160, 0, y), Enum.Font.FredokaOne, Palette.CoreGold, 34)
			n.TextXAlignment = Enum.TextXAlignment.Right
			y += 52
		end
		local note = text(b, "This session. Win matches, score goals and knock rivals out to climb the player list.", UDim2.new(1, -48, 0, 44), UDim2.fromOffset(24, y + 10), Enum.Font.GothamBold, nil, 14)
		note.TextWrapped = true
		note.TextTransparency = 0.3
	end

	-- The Locker: abilities (the dash slot), hammer skins and today's quests (server/Progress).
	local ABILITIES = { "dash", "blink", "grapple", "shockwave" }
	local SKINS = { "classic", "ember", "frost", "thunder" }
	local lockerTab = "abilities"
	local lockerConn: RBXScriptConnection? = nil
	local function openLocker()
		local b = newBody("LOCKER", Palette.Green)
		local content = Instance.new("Frame")
		content.BackgroundTransparency = 1
		content.Size = UDim2.new(1, 0, 1, -96)
		content.Position = UDim2.fromOffset(0, 96)
		content.Parent = b
		local tabs = {}
		local function row(y: number, name: string, blurb: string, nameColor: Color3?, icon: string?): Frame
			local f = Instance.new("Frame")
			f.BackgroundColor3 = CoreKit.NAVY
			f.BackgroundTransparency = 0
			f.Size = UDim2.new(1, -32, 0, 48)
			f.Position = UDim2.fromOffset(16, y)
			f.Parent = content
			corner(f, 8)
			local x = 12
			if icon then
				Icons.image(f, icon, 42, UDim2.new(0, 6, 0.5, 0), Vector2.new(0, 0.5))
				x = 54
			end
			local n = text(f, name, UDim2.new(1, -150 - x + 12, 0, 24), UDim2.fromOffset(x, 3), Enum.Font.GothamBlack, nameColor, 17)
			n.TextXAlignment = Enum.TextXAlignment.Left
			local d = text(f, blurb, UDim2.new(1, -150 - x + 12, 0, 18), UDim2.fromOffset(x, 26), Enum.Font.GothamBold, nil, 12)
			d.TextXAlignment = Enum.TextXAlignment.Left
			d.TextTransparency = 0.25
			d.TextTruncate = Enum.TextTruncate.AtEnd
			return f
		end
		local function action(f: Frame, label: string, color: Color3, run: (() -> ())?)
			local btn = button(f, label, UDim2.fromOffset(124, 36), UDim2.new(1, -130, 0, 6), color)
			btn.TextSize = 15
			if not run then
				btn.AutoButtonColor = false
				btn.BackgroundTransparency = 0.25
			else
				btn.Activated:Connect(run)
			end
			return btn
		end
		local function itemRows(ids: { string }, kind: string)
			local st = ProgressUi.state
			for i, id in ids do
				local item = Config.Progress.Items[id]
				local y = (i - 1) * 54
				local isTrial = st and st.trial == id and not (st.owned and st.owned[id])
				local f = row(y, item.name .. (if isTrial then "" elseif item.rarity then "  · " .. string.upper(item.rarity) else ""), if isTrial then "Free to try today" else item.blurb, if isTrial then Palette.Green else nil, if kind == "ability" then id else "skins")
				if not st then
					action(f, "...", Palette.WarmWhite, nil)
					continue
				end
				local owned = st.owned and st.owned[id]
				local current = if kind == "ability" then st.active == id else st.equipped.skin == id
				-- Today's free trial: TRY (equip for today) next to the way to keep it for good.
				if isTrial and not current then
					local tryBtn = button(f, "TRY", UDim2.fromOffset(56, 36), UDim2.new(1, -192, 0, 6), Palette.Green)
					tryBtn.TextSize = 15
					tryBtn.Activated:Connect(function()
						ProgressRemote:FireServer("equip", id)
					end)
				end
				if current then
					action(f, if owned then "EQUIPPED" else "ON TRIAL", Palette.Green, nil)
					if not owned and kind == "ability" and st.canPick then
						-- still offer the free pick below the row text
						local pickBtn = button(f, "KEEP FREE", UDim2.fromOffset(90, 36), UDim2.new(1, -226, 0, 6), Palette.Orange)
						pickBtn.TextSize = 13
						pickBtn.Activated:Connect(function()
							ProgressRemote:FireServer("pick", id)
						end)
					end
				elseif owned then
					action(f, "EQUIP", Palette.Blue, function()
						ProgressRemote:FireServer("equip", id)
					end)
				elseif kind == "ability" and st.canPick then
					action(f, "FREE PICK", Palette.Orange, function()
						ProgressRemote:FireServer("pick", id)
					end)
				elseif item.price then
					local short = item.price - st.coins
					local btn = action(f, ProgressUi.format(item.price) .. " coins", if short > 0 then Palette.WarmWhite else Palette.CoreGold, nil)
					btn.AutoButtonColor = true
					btn.BackgroundTransparency = 0.12
					btn.Activated:Connect(function()
						if short > 0 then
							btn.Text = ("NEED %s MORE"):format(ProgressUi.format(short))
							task.delay(1.2, function()
								if btn.Parent then
									btn.Text = ProgressUi.format(item.price) .. " coins"
								end
							end)
						else
							ProgressRemote:FireServer("buy", id)
						end
					end)
				end
			end
			if kind == "ability" and st and st.canPick then
				local n = text(content, "Level " .. st.pickLevel .. " reward: pick one ability free!", UDim2.new(1, -32, 0, 18), UDim2.fromOffset(16, 4 * 54 - 2), Enum.Font.GothamBold, Palette.Orange, 13)
				n.TextXAlignment = Enum.TextXAlignment.Left
			end
		end
		local function questRows()
			local st = ProgressUi.state
			if not st then
				return
			end
			for i, q in st.quests do
				local f = row((i - 1) * 54, q.label, if q.done then "Done!" else ("%d / %d"):format(q.progress, q.target), if q.done then Palette.Green else nil, "quest")
				action(f, ("+%d coins"):format(q.coins), if q.done then Palette.Green else Palette.CoreGold, nil)
			end
			local y = #st.quests * 54
			local fw = text(content, if st.firstWinUsed then "First win of the day: claimed. Back tomorrow!" else "First win of the day: DOUBLE coins and XP!", UDim2.new(1, -170, 0, 36), UDim2.fromOffset(18, y), Enum.Font.GothamBold, if st.firstWinUsed then nil else Palette.Orange, 13)
			fw.TextXAlignment = Enum.TextXAlignment.Left
			fw.TextWrapped = true
			if not st.rerolled then
				local rb = button(content, "NEW QUESTS", UDim2.fromOffset(124, 32), UDim2.new(1, -146, 0, y + 2), Palette.Blue)
				rb.TextSize = 14
				rb.Activated:Connect(function()
					ProgressRemote:FireServer("reroll")
				end)
			end
			if st.offline or not st.saving then
				local note = text(content, if st.offline then "Progress isn't saved here (no data access)." else "Progress isn't saving right now.", UDim2.new(1, -32, 0, 16), UDim2.fromOffset(18, y + 38), Enum.Font.GothamBold, nil, 12)
				note.TextXAlignment = Enum.TextXAlignment.Left
				note.TextTransparency = 0.3
			end
		end
		local function fill()
			for _, c in content:GetChildren() do
				c:Destroy()
			end
			for key, t in tabs do
				local on = key == lockerTab
				t.BackgroundColor3 = if on then Palette.WarmWhite else CoreKit.NAVY
				t.TextColor3 = if on then CoreKit.NAVY else CoreKit.DIM
			end
			if lockerTab == "abilities" then
				itemRows(ABILITIES, "ability")
			elseif lockerTab == "skins" then
				itemRows(SKINS, "skin")
			else
				questRows()
			end
		end
		for i, t in { { "abilities", "ABILITIES" }, { "skins", "SKINS" }, { "quests", "QUESTS" } } do
			local tb = button(b, t[2], UDim2.fromOffset(122, 32), UDim2.fromOffset(16 + (i - 1) * 130, 56), Palette.Green)
			tb.TextSize = 15
			tabs[t[1]] = tb
			tb.Activated:Connect(function()
				lockerTab = t[1]
				fill()
			end)
		end
		fill()
		if lockerConn then
			lockerConn:Disconnect()
		end
		lockerConn = ProgressUi.changed.Event:Connect(function()
			if openKey == "locker" and content.Parent then
				fill()
			end
		end)
	end

	local function setOpen(open: boolean)
		State.menuOpen = open
		if open then
			selectIn(rail)
		else
			closePanel()
			if selectionIn(gui) then
				GuiService.SelectedObject = nil
			end
		end
	end

	local function toggle(key: string, open: () -> ())
		if openKey == key then
			closePanel()
			return
		end
		openKey = key
		open()
	end

	buttons.locker.Activated:Connect(function()
		toggle("locker", openLocker)
		State.menuOpen = openKey ~= nil or State.menuOpen
	end)
	buttons.settings.Activated:Connect(function()
		toggle("settings", openSettings)
		State.menuOpen = openKey ~= nil or State.menuOpen
	end)
	buttons.stats.Activated:Connect(function()
		toggle("stats", openStats)
		State.menuOpen = openKey ~= nil or State.menuOpen
	end)
	buttons.help.Activated:Connect(function()
		closePanel()
		if selectionIn(gui) then
			GuiService.SelectedObject = nil -- the card takes over; it closes on any button
		end
		HowToPlay.show() -- keeps the mouse free until the card closes
	end)
	buttons.practice.Activated:Connect(function()
		-- The menu closes when the server confirms (Practice_State); a refused join (re-entry
		-- cooldown) leaves it open to try again.
		PracticeRemote:FireServer(not State.inPractice())
	end)
	State.changed.Event:Connect(function(kind: string)
		if kind == "practice" and State.menuOpen and openKey == nil then
			setOpen(false)
		end
	end)

	-- M toggles menu mode (the mouse is freed to click the rail and panels); M again closes it.
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or input.KeyCode ~= Enum.KeyCode.M then
			return
		end
		if State.inMatch() then
			return
		end
		setOpen(not State.menuOpen)
	end)
	-- Gamepad: Y opens and closes the menu; B closes the open panel, then the menu (and passes
	-- through to the game's own B, the slide, while the menu is closed).
	local function cardOpen(): boolean -- the how-to card handles its own buttons (any closes it)
		return player.PlayerGui:FindFirstChild("BombRushHowToPlay") ~= nil
	end
	ContextActionService:BindActionAtPriority("BR_MenuPad", function(_, inputState)
		if inputState ~= Enum.UserInputState.Begin or State.inMatch() or cardOpen() then
			return Enum.ContextActionResult.Pass
		end
		setOpen(not State.menuOpen)
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, Config.Controls.MenuGamepad)
	ContextActionService:BindActionAtPriority("BR_MenuBack", function(_, inputState)
		if inputState ~= Enum.UserInputState.Begin or not State.menuOpen or cardOpen() then
			return Enum.ContextActionResult.Pass
		end
		if openKey ~= nil then
			closePanel()
		else
			setOpen(false)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonB)

	-- Visibility: outside matches only; the PRACTICE button reads JOIN or LEAVE.
	local lastPractice: boolean? = nil
	RunService.RenderStepped:Connect(function()
		local show = not State.inMatch()
		rail.Visible = show
		if not show and (State.menuOpen or panel.Visible) then
			setOpen(false)
		end
		local practicing = State.inPractice()
		if practicing ~= lastPractice then
			lastPractice = practicing
			buttons.practice.Text = if practicing then "LEAVE PRACTICE" else "PRACTICE"
		end
		-- Menu mode: the rail glows so it's clear the mouse is for the menu now.
		local glow = State.menuOpen
		for _, b in buttons do
			b.BackgroundTransparency = if glow then 0.02 else 0.18
		end
	end)
end

return MenuUi
