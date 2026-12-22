--!strict
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local C = require(Shared.Config).Settings
local Rules = require(Shared.Rules.SettingsRules)
local K = require(script.Parent.CoreKit)
local Icons = require(script.Parent.Icons)
local State = require(script.Parent.State)
local Controls = require(script.Parent.Controls)
local Preferences = require(script.Parent.Preferences)

local SettingsUi = {}
-- The panel's size. Rows are packed tightly for a mouse or gamepad, and kept thumb-sized on touch screens.
SettingsUi.WIDTH, SettingsUi.HEIGHT = 412, 304
local TOUCH = UIS.TouchEnabled
local CTRL = if TOUCH then 42 else 28 -- a control's height
local ROW = CTRL + 10 -- from one row to the next (the controls have a 4 px lip)
local TEXT = 13
local capture: string? = nil
local consumed: InputObject? = nil

function SettingsUi.capturing(input: InputObject): boolean
	return capture ~= nil or consumed == input
end

local actions = {
	{ "Swing", "Swing / Bash" }, { "Parry", "Parry" }, { "ParryAlt", "Parry 2" },
	{ "Dash", "Dash slot" }, { "Skid", "Slide" }, { "SkidAlt", "Slide 2" },
	{ "Menu", "Menu" }, { "Prompt", "Sparring (key)" }, { "VoteCursor", "Vote cursor (key)" },
}

function SettingsUi.mount(body: Frame)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Preferences"
	K.at(scroll, 10, 50, 394, SettingsUi.HEIGHT - 58)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = K.DIM
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.Selectable = false
	scroll.ClipsDescendants = true
	scroll.Active = true
	scroll.Parent = body
	local refreshers: { () -> () } = {}
	local function redraw()
		for _, paint in refreshers do
			paint()
		end
	end
	local y = 0
	local function label(value: string, x: number, w: number, h: number, size: number, color: Color3)
		local t = K.text(scroll, value, K.BOLD, size, color)
		K.at(t, x, y, w, h)
		t.TextXAlignment = Enum.TextXAlignment.Left
		t.Text = value
		return t
	end
	local function heading(title: string)
		local t = label(title, 8, 360, 22, 14, K.WHITE)
		t.FontFace = K.HEAVY
		y += 24
	end
	local function button(name: string, x: number, w: number): TextButton
		local p = K.panel(scroll, name, x, y + 2, w, CTRL, K.STEEL, 7, 4)
		local hit = K.hit(p.face, name)
		K.at(hit, 0, -2, w, CTRL + 4)
		hit.FontFace, hit.TextSize, hit.TextColor3 = K.HEAVY, TEXT, K.WHITE
		hit.MouseEnter:Connect(function()
			p.stroke.Color = K.DIM
		end)
		hit.MouseLeave:Connect(function()
			p.stroke.Color = K.NAVY
		end)
		return hit
	end
	local function undo(x: number, run: () -> ())
		local hit = button("Undo", x, 36)
		if Icons.ids.undo == "" then
			hit.Text, hit.TextSize = "UNDO", 10
		else
			K.icon(hit, "undo", 22, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
		end
		hit.Activated:Connect(run)
		return hit
	end

	local dragging: InputObject? = nil
	local move: ((number) -> ())? = nil
	local sliders: { [GuiObject]: string } = {}
	local previous: TextButton? = nil
	local function volume(field: string, name: string)
		label(name, 10, 60, CTRL + 4, TEXT, K.WHITE)
		local hit = K.hit(scroll, field)
		hit.Active = true
		K.at(hit, 118, y, 206, CTRL + 4)
		sliders[hit] = field
		hit.NextSelectionLeft, hit.NextSelectionRight = hit, hit
		local revert = undo(74, function()
			Preferences.change(field, C.Defaults[field])
		end)
		-- Horizontal input adjusts the slider. Vertical navigation visits
		-- both controls so undo remains reachable without a pointer.
		revert.NextSelectionRight, revert.NextSelectionDown = hit, hit
		hit.NextSelectionUp = revert
		if previous then
			previous.NextSelectionDown = revert
			revert.NextSelectionUp = previous
		end
		previous = hit
		local track = K.box(scroll, "Track", K.NAVY)
		K.at(track, 128, y + CTRL / 2 - 2, 186, 8)
		K.corner(track)
		local fill = K.box(track, "Fill", K.GOLD)
		K.corner(fill)
		local knob = K.box(track, "Knob", K.WHITE)
		knob.AnchorPoint = Vector2.new(0.5, 0.5)
		knob.Size = UDim2.fromOffset(17, 17)
		K.corner(knob)
		K.stroke(knob, K.NAVY, K.INK)
		local box = K.box(scroll, "Value", K.NAVY)
		K.at(box, 332, y + 2, 46, CTRL)
		K.corner(box, 7)
		local number = K.text(box, "Percent", K.BOLD, TEXT, K.WHITE)
		table.insert(refreshers, function()
			local value = State.settings[field]
			fill.Size = UDim2.fromScale(value, 1)
			knob.Position = UDim2.fromScale(value, 0.5)
			number.Text = tostring(math.floor(value * 100 + 0.5))
		end)
		hit.InputBegan:Connect(function(input)
			if dragging or (input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch) then
				return
			end
			scroll.ScrollingEnabled = false
			dragging = input
			local function update(x: number)
				local t = math.clamp((x - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1)
				Preferences.change(field, math.floor(t * 100 + 0.5) / 100)
			end
			move = update
			update(input.Position.X)
		end)
		y += ROW
	end
	heading("VOLUME")
	volume("music", "Music")
	volume("volume", "Sound")
	y += 4
	for _, item in { { "shake", "Camera shake" }, { "hints", "Control hints" }, { "firstPerson", "View" } } do
		local field = item[1]
		label(item[2], 10, 200, CTRL + 4, TEXT, K.WHITE)
		local toggle = button(field, 222, 156)
		if previous then
			previous.NextSelectionDown = toggle
			toggle.NextSelectionUp = previous
		end
		previous = toggle
		toggle.Activated:Connect(function()
			Preferences.change(field, not State.settings[field])
		end)
		table.insert(refreshers, function()
			local on = State.settings[field]
			toggle.Text = if field == "firstPerson" then (if on then "FIRST PERSON" else "THIRD PERSON") elseif on then "ON" else "OFF"
			toggle.TextColor3 = if on then K.WHITE else K.DIM
		end)
		y += ROW
	end
	-- A console or phone with no keyboard has nothing to rebind.
	local rows = if UIS.KeyboardEnabled then actions else {}
	if #rows > 0 then
		y += 4
		heading("KEYBINDS")
		label("Controller and touch controls stay fixed.", 10, 360, 18, 11, K.DIM)
		y += 20
	end
	-- Consume the pointer press used as a bind so it cannot also activate a row.
	local shield = K.hit(body, "Capture")
	shield.Active, shield.Selectable, shield.Visible = true, false, false
	shield.Size = UDim2.fromScale(8, 8)
	shield.Position = UDim2.fromScale(-4, -4)
	local errorRow: string? = nil
	local function bind(action: string, key: string)
		local binds = table.clone(State.settings.binds)
		errorRow = nil
		if Rules.bind(C, binds, action, key) then
			Preferences.change("binds", binds)
		else
			errorRow = action
		end
		redraw()
	end
	for _, item in rows do
		local action = item[1]
		label(item[2], 10, 170, CTRL + 4, TEXT, K.WHITE)
		local hit = button(action, 186, 148)
		undo(342, function()
			bind(action, C.Binds[action])
		end)
		hit.Activated:Connect(function()
			capture, errorRow = action, nil
			shield.Visible = true
			redraw()
		end)
		table.insert(refreshers, function()
			hit.Text = if capture == action then "Press a key" elseif errorRow == action then Controls.key(action) .. "  (try again)" else Controls.key(action)
			hit.TextColor3 = if capture == action then K.GOLD else K.WHITE
		end)
		y += ROW
	end
	y += 6
	local reset = button("Reset", 8, 370)
	reset.Text = "RESET TO DEFAULT"
	local deadline = 0
	reset.Activated:Connect(function()
		if os.clock() < deadline then
			deadline, errorRow = 0, nil
			Preferences.reset()
			reset.Text = "RESET TO DEFAULT"
		else
			deadline = os.clock() + C.ConfirmSeconds
			reset.Text = "PRESS AGAIN TO RESET ALL"
			task.delay(C.ConfirmSeconds, function()
				if reset.Parent and os.clock() >= deadline then
					reset.Text = "RESET TO DEFAULT"
				end
			end)
		end
	end)
	scroll.CanvasSize = UDim2.fromOffset(0, y + ROW + 4)

	local function step(direction: number)
		local selected = GuiService.SelectedObject
		local field = selected and sliders[selected]
		if field then
			Preferences.change(field, math.clamp(State.settings[field] + direction * C.PadStep, 0, 1))
		end
	end
	local began = UIS.InputBegan:Connect(function(input)
		local action = capture
		if action then
			local keyboard = input.UserInputType == Enum.UserInputType.Keyboard
			if keyboard or input.UserInputType.Name:sub(1, 5) == "Mouse" then
				consumed = input
				capture, shield.Visible = nil, false
				if input.KeyCode ~= Enum.KeyCode.Escape then
					bind(action, if keyboard then input.KeyCode.Name else input.UserInputType.Name)
				end
				redraw()
			elseif input.UserInputType == Enum.UserInputType.Touch or input.KeyCode == Enum.KeyCode.ButtonB then
				capture, shield.Visible = nil, false
				redraw()
			end
		elseif input.KeyCode == Enum.KeyCode.DPadLeft or input.KeyCode == Enum.KeyCode.DPadRight then
			step(if input.KeyCode == Enum.KeyCode.DPadLeft then -1 else 1)
		end
	end)
	local tilted = false
	local changed = UIS.InputChanged:Connect(function(input)
		if move and dragging and (input == dragging or (dragging.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement)) then
			move(input.Position.X)
		elseif input.KeyCode == Enum.KeyCode.Thumbstick1 then
			local x = input.Position.X
			if math.abs(x) < C.PadRelease then
				tilted = false
			elseif not tilted and math.abs(x) > C.PadPress and math.abs(x) > math.abs(input.Position.Y) then
				tilted = true
				step(math.sign(x))
			end
		end
	end)
	local function stop()
		dragging, move = nil, nil
		scroll.ScrollingEnabled = true
	end
	local ended = UIS.InputEnded:Connect(function(input)
		local mouseUp = input.UserInputType == Enum.UserInputType.MouseButton1
		if input == dragging or (mouseUp and dragging and dragging.UserInputType == input.UserInputType) then
			stop()
		end
		if input == consumed then
			consumed = nil
		end
	end)
	local blurred = UIS.WindowFocusReleased:Connect(stop)
	local updates = State.changed.Event:Connect(function(kind)
		if kind == "settings" then
			deadline = 0
			reset.Text = "RESET TO DEFAULT"
			redraw()
		end
	end)
	body.Destroying:Once(function()
		capture, consumed = nil, nil
		Preferences.flush()
		for _, conn in { began, changed, ended, blurred, updates } do
			conn:Disconnect()
		end
	end)
	redraw()
end

return SettingsUi
