--!strict
-- One menu controller owns the lobby rail, top bar and panels. Cursor mode
-- also works in matches. Closing a panel always returns control to gameplay.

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
local ChatClear = require(script.Parent.ChatClear)
local TopBar = require(script.Parent.TopBar)
local RewardUi = require(script.Parent.RewardUi)
local UiVisibility = require(script.Parent.UiVisibility)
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
local PANEL_W, PANEL_H = 504, 296
local TITLE_ICONS = {
	SETTINGS = "settings", STATS = "stats", LOCKER = "locker", QUESTS = "quest",
	CODES = "codes", ["DAILY REWARDS"] = "calendar", ["PLAYTIME REWARDS"] = "playtime",
}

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
	gui.DisplayOrder = 60
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local playerGui = player:WaitForChild("PlayerGui")
	gui.Parent = playerGui
	local visibility = UiVisibility.start(playerGui)
	local activate: (string) -> ()
	local bar = TopBar.mount(gui, function(key)
		activate(key)
	end)
	local rewards = RewardUi.start(bar.badge)

	---------------------------------------------------------------------------
	-- Rail
	local rail = Instance.new("Frame")
	rail.Name = "Rail"
	rail.Size = UDim2.fromOffset(RAIL_W, 3 * BUTTON_H + 2 * GAP + 28)
	rail.BackgroundTransparency = 1
	rail.Parent = gui

	local hint = text(rail, "", UDim2.fromOffset(RAIL_W, 22), UDim2.fromOffset(0, 0), Enum.Font.GothamBlack, Palette.CoreGold, 16)
	hint.TextXAlignment = Enum.TextXAlignment.Left
	local function showHint()
		hint.Text = ("[%s] MENU"):format(Controls.label("Menu"))
		hint.Visible = not Controls.touch()
	end
	showHint()
	Controls.onChanged(showHint)

	local badge = ProgressUi.badge(rail, UDim2.fromOffset(0, -86))
	local badgeScale = Instance.new("UIScale")
	badgeScale.Parent = badge

	local entries = {
		{ key = "locker", label = "LOCKER", color = Palette.Green, icon = "locker" },
		{ key = "practice", label = "PRACTICE", color = Palette.Violet, icon = "practice" },
		{ key = "afk", label = "AFK: OFF", color = CoreKit.RED, icon = "afk" },
	}
	local buttons: { [string]: TextButton } = {}
	for i, e in entries do
		local b = button(rail, e.label, UDim2.fromOffset(RAIL_W, BUTTON_H), UDim2.fromOffset(0, 28 + (i - 1) * (BUTTON_H + GAP)), e.color, e.key == "afk")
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
	panel.AnchorPoint = Vector2.new(1, 0)
	panel.Active = true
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

	-- When chat leaves too little height for the vertical rail, fold it into
	-- two rows below chat. Keep the badge and menu hint alongside one another.
	local compact: boolean? = nil
	local function fitRail(s: Vector2, chatBottom: number): number
		local fold = chatBottom > 0 and s.Y - chatBottom < 294
		if compact ~= fold then
			compact = fold
			for i, entry in entries do
				local b = buttons[entry.key]
				local col = if fold then (i - 1) % 2 else 0
				local row = if fold then (i - 1) // 2 else i - 1
				b.Size = UDim2.fromOffset(if fold then (if i == 3 then 276 else 132) else RAIL_W, BUTTON_H)
				b.Position = UDim2.fromOffset(col * 144, (if fold then 0 else 28) + row * (BUTTON_H + GAP))
				b.TextSize = if fold then 13 else 16
				b.NextSelectionRight = if fold and i == 1 then buttons.practice else bar.buttons[1]
			end
			hint.Position = if fold then UDim2.fromOffset(159, -39) else UDim2.new()
		end
		local y = if fold then s.Y - 117 else math.min(s.Y - 202, math.max(chatBottom + 94, (s.Y - 106) / 2))
		rail.Position = UDim2.fromOffset(14, math.floor(y))
		badgeScale.Scale = if fold then 0.74 else math.clamp((y - 8) / 82, 0.5, 1)
		badge.Position = UDim2.fromOffset(0, -math.floor(badgeScale.Scale * 82))
		buttons.practice.Text = if not State.inPractice() then "PRACTICE" elseif fold then "LEAVE" else "LEAVE PRACTICE"
		return if fold then 276 else RAIL_W
	end

	-- Right-align the window inside the remaining chat-safe area.
	local function fit()
		local s = gui.AbsoluteSize
		if s.X <= 0 or s.Y <= 0 then
			return
		end
		local showRail = not State.uiHidden and not State.inMatch()
		local chat = if panel.Visible or showRail then ChatClear.corner(playerGui) else nil
		local width = if showRail then fitRail(s, if chat then chat.Y else 0) else 0
		if panel.Visible then
			local left = math.max(width + 26, if chat then chat.X + 10 else 0)
			-- If a narrow safe area cannot fit both, give the open panel the rail's space.
			if s.X - left - 14 < PANEL_W * (44 / 48) then
				showRail = false
				left = if chat then chat.X + 10 else 10
			end
			local h = panel.Size.Y.Offset
			local k = math.min(1.15, (s.Y - 16) / h, math.max(0.1, (s.X - left - 14) / PANEL_W))
			panelScale.Scale = k
			panel.Position = UDim2.new(1, -14, 0, math.min(12, math.floor((s.Y - h * k - 5) / 2)))
		end
		rail.Visible = showRail
	end

	-- Gamepad: menus are driven by UI selection (the stick moves between buttons, A presses).
	local function selectIn(container: Instance)
		if not Controls.gamepad() or not container.Parent then
			return
		end
		local first: GuiObject? = nil
		for _, d in container:GetDescendants() do
			if d:IsA("TextButton") and d.Visible and d.Interactable and d.Selectable then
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

	local function clear()
		local focused = UserInputService:GetFocusedTextBox()
		if focused and focused:IsDescendantOf(gui) then
			focused:ReleaseFocus(false)
		end
		if selectionIn(gui) or selectionIn(bar.gui) then
			GuiService.SelectedObject = nil
		end
		rewards(nil, nil)
		openKey = nil
		panel.Visible = false
		if body then
			body:Destroy()
			body = nil
		end
	end

	local function closePanel()
		clear()
		State.menuOpen = false
		visibility(false, false)
		bar.show(nil, false)
	end

	local function newBody(title: string, height: number?): Frame
		panel.Size = UDim2.fromOffset(PANEL_W, height or PANEL_H)
		local b = Instance.new("Frame")
		b.BackgroundTransparency = 1
		b.Size = UDim2.fromScale(1, 1)
		b.Parent = panel
		body = b
		local t = text(b, title, UDim2.new(1, -140, 0, 30), UDim2.fromOffset(20, 18), Enum.Font.GothamBlack, Palette.WarmWhite, 26)
		t.FontFace = CoreKit.HEAVY
		t.TextXAlignment = Enum.TextXAlignment.Left
		local icon = TITLE_ICONS[title]
		if icon then
			Icons.image(b, icon, 38, UDim2.fromOffset(18, 14))
			t.Position = UDim2.fromOffset(64, 18)
		end
		local close = button(b, "X", UDim2.fromOffset(48, 48), UDim2.new(1, -61, 0, 9), Palette.WarmWhite)
		close.Activated:Connect(closePanel)
		panel.Visible = true
		fit()
		task.defer(selectIn, b) -- once the rows are built
		return b
	end

	-- A labelled row with a value and one or two buttons.
	local function settingRow(parent: Frame, y: number, name: string, value: () -> string, actions: { { label: string, run: () -> () } })
		local l = text(parent, name, UDim2.fromOffset(170, 30), UDim2.fromOffset(24, y), Enum.Font.GothamBold, nil, 17)
		l.TextXAlignment = Enum.TextXAlignment.Left
		local v = text(parent, value(), UDim2.fromOffset(80, 30), UDim2.fromOffset(190, y), Enum.Font.GothamBlack, Palette.CoreGold, 18)
		for i, a in actions do
			local b = button(parent, a.label, UDim2.fromOffset(68, 48), UDim2.fromOffset(PANEL_W - 24 - i * 78 + 10, y - 9), Palette.Blue)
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
		local b = newBody("SETTINGS")
		local st = State.settings
		local note = text(b, "Mouse sensitivity is in the Roblox menu.", UDim2.fromOffset(193, 40), UDim2.fromOffset(232, 13), Enum.Font.GothamBold, CoreKit.DIM, 12)
		note.TextWrapped = true
		note.Visible = UserInputService.MouseEnabled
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
		settingRow(b, 136, "Camera shake", function()
			return onOff(st.shake)
		end, { { label = "SWAP", run = function()
			st.shake = not st.shake
		end } })
		settingRow(b, 192, "Control hints", function()
			return onOff(st.hints)
		end, { { label = "SWAP", run = function()
			st.hints = not st.hints
		end } })
		settingRow(b, 248, "View", function()
			return if st.firstPerson then "1ST" else "3RD"
		end, { { label = "SWAP", run = function()
			st.firstPerson = not st.firstPerson
		end } })
	end

	local function openStats()
		local b = newBody("STATS")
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
	local ABILITIES = Config.Progress.AbilityOrder
	local SKINS = { "classic", "ember", "frost", "thunder" }
	local lockerTab = "abilities"
	local function openLocker(questsOnly: boolean)
		local b = newBody(if questsOnly then "QUESTS" else "LOCKER")
		local top = if questsOnly then 68 else 122
		local content = Instance.new("ScrollingFrame")
		content.BackgroundTransparency = 1
		content.BorderSizePixel = 0
		content.ScrollBarThickness = 5
		content.ScrollBarImageColor3 = CoreKit.DIM
		content.ScrollingDirection = Enum.ScrollingDirection.Y
		content.Size = UDim2.new(1, 0, 1, -top - 6)
		content.Position = UDim2.fromOffset(0, top)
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
			local n = text(f, name, UDim2.new(1, -150 - x + 12, 0, 24), UDim2.fromOffset(x, 3), Enum.Font.GothamBlack, nameColor, if icon == "quest" then 15 else 17)
			n.TextTruncate = Enum.TextTruncate.AtEnd
			n.TextXAlignment = Enum.TextXAlignment.Left
			local d = text(f, blurb, UDim2.new(1, -150 - x + 12, 0, 18), UDim2.fromOffset(x, 26), Enum.Font.GothamBold, nil, 12)
			d.TextXAlignment = Enum.TextXAlignment.Left
			d.TextTransparency = 0.25
			d.TextTruncate = Enum.TextTruncate.AtEnd
			return f
		end
		local function action(f: Frame, label: string, color: Color3, run: (() -> ())?)
			local btn = button(f, label, UDim2.fromOffset(124, 48), UDim2.new(1, -130, 0, 0), color)
			btn.TextSize = 15
			btn.Selectable = run ~= nil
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
				local y = (i - 1) * 59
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
					local tryBtn = button(f, "TRY", UDim2.fromOffset(56, 48), UDim2.new(1, -195, 0, 0), Palette.Green)
					tryBtn.TextSize = 15
					tryBtn.Activated:Connect(function()
						ProgressRemote:FireServer("equip", id)
					end)
				end
				if current then
					action(f, if owned then "EQUIPPED" else "ON TRIAL", Palette.Green, nil)
					if not owned and kind == "ability" and st.canPick then
						-- still offer the free pick below the row text
						local pickBtn = button(f, "KEEP FREE", UDim2.fromOffset(90, 48), UDim2.new(1, -229, 0, 0), Palette.Orange)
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
					btn.Selectable = true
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
				local n = text(content, "Level " .. st.pickLevel .. " reward: pick one ability free!", UDim2.new(1, -32, 0, 18), UDim2.fromOffset(16, 4 * 59), Enum.Font.GothamBold, Palette.Orange, 13)
				n.TextXAlignment = Enum.TextXAlignment.Left
			end
		end
		local function questRows()
			bar.readQuests()
			local st = ProgressUi.state
			if not st or not st.loaded then
				text(content, "Loading today's quests...", UDim2.new(1, 0, 0, 60), UDim2.new(), Enum.Font.GothamBold, nil, 16)
				return
			end
			for i, q in st.quests do
				local f = row((i - 1) * 54, q.label, (if q.done then "Paid" else ("%d / %d"):format(q.progress, q.target)) .. ("    +%d XP"):format(q.xp), if q.done then Palette.Green else nil, "quest")
				action(f, ("+%d coins"):format(q.coins), if q.done then Palette.Green else Palette.CoreGold, nil)
			end
			local y = #st.quests * 54
			local fw = text(content, if st.firstWinUsed then "First win of the day: claimed. Back tomorrow!" else "First win of the day: DOUBLE coins and XP!", UDim2.new(1, -170, 0, 36), UDim2.fromOffset(18, y), Enum.Font.GothamBold, if st.firstWinUsed then nil else Palette.Orange, 13)
			fw.TextXAlignment = Enum.TextXAlignment.Left
			fw.TextWrapped = true
			if not st.rerolled then
				local rb = button(content, "NEW QUESTS", UDim2.fromOffset(124, 48), UDim2.new(1, -146, 0, y + 2), Palette.Blue)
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
			local quests = questsOnly or lockerTab == "quests"
			content.CanvasSize = UDim2.fromOffset(0, if quests then 221 else 258)
			if quests then
				questRows()
			elseif lockerTab == "abilities" then
				itemRows(ABILITIES, "ability")
			elseif lockerTab == "skins" then
				itemRows(SKINS, "skin")
			end
		end
		local options = if questsOnly then {} else { { "abilities", "ABILITIES" }, { "skins", "SKINS" }, { "quests", "QUESTS" } }
		for i, t in options do
			local tb = button(b, t[2], UDim2.fromOffset(150, 48), UDim2.fromOffset(16 + (i - 1) * 161, 64), Palette.Green)
			tb.TextSize = 15
			tabs[t[1]] = tb
			tb.Activated:Connect(function()
				lockerTab = t[1]
				content.CanvasPosition = Vector2.zero
				fill()
			end)
		end
		fill()
		local lockerConn = ProgressUi.changed.Event:Connect(function()
			if b.Parent then
				local selected = selectionIn(content)
				fill()
				if selected then
					selectIn(b)
				end
			end
		end)
		b.Destroying:Once(function()
			lockerConn:Disconnect()
		end)
	end

	local function showUi()
		visibility(false, false)
		bar.show(nil, false)
	end

	activate = function(key)
		if key == "show_ui" then
			showUi()
			return
		end
		if key == "close" or openKey == key then
			closePanel()
			return
		end
		clear()
		if key == "hide_ui" then
			State.menuOpen = false
			visibility(true, false)
			bar.show(nil, true)
			return
		end
		openKey = key
		State.menuOpen = true
		visibility(false, true)
		bar.show(key, false)
		if key == "gift" then
			if Controls.gamepad() then
				GuiService.SelectedObject = bar.firstRow
			end
		elseif key == "settings" then
			openSettings()
		elseif key == "stats" then
			openStats()
		elseif key == "locker" or key == "quests" then
			openLocker(key == "quests")
		elseif key == "codes" then
			rewards("code", newBody("CODES", 240))
		elseif key == "calendar" then
			rewards(key, newBody("DAILY REWARDS", 280))
		elseif key == "playtime" then
			rewards(key, newBody("PLAYTIME REWARDS"))
		end
	end

	buttons.locker.Activated:Connect(function()
		activate("locker")
	end)
	buttons.afk.Activated:Connect(function()
		Net.event("Lobby_Afk"):FireServer(player:GetAttribute("BR_Afk") ~= true)
	end)
	buttons.practice.Activated:Connect(function()
		PracticeRemote:FireServer(not State.inPractice())
	end)

	local function focusMenu()
		if Controls.gamepad() then
			if body then
				selectIn(body)
			elseif openKey == "gift" then
				GuiService.SelectedObject = bar.firstRow
			else
				GuiService.SelectedObject = bar.buttons[1]
			end
		elseif selectionIn(gui) or selectionIn(bar.gui) then
			GuiService.SelectedObject = nil
		end
	end
	Controls.onChanged(function()
		if State.menuOpen then
			focusMenu()
		end
	end)
	local function toggle()
		if State.uiHidden then
			showUi()
		elseif State.menuOpen then
			closePanel()
		else
			State.menuOpen = true
			focusMenu()
		end
	end

	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.M and not UserInputService:GetFocusedTextBox() then
			toggle()
		end
	end)
	ContextActionService:BindActionAtPriority("BR_MenuPad", function(_, inputState)
		if inputState ~= Enum.UserInputState.Begin or UserInputService:GetFocusedTextBox() then
			return Enum.ContextActionResult.Pass
		end
		toggle()
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, Config.Controls.MenuGamepad)
	ContextActionService:BindActionAtPriority("BR_MenuBack", function(_, inputState)
		if inputState ~= Enum.UserInputState.Begin or not State.menuOpen then
			return Enum.ContextActionResult.Pass -- B is slide during play
		end
		closePanel()
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonB)

	-- Close once on entry, including late joins. Let the bar reopen during play.
	local inMatch, practicing = State.inMatch(), State.inPractice()
	State.changed.Event:Connect(function(kind: string)
		if kind == "match" then
			local now = State.inMatch()
			if now and not inMatch and State.menuOpen then
				closePanel()
			end
			inMatch = now
		elseif kind == "practice" and State.inPractice() ~= practicing then
			practicing = State.inPractice()
			if State.menuOpen then
				closePanel()
			end
		end
	end)
	buttons.locker.NextSelectionUp = bar.buttons[1]
	local function layout()
		local away = player:GetAttribute("BR_Afk") == true
		buttons.afk.Text = if away then "AFK: ON" else "AFK: OFF"
		buttons.afk.BackgroundColor3 = if away then CoreKit.GREEN else CoreKit.RED
		buttons.afk.TextColor3 = if away then CoreKit.NAVY else CoreKit.WHITE
		for key, b in buttons do
			b.BackgroundTransparency = if key == "afk" then 0 elseif State.menuOpen then 0.02 else 0.18
		end
		fit()
		local down = if bar.drop.Visible then bar.firstRow elseif rail.Visible and not panel.Visible then buttons.locker else nil
		for i, b in bar.buttons do
			b.NextSelectionDown = if i == 2 and bar.popup.Visible and State.menuOpen then bar.noticeButton else down
		end
	end
	layout()
	RunService.RenderStepped:Connect(layout)
end

return MenuUi
