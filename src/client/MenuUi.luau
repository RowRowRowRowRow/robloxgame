--!strict
-- The lobby menu: a rail of buttons on the left edge (PRACTICE, HOW TO PLAY, SETTINGS, STATS) and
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

local Palette = Config.Palette
local player = Players.LocalPlayer
local PracticeRemote = Net.event("Lobby_Practice")

local MenuUi = {}

local RAIL_W, BUTTON_H, GAP = 190, 46, 8
local PANEL_W, PANEL_H = 420, 330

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

local function button(parent: Instance, label: string, size: UDim2, pos: UDim2, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = pos
	b.BackgroundColor3 = Palette.Gunmetal
	b.BackgroundTransparency = 0.12
	b.AutoButtonColor = true
	b.Font = Enum.Font.GothamBlack
	b.TextColor3 = Palette.WarmWhite
	b.TextSize = 18
	b.Text = label
	b.Parent = parent
	corner(b, 10)
	stroke(b, color, 2, 0.2)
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
	rail.Size = UDim2.fromOffset(RAIL_W, 4 * (BUTTON_H + GAP) + 30)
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

	local entries = {
		{ key = "practice", label = "PRACTICE", color = Palette.Violet },
		{ key = "help", label = "HOW TO PLAY", color = Palette.CoreGold },
		{ key = "settings", label = "SETTINGS", color = Palette.Blue },
		{ key = "stats", label = "STATS", color = Palette.Orange },
	}
	local buttons: { [string]: TextButton } = {}
	for i, e in entries do
		buttons[e.key] = button(rail, e.label, UDim2.fromOffset(RAIL_W, BUTTON_H), UDim2.fromOffset(0, 28 + (i - 1) * (BUTTON_H + GAP)), e.color)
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
	panel.BackgroundTransparency = 0.05
	panel.Visible = false
	panel.Parent = gui
	corner(panel, 14)
	local panelStroke = stroke(panel, Palette.WarmWhite, 2, 0.5)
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

	local function newBody(title: string, color: Color3): Frame
		if body then
			body:Destroy()
		end
		local b = Instance.new("Frame")
		b.BackgroundTransparency = 1
		b.Size = UDim2.fromScale(1, 1)
		b.Parent = panel
		body = b
		panelStroke.Color = color
		text(b, title, UDim2.new(1, -40, 0, 40), UDim2.fromOffset(20, 14), Enum.Font.FredokaOne, color)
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
