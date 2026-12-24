--!strict
-- Grey-box HUD built from code: score, timer, centre message, objective hint, fuse bar, cooldowns,
-- respawn countdown. The top block (score chips, timer pill, hint) stays top-centre and scales
-- down to clear the chat window (see ChatClear).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local LateJoinRules = require(Shared.Rules.LateJoinRules)
local Net = require(Shared.Net)
local Palette = Config.Palette
local ChatClear = require(script.Parent.ChatClear)
local State = require(script.Parent.State)
local ProgressUi = require(script.Parent.ProgressUi)
local Controls = require(script.Parent.Controls)
local HudView = require(script.Parent.HudView)
local Screen = require(script.Parent.Screen)
local SkidClient = require(script.Parent.SkidClient)
local TouchControls = require(script.Parent.TouchControls)
local CoreKit = require(script.Parent.CoreKit)
local CombatCues = require(script.Parent.CombatCues)
local ShieldFx = require(script.Parent.ShieldFx)

-- Concept C variants, picked by the player attribute BR_Hud (see HudView). "legacy" keeps the
-- grey-box score chips, fuse bar and cooldown list. Each is loaded and built the first time it is picked: together the
-- six that aren't shown were 1,650 hidden instances on every phone.
local VARIANTS: { [string]: () -> any } = {
	claude = function()
		return require(script.Parent.HudClaude)
	end,
	codex = function()
		return require(script.Parent.HudCodex)
	end,
	codexA = function()
		return require(script.Parent.HudConcepts).codexA
	end,
	codexB = function()
		return require(script.Parent.HudConcepts).codexB
	end,
	claudeA = function() -- Claude's "Toybox"
		return require(script.Parent.UiToybox).hud
	end,
	claudeB = function() -- Claude's "Jumbotron"
		return require(script.Parent.UiJumbotron).hud
	end,
	core = function() -- "Core Plate" (art/ui/mockup)
		return require(script.Parent.HudCore)
	end,
}
-- Full UI concepts (HUD + vote, see VoteUi's BR_Vote): their own fixture and layout rules.
local CONCEPTS = { codexA = true, codexB = true, claudeA = true, claudeB = true }
local DEFAULT_VARIANT = "core"

local player = Players.LocalPlayer

local Hud = {}

local function label(parent: Instance, name: string, size: UDim2, pos: UDim2, textSize: number?): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.Size = size
	t.Position = pos
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBlack
	t.TextColor3 = Palette.WarmWhite
	t.TextStrokeTransparency = 0.4
	if textSize then
		t.TextSize = textSize
	else
		t.TextScaled = true
	end
	t.Text = ""
	t.Parent = parent
	return t
end

-- A dark outline for big words over the world (the display font's strokes are thin).
local function outlined(t: TextLabel)
	t.TextStrokeTransparency = 1
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.Color = Palette.Gunmetal
	s.Thickness = 3
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.Parent = t
end

local MIN_BLOCK_W = 200 -- the top block is as wide as its chip row or hint, at least this
local CHIP_H, CHIP_GAP = 34, 6
local CHIP_NAME_SIZE = 16
local CHIP_PAD = 58 -- chip width beyond the name: gaps and the score box
local CHIP_MIN_W, CHIP_MAX_W = 110, 190 -- chips fit their name within these (longer names truncate)
local PANEL = Palette.Gunmetal

local function rounded(frame: GuiObject)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = frame
end

-- One scoreboard entry: colour stripe, side name (truncated), score. Your own side is outlined.
local function scoreChip(parent: Instance, order: number, width: number, name: string, score: number, color: Color3, mine: boolean): Frame
	local chip = Instance.new("Frame")
	chip.Name = "Score" .. order
	chip.LayoutOrder = order
	chip.Size = UDim2.fromOffset(width, CHIP_H)
	-- Broadcast score bug: the side's colour as the plate, its score in a dark box at the end.
	chip.BackgroundColor3 = color:Lerp(PANEL, 0.4)
	chip.BackgroundTransparency = 0.08
	chip.Parent = parent
	rounded(chip)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Palette.WarmWhite
	stroke.Thickness = if mine then 2 else 1
	stroke.Transparency = if mine then 0 else 0.75
	stroke.Parent = chip
	local box = Instance.new("Frame")
	box.Size = UDim2.new(0, 34, 1, -8)
	box.Position = UDim2.new(1, -38, 0, 4)
	box.BorderSizePixel = 0
	box.BackgroundColor3 = PANEL
	box.BackgroundTransparency = 0.1
	box.Parent = chip
	rounded(box)
	local nameLabel = label(chip, "Name", UDim2.new(1, -CHIP_PAD + 4, 1, 0), UDim2.fromOffset(10, 0), CHIP_NAME_SIZE)
	nameLabel.Font = Enum.Font.GothamBlack
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
	nameLabel.TextColor3 = Palette.WarmWhite
	nameLabel.Text = string.upper(name)
	local scoreLabel = label(box, "Points", UDim2.fromScale(1, 1), UDim2.new(), 22)
	scoreLabel.Font = Config.DisplayFont
	scoreLabel.TextColor3 = color:Lerp(Palette.WarmWhite, 0.35)
	scoreLabel.Text = tostring(score)
	return chip
end

-- The match bomb's carrier (their body), if someone has it: a player by user id, a bot by the
-- body the match bomb is welded to.
local function matchCarrier(): Model?
	local b = State.bomb
	if not b or b.state ~= "Carried" then
		return nil
	end
	if typeof(b.carrierUserId) == "number" then
		local p = Players:GetPlayerByUserId(b.carrierUserId)
		return p and p.Character
	end
	local bomb = Workspace:FindFirstChild("Bomb") :: BasePart?
	local root = bomb and not bomb.Anchored and bomb.AssemblyRootPart
	local model = root and root.Parent
	return if model and model:IsA("Model") and model:HasTag("BombCarrier") then model else nil
end

local function formatTime(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	return ("%d:%02d"):format(s // 60, s % 60)
end

function Hud.start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "BombRushHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling -- the Concept C variants layer pieces by sibling ZIndex
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Top block: a row of score chips, the timer pill under it, then the objective hint.
	-- Its width follows the content (chip row or hint, whichever is wider) so it only scales down
	-- as far as it has to.
	local chipsWidth, hintWidth, lastHint = 0, 0, ""
	local function topWidth(): number
		return math.max(MIN_BLOCK_W, chipsWidth, hintWidth)
	end
	local topBlock = Instance.new("Frame")
	topBlock.Name = "TopBlock"
	topBlock.AnchorPoint = Vector2.new(0.5, 0)
	topBlock.Size = UDim2.fromOffset(MIN_BLOCK_W, 108)
	topBlock.BackgroundTransparency = 1
	topBlock.Parent = gui
	local topScale = Instance.new("UIScale")
	topScale.Parent = topBlock

	local top = Instance.new("Frame")
	top.Name = "Scores"
	top.Size = UDim2.new(1, 0, 0, CHIP_H)
	top.Position = UDim2.fromOffset(0, 6)
	top.BackgroundTransparency = 1
	top.Parent = topBlock
	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.HorizontalAlignment = Enum.HorizontalAlignment.Center
	row.Padding = UDim.new(0, CHIP_GAP)
	row.SortOrder = Enum.SortOrder.LayoutOrder
	row.Parent = top

	local timerPill = Instance.new("Frame")
	timerPill.Name = "TimerPill"
	timerPill.AnchorPoint = Vector2.new(0.5, 0)
	timerPill.Position = UDim2.new(0.5, 0, 0, 6 + CHIP_H + 6)
	timerPill.Size = UDim2.fromOffset(96, 30)
	timerPill.BackgroundColor3 = PANEL
	timerPill.BackgroundTransparency = 0.25
	timerPill.Visible = false
	timerPill.Parent = topBlock
	rounded(timerPill)
	local pillStroke = Instance.new("UIStroke")
	pillStroke.Color = Palette.WarmWhite
	pillStroke.Thickness = 1
	pillStroke.Transparency = 0.75
	pillStroke.Parent = timerPill
	local timer = label(timerPill, "Timer", UDim2.fromScale(1, 1), UDim2.new(), 22)
	timer.Font = Config.DisplayFont
	local hint = label(topBlock, "Hint", UDim2.new(1, 0, 0, 22), UDim2.fromOffset(0, 6 + CHIP_H + 6 + 30 + 8), 17)
	hint.Font = Enum.Font.GothamBold
	local centre = label(gui, "Centre", UDim2.fromOffset(700, 70), UDim2.new(0.5, -350, 0.3, 0))
	centre.Font = Config.DisplayFont
	outlined(centre)
	local toast = label(gui, "Toast", UDim2.fromOffset(500, 28), UDim2.new(0.5, -250, 0.3, 80))
	toast.Font = Enum.Font.GothamBold

	-- AFK warning: move (or swing, parry, dash) to cancel it.
	local afkLabel = label(gui, "Afk", UDim2.fromOffset(640, 56), UDim2.new(0.5, -320, 0.56, 0))
	afkLabel.TextColor3 = Palette.CoreGold

	-- Respawn countdown while you're dead. The server sets Players.RespawnTime from the same Config value.
	local respawn = label(gui, "Respawn", UDim2.fromOffset(520, 96), UDim2.new(0.5, -260, 0.45, 0))
	respawn.Font = Config.DisplayFont
	respawn.TextColor3 = Palette.DangerRed
	outlined(respawn)
	local calls = { centre, toast, afkLabel, respawn }
	local callSizes = {}
	for i, call in calls do
		callSizes[i] = call.Size
		call.AnchorPoint = Vector2.new(0.5, 0)
		call.Position = UDim2.new(0.5, 0, call.Position.Y.Scale, call.Position.Y.Offset)
	end
	local deadAt: number? = nil
	local respawnAt: number? = nil
	local function watchCharacter(character: Model)
		deadAt, respawnAt = nil, nil
		-- A new life starts clean: no stale MISSED / RECOVERING from before death.
		State.cooldownReadyAt.ParrySlow = nil
		State.cooldownReadyAt.Recovery = nil
		local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
		if humanoid then
			humanoid.Died:Connect(function()
				if player.Character == character then
					deadAt = deadAt or os.clock()
					CombatCues.hideCalls()
				end
			end)
		end
	end
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		task.spawn(watchCharacter, player.Character)
	end

	Net.event("Fx_Cue").OnClientEvent:Connect(function(kind: string, _: Vector3, extra: any)
		local character = player.Character
		if kind == "eliminate" and character and typeof(extra) == "table"
			and extra.model == character and typeof(extra.respawnAt) == "number"
		then
			respawnAt = extra.respawnAt
			deadAt = deadAt or os.clock()
		end
	end)

	-- Kill feed (top-right, under the Roblox top bar): newest first, 4 lines, each fades after ~4 s.
	local FEED_MAX, FEED_LIFE = 4, 4
	local feed = Instance.new("Frame")
	feed.Name = "KillFeed"
	feed.AnchorPoint = Vector2.new(1, 0)
	feed.Position = UDim2.new(1, -8, 0, 8)
	feed.Size = UDim2.fromOffset(250, 4 * 24)
	feed.BackgroundTransparency = 1
	feed.Parent = gui
	local feedScale = Instance.new("UIScale")
	feedScale.Parent = feed
	local feedList = Instance.new("UIListLayout")
	feedList.SortOrder = Enum.SortOrder.LayoutOrder
	feedList.Padding = UDim.new(0, 2)
	feedList.HorizontalAlignment = Enum.HorizontalAlignment.Right
	feedList.Parent = feed
	local feedLines: { { frame: Frame, at: number, mine: boolean } } = {}
	local feedCount = 0

	local function clearFeed()
		for _, line in feedLines do
			line.frame:Destroy()
		end
		feedLines = {}
	end

	local function nameTag(name: string, color: Color3?): string
		return ('<font color="#%s">%s</font>'):format((color or Palette.WarmWhite):ToHex(), name)
	end

	-- Core Plate feed line: a gunmetal plate with a navy outline, the two names either side of the
	-- K.O. icon (or the KABOOM icon for a blow-up); yours has a warm-white outline.
	local function addCoreFeedLine(e: { [string]: any }, mine: boolean): Frame
		local f = Instance.new("Frame")
		f.AutomaticSize = Enum.AutomaticSize.X
		f.Size = UDim2.fromOffset(0, 32)
		f.BackgroundColor3 = CoreKit.GUN
		f.BackgroundTransparency = 0.05
		f.Parent = feed
		CoreKit.corner(f, 8)
		CoreKit.stroke(f, if mine then CoreKit.WHITE else CoreKit.NAVY, 3)
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 10), UDim.new(0, 10)
		pad.Parent = f
		local list = Instance.new("UIListLayout")
		list.FillDirection = Enum.FillDirection.Horizontal
		list.VerticalAlignment = Enum.VerticalAlignment.Center
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Padding = UDim.new(0, 6)
		list.Parent = f
		local function name(n: string, color: Color3?, order: number)
			local t = CoreKit.text(f, "Name", CoreKit.HEAVY, 14, color or CoreKit.WHITE)
			t.AutomaticSize = Enum.AutomaticSize.X
			t.Size = UDim2.fromOffset(0, 32)
			t.LayoutOrder = order
			t.Text = n
		end
		local blew = e.cause == "explosion" or not e.by
		if blew then
			name(e.victim, e.victimColor, 1)
			CoreKit.icon(f, "kaboom", 24).LayoutOrder = 2
		else
			name(e.by, e.byColor, 1)
			CoreKit.icon(f, "ko", 24).LayoutOrder = 2
			name(e.victim, e.victimColor, 3)
		end
		return f
	end

	local function addFeedLine(e: { [string]: any })
		feedCount += 1
		local mine = e.mine == true or (e.by ~= nil and (e.by == player.DisplayName or e.by == player.Name))
		if player:GetAttribute("BR_Hud") == "core" then
			local cf = addCoreFeedLine(e, mine)
			cf.LayoutOrder = -feedCount
			table.insert(feedLines, 1, { frame = cf, at = os.clock(), mine = mine })
			while #feedLines > FEED_MAX do
				local old = table.remove(feedLines) :: any
				old.frame:Destroy()
			end
			return
		end
		local f = Instance.new("Frame")
		f.LayoutOrder = -feedCount -- newest on top
		f.AutomaticSize = Enum.AutomaticSize.X
		f.Size = UDim2.fromOffset(0, 22)
		f.BackgroundColor3 = if mine then Palette.DangerRed:Lerp(Palette.Gunmetal, 0.65) else PANEL
		f.BackgroundTransparency = if mine then 0.1 else 0.35
		f.Parent = feed
		rounded(f)
		if mine then
			local stroke = Instance.new("UIStroke")
			stroke.Color = Palette.WarmWhite
			stroke.Thickness = 1.5
			stroke.Parent = f
		end
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 6), UDim.new(0, 6)
		pad.Parent = f
		local t = Instance.new("TextLabel")
		t.AutomaticSize = Enum.AutomaticSize.X
		t.Size = UDim2.fromOffset(0, 22)
		t.BackgroundTransparency = 1
		t.Font = if mine then Enum.Font.GothamBlack else Enum.Font.GothamBold
		t.TextSize = 14
		t.RichText = true
		t.TextColor3 = Palette.WarmWhite
		t.Text = if e.cause == "explosion" or not e.by
			then ("%s  blew up"):format(nameTag(e.victim, e.victimColor))
			else ("%s  KO  %s"):format(nameTag(e.by, e.byColor), nameTag(e.victim, e.victimColor))
		t.Parent = f
		table.insert(feedLines, 1, { frame = f, at = os.clock(), mine = mine })
		while #feedLines > FEED_MAX do
			local old = table.remove(feedLines) :: any
			old.frame:Destroy()
		end
	end

	State.changed.Event:Connect(function(kind: string, entry: any)
		if kind == "kill" and typeof(entry) == "table" then
			addFeedLine(entry)
		elseif kind == "match" and State.match and State.match.state == "Idle" then
			clearFeed()
		end
	end)

	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		for i = #feedLines, 1, -1 do
			local line = feedLines[i]
			local age = now - line.at
			if age >= FEED_LIFE then
				line.frame:Destroy()
				table.remove(feedLines, i)
			elseif age > FEED_LIFE - 0.6 then
				local k = (age - (FEED_LIFE - 0.6)) / 0.6
				line.frame.BackgroundTransparency = (if line.mine then 0.1 else 0.35) + k * (1 - (if line.mine then 0.1 else 0.35))
				for _, d in line.frame:GetChildren() do
					if d:IsA("TextLabel") then
						d.TextTransparency = k
					elseif d:IsA("ImageLabel") then
						d.ImageTransparency = k
					elseif d:IsA("UIStroke") then
						d.Transparency = k
					end
				end
			end
		end
	end)

	-- Fuse bar (only while you carry).
	local fuseBack = Instance.new("Frame")
	fuseBack.Name = "Fuse"
	fuseBack.AnchorPoint = Vector2.new(0.5, 1)
	fuseBack.Position = UDim2.new(0.5, 0, 1, -110)
	fuseBack.Size = UDim2.fromOffset(360, 22)
	fuseBack.BackgroundColor3 = Palette.Gunmetal
	fuseBack.BackgroundTransparency = 0.3
	fuseBack.Visible = false
	fuseBack.Parent = gui
	local fuseFill = Instance.new("Frame")
	fuseFill.Name = "Fill"
	fuseFill.Size = UDim2.fromScale(1, 1)
	fuseFill.BackgroundColor3 = Palette.CoreGold
	fuseFill.BorderSizePixel = 0
	fuseFill.Parent = fuseBack
	local fuseText = label(fuseBack, "Text", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0))
	fuseText.ZIndex = 2

	-- Cooldowns (bottom-left, clear of the touch buttons).
	local cdFrame = Instance.new("Frame")
	cdFrame.Name = "Cooldowns"
	cdFrame.Position = UDim2.new(0, 12, 1, -166)
	cdFrame.Size = UDim2.fromOffset(200, 116)
	cdFrame.BackgroundTransparency = 1
	cdFrame.Parent = gui
	local cdList = Instance.new("UIListLayout")
	cdList.Parent = cdFrame
	local cdLabels: { [string]: TextLabel } = {}
	for i, action in { "Swing", "Parry", "Dash", "Skid" } do
		local l = label(cdFrame, action, UDim2.fromOffset(200, 26), UDim2.new(), 20)
		l.LayoutOrder = i
		l.TextXAlignment = Enum.TextXAlignment.Left
		cdLabels[action] = l
	end
	local key = Controls.label -- the key names follow the input device (Config.Controls)
	-- What's in your hands: the hammer, or the bomb while you carry it.
	local weapon = label(gui, "Weapon", UDim2.fromOffset(200, 30), UDim2.new(0, 12, 1, -48), 22)
	weapon.TextXAlignment = Enum.TextXAlignment.Left

	-- Concept C variants: each draws into its own frame under this ScreenGui.
	local built: { [string]: any } = {}
	local function variantFor(name: string): any
		local v = built[name]
		if not v and VARIANTS[name] then
			v = VARIANTS[name]()
			v.mount(gui)
			built[name] = v
		end
		return v
	end
	TouchControls.mount()
	if player:GetAttribute("BR_Hud") == nil then
		player:SetAttribute("BR_Hud", DEFAULT_VARIANT)
	end
	variantFor(tostring(player:GetAttribute("BR_Hud"))) -- built now, not on the first frame of play

	-- Full length of each running cooldown, for the tiles' recovering fill: the time left when its
	-- ready time arrived.
	local cdTotal: { [string]: number } = {}
	State.changed.Event:Connect(function(kind: string)
		if kind == "cooldown" then
			local t = Workspace:GetServerTimeNow()
			for action, readyAt in State.cooldownReadyAt do
				local left = readyAt - t
				if left > 0.05 and cdTotal[action .. "@"] ~= readyAt then
					cdTotal[action] = left
					cdTotal[action .. "@"] = readyAt
				end
			end
		end
	end)

	-- Goal columns ("<Team>Goal" parts) in the world, refreshed when the match changes.
	local goalParts: { { team: string, part: BasePart } } = {}
	local function refreshGoals()
		goalParts = {}
		for _, arena in Workspace:GetChildren() do -- each is a direct child of its arena (server/World goal)
			for team in Config.Teams :: any do
				local part = arena:FindFirstChild(team .. "Goal")
				if part and part:IsA("BasePart") then
					table.insert(goalParts, { team = team, part = part })
				end
			end
		end
	end
	local lastGoalState: string? = nil

	-- The goals the local carrier can score in: in team modes every goal but your own team's, in FFA
	-- every goal; of each team's goals, the one nearest you (only the arena in use is near).
	local function scoringGoals(ffa: boolean, side: string?): { Vector3 }
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return {}
		end
		-- Only the arena you're in: the other arena's goals (Green, Violet) are scored in by nobody here.
		local arena: Instance? = nil
		local arenaDist = math.huge
		for _, g in goalParts do
			local d = (g.part.Position - root.Position).Magnitude
			if g.part.Parent and d < arenaDist then
				arena, arenaDist = g.part.Parent, d
			end
		end
		local best: { [string]: { pos: Vector3, d: number } } = {}
		for _, g in goalParts do
			if g.part.Parent == arena and (ffa or g.team ~= side) then
				local pos = g.part.Position - Vector3.new(0, g.part.Size.X / 2, 0) -- the floor ring
				local d = (pos - root.Position).Magnitude
				local cur = best[g.team]
				if not cur or d < cur.d then
					best[g.team] = { pos = pos, d = d }
				end
			end
		end
		local out = {}
		for _, b in best do
			table.insert(out, b.pos)
		end
		return out
	end

	local function abilityView(action: string, carrying: boolean, nowServer: number): HudView.Ability
		local cmb = Config.Combat
		local shown = if action == "Swing" and carrying and not cmb.CarrierCanSwing then "Bash" else action
		local title = string.upper(if action == "Dash" then ProgressUi.abilityName() else shown)
		local a: HudView.Ability = { id = action, title = title, key = Controls.label(action), state = "ready", left = 0, total = 0 }
		if not State.canUse(action) then
			a.state = "locked" -- the tutorial: not this one, not now
			return a
		end
		local chargeTime = 0
		if action == "Dash" then
			a.charges, a.recharge, chargeTime = ProgressUi.charges(nowServer)
		end
		if action == "Dash" and carrying and not cmb.CarrierCanDash then
			a.state = "locked"
			return a
		end
		if action == "Parry" and not cmb.ParryEnabled then
			a.state = "off"
			return a
		end
		if action == "Parry" and carrying and not cmb.CarrierCanParry then
			a.state = "locked"
			return a
		end
		local recoverLeft = (State.cooldownReadyAt.Recovery or 0) - nowServer
		if recoverLeft > 0.05 then
			a.state, a.left, a.total = "recovering", recoverLeft, math.max(recoverLeft, cdTotal.Recovery or recoverLeft)
			return a
		end
		local slowLeft = if action == "Parry" then (State.cooldownReadyAt.ParrySlow or 0) - nowServer else 0
		if slowLeft > 0.05 then
			a.state, a.left, a.total = "missed", slowLeft, math.max(slowLeft, cdTotal.ParrySlow or slowLeft)
			return a
		end
		local readyAt = State.cooldownReadyAt[shown] or 0
		if a.charges == 0 then
			readyAt = math.max(readyAt, State.cooldownReadyAt[ProgressUi.active()] or 0)
		end
		local left = readyAt - nowServer
		if left > 0.05 then
			a.state, a.left, a.total = "cooldown", left, math.max(left, if a.charges then chargeTime else cdTotal[shown] or left)
		end
		return a
	end

	local scoreChips: { Frame } = {}
	local lastMessage: string? = nil
	local messageShownAt = 0

	local function legacy(): boolean
		local name = player:GetAttribute("BR_Hud")
		return typeof(name) ~= "string" or VARIANTS[name] == nil
	end

	local function rebuildScores()
		for _, chip in scoreChips do
			chip:Destroy()
		end
		scoreChips = {}
		local m = State.match
		if not m or m.state == "Idle" or State.inPractice() or not legacy() then
			chipsWidth = 0
			return
		end
		chipsWidth = -CHIP_GAP
		local side = State.mySide()
		for i, entry in m.scores do
			local color = entry.color or Palette.WarmWhite
			local nameW = TextService:GetTextSize(string.upper(entry.label), CHIP_NAME_SIZE, Enum.Font.GothamBlack, Vector2.new(1000, 100)).X
			local chipW = math.clamp(math.ceil(nameW) + CHIP_PAD, CHIP_MIN_W, CHIP_MAX_W)
			chipsWidth += chipW + CHIP_GAP
			table.insert(scoreChips, scoreChip(top, i, chipW, entry.label, entry.score, color, entry.side == side))
		end
	end

	State.changed.Event:Connect(function(kind: string)
		if kind == "match" or kind == "practice" then
			rebuildScores()
			local m = State.match
			local msg = m and m.message
			if msg ~= lastMessage then
				lastMessage = msg
				messageShownAt = os.clock()
			end
		elseif kind == "notify" then
			local n = State.notifications[#State.notifications]
			if n then
				toast.Text = n.text
			end
		end
	end)

	RunService.RenderStepped:Connect(function()
		local m = State.match
		local nowServer = Workspace:GetServerTimeNow()
		local practicing = State.inPractice()
		local active = m ~= nil and m.state ~= "Idle" and not practicing
		-- Timer
		if active and m then
			if m.suddenDeath then
				timer.Text = "SUDDEN DEATH"
			elseif m.state == "Live" and m.liveEndsAt then
				timer.Text = formatTime(m.liveEndsAt - nowServer)
			elseif m.state == "Countdown" then
				timer.Text = tostring(math.max(1, math.ceil((m.phaseEndsAt or nowServer) - nowServer)))
			else
				timer.Text = formatTime(m.timeLeft or 0)
			end
		else
			timer.Text = ""
		end
		timerPill.Visible = timer.Text ~= ""
		timerPill.Size = UDim2.fromOffset(if m and m.suddenDeath then 180 else 96, 30)

		-- Centre message fades after 2.5s (results message stays). Hidden while the VS intro or the
		-- ROUND STATS panel is up (they carry the same news).
		local covered = State.matchScreenUp or os.clock() < State.goalSweepUntil
		if not covered and active and lastMessage and (os.clock() - messageShownAt < 2.5 or (m and m.state == "Results")) then
			centre.Text = lastMessage
		elseif not covered and active and m and m.state == "Countdown" then
			centre.Text = "GET READY"
		else
			centre.Text = ""
		end

		-- Objective hint
		local side = State.mySide()
		if active and side and m then
			local carrier = matchCarrier()
			local carrierSide = carrier and carrier:GetAttribute("BR_Side")
			if State.amCarrier() then
				hint.Text = ("YOU HAVE THE BOMB - stand on the enemy goal ring!  [%s] bash enemies away"):format(key("Swing"))
			elseif carrier and m.mode ~= "FFA" and carrierSide == side then
				hint.Text = "YOUR TEAM HAS THE BOMB - clear the way!"
			elseif carrier then
				hint.Text = "ENEMY HAS THE BOMB - stop them!"
			elseif m.mode ~= "FFA" then
				if #m.scores == 2 then
					local other = if m.scores[1].side == side then m.scores[2].side else m.scores[1].side
					hint.Text = ("You are %s - score in the %s goal"):format(string.upper(side), string.upper(other))
				else
					hint.Text = ("You are %s - score in any other team's goal"):format(string.upper(side))
				end
			else
				hint.Text = "Free-for-all: grab the bomb, score in EITHER goal"
			end
		elseif m and m.state ~= "Idle" and not practicing then -- practice shows no top text
			local timeLeft = if m.state == "Live" and m.liveEndsAt then m.liveEndsAt - nowServer else m.timeLeft or 0
			hint.Text = if player:GetAttribute("BR_Afk") then "Match in progress - turn AFK off to play"
				elseif Config.LateJoin.Enabled and m.mode ~= "FFA" and not player:GetAttribute("BR_SitOut")
					and LateJoinRules.open(m.state, timeLeft, m.suddenDeath == true, false, Config.LateJoin.MinTimeLeft)
				then "Match in progress - getting you in"
				else "Match in progress - you'll be in the next one"
		else
			hint.Text = ""
		end

		-- The grey-box block, fuse bar and cooldown list: only worked out when they are what's shown.
		local old = legacy()
		if old then
			if hint.Text ~= lastHint then
				lastHint = hint.Text
				hintWidth = TextService:GetTextSize(lastHint, hint.TextSize, hint.Font, Vector2.new(4000, 100)).X + 16
			end
			local width = topWidth()
			topBlock.Size = UDim2.fromOffset(width, 108)
			ChatClear.place(gui, topBlock, topScale, width, 0)
		end

		-- Fuse bar
		local b = State.bomb
		if old and State.amCarrier() and not practicing and b and b.fuseEndsAt then
			local left = math.max(0, b.fuseEndsAt - nowServer)
			local frac = left / (b.fuseDuration or 12)
			fuseBack.Visible = true
			fuseFill.Size = UDim2.fromScale(math.clamp(frac, 0, 1), 1)
			fuseFill.BackgroundColor3 = if left < 4 then Palette.DangerRed else Palette.CoreGold
			fuseText.Text = ("FUSE %.1f"):format(left)
		else
			fuseBack.Visible = false
		end

		-- Cooldowns
		cdFrame.Visible = (State.inMatch() or practicing) and State.settings.hints
		local carrying = State.amCarrier()
		weapon.Visible = State.inMatch() or practicing
		weapon.Text = if carrying then "💣 BOMB" else "🔨 HAMMER"
		weapon.TextColor3 = if carrying then Config.Carry.CarrierColor else Palette.WarmWhite
		local recoverLeft = (State.cooldownReadyAt.Recovery or 0) - nowServer
		for action, l in if old then cdLabels else {} do
			-- Carriers get a Bash row in the Swing slot (same button).
			local shown = if action == "Swing" and carrying and not Config.Combat.CarrierCanSwing then "Bash" else action
			local title = string.upper(if action == "Dash" then ProgressUi.abilityName() else shown) -- the dash slot holds your ability
			if action == "Dash" and carrying and not Config.Combat.CarrierCanDash then
				l.Text = title .. "  CARRYING"
				l.TextColor3 = Color3.fromRGB(160, 160, 160)
				continue
			end
			if action == "Parry" and (not Config.Combat.ParryEnabled or (carrying and not Config.Combat.CarrierCanParry)) then
				l.Text = if Config.Combat.ParryEnabled then "PARRY  CARRYING" else "PARRY  OFF"
				l.TextColor3 = Color3.fromRGB(160, 160, 160)
				continue
			end
			if recoverLeft > 0.05 then
				l.Text = ("%s  RECOVERING %.1f"):format(title, recoverLeft)
				l.TextColor3 = Palette.DangerRed
				continue
			end
			local readyAt = State.cooldownReadyAt[shown] or 0
			local left = readyAt - nowServer
			local slowLeft = if shown == "Parry" then (State.cooldownReadyAt.ParrySlow or 0) - nowServer else 0
			if slowLeft > 0.05 then
				l.Text = ("PARRY [%s]  MISSED %.1f"):format(key("Parry"), slowLeft)
				l.TextColor3 = Palette.DangerRed
			elseif left > 0.05 then
				l.Text = ("%s [%s]  %.1f"):format(title, key(action), left)
				l.TextColor3 = Color3.fromRGB(160, 160, 160)
			else
				l.Text = ("%s [%s]  READY"):format(title, key(action))
				l.TextColor3 = Palette.Green
			end
		end

		-- Concept C variant: hides the legacy score block, fuse bar and cooldown list.
		local variantName = player:GetAttribute("BR_Hud")
		local concept = typeof(variantName) == "string" and CONCEPTS[variantName] == true
		local screen = Screen.size(gui)
		local narrow = (concept or variantName == "core") and screen.X < 1024
		feedScale.Scale = if narrow then 0.75 else Screen.scale()
		if Controls.touch() then
			-- The right side is under your thumb and its buttons: the feed goes top left, below the chat if it's open.
			local chat = ChatClear.corner(gui.Parent :: Instance)
			feed.AnchorPoint = Vector2.zero
			feed.Position = UDim2.fromOffset(8, (if chat then chat.Y + 8 else 8) + (if practicing then 58 else 0)) -- practice: under the menu row
			feedList.HorizontalAlignment = Enum.HorizontalAlignment.Left
		else
			feed.AnchorPoint = Vector2.new(1, 0)
			feed.Position = UDim2.new(1, -8 - Screen.edge(gui), 0, if narrow then (if m and m.scores and #m.scores == 4 then 142 else 98) else 8)
			feedList.HorizontalAlignment = Enum.HorizontalAlignment.Right
		end
		feedList.Padding = UDim.new(0, if variantName == "core" then 8 else 2)
		local variant = variantFor(if typeof(variantName) == "string" then variantName else "")
		for _, v in built do
			v.setVisible(v == variant)
		end
		if variant then
			topBlock.Visible = false
			fuseBack.Visible = false
			cdFrame.Visible = false
			weapon.Visible = false
			local view: HudView.View
			if player:GetAttribute("BR_HudPreview") == true then
				view = if concept then HudView.conceptFixture(os.clock(), Palette :: any) else HudView.fixture(os.clock(), Palette :: any)
			else
				local ffa = m ~= nil and m.mode == "FFA"
				local mySide = State.mySide()
				local matchState = m and m.state or "Idle"
				if matchState ~= lastGoalState then
					lastGoalState = matchState
					refreshGoals()
				end
				local scores: { HudView.Score } = {}
				if active and m then
					for _, e in m.scores do
						table.insert(scores, { side = e.side, label = e.label, score = e.score, color = e.color or Palette.WarmWhite, mine = e.side == mySide })
					end
				end
				local fuse: HudView.Fuse? = nil
				local possession = "none"
				local carrierName: string? = nil
				if b and active and mySide then -- waiting in the lobby: the hint has that place
					local duration = b.fuseDuration or Config.Bomb.FuseDuration
					if b.state == "Carried" then
						local c = matchCarrier()
						local cSide = c and c:GetAttribute("BR_Side")
						possession = if carrying then "you" elseif not ffa and cSide ~= nil and cSide == mySide then "team" else "enemy"
						carrierName = b.carrierName
						if b.fuseEndsAt then
							fuse = { left = math.max(0, b.fuseEndsAt - nowServer), duration = duration, paused = false }
						end
					elseif b.state == "Loose" then
						possession = "loose"
						fuse = { left = math.max(0, b.fuseRemaining or duration), duration = duration, paused = true }
					elseif b.state == "AtCentre" then
						possession = "centre"
					end
				end
				local abilities: { HudView.Ability } = {}
				for _, action in { "Swing", "Parry", "Dash" } do
					table.insert(abilities, abilityView(action, carrying, nowServer))
				end
				local shield = if not deadAt and not State.lesson then ShieldFx.get(player.Character) else nil -- one thing at a time
				view = {
					now = os.clock(),
					active = active,
					ffa = ffa,
					scores = scores,
					clock = timer.Text,
					suddenDeath = m ~= nil and m.suddenDeath == true,
					carrying = carrying and active,
					shieldHits = if shield then shield.hits else nil,
					shieldHitAt = if shield then shield.hitAt else nil,
					possession = possession,
					carrierName = carrierName,
					fuse = fuse,
					goals = if carrying and active then scoringGoals(ffa, mySide) else {},
					hint = hint.Text,
					showAbilities = (State.inMatch() or practicing) and State.settings.hints,
					abilities = abilities,
					reducedMotion = ShieldFx.reducedMotion(),
				}
			end
			view.touch = Controls.touch()
			if concept then
				local vote = player:GetAttribute("BR_Vote")
				local sample = player:GetAttribute("BR_VotePreview")
				if typeof(vote) == "string" and CONCEPTS[vote] and (sample == true or sample == "multi") then
					view.active = false
				end
			end
			variant.update(view)
		else
			topBlock.Visible = true
		end

		-- The touch buttons, whichever HUD is up: the same abilities as the tiles, plus the skid. Shown in play while
		-- you can act.
		local acting = Controls.touch() and (practicing or (State.inMatch() and m ~= nil and m.state ~= "Results"))
			and not deadAt and not State.overlayOpen
		local touchable: { HudView.Ability } = {}
		for _, action in if acting then { "Swing", "Parry", "Dash", "Skid" } else {} do
			table.insert(touchable, abilityView(action, carrying, nowServer))
		end
		TouchControls.update(acting, touchable, acting and SkidClient.isSkidding())

		-- AFK warning
		local kickAt = State.afkKickAt
		if kickAt and State.inMatch() then
			local left = math.max(0, math.ceil(kickAt - nowServer))
			afkLabel.Text = ("ARE YOU AFK? Move or you'll be sent to the lobby in %d"):format(left)
		else
			afkLabel.Text = ""
		end

		-- Respawn countdown
		if deadAt then
			local left = if respawnAt then respawnAt - nowServer
				else Config.Match.RespawnDelay - (os.clock() - deadAt)
			local main = if left > 0 then ("RESPAWNING IN %d"):format(math.ceil(left)) else "RESPAWNING..."
			local k = State.lastKill
			local why = ""
			if k and k.at > deadAt - 2 then
				why = if k.cause == "explosion" or not k.by then "Blown up\n" else ("Knocked out by %s\n"):format(k.by)
			end
			respawn.Text = why .. main
		else
			respawn.Text = ""
		end

		-- Toast fade
		local n = State.notifications[#State.notifications]
		if n and os.clock() - n.at > 2.5 then
			toast.Text = ""
		end
		local callScale = if concept then math.min(1, screen.X / 740, screen.Y / 540)
			else math.min(Screen.scale(), screen.X / 740, math.max(screen.Y / 420, 0.7))
		-- On a phone the AFK warning sits higher and narrower, off the action buttons.
		local phone = Controls.touch()
		afkLabel.Position = UDim2.fromScale(0.5, if phone then 0.38 else 0.56)
		for i, call in calls do
			local size = callSizes[i]
			call.Size = UDim2.fromOffset(if phone and call == afkLabel then math.min(size.X.Offset, screen.X * 0.5) else size.X.Offset * callScale,
				size.Y.Offset * callScale)
		end
		if concept then
			centre.Visible = not covered and respawn.Text == "" and afkLabel.Text == ""
			respawn.Visible = not covered
			afkLabel.Visible = not covered and respawn.Text == ""
			toast.Visible = not covered and respawn.Text == "" and afkLabel.Text == "" and centre.Text == ""
		else
			-- Knocked out: only the red call (who did it, and the countdown).
			local dead = respawn.Text ~= ""
			respawn.Visible, afkLabel.Visible = true, not dead
			centre.Visible, toast.Visible = not dead, not dead
		end
	end)
end

return Hud
