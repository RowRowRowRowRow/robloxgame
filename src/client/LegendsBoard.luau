--!strict
-- The RUSH LEGENDS board in the lobby: K.O.s, wins and level, each its own list of up to Config.Lifetime.BoardTop
-- players with BoardRows on the screen at once. Scroll a list with the mouse wheel or a swipe, or look at it and
-- press the D-pad. The server only shares the lists, as attributes on the board's part (server/PlayerStats): a
-- SurfaceGui gets input only from inside PlayerGui, and this way everyone scrolls their own copy.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)
local Controls = require(script.Parent.Controls)
local State = require(script.Parent.State)

local L = Config.Lifetime
local B = L.Board
local P = Config.Palette

local PPS = 40 -- canvas pixels per stud
local W, H = B.Size.X * PPS, B.Size.Y * PPS
local BAR = 10 -- the scroll bar's width, in canvas pixels
local PAGE = TweenInfo.new(B.PageTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local FLICK = TweenInfo.new(B.FlickTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local COLUMNS = { { field = "kos", title = "K.O.s" }, { field = "wins", title = "WINS" }, { field = "level", title = "LEVEL" } }

type Slot = { row: Frame, name: TextLabel, value: TextLabel }
-- slots: just enough rows to fill the window, reused as the list scrolls (300 rows of labels would be a lot for
-- a phone). glide: the last scroll animation, ending at `glideEnd`. x, y, w, h: its place on the canvas, in pixels.
type List = { frame: ScrollingFrame, slots: { Slot }, rowHeight: number, entries: { { any } }, glide: Tween?, glideEnd: number,
	x: number, y: number, w: number, h: number }
type Drag = { list: List, input: InputObject, fingerAt: number, listAt: number, last: number, lastTime: number, speed: number }

local Board = {}

local function text(parent: Instance, font: Enum.Font, color: Color3, align: Enum.TextXAlignment): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font, l.TextColor3, l.TextXAlignment = font, color, align
	l.Text = ""
	l.Parent = parent
	return l
end

-- Put the entries now in the window on the slots: entry i always sits on the same slot, so a scroll by one row
-- moves one slot.
local function draw(list: List)
	local n = #list.slots
	local first = math.max(0, math.floor(list.frame.CanvasPosition.Y / list.rowHeight))
	for i = first + 1, first + n do
		local slot = list.slots[(i - 1) % n + 1]
		local entry = list.entries[i]
		slot.row.Visible = entry ~= nil
		if entry then
			slot.row.Position = UDim2.fromOffset(0, (i - 1) * list.rowHeight)
			slot.name.Text = ("%d. %s"):format(i, tostring(entry[1]))
			slot.value.Text = tostring(entry[2])
		end
	end
end

local function fill(list: List, json: any)
	local ok, entries = pcall(function()
		return HttpService:JSONDecode(json)
	end)
	list.entries = if ok and type(entries) == "table" then entries else {}
	list.frame.CanvasSize = UDim2.fromOffset(0, #list.entries * list.rowHeight)
	draw(list)
end

local function buildList(gui: SurfaceGui, field: string, title: string): List
	local z = (B.Zones :: any)[field]
	local w, h = z[3] * W, z[4] * H
	local column = Instance.new("Frame")
	column.Name = field
	column.BackgroundTransparency = 1
	column.Position, column.Size = UDim2.fromOffset(z[1] * W, z[2] * H), UDim2.fromOffset(w, h)
	column.Parent = gui
	local head = text(column, Enum.Font.FredokaOne, P.CoreGold, Enum.TextXAlignment.Center)
	head.TextScaled = true
	head.Size = UDim2.fromScale(1, B.Title * 0.94)
	head.Text = title

	local rowHeight = h * (1 - B.Title) / L.BoardRows
	local frame = Instance.new("ScrollingFrame")
	frame.Name = "List"
	frame.BackgroundTransparency, frame.BorderSizePixel = 1, 0
	frame.Position, frame.Size = UDim2.fromOffset(0, h * B.Title), UDim2.fromOffset(w, h * (1 - B.Title))
	frame.CanvasSize = UDim2.new()
	frame.ScrollingDirection = Enum.ScrollingDirection.Y
	frame.ScrollBarThickness, frame.ScrollBarImageColor3 = BAR, P.CoreGold
	frame.Selectable = false -- a menu's gamepad highlight must not land here
	frame.Parent = column
	local slots: { Slot } = {}
	for i = 1, L.BoardRows + 1 do -- one more than fits: halfway through a scroll both ends show a part of a row
		local row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, -BAR - 6, 0, rowHeight)
		row.Visible = false
		row.Parent = frame
		-- Rank and name on the left (cut short if too long), the count on the right, all at one text size.
		local name = text(row, Enum.Font.GothamBold, P.WarmWhite, Enum.TextXAlignment.Left)
		name.Size = UDim2.fromScale(0.74, 1)
		local value = text(row, Enum.Font.GothamBold, P.CoreGold, Enum.TextXAlignment.Right)
		value.Position, value.Size = UDim2.fromScale(0.74, 0), UDim2.fromScale(0.26, 1)
		for _, l in { name, value } do
			l.TextSize = math.floor(rowHeight * 0.66)
			l.TextTruncate = Enum.TextTruncate.AtEnd
		end
		slots[i] = { row = row, name = name, value = value }
	end
	local list: List = { frame = frame, slots = slots, rowHeight = rowHeight, entries = {}, glide = nil, glideEnd = 0,
		x = z[1] * W, y = z[2] * H + h * B.Title, w = w, h = h * (1 - B.Title) }
	frame:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		draw(list)
	end)
	return list
end

-- The furthest a list scrolls, in canvas pixels.
local function reach(list: List): number
	return math.max(0, (#list.entries - L.BoardRows) * list.rowHeight)
end

local function halt(list: List)
	if list.glide then
		list.glide:Cancel()
		list.glide = nil
	end
end

local function glideTo(list: List, y: number, info: TweenInfo)
	halt(list)
	list.glideEnd = math.clamp(y, 0, reach(list))
	local tween = TweenService:Create(list.frame, info, { CanvasPosition = Vector2.new(0, list.glideEnd) })
	list.glide = tween
	tween:Play()
end

-- Where a ray from the camera meets the board's canvas, in pixels (beyond its edges too, so a swipe may run off it).
local function canvasPoint(part: BasePart, ray: Ray): Vector2?
	local from = part.CFrame:PointToObjectSpace(ray.Origin)
	local along = part.CFrame:VectorToObjectSpace(ray.Direction)
	local t = (-part.Size.Z / 2 - from.Z) / along.Z
	if along.Z <= 0 or t <= 0 then
		return nil -- looking along the board, or at its back
	end
	local hit = from + along * t
	-- The front face is seen from outside, so the canvas runs towards the part's -X.
	return Vector2.new((0.5 - hit.X / B.Size.X) * W, (0.5 - hit.Y / B.Size.Y) * H)
end

local function inRange(part: BasePart, camera: Camera): boolean
	return (camera.CFrame.Position - part.Position).Magnitude <= B.ScrollRange
end

-- The list the middle of the screen points at. Above or below the board counts too: up close, the camera behind you
-- looks at the podiums.
local function lookedAt(part: BasePart, lists: { List }): List?
	local camera = Workspace.CurrentCamera
	if not camera or not inRange(part, camera) then
		return nil
	end
	local middle = camera.ViewportSize / 2
	local at = canvasPoint(part, camera:ViewportPointToRay(middle.X, middle.Y))
	if not at or at.X < 0 or at.X > W or at.Y < -H or at.Y > 2 * H then
		return nil
	end
	local best: List?, bestOff = nil, math.huge
	for _, list in lists do
		local off = math.abs(at.X - list.x - list.w / 2)
		if off < bestOff then
			best, bestOff = list, off
		end
	end
	return best
end

-- One screen of rows down (1) or up (-1), ending on a whole row. Quick presses add up: each counts from where the
-- one before is heading.
local function page(list: List, direction: number)
	local moving = list.glide and list.glide.PlaybackState ~= Enum.PlaybackState.Completed
	local from = if moving then list.glideEnd else list.frame.CanvasPosition.Y
	local row = math.round(from / list.rowHeight) + direction * L.BoardRows
	glideTo(list, row * list.rowHeight, PAGE)
end

-- Swipes. Roblox's thumbstick takes every touch on the left of the screen before a SurfaceGui sees it, so a swipe on
-- the K.O.s list walked you instead. A touch that starts on a list is therefore taken first, and moves it from here.
local function bindSwipes(part: BasePart, lists: { List })
	local drag: Drag? = nil

	local function begin(input: InputObject): boolean
		local camera = Workspace.CurrentCamera
		if drag or not camera or not inRange(part, camera) then
			return false
		end
		local ray = camera:ScreenPointToRay(input.Position.X, input.Position.Y)
		local at = canvasPoint(part, ray)
		if not at then
			return false
		end
		for _, list in lists do
			if at.X >= list.x and at.X <= list.x + list.w and at.Y >= list.y and at.Y <= list.y + list.h then
				local hit = Workspace:Raycast(ray.Origin, ray.Direction * B.ScrollRange * 2)
				if not hit or hit.Instance ~= part or reach(list) == 0 then
					return false -- something stands in front, or there is nothing to scroll: leave it to the thumbstick
				end
				halt(list)
				drag = { list = list, input = input, fingerAt = at.Y, listAt = list.frame.CanvasPosition.Y, last = at.Y, lastTime = os.clock(), speed = 0 }
				return true
			end
		end
		return false
	end

	local function move(d: Drag)
		local camera = Workspace.CurrentCamera
		local at = camera and canvasPoint(part, camera:ScreenPointToRay(d.input.Position.X, d.input.Position.Y))
		if not at then
			return
		end
		local now = os.clock()
		local dt = now - d.lastTime
		if dt > 0 then
			d.speed += ((d.last - at.Y) / dt - d.speed) * 0.5 -- smoothed: single steps are uneven
			d.last, d.lastTime = at.Y, now
		end
		d.list.frame.CanvasPosition = Vector2.new(0, math.clamp(d.listAt + d.fingerAt - at.Y, 0, reach(d.list)))
	end

	ContextActionService:BindActionAtPriority("BR_BoardSwipe", function(_, state: Enum.UserInputState, input: InputObject)
		if state == Enum.UserInputState.Begin then
			return if begin(input) then Enum.ContextActionResult.Sink else Enum.ContextActionResult.Pass
		end
		if state == Enum.UserInputState.Cancel then
			drag = nil -- another action took over; this comes with a different InputObject than the swipe's
			return Enum.ContextActionResult.Pass
		end
		local d = drag
		if not d or d.input ~= input then
			return Enum.ContextActionResult.Pass
		end
		if state == Enum.UserInputState.Change then
			move(d)
		else
			drag = nil
			if os.clock() - d.lastTime < B.FlickRest then
				-- Quad Out starts at twice its average speed: this far, it carries on at the finger's.
				glideTo(d.list, d.list.frame.CanvasPosition.Y + d.speed * FLICK.Time / 2, FLICK)
			end
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 1, Enum.UserInputType.Touch)
end

local function build(part: BasePart)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "BR_LegendsBoard"
	gui.Adornee, gui.Face = part, Enum.NormalId.Front
	gui.SizingMode, gui.PixelsPerStud = Enum.SurfaceGuiSizingMode.PixelsPerStud, PPS
	gui.LightInfluence, gui.Brightness = 0, 1.4
	gui.ResetOnSpawn = false
	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3, back.BorderSizePixel = P.Gunmetal:Lerp(Color3.new(0, 0, 0), 0.35), 0
	back.ZIndex = 0
	back.Parent = gui
	local z = B.Zones.note
	local note = text(gui, Enum.Font.Gotham, P.WarmWhite, Enum.TextXAlignment.Center)
	note.TextScaled = true
	note.Position, note.Size = UDim2.fromScale(z[1], z[2]), UDim2.fromScale(z[3], z[4])

	local lists: { List } = {}
	local function caption()
		local more = false
		for _, list in lists do
			more = more or #list.entries > L.BoardRows
		end
		note.Text = if part:GetAttribute("BR_Global") == false then "This server only  ·  lifetime stats offline"
			elseif not more then "All-time leaders"
			else ("All-time top %d  ·  %s"):format(L.BoardTop, if Controls.gamepad() then "Look at a list and press D-pad up or down"
				elseif Controls.touch() then "Swipe a list to see more"
				else "Scroll a list to see more")
	end
	for i, col in COLUMNS do
		local list = buildList(gui, col.field, col.title)
		lists[i] = list
		local key = "BR_Rows_" .. col.field
		part:GetAttributeChangedSignal(key):Connect(function()
			fill(list, part:GetAttribute(key))
			caption()
		end)
		fill(list, part:GetAttribute(key))
	end
	part:GetAttributeChangedSignal("BR_Global"):Connect(caption)
	Controls.onChanged(function()
		task.defer(caption) -- once Controls has read the new device itself
	end)
	caption()
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	bindSwipes(part, lists)

	UserInputService.InputBegan:Connect(function(input)
		local direction = if input.KeyCode == Enum.KeyCode.DPadDown then 1 elseif input.KeyCode == Enum.KeyCode.DPadUp then -1 else 0
		if direction == 0 or not Controls.gamepad() or State.menuOpen or State.voteOpen or GuiService.SelectedObject then
			return -- the D-pad is moving a highlight, or picking a vote
		end
		local list = lookedAt(part, lists)
		if list then
			page(list, direction)
		end
	end)
end

function Board.start()
	task.spawn(function()
		-- The server adds it a while after the lobby itself; with a time limit the wait logs no warning.
		local part = Workspace:WaitForChild("Lobby"):WaitForChild("LegendsBoard", 120)
		if part then
			build(part :: BasePart)
		end
	end)
end

return Board
