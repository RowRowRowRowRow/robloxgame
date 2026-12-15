--!strict
-- Claude's UI version A, "Toybox": the game's own menu language made chunky. Rounded gunmetal
-- pieces with coloured outlines sit on a darker "lip" so they read like big physical buttons (the
-- tappable-pad feel of Roblox lobbies such as Murder Mystery 2 and Piggy), FredokaOne numbers, a
-- gold core timer, and a mode vote made of big cards with live vote bubbles.
-- Draw-only: Hud.luau feeds `hud.update` a HudView.View, VoteUi feeds `vote` a VoteView.

local GuiService = game:GetService("GuiService")
local Workspace = game:GetService("Workspace")

local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config)
local ChatClear = require(script.Parent.ChatClear)
local HudView = require(script.Parent.HudView)
local K = require(script.Parent.ClaudeKit)

local P = K.P
local GUN, DEEP, STEEL, DIM, WHITE, GOLD, RED = K.GUN, K.DEEP, K.STEEL, K.DIM, K.WHITE, K.GOLD, K.RED

local LIP = 6 -- how far the darker base shows under a raised piece

export type VoteView = {
	left: number,
	counts: { [string]: number },
	mine: string?,
	winner: string?,
	pad: boolean,
	touch: boolean,
	cursor: string,
	practice: boolean,
	canCast: boolean,
	preview: boolean,
}

-- A raised rounded piece: a darker lip with the face on top. Contents go in `face`.
type Raised = { root: Frame, lip: Frame, face: Frame, stroke: UIStroke }
local function raised(parent: Instance, name: string, x: number, y: number, w: number, h: number, r: number, edge: Color3, thickness: number?): Raised
	local root = K.box(parent, name)
	K.at(root, x, y, w, h + LIP)
	local lip = K.box(root, "Lip", edge:Lerp(Color3.new(0, 0, 0), 0.55))
	K.at(lip, 0, LIP, w, h)
	K.corner(lip, r)
	local face = K.box(root, "Face", GUN)
	K.at(face, 0, 0, w, h)
	K.corner(face, r)
	local s = K.stroke(face, edge, thickness or 3)
	return { root = root, lip = lip, face = face, stroke = s }
end

local function paintEdge(r: Raised, edge: Color3)
	r.stroke.Color = edge
	r.lip.BackgroundColor3 = edge:Lerp(Color3.new(0, 0, 0), 0.55)
end

-- HUD ---------------------------------------------------------------------------------------------

type Pill = { r: Raised, name: TextLabel, score: TextLabel, you: Frame }
type Tile = {
	r: Raised,
	scale: UIScale,
	icons: { [string]: Frame },
	ink: { Frame },
	keyCap: Frame,
	key: TextLabel,
	title: TextLabel,
	secs: TextLabel,
	shade: Frame,
	lock: Frame,
	lockBody: Frame,
	lockStroke: UIStroke,
	last: string,
	popAt: number,
}

local TOP_W = 460
local PILL_H = 52

local function pill(parent: Instance, x: number, w: number, right: boolean, nameSize: number): Pill
	local r = raised(parent, "Team", x, 0, w, PILL_H, 14, WHITE)
	local name = K.text(r.face, "Name", Enum.Font.GothamBlack, nameSize, WHITE)
	name.TextTruncate = Enum.TextTruncate.AtEnd
	local score = K.text(r.face, "Score", Enum.Font.FredokaOne, 40, WHITE)
	K.outline(score)
	local scoreW = 44
	if right then
		K.at(score, 8, 0, scoreW, PILL_H)
		K.at(name, scoreW + 12, 0, w - scoreW - 26, PILL_H)
		name.TextXAlignment = Enum.TextXAlignment.Right
	else
		K.at(name, 14, 0, w - scoreW - 26, PILL_H)
		name.TextXAlignment = Enum.TextXAlignment.Left
		K.at(score, w - scoreW - 8, 0, scoreW, PILL_H)
	end
	-- Your side: a gold YOU tag on the pill's lower edge (a word, not colour alone).
	local you = K.box(r.root, "You", GOLD)
	K.at(you, w / 2 - 22, PILL_H - 6, 44, 18)
	K.corner(you, 9)
	local yt = K.text(you, "Text", Enum.Font.GothamBlack, 11, GUN)
	yt.Text = "YOU"
	you.Visible = false
	return { r = r, name = name, score = score, you = you }
end

local function setPill(p: Pill, label: string, score: number, color: Color3, mine: boolean)
	p.r.root.Visible = true
	paintEdge(p.r, color)
	p.name.Text = string.upper(label)
	p.name.TextColor3 = color
	p.score.Text = tostring(score)
	p.you.Visible = mine
end

local function makeHud()
	local root: Frame
	local gui: ScreenGui
	-- top
	local top: Frame
	local topScale: UIScale
	local two: { Pill } = {}
	local four: { Pill } = {}
	local clock: Raised
	local clockText: TextLabel
	local chip: Frame
	local chipStroke: UIStroke
	local chipText: TextLabel
	local chipTime: TextLabel
	local hint: TextLabel
	-- fuse
	local fuse: Frame
	local fuseScale: UIScale
	local disc: Raised
	local pips: { Frame } = {}
	local fuseNum: TextLabel
	local warn: Frame
	-- tiles
	local row: Frame
	local rowScale: UIScale
	local tiles: { [string]: Tile } = {}
	-- markers
	local markers: { Frame } = {}

	local function buildTop()
		top = K.box(root, "Top")
		top.AnchorPoint = Vector2.new(0.5, 0)
		top.Size = UDim2.fromOffset(TOP_W, 150)
		topScale = Instance.new("UIScale")
		topScale.Parent = top
		two[1] = pill(top, 0, 165, false, 15)
		two[2] = pill(top, 295, 165, true, 15)
		local x0 = (TOP_W - (4 * 100 + 110 + 4 * 8)) / 2
		four[1] = pill(top, x0, 100, false, 12)
		four[2] = pill(top, x0 + 108, 100, false, 12)
		four[3] = pill(top, x0 + 108 * 2 + 110, 100, true, 12)
		four[4] = pill(top, x0 + 108 * 3 + 110, 100, true, 12)
		clock = raised(top, "Clock", 175, 0, 110, PILL_H, 14, GOLD)
		clockText = K.text(clock.face, "Time", Enum.Font.FredokaOne, 32, WHITE)
		K.outline(clockText)
		-- Who has the core, under the clock.
		chip = K.box(top, "Possession", GUN)
		K.at(chip, (TOP_W - 300) / 2, PILL_H + LIP + 12, 300, 32)
		K.corner(chip, 16)
		chipStroke = K.stroke(chip, GOLD, 2)
		K.dot(chip, 20, 16, 14, GOLD)
		chipText = K.text(chip, "Text", Enum.Font.GothamBlack, 14, WHITE)
		K.at(chipText, 34, 0, 196, 32)
		chipText.TextXAlignment = Enum.TextXAlignment.Left
		chipText.TextTruncate = Enum.TextTruncate.AtEnd
		chipTime = K.text(chip, "Secs", Enum.Font.FredokaOne, 20, GOLD)
		K.at(chipTime, 226, 0, 64, 32)
		chipTime.TextXAlignment = Enum.TextXAlignment.Right
		hint = K.text(top, "Hint", Enum.Font.GothamBold, 15, WHITE)
		hint.TextStrokeTransparency = 0.4
	end

	local function updateTop(v: HudView.View)
		top.Visible = v.active and #v.scores > 0
		if not top.Visible then
			return
		end
		local fourMode = not v.ffa and #v.scores > 2
		for _, p in two do
			p.r.root.Visible = false
		end
		for _, p in four do
			p.r.root.Visible = false
		end
		if fourMode then
			for i, p in four do
				local s = v.scores[i]
				if s then
					setPill(p, s.label, s.score, s.color, s.mine)
				end
			end
		elseif v.ffa then
			local me: HudView.Score? = nil
			local best: HudView.Score? = nil
			for _, s in v.scores do
				if s.mine then
					me = s
				elseif not best or s.score > best.score then
					best = s
				end
			end
			if me then
				setPill(two[1], "You", me.score, me.color, false)
			end
			if best then
				local tag = if not me then "Leader" elseif best.score > me.score then "Leader" elseif best.score == me.score then "Tied" else "Next"
				setPill(two[2], tag .. " " .. best.label, best.score, best.color, false)
			end
		else
			for i = 1, 2 do
				local s = v.scores[i]
				if s then
					setPill(two[i], s.label, s.score, s.color, s.mine)
				end
			end
		end
		if v.suddenDeath then
			clockText.Text = "SUDDEN\nDEATH"
			clockText.TextSize = 17
			clockText.TextColor3 = GOLD
		else
			clockText.Text = K.clock(v.clock)
			clockText.TextSize = 32
			clockText.TextColor3 = WHITE
		end
		-- Possession (not shown to the carrier: the fuse says it all).
		local f = v.fuse
		local p = v.possession
		local show = not v.carrying and f ~= nil and (p == "team" or p == "enemy" or p == "loose")
		chip.Visible = show
		if show and f then
			if p == "loose" then
				chipText.Text = "CORE LOOSE - FUSE PAUSED"
				chipStroke.Color = GOLD
				chipTime.TextColor3 = DIM
			else
				chipText.Text = (if p == "team" then "TEAM CORE: " else "ENEMY CORE: ") .. string.upper(v.carrierName or "?")
				chipStroke.Color = if p == "team" then P.Green else RED
				chipTime.TextColor3 = K.fuseColor(f.left, f.duration)
			end
			chipTime.Text = ("%.1fs"):format(math.floor(f.left * 10) / 10)
		end
		hint.Visible = not v.carrying and v.hint ~= ""
		hint.Text = v.hint
		K.at(hint, -120, PILL_H + LIP + (if show then 52 else 12), TOP_W + 240, 20)
		ChatClear.place(gui, top, topScale, TOP_W, 6)
		topScale.Scale = math.min(topScale.Scale, K.scaleFor(gui))
	end

	local function buildFuse()
		fuse = K.box(root, "Fuse")
		fuse.AnchorPoint = Vector2.new(0.5, 1)
		fuse.Size = UDim2.fromOffset(220, 178)
		fuseScale = Instance.new("UIScale")
		fuseScale.Parent = fuse
		disc = raised(fuse, "Disc", 50, 0, 120, 120, 60, GOLD, 4)
		for i = 1, 12 do
			local a = math.rad((i - 0.5) * 30)
			table.insert(pips, K.dot(disc.face, 60 + 47 * math.sin(a), 60 - 47 * math.cos(a), 11, GOLD))
		end
		fuseNum = K.text(disc.face, "Secs", Enum.Font.FredokaOne, 38, WHITE)
		fuseNum.RichText = true
		K.outline(fuseNum)
		warn = K.dot(disc.root, 112, 10, 30, RED)
		local bang = K.text(warn, "Bang", Enum.Font.FredokaOne, 22, WHITE)
		bang.Text = "!"
		local banner = raised(fuse, "Banner", 0, 136, 220, 34, 17, GOLD, 0)
		banner.face.BackgroundColor3 = GOLD
		local bt = K.text(banner.face, "Text", Enum.Font.FredokaOne, 20, GUN)
		bt.Text = "YOU HAVE THE BOMB!"
	end

	local function updateFuse(v: HudView.View, tilesTop: number)
		local f = v.fuse
		fuse.Visible = v.active and v.carrying and f ~= nil
		if not fuse.Visible or not f then
			return
		end
		local color = K.fuseColor(f.left, f.duration)
		paintEdge(disc, color)
		local lit = math.clamp(f.left / math.max(f.duration, 0.1), 0, 1) * 12
		for i, d in pips do
			local k = math.clamp(lit - (i - 1), 0, 1)
			d.BackgroundColor3 = if k >= 0.5 then color else STEEL
			d.Size = UDim2.fromOffset(if k > 0 and k < 0.5 then 8 else 11, if k > 0 and k < 0.5 then 8 else 11)
		end
		fuseNum.Text = ("%.1f<font size=\"20\">s</font>"):format(math.floor(f.left * 10) / 10)
		fuseNum.TextColor3 = if color == GOLD then WHITE else color
		local critical = color == RED
		warn.Visible = critical
		local base = K.scaleFor(gui)
		local bob = if critical and not v.reducedMotion then math.abs(math.sin(v.now * 8)) * 4 else 0
		fuseScale.Scale = base
		fuse.Position = UDim2.new(0.5, 0, 0, tilesTop - 14 * base - bob)
	end

	local TILE, GAP = 96, 14
	local ORDER = { "Parry", "Swing", "Dash" } -- Rowan's order: Parry left, Swing in the middle
	local IDENTITY = { Parry = GOLD, Swing = WHITE, Dash = P.Green }

	local function buildTiles()
		row = K.box(root, "Abilities")
		row.AnchorPoint = Vector2.new(0.5, 1)
		row.Size = UDim2.fromOffset(3 * TILE + 2 * GAP, TILE + LIP)
		rowScale = Instance.new("UIScale")
		rowScale.Parent = row
		for i, id in ORDER do
			local r = raised(row, id, (i - 1) * (TILE + GAP), 0, TILE, TILE, 18, IDENTITY[id])
			local scale = Instance.new("UIScale")
			scale.Parent = r.root
			local icons: { [string]: Frame } = {}
			local ink: { Frame } = {}
			for _, kind in (if id == "Swing" then { "Swing", "Bash" } else { id }) do
				local holder, parts = K.icon(r.face, kind)
				holder.Position = UDim2.fromOffset(28, 24)
				icons[kind] = holder
				for _, part in parts do
					table.insert(ink, part)
				end
			end
			local cap = K.box(r.face, "Key", WHITE)
			K.at(cap, 6, 6, 40, 18)
			K.corner(cap, 5)
			local key = K.text(cap, "Text", Enum.Font.GothamBlack, 11, GUN)
			key.TextScaled = false
			local title = K.text(r.face, "Title", Enum.Font.GothamBlack, 14, WHITE)
			K.at(title, 0, 64, TILE, 22)
			-- Cooldown shade drains from the top as the action comes back.
			local shade = K.box(r.face, "Shade", DEEP, 0.15)
			K.corner(shade, 18)
			shade.ZIndex = 2
			local secs = K.text(r.face, "Secs", Enum.Font.FredokaOne, 30, WHITE)
			K.at(secs, 0, 12, TILE, 44)
			secs.ZIndex = 3
			K.outline(secs)
			local lock, body, ls = K.padlock(r.face)
			lock.Position = UDim2.fromOffset(TILE - 24, 8)
			lock.ZIndex = 3
			tiles[id] = {
				r = r, scale = scale, icons = icons, ink = ink, keyCap = cap, key = key, title = title,
				secs = secs, shade = shade, lock = lock, lockBody = body, lockStroke = ls, last = "", popAt = 0,
			}
		end
	end

	local function updateTile(t: Tile, a: HudView.Ability, now: number, touch: boolean)
		local identity = IDENTITY[a.id] or WHITE
		local st = a.state
		local cooling = st == "cooldown" or st == "missed" or st == "recovering"
		local ink = identity
		local edge = identity
		local face = GUN
		if st == "locked" or st == "off" then
			ink, edge, face = DIM, STEEL, GUN:Lerp(Color3.new(0, 0, 0), 0.15)
		elseif cooling then
			ink = DIM
			edge = if st == "missed" then RED elseif st == "recovering" then P.Orange else STEEL
		end
		paintEdge(t.r, edge)
		t.r.face.BackgroundColor3 = face
		for _, part in t.ink do
			part.BackgroundColor3 = ink
		end
		for kind, holder in t.icons do
			local want = if a.id == "Swing" then (if a.title == "BASH" then "Bash" else "Swing") else a.id
			holder.Visible = kind == want and not cooling
		end
		t.title.Text = if st == "missed" then "MISSED" elseif st == "off" then "OFF" else a.title
		t.title.TextColor3 = if st == "missed" then RED else ink
		t.keyCap.Visible = not touch and st == "ready"
		t.key.Text = a.key
		t.keyCap.Size = UDim2.fromOffset(math.max(26, #a.key * 8 + 10), 18)
		t.lock.Visible = st == "locked"
		t.lockBody.BackgroundColor3 = DIM
		t.lockStroke.Color = DIM
		t.shade.Visible = cooling
		t.secs.Visible = cooling
		if cooling then
			local k = math.clamp(a.left / math.max(a.total, 0.05), 0, 1)
			K.at(t.shade, 0, 0, TILE, math.max(18, TILE * k))
			t.secs.Text = ("%.1f"):format(a.left)
		end
		if st ~= t.last then
			if t.last == "ready" and cooling then
				t.popAt = now
			end
			t.last = st
		end
		local pop = math.max(0, 1 - (now - t.popAt) / 0.2)
		t.scale.Scale = 1 + 0.1 * pop
	end

	local function updateTiles(v: HudView.View): number
		local H = gui.AbsoluteSize.Y
		local base = K.scaleFor(gui)
		local bottom = math.max(14, math.floor(H * 0.04))
		row.Visible = v.showAbilities and not v.touch
		rowScale.Scale = base
		row.Position = UDim2.new(0.5, 0, 1, -bottom)
		if row.Visible then
			for _, a in v.abilities do
				local t = tiles[a.id]
				if t then
					updateTile(t, a, v.now, v.touch == true)
				end
			end
			return H - bottom - (TILE + LIP) * base
		end
		return H - bottom
	end

	local function buildMarkers()
		for i = 1, 4 do
			local m = K.box(root, "Goal" .. i)
			m.AnchorPoint = Vector2.new(0.5, 1)
			m.Size = UDim2.fromOffset(90, 46)
			local s = Instance.new("UIScale")
			s.Name = "Scale"
			s.Parent = m
			local tagFace = K.box(m, "Tag", GOLD)
			K.at(tagFace, 0, 0, 90, 30)
			K.corner(tagFace, 15)
			K.stroke(tagFace, GUN, 2)
			local t = K.text(tagFace, "Text", Enum.Font.FredokaOne, 19, GUN)
			t.Text = "SCORE"
			local tip = K.bar(m, 45, 33, 14, 14, 45, GOLD)
			tip.ZIndex = 0
			m.Visible = false
			markers[i] = m
		end
	end

	local function updateMarkers(v: HudView.View)
		local cam = Workspace.CurrentCamera
		local inset = GuiService:GetGuiInset()
		local size = gui.AbsoluteSize
		for i, m in markers do
			local pos = v.goals[i]
			m.Visible = false
			if pos and cam and v.active and v.carrying then
				local p = cam:WorldToViewportPoint(pos + Vector3.new(0, 7, 0))
				if p.Z > 0 then
					m.Visible = true
					m.Position = UDim2.fromOffset(math.clamp(p.X - inset.X, 50, size.X - 50), math.clamp(p.Y - inset.Y, 130, size.Y - 60))
					local s = m:FindFirstChild("Scale") :: UIScale
					s.Scale = K.scaleFor(gui)
				end
			end
		end
	end

	return {
		mount = function(screenGui: ScreenGui)
			gui = screenGui
			root = K.box(screenGui, "Toybox")
			root.Size = UDim2.fromScale(1, 1)
			root.Visible = false
			buildMarkers()
			buildTop()
			buildFuse()
			buildTiles()
		end,
		setVisible = function(on: boolean)
			if root.Visible ~= on then
				root.Visible = on
			end
		end,
		update = function(v: HudView.View)
			updateTop(v)
			local tilesTop = updateTiles(v)
			updateFuse(v, tilesTop)
			updateMarkers(v)
		end,
	}
end

-- Vote ----------------------------------------------------------------------------------------------

local CARD_W, CARD_H, CARD_GAP = 176, 124, 14

local function mountVote(gui: ScreenGui, modes: { string })
	local n = #modes
	local cardW = if n == 1 then 250 else CARD_W
	local width = math.max(400, 40 + n * cardW + (n - 1) * CARD_GAP)
	local height = 62 + CARD_H + LIP + 26 + 34
	local root = K.box(gui, "ToyboxVote")
	root.AnchorPoint = Vector2.new(0.5, 0)
	root.Size = UDim2.fromOffset(width, height + LIP)
	root.Visible = false
	local scale = Instance.new("UIScale")
	scale.Parent = root
	local panel = raised(root, "Panel", 0, 0, width, height, 18, GOLD)
	panel.face.BackgroundTransparency = 0.04
	local title = K.text(panel.face, "Title", Enum.Font.FredokaOne, 28, GOLD)
	K.at(title, 20, 8, 260, 44)
	title.TextXAlignment = Enum.TextXAlignment.Left
	K.outline(title)
	local startsIn = K.text(panel.face, "StartsIn", Enum.Font.GothamBlack, 13, WHITE)
	K.at(startsIn, width - 170, 8, 100, 44)
	startsIn.TextXAlignment = Enum.TextXAlignment.Right
	startsIn.Text = "STARTS IN"
	local bubble = K.box(panel.face, "Countdown", GOLD)
	K.at(bubble, width - 62, 6, 46, 46)
	K.corner(bubble)
	K.stroke(bubble, GUN, 3)
	local count = K.text(bubble, "Secs", Enum.Font.FredokaOne, 26, GUN)

	local clicks: { [string]: TextButton } = {}
	local cards: { { r: Raised, votes: TextLabel, pickTag: Frame, pickText: TextLabel, pad: TextLabel, x: number, edge: UIGradient } } = {}
	local x0 = (width - (n * cardW + (n - 1) * CARD_GAP)) / 2
	for i, mode in modes do
		local x = x0 + (i - 1) * (cardW + CARD_GAP)
		local r = raised(panel.face, mode, x, 62, cardW, CARD_H, 16, WHITE)
		r.face.BackgroundColor3 = GUN:Lerp(WHITE, 0.06)
		local colors = K.modeColors(mode)
		local edge = K.gradient(r.stroke, colors, 0)
		r.lip.BackgroundColor3 = colors[1]:Lerp(Color3.new(0, 0, 0), 0.55)
		-- Team dots: what the mode looks like at a glance.
		for j, c in colors do
			K.dot(r.face, 20 + (j - 1) * 18, 22, 14, c)
		end
		local name = K.text(r.face, "Mode", Enum.Font.FredokaOne, 24, WHITE)
		K.at(name, 12, 34, cardW - 24, 34)
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.Text = K.modeLabel(mode)
		K.outline(name)
		local size = K.text(r.face, "Size", Enum.Font.GothamBold, 13, DIM)
		K.at(size, 12, 66, cardW - 24, 18)
		size.TextXAlignment = Enum.TextXAlignment.Left
		size.Text = K.modeSize(mode)
		-- Live vote count in a gold bubble (zero shows too).
		local vb = K.box(r.face, "Votes", GOLD)
		K.at(vb, cardW - 46, 8, 36, 36)
		K.corner(vb)
		local votes = K.text(vb, "Count", Enum.Font.FredokaOne, 20, GUN)
		local pickTag = K.box(r.face, "Pick", GOLD)
		K.at(pickTag, 12, CARD_H - 32, cardW - 24, 24)
		K.corner(pickTag, 12)
		local pickText = K.text(pickTag, "Text", Enum.Font.GothamBlack, 13, GUN)
		local pad = K.text(panel.face, "Pad", Enum.Font.GothamBlack, 12, GOLD)
		K.at(pad, x, 62 + CARD_H + LIP + 4, cardW, 16)
		local hit = Instance.new("TextButton")
		hit.Name = mode
		hit.BackgroundTransparency = 1
		hit.Text = ""
		hit.Size = UDim2.fromScale(1, 1)
		hit.ZIndex = 5
		hit.Parent = r.root
		clicks[mode] = hit
		cards[i] = { r = r, votes = votes, pickTag = pickTag, pickText = pickText, pad = pad, x = x, edge = edge }
	end
	local footer = K.text(panel.face, "Footer", Enum.Font.GothamBold, 14, WHITE)
	K.at(footer, 20, height - 34, width - 40, 26)

	local function update(v: VoteView)
		ChatClear.place(gui, root, scale, width, 6)
		scale.Scale = math.min(scale.Scale, K.scaleFor(gui))
		count.Text = tostring(v.left)
		title.Text = if v.winner then "MODE LOCKED!" else "NEXT MATCH"
		for i, mode in modes do
			local c = cards[i]
			local picked = v.mine == mode
			local won = v.winner == mode
			local lost = v.winner ~= nil and not won
			c.votes.Text = tostring(v.counts[mode] or 0)
			-- Your pick sinks onto its lip like a pressed button.
			c.r.face.Position = UDim2.fromOffset(0, if picked or won then LIP - 2 else 0)
			c.r.face.BackgroundColor3 = if lost then GUN:Lerp(Color3.new(0, 0, 0), 0.25) else GUN:Lerp(WHITE, if picked then 0.14 else 0.06)
			c.r.stroke.Transparency = if lost then 0.6 else 0
			c.pickTag.Visible = picked or won
			c.pickTag.BackgroundColor3 = if won then P.Green else GOLD
			c.pickText.Text = if won then "WINNER!" else "YOUR PICK"
			c.pad.Text = if v.pad and v.canCast then Config.Controls.VoteGamepadNames[i] or "" else ""
			clicks[mode].Interactable = v.canCast and not v.preview
		end
		footer.Text = if v.winner then K.modeLabel(v.winner) .. " it is - get ready!"
			elseif not v.canCast then "Voting closed"
			elseif v.practice then (if v.pad then "D-pad" elseif v.touch then "Tap a mode" else "Hold " .. v.cursor .. " and click a mode") .. " to vote and join the match"
			elseif v.pad then "D-pad to vote"
			elseif v.touch then "Tap a mode to vote"
			else "Click a mode to vote"
	end

	return { root = root, clicks = clicks, update = update }
end

return {
	hud = makeHud(),
	vote = { mount = mountVote },
}
