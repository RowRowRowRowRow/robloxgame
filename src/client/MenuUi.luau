--!strict
-- One menu controller owns the lobby rail, top bar and panels. Cursor mode
-- also works in matches. Closing a panel always returns control to gameplay.

local MarketplaceService = game:GetService("MarketplaceService")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local ProgressRules = require(Shared.Rules.ProgressRules)
local Net = require(Shared.Net)
local State = require(script.Parent.State)
local ChatClear = require(script.Parent.ChatClear)
local TopBar = require(script.Parent.TopBar)
local RewardUi = require(script.Parent.RewardUi)
local LockerUi = require(script.Parent.LockerUi)
local CaseUi = require(script.Parent.CaseUi)
local UiVisibility = require(script.Parent.UiVisibility)
local SettingsUi = require(script.Parent.SettingsUi)
local Controls = require(script.Parent.Controls)
local ProgressUi = require(script.Parent.ProgressUi)
local Icons = require(script.Parent.Icons)
local CoreKit = require(script.Parent.CoreKit)
local PassArt = require(script.Parent.PassArt)
local Screen = require(script.Parent.Screen)
local AbilityShop = require(script.Parent.AbilityShop)
local AbilityDetail = require(script.Parent.AbilityDetail)
local AdminUi = require(script.Parent.AdminUi)

local Palette = Config.Palette
local player = Players.LocalPlayer
local PracticeRemote = Net.event("Lobby_Practice")
local ProgressRemote = Net.event("Progress_Request")

local MenuUi = {}

local RAIL_W = 292
local STRIP_W = 330 -- the practice room's row on touch screens
local LOBBY_TOP = 0.46 -- the lobby block starts this far down the screen: below the leaderboard and its podiums
local PANEL_W, PANEL_H = 504, 296
local ADMIN_W, ADMIN_H = 98, if UserInputService.TouchEnabled then 40 else 30 -- the small button by the rail, admins only
local TITLE_ICONS = {
	["COIN SHOP"] = "coin", ADMIN = "admin",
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
		ColorSequenceKeypoint.new(0, Palette.PlateLight),
		ColorSequenceKeypoint.new(0.44, Palette.PlateLight),
		ColorSequenceKeypoint.new(0.441, Palette.PlateShade),
		ColorSequenceKeypoint.new(1, Palette.PlateShade),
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

-- A Core Plate button with ink chosen for the face colour.
local function button(parent: Instance, label: string, size: UDim2, pos: UDim2, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = pos
	b.BackgroundColor3 = color
	b.BackgroundTransparency = 0
	b.AutoButtonColor = true
	b.FontFace = CoreKit.HEAVY
	local lum = 0.3 * color.R + 0.59 * color.G + 0.11 * color.B
	b.TextColor3 = if lum > 0.45 then CoreKit.NAVY else Palette.WarmWhite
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
	-- Daily Rewards opens by itself once per join, if there was a day to claim on joining: as soon as the
	-- player is in the lobby with no other panel up. Not while a match runs: they're about to join it, which would
	-- shut the panel, so it waits until they're back. nil until the first snapshot says.
	local offerDaily: boolean? = nil
	local started = false
	local rewards = RewardUi.start(bar.badge, function(ready)
		if offerDaily == nil then
			offerDaily = ready
		end
		if offerDaily and not ready then
			offerDaily = false
		end
		local joining = State.match ~= nil and State.match.state ~= "Idle" and player:GetAttribute("BR_Afk") ~= true
		local learning = ProgressUi.state and ProgressUi.state.newcomer -- the tutorial first
		if started and offerDaily and not State.menuOpen and not joining and not learning and not State.inPractice() then
			activate("calendar")
		end
	end)

	---------------------------------------------------------------------------
	-- Rail. Keep full-size hit areas. A very shallow chat-safe strip can scroll.
	local rail = Instance.new("ScrollingFrame")
	rail.Name = "Rail"
	rail.BackgroundTransparency = 1
	rail.BorderSizePixel = 0
	rail.ClipsDescendants = true
	rail.ScrollBarThickness = 3
	rail.ScrollBarImageColor3 = CoreKit.DIM
	rail.ScrollingDirection = Enum.ScrollingDirection.Y
	rail.Selectable = false
	rail.Parent = gui
	local railScale = Instance.new("UIScale") -- bigger on a TV
	railScale.Parent = rail
	local pads = CoreKit.box(rail, "Pads")
	pads.Position = UDim2.fromOffset(5, 5)
	local railHidden = false
	local badge = ProgressUi.badge(pads)
	local buttons: { [string]: TextButton } = { coins = badge.plus }
	local icons: { [string]: ImageLabel } = {}
	local captions: { [string]: TextLabel } = {}
	for key, icon in { abilities = "dash", locker = "locker", quests = "quest", practice = "practice", afk = "afk" } do
		local b = button(pads, "", UDim2.new(), UDim2.new(), CoreKit.GUN_HI)
		b.Name = key
		buttons[key] = b
		icons[key] = Icons.image(b, icon, 1)
		local label = CoreKit.text(b, "Label", CoreKit.HEAVY, 16, CoreKit.WHITE, 1.5)
		label.Text = string.upper(key)
		label.TextScaled = true
		label.TextWrapped = false
		captions[key] = label
	end
	local function abilityIcon()
		icons.abilities.Image = Icons.ids[ProgressUi.active()] or Icons.ids.dash
	end
	ProgressUi.changed.Event:Connect(abilityIcon)
	abilityIcon()

	-- Admins only: hidden until the server has sent this player the admin panel's state (AdminUi).
	local admin = button(gui, "", UDim2.fromOffset(ADMIN_W, ADMIN_H), UDim2.new(), CoreKit.GUN_HI)
	admin.Name = "Admin"
	admin.Visible = false
	Icons.image(admin, "admin", 22, UDim2.new(0, 7, 0.5, -11))
	local adminLabel = CoreKit.text(admin, "Label", CoreKit.HEAVY, 14, CoreKit.WHITE, 1.5)
	adminLabel.Position, adminLabel.Size = UDim2.fromOffset(32, 0), UDim2.new(1, -38, 1, 0)
	adminLabel.Text = "ADMIN"
	local adminScale = Instance.new("UIScale")
	adminScale.Parent = admin
	admin.NextSelectionDown = bar.buttons[1]

	local function pad(key: string, x: number, y: number, w: number, h: number, icon: number, font: number, stack: boolean)
		CoreKit.at(buttons[key], x, y, w, h)
		if stack then
			CoreKit.at(icons[key], (w - icon) / 2, (h - icon - font) / 2, icon, icon)
			CoreKit.at(captions[key], 3, (h + icon - font) / 2, w - 6, font)
		else
			CoreKit.at(icons[key], 5, (h - icon) / 2, icon, icon)
			CoreKit.at(captions[key], 7 + icon, (h - font) / 2, w - icon - 14, font)
		end
	end
	local function links(b: TextButton, up: GuiObject, down: GuiObject, left: GuiObject, right: GuiObject)
		b.NextSelectionUp, b.NextSelectionDown = up, down
		b.NextSelectionLeft, b.NextSelectionRight = left, right
	end
	local function arrange(w: number, fold: boolean, short: boolean, strip: boolean)
		local top, plus = bar.buttons[1], buttons.coins
		local ability, locker, quests, practice, afk = buttons.abilities, buttons.locker, buttons.quests, buttons.practice, buttons.afk
		badge.show(not strip)
		quests.Visible, afk.Visible = not strip, not strip
		if strip then
			-- Practice on a touch screen: only what helps there, in one row clear of the thumbstick.
			pad("practice", 0, 0, 120, 44, 22, 14, true)
			pad("abilities", 130, 0, 100, 44, 28, 12, true)
			pad("locker", 240, 0, 90, 44, 28, 12, true)
			links(practice, top, top, top, ability)
			links(ability, top, top, practice, locker)
			links(locker, top, top, ability, top)
			return
		end
		badge.layout(fold, if short then RAIL_W else w)
		links(plus, top, ability, locker, if short then ability else top)
		if short then
			-- Two rows: the lobby on phones and tablets, or very little space under chat.
			pad("abilities", 302, 0, w - 302, 100, 70, 17, true)
			pad("locker", 0, 56, 65, 44, 31, 12, true)
			pad("quests", 75, 56, 65, 44, 26, 13, true)
			pad("practice", 150, 56, 67, 44, 22, 14, true)
			pad("afk", 227, 56, 65, 44, 22, 14, true)
			links(ability, top, afk, plus, top)
			links(locker, plus, top, top, quests)
			links(quests, plus, top, locker, practice)
			links(practice, plus, top, quests, afk)
			links(afk, plus, top, practice, ability)
		elseif fold then
			local col = math.floor((w - 30) / 3)
			pad("abilities", 2 * col + 20, 56, w - 2 * col - 20, 100, 70, 17, true)
			pad("locker", 0, 56, col, 44, 31, 12, true)
			pad("quests", col + 10, 56, col, 44, 26, 13, true)
			pad("practice", 0, 112, col, 44, 22, 14, true)
			pad("afk", col + 10, 112, col, 44, 22, 14, true)
			links(ability, plus, afk, quests, top)
			links(locker, plus, practice, top, quests)
			links(quests, plus, afk, locker, ability)
			links(practice, locker, top, top, afk)
			links(afk, quests, top, practice, ability)
		else
			pad("abilities", 142, 120, 150, 132, 98, 23, true)
			pad("locker", 0, 120, 132, 76, 54, 17, true)
			pad("quests", 0, 208, 132, 44, 37, 18, false)
			pad("practice", 0, 264, 141, 44, 32, 17, false)
			pad("afk", 151, 264, 141, 44, 32, 17, false)
			links(ability, plus, afk, locker, top)
			links(locker, plus, quests, top, ability)
			links(quests, locker, practice, top, ability)
			links(practice, quests, top, top, afk)
			links(afk, ability, top, practice, top)
		end
	end

	---------------------------------------------------------------------------
	-- Panel (one at a time, rebuilt per open)
	local window = Instance.new("ScrollingFrame")
	window.Name = "Window"
	window.BackgroundTransparency = 1
	window.BorderSizePixel = 0
	window.ClipsDescendants = true
	window.ScrollBarThickness = 4
	window.ScrollBarImageColor3 = CoreKit.DIM
	window.Visible = false
	window.Selectable = false
	CoreKit.keepSelection(window, true) -- up leads back to the top bar
	window.Parent = gui
	bar.drop.Parent = window
	bar.drop.AnchorPoint = Vector2.zero
	bar.drop.Position = UDim2.fromOffset(6, 6)
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.Position = UDim2.fromOffset(6, 6)
	panel.Active = true
	panel.Size = UDim2.fromOffset(PANEL_W, PANEL_H)
	panel.BackgroundColor3 = Palette.Gunmetal
	panel.BackgroundTransparency = 0
	panel.Visible = false
	panel.Parent = window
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
	local dropScale = Instance.new("UIScale")
	dropScale.Parent = bar.drop
	local body: Frame? = nil
	local openKey: string? = nil
	local panelW, panelH = PANEL_W, PANEL_H
	local panelClose: TextButton? = nil
	local flexible, narrow = false, false
	local reflow: (() -> ())? = nil
	local subpage: AbilityDetail.Page? = nil -- a page over the panel's own content: B goes back from it first
	local lastWidth, lastHeight, lastPractice, lastStrip = 0, 0, false, false
	-- A block at the middle left. In the lobby it stays off the leaderboard: with a mouse or gamepad it starts below
	-- the podiums, and on touch it is a row along the bottom. In practice on touch the thumbstick is down there and the
	-- block would cover it: a slim row at the top left instead.
	local function fitRail(screen: Vector2, below: number)
		-- Laid out at desk size in a screen that much smaller, then drawn bigger (`tv` is 1 except on a TV).
		local tv = Screen.scale()
		local s, bottom = screen / tv, below / tv
		railScale.Scale = tv
		local extra = if AdminUi.state then ADMIN_H + 12 else 0 -- room for the admin button under the rail
		local available = math.max(0, s.Y - bottom - 14 - extra)
		local touch = UserInputService.TouchEnabled
		local leaving = State.inPractice()
		local strip = leaving and Controls.touch()
		local dock = touch and not leaving and s.X >= 640 and available >= 116
		local fold = available < 324 or s.X < 700 or s.Y < 460 or (touch and s.Y < 600)
		local short = dock or (available < 172 and s.X >= 430)
		local w = if strip then STRIP_W elseif short then 404 else math.min(RAIL_W, s.X - 28)
		local h = if strip then 44 elseif short then 100 elseif fold then 156 else 308
		if w ~= lastWidth or h ~= lastHeight or leaving ~= lastPractice or strip ~= lastStrip then
			fold = fold or strip
			arrange(w, fold or short, short, strip)
			lastPractice, lastStrip = leaving, strip
			captions.practice.Text = if leaving then "LEAVE PRACTICE" else "PRACTICE"
			icons.practice.Visible = not leaving or not fold
			captions.practice.TextWrapped = leaving
			if leaving then
				local x = if fold then 3 else 38
				CoreKit.at(captions.practice, x, 5, buttons.practice.Size.X.Offset - x - 4, 34)
			end
			pads.Size = UDim2.fromOffset(w, h)
			rail.CanvasSize = UDim2.fromOffset(0, h + 16)
			rail.CanvasPosition = Vector2.zero
			lastWidth, lastHeight = w, h
		end
		local visible = math.min(available, h + 16)
		if strip then
			CoreKit.at(rail, 3, bottom, w + 10, visible)
			return
		end
		if dock then -- between Roblox's thumbstick and its jump button (bigger on tablets)
			local jump = if math.min(s.X, s.Y) <= 500 then 105 else 180
			local x = math.max((s.X - w - 10) / 2, math.min(220, s.X - jump - w - 10))
			CoreKit.at(rail, math.floor(x), s.Y - visible, w + 10, visible)
			return
		end
		local top = (s.Y - visible) / 2
		if not touch and not leaving then
			local above = (gui.AbsolutePosition.Y + GuiService.TopbarInset.Max.Y) / tv -- the top bar's strip over this gui
			top = math.max(top, (s.Y + above) * LOBBY_TOP - above)
		end
		local y = math.clamp(math.floor(top), bottom + 6, math.max(bottom + 6, s.Y - visible - 8 - extra))
		CoreKit.at(rail, 9 + Screen.edge(gui), math.floor(y * tv), w + 10, visible)
	end

	-- The admin button: under the rail, or over it where the rail sits along the bottom. In a match, where there
	-- is no rail, it shows at the left edge while the mouse is free. `left`: where an open panel starts.
	local function fitAdmin(s: Vector2, left: number)
		local shown = AdminUi.state ~= nil and not railHidden
		if shown then
			local tv = Screen.scale()
			adminScale.Scale = tv
			local x, y = 14 + Screen.edge(gui), s.Y * 0.5
			if rail.Visible then
				x = rail.Position.X.Offset + 5 * tv
				y = rail.Position.Y.Offset + rail.Size.Y.Offset * tv
				if y + (ADMIN_H + 8) * tv > s.Y then
					y = rail.Position.Y.Offset - (ADMIN_H + 8) * tv
				end
			else
				shown = State.menuOpen and State.inMatch()
			end
			admin.Position = UDim2.fromOffset(x, y)
			shown = shown and x + ADMIN_W * tv + 12 <= left
		end
		admin.Visible = shown
	end

	-- Pick the roomier rectangle beside or below chat, preferring the right edge.
	local function room(s: Vector2, chat: Vector2?, w: number, h: number): (number, number, number)
		local wide, tall = s.X - 28, s.Y - 26
		if not chat then
			return wide, tall, 0
		end
		local right, below = math.max(0, wide - chat.X), math.max(0, tall - chat.Y)
		if math.min(w, right) * math.min(h, tall) >= math.min(w, wide) * math.min(h, below) then
			return right, tall, 0
		end
		return wide, below, chat.Y
	end

	local function fit()
		local s = Screen.size(gui)
		if s.X < 44 or s.Y < 44 then
			return
		end
		local showRail = not railHidden and not State.inMatch() and not State.lesson
		local chat = ChatClear.corner(playerGui)
		if showRail then
			local bottom = if chat then chat.Y else 0
			if State.voteOpen and s.X < 850 then
				bottom = math.max(bottom, math.clamp(s.Y * 0.3 + 14, 140, 224))
			end
			fitRail(s, bottom)
			if ProgressUi.rewardsVisible() and (s.X < 600 or lastWidth > RAIL_W) then
				showRail = false
			end
		end
		local left = s.X
		window.Visible = panel.Visible or bar.drop.Visible
		if window.Visible then
			local drop = bar.drop.Visible
			local pw = if drop then bar.drop.Size.X.Offset else panelW
			local ph = if drop then bar.drop.Size.Y.Offset else panelH
			local tv, edge = Screen.scale(), Screen.edge(gui)
			local w, h, top = room(Vector2.new(s.X - 2 * edge, s.Y), chat, pw * tv, ph * tv)
			-- Rail panels reflow and scroll at full size. Fixed layouts shrink to fit
			-- (a cut-off close button is worse than a smaller one), then pan.
			local k = 1
			if drop then
				k = math.max(1, math.min(tv, w / pw, h / ph))
				dropScale.Scale = k
			else
				if flexible then
					pw = math.clamp(w, 280, pw)
					local least = if openKey == "locker" then Config.HammerSkins.Showcase.MinHeight
						elseif openKey == "abilities" then AbilityDetail.MIN_HEIGHT else 156
					ph = math.clamp(h, least, ph)
				end
				k = math.max(if not UserInputService.TouchEnabled then 0.1 elseif flexible then 1 else 0.75, math.min(1.15 * tv, w / pw, h / ph))
				panelScale.Scale = k
				panel.Size = UDim2.fromOffset(pw, ph)
				if narrow ~= (pw < 444) then
					narrow = pw < 444
					if reflow then
						reflow()
					end
				end
			end
			local cw, ch = math.ceil(pw * k), math.ceil(ph * k)
			local vw, vh = math.min(w, cw), math.min(h, ch)
			left = s.X - 14 - edge - vw
			CoreKit.at(window, left - 6, top + 4, vw + 12, vh + 16)
			window.CanvasSize = UDim2.fromOffset(cw + 12, ch + 16)
			window.ScrollingEnabled = cw > vw or ch > vh
		end
		rail.Visible = showRail and (left == s.X or rail.Position.X.Offset + rail.Size.X.Offset * railScale.Scale + 12 <= left)
		fitAdmin(s, left)
	end

	-- Gamepad: menus are driven by UI selection (the stick moves between buttons, A presses).
	local function selectIn(container: Instance)
		if not Controls.gamepad() or not container.Parent then
			return
		elseif subpage then
			subpage.focus()
			return
		end
		local skin = container:FindFirstChild("SelectedSkin", true)
		if skin and skin:IsA("TextButton") then
			GuiService.SelectedObject = skin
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
		if subpage then
			subpage.stop()
			subpage = nil
		end
		openKey = nil
		panelClose, reflow = nil, nil
		panel.Visible = false
		window.Visible = false
		window.CanvasPosition = Vector2.zero
		if body then
			body:Destroy()
			body = nil
		end
	end

	local function closePanel()
		clear()
		State.menuOpen = false
		visibility(false)
		bar.show(nil, railHidden)
		fit()
	end

	-- A panel narrower than the usual one also gets a smaller title row.
	local function newBody(title: string, height: number?, width: number?, adapt: boolean?): Frame
		flexible = adapt == true
		panelW, panelH = width or PANEL_W, height or PANEL_H
		local small = panelW < PANEL_W
		local b = Instance.new("Frame")
		b.BackgroundTransparency = 1
		b.Size = UDim2.fromScale(1, 1)
		b.Parent = panel
		body = b
		local t = text(b, title, UDim2.new(1, -140, 0, 30), UDim2.fromOffset(20, 18), Enum.Font.GothamBlack, Palette.WarmWhite, 26)
		t.FontFace = CoreKit.HEAVY
		t.TextXAlignment = Enum.TextXAlignment.Left
		local icon = if title == "ABILITIES" then ProgressUi.active() else TITLE_ICONS[title]
		if icon then
			Icons.image(b, icon, if small then 28 else 38, if small then UDim2.fromOffset(14, 12) else UDim2.fromOffset(18, 14))
			t.Position = if small then UDim2.fromOffset(48, 11) else UDim2.fromOffset(64, 18)
		end
		if small then
			t.TextSize = 19
		end
		if flexible then
			t.Size = UDim2.new(1, -136, 0, 28)
			t.TextScaled = true
			t.TextWrapped = false
		end
		local closeSize = if not small then 48 elseif UserInputService.TouchEnabled then 44 else 30
		local close = button(b, "X", UDim2.fromOffset(closeSize, closeSize), UDim2.new(1, -closeSize - 13, 0, if small then 8 else 9), Palette.WarmWhite)
		close.TextSize = if small then 15 else 18
		close.NextSelectionUp = bar.buttons[1]
		panelClose = close
		close.Activated:Connect(closePanel)
		panel.Visible = true
		fit()
		task.defer(selectIn, b) -- once the rows are built
		return b
	end

	-- Lifetime stats: level, XP and Relays from the progress profile, the rest from the server's lifetime
	-- totals (PlayerStats mirrors them as BR_Life_<field> attributes). Two columns of six.
	local function openStats()
		local b = newBody("STATS", 320, 440)
		local st = ProgressUi.state
		local loaded = st ~= nil and st.loaded
		local function life(field: string): number
			local v = player:GetAttribute("BR_Life_" .. field)
			return if type(v) == "number" then v else 0
		end
		local hammers = 0
		if loaded then
			for id, has in st.owned do
				local item = Config.Progress.Items[id]
				if has and item and item.kind == "skin" then
					hammers += 1
				end
			end
		end
		local rows = {
			{ "LEVEL", if loaded then st.level else 0 },
			{ "TOTAL XP", if loaded then st.xp else 0 },
			{ "MATCHES", life("matches") },
			{ "WINS", life("wins") },
			{ "GOALS", life("goals") },
			{ "RELAYS", if loaded then st.relays or 0 else 0 },
			{ "K.O.s", life("kos") },
			{ "STEALS", life("steals") },
			{ "ASSISTS", life("assists") },
			{ "SLAM K.O.s", life("slamKos") },
			{ "BLOCKS", life("blocks") },
			{ "HAMMERS", hammers },
		}
		for i, row in rows do
			local col, line = (i - 1) // 6, (i - 1) % 6
			local x, y = 22 + col * 206, 62 + line * 34
			local l = text(b, row[1], UDim2.fromOffset(110, 30), UDim2.fromOffset(x, y), Enum.Font.GothamBlack, nil, 15)
			l.TextXAlignment = Enum.TextXAlignment.Left
			local n = text(b, ProgressUi.format(row[2]), UDim2.fromOffset(86, 30), UDim2.fromOffset(x + 104, y), Enum.Font.FredokaOne, Palette.CoreGold, 22)
			n.TextXAlignment = Enum.TextXAlignment.Right
		end
		local note = text(b, "All time. A steal is a K.O. on the carrier; a block is a swing you parried.", UDim2.new(1, -24, 0, 18), UDim2.fromOffset(12, 62 + 6 * 34 + 6), Enum.Font.GothamBold, nil, 11)
		note.TextTransparency = 0.3
	end

	local function scrolling(b: Frame, top: number): ScrollingFrame
		local content = Instance.new("ScrollingFrame")
		content.BackgroundTransparency = 1
		content.BorderSizePixel = 0
		content.ClipsDescendants = true
		content.ScrollBarThickness = 5
		content.ScrollBarImageColor3 = CoreKit.DIM
		content.ScrollingDirection = Enum.ScrollingDirection.Y
		content.Size = UDim2.new(1, 0, 1, -top - 6)
		content.Position = UDim2.fromOffset(0, top)
		content.Parent = b
		content.Selectable = false
		content.Active = true
		return content
	end

	local function openQuests()
		local b = newBody("QUESTS", 332, nil, true)
		local content = scrolling(b, 66)
		local pitch = 60
		local function row(y: number, name: string, blurb: string, nameColor: Color3?, icon: string): Frame
			local f = CoreKit.box(content, "Row", CoreKit.NAVY)
			f.Size = UDim2.new(1, -32, 0, pitch - 10)
			f.Position = UDim2.fromOffset(16, y + 3)
			corner(f, 8)
			Icons.image(f, icon, 42, UDim2.fromOffset(6, 4))
			local reserve = if narrow then 10 else 138
			local n = text(f, name, UDim2.new(1, -54 - reserve, 0, 21), UDim2.fromOffset(54, 4), Enum.Font.GothamBlack, nameColor, 17)
			n.TextWrapped = false
			n.TextXAlignment = Enum.TextXAlignment.Left
			local d = text(f, blurb, UDim2.new(1, -54 - reserve, 0, 16), UDim2.fromOffset(54, 28), Enum.Font.GothamBold, nil, 12)
			d.TextXAlignment = Enum.TextXAlignment.Left
			d.TextTransparency = 0.25
			d.TextTruncate = Enum.TextTruncate.AtEnd
			return f
		end
		local function action(f: Frame, label: string, color: Color3, run: (() -> ())?)
			local btn = button(f, label, UDim2.fromOffset(124, 48), UDim2.new(1, -130, 0, if narrow then 52 else 1), color)
			btn.TextSize = 15
			btn.Selectable = run ~= nil
			btn.Interactable = run ~= nil
			btn.AutoButtonColor = run ~= nil
			if run then
				btn.Activated:Connect(run)
			else
				btn.BackgroundTransparency = 0.25
			end
			return btn
		end
		local function questRows()
			bar.readQuests()
			local st = ProgressUi.state
			if not st or not st.loaded then
				text(content, "Loading today's quests...", UDim2.new(1, 0, 0, 60), UDim2.new(), Enum.Font.GothamBold, nil, 16)
				return
			end
			for i, q in st.quests do
				local status = if q.claimed then "Claimed" elseif q.done then "Complete!" else ("%d / %d"):format(q.progress, q.target)
				local f = row((i - 1) * pitch, q.label, status .. ("    +%d XP"):format(q.xp), if q.done then Palette.Green else nil, "quest")
				if q.done and not q.claimed then
					action(f, ("CLAIM +%d"):format(q.coins), Palette.Orange, function()
						ProgressRemote:FireServer("claimquest", tostring(i))
					end)
				else
					action(f, ("+%d coins"):format(q.coins), if q.claimed then Palette.Green else Palette.CoreGold, nil)
				end
			end
			local y = #st.quests * pitch
			if not st.rerolled then
				local rb = button(content, "NEW QUESTS", UDim2.fromOffset(124, 48), UDim2.new(1, -146, 0, y + 2), Palette.Blue)
				rb.TextSize = 14
				rb.Activated:Connect(function()
					ProgressRemote:FireServer("reroll")
				end)
			end
			y += 60
			if st.offline or not st.saving then
				local note = text(content, "Progress isn't saving right now.", UDim2.new(1, -32, 0, 16), UDim2.fromOffset(18, y), Enum.Font.GothamBold, nil, 12)
				note.TextXAlignment = Enum.TextXAlignment.Left
				note.TextTransparency = 0.3
				y += 18
			end
			content.CanvasSize = UDim2.fromOffset(0, y)
		end
		local function fill()
			if not b.Parent then
				return
			end
			local selected = selectionIn(content)
			content:ClearAllChildren()
			pitch = if narrow then 114 else 60
			questRows()
			if selected then
				selectIn(b)
			end
		end
		reflow = fill
		fill()
		local conn = ProgressUi.changed.Event:Connect(fill)
		b.Destroying:Once(function()
			conn:Disconnect()
		end)
	end

	-- The grid of abilities, and the page a tile opens over it (AbilityDetail). The grid stays underneath,
	-- so going back finds it where you left it.
	local function openAbilities()
		local b = newBody("ABILITIES", AbilityDetail.HEIGHT, nil, true)
		local close = panelClose :: TextButton
		local list = scrolling(b, 66)
		local width, stale = 0, false
		local open: (string) -> ()
		local function tileButton(id: string): GuiObject?
			local tile = list:FindFirstChild(id)
			return tile and tile:FindFirstChild("Main") :: GuiObject?
		end
		local function fill()
			if not b.Parent then
				return
			elseif subpage then
				stale = true -- drawn again on the way back
				return
			end
			local selected = GuiService.SelectedObject
			local tile = if selected and selected:IsDescendantOf(list) then selected.Parent else nil
			stale, width = false, panel.Size.X.Offset
			list:ClearAllChildren()
			list.CanvasSize = UDim2.fromOffset(0, AbilityShop.skin().build(list, AbilityShop.cards(), {
				narrow = width < 444, width = width - 6, open = open,
			}))
			if tile then
				GuiService.SelectedObject = tileButton(tile.Name)
			end
		end
		local function showGrid(on: boolean)
			for _, child in b:GetChildren() do
				if child:IsA("GuiObject") and child ~= close then
					child.Visible = on
				end
			end
		end
		open = function(first)
			showGrid(false)
			subpage = AbilityDetail.mount(b, panel, close, first, function()
				local id = if subpage then subpage.stop() else first
				subpage = nil
				showGrid(true)
				if stale or width ~= panel.Size.X.Offset then
					fill()
				end
				local tile = list:FindFirstChild(id)
				if id ~= first and tile and tile:IsA("GuiObject") then -- stepped to another one: bring its tile into view
					local k = panel.AbsoluteSize.X / panel.Size.X.Offset
					local top = tile.Position.Y.Offset - 9
					local foot = top + tile.Size.Y.Offset + 18 - (panel.Size.Y.Offset - 72)
					list.CanvasPosition = Vector2.new(0, math.max(0, math.min(math.max(list.CanvasPosition.Y / k, foot), top)) * k)
				end
				if Controls.gamepad() then
					GuiService.SelectedObject = tileButton(id)
				end
			end, function()
				activate("coins")
			end)
		end
		fill()
		local conn = ProgressUi.changed.Event:Connect(fill)
		local sized = panel:GetPropertyChangedSignal("Size"):Connect(function()
			if width ~= panel.Size.X.Offset then
				fill()
			end
		end)
		b.Destroying:Once(function()
			conn:Disconnect()
			sized:Disconnect()
		end)
	end

	-- Each open gets fresh, player-specific prices. Prompts never grant a
	-- purchase or ownership. Both come back in the server's progress state.
	local function openCoins()
		local cfg = Config.Progress
		local b = newBody("COIN SHOP", 480, nil, true)
		local status = text(b, "", UDim2.new(1, -32, 0, 20), UDim2.fromOffset(16, 62), Enum.Font.GothamBold, nil, 14)
		status.TextWrapped = false
		local content = scrolling(b, 86)
		local function shopOpen(): boolean
			local s = ProgressUi.state
			return body == b and s ~= nil and s.loaded and s.saving and not s.offline
		end
		local refreshers: { () -> () } = {}

		-- owns (passes): true, false, or nil while still checking.
		local function priceButton(card: Frame, id: number, isPass: boolean, owns: (() -> boolean?)?): TextButton
			local function passOwned(): boolean?
				return if owns then owns() else nil
			end
			local listed = if isPass then id > 0 else ProgressRules.coinPack(cfg, id) ~= nil
			local infoType = if isPass then Enum.InfoType.GamePass else Enum.InfoType.Product
			local buy = button(card, "", UDim2.new(1, -20, 0, 46), UDim2.fromOffset(10, 60), CoreKit.STEEL)
			buy.Name = if isPass then "BuyPass" else "BuyPack"
			local label = CoreKit.text(buy, "Price", CoreKit.HEAVY, 16, CoreKit.WHITE)
			label.Size = UDim2.new(1, -8, 0, 20)
			label.TextScaled = true
			label.TextWrapped = false
			local offPrice = CoreKit.text(buy, "OffSalePrice", CoreKit.BOLD, 12, CoreKit.WHITE)
			offPrice.Position = UDim2.fromOffset(4, 25)
			offPrice.Size = UDim2.new(1, -8, 0, 14)
			offPrice.TextScaled = true
			offPrice.TextWrapped = false

			local requested, forSale = false, false
			local price: string? = nil
			local message = "LOADING..."
			local function canBuy(): boolean
				return listed and forSale and price ~= nil and shopOpen()
					and (not isPass or passOwned() == false)
			end
			local function paint()
				local owned = isPass and passOwned() == true
				local enabled = canBuy()
				buy.Selectable, buy.Interactable = enabled, enabled
				buy.Active, buy.AutoButtonColor = enabled, enabled
				buy.BackgroundColor3 = if not enabled then CoreKit.STEEL elseif isPass then CoreKit.GOLD else CoreKit.GREEN
				label.TextColor3 = if owned then CoreKit.GREEN elseif enabled then CoreKit.NAVY else CoreKit.WHITE
				label.Text = if owned then "OWNED" elseif not listed then "COMING SOON"
					elseif not shopOpen() then "CLOSED" elseif not forSale then message
					elseif isPass and passOwned() == nil then "CHECKING..." else price or message
				offPrice.Visible = label.Text == "OFF SALE" and price ~= nil
				offPrice.Text = price or ""
				label.Position = UDim2.fromOffset(4, if offPrice.Visible then 4 else 13)
				if not enabled and GuiService.SelectedObject == buy then
					GuiService.SelectedObject = panelClose
				end
			end
			local function fetch()
				for attempt = 1, cfg.ShopPriceTries do
					if not shopOpen() or (isPass and passOwned() == true) then
						requested = false
						return
					end
					local ok, info = pcall(function()
						return MarketplaceService:GetProductInfoAsync(id, infoType)
					end)
					if body ~= b then
						return
					end
					price = nil
					if ok and type(info) == "table" then
						local cost = info.PriceInRobux
						if type(cost) == "number" and cost > 0 and cost % 1 == 0 then
							price = ProgressUi.format(cost) .. " Robux"
						end
						if info.IsForSale == false then
							message = "OFF SALE"
							paint()
							return
						elseif info.IsForSale == true and price then
							forSale = true
							paint()
							return
						end
					end
					message = "PRICE UNAVAILABLE"
					paint()
					if attempt < cfg.ShopPriceTries then
						task.wait(cfg.ShopPriceRetry * attempt)
					end
				end
			end
			table.insert(refreshers, function()
				paint()
				if not requested and listed and shopOpen() and not (isPass and passOwned() == true) then
					requested = true
					task.spawn(fetch)
				end
			end)
			buy.Activated:Connect(function()
				if not canBuy() then
					return
				end
				local ok = pcall(function()
					if isPass then
						MarketplaceService:PromptGamePassPurchase(player, id)
					else
						MarketplaceService:PromptProductPurchase(player, id)
					end
				end)
				if not ok and body == b then
					forSale, message = false, "PROMPT FAILED"
					paint()
				end
			end)
			return buy
		end

		-- Full-width permanent pass above the repeatable, two-column packs.
		local pass = CoreKit.box(content, "CoinPass", CoreKit.GUN_HI)
		pass.Position = UDim2.fromOffset(16, 4)
		corner(pass, 10)
		stroke(pass, CoreKit.GOLD, 2)
		local passArt = CoreKit.box(pass, "Art")
		passArt.ZIndex = 3
		local stopArt = { PassArt.mount(passArt, pass, "coins") }
		local title = CoreKit.text(pass, "Title", CoreKit.HEAVY, 26, CoreKit.GOLD, 2)
		title.Text, title.TextScaled, title.TextWrapped = "2x COINS", true, false
		title.ZIndex = 4
		title.TextXAlignment = Enum.TextXAlignment.Left
		local term = CoreKit.text(pass, "Term", CoreKit.BOLD, 13, CoreKit.WHITE)
		term.Text, term.TextScaled, term.TextWrapped = "PERMANENT  ·  BUY ONCE", true, false
		term.ZIndex = 4
		term.TextXAlignment = Enum.TextXAlignment.Left
		local description = CoreKit.text(pass, "Benefit", CoreKit.BOLD, 16, CoreKit.WHITE)
		description.Text = "Doubles the coins you earn in matches."
		description.TextWrapped = true
		description.ZIndex = 4
		local limits = CoreKit.text(pass, "Scope", CoreKit.BOLD, 13, CoreKit.WHITE)
		limits.Text = "Bonuses, quests and XP stay the same."
		limits.TextTransparency = 0.18
		limits.TextWrapped = true
		limits.ZIndex = 4
		local passBuy = priceButton(pass, cfg.CoinPass.passId, true, function()
			local s = ProgressUi.state
			return if s then s.coinPass else nil
		end)

		-- Instant Spin, below the packs: case reels stop at once.
		local spin = CoreKit.box(content, "InstantPass", CoreKit.GUN_HI)
		corner(spin, 10)
		stroke(spin, CoreKit.GOLD, 2)
		local spinArt = CoreKit.box(spin, "Art")
		spinArt.ZIndex = 3
		table.insert(stopArt, PassArt.mount(spinArt, spin, "spin"))
		local spinTitle = CoreKit.text(spin, "Title", CoreKit.HEAVY, 26, CoreKit.GOLD, 2)
		spinTitle.Text, spinTitle.TextScaled, spinTitle.TextWrapped = "INSTANT SPIN", true, false
		spinTitle.ZIndex = 4
		spinTitle.TextXAlignment = Enum.TextXAlignment.Left
		local spinTerm = CoreKit.text(spin, "Term", CoreKit.BOLD, 13, CoreKit.WHITE)
		spinTerm.Text, spinTerm.TextScaled, spinTerm.TextWrapped = "PERMANENT  ·  BUY ONCE", true, false
		spinTerm.ZIndex = 4
		spinTerm.TextXAlignment = Enum.TextXAlignment.Left
		local spinText = CoreKit.text(spin, "Benefit", CoreKit.BOLD, 16, CoreKit.WHITE)
		spinText.Text = "Hammer cases open instantly: no waiting for the spin."
		spinText.TextWrapped = true
		spinText.ZIndex = 4
		local spinBuy = priceButton(spin, CaseUi.instantId, true, CaseUi.instantOwned)
		passBuy.ZIndex, spinBuy.ZIndex = 4, 4 -- over the shine

		local cards: { Frame } = {}
		for i, pack in cfg.CoinPacks do
			local card = CoreKit.box(content, pack.id, CoreKit.NAVY)
			cards[i] = card
			card.Size = UDim2.new(0.5, -22, 0, 118)
			corner(card, 10)
			CoreKit.icon(card, "coin", 36, UDim2.fromOffset(6, 12))
			local name = CoreKit.text(card, "Name", CoreKit.HEAVY, 14, CoreKit.WHITE)
			name.Position = UDim2.fromOffset(46, 7)
			name.Size = UDim2.new(1, -52, 0, 16)
			name.TextScaled = true
			name.TextWrapped = false
			name.Text = string.upper(pack.label)
			local amount = CoreKit.text(card, "Coins", CoreKit.ROUND, 24, CoreKit.GOLD)
			amount.Position = UDim2.fromOffset(46, 25)
			amount.Size = UDim2.new(1, -52, 0, 30)
			amount.TextScaled = true
			amount.Text = ProgressUi.format(pack.coins)
			priceButton(card, pack.productId, false)
		end
		local function arrangeCards()
			-- The art: big beside the text on wide screens, smaller above it on narrow ones.
			local artSize = if narrow then 60 else 104
			local textX = artSize + 12
			local passHeight = if narrow then 204 else 114
			local inset = if narrow then textX + 12 else textX + 174
			local bodyX = if narrow then 10 else textX
			for _, a in { passArt, spinArt } do
				a.Position, a.Size = UDim2.fromOffset(4, 4), UDim2.fromOffset(artSize, artSize)
			end
			pass.Size = UDim2.new(1, -32, 0, passHeight)
			title.Position, term.Position = UDim2.fromOffset(textX, 6), UDim2.fromOffset(textX, 38)
			title.Size = UDim2.new(1, -inset, 0, 30)
			term.Size = UDim2.new(1, -inset, 0, 16)
			description.Position = UDim2.fromOffset(bodyX, 62)
			description.Size = UDim2.new(1, -bodyX - 10, 0, if narrow then 40 else 22)
			limits.Position = UDim2.fromOffset(bodyX, if narrow then 104 else 86)
			limits.Size = UDim2.new(1, -bodyX - 10, 0, if narrow then 34 else 20)
			passBuy.Position = if narrow then UDim2.fromOffset(12, 144) else UDim2.new(1, -158, 0, 9)
			passBuy.Size = if narrow then UDim2.new(1, -24, 0, 46) else UDim2.fromOffset(146, 46)
			local top = passHeight + 16
			for i, card in cards do
				local left = i % 2 == 1
				card.Position = UDim2.new(if left then 0 else 0.5, if left then 16 else 6, 0, top + (i - 1) // 2 * 128)
			end
			local below = top + math.ceil(#cards / 2) * 128
			local spinHeight = if narrow then 160 else 114
			spin.Position = UDim2.fromOffset(16, below)
			spin.Size = UDim2.new(1, -32, 0, spinHeight)
			spinTitle.Position, spinTerm.Position = UDim2.fromOffset(textX, 6), UDim2.fromOffset(textX, 38)
			spinTitle.Size = UDim2.new(1, -inset, 0, 30)
			spinTerm.Size = UDim2.new(1, -inset, 0, 16)
			spinText.Position = UDim2.fromOffset(bodyX, 62)
			spinText.Size = UDim2.new(1, -bodyX - 10, 0, 40)
			spinBuy.Position = if narrow then UDim2.fromOffset(12, 104) else UDim2.new(1, -158, 0, 9)
			spinBuy.Size = if narrow then UDim2.new(1, -24, 0, 46) else UDim2.fromOffset(146, 46)
			content.CanvasSize = UDim2.fromOffset(0, below + spinHeight + 8)
		end
		reflow = arrangeCards
		arrangeCards()
		local function refresh()
			if not b.Parent then
				return
			end
			local s = ProgressUi.state
			status.Text = if not s or not s.loaded then "Shop closed while progress loads."
				elseif not shopOpen() then "Shop closed. Progress isn't saving."
				else "Balance  " .. ProgressUi.format(s.coins) .. " coins"
			status.TextColor3 = if shopOpen() then CoreKit.GOLD else CoreKit.ORANGE
			for _, update in refreshers do
				update()
			end
		end
		refresh()
		local conn = ProgressUi.changed.Event:Connect(refresh)
		local spinConn = CaseUi.changed.Event:Connect(refresh)
		b.Destroying:Once(function()
			conn:Disconnect()
			spinConn:Disconnect()
			for _, stop in stopArt do
				stop()
			end
		end)
	end

	activate = function(key)
		if key == "hide_ui" then
			railHidden = not railHidden
			bar.show(openKey, railHidden)
			fit()
			return
		end
		if key == "close" or openKey == key then
			closePanel()
			return
		elseif key == "admin" and not AdminUi.state then
			return
		end
		clear()
		openKey = key
		State.menuOpen = true
		visibility(true)
		bar.show(key, railHidden)
		if key == "gift" then
			fit()
			if Controls.gamepad() then
				GuiService.SelectedObject = bar.firstRow
			end
		elseif key == "settings" then
			SettingsUi.mount(newBody("SETTINGS", SettingsUi.HEIGHT, SettingsUi.WIDTH))
		elseif key == "stats" then
			openStats()
		elseif key == "locker" then
			local showcase = Config.HammerSkins.Showcase
			local b = newBody("LOCKER", showcase.Height, showcase.Width, true)
			LockerUi.mount(b, panel, panelClose :: TextButton, scrolling(b, 66), ProgressRemote, function()
				closePanel()
				CaseUi.show("hammer")
			end)
		elseif key == "abilities" then
			openAbilities()
		elseif key == "admin" then
			AdminUi.mount(newBody("ADMIN", AdminUi.HEIGHT, AdminUi.WIDTH, true), panel, button)
		elseif key == "quests" then
			openQuests()
		elseif key == "coins" then
			openCoins()
		elseif key == "codes" then
			rewards("code", newBody("CODES", 240))
		elseif key == "calendar" then
			offerDaily = false -- seen this session
			rewards(key, newBody("DAILY REWARDS", 300, RewardUi.calendarWidth()))
		elseif key == "playtime" then
			rewards(key, newBody("PLAYTIME REWARDS", RewardUi.playtimeHeight()))
		end
	end

	CaseUi.toCoinShop = function()
		activate("coins")
	end

	for _, key in { "abilities", "locker", "quests", "coins" } do
		buttons[key].Activated:Connect(function()
			activate(key)
		end)
	end
	admin.Activated:Connect(function()
		activate("admin")
	end)
	AdminUi.start(function(isAdmin)
		if not isAdmin and openKey == "admin" then
			closePanel()
		end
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
		if State.menuOpen then
			closePanel()
		else
			State.menuOpen = true
			focusMenu()
		end
	end

	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and Controls.matches("Menu", input) and not SettingsUi.capturing(input) and not UserInputService:GetFocusedTextBox() then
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
		if subpage then
			subpage.back()
		elseif openKey ~= "admin" or not AdminUi.back() then
			closePanel()
		end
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
	local function layout()
		local away = player:GetAttribute("BR_Afk") == true
		captions.afk.Text = if away then "AFK: ON" else "AFK: OFF"
		captions.afk.TextColor3 = if away then Palette.AfkOn else Palette.AfkOff
		for key, b in buttons do
			if key ~= "coins" then
				b.BackgroundTransparency = if State.menuOpen then 0.02 else 0.18
			end
		end
		fit()
		if (not rail.Visible and selectionIn(rail)) or (not admin.Visible and GuiService.SelectedObject == admin) then
			focusMenu()
		end
		local below = if admin.Visible then admin else bar.buttons[1]
		buttons.practice.NextSelectionDown, buttons.afk.NextSelectionDown = below, below
		admin.NextSelectionUp = if rail.Visible then buttons.practice else bar.buttons[1]
		local down = if bar.drop.Visible then bar.firstRow elseif panel.Visible then panelClose elseif rail.Visible then buttons.coins else nil
		bar.noticeButton.NextSelectionUp = bar.buttons[2]
		bar.noticeButton.NextSelectionDown = down
		for i, b in bar.buttons do
			b.NextSelectionDown = if i == 2 and bar.popup.Visible and State.menuOpen then bar.noticeButton else down
		end
	end
	layout()
	started = true
	RunService.RenderStepped:Connect(layout)
end

return MenuUi
