--!strict
-- Concept C. All coordinates are local design pixels, scaled as a group at each anchor.
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config)
local HudView = require(script.Parent.HudView)
local ChatClear = require(script.Parent.ChatClear)
local GuiService = game:GetService("GuiService")

local HudCodex = {}
local P = Config.Palette
local WHITE, CYAN, METAL = P.WarmWhite, P.Blue, P.Gunmetal
local NAVY = Color3.fromRGB(21, 27, 37)
local STEEL = Color3.fromRGB(65, 75, 91)
local YELLOW = Color3.fromRGB(255, 212, 71)
local RED = Color3.fromRGB(255, 65, 77)
local CENTER = Vector2.new(0.5, 0.5)
local offset = UDim2.fromOffset

local function box(parent: Instance, name: string, x: number, y: number, w: number, h: number, color: Color3?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Position = offset(x, y)
	f.Size = offset(w, h)
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color or NAVY
	f.BackgroundTransparency = if color then 0 else 1
	f.Parent = parent
	return f
end

local function round(f: Frame)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = f
end

local function label(parent: Instance, name: string, x: number, y: number, w: number, h: number, color: Color3, small: boolean?): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.Position = offset(x, y)
	t.Size = offset(w, h)
	t.BackgroundTransparency = 1
	t.Font = if small then Enum.Font.GothamBold else Enum.Font.RobotoCondensed
	if not small then
		local face = t.FontFace
		face.Weight = Enum.FontWeight.Bold
		face.Style = Enum.FontStyle.Italic
		t.FontFace = face
		t.TextStrokeColor3 = color
		t.TextStrokeTransparency = 0.65
	end
	t.TextScaled = true
	t.TextColor3 = color
	t.Text = ""
	t.Parent = parent
	return t
end

-- Keep the full ribbon as the coordinate space for labels and cooldown clipping.
local function plate(parent: Instance, x: number, y: number, width: number, height: number, cut: number, color: Color3): (Frame, (Color3, number?) -> ())
	local f = box(parent, "Ribbon", x, y, width, height)
	local parts: { Frame } = {}
	local key = NumberSequenceKeypoint.new
	local function piece(start: number, w: number, mask: NumberSequence?)
		local part = box(f, "Panel", start, 0, w, height, color)
		table.insert(parts, part)
		if mask then
			local g = Instance.new("UIGradient")
			g.Rotation = math.deg(math.atan(cut / height))
			g.Transparency = mask
			g.Parent = part
		end
	end

	if width < 2 * cut then
		-- Racing stripes and the solo divider have overlapping cuts. Their
		-- gradient axis exits through the sides, spanning exactly width in X.
		local edge = cut / (2 * width)
		local aa = 0.7 / width
		piece(0, width, NumberSequence.new({
			key(0, 1), key(edge - aa, 1), key(edge + aa, 0),
			key(1 - edge - aa, 0), key(1 - edge + aa, 1), key(1, 1),
		}))
	else
		-- Each cap's diagonal passes through its own gradient midpoint.
		local aa = 0.7 / cut
		local function cap(start: number, a: number, b: number)
			piece(start, cut, NumberSequence.new({
				key(0, a), key(0.5 - aa, a), key(0.5 + aa, b), key(1, b),
			}))
		end
		cap(0, 1, 0)
		piece(cut, width - 2 * cut, nil)
		cap(width - cut, 0, 1)
	end
	return f, function(tint: Color3, transparency: number?)
		for _, part in parts do
			part.BackgroundColor3 = tint
			part.BackgroundTransparency = transparency or 0
		end
	end
end

local function urgency(left: number): Color3
	return if left <= 2 then RED elseif left <= 4 then P.Orange elseif left <= 7 then YELLOW else WHITE
end

local function standings(scores: { HudView.Score }): (string, string)
	local mine: HudView.Score? = nil
	local leader: HudView.Score? = nil
	local tied = 0
	for _, s in scores do
		if s.mine then
			mine = s
		end
		if not leader or s.score > leader.score then
			leader, tied = s, 1
		elseif s.score == leader.score then
			tied += 1
		end
	end
	local personal = if mine then "YOU  " .. mine.score else "FFA"
	if not leader then
		return personal, ""
	elseif tied > 1 then
		local prefix = if mine and mine.score == leader.score then "YOU TIE FOR FIRST" else "TIED FOR FIRST"
		return personal, ("%s  (%d)   %d"):format(prefix, tied, leader.score)
	elseif leader.mine then
		return personal, "YOU LEAD"
	end
	return personal, ("LEADER   %s   %d"):format(leader.label, leader.score)
end

local TOP_W = 720
local function makeTop(gui: ScreenGui, root: Frame)
	local top = box(root, "Scoreboard", 0, 0, TOP_W, 98)
	top.AnchorPoint = Vector2.new(0.5, 0)
	local scale = Instance.new("UIScale", top)
	local teams = box(top, "Teams", 0, 0, TOP_W, 54)
	local stripes: { (Color3, number?) -> () } = {}
	for i = 1, 2 do
		local x = if i == 1 then 0 else 658
		local _, tint = plate(teams, x, 0, 34, 54, 26, CYAN)
		stripes[i] = tint
		plate(teams, x + 14, 0, 34, 54, 26, NAVY)
		plate(teams, x + 28, 0, 34, 54, 26, WHITE)
	end

	local function wing(x: number, width: number, right: boolean)
		local bg, tint = plate(teams, x, 0, width, 54, 26, METAL)
		local compact = width < 200
		local n = if compact then 33 else 56
		local h = if compact then 23 else 38
		local name = label(bg, "Team", if right then 25 + n else 24, (54 - h) / 2, width - 48 - n, h, WHITE)
		local score = label(bg, "Score", if right then 22 else width - 22 - n, 5, n, 44, WHITE)
		for _, t in { name, score } do
			t.TextStrokeColor3 = NAVY
			t.TextStrokeTransparency = 0.38
		end
		return function(s: HudView.Score?)
			bg.Visible = s ~= nil
			if s then
				tint(s.color)
				name.Text = string.upper(s.label)
				score.Text = tostring(s.score)
			end
		end
	end
	local pair = { wing(42, 236, false), wing(442, 236, true) }
	local four = { wing(42, 131, false), wing(147, 131, false), wing(442, 131, true), wing(547, 131, true) }
	local clock = label(plate(teams, 252, 0, 216, 54, 26, NAVY), "Clock", 28, 4, 160, 46, WHITE)

	-- One continuous standings strip in solo play, with the clock on the end.
	local solo = plate(top, 10, 0, 700, 54, 26, NAVY)
	local personal = label(solo, "Personal", 28, 9, 118, 36, P.Violet)
	local leader = label(solo, "Leader", 159, 12, 323, 30, WHITE)
	local soloClock = label(solo, "Clock", 504, 6, 166, 42, WHITE)
	plate(solo, 488, 10, 12, 34, 9, STEEL)

	local chip = plate(top, 180, 61, 360, 35, 16, NAVY)
	local status = label(chip, "Possession", 20, 6, 77, 23, WHITE)
	local carrier = label(chip, "Carrier", 103, 7, 161, 21, WHITE, true)
	local remaining = label(chip, "Remaining", 268, 4, 71, 27, WHITE)
	local pause = box(chip, "Pause", 171, 8, 18, 19)
	box(pause, "Bar", 1, 0, 5, 19, WHITE)
	box(pause, "Bar", 11, 0, 5, 19, WHITE)

	return function(v: HudView.View)
		top.Visible = v.active
		if not v.active then
			return
		end
		ChatClear.place(gui, top, scale, TOP_W, math.floor(gui.AbsoluteSize.Y * 0.02))
		scale.Scale = math.min(scale.Scale, gui.AbsoluteSize.X / (TOP_W + 16), math.max(0.55, gui.AbsoluteSize.Y / 900))
		solo.Visible = v.ffa
		teams.Visible = not v.ffa
		if v.ffa then
			personal.Text, leader.Text = standings(v.scores)
			soloClock.Text = v.clock
		else
			clock.Text = v.clock
			local scores = v.scores
			local compact = #scores > 2
			local swap = #scores == 2 and scores[2].side == "Blue"
			for i, draw in pair do
				draw(if compact then nil else scores[if swap then 3 - i else i])
			end
			for i, draw in four do
				draw(if compact then scores[i] else nil)
			end
			local first, last = scores[1], scores[#scores]
			if first and last then
				stripes[1](if swap then last.color else first.color)
				stripes[2](if swap then first.color else last.color)
			end
		end

		local kind, fuse = v.possession, v.fuse
		local loose = kind == "loose"
		chip.Visible = not v.carrying and (loose or kind == "team" or kind == "enemy")
		if chip.Visible then
			status.Text = string.upper(kind)
			status.TextColor3 = if loose then WHITE elseif kind == "team" then P.Green else P.Orange
			pause.Visible = loose
			carrier.Text = if loose then "" else v.carrierName or ""
			remaining.Text = if fuse then ("%.1fs"):format(fuse.left) else ""
			remaining.TextColor3 = if fuse then urgency(fuse.left) else WHITE
		end
	end
end

local function makeFuse(root: Frame)
	local cluster = box(root, "Fuse", 0, 0, 154, 154)
	cluster.AnchorPoint = CENTER
	local scale = Instance.new("UIScale", cluster)
	local disc = box(cluster, "Disc", 0, 0, 154, 154, NAVY)
	round(disc)

	-- Short overlapping chords follow the circle. Only the boundary chord has
	-- fractional width. The inner disc masks their inside corners.
	local chords: { Frame } = {}
	local steps = 6
	local angle = 26 / steps
	local arc = 2 * 65 * math.tan(math.rad(angle / 2))
	for i = 0, 11 do
		for j = 0, steps - 1 do
			local a = 30 * i + 2 + angle * (j + 0.5)
			local x = 77 + 65 * math.sin(math.rad(a))
			local y = 77 - 65 * math.cos(math.rad(a))
			local track = box(disc, "Track", x, y, arc + 1, 13, STEEL)
			track.AnchorPoint = CENTER
			track.Rotation = a
			table.insert(chords, box(track, "Charge", 0, 0, arc + 1, 13, WHITE))
		end
	end
	round(box(disc, "Dial", 19, 19, 116, 116, NAVY))
	local digits = label(disc, "Seconds", 28, 49, 78, 55, WHITE)
	digits.TextXAlignment = Enum.TextXAlignment.Right
	label(disc, "Unit", 106, 65, 21, 36, WHITE).Text = "s"
	local alert = box(disc, "Critical", 65, 23, 24, 24, RED)
	round(alert)
	label(alert, "Warning", 3, 1, 18, 22, NAVY, true).Text = "!"
	local banner = plate(cluster, -91, 164, 336, 44, 20, NAVY)
	label(banner, "Callout", 24, 4, 288, 36, WHITE).Text = "YOU HAVE THE BOMB"

	local previous = -1
	local previousTint: Color3? = nil
	return function(v: HudView.View, factor: number, bottom: number)
		local fuse = v.fuse
		cluster.Visible = v.carrying and fuse ~= nil
		if not v.carrying or not fuse then
			return
		end
		local left = fuse.left
		alert.Visible = left <= 2
		local pulse = if alert.Visible and not v.reducedMotion and not fuse.paused
			then 0.015 * (1 + math.sin(v.now * 10)) else 0
		scale.Scale = factor * (1 + pulse)
		cluster.Position = UDim2.new(0.5, 0, 1, -bottom)
		digits.Text = ("%.1f"):format(left)
		local tint = urgency(left)
		local charge = math.clamp(left / math.max(fuse.duration, 0.001), 0, 1) * #chords
		if charge == previous and tint == previousTint then
			return
		end
		local recolor = tint ~= previousTint
		local low = if recolor then 1 else math.max(1, math.floor(math.min(previous, charge)) + 1)
		local high = if recolor then #chords else math.ceil(math.max(previous, charge))
		for i = low, high do
			local strip = chords[i]
			local amount = math.clamp(charge - i + 1, 0, 1)
			strip.Visible = amount > 0
			strip.Size = UDim2.fromScale(amount, 1)
			strip.BackgroundColor3 = tint
		end
		previous, previousTint = charge, tint
	end
end

local function stroke(parent: Frame, x: number, y: number, w: number, h: number, rotation: number, color: Color3): Frame
	local line = box(parent, "Stroke", x, y, w, h, color)
	line.AnchorPoint = CENTER
	line.Rotation = rotation
	return line
end

local function makeIcon(parent: Frame, slot: number)
	local icon = box(parent, "Icon", 0, 0, 54, 54)
	local parts: { Frame } = {}
	local function line(x: number, y: number, w: number, h: number, rotation: number)
		table.insert(parts, stroke(icon, x, y, w, h, rotation, NAVY))
	end
	if slot == 1 then
		line(19, 34, 9, 43, 41)
		line(34, 16, 33, 17, 41)
		line(37, 12, 13, 14, 41)
	elseif slot == 2 then
		for _, d in { -1, 1 } do
			line(27 + d * 11, 8, 27, 6, 23 * d)
			line(27 + d * 20, 21, 6, 22, 5 * d)
			line(27 + d * 16, 36, 6, 16, 30 * d)
			line(27 + d * 7, 46, 6, 19, 56 * d)
		end
	else
		for _, x in { 14, 34 } do
			line(x, 18, 11, 29, -40)
			line(x, 36, 11, 29, 40)
		end
	end
	return icon, parts
end

local function makeTile(parent: Frame, slot: number)
	local w = if slot == 2 then 198 else 180
	local tile = box(parent, "Ability" .. slot, (slot - 2) * 162 - w / 2, -104, w, 104)
	local _, tintBase = plate(tile, 0, 0, w, 104, 40, METAL)
	local fill = box(tile, "Recovery", 0, 104, w, 0)
	fill.AnchorPoint = Vector2.new(0, 1)
	fill.ClipsDescendants = true
	local rising = plate(fill, 0, 0, w, 104, 40, STEEL)
	rising.AnchorPoint = Vector2.new(0, 1)
	rising.Position = UDim2.fromScale(0, 1)

	local icon, parts = makeIcon(tile, slot)
	local lock = box(tile, "Locked", w / 2 + 26, 38, 18, 23)
	round(box(lock, "Shackle", 2, 0, 14, 17, WHITE))
	round(box(lock, "Hole", 5, 3, 8, 14, METAL))
	box(lock, "Body", 0, 9, 18, 14, WHITE)
	box(lock, "Keyhole", 8, 13, 3, 6, METAL)
	local title = label(tile, "Action", 24, 65, w - 70, 33, WHITE)
	local key = label(tile, "Binding", w / 2 - 68, 108, 116, 21, WHITE, true)
	key.TextStrokeColor3 = NAVY
	key.TextStrokeTransparency = 0.15
	local timer = label(tile, "RecoveryTime", 41, 8, w - 66, 51, WHITE)

	local last = ""
	return function(a: HudView.Ability)
		local state = a.state
		local cooling = state == "cooldown" or state == "missed" or state == "recovering"
		if cooling then
			fill.Size = UDim2.fromScale(1, math.clamp(1 - a.left / math.max(a.total, 0.001), 0, 1))
			timer.Text = ("%.1fs"):format(a.left)
		end
		title.Text = a.title
		key.Text = a.key
		if last == state then
			return
		end
		last = state
		local ready, locked = state == "ready", state == "locked"
		local ink = if ready then NAVY elseif state == "off" then STEEL else WHITE
		tintBase(if ready then (if slot == 2 then CYAN else WHITE) else METAL,
			if ready then 0 elseif state == "off" then 0.35 else 0.08)
		lock.Visible = locked
		fill.Visible = cooling
		timer.Visible = cooling
		timer.TextColor3 = if state == "missed" then YELLOW else WHITE
		icon.Visible = not cooling
		icon.Position = offset(w / 2 - (if locked then 35 else 20), 8)
		for _, part in parts do
			part.BackgroundColor3 = ink
		end
		title.TextColor3 = ink
		title.TextStrokeColor3 = ink
		key.TextTransparency = if state == "off" then 0.55 else 0
	end
end

local function makeGoals(root: Frame)
	local markers: { Frame } = {}
	local scales: { UIScale } = {}
	-- Hud supplies at most one goal per team, including all four in FFA.
	for i = 1, 4 do
		local marker = box(root, "Goal" .. i, 0, 0, 130, 62)
		marker.AnchorPoint = Vector2.new(0.5, 1)
		local tag = plate(marker, 0, 0, 130, 34, 14, NAVY)
		label(tag, "Score", 17, 2, 96, 30, WHITE).Text = "SCORE"
		stroke(marker, 57, 48, 26, 8, 47, CYAN)
		stroke(marker, 73, 48, 26, 8, -47, CYAN)
		markers[i] = marker
		scales[i] = Instance.new("UIScale", marker)
	end
	return function(v: HudView.View, factor: number)
		local camera = workspace.CurrentCamera
		local inset = GuiService:GetGuiInset()
		for i, marker in markers do
			local goal = v.goals[i]
			if not camera or not v.carrying or not goal then
				marker.Visible = false
				continue
			end
			local p, visible = camera:WorldToViewportPoint(goal + Vector3.new(0, 7, 0))
			local x, y = p.X - inset.X, p.Y - inset.Y
			marker.Visible = visible and p.Z > 0 and y >= 62 * factor
			if marker.Visible then
				x = math.clamp(x, 65 * factor, math.max(65 * factor, root.AbsoluteSize.X - 65 * factor))
				for j = 1, i - 1 do
					local other = markers[j]
					if other.Visible and math.abs(other.Position.X.Offset - x) < 130 * factor
						and math.abs(other.Position.Y.Offset - y) < 62 * factor then
						marker.Visible = false
						break
					end
				end
				marker.Position = offset(x, y)
				scales[i].Scale = factor
			end
		end
	end
end

local container: Frame
local render: (HudView.View) -> ()

function HudCodex.mount(gui: ScreenGui)
	local root = box(gui, "HudCodex", 0, 0, 0, 0)
	root.Size = UDim2.fromScale(1, 1)
	root.Visible = false
	container = root
	local goals = makeGoals(root)
	local top = makeTop(gui, root)
	local fuse = makeFuse(root)
	local row = box(root, "Abilities", 0, 0, 0, 0)
	local scale = Instance.new("UIScale", row)
	local tiles = { makeTile(row, 1), makeTile(row, 2), makeTile(row, 3) }

	render = function(v: HudView.View)
		local screen = root.AbsoluteSize
		local factor = math.min(screen.X / 540, math.clamp(screen.Y / 930, 0.5, 1.2))
		goals(v, factor)
		top(v)
		local margin = math.max(36 * factor, screen.Y * 0.06)
		fuse(v, factor, margin + (if v.showAbilities then 252 else 148) * factor)
		row.Visible = v.showAbilities
		if v.showAbilities then
			row.Position = UDim2.new(0.5, 0, 1, -margin)
			scale.Scale = factor
			for i, draw in tiles do
				draw(v.abilities[i])
			end
		end
	end
end

function HudCodex.setVisible(on: boolean)
	if container.Visible ~= on then
		container.Visible = on
	end
end

function HudCodex.update(view: HudView.View)
	render(view)
end

return HudCodex
