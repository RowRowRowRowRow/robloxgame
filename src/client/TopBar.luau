--!strict
-- The icon strip occupies Roblox's available topbar rectangle. The menu below
-- lives in the ordinary safe area so the topbar cannot clip its last rows.
local Controls = require(script.Parent.Controls)
local K = require(script.Parent.CoreKit)
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local C = require(Shared.Config).Progress
local GiftRules = require(Shared.Rules.GiftRules)
local State = require(script.Parent.State)

local TopBar = {}
local STRIP = { "calendar", "gift", "stats", "hide_ui", "settings" }
local ROWS = {
	{ "quests", "QUESTS", "quest" },
	{ "playtime", "PLAYTIME REWARDS" },
	{ "codes", "CODES" },
}
local WIDTH, HEIGHT = 32, 20
local PITCH = if game:GetService("UserInputService").TouchEnabled then 44 else 41
local DROP_W = 278

local function dot(parent: Instance, x: number, y: number): Frame
	local d = K.box(parent, "Available", K.GOLD)
	K.at(d, x, y, 11, 11)
	K.stroke(d, K.NAVY, 2)
	K.corner(d)
	d.ZIndex = 5
	d.Visible = false
	return d
end

local function countBadge(parent: GuiObject, x: number, y: number)
	local badge = dot(parent, x, y)
	badge.Size = UDim2.fromOffset(17, 17)
	local number = K.text(badge, "Count", K.ROUND, 13, K.NAVY)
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
	local buttons: { TextButton } = {}
	local paints: { (boolean) -> () } = {}
	local badges: { [string]: Frame } = {}
	local counts: { [string]: (number) -> () } = {}
	local current: string? = nil
	for i, key in STRIP do
		local pn = K.panel(strip, key, (i - 1) * PITCH, 0, WIDTH, HEIGHT, K.GUN, 10, 4)
		K.icon(pn.face, key, 19, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
		local hit = K.hit(pn.face, key)
		K.at(hit, (WIDTH - PITCH) / 2, -10, PITCH, 44)
		hit.Activated:Connect(function()
			activate(key)
		end)
		buttons[i] = hit
		if key == "gift" then
			counts.gift = countBadge(pn.face, WIDTH - 10, -8)
		elseif key == "calendar" then
			badges[key] = dot(pn.face, WIDTH - 9, -4)
		end
		paints[i] = function(hover)
			local active = current == key
			K.panelColor(pn, if active then K.STEEL elseif hover then K.GUN_HI else K.GUN, 6, if active then K.DIM else K.STEEL)
			pn.stroke.Color = if active then K.WHITE else K.NAVY
		end
		feedback(hit, paints[i])
	end
	for i, hit in buttons do
		hit.NextSelectionLeft = buttons[i - 1] or buttons[#buttons]
		hit.NextSelectionRight = buttons[i + 1] or buttons[1]
	end

	local restore = K.panel(bar, "Restore", 0, 0, 120, 24, K.GUN, 12, 4)
	restore.root.AnchorPoint = Vector2.new(1, 0.5)
	restore.root.Position = UDim2.new(1, -12, 0.5, 0)
	K.icon(restore.face, "show_ui", 20, UDim2.fromOffset(6, 2))
	local hint = K.text(restore.face, "Shortcut", K.HEAVY, 12, K.WHITE)
	K.at(hint, 26, 0, 91, 24)
	local function updateHint()
		hint.Text = if Controls.touch() then "SHOW UI" else ("[%s] SHOW UI"):format(Controls.label("Menu"))
	end
	updateHint()
	Controls.onChanged(updateHint)
	local back = K.hit(restore.face, "ShowUI")
	K.at(back, 0, -10, 120, 44)
	back.Activated:Connect(function()
		activate("show_ui")
	end)
	restore.root.Visible = false

	local drop = K.panel(gui, "GiftMenu", 0, 10, DROP_W, 190, K.GUN, 16)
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
			counts[key] = countBadge(f, 32, 3)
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
		strip.Visible, restore.root.Visible = not hidden, hidden
		drop.root.Visible = key == "gift" and not hidden
		current = if key == "calendar" or key == "stats" or key == "settings" or key == "gift" then key else nil
		for _, row in ROWS do
			if row[1] == key then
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
	popup.Position = UDim2.new(1, -12, 0, 1)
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
		if notice and not State.uiHidden then
			local key = notice.key
			dismiss()
			activate(key)
		end
	end)
	game:GetService("RunService").Heartbeat:Connect(function(dt)
		if State.uiHidden or State.overlayOpen then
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
		counts.quests(inbox.unread)
		counts.playtime(inbox.ready)
		counts.gift(inbox.unread + inbox.ready)
	end
	local function readQuests()
		if notice and notice.key == "quests" then
			dismiss()
		end
		GiftRules.read(inbox)
		redraw()
	end
	local function badge(calendar: boolean, day: number, quests: { any }, ready: { number })
		badges.calendar.Visible = calendar
		if day ~= inbox.day or (notice and notice.seconds and not table.find(ready, notice.seconds)) then
			dismiss()
		end
		GiftRules.update(inbox, day, quests, ready)
		redraw()
	end

	return { gui = bar, popup = popup, noticeButton = click, readQuests = readQuests, buttons = buttons, drop = drop.root, firstRow = rows[1], show = show, badge = badge }
end

return TopBar
