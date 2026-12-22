--!strict
-- The icon strip occupies Roblox's available topbar rectangle. The menu below
-- lives in the ordinary safe area so the topbar cannot clip its last rows.
local Icons = require(script.Parent.Icons)
local K = require(script.Parent.CoreKit)
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local C = require(Shared.Config).Progress
local Tv = require(Shared.Config).Screens
local GiftRules = require(Shared.Rules.GiftRules)
local State = require(script.Parent.State)
local Controls = require(script.Parent.Controls)
local Fx = require(script.Parent.Fx)
local Screen = require(script.Parent.Screen)

local GuiService = game:GetService("GuiService")
local player = game:GetService("Players").LocalPlayer

local TopBar = {}
local STRIP = { "calendar", "gift", "stats", "hide_ui", "settings" }
local ROWS = {
	{ "quests", "QUESTS", "quest" },
	{ "calendar", "DAILY REWARDS" },
	{ "playtime", "PLAYTIME REWARDS" },
	{ "codes", "CODES" },
}
local WIDTH, HEIGHT = 32, 20
local PITCH = if game:GetService("UserInputService").TouchEnabled then 44 else 41
local DROP_W = 278
local DIMMED = 0.6 -- transparency of the bar while Hide UI is on

local function countBadge(parent: GuiObject, x: number, y: number)
	local badge = K.box(parent, "Available", Color3.fromRGB(222, 46, 56))
	K.at(badge, x, y, 18, 18)
	K.stroke(badge, K.NAVY, 1.5)
	K.corner(badge)
	badge.ZIndex = 6
	badge.Visible = false
	local number = K.text(badge, "Count", K.HEAVY, 13, Color3.new(1, 1, 1))
	return function(n: number)
		badge.Visible = n > 0
		number.Text = tostring(n)
	end
end

local function feedback(hit: TextButton, paint: (boolean) -> ())
	hit.MouseEnter:Connect(function()
		paint(true)
	end)
	hit.MouseLeave:Connect(function()
		paint(false)
	end)
	hit.SelectionGained:Connect(function()
		paint(true)
	end)
	hit.SelectionLost:Connect(function()
		paint(false)
	end)
end

function TopBar.mount(gui: ScreenGui, activate: (string) -> ())
	local bar = Instance.new("ScreenGui")
	bar.Name = "BombRushTopBar"
	bar.ResetOnSpawn = false
	bar.ScreenInsets = Enum.ScreenInsets.TopbarSafeInsets
	bar.DisplayOrder = gui.DisplayOrder + 1
	bar.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	bar.Parent = gui.Parent

	local strip = K.box(bar, "Strip")
	strip.Size = UDim2.fromOffset(PITCH * (#STRIP - 1) + WIDTH, HEIGHT)
	strip.AnchorPoint = Vector2.new(1, 0.5)
	strip.Position = UDim2.new(1, -12, 0.5, -2)
	local stripScale = Instance.new("UIScale")
	stripScale.Parent = strip
	local function fitStrip()
		stripScale.Scale = if Screen.tv() then Tv.TvTopBar else 1
		strip.Position = UDim2.new(1, -12 - Screen.edge(gui), 0.5, -2)
	end
	fitStrip()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitStrip)
	GuiService:GetPropertyChangedSignal("ViewportDisplaySize"):Connect(fitStrip)
	-- Left of the icons: the key that frees the mouse, or the gamepad button that opens the menu.
	local hint = K.text(strip, "MouseHint", K.BOLD, 11, K.WHITE, 1.5)
	K.at(hint, -158, 0, 150, HEIGHT)
	hint.TextXAlignment = Enum.TextXAlignment.Right
	local hintStroke = hint:FindFirstChildOfClass("UIStroke") :: UIStroke
	local function writeHint()
		hint.Visible = not Controls.touch()
		hint.Text = if Controls.gamepad() then ("[%s] menu"):format(Controls.label("Menu"))
			else ("[%s] toggle mouse"):format(string.lower(Controls.key("Menu")))
	end
	writeHint()
	Controls.onChanged(writeHint)
	State.changed.Event:Connect(function(kind)
		if kind == "binds" then
			writeHint()
		end
	end)
	-- Under the icons: the friend boost, grey at 0%, green with a friend in the server (server/Progress).
	local boost = K.text(strip, "FriendBoost", K.BOLD, 11, K.DIM, 1.5)
	boost.AnchorPoint = Vector2.new(1, 0)
	boost.Position = UDim2.new(1, 0, 1, 9)
	boost.Size = UDim2.fromOffset(150, 12)
	boost.TextXAlignment = Enum.TextXAlignment.Right
	local boostStroke = boost:FindFirstChildOfClass("UIStroke") :: UIStroke
	local function writeBoost()
		local percent = player:GetAttribute("BR_FriendPercent")
		percent = if typeof(percent) == "number" then percent else 0
		boost.Text = ("Friend boost +%d%%"):format(percent)
		boost.TextColor3 = if percent > 0 then K.GREEN else K.DIM
	end
	writeBoost()
	player:GetAttributeChangedSignal("BR_FriendPercent"):Connect(writeBoost)
	local buttons: { TextButton } = {}
	local paints: { (boolean) -> () } = {}
	local dim = false
	local daily = false
	local counts: { (GiftRules.Counts) -> () } = {}
	local function register(key: string, parent: GuiObject, x: number, y: number)
		local set = countBadge(parent, x, y)
		table.insert(counts, function(values)
			set(values[key])
		end)
	end
	local current: string? = nil
	for i, key in STRIP do
		local pn = K.panel(strip, key, (i - 1) * PITCH, 0, WIDTH, HEIGHT, K.GUN, 10, 4)
		local icon = K.icon(pn.face, key, 19, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
		local hit = K.hit(pn.face, key)
		K.at(hit, (WIDTH - PITCH) / 2, -10, PITCH, 44)
		hit.Activated:Connect(function()
			activate(key)
		end)
		buttons[i] = hit
		if key == "gift" or key == "calendar" then
			register(key, pn.face, WIDTH - 11, -8)
		end
		paints[i] = function(hover)
			if key == "hide_ui" then
				icon.Image = Icons.ids[if dim then "show_ui" else "hide_ui"]
			end
			local active = current == key
			K.panelColor(pn, if active then K.STEEL elseif hover then K.GUN_HI else K.GUN, 6, if active then K.DIM else K.STEEL)
			icon.ImageTransparency = if dim and not (active or hover) then DIMMED else 0
			pn.face.BackgroundTransparency = icon.ImageTransparency
			pn.lip.BackgroundTransparency = icon.ImageTransparency
			pn.lipStroke.Transparency = icon.ImageTransparency
			pn.stroke.Transparency = icon.ImageTransparency
			pn.stroke.Color = if active then K.WHITE else K.NAVY
		end
		feedback(hit, paints[i])
	end
	for i, hit in buttons do
		hit.NextSelectionLeft = buttons[i - 1] or buttons[#buttons]
		hit.NextSelectionRight = buttons[i + 1] or buttons[1]
	end

	local drop = K.panel(gui, "GiftMenu", 0, 10, DROP_W, 246, K.GUN, 16)
	drop.root.AnchorPoint = Vector2.new(1, 0)
	drop.root.Position = UDim2.new(1, -12, 0, 10)
	drop.root.Visible = false
	drop.face.Active = true
	local rows: { TextButton } = {}
	for i, row in ROWS do
		local key, title = row[1], row[2]
		local f = K.box(drop.face, key, K.CARD)
		local w = DROP_W - 20 - (if i == 1 then 52 else 0)
		K.at(f, 10, 12 + (i - 1) * 56, w, 52)
		K.corner(f, 9)
		K.icon(f, row[3] or key, 40, UDim2.fromOffset(6, 6))
		local label = K.text(f, "Label", K.HEAVY, 16, K.WHITE)
		K.at(label, 54, 0, w - 62, 52)
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.Text = title
		if key ~= "codes" then
			register(key, f, w - 14, -4)
		end
		local hit = K.hit(f, title)
		hit.Activated:Connect(function()
			activate(key)
		end)
		feedback(hit, function(on)
			f.BackgroundColor3 = if on then K.STEEL else K.CARD
		end)
		rows[i] = hit
	end
	local close = K.hit(drop.face, "Close")
	K.at(close, DROP_W - 56, 16, 44, 44)
	close.Text, close.TextColor3, close.FontFace, close.TextSize = "X", K.WHITE, K.HEAVY, 19
	close.BackgroundColor3, close.BackgroundTransparency = K.NAVY, 0
	K.corner(close, 10)
	close.Activated:Connect(function()
		activate("close")
	end)
	for i, hit in rows do
		hit.NextSelectionUp = rows[i - 1] or buttons[2]
		hit.NextSelectionDown = rows[i + 1] or rows[1]
	end
	rows[1].NextSelectionRight = close
	close.NextSelectionLeft = rows[1]

	local function show(key: string?, hidden: boolean)
		dim = hidden
		hint.TextTransparency = if hidden then DIMMED else 0
		hintStroke.Transparency = hint.TextTransparency
		boost.TextTransparency, boostStroke.Transparency = hint.TextTransparency, hint.TextTransparency
		drop.root.Visible = key == "gift"
		current = if key == "calendar" or key == "stats" or key == "settings" or key == "gift" then key else nil
		for _, row in ROWS do
			if row[1] == key and key ~= "calendar" then
				current = "gift"
			end
		end
		for _, paint in paints do
			paint(false)
		end
	end
	local inbox = GiftRules.new()
	local popup = Instance.new("CanvasGroup")
	popup.Name = "GiftNotice"
	popup.BackgroundTransparency = 1
	popup.Size = UDim2.fromOffset(284, 65)
	popup.AnchorPoint = Vector2.new(1, 0)
	popup.Position = UDim2.new(1, -12 - Screen.edge(gui), 0, 1)
	local popupScale = Instance.new("UIScale")
	popupScale.Scale = Screen.scale()
	popupScale.Parent = popup
	popup.Visible = false
	popup.Parent = gui
	local face = K.panel(popup, "Notice", 4, 4, 276, 52, K.GUN, 10, 4).face
	local quest = K.icon(face, "quest", 38, UDim2.fromOffset(6, 7))
	local timer = K.icon(face, "playtime", 38, UDim2.fromOffset(6, 7))
	local title = K.text(face, "Title", K.HEAVY, 13, K.GOLD)
	local detail = K.text(face, "Detail", K.BOLD, 12, K.WHITE)
	K.at(title, 49, 5, 222, 20)
	K.at(detail, 49, 24, 222, 24)
	title.TextXAlignment, detail.TextXAlignment = Enum.TextXAlignment.Left, Enum.TextXAlignment.Left
	detail.TextWrapped = true
	local click = K.hit(face, "OpenReward")
	local notice: GiftRules.Notice? = nil
	local elapsed = 0
	local function dismiss()
		notice = nil
		popup.Visible = false
	end
	click.Activated:Connect(function()
		if notice then
			local key = notice.key
			dismiss()
			activate(key)
		end
	end)
	game:GetService("RunService").Heartbeat:Connect(function(dt)
		if State.overlayOpen then
			popup.Visible = false
			return
		end
		if not notice then
			local nextItem = table.remove(inbox.queue, 1)
			if not nextItem then
				return
			end
			notice, elapsed = nextItem, 0
			quest.Visible, timer.Visible = nextItem.key == "quests", nextItem.key == "playtime"
			title.Text, detail.Text = nextItem.title, nextItem.detail
			local sound = C.GiftNoticeSounds[nextItem.key]
			if sound then
				Fx.ui(sound)
			end
		end
		popup.Visible = true
		click.Selectable = State.menuOpen
		elapsed += dt
		popup.GroupTransparency = math.clamp((elapsed - C.GiftNoticeSeconds) / C.GiftFadeSeconds, 0, 1)
		if popup.GroupTransparency >= 1 then
			dismiss()
		end
	end)
	local function redraw()
		local values = GiftRules.counts(inbox, daily)
		for _, paint in counts do
			paint(values)
		end
	end
	local function readQuests()
		if notice and notice.key == "quests" then
			dismiss()
		end
		GiftRules.read(inbox)
		redraw()
	end
	local function badge(calendar: boolean, day: number, quests: { any }, ready: { number })
		daily = calendar
		if day ~= inbox.day or (notice and notice.seconds and not table.find(ready, notice.seconds)) then
			dismiss()
		end
		GiftRules.update(inbox, day, quests, ready)
		redraw()
	end

	return { gui = bar, popup = popup, noticeButton = click, readQuests = readQuests, buttons = buttons, drop = drop.root, firstRow = rows[1], show = show, badge = badge }
end

return TopBar
