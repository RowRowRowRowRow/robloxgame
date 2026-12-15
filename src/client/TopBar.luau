--!strict
-- The icon strip occupies Roblox's available topbar rectangle. The menu below
-- lives in the ordinary safe area so the topbar cannot clip its last rows.
local Controls = require(script.Parent.Controls)
local K = require(script.Parent.CoreKit)
local Icons = require(script.Parent.Icons)

local TopBar = {}
local STRIP = { "calendar", "gift", "hide_ui", "settings" }
local ROWS = {
	{ "codex", "CODEX" },
	{ "codes", "CODES" },
	{ "playtime", "PLAYTIME REWARDS" },
	{ "quests", "QUESTS", "quest" },
}
local WIDTH, HEIGHT, PITCH = 56, 34, 66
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

-- Keep a legible control even in the local place before the art upload.
local function icon(parent: GuiObject, id: string, x: number, size: number)
	local fallback = { calendar = "quest", codex = "locker", codes = "coin", playtime = "level" }
	if id == "gift" and Icons.ids[id] == "" then
		local box = K.box(parent, "Gift", K.VIOLET)
		K.at(box, x - 11, 12, 22, 17)
		K.corner(box, 3)
		K.at(K.box(box, "Lid", K.WHITE), -2, -2, 26, 5)
		K.at(K.box(box, "Ribbon", K.GOLD), 8, -3, 6, 20)
		for _, side in { -1, 1 } do
			local bow = K.box(box, "Bow", K.GOLD)
			K.at(bow, 6 + side * 5, -7, 10, 5)
			bow.Rotation = -side * 30
			K.corner(bow)
		end
	elseif Icons.ids[id] == "" and (id == "hide_ui" or id == "show_ui") then
		local iris = K.box(parent, "Eye", K.WHITE)
		K.at(iris, x - 12, 9, 24, 16)
		K.corner(iris)
		local pupil = K.box(iris, "Iris", K.NAVY)
		K.at(pupil, 7, 3, 10, 10)
		K.corner(pupil)
		if id == "hide_ui" then
			local line = K.box(iris, "Slash", K.WHITE)
			K.at(line, -3, 6, 30, 4)
			K.stroke(line, K.NAVY, 1)
			line.Rotation = 40
		end
	else
		K.icon(parent, if Icons.ids[id] == "" then fallback[id] else id, size, UDim2.new(0, x, 0.5, 0), Vector2.new(0.5, 0.5))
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
	local current: string? = nil
	for i, key in STRIP do
		local pn = K.panel(strip, key, (i - 1) * PITCH, 0, WIDTH, HEIGHT, K.GUN, 17, 6)
		icon(pn.face, key, WIDTH / 2, 32)
		local hit = K.hit(pn.face, key)
		K.at(hit, 0, -4, WIDTH, 44)
		hit.Activated:Connect(function()
			activate(key)
		end)
		buttons[i] = hit
		if key == "calendar" or key == "gift" then
			badges[key] = dot(pn.face, WIDTH - 12, -1)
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

	local restore = K.panel(bar, "Restore", 0, 0, 152, HEIGHT, K.GUN, 17, 6)
	restore.root.AnchorPoint = Vector2.new(1, 0.5)
	restore.root.Position = UDim2.new(1, -12, 0.5, 0)
	icon(restore.face, "show_ui", 23, 30)
	local hint = K.text(restore.face, "Shortcut", K.HEAVY, 14, K.WHITE)
	K.at(hint, 39, 0, 105, HEIGHT)
	local function updateHint()
		hint.Text = if Controls.touch() then "SHOW UI" else ("[%s] SHOW UI"):format(Controls.label("Menu"))
	end
	updateHint()
	Controls.onChanged(updateHint)
	local back = K.hit(restore.face, "ShowUI")
	K.at(back, 0, -4, 152, 44)
	back.Activated:Connect(function()
		activate("show_ui")
	end)
	restore.root.Visible = false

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
		icon(f, row[3] or key, 26, 40)
		local label = K.text(f, "Label", K.HEAVY, 16, K.WHITE)
		K.at(label, 54, 0, w - 62, 52)
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.Text = title
		if key == "playtime" then
			badges.playtime = dot(f, 35, 6)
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
		current = if key == "calendar" or key == "settings" or key == "gift" then key else nil
		for _, row in ROWS do
			if row[1] == key then
				current = "gift"
			end
		end
		for _, paint in paints do
			paint(false)
		end
	end
	local function badge(calendar: boolean, playtime: boolean)
		badges.calendar.Visible = calendar
		badges.gift.Visible, badges.playtime.Visible = playtime, playtime
	end

	return { gui = bar, buttons = buttons, drop = drop.root, firstRow = rows[1], show = show, badge = badge }
end

return TopBar
