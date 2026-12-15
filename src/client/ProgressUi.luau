--!strict
-- Progression on screen (server/Progress; Config.Progress):
--  * the badge (level, XP bar, coins) above the lobby menu rail;
--  * reward pops during a match ("+5 K.O.") the moment the server counts them;
--  * the payout panel after a match: each line counts up, the XP bar fills, level-ups burst;
--  * ProgressUi.state, the latest snapshot, for the Locker (MenuUi) and anyone else, with
--    ProgressUi.changed fired whenever it updates.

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
local Icons = require(script.Parent.Icons)
local CoreKit = require(script.Parent.CoreKit)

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
	return if s and type(s.active) == "string" then s.active else C.DefaultAbility
end
function ProgressUi.abilityName(): string
	local item = C.Items[ProgressUi.active()]
	return if item then item.name else "Dash"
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

-- The badge -----------------------------------------------------------------------------------------

-- Build the badge into `parent` at `pos` (MenuUi puts it above the rail; 190 x 58).
function ProgressUi.badge(parent: Instance, pos: UDim2): Frame
	local f = Instance.new("Frame")
	f.Name = "ProgressBadge"
	f.Size = UDim2.fromOffset(190, 58)
	f.Position = pos
	f.BackgroundColor3 = Palette.Gunmetal
	f.BackgroundTransparency = 0
	f.Parent = parent
	corner(f, 10)
	stroke(f, CoreKit.NAVY, CoreKit.INK)
	-- Core Plate: the level icon with your level in a gold badge, coins in gold, a green XP bar.
	Icons.image(f, "level", 48, UDim2.fromOffset(2, 2))
	local badge = Instance.new("Frame")
	badge.BackgroundColor3 = Palette.CoreGold
	badge.Position = UDim2.fromOffset(28, 30)
	badge.Size = UDim2.fromOffset(26, 24)
	badge.AutomaticSize = Enum.AutomaticSize.X
	badge.ZIndex = 3
	badge.Parent = f
	corner(badge, 12)
	stroke(badge, CoreKit.NAVY, 2.5)
	local lv = text(badge, "1", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), Enum.Font.FredokaOne, CoreKit.NAVY, 16)
	lv.ZIndex = 3
	local coins = text(f, "0", UDim2.fromOffset(100, 26), UDim2.fromOffset(56, 4), Enum.Font.FredokaOne, Palette.CoreGold, 20)
	coins.TextXAlignment = Enum.TextXAlignment.Right
	Icons.image(f, "coin", 24, UDim2.fromOffset(184, 5), Vector2.new(1, 0)) -- a gold coin after the number
	local _, fill = bar(f, UDim2.fromOffset(122, 10), UDim2.fromOffset(60, 38))
	local warn = text(f, "", UDim2.fromOffset(190, 16), UDim2.fromOffset(0, 60), Enum.Font.GothamBold, Palette.DangerRed, 12)
	warn.TextXAlignment = Enum.TextXAlignment.Left
	local function refresh()
		local s = ProgressUi.state
		if not s then
			return
		end
		warn.Text = if s.offline then "Progress not saved (no data access)"
			elseif not s.loaded then "Loading your progress..."
			elseif not s.saving then "Progress isn't saving right now"
			else ""
		lv.Text = tostring(s.level)
		coins.Text = fmt(s.coins)
		fill.Size = UDim2.fromScale(math.clamp(s.xpInto / math.max(1, s.xpNeed), 0, 1), 1)
	end
	ProgressUi.changed.Event:Connect(refresh)
	refresh()
	return f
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
local payPanel: Frame? = nil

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
	if payPanel then
		payPanel:Destroy()
	end
	local lines = report.lines or {}
	local W, ROW = 440, 26
	local h = 64 + #lines * ROW + 56 + (if #report.rewards > 0 then 34 else 0)
	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 1)
	panel.Position = UDim2.new(0.5, 0, 1, -24)
	panel.Size = UDim2.fromOffset(W, h)
	panel.BackgroundColor3 = Palette.Gunmetal
	panel.BackgroundTransparency = 0
	panel.Parent = gui
	corner(panel, 14)
	stroke(panel, CoreKit.NAVY, CoreKit.INK)
	payPanel = panel
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	local function fit()
		local s = gui.AbsoluteSize
		scale.Scale = math.min(1, (s.X - 20) / W, (s.Y * 0.42) / h)
	end
	fit()
	Icons.image(panel, if report.firstWin then "win" else "reward", 38, UDim2.fromOffset(14, 6))
	local title = text(panel, if report.firstWin then "FIRST WIN OF THE DAY!" else "REWARDS", UDim2.new(1, -230, 0, 30), UDim2.fromOffset(58, 10), Enum.Font.FredokaOne, if report.firstWin then Palette.Orange else Palette.CoreGold, 26)
	title.TextXAlignment = Enum.TextXAlignment.Left
	Icons.image(panel, "coin", 28, UDim2.new(1, -16, 0, 11), Vector2.new(1, 0))
	local totalCoins = text(panel, "+0", UDim2.fromOffset(150, 30), UDim2.new(1, -200, 0, 10), Enum.Font.FredokaOne, Palette.CoreGold, 26)
	totalCoins.TextXAlignment = Enum.TextXAlignment.Right

	-- Lines appear one by one; the total counts up with them.
	local y = 48
	local rows = {}
	for _, l in lines do
		local name = text(panel, l.label, UDim2.fromOffset(250, ROW), UDim2.fromOffset(22, y), Enum.Font.GothamBold, nil, 17)
		name.TextXAlignment = Enum.TextXAlignment.Left
		local c = text(panel, ("+%d"):format(l.coins), UDim2.fromOffset(70, ROW), UDim2.new(1, -170, 0, y), Enum.Font.GothamBlack, Palette.CoreGold, 17)
		c.TextXAlignment = Enum.TextXAlignment.Right
		local x = text(panel, ("+%d XP"):format(l.xp), UDim2.fromOffset(80, ROW), UDim2.new(1, -96, 0, y), Enum.Font.GothamBold, Palette.Green, 15)
		x.TextXAlignment = Enum.TextXAlignment.Right
		for _, t in { name, c, x } do
			t.TextTransparency = 1
			t.TextStrokeTransparency = 1
		end
		table.insert(rows, { name, c, x })
		y += ROW
	end
	y += 8
	local lvLabel = text(panel, "LV " .. report.levelBefore, UDim2.fromOffset(70, 24), UDim2.fromOffset(20, y), Enum.Font.FredokaOne, Palette.CoreGold, 20)
	lvLabel.TextXAlignment = Enum.TextXAlignment.Left
	local _, fill = bar(panel, UDim2.new(1, -110, 0, 14), UDim2.fromOffset(90, y + 5))
	-- The bar runs from where this match began to where it ends (the report carries both totals).
	local endFrac = xpFraction(report.xpAfter or 0)
	fill.Size = UDim2.fromScale(xpFraction(report.xpBefore or 0), 1)
	y += 34
	local levelUp: TextLabel? = nil
	if #report.rewards > 0 then
		local coins = 0
		local unlock = false
		for _, r in report.rewards do
			coins += r.coins
			unlock = unlock or r.unlock == "abilityPick"
		end
		levelUp = text(panel, ("LEVEL UP! LV %d  +%d coins%s"):format(report.levelAfter, coins, if unlock then "  · ABILITY UNLOCKED: open LOCKER" else ""), UDim2.new(1, -40, 0, 28), UDim2.fromOffset(20, y), Enum.Font.FredokaOne, Palette.Orange, 20)
		levelUp.TextTransparency = 1
		levelUp.TextStrokeTransparency = 1
	end

	task.spawn(function()
		local shown = 0
		for i, r in rows do
			task.wait(0.22)
			if not panel.Parent then
				return
			end
			for _, t in r do
				TweenService:Create(t, TweenInfo.new(0.15), { TextTransparency = 0, TextStrokeTransparency = 0.6 }):Play()
			end
			shown += lines[i].coins
			totalCoins.Text = "+" .. fmt(shown)
			Fx.ui("UIClick", 1.2 + i * 0.05)
		end
		task.wait(0.2)
		if not panel.Parent then
			return
		end
		-- XP bar: fill to the top for each level gained, then to where it ends.
		for lv = report.levelBefore, report.levelAfter - 1 do
			TweenService:Create(fill, TweenInfo.new(0.35), { Size = UDim2.fromScale(1, 1) }):Play()
			task.wait(0.4)
			fill.Size = UDim2.fromScale(0, 1)
			lvLabel.Text = "LV " .. (lv + 1)
			Fx.ui("Streak", 1.1)
		end
		TweenService:Create(fill, TweenInfo.new(0.45, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(endFrac, 1) }):Play()
		if levelUp then
			task.wait(0.3)
			TweenService:Create(levelUp, TweenInfo.new(0.2), { TextTransparency = 0, TextStrokeTransparency = 0.4 }):Play()
		end
		task.wait(7)
		if panel.Parent then
			local tw = TweenService:Create(panel, TweenInfo.new(0.4), { BackgroundTransparency = 1 })
			tw:Play()
			for _, d in panel:GetDescendants() do
				if d:IsA("TextLabel") then
					TweenService:Create(d, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
				elseif d:IsA("Frame") then
					TweenService:Create(d, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
				elseif d:IsA("UIStroke") then
					TweenService:Create(d, TweenInfo.new(0.4), { Transparency = 1 }):Play()
				end
			end
			tw.Completed:Wait()
			panel:Destroy()
			if payPanel == panel then
				payPanel = nil
			end
		end
	end)
	if report.firstWin then
		Fx.ui("MatchStart", 1.15)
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
	local queued: any = nil
	Net.event("Progress_Report").OnClientEvent:Connect(function(report)
		if type(report) == "table" and type(report.lines) == "table" and #report.lines > 0 then
			queued = report
		end
	end)
	RunService.RenderStepped:Connect(function()
		local inMatch = State.inMatch() -- through Results too
		if queued and not inMatch then
			local r = queued
			queued = nil
			showReport(r)
		elseif payPanel and inMatch then
			payPanel:Destroy() -- the next match has started
			payPanel = nil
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
