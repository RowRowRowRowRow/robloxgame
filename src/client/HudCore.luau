--!strict
-- "Core Plate" match HUD (BR_Hud = "core"; mockup: art/ui/mockup/shots/1_hud_carrier.png and
-- 2_hud_defending.png). Draw-only: Hud.luau builds a HudView.View every frame and calls update().
-- Every Instance is made in mount(); update() only sets properties.
--   Top: the score ribbon (team plates either side of a navy clock; 4 Teams and FFA adapt).
--   Under it, for non-carriers: who has the bomb and its fuse; then the objective hint.
--   Carrier: the 12-segment fuse ring with YOU HAVE THE BOMB, and a SCORE marker on each goal.
--   Bottom: three ability tiles (Parry, Swing/Bash, Dash or the equipped ability).

local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local ChatClear = require(script.Parent.ChatClear)
local HudView = require(script.Parent.HudView)
local Screen = require(script.Parent.Screen)
local ShieldHud = require(script.Parent.ShieldHud)
local K = require(script.Parent.CoreKit)

local NAVY, GUN, WHITE, GOLD, RED, BLUE = K.NAVY, K.GUN, K.WHITE, K.GOLD, K.RED, K.BLUE

local HudCore = {}

local gui: ScreenGui
local root: Frame

local function fmtFuse(left: number): string
	return ("%.1f"):format(math.max(0, math.floor(left * 10) / 10))
end

local function fuseColor(left: number, duration: number): Color3
	local k = 12 / math.max(duration, 0.1) -- thresholds are for a 12 s fuse; scale with the real one
	if left <= 2 / k then
		return RED
	elseif left <= 4 / k then
		return K.ORANGE
	elseif left <= 7 / k then
		return GOLD
	end
	return WHITE
end

-- Score ribbon ------------------------------------------------------------------------------------

local RIB_H = 52
local WING_W, CLOCK_W, SMALL_W = 196, 136, 112
local STEP = 13 -- how far a neighbouring plate tucks under (the canvas margin either side of the face)

type Wing = { p: K.Plate, name: TextLabel, score: TextLabel, you: Frame }

local ribbon: Frame
local ribbonScale: UIScale
local ribbonW = 0
local two: Frame
local four: Frame
local wings2: { Wing } = {}
local wings4: { Wing } = {}
local stripes: { Frame } = {}
local clock2: TextLabel
local clock4: TextLabel

local function wing(parent: Instance, x: number, w: number, nameLeft: boolean, small: boolean): Wing
	local p = K.plate(parent, "Wing", x, K.PAD, w, RIB_H, BLUE)
	local name = K.text(p.face, "Name", K.HEAVY, if small then 17 else 24, NAVY)
	local score = K.text(p.face, "Score", K.ROUND, if small then 28 else 34, WHITE, 2.5)
	local nameW = w - (if small then 54 else 70)
	if nameLeft then
		K.at(name, 22, 0, nameW - 14, RIB_H)
		name.TextXAlignment = Enum.TextXAlignment.Left
		K.at(score, w - (if small then 50 else 62), 0, 40, RIB_H)
	else
		K.at(score, if small then 12 else 20, 0, 40, RIB_H)
		K.at(name, w - nameW - 8, 0, nameW - 14, RIB_H)
		name.TextXAlignment = Enum.TextXAlignment.Right
	end
	name.TextScaled = false
	name.TextTruncate = Enum.TextTruncate.AtEnd
	-- "YOU" under your side.
	local you = K.box(p.root, "You", WHITE)
	you.AnchorPoint = Vector2.new(0.5, 0)
	K.at(you, 0, K.PAD + RIB_H + 2, 40, 16)
	you.Position = UDim2.new(0.5, -4, 0, K.PAD + RIB_H + 1)
	K.corner(you, 4)
	K.stroke(you, NAVY, 2)
	local yt = K.text(you, "Text", K.HEAVY, 11, NAVY)
	yt.Text = "YOU"
	you.ZIndex = 4
	yt.ZIndex = 4
	return { p = p, name = name, score = score, you = you }
end

local function stripe(parent: Instance, x: number): Frame
	local s = K.box(parent, "Stripe", BLUE)
	K.at(s, x, K.PAD + 6, 7, 40)
	s.Rotation = 14
	K.corner(s, 2)
	K.stroke(s, NAVY, 2)
	return s
end

local function clockPlate(parent: Instance, x: number): TextLabel
	local p = K.plate(parent, "Clock", x, K.PAD, CLOCK_W, RIB_H, NAVY)
	K.paint(p, NAVY, 0.94)
	local t = K.text(p.face, "Clock", K.ROUND, 32, WHITE)
	return t
end

local function buildRibbon(parent: Instance)
	ribbon = K.box(parent, "Ribbon")
	ribbon.AnchorPoint = Vector2.new(0.5, 0)
	ribbonScale = Instance.new("UIScale")
	ribbonScale.Parent = ribbon
	-- Two sides (2 Teams, FFA): stripes, wing, clock, wing, stripes.
	two = K.box(ribbon, "Two")
	local x = 0
	table.insert(stripes, stripe(two, x + 4))
	table.insert(stripes, stripe(two, x + 16))
	x += 30
	wings2[1] = wing(two, x, WING_W, true, false)
	x += WING_W - STEP
	clock2 = clockPlate(two, x)
	x += CLOCK_W - STEP
	wings2[2] = wing(two, x, WING_W, false, false)
	x += WING_W + 2
	table.insert(stripes, stripe(two, x + 4))
	table.insert(stripes, stripe(two, x + 16))
	ribbonW = x + 30
	K.at(two, 0, 0, ribbonW, K.PAD + RIB_H + K.LIP + 18)
	-- Four teams: two small wings either side of the clock.
	four = K.box(ribbon, "Four")
	x = 0
	wings4[1] = wing(four, x, SMALL_W, true, true)
	x += SMALL_W - STEP
	wings4[2] = wing(four, x, SMALL_W, true, true)
	x += SMALL_W - STEP
	clock4 = clockPlate(four, x)
	x += CLOCK_W - STEP
	wings4[3] = wing(four, x, SMALL_W, false, true)
	x += SMALL_W - STEP
	wings4[4] = wing(four, x, SMALL_W, false, true)
	K.at(four, (ribbonW - (x + SMALL_W)) / 2, 0, x + SMALL_W, K.PAD + RIB_H + K.LIP + 18)
	ribbon.Size = UDim2.fromOffset(ribbonW, K.PAD + RIB_H + K.LIP + 18)
end

local function setWing(w: Wing, name: string, score: number, color: Color3, mine: boolean)
	w.p.root.Visible = true
	K.paint(w.p, color)
	w.name.Text = string.upper(name)
	w.score.Text = tostring(score)
	w.you.Visible = mine
end

-- FFA: your score against the leader (or, when you lead, the nearest challenger; "TIED" on a tie).
local function ffaPair(scores: { HudView.Score }): (HudView.Score?, HudView.Score?, string)
	local me: HudView.Score? = nil
	local best: HudView.Score? = nil
	for _, s in scores do
		if s.mine then
			me = s
		elseif not best or s.score > best.score then
			best = s
		end
	end
	if not me or not best then
		return me, nil, ""
	end
	local tag = if best.score > me.score then "LEADER" elseif best.score == me.score then "TIED" else "NEXT"
	return me, best, tag
end

local function clockText(t: string): string
	return if string.match(t, "^%d:%d%d$") then "0" .. t else t
end

local function updateRibbon(view: HudView.View)
	local n = #view.scores
	ribbon.Visible = view.active and n > 0
	if not ribbon.Visible then
		return
	end
	local isFour = not view.ffa and n > 2
	two.Visible = not isFour
	four.Visible = isFour
	local clock = if isFour then clock4 else clock2
	clock.Text = clockText(view.clock)
	clock.TextSize = if #clock.Text > 6 then 17 else 32
	clock.FontFace = if #clock.Text > 6 then K.HEAVY else K.ROUND
	clock.TextColor3 = if view.suddenDeath then GOLD else WHITE
	if isFour then
		for i, w in wings4 do
			local s = view.scores[i]
			w.p.root.Visible = s ~= nil
			if s then
				setWing(w, s.label, s.score, s.color, s.mine)
			end
		end
	else
		local a, b: HudView.Score?
		if view.ffa then
			local me, other, tag = ffaPair(view.scores)
			a = me
			b = other
			if me then
				setWing(wings2[1], "YOU", me.score, me.color, false)
			end
			if other then
				setWing(wings2[2], tag, other.score, other.color, false)
				wings2[2].name.Text = tag .. " " .. string.upper(other.label)
			end
		else
			a, b = view.scores[1], view.scores[2]
			if a then
				setWing(wings2[1], a.label, a.score, a.color, a.mine)
			end
			if b then
				setWing(wings2[2], b.label, b.score, b.color, b.mine)
			end
		end
		wings2[1].p.root.Visible = a ~= nil
		wings2[2].p.root.Visible = b ~= nil
		local ca = if a then a.color else WHITE
		local cb = if b then b.color else WHITE
		stripes[1].BackgroundColor3, stripes[2].BackgroundColor3 = ca, ca
		stripes[3].BackgroundColor3, stripes[4].BackgroundColor3 = cb, cb
	end
	ChatClear.place(gui, ribbon, ribbonScale, ribbonW, 10)
	ribbonScale.Scale = math.min(K.scaleFor(gui, 0.55, 1.2), ribbonScale.Scale)
end

-- Possession chip and hint (non-carriers) ---------------------------------------------------------

local CHIP_W, CHIP_H = 320, 44
local chip: Frame
local chipScale: UIScale
local chipPlate: K.Plate
local chipText: TextLabel
local chipTime: TextLabel
local chipCore: ImageLabel
local hint: TextLabel

local function buildChip(parent: Instance)
	chip = K.box(parent, "Possession")
	chip.AnchorPoint = Vector2.new(0.5, 0)
	chip.Size = UDim2.fromOffset(CHIP_W, K.PAD + CHIP_H + K.LIP)
	chipScale = Instance.new("UIScale")
	chipScale.Parent = chip
	chipPlate = K.plate(chip, "Plate", 0, K.PAD, CHIP_W, CHIP_H, GUN)
	chipCore = K.icon(chipPlate.face, "core", 32, UDim2.new(0, 20, 0.5, 0), Vector2.new(0, 0.5))
	chipText = K.text(chipPlate.face, "Who", K.HEAVY, 15, WHITE)
	K.at(chipText, 58, 0, CHIP_W - 58 - 78, CHIP_H)
	chipText.TextXAlignment = Enum.TextXAlignment.Left
	chipText.TextTruncate = Enum.TextTruncate.AtEnd
	chipTime = K.text(chipPlate.face, "Secs", K.ROUND, 21, GOLD)
	K.at(chipTime, CHIP_W - 84, 0, 64, CHIP_H)
	chipTime.TextXAlignment = Enum.TextXAlignment.Right
	chipTime.RichText = true

	hint = K.text(parent, "Hint", K.BOLD, 15, WHITE, 2)
	hint.AnchorPoint = Vector2.new(0.5, 0)
	hint.Size = UDim2.fromOffset(700, 22)
end

local function updateChip(view: HudView.View, top: number)
	local p = view.possession
	local f = view.fuse
	local show = view.active and not view.carrying and f ~= nil and (p == "team" or p == "enemy" or p == "loose")
	chip.Visible = show
	local s = K.scaleFor(gui, 0.6, 1.15)
	chipScale.Scale = s
	chip.Position = UDim2.new(0.5, 0, 0, top)
	if show and f then
		if p == "loose" then
			chipText.Text = "BOMB LOOSE - GRAB IT"
			chipText.TextColor3 = WHITE
			chipTime.Text = ("❚❚ %s<font size=\"14\">s</font>"):format(fmtFuse(f.left))
			chipTime.TextColor3 = K.DIM
		else
			local who = if view.carrierName then string.upper(view.carrierName) else "?"
			chipText.Text = (if p == "team" then "ESCORT " else "STOP ") .. who
			chipText.TextColor3 = if p == "enemy" then K.ORANGE:Lerp(RED, 0.3) else BLUE
			chipTime.Text = ("%s<font size=\"14\">s</font>"):format(fmtFuse(f.left))
			chipTime.TextColor3 = fuseColor(f.left, f.duration)
		end
		chipCore.ImageTransparency = if p == "loose" then 0.35 else 0
	end
	hint.Visible = view.active and not view.carrying and view.hint ~= "" and not show
	hint.Text = view.hint
	hint.Position = UDim2.new(0.5, 0, 0, top)
end

-- Fuse ring ---------------------------------------------------------------------------------------

local RING_D, SEGMENTS = 128, 12
local fuseBox: Frame
local fuseScale: UIScale
local fuseNum: TextLabel
local fuseWarn: Frame
local fuseBanner: Frame
local updateShield: ShieldHud.Update
local segs: { { back: Frame, fill: Frame } } = {}

local function bar(parent: Instance, cx: number, cy: number, w: number, h: number, deg: number, color: Color3): Frame
	local f = K.box(parent, "Seg", color)
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromOffset(cx, cy)
	f.Size = UDim2.fromOffset(w, h)
	f.Rotation = deg
	return f
end

local function buildFuse(parent: Instance)
	fuseBox = K.box(parent, "Fuse")
	fuseBox.AnchorPoint = Vector2.new(0.5, 0)
	fuseBox.Size = UDim2.fromOffset(RING_D, RING_D + 40)
	fuseScale = Instance.new("UIScale")
	fuseScale.Parent = fuseBox
	local lip = K.box(fuseBox, "Lip", NAVY)
	K.at(lip, 0, K.LIP, RING_D, RING_D)
	K.corner(lip)
	local disc = K.box(fuseBox, "Disc", NAVY)
	K.at(disc, 0, 0, RING_D, RING_D)
	K.corner(disc)
	local inner = K.box(fuseBox, "Inner", GUN)
	inner.AnchorPoint = Vector2.new(0.5, 0.5)
	inner.Position = UDim2.fromOffset(RING_D / 2, RING_D / 2)
	inner.Size = UDim2.fromOffset(RING_D - 40, RING_D - 40)
	K.corner(inner)
	-- Twelve segments clockwise from twelve o'clock, each a short bar tangent to the ring; the one
	-- being spent fills partly.
	local r = RING_D / 2 - 11
	local arc = 2 * r * math.sin(math.rad(360 / SEGMENTS / 2 - 2.2))
	for i = 1, SEGMENTS do
		local a = math.rad((i - 0.5) * 360 / SEGMENTS)
		local back = bar(fuseBox, RING_D / 2 + r * math.sin(a), RING_D / 2 - r * math.cos(a), arc, 11, math.deg(a), Color3.fromHex("323A49"))
		local fill = K.box(back, "Fill", WHITE)
		fill.Size = UDim2.fromScale(1, 1)
		table.insert(segs, { back = back, fill = fill })
	end
	fuseNum = K.text(fuseBox, "Secs", K.ROUND, 36, WHITE)
	K.at(fuseNum, 0, 0, RING_D, RING_D)
	fuseNum.RichText = true
	-- Under two seconds: a red "!" badge (a symbol, not colour alone).
	fuseWarn = K.box(fuseBox, "Warn", RED)
	fuseWarn.AnchorPoint = Vector2.new(0.5, 0.5)
	fuseWarn.Position = UDim2.fromOffset(RING_D - 12, 14)
	fuseWarn.Size = UDim2.fromOffset(28, 28)
	K.corner(fuseWarn)
	K.stroke(fuseWarn, NAVY, 3)
	local bang = K.text(fuseWarn, "Bang", K.ROUND, 20, WHITE)
	bang.Text = "!"
	local tagW = 196
	local tag, tagText = K.tag(fuseBox, "Banner", (RING_D - tagW) / 2, RING_D + 8, tagW, "YOU HAVE THE BOMB", NAVY, GOLD)
	tag.root.ZIndex = 2
	tagText.TextSize = 13
	fuseBanner = tag.root
	updateShield = ShieldHud.mount(parent)
end

local TILE_W, TILE_H, TILE_GAP = 128, 92, 14
local tilesRow: Frame
local tilesScale: UIScale

local function updateFuse(view: HudView.View)
	local f = view.fuse
	local show = view.active and view.carrying and f ~= nil
	fuseBox.Visible = show
	local s = K.scaleFor(gui, 0.6, 1.15)
	local screenH = Screen.size(gui).Y
	local tilesTop = screenH - math.floor(screenH * 0.05) - (if tilesRow.Visible then (TILE_H + K.LIP + 12) * s else 0)
	fuseBanner.Visible = view.shieldHits == nil
	local plateScale = ShieldHud.scale(view, s)
	local plateTop = tilesTop - ShieldHud.slot * plateScale - (if tilesRow.Visible then K.PAD * s else 0)
	updateShield(view, plateTop, plateScale)
	if not show or not f then
		return
	end
	local color = fuseColor(f.left, f.duration)
	local frac = math.clamp(f.left / math.max(f.duration, 0.1), 0, 1) * SEGMENTS
	for i, segment in segs do
		local k = math.clamp(frac - (i - 1), 0, 1)
		segment.fill.Visible = k > 0
		segment.fill.Size = UDim2.fromScale(k, 1)
		segment.fill.BackgroundColor3 = color
	end
	fuseNum.Text = ("%s<font size=\"18\">s</font>"):format(fmtFuse(f.left))
	fuseNum.TextColor3 = color
	local critical = f.left <= 2 * f.duration / 12
	fuseWarn.Visible = critical
	local pulse = if critical and not view.reducedMotion and not f.paused then 1 + 0.035 * math.abs(math.sin(view.now * 9)) else 1
	fuseScale.Scale = s * pulse
	-- Keep the pulsing disc's lip above the stationary shield plate.
	local y = if view.shieldHits then plateTop - (RING_D + K.LIP + 2) * fuseScale.Scale else tilesTop - (RING_D + 44) * s
	fuseBox.Position = UDim2.new(0.5, 0, 0, y)
end

-- Ability tiles -----------------------------------------------------------------------------------

type Tile = {
	p: K.Plate,
	scale: UIScale,
	icons: { [string]: ImageLabel },
	verb: TextLabel,
	key: Frame,
	keyText: TextLabel,
	secs: TextLabel,
	lock: ImageLabel,
	bar: Frame,
	barFill: Frame,
	count: Frame,
	countText: TextLabel,
	lastState: string,
	popAt: number,
}

local tiles: { [string]: Tile } = {}
local ICON_FOR = { Swing = "swing", Bash = "bash", Parry = "parry", Dash = "dash", Blink = "blink", Grapple = "grapple", Shockwave = "shockwave",
	Rewind = "rewind", Barricade = "barricade", Pad = "pad", Tether = "tether", Slick = "slick", Throw = "throw", Mine = "mine" }

local function buildTile(parent: Instance, id: string, x: number): Tile
	local holder = K.box(parent, id)
	K.at(holder, x, 0, TILE_W, K.PAD + TILE_H + K.LIP)
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	local p = K.plate(holder, "Plate", 0, K.PAD, TILE_W, TILE_H, GUN)
	local icons: { [string]: ImageLabel } = {}
	for key, name in ICON_FOR do
		local im = K.icon(p.face, name, 54, UDim2.new(0.5, 4, 0, 8), Vector2.new(0.5, 0))
		im.Name = key
		im.Visible = false
		icons[key] = im
	end
	local verb = K.text(p.face, "Verb", K.HEAVY, 16, WHITE)
	K.at(verb, 0, TILE_H - 30, TILE_W - 8, 22)
	local secs = K.text(p.face, "Secs", K.ROUND, 34, WHITE, 2.5)
	K.at(secs, 6, 12, TILE_W - 8, 40)
	local lock = K.icon(p.face, "lock", 30, UDim2.new(1, -22, 0, 8), Vector2.new(1, 0))
	lock.ZIndex = 4
	-- The recovering bar under the verb (cooldowns).
	local track = K.box(p.face, "Track", NAVY)
	K.at(track, 24, TILE_H - 8, TILE_W - 52, 5)
	K.corner(track, 2)
	local fill = K.box(track, "Fill", WHITE)
	fill.Size = UDim2.fromScale(0, 1)
	K.corner(fill, 2)
	-- Charges left, on the icon's shoulder (only for an ability that has them).
	local count = K.box(p.face, "Charges", WHITE)
	K.at(count, 92, 38, 26, 26) -- under the padlock
	count.ZIndex = 5
	count.Visible = false
	K.corner(count, 13)
	K.stroke(count, NAVY, 2)
	local countText = K.text(count, "Text", K.HEAVY, 17, NAVY)
	countText.Size = UDim2.fromScale(1, 1)
	countText.ZIndex = 5
	-- The input hint, a white key cap over the top-right corner.
	local key = K.box(holder, "Key", WHITE)
	key.AnchorPoint = Vector2.new(1, 0)
	key.Position = UDim2.new(1, -2, 0, -10)
	key.Size = UDim2.fromOffset(40, 20)
	key.AutomaticSize = Enum.AutomaticSize.X
	key.ZIndex = 5
	K.corner(key, 4)
	K.stroke(key, NAVY, 2)
	local kpad = Instance.new("UIPadding")
	kpad.PaddingLeft = UDim.new(0, 6)
	kpad.PaddingRight = UDim.new(0, 6)
	kpad.Parent = key
	local keyText = K.text(key, "Text", K.HEAVY, 11, NAVY)
	keyText.Size = UDim2.new(0, 0, 1, 0)
	keyText.AutomaticSize = Enum.AutomaticSize.X
	keyText.ZIndex = 5
	key.Size = UDim2.fromOffset(0, 20)
	return { p = p, scale = scale, icons = icons, verb = verb, key = key, keyText = keyText, secs = secs, lock = lock, bar = track, barFill = fill, count = count, countText = countText, lastState = "", popAt = -1 }
end

local function buildTiles(parent: Instance)
	tilesRow = K.box(parent, "Abilities")
	tilesRow.AnchorPoint = Vector2.new(0.5, 1)
	local w = 3 * TILE_W + 2 * TILE_GAP
	tilesRow.Size = UDim2.fromOffset(w, K.PAD + TILE_H + K.LIP)
	tilesScale = Instance.new("UIScale")
	tilesScale.Parent = tilesRow
	for i, id in { "Parry", "Swing", "Dash" } do
		tiles[id] = buildTile(tilesRow, id, (i - 1) * (TILE_W + TILE_GAP))
	end
end

local function updateTile(t: Tile, a: HudView.Ability, now: number)
	local st = a.state
	local isBash = a.id == "Swing" and a.title == "BASH"
	local body, ink = GUN, WHITE
	local cooling = st == "cooldown" or st == "missed" or st == "recovering"
	if st == "ready" then
		body = if isBash then GOLD else BLUE
		ink = NAVY
	elseif st == "locked" or st == "off" then
		body = K.LOCKED
		ink = K.DIM
	end
	if st ~= t.lastState then
		if t.lastState == "ready" and (st == "cooldown" or st == "missed") then
			t.popAt = now
		end
		t.lastState = st
	end
	local pop = math.max(0, 1 - (now - t.popAt) / 0.18)
	t.scale.Scale = 1 + 0.08 * pop
	K.paint(t.p, body:Lerp(WHITE, 0.45 * pop))
	t.verb.Text = if st == "missed" then "MISSED" elseif st == "off" then a.title .. " OFF" else a.title
	t.verb.TextColor3 = if st == "missed" then RED else ink
	t.secs.Visible = cooling
	local charges, recharge = a.charges, a.recharge
	t.count.Visible = charges ~= nil
	t.countText.Text = tostring(charges or "")
	t.bar.Visible = cooling or recharge ~= nil
	if not cooling and recharge then -- usable, with a charge still on its way back
		t.barFill.Size = UDim2.fromScale(recharge, 1)
		t.barFill.BackgroundColor3 = WHITE
	end
	if cooling then
		t.secs.Text = ("%.1f"):format(a.left)
		t.secs.TextColor3 = if st == "missed" then RED elseif st == "recovering" then K.ORANGE else WHITE
		t.barFill.Size = UDim2.fromScale(1 - a.left / math.max(a.total, 0.05), 1)
		t.barFill.BackgroundColor3 = if st == "missed" then RED elseif st == "recovering" then K.ORANGE else WHITE
	end
	t.lock.Visible = st == "locked"
	t.key.Visible = st == "ready" and a.key ~= ""
	t.keyText.Text = a.key
	local want = if a.id == "Swing" then (if isBash then "Bash" else "Swing")
		elseif a.id == "Dash" then string.upper(string.sub(a.title, 1, 1)) .. string.lower(string.sub(a.title, 2))
		else a.id
	if not t.icons[want] then
		want = a.id
	end
	local dim = st == "locked" or st == "off"
	for name, ic in t.icons do
		ic.Visible = name == want and not cooling
		ic.ImageColor3 = if dim then Color3.fromRGB(110, 114, 122) else Color3.new(1, 1, 1)
		ic.ImageTransparency = if dim then 0.45 else 0
	end
end

local function updateTiles(view: HudView.View)
	-- On touch the existing action buttons already show these; don't duplicate them.
	local touch = view.touch == true or UserInputService.PreferredInput == Enum.PreferredInput.Touch
	tilesRow.Visible = view.showAbilities and not touch
	if not tilesRow.Visible then
		return
	end
	tilesScale.Scale = K.scaleFor(gui, 0.6, 1.15)
	tilesRow.Position = UDim2.new(0.5, 0, 1, -math.floor(Screen.size(gui).Y * 0.05))
	for _, a in view.abilities do
		local t = tiles[a.id]
		if t then
			updateTile(t, a, view.now)
		end
	end
end

-- Goal markers ------------------------------------------------------------------------------------

type Marker = { root: Frame, scale: UIScale, dist: TextLabel }
local markers: { Marker } = {}

local function buildMarker(parent: Instance): Marker
	local m = K.box(parent, "GoalMarker")
	m.AnchorPoint = Vector2.new(0.5, 1)
	m.Size = UDim2.fromOffset(120, 64)
	local scale = Instance.new("UIScale")
	scale.Parent = m
	local tag = K.plate(m, "Tag", 6, K.PAD, 108, 26, NAVY)
	K.icon(tag.face, "goal", 22, UDim2.new(0, 18, 0.5, 0), Vector2.new(0, 0.5))
	local t = K.text(tag.face, "Text", K.HEAVY, 14, WHITE)
	K.at(t, 40, 0, 56, 26)
	t.Text = "SCORE"
	-- A gold chevron pointing down at the goal.
	for _, side in { -1, 1 } do
		local b = K.box(m, "Chevron", GOLD)
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.Position = UDim2.fromOffset(60 + side * 5, 41)
		b.Size = UDim2.fromOffset(5, 15)
		b.Rotation = -side * 50
		K.stroke(b, NAVY, 1.5)
	end
	local dist = K.text(m, "Dist", K.ROUND, 13, WHITE, 2)
	K.at(dist, 0, 48, 120, 16)
	m.Visible = false
	return { root = m, scale = scale, dist = dist }
end

local function updateMarkers(view: HudView.View)
	if #view.goals == 0 then
		for _, m in markers do
			m.root.Visible = false
		end
		return
	end
	local cam = Workspace.CurrentCamera
	local inset = GuiService:GetGuiInset()
	local screen = Screen.size(gui)
	local s = K.scaleFor(gui, 0.6, 1.1)
	for i, m in markers do
		local pos = view.goals[i]
		local shown = false
		if pos and cam and view.carrying and view.active then
			local p, onScreen = cam:WorldToViewportPoint(pos + Vector3.new(0, 7, 0))
			if p.Z > 0 then
				local x = math.clamp(p.X - inset.X, 60, screen.X - 60)
				local y = math.clamp(p.Y - inset.Y, 130, screen.Y - 60)
				m.root.Position = UDim2.fromOffset(x, y)
				m.scale.Scale = s * (if onScreen then 1 else 0.8)
				m.dist.Text = ("%d m"):format(math.floor((pos - cam.CFrame.Position).Magnitude / 3.57 + 0.5))
				shown = true
			end
		end
		m.root.Visible = shown
	end
end

-- Module API ----------------------------------------------------------------------------------------

function HudCore.mount(screenGui: ScreenGui)
	gui = screenGui
	root = K.box(screenGui, "HudCore")
	root.Size = UDim2.fromScale(1, 1)
	root.Visible = false
	buildRibbon(root)
	buildChip(root)
	buildFuse(root)
	buildTiles(root)
	for _ = 1, 4 do
		table.insert(markers, buildMarker(root))
	end
end

function HudCore.setVisible(on: boolean)
	if root and root.Visible ~= on then
		root.Visible = on
	end
end

function HudCore.update(view: HudView.View)
	updateRibbon(view)
	local top = 10 + (K.PAD + RIB_H + K.LIP + 24) * ribbonScale.Scale
	updateChip(view, if ribbon.Visible then top else 10)
	updateTiles(view)
	updateFuse(view)
	updateMarkers(view)
end

return HudCore
