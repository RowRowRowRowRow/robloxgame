--!strict
-- Two draw-only skins. Each constructor returns a painter over its mounted instances.
local GuiService = game:GetService("GuiService")
local Workspace = game:GetService("Workspace")
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config)
local HudView = require(script.Parent.HudView)
local K = require(script.Parent.ConceptKit)
local P = Config.Palette
local ink, paper, gold = P.Gunmetal, P.WarmWhite, P.CoreGold
local box, label = K.box, K.label

local function scorePlate(parent: Frame, workshop: boolean, right: boolean)
	local slot = box(parent, "Side", 0, 0, 150, 48)
	local face, paint
	if workshop then
		face = K.plate(slot, 3, 0, 144, 48)
		local trim = box(face, "Trim", 16, 2, 112, 4, paper)
		paint = function(c: Color3)
			trim.BackgroundColor3 = c
		end
	else
		face, paint = K.ribbon(slot, 0, 0, 150, 48, paper)
		for i = 0, 1 do
			local stripe = box(face, "Stripe", (if right then 130 else 10) + i * 5, 5, 3, 38, ink)
			stripe.Rotation = 14
			stripe.BackgroundTransparency = 0.55
		end
	end
	local name = label(face, if right then 55 else 21, 6, 74, 36, if workshop then K.black else K.bold, 15, paper, "")
	local points = label(face, if right then 12 else 95, 1, 42, 45, if workshop then K.round else K.italic, 36, paper, "")
	local mine = box(face, "Mine", if right then 62 else 28, 39, 60, 3, paper)
	return function(s: HudView.Score?, y: number, caption: string?)
		slot.Visible = s ~= nil
		if not s then return end
		slot.Position = UDim2.fromOffset(if right then 242 else 0, y)
		paint(s.color)
		name.Text = caption or string.upper(s.label)
		name.TextColor3 = if workshop then s.color else ink
		points.TextColor3 = if workshop then paper else ink
		points.Text = tostring(s.score)
		mine.Visible = s.mine
	end
end

local function scoreboard(gui: ScreenGui, root: Frame, workshop: boolean)
	local top = box(root, "Standings", 0, 0, 392, 132)
	local scale = K.scale(top, 0)
	local slots = {}
	for i = 1, 4 do
		slots[i] = scorePlate(top, workshop, i % 2 == 0)
	end
	local clock = if workshop then K.plate(top, 154, 0, 84, 54) else K.ribbon(top, 138, 0, 116, 54, ink)
	clock.ZIndex = 2
	local time = label(clock, 5, 3, if workshop then 74 else 106, 46, if workshop then K.round else K.italic, 30, paper, "")
	local chip = if workshop then K.plate(top, 51, 0, 290, 30) else K.ribbon(top, 51, 0, 290, 30, ink)
	local message = label(chip, 13, 2, 264, 25, K.bold, 15, gold, "")
	return function(v: HudView.View)
		top.Visible = v.active
		if not v.active then return end
		K.place(gui, top, scale, 392)
		local four = not v.ffa and #v.scores > 2
		local a: HudView.Score? = v.scores[1]
		local b: HudView.Score? = v.scores[2]
		local tag: string? = nil
		if v.ffa then
			local me: HudView.Score? = nil
			local leader: HudView.Score? = nil
			local nextBest: HudView.Score? = nil
			for _, s in v.scores do
				if s.mine then
					me = s
				elseif not leader or s.score > leader.score then
					nextBest, leader = leader, s
				elseif not nextBest or s.score > nextBest.score then
					nextBest = s
				end
			end
			a, b = me or leader, if me then leader else nextBest
			if me and leader then
				tag = if me.score == leader.score then "TIED" elseif me.score > leader.score then "NEXT" else "LEADER"
			end
		end
		slots[1](a, 0, if v.ffa and a and a.mine then "YOU" else nil)
		slots[2](b, 0, tag)
		slots[3](if four then v.scores[3] else nil, 50, nil)
		slots[4](if four then v.scores[4] else nil, 50, nil)
		clock.Position = UDim2.fromOffset(if workshop then 154 else 138, if four then 22 else 0)
		time.Text = if v.suddenDeath then "SUDDEN\nDEATH" else v.clock
		time.TextColor3 = if v.suddenDeath then gold else paper
		chip.Position = UDim2.fromOffset(51, if four then 101 else 57)
		local f = v.fuse
		local who = v.possession
		local urgent = f ~= nil and f.left <= f.duration / 4
		local suffix = if f then ("  /  %s%.1fs"):format(if urgent then "! " else "", f.left) else ""
		message.TextColor3 = if urgent then P.DangerRed else gold
		message.Text = if who == "you" then (if v.ffa then "TAKE THE CORE TO ANY GOAL" else "SCORE IN AN ENEMY RING")
			elseif who == "loose" then "LOOSE   II   PAUSED" .. suffix
			elseif who == "centre" then "GRAB THE CORE"
			elseif who == "team" or who == "enemy" then string.upper(who) .. "  /  " .. (v.carrierName or "CARRIER") .. suffix
			else v.hint
		chip.Visible = message.Text ~= ""
	end
end

local function fuseGauge(parent: Frame, workshop: boolean)
	local gauge = box(parent, "Fuse", 0, 0, if workshop then 242 else 104, if workshop then 70 else 104)
	local cells = {}
	local digits
	if workshop then
		local casing = K.plate(gauge, 0, 0, 242, 70)
		digits = label(casing, 8, 6, 86, 56, K.round, 36, gold, "")
		label(casing, 97, 8, 126, 18, K.black, 13, paper, "CORE FUSE")
		for i = 1, 12 do
			cells[i] = box(casing, "Cell", 95 + (i - 1) * 11, 30, 9, 27, gold)
		end
	else
		K.dot(gauge, 0, 0, 104, ink)
		K.dot(gauge, 14, 14, 76, K.steel)
		K.dot(gauge, 16, 16, 72, ink)
		for i = 1, 32 do
			local theta = (i - 0.5) * math.pi / 16
			local tick = box(gauge, "Segment", 49 + 44 * math.sin(theta), 48 - 44 * math.cos(theta), 6, 8, gold)
			tick.Rotation = math.deg(theta)
			cells[i] = tick
		end
		label(gauge, 22, 23, 60, 17, K.bold, 12, paper, "FUSE")
		digits = label(gauge, 18, 37, 68, 39, K.italic, 31, gold, "")
	end
	return function(f: HudView.Fuse?, x: number, y: number)
		gauge.Visible = f ~= nil
		if not f then return end
		gauge.Position = UDim2.fromOffset(x, y)
		local danger = f.left <= f.duration / 4
		local color = if danger then P.DangerRed else gold
		digits.Text = (if danger then "! " else "") .. ("%.1f"):format(f.left)
		digits.TextColor3 = color
		local lit = math.ceil(#cells * f.left / math.max(0.01, f.duration))
		for i, cell in cells do
			cell.BackgroundColor3 = if i <= lit then color else K.steel
		end
	end
end

local function ability(parent: Frame, workshop: boolean, i: number)
	local w = if workshop then 82 else 128
	local x = (i - 1) * (w + 4)
	local tile = if workshop then K.plate(parent, x, 0, w, 82) else K.ribbon(parent, x, 0, w, 66, ink)
	local key = label(tile, 11, 5, w - 22, 17, K.bold, 13, K.muted, "")
	local verb = label(tile, 11, if workshop then 24 else 20, w - 22, 22, K.black, 17, paper, "")
	local state = label(tile, 10, if workshop then 47 else 41, w - 20, 16, K.bold, 12, paper, "")
	local track = box(tile, "Track", if workshop then 9 else 5, if workshop then 69 else 60, w - 20, 4, K.steel)
	local fill = box(track, "Ready", 0, 0, 0, 4, P.Green)
	return function(a: HudView.Ability)
		key.Text = a.key
		verb.Text = a.title
		local ready = a.state == "ready"
		local timed = a.total > 0
		local color = if ready then P.Green elseif timed then P.Blue else K.muted
		state.TextColor3 = color
		verb.TextColor3 = if ready or timed then paper else K.muted
		state.Text = if timed then (if a.state == "missed" then "MISS " elseif a.state == "recovering" then "WAIT " else "") .. ("%.1fs"):format(a.left)
			else string.upper(a.state)
		fill.BackgroundColor3 = color
		fill.Size = UDim2.fromScale(if ready then 1 elseif timed then math.clamp(1 - a.left / a.total, 0, 1) else 0, 1)
	end
end

local function lower(gui: ScreenGui, root: Frame, workshop: boolean)
	local dock = box(root, "Dock", 0, 0, 0, 0)
	local scale = K.scale(dock, 1)
	local keys = box(dock, "Abilities", 0, 0, 0, 0)
	local tiles = {}
	for i = 1, 3 do
		tiles[i] = ability(keys, workshop, i)
	end
	local gauge = fuseGauge(dock, workshop)
	return function(v: HudView.View)
		local size = gui.AbsoluteSize
		keys.Visible = v.showAbilities and not v.touch
		local fuse = if v.carrying then v.fuse else nil
		local width = if workshop then (if keys.Visible and fuse then 508 else 254) else 392
		scale.Scale = math.min(math.clamp(size.Y / 780, 0.7, 1.15), size.X / (width + 20))
		dock.Position = UDim2.new(0.5, 0, 1, -12)
		keys.Position = if workshop then UDim2.fromOffset(if fuse then -254 else -127, -82) else UDim2.fromOffset(-196, -66)
		if keys.Visible then
			for i, a in v.abilities do
				tiles[i](a)
			end
		end
		if workshop then
			gauge(fuse, if keys.Visible then 12 else -121, -76)
		else
			gauge(fuse, -52, if keys.Visible then -178 else -104)
		end
	end
end

local function markers(gui: ScreenGui, root: Frame, workshop: boolean)
	local tags = {}
	for i = 1, 4 do
		local tag = if workshop then K.plate(root, 0, 0, 80, 26) else K.ribbon(root, 0, 0, 80, 26, ink)
		label(tag, 9, 0, 62, 25, if workshop then K.black else K.italic, 15, gold, "SCORE")
		for _, dir in { -1, 1 } do
			box(tag, "Pointer", 38 + dir * 5, 27, 4, 14, gold).Rotation = dir * 50
		end
		tags[i] = tag
	end
	return function(v: HudView.View)
		local camera = Workspace.CurrentCamera
		local inset = GuiService:GetGuiInset()
		for i, tag in tags do
			tag.Visible = false
			local goal = v.goals[i]
			if goal and camera and v.active and v.carrying then
				local p, seen = camera:WorldToViewportPoint(goal + Vector3.new(0, 7, 0))
				local y = p.Y - inset.Y
				if seen and y > 115 and y < gui.AbsoluteSize.Y - 50 then
					tag.Visible = true
					tag.Position = UDim2.fromOffset(p.X - inset.X - 40, y - 40)
				end
			end
		end
	end
end

local function skin(workshop: boolean)
	local root: Frame
	local painters: { (HudView.View) -> () } = {}
	return {
		mount = function(gui: ScreenGui)
			root = box(gui, if workshop then "CoreWorkshop" else "CircuitBroadcast", 0, 0, 0, 0)
			root.Size = UDim2.fromScale(1, 1)
			root.Visible = false
			painters = { scoreboard(gui, root, workshop), lower(gui, root, workshop), markers(gui, root, workshop) }
		end,
		setVisible = function(on: boolean)
			root.Visible = on
		end,
		update = function(v: HudView.View)
			for _, draw in painters do
				draw(v)
			end
		end,
	}
end

return { codexA = skin(false), codexB = skin(true) }
