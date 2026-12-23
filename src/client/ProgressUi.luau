--!strict
-- Progression on screen (server/Progress; Config.Progress):
--  * separate level and coin plates on the lobby rail;
--  * reward pops during a match ("+5 K.O.") the moment the server counts them;
--  * the payout panel after a match: each line counts up, the XP bar fills, level-ups burst;
--  * ProgressUi.state, the latest snapshot, for the menu panels (MenuUi) and anyone else, with
--    ProgressUi.changed fired whenever it updates.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local Controls = require(script.Parent.Controls)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local State = require(script.Parent.State)
local Fx = require(script.Parent.Fx)
local ProgressRules = require(Shared.Rules.ProgressRules)
local CombatRules = require(Shared.Rules.CombatRules)
local Icons = require(script.Parent.Icons)
local CoreKit = require(script.Parent.CoreKit)
local RewardCues = require(Shared.Rules.RewardCues)
local LevelBadge = require(script.Parent.LevelBadge)
local Screen = require(script.Parent.Screen)

local Palette = Config.Palette
local C = Config.Progress
local player = Players.LocalPlayer

local ProgressUi = {}
ProgressUi.state = nil :: any
ProgressUi.changed = Instance.new("BindableEvent")

local function corner(f: GuiObject, r: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 10)
	c.Parent = f
end

local function stroke(f: GuiObject, color: Color3, thickness: number, transparency: number?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = f
end

local function text(parent: Instance, value: string, size: UDim2, pos: UDim2, font: Enum.Font, color: Color3?, textSize: number?): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = size
	t.Position = pos
	t.Font = font
	t.Text = value
	t.TextColor3 = color or Palette.WarmWhite
	t.TextStrokeTransparency = 0.6
	if textSize then
		t.TextSize = textSize
	else
		t.TextScaled = true
	end
	t.Parent = parent
	return t
end

-- The ability in your dash slot ("dash" until the server says otherwise) and its display name.
function ProgressUi.active(): string
	local s = ProgressUi.state
	return if s and type(s.active) == "string" and not State.lesson then s.active else C.DefaultAbility -- the tutorial teaches the dash
end
function ProgressUi.abilityName(): string
	local item = C.Items[ProgressUi.active()]
	return if item then item.tile or item.name else "Dash"
end
-- Charges left on the equipped ability at server time `now`, how far along the next one is (0..1, nil
-- when full) and the seconds each takes. nil: it has no charges.
function ProgressUi.charges(now: number): (number?, number?, number)
	local id = ProgressUi.active()
	local spec = (Config.Abilities :: any)[id]
	if not spec or not spec.Charges then
		return nil, nil, 0
	end
	-- 0.05: the HUD calls a cooldown done that much early, and clocks differ a little.
	local left, nextIn = CombatRules.chargesLeft(State.cooldownReadyAt[id] or 0, now + 0.05, spec.Cooldown, spec.Charges)
	return left, if nextIn > 0 then 1 - nextIn / spec.Cooldown else nil, spec.Cooldown
end

-- A thousands-separated number ("1,500").
function ProgressUi.format(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end
local fmt = ProgressUi.format

-- An XP bar: a track and a fill (0-1) inside `parent`.
local function bar(parent: Instance, size: UDim2, pos: UDim2): (Frame, Frame)
	local track = Instance.new("Frame")
	track.Size = size
	track.Position = pos
	track.BackgroundColor3 = CoreKit.NAVY
	track.BackgroundTransparency = 0
	track.BorderSizePixel = 0
	track.Parent = parent
	corner(track, 6)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Palette.Green -- XP is green in Core Plate
	fill.BorderSizePixel = 0
	fill.Parent = track
	corner(fill, 6)
	return track, fill
end

-- The two plates share one snapshot subscription. Folding moves them side by side
-- without shrinking the coin shop hit area or abbreviating the balance.
function ProgressUi.badge(parent: Instance)
	local K = CoreKit
	local level = K.panel(parent, "Level", 0, 0, 292, 36, K.GUN, 9, 6)
	local wallet = K.panel(parent, "Coins", 0, 48, 292, 60, K.GUN, 10, 7)
	local emblem = K.icon(level.face, "level", 34)
	local lv = K.text(level.face, "Level", K.HEAVY, 16, K.WHITE)
	lv.TextScaled = true
	local status = K.text(level.face, "Progress", K.BOLD, 12, K.DIM)
	status.TextXAlignment = Enum.TextXAlignment.Right
	local track, fill = bar(level.face, UDim2.new(), UDim2.new())
	local coin = K.icon(wallet.face, "coin", 50)
	local balance = K.text(wallet.face, "Balance", K.ROUND, 36, K.GOLD, 2)
	balance.TextScaled = true
	balance.TextWrapped = false
	local plus = K.hit(wallet.face, "BuyCoins")
	local inset = K.box(plus, "Inset", K.NAVY)
	K.corner(inset, 9)
	local horizontal = K.box(inset, "Horizontal", K.GREEN)
	local vertical = K.box(inset, "Vertical", K.GREEN)
	K.corner(horizontal, 2)
	K.corner(vertical, 2)
	local function highlight()
		inset.BackgroundColor3 = K.STEEL
	end
	local function dim()
		inset.BackgroundColor3 = K.NAVY
	end
	plus.MouseEnter:Connect(highlight)
	plus.MouseLeave:Connect(dim)
	plus.SelectionGained:Connect(highlight)
	plus.SelectionLost:Connect(dim)

	local folded = false
	local function refresh()
		local s = ProgressUi.state
		local ready = s and s.loaded
		local warning = if not ready then "Loading..." elseif s.offline or not s.saving then "Not saving" else nil
		lv.Text = if ready then (if folded then "LVL " else "LEVEL ") .. s.level else "LVL –"
		LevelBadge.letter(lv, if ready then s.level else 1)
		balance.Text = if ready then fmt(s.coins) else "–"
		status.Text = warning or (if folded then "XP" else ("%d / %d XP"):format(s.xpInto, s.xpNeed))
		status.TextColor3 = if warning then K.ORANGE else K.WHITE
		local ratio = if ready then s.xpInto / math.max(1, s.xpNeed) else 0
		fill.Size = UDim2.fromScale(math.clamp(ratio, 0, 1), 1)
	end
	local function place(p: CoreKit.Panel, x: number, y: number, w: number, h: number)
		K.at(p.root, x, y, w, h + K.LIP)
		p.face.Size = UDim2.fromOffset(w, h)
		p.lip.Size = p.face.Size
	end
	local function layout(compact: boolean, w: number)
		folded = compact
		local side = if compact then math.floor(w * 0.34) else w
		local cw = if compact then w - side - 10 else w
		place(level, 0, 0, side, if compact then 44 else 36)
		place(wallet, if compact then side + 10 else 0, if compact then 0 else 48, cw, if compact then 44 else 60)
		if compact then
			K.at(emblem, 4, 1, 22, 22)
			K.at(lv, 28, 3, side - 33, 17)
			K.at(track, 8, 34, side - 16, 6)
			K.at(status, 0, 20, side - 8, 14)
			K.at(coin, 3, 8, 28, 28)
			K.at(balance, 33, 10, cw - 79, 24)
			K.at(plus, cw - 44, 0, 44, 44)
			K.at(inset, 4, 4, 36, 36)
			K.at(horizontal, 5, 14, 26, 8)
			K.at(vertical, 14, 5, 8, 26)
		else
			K.at(emblem, 4, 1, 34, 34)
			K.at(lv, 40, 7, 82, 22)
			K.at(track, 132, 21, side - 144, 9)
			K.at(status, 132, 3, side - 144, 16)
			K.at(coin, 6, 5, 50, 50)
			K.at(balance, 58, 9, cw - 122, 42)
			K.at(plus, cw - 56, 5, 50, 50)
			K.at(inset, 1, 1, 48, 48)
			K.at(horizontal, 6, 19, 36, 10)
			K.at(vertical, 19, 6, 10, 36)
		end
		refresh()
	end
	ProgressUi.changed.Event:Connect(refresh)
	local function show(on: boolean)
		level.root.Visible, wallet.root.Visible = on, on
	end
	return { plus = plus, layout = layout, show = show }
end

-- Pops ------------------------------------------------------------------------------------------------

local popGui: ScreenGui? = nil
local popStack: { Frame } = {}
local lastPop: { label: string, at: number, coins: number, xp: number, frame: Frame, text: TextLabel }? = nil

local function pop(info: any)
	local gui = popGui
	if not gui then
		return
	end
	local now = os.clock()
	local last = lastPop
	-- The same reward twice in a row within 0.8 s: one line ("+10 K.O. x2").
	if last and last.label == info.label and now - last.at < 0.8 and last.frame.Parent then
		last.coins += info.coins
		last.xp += info.xp or 0
		last.at = now
		last.text.Text = ("+%d  %s   +%d XP"):format(last.coins, info.label, last.xp)
		return
	end
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 1)
	f.Size = UDim2.fromOffset(300, 34)
	f.Position = UDim2.new(0.5, 0, 0.78, 0)
	f.BackgroundTransparency = 1
	f.Parent = gui
	local t = text(f, ("+%d  %s   +%d XP"):format(info.coins, info.label, info.xp or 0), UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), Enum.Font.FredokaOne, Palette.CoreGold, 26)
	t.TextStrokeTransparency = 0.25
	local scale = Instance.new("UIScale")
	scale.Scale = 1.5
	scale.Parent = f
	TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	table.insert(popStack, 1, f)
	for i, other in popStack do
		other.Position = UDim2.new(0.5, 0, 0.78, -(i - 1) * 32)
	end
	lastPop = { label = info.label, at = now, coins = info.coins, xp = info.xp or 0, frame = f, text = t }
	Fx.ui("UIClick", 1.5)
	task.delay(1.4, function()
		local tw = TweenService:Create(t, TweenInfo.new(0.35), { TextTransparency = 1, TextStrokeTransparency = 1 })
		tw:Play()
		tw.Completed:Wait()
		local i = table.find(popStack, f)
		if i then
			table.remove(popStack, i)
		end
		f:Destroy()
	end)
end

-- The payout panel -----------------------------------------------------------------------------------

local payGui: ScreenGui? = nil
type Display = { panel: Frame, step: (number, boolean) -> () }
local display: Display? = nil

function ProgressUi.rewardsVisible(): boolean
	return display ~= nil and payGui ~= nil and payGui.Enabled and not State.overlayOpen
		and not State.inMatch() and not State.inPractice()
end

local function closeReport()
	if display then
		display.panel:Destroy()
		display = nil
	end
end

-- Where the XP bar sits for `xp` in total (0-1 within the level).
local function xpFraction(xp: number): number
	local _, into, need = ProgressRules.level(C, xp)
	return math.clamp(into / math.max(1, need), 0, 1)
end

local function showReport(report: any)
	local gui = payGui
	if not gui then
		return
	end
	closeReport()
	local lines = report.lines or {}
	local W, ROW = 440, 26
	local h = 64 + #lines * ROW + 78 + (if #report.rewards > 0 or (report.cases or 0) > 0 then 34 else 0)
	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 1)
	panel.Size = UDim2.fromOffset(W, h)
	panel.BackgroundColor3 = Palette.Gunmetal
	panel.BackgroundTransparency = 0
	panel.Parent = gui
	corner(panel, 14)
	stroke(panel, CoreKit.NAVY, CoreKit.INK)
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	local lastSize: Vector2? = nil
	local function fit()
		local s = gui.AbsoluteSize
		if lastSize == s then
			return
		end
		lastSize = s
		-- Leave the top clear for the vote and the left edge for the folded menu rail.
		local left = if s.X >= 600 then 320 * Screen.scale() + Screen.edge(gui) else 10
		local room = math.max(1, s.Y - 40 - math.max(127, s.Y * 0.30))
		scale.Scale = math.max(0.01, math.min(Screen.scale(), (s.X - left - 10) / W, room / h))
		panel.Position = UDim2.fromOffset(math.max(s.X / 2, left + W * scale.Scale / 2), s.Y - 12)
	end
	Icons.image(panel, if report.firstWin then "win" else "reward", 38, UDim2.fromOffset(14, 6))
	local title = text(panel, if report.firstWin then "FIRST WIN OF THE DAY!" else "REWARDS", UDim2.new(1, -180, 0, 26), UDim2.fromOffset(58, 10), Enum.Font.FredokaOne, if report.firstWin then Palette.Orange else Palette.CoreGold)
	title.TextXAlignment = Enum.TextXAlignment.Left
	Icons.image(panel, "coin", 28, UDim2.new(1, -16, 0, 11), Vector2.new(1, 0))
	local totalCoins = text(panel, "+0", UDim2.fromOffset(74, 30), UDim2.new(1, -124, 0, 10), Enum.Font.FredokaOne, Palette.CoreGold, 26)
	totalCoins.TextXAlignment = Enum.TextXAlignment.Right

	-- Lines appear one by one; the total counts up with them.
	local y = 48
	local rows = {}
	for _, l in lines do
		local name = text(panel, l.label, UDim2.fromOffset(250, ROW), UDim2.fromOffset(22, y), Enum.Font.GothamBold, nil, 17)
		name.TextXAlignment = Enum.TextXAlignment.Left
		local c = text(panel, ("+%d"):format(l.coins), UDim2.fromOffset(70, ROW), UDim2.new(1, -170, 0, y), Enum.Font.GothamBlack, Palette.CoreGold, 17)
		c.TextXAlignment = Enum.TextXAlignment.Right
		local x = text(panel, if l.xp == 0 then "" else ("+%d XP"):format(l.xp), UDim2.fromOffset(80, ROW), UDim2.new(1, -96, 0, y), Enum.Font.GothamBold, Palette.Green, 15)
		x.TextXAlignment = Enum.TextXAlignment.Right
		for _, t in { name, c, x } do
			t.Visible = false
		end
		table.insert(rows, { name, c, x })
		y += ROW
	end
	y += 8
	local lvLabel = text(panel, "LVL " .. report.levelBefore, UDim2.fromOffset(78, 24), UDim2.fromOffset(20, y), Enum.Font.FredokaOne, Palette.CoreGold, 20)
	lvLabel.TextXAlignment = Enum.TextXAlignment.Left
	LevelBadge.letter(lvLabel, report.levelBefore)
	local _, fill = bar(panel, UDim2.new(1, -120, 0, 14), UDim2.fromOffset(100, y + 5))
	-- The bar runs from where this match began to where it ends (the report carries both totals).
	local endFrac = xpFraction(report.xpAfter or 0)
	local startFrac = xpFraction(report.xpBefore or 0)
	fill.Size = UDim2.fromScale(startFrac, 1)
	y += 34
	local levelUp: TextLabel? = nil
	local earned = report.cases or 0
	if #report.rewards > 0 or earned > 0 then
		local coins = 0
		for _, r in report.rewards do
			coins += r.coins
		end
		local won = if earned == 0 then "" elseif earned == 1 then "+1 FREE CASE" else ("+%d FREE CASES"):format(earned)
		local style = LevelBadge.style(report.levelAfter)
		if style ~= LevelBadge.style(report.levelBefore) then
			won = (if won == "" then "" else won .. "  ") .. "NEW BADGE: " .. style.name
		end
		local words = if #report.rewards == 0 then won
			else ("LEVEL UP! LVL %d  +%d coins%s"):format(report.levelAfter, coins, if won ~= "" then "  " .. won else "")
		levelUp = text(panel, words, UDim2.new(1, -40, 0, 24), UDim2.fromOffset(20, y), Enum.Font.FredokaOne, Palette.Orange)
		levelUp.Visible = false
	end

	local totalXp = text(panel, "+0 XP", UDim2.fromOffset(150, 20), UDim2.fromOffset(20, h - 28), Enum.Font.GothamBold, Palette.Green, 16)
	totalXp.TextXAlignment = Enum.TextXAlignment.Left
	local hint = text(panel, "", UDim2.fromOffset(240, 20), UDim2.new(1, -260, 0, h - 28), Enum.Font.GothamBold, Palette.WarmWhite, 16)
	hint.TextXAlignment = Enum.TextXAlignment.Right
	local hit = CoreKit.hit(panel, "Advance")
	hit.Selectable = false
	local elapsed, held, shown, coins, xp = 0, 0, 0, 0, 0
	local level = report.levelBefore
	local finished = false
	local function step(dt: number, pressed: boolean)
		fit()
		if finished then
			held += dt
			if pressed or held >= C.RewardsHold then
				closeReport()
				return
			end
		else
			elapsed += dt
			local count, lv, fraction, done = ProgressRules.rewardFrame(C, report, elapsed, pressed)
			local quest = report.quests ~= nil and #report.quests > 0 -- finished this match, claimed in Quests
			while shown < count do
				shown += 1
				for _, label in rows[shown] do
					label.Visible = true
				end
				coins += lines[shown].coins
				xp += lines[shown].xp
				totalXp.Text = "+" .. fmt(xp) .. " XP"
				totalCoins.Text = "+" .. fmt(coins)
				if shown == count and quest then
					Fx.ui("QuestComplete")
				elseif not pressed and shown == count then
					Fx.ui("UIClick", 1.2 + shown * 0.05)
				end
			end
			if level ~= lv then
				level = lv
				lvLabel.Text = "LVL " .. lv
				LevelBadge.letter(lvLabel, lv)
				Fx.ui("LevelUp")
			end
			local from = if lv == report.levelBefore then startFrac else 0
			local to = if lv == report.levelAfter then endFrac else 1
			fill.Size = UDim2.fromScale(from + (to - from) * fraction, 1)
			finished = done
			if done and levelUp then
				levelUp.Visible = true
			end
		end
		local action = if Controls.gamepad() then C.RewardsButtonLabel elseif Controls.touch() then "Tap" else "Click"
		hint.Text = action .. (if finished then " to close" else " to skip")
	end
	display = { panel = panel, step = step }
	step(0, false)
	hit.Activated:Connect(function()
		if display and display.panel == panel and ProgressUi.rewardsVisible() then
			step(0, true)
		end
	end)
	if report.firstWin then
		Fx.ui("FirstWin")
	end
end

function ProgressUi.start()
	local playerGui = player:WaitForChild("PlayerGui")
	local pg = Instance.new("ScreenGui")
	pg.Name = "BombRushPops"
	pg.ResetOnSpawn = false
	pg.IgnoreGuiInset = true
	pg.DisplayOrder = 6
	pg.Parent = playerGui
	popGui = pg
	local rg = Instance.new("ScreenGui")
	rg.Name = "BombRushRewards"
	rg.ResetOnSpawn = false
	rg.DisplayOrder = 7
	rg.Parent = playerGui
	payGui = rg

	Net.event("Progress_State").OnClientEvent:Connect(function(snap)
		if type(snap) == "table" then
			local cue = RewardCues.next(ProgressUi.state, snap)
			if cue then
				Fx.ui(cue)
			end
			-- Equipping an Exclusive hammer plays its equip cue (a confirmed change, not the first load).
			local before = ProgressUi.state
			local was = before and before.loaded and type(before.equipped) == "table" and before.equipped.skin
			local now = type(snap.equipped) == "table" and snap.equipped.skin or nil
			local sounds = if type(now) == "string" then (Config.HammerSkins.ExclusiveSounds :: any)[now] else nil
			if was and now ~= was and sounds then
				Fx.ui(sounds.Equip)
			end
			ProgressUi.state = snap
			ProgressUi.changed:Fire()
		end
	end)
	Net.event("Progress_Pop").OnClientEvent:Connect(function(info)
		if type(info) == "table" and type(info.label) == "string" and type(info.coins) == "number" then
			pop(info)
		end
	end)
	-- The report arrives as the match ends; it shows once the ROUND STATS screen is over (back in the
	-- lobby), and goes when the next match starts.
	local queued: { any } = {} -- a delayed profile load can release several payouts together
	Net.event("Progress_Report").OnClientEvent:Connect(function(report)
		if type(report) == "table" and type(report.lines) == "table" and #report.lines > 0 then
			table.insert(queued, report)
		end
	end)
	ContextActionService:BindAction("BR_Rewards", function(_, state)
		local current = display
		if current and state == Enum.UserInputState.Begin and ProgressUi.rewardsVisible()
			and not State.menuOpen and not GuiService.MenuIsOpen and not UserInputService:GetFocusedTextBox()
		then
			current.step(0, true)
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, C.RewardsButton)
	RunService.RenderStepped:Connect(function(dt)
		if State.inMatch() or State.inPractice() then
			closeReport()
		elseif not display and #queued > 0 and not State.overlayOpen then
			showReport(table.remove(queued, 1))
		elseif display and ProgressUi.rewardsVisible() then
			display.step(dt, false)
		end
	end)
	Net.event("Progress_Request"):FireServer("sync") -- in case the first snapshot came before we listened
	-- Pops belong to the match: clear them when it's over.
	RunService.RenderStepped:Connect(function()
		if not State.inMatch() and #popStack > 0 then
			for _, f in popStack do
				f:Destroy()
			end
			table.clear(popStack)
		end
	end)
end

return ProgressUi
