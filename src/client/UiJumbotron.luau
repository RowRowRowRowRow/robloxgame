--!strict
-- Claude's UI version B, "Jumbotron": the HUD as the stadium's own screens, matching the lobby's
-- leaderboard board. Dark glass panels set in bolted gunmetal frames, neon trim in team colours,
-- glowing display-font numbers (the score-beside-clock hierarchy of car-football broadcasts), and a
-- vote board with live bar graphs (the tally feel of Overwatch's map vote and TDS's ready count).
-- Draw-only: Hud.luau feeds `hud.update` a HudView.View, VoteUi feeds `vote` a VoteView.

local GuiService = game:GetService("GuiService")
local Workspace = game:GetService("Workspace")

local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config)
local ChatClear = require(script.Parent.ChatClear)
local HudView = require(script.Parent.HudView)
local K = require(script.Parent.ClaudeKit)

local P = K.P
local GUN, DEEP, STEEL, DIM, WHITE, GOLD, RED = K.GUN, K.DEEP, K.STEEL, K.DIM, K.WHITE, K.GOLD, K.RED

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

-- A stadium screen: bolted gunmetal frame, dark glass inset. Contents go in `glass`.
type Screen = { frame: Frame, glass: Frame, stroke: UIStroke }
local function screen(parent: Instance, name: string, x: number, y: number, w: number, h: number): Screen
	local frame = K.box(parent, name, GUN)
	K.at(frame, x, y, w, h)
	K.corner(frame, 12)
	local s = K.stroke(frame, STEEL, 2)
	for _, at in { { 7, 7 }, { w - 7, 7 }, { 7, h - 7 }, { w - 7, h - 7 } } do
		K.dot(frame, at[1], at[2], 5, DIM)
	end
	local glass = K.box(frame, "Glass", DEEP)
	K.at(glass, 12, 6, w - 24, h - 12)
	K.corner(glass, 8)
	-- A faint sheen across the top of the glass.
	local sheen = Instance.new("UIGradient")
	sheen.Rotation = 90
	sheen.Color = ColorSequence.new(DEEP:Lerp(WHITE, 0.08), DEEP)
	sheen.Parent = glass
	return { frame = frame, glass = glass, stroke = s }
end

-- Neon text: coloured display font with a soft same-colour glow.
local function neon(parent: Instance, name: string, size: number, color: Color3): (TextLabel, UIStroke)
	local t = K.text(parent, name, Config.DisplayFont, size, color)
	local glow = Instance.new("UIStroke")
	glow.Color = color
	glow.Thickness = 2
	glow.Transparency = 0.65
	glow.Parent = t
	return t, glow
end

-- A neon strip (with a soft glow) along the bottom of a glass panel.
local function trim(parent: Instance, x: number, y: number, w: number, color: Color3): (Frame, UIStroke)
	local f = K.box(parent, "Trim", color)
	K.at(f, x, y, w, 3)
	K.corner(f, 2)
	local glow = K.stroke(f, color, 2, 0.6)
	return f, glow
end

-- HUD ---------------------------------------------------------------------------------------------

type Side = { col: Frame, name: TextLabel, score: TextLabel, glow: UIStroke, you: TextLabel, bar: Frame, barGlow: UIStroke }
type Bay = {
	col: Frame,
	strip: Frame,
	stripGlow: UIStroke,
	icons: { [string]: Frame },
	ink: { Frame },
	key: TextLabel,
	title: TextLabel,
	secs: TextLabel,
	track: Frame,
	fill: Frame,
	lock: Frame,
	lockBody: Frame,
	lockStroke: UIStroke,
}

local TOP_W, TOP_H = 460, 84

local function side(parent: Instance, x: number, w: number, right: boolean, big: boolean): Side
	local col = K.box(parent, "Side")
	K.at(col, x, 0, w, TOP_H - 12)
	local name = K.text(col, "Name", Enum.Font.GothamBlack, if big then 14 else 12, WHITE)
	K.at(name, 8, 6, w - 16, 16)
	name.TextXAlignment = if right then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left
	name.TextTruncate = Enum.TextTruncate.AtEnd
	local score, glow = neon(col, "Score", if big then 46 else 34, WHITE)
	K.at(score, 8, 18, w - 16, 44)
	score.TextXAlignment = if right then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left
	local you = K.text(col, "You", Enum.Font.GothamBlack, 11, GOLD)
	K.at(you, 8, 34, w - 16, 16)
	you.TextXAlignment = if right then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right
	you.Text = "YOU"
	local bar, barGlow = trim(col, 6, TOP_H - 19, w - 12, WHITE)
	return { col = col, name = name, score = score, glow = glow, you = you, bar = bar, barGlow = barGlow }
end

local function setSide(s: Side, label: string, score: number, color: Color3, mine: boolean)
	s.col.Visible = true
	s.name.Text = string.upper(label)
	s.name.TextColor3 = color
	s.score.Text = tostring(score)
	s.score.TextColor3 = color:Lerp(WHITE, 0.25)
	s.glow.Color = color
	s.you.Visible = mine
	s.bar.BackgroundColor3 = color
	s.barGlow.Color = color
end

local function makeHud()
	local root: Frame
	local gui: ScreenGui
	local top: Frame
	local topScale: UIScale
	local board: Screen
	local two: { Side } = {}
	local four: { Side } = {}
	local clockLabel: TextLabel
	local clock: TextLabel
	local ticker: Screen
	local tickerLight: Frame
	local tickerText: TextLabel
	local tickerTime: TextLabel
	local hint: TextLabel
	local fuse: Frame
	local fuseScale: UIScale
	local fuseScreen: Screen
	local fuseNum: TextLabel
	local fuseGlow: UIStroke
	local cells: { Frame } = {}
	local fuseHead: TextLabel
	local console: Frame
	local consoleScale: UIScale
	local bays: { [string]: Bay } = {}
	local markers: { Frame } = {}

	local function buildTop()
		top = K.box(root, "Top")
		top.AnchorPoint = Vector2.new(0.5, 0)
		top.Size = UDim2.fromOffset(TOP_W, 160)
		topScale = Instance.new("UIScale")
		topScale.Parent = top
		board = screen(top, "Board", 0, 0, TOP_W, TOP_H)
		local g = board.glass -- 436 x 72
		two[1] = side(g, 0, 160, false, true)
		two[2] = side(g, 276, 160, true, true)
		local cw = 84
		four[1] = side(g, 0, cw, false, false)
		four[2] = side(g, cw + 4, cw, false, false)
		four[3] = side(g, 436 - 2 * cw - 4, cw, true, false)
		four[4] = side(g, 436 - cw, cw, true, false)
		clockLabel = K.text(g, "TimeLabel", Enum.Font.GothamBlack, 11, DIM)
		K.at(clockLabel, 160, 6, 116, 14)
		clockLabel.Text = "TIME"
		local glow
		clock, glow = neon(g, "Clock", 34, GOLD)
		K.at(clock, 160, 18, 116, 44)
		glow.Transparency = 0.7
		-- The ticker: who has the core.
		ticker = screen(top, "Ticker", (TOP_W - 330) / 2, TOP_H + 6, 330, 40)
		tickerLight = K.dot(ticker.glass, 16, 14, 12, GOLD)
		K.stroke(tickerLight, GOLD, 2, 0.6)
		tickerText = K.text(ticker.glass, "Text", Enum.Font.GothamBlack, 13, WHITE)
		K.at(tickerText, 30, 0, 210, 28)
		tickerText.TextXAlignment = Enum.TextXAlignment.Left
		tickerText.TextTruncate = Enum.TextTruncate.AtEnd
		tickerTime = neon(ticker.glass, "Secs", 20, GOLD)
		K.at(tickerTime, 236, 0, 64, 28)
		tickerTime.TextXAlignment = Enum.TextXAlignment.Right
		hint = K.text(top, "Hint", Enum.Font.GothamBold, 15, WHITE)
		hint.TextStrokeTransparency = 0.4
	end

	local function updateTop(v: HudView.View)
		top.Visible = v.active and #v.scores > 0
		if not top.Visible then
			return
		end
		for _, s in two do
			s.col.Visible = false
		end
		for _, s in four do
			s.col.Visible = false
		end
		local fourMode = not v.ffa and #v.scores > 2
		if fourMode then
			for i, s in four do
				local sc = v.scores[i]
				if sc then
					setSide(s, sc.label, sc.score, sc.color, sc.mine)
				end
			end
		elseif v.ffa then
			local me: HudView.Score? = nil
			local best: HudView.Score? = nil
			for _, sc in v.scores do
				if sc.mine then
					me = sc
				elseif not best or sc.score > best.score then
					best = sc
				end
			end
			if me then
				setSide(two[1], "You", me.score, me.color, false)
			end
			if best then
				local tag = if not me or best.score > me.score then "Leader" elseif best.score == me.score then "Tied" else "Next"
				setSide(two[2], tag .. ": " .. best.label, best.score, best.color, false)
			end
		else
			for i = 1, 2 do
				local sc = v.scores[i]
				if sc then
					setSide(two[i], sc.label, sc.score, sc.color, sc.mine)
				end
			end
		end
		K.at(clock, if fourMode then 172 else 160, 18, if fourMode then 92 else 116, 44)
		K.at(clockLabel, if fourMode then 172 else 160, 6, if fourMode then 92 else 116, 14)
		if v.suddenDeath then
			clockLabel.Text = "SUDDEN"
			clock.Text = "DEATH"
			clock.TextSize = 24
		else
			clockLabel.Text = "TIME"
			clock.Text = K.clock(v.clock)
			clock.TextSize = if fourMode then 28 else 34
		end
		local f = v.fuse
		local p = v.possession
		local show = not v.carrying and f ~= nil and (p == "team" or p == "enemy" or p == "loose")
		ticker.frame.Visible = show
		if show and f then
			local color = if p == "loose" then GOLD elseif p == "team" then P.Green else RED
			tickerLight.BackgroundColor3 = color
			tickerText.Text = if p == "loose" then "CORE LOOSE  ·  FUSE PAUSED"
				else (if p == "team" then "TEAM CORE  ·  " else "ENEMY CORE  ·  ") .. string.upper(v.carrierName or "?")
			tickerTime.Text = ("%.1fs"):format(math.floor(f.left * 10) / 10)
			tickerTime.TextColor3 = if p == "loose" then DIM else K.fuseColor(f.left, f.duration)
		end
		hint.Visible = not v.carrying and v.hint ~= ""
		hint.Text = v.hint
		K.at(hint, -120, TOP_H + (if show then 52 else 8), TOP_W + 240, 20)
		ChatClear.place(gui, top, topScale, TOP_W, 6)
		topScale.Scale = math.min(topScale.Scale, K.scaleFor(gui))
	end

	local FUSE_W, FUSE_H = 300, 92
	local function buildFuse()
		fuse = K.box(root, "Fuse")
		fuse.AnchorPoint = Vector2.new(0.5, 1)
		fuse.Size = UDim2.fromOffset(FUSE_W, FUSE_H)
		fuseScale = Instance.new("UIScale")
		fuseScale.Parent = fuse
		fuseScreen = screen(fuse, "Screen", 0, 0, FUSE_W, FUSE_H)
		local g = fuseScreen.glass -- 276 x 80
		fuseHead = K.text(g, "Head", Enum.Font.GothamBlack, 13, GOLD)
		K.at(fuseHead, 12, 6, 252, 16)
		fuseHead.TextXAlignment = Enum.TextXAlignment.Left
		fuseHead.Text = "YOU HAVE THE BOMB!"
		fuseNum, fuseGlow = neon(g, "Secs", 40, GOLD)
		K.at(fuseNum, 8, 22, 92, 50)
		fuseNum.RichText = true
		for i = 1, 12 do
			local c = K.box(g, "Cell", GOLD)
			K.at(c, 104 + (i - 1) * 13.5, 30, 10, 34)
			K.corner(c, 4)
			cells[i] = c
		end
	end

	local function updateFuse(v: HudView.View, consoleTop: number)
		local f = v.fuse
		fuse.Visible = v.active and v.carrying and f ~= nil
		if not fuse.Visible or not f then
			return
		end
		local color = K.fuseColor(f.left, f.duration)
		local lit = math.clamp(f.left / math.max(f.duration, 0.1), 0, 1) * 12
		for i, c in cells do
			local k = math.clamp(lit - (i - 1), 0, 1)
			c.BackgroundColor3 = if k > 0 then color else STEEL
			c.BackgroundTransparency = if k > 0 then 1 - (0.35 + 0.65 * k) else 0.4
		end
		fuseNum.Text = ("%.1f<font size=\"22\">s</font>"):format(math.floor(f.left * 10) / 10)
		fuseNum.TextColor3 = color
		fuseGlow.Color = color
		local critical = color == RED
		fuseHead.Text = if critical then "! YOU HAVE THE BOMB - SCORE NOW !" else "YOU HAVE THE BOMB!"
		fuseHead.TextColor3 = color
		local flash = critical and not v.reducedMotion and math.sin(v.now * 12) > 0
		fuseScreen.stroke.Color = if flash then RED else STEEL
		fuseScreen.stroke.Thickness = if critical then 3 else 2
		local base = K.scaleFor(gui)
		fuseScale.Scale = base
		fuse.Position = UDim2.new(0.5, 0, 0, consoleTop - 10 * base)
	end

	local BAY_W, CON_H = 116, 88
	local ORDER = { "Parry", "Swing", "Dash" } -- Rowan's order: Parry left, Swing in the middle
	local IDENTITY = { Parry = GOLD, Swing = WHITE, Dash = P.Green }

	local function buildConsole()
		console = K.box(root, "Console")
		console.AnchorPoint = Vector2.new(0.5, 1)
		local w = 3 * BAY_W + 24 + 8
		console.Size = UDim2.fromOffset(w, CON_H)
		consoleScale = Instance.new("UIScale")
		consoleScale.Parent = console
		local s = screen(console, "Screen", 0, 0, w, CON_H)
		for i, id in ORDER do
			local col = K.box(s.glass, id)
			K.at(col, (i - 1) * (BAY_W + 4), 0, BAY_W, CON_H - 12)
			if i > 1 then
				local div = K.box(s.glass, "Divider", STEEL)
				K.at(div, (i - 1) * (BAY_W + 4) - 3, 8, 2, CON_H - 28)
			end
			local strip, stripGlow = trim(col, 10, 4, BAY_W - 20, IDENTITY[id])
			local icons: { [string]: Frame } = {}
			local ink: { Frame } = {}
			for _, kind in (if id == "Swing" then { "Swing", "Bash" } else { id }) do
				local holder, parts = K.icon(col, kind)
				holder.Position = UDim2.fromOffset(10, 16)
				icons[kind] = holder
				for _, part in parts do
					table.insert(ink, part)
				end
			end
			local title = K.text(col, "Title", Enum.Font.GothamBlack, 13, WHITE)
			K.at(title, 54, 16, BAY_W - 58, 18)
			title.TextXAlignment = Enum.TextXAlignment.Left
			local key = K.text(col, "Key", Enum.Font.GothamBold, 12, DIM)
			K.at(key, 54, 36, BAY_W - 58, 16)
			key.TextXAlignment = Enum.TextXAlignment.Left
			local secs = neon(col, "Secs", 26, WHITE)
			K.at(secs, 4, 14, 52, 40)
			local track = K.box(col, "Track", STEEL)
			K.at(track, 10, CON_H - 24, BAY_W - 20, 5)
			K.corner(track, 3)
			local fill = K.box(track, "Fill", P.Green)
			fill.Size = UDim2.fromScale(1, 1)
			K.corner(fill, 3)
			local lock, body, ls = K.padlock(col)
			lock.Position = UDim2.fromOffset(BAY_W - 24, 34)
			bays[id] = {
				col = col, strip = strip, stripGlow = stripGlow, icons = icons, ink = ink, key = key, title = title,
				secs = secs, track = track, fill = fill, lock = lock, lockBody = body, lockStroke = ls,
			}
		end
	end

	local function updateBay(b: Bay, a: HudView.Ability, touch: boolean)
		local identity = IDENTITY[a.id] or WHITE
		local st = a.state
		local cooling = st == "cooldown" or st == "missed" or st == "recovering"
		local ready = st == "ready"
		local ink = if ready then identity else DIM
		b.strip.BackgroundColor3 = if ready then identity elseif st == "missed" then RED elseif st == "recovering" then P.Orange else STEEL
		b.stripGlow.Color = b.strip.BackgroundColor3
		b.stripGlow.Transparency = if ready then 0.5 else 1
		for _, part in b.ink do
			part.BackgroundColor3 = ink
		end
		for kind, holder in b.icons do
			local want = if a.id == "Swing" then (if a.title == "BASH" then "Bash" else "Swing") else a.id
			holder.Visible = kind == want and not cooling
		end
		b.secs.Visible = cooling
		if cooling then
			b.secs.Text = ("%.1f"):format(a.left)
			b.secs.TextColor3 = if st == "missed" then RED else WHITE
		end
		b.title.Text = if st == "missed" then "MISSED" elseif st == "off" then a.title .. " OFF" else a.title
		b.title.TextColor3 = if ready then WHITE elseif st == "missed" then RED else DIM
		b.key.Text = if touch then "" elseif st == "locked" then "" else "[" .. a.key .. "]"
		b.lock.Visible = st == "locked"
		b.lockBody.BackgroundColor3 = DIM
		b.lockStroke.Color = DIM
		local k = if ready then 1 elseif cooling then math.clamp(1 - a.left / math.max(a.total, 0.05), 0, 1) else 0
		b.fill.Size = UDim2.fromScale(k, 1)
		b.fill.BackgroundColor3 = if ready then P.Green else WHITE
	end

	local function updateConsole(v: HudView.View): number
		local H = gui.AbsoluteSize.Y
		local base = K.scaleFor(gui)
		local bottom = math.max(14, math.floor(H * 0.04))
		console.Visible = v.showAbilities and not v.touch
		consoleScale.Scale = base
		console.Position = UDim2.new(0.5, 0, 1, -bottom)
		if console.Visible then
			for _, a in v.abilities do
				local b = bays[a.id]
				if b then
					updateBay(b, a, v.touch == true)
				end
			end
			return H - bottom - CON_H * base
		end
		return H - bottom
	end

	local function buildMarkers()
		for i = 1, 4 do
			local m = K.box(root, "Goal" .. i)
			m.AnchorPoint = Vector2.new(0.5, 1)
			m.Size = UDim2.fromOffset(96, 50)
			local s = Instance.new("UIScale")
			s.Name = "Scale"
			s.Parent = m
			local tag = K.box(m, "Tag", DEEP)
			K.at(tag, 0, 0, 96, 32)
			K.corner(tag, 8)
			K.stroke(tag, GOLD, 2)
			neon(tag, "Text", 19, GOLD).Text = "SCORE"
			K.bar(m, 48, 38, 4, 14, -45, GOLD, true)
			K.bar(m, 48, 38, 4, 14, 45, GOLD, true)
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
					m.Position = UDim2.fromOffset(math.clamp(p.X - inset.X, 50, size.X - 50), math.clamp(p.Y - inset.Y, 140, size.Y - 60))
					local s = m:FindFirstChild("Scale") :: UIScale
					s.Scale = K.scaleFor(gui)
				end
			end
		end
	end

	return {
		mount = function(screenGui: ScreenGui)
			gui = screenGui
			root = K.box(screenGui, "Jumbotron")
			root.Size = UDim2.fromScale(1, 1)
			root.Visible = false
			buildMarkers()
			buildTop()
			buildFuse()
			buildConsole()
		end,
		setVisible = function(on: boolean)
			if root.Visible ~= on then
				root.Visible = on
			end
		end,
		update = function(v: HudView.View)
			updateTop(v)
			local consoleTop = updateConsole(v)
			updateFuse(v, consoleTop)
			updateMarkers(v)
		end,
	}
end

-- Vote ----------------------------------------------------------------------------------------------

local ROW_H = 58

local function mountVote(gui: ScreenGui, modes: { string })
	local n = #modes
	local width = 440
	local height = 58 + n * (ROW_H + 6) + 34
	local root = K.box(gui, "JumbotronVote")
	root.AnchorPoint = Vector2.new(0.5, 0)
	root.Size = UDim2.fromOffset(width, height)
	root.Visible = false
	local scale = Instance.new("UIScale")
	scale.Parent = root
	local s = screen(root, "Board", 0, 0, width, height)
	local g = s.glass -- 416 wide
	local title = neon(g, "Title", 24, WHITE)
	K.at(title, 14, 6, 240, 36)
	title.TextXAlignment = Enum.TextXAlignment.Left
	local startsIn = K.text(g, "StartsIn", Enum.Font.GothamBlack, 11, DIM)
	K.at(startsIn, 266, 6, 70, 36)
	startsIn.TextXAlignment = Enum.TextXAlignment.Right
	startsIn.Text = "STARTS IN"
	local count = neon(g, "Secs", 30, GOLD)
	K.at(count, 340, 4, 62, 40)
	count.TextXAlignment = Enum.TextXAlignment.Right
	trim(g, 10, 44, 396, GOLD)

	local clicks: { [string]: TextButton } = {}
	local rows: { { row: Frame, stroke: UIStroke, fill: Frame, votes: TextLabel, tag: TextLabel, pad: TextLabel, name: TextLabel } } = {}
	for i, mode in modes do
		local y = 52 + (i - 1) * (ROW_H + 6)
		local row = K.box(g, mode, GUN, 0.2)
		K.at(row, 8, y, 400, ROW_H)
		K.corner(row, 8)
		local rs = K.stroke(row, GOLD, 2)
		local colors = K.modeColors(mode)
		for j, c in colors do
			K.dot(row, 16 + (j - 1) * 14, 16, 11, c)
		end
		local name = K.text(row, "Mode", Config.DisplayFont, 20, WHITE)
		K.at(name, 10, 22, 150, 30)
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.Text = K.modeLabel(mode)
		local size = K.text(row, "Size", Enum.Font.GothamBold, 11, DIM)
		K.at(size, 70, 6, 120, 16)
		size.TextXAlignment = Enum.TextXAlignment.Left
		size.Text = string.upper(K.modeSize(mode))
		-- The live tally: a bar that fills with this mode's share of the votes.
		local track = K.box(row, "Track", DEEP)
		K.at(track, 196, 20, 140, 18)
		K.corner(track, 9)
		local fill = K.box(track, "Fill", WHITE)
		K.corner(fill, 9)
		K.gradient(fill, colors, 0)
		local votes = neon(row, "Votes", 24, WHITE)
		K.at(votes, 340, 8, 50, 40)
		votes.TextXAlignment = Enum.TextXAlignment.Right
		local tag = K.text(row, "Tag", Enum.Font.GothamBlack, 11, GOLD)
		K.at(tag, 196, 40, 140, 14)
		tag.TextXAlignment = Enum.TextXAlignment.Left
		local pad = K.text(row, "Pad", Enum.Font.GothamBlack, 11, GOLD)
		K.at(pad, 196, 2, 140, 16)
		pad.TextXAlignment = Enum.TextXAlignment.Left
		local hit = Instance.new("TextButton")
		hit.Name = mode
		hit.BackgroundTransparency = 1
		hit.Text = ""
		hit.Size = UDim2.fromScale(1, 1)
		hit.ZIndex = 5
		hit.Parent = row
		clicks[mode] = hit
		rows[i] = { row = row, stroke = rs, fill = fill, votes = votes, tag = tag, pad = pad, name = name }
	end
	local footer = K.text(g, "Footer", Enum.Font.GothamBold, 13, WHITE)
	K.at(footer, 10, height - 12 - 30, 396, 26)

	local function update(v: VoteView)
		ChatClear.place(gui, root, scale, width, 6)
		scale.Scale = math.min(scale.Scale, K.scaleFor(gui))
		count.Text = ("0:%02d"):format(math.clamp(v.left, 0, 59))
		title.Text = if v.winner then "MODE LOCKED" else "NEXT MATCH · VOTE"
		local total = 0
		for _, mode in modes do
			total += v.counts[mode] or 0
		end
		for i, mode in modes do
			local r = rows[i]
			local c = v.counts[mode] or 0
			local picked = v.mine == mode
			local won = v.winner == mode
			local lost = v.winner ~= nil and not won
			r.votes.Text = tostring(c)
			r.fill.Size = UDim2.fromScale(if total > 0 then math.max(0.06, c / total) else 0, 1)
			r.fill.Visible = c > 0
			r.stroke.Color = if won then P.Green elseif picked then GOLD else STEEL
			r.stroke.Thickness = if won or picked then 3 else 1
			r.row.BackgroundTransparency = if lost then 0.7 else 0.2
			r.name.TextColor3 = if lost then DIM else WHITE
			r.tag.Text = if won then "WINNER!" elseif picked then "◀ YOUR PICK" else ""
			r.tag.TextColor3 = if won then P.Green else GOLD
			r.pad.Text = if v.pad and v.canCast then Config.Controls.VoteGamepadNames[i] or "" else ""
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
