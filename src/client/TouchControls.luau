--!strict
-- The action buttons on touch screens: SWING (BASH while you carry), PARRY, your ability and SKID, in an arc round
-- Roblox's jump button, with the same colours, icons, cooldowns, charges and padlocks as the desktop HUD tiles.
-- They replace ContextActionService's own buttons, which are placed inside a small fixed frame: on phones that put
-- PARRY below the bottom of the screen and the ability on top of JUMP. Input.luau says what a press does
-- (TouchControls.onPress); Hud.luau passes the view every frame (TouchControls.update).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local C = require(ReplicatedStorage:WaitForChild("Shared").Config).Touch
local HudView = require(script.Parent.HudView)
local K = require(script.Parent.CoreKit)
local Icons = require(script.Parent.Icons)
local Screen = require(script.Parent.Screen)

local TouchControls = {}

type Button = {
	id: string,
	holder: Frame,
	scale: UIScale,
	face: TextButton,
	stroke: UIStroke,
	icon: ImageLabel?,
	verb: TextLabel,
	secs: TextLabel,
	cover: Frame,
	wipe: UIGradient,
	lock: ImageLabel,
	count: Frame,
	countText: TextLabel,
	look: string, -- the last look drawn: nothing is repainted while it stays the same
	wiped: number,
	pressedAt: number,
	touch: InputObject?,
}

local buttons: { [string]: Button } = {}
local presses: { [string]: (Enum.UserInputState, InputObject) -> () } = {}
local gui: ScreenGui? = nil
local placedFor, placeAt = "", 0

-- `fn` runs on each touch and release of button `id` ("Swing", "Parry", "Dash" or "Skid").
function TouchControls.onPress(id: string, fn: (Enum.UserInputState, InputObject) -> ())
	presses[id] = fn
end

-- Button `id` on screen, for something to point at it.
function TouchControls.button(id: string): GuiObject?
	local b = buttons[id]
	return b and b.holder
end

local function circle(parent: Instance, name: string, color: Color3): Frame
	local f = K.box(parent, name, color)
	f.Size = UDim2.fromScale(1, 1)
	K.corner(f)
	return f
end

local function build(parent: Instance, id: string, size: number): Button
	local holder = K.box(parent, id)
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Size = UDim2.fromOffset(size, size)
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	local lip = circle(holder, "Lip", K.NAVY)
	lip.Position = UDim2.fromOffset(0, K.LIP - 1)
	K.stroke(lip, K.NAVY, K.INK)
	local face = Instance.new("TextButton")
	face.Name = "Face"
	face.Text = ""
	face.AutoButtonColor = false
	face.BorderSizePixel = 0
	face.Size = UDim2.fromScale(1, 1)
	face.Selectable = false -- a gamepad never needs to land on these
	face.Parent = holder
	K.corner(face)
	local stroke = K.stroke(face, K.NAVY, K.INK)
	local shine = Instance.new("UIGradient") -- the Core Plate highlight band
	shine.Rotation = 90
	shine.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.44, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.441, Color3.fromRGB(214, 218, 226)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(214, 218, 226)),
	})
	shine.Parent = face

	local icon: ImageLabel? = nil
	if id == "Skid" then -- three speed lines
		for i, line in { { -7, 0.44 }, { 0, 0.56 }, { 7, 0.36 } } do
			local bar = K.box(face, "Line" .. i, K.WHITE)
			bar.AnchorPoint = Vector2.new(0.5, 0.5)
			bar.Position = UDim2.new(0.5, 0, 0.4, line[1] * size / 62)
			bar.Size = UDim2.new(line[2], 0, 0, 4)
			bar.Rotation = -14
			bar.ZIndex = 2
			K.corner(bar, 2)
			K.stroke(bar, K.NAVY, 1.5)
		end
	else
		local im = Icons.image(face, string.lower(id), 1)
		im.AnchorPoint = Vector2.new(0.5, 0.5)
		im.Position = UDim2.fromScale(0.5, 0.42)
		im.Size = UDim2.fromScale(0.62, 0.62)
		im.ZIndex = 2
		icon = im
	end
	-- Cooling down: a dark cover that drains from the top, with the seconds on it.
	local cover = circle(face, "Cover", K.NAVY)
	cover.ZIndex = 3
	cover.Visible = false
	local wipe = Instance.new("UIGradient")
	wipe.Rotation = 90
	wipe.Parent = cover
	local verb = K.text(face, "Verb", K.HEAVY, 11, K.WHITE, 2)
	verb.Position = UDim2.fromScale(0, 0.7)
	verb.Size = UDim2.fromScale(1, 0.2)
	verb.ZIndex = 4
	local secs = K.text(face, "Secs", K.ROUND, 22, K.WHITE, 2.5)
	secs.Position = UDim2.fromScale(0, 0.2)
	secs.Size = UDim2.fromScale(1, 0.46)
	secs.ZIndex = 5
	secs.Visible = false
	local lock = Icons.image(face, "lock", 1)
	lock.AnchorPoint = Vector2.new(0.5, 0.5)
	lock.Position = UDim2.fromScale(0.5, 0.4)
	lock.Size = UDim2.fromScale(0.46, 0.46)
	lock.ZIndex = 5
	lock.Visible = false
	local count = K.box(holder, "Charges", K.WHITE)
	count.AnchorPoint = Vector2.new(0.5, 0.5)
	count.Position = UDim2.fromScale(0.88, 0.14)
	count.Size = UDim2.fromOffset(22, 22)
	count.ZIndex = 6
	count.Visible = false
	K.corner(count)
	K.stroke(count, K.NAVY, 2)
	local countText = K.text(count, "Text", K.HEAVY, 14, K.NAVY)
	countText.ZIndex = 6

	local b: Button = {
		id = id, holder = holder, scale = scale, face = face, stroke = stroke, icon = icon, verb = verb, secs = secs,
		cover = cover, wipe = wipe, lock = lock, count = count, countText = countText, look = "", wiped = -1,
		pressedAt = -1, touch = nil,
	}
	face.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if b.touch or (kind ~= Enum.UserInputType.Touch and kind ~= Enum.UserInputType.MouseButton1) then
			return -- one finger per button (a mouse only in Studio's phone view)
		end
		b.touch, b.pressedAt = input, os.clock()
		if presses[id] then
			presses[id](Enum.UserInputState.Begin, input)
		end
	end)
	face.InputEnded:Connect(function(input)
		if b.touch == input then
			b.touch = nil
			if presses[id] then
				presses[id](Enum.UserInputState.End, input)
			end
		end
	end)
	return b
end

function TouchControls.mount()
	local g = Instance.new("ScreenGui")
	g.Name = "BombRushTouch"
	g.ResetOnSpawn = false
	g.DisplayOrder = 2
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.Enabled = false
	g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = g
	for id, spec in C.Buttons do
		buttons[id] = build(g, id, spec.size)
	end
end

-- Round Roblox's own jump button (it is bigger on tablets), or where it will be until it exists. Checked twice a
-- second, not every frame: asking where a button is makes Roblox lay the screen out on the spot.
local function place(g: ScreenGui)
	local size = Screen.size(g)
	local small = math.min(size.X, size.Y) <= 500
	local jump = if small then 70 else 120
	local x = size.X - jump + 10
	local y = size.Y - (if small then jump / 2 + 20 else jump * 1.25)
	local touchGui = Players.LocalPlayer.PlayerGui:FindFirstChild("TouchGui")
	local real = touchGui and touchGui:FindFirstChild("JumpButton", true)
	if real and real:IsA("GuiObject") and real.AbsoluteSize.X > 0 then
		local centre = real.AbsolutePosition + real.AbsoluteSize / 2 - g.AbsolutePosition
		jump, x, y = real.AbsoluteSize.X, centre.X, centre.Y
	end
	local key = ("%d %d %d %d %d"):format(size.X, size.Y, jump, x, y)
	if key == placedFor then
		return
	end
	placedFor = key
	local k = math.clamp(jump / 70, 1, C.MaxScale)
	-- Bigger buttons round a bigger jump button: push the arc out by what the jump button grew.
	for id, b in buttons do
		local spec = C.Buttons[id]
		local at = Vector2.new(spec.x, spec.y)
		local reach = at.Magnitude * k + math.max(0, jump / 2 - 35 * k)
		local p = at.Unit * reach
		local size1 = spec.size * k
		local half = size1 / 2 + C.Margin
		b.holder.Size = UDim2.fromOffset(size1, size1)
		b.verb.TextSize, b.secs.TextSize = math.floor(size1 * 0.18), math.floor(size1 * 0.36)
		b.holder.Position = UDim2.fromOffset(
			math.clamp(x + p.X, half, size.X - half),
			math.clamp(y + p.Y, half, size.Y - half)
		)
	end
end

local ICONS: { [string]: string } = { SWING = "swing", BASH = "bash", PARRY = "parry" }

local function draw(b: Button, a: HudView.Ability, sliding: boolean, now: number)
	local st = a.state
	local cooling = st == "cooldown" or st == "missed" or st == "recovering"
	local blocked = st == "locked" or st == "off"
	local bash = a.title == "BASH"
	local look = ("%s|%s|%s|%s"):format(st, a.title, tostring(a.charges), tostring(sliding))
	if look ~= b.look then
		b.look = look
		b.face.BackgroundColor3 = if blocked then K.LOCKED
			elseif sliding or bash then K.GOLD
			elseif b.id == "Skid" then K.STEEL
			else K.BLUE
		b.face.BackgroundTransparency = if blocked then 0.35 else C.SeeThrough
		b.stroke.Color = if sliding then K.WHITE else K.NAVY
		b.verb.Text = if st == "missed" then "MISSED" else a.title
		b.verb.TextColor3 = if st == "missed" then K.RED elseif blocked then K.DIM else K.WHITE
		b.cover.Visible, b.secs.Visible = cooling, cooling
		b.secs.TextColor3 = if st == "missed" then K.RED elseif st == "recovering" then K.ORANGE else K.WHITE
		b.lock.Visible = blocked
		b.count.Visible = a.charges ~= nil
		b.countText.Text = tostring(a.charges or "")
		local icon = b.icon
		if icon then
			icon.Image = Icons.ids[ICONS[a.title] or string.lower(a.title)] or Icons.ids[string.lower(b.id)] or ""
			icon.ImageTransparency = if blocked then 0.6 else 0
		end
	end
	if cooling then
		b.secs.Text = ("%.1f"):format(a.left)
		-- In steps of 1/40: the gradient is only rebuilt when the edge has visibly moved.
		local done = math.floor(math.clamp(1 - a.left / math.max(a.total, 0.05), 0.002, 0.997) * 40) / 40
		if done ~= b.wiped then
			b.wiped = done
			local at = math.clamp(done, 0.002, 0.997)
			b.wipe.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(at, 1),
				NumberSequenceKeypoint.new(at + 0.001, 0.3),
				NumberSequenceKeypoint.new(1, 0.3),
			})
		end
	end
	-- A press dips the button, and it springs back.
	local since = now - b.pressedAt
	local dip = if b.touch then 1 else math.clamp(1 - since / C.PressTime, 0, 1)
	b.scale.Scale = 1 - C.PressDip * dip
end

-- `shown`: in play, alive and with nothing over the play area.
function TouchControls.update(shown: boolean, abilities: { HudView.Ability }, sliding: boolean)
	local g = gui
	if not g then
		return
	end
	if g.Enabled ~= shown then
		g.Enabled = shown
		if not shown then -- a finger still down when they go never sends its release
			for _, b in buttons do
				b.touch = nil
			end
		end
	end
	if not shown then
		return
	end
	local now = os.clock()
	if now >= placeAt then
		placeAt = now + 0.5
		place(g)
	end
	for _, a in abilities do
		local b = buttons[a.id]
		if b then
			draw(b, a, sliding and a.id == "Skid", now)
		end
	end
end

return TouchControls
