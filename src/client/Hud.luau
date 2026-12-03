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
local Net = require(Shared.Net)
local Palette = Config.Palette
local ChatClear = require(script.Parent.ChatClear)
local State = require(script.Parent.State)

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

local MIN_BLOCK_W = 200 -- the top block is as wide as its chip row or hint, at least this
local CHIP_H, CHIP_GAP = 34, 6
local CHIP_NAME_SIZE = 16
local CHIP_PAD = 58 -- chip width beyond the name: stripe, gaps and the score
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
	chip.BackgroundColor3 = PANEL
	chip.BackgroundTransparency = 0.25
	chip.Parent = parent
	rounded(chip)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Palette.WarmWhite
	stroke.Thickness = if mine then 2 else 1
	stroke.Transparency = if mine then 0 else 0.75
	stroke.Parent = chip
	local stripe = Instance.new("Frame")
	stripe.Size = UDim2.new(0, 5, 1, -10)
	stripe.Position = UDim2.fromOffset(6, 5)
	stripe.BorderSizePixel = 0
	stripe.BackgroundColor3 = color
	stripe.Parent = chip
	rounded(stripe)
	local nameLabel = label(chip, "Name", UDim2.new(1, -CHIP_PAD + 4, 1, 0), UDim2.fromOffset(18, 0), CHIP_NAME_SIZE)
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
	nameLabel.TextColor3 = color:Lerp(Palette.WarmWhite, 0.25)
	nameLabel.Text = name
	local scoreLabel = label(chip, "Points", UDim2.new(0, 30, 1, 0), UDim2.new(1, -38, 0, 0), 22)
	scoreLabel.TextXAlignment = Enum.TextXAlignment.Right
	scoreLabel.Text = tostring(score)
	return chip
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
	local hint = label(topBlock, "Hint", UDim2.new(1, 0, 0, 22), UDim2.fromOffset(0, 6 + CHIP_H + 6 + 30 + 8), 17)
	hint.Font = Enum.Font.GothamBold
	local centre = label(gui, "Centre", UDim2.fromOffset(700, 70), UDim2.new(0.5, -350, 0.3, 0))
	centre.Font = Enum.Font.FredokaOne
	local toast = label(gui, "Toast", UDim2.fromOffset(500, 28), UDim2.new(0.5, -250, 0.3, 80))
	toast.Font = Enum.Font.GothamBold

	-- AFK warning: move (or swing, parry, dash) to cancel it.
	local afkLabel = label(gui, "Afk", UDim2.fromOffset(640, 56), UDim2.new(0.5, -320, 0.56, 0))
	afkLabel.TextColor3 = Palette.CoreGold

	-- Respawn countdown while you're dead. The server sets Players.RespawnTime from the same Config value.
	local respawn = label(gui, "Respawn", UDim2.fromOffset(520, 96), UDim2.new(0.5, -260, 0.45, 0))
	respawn.Font = Enum.Font.FredokaOne
	respawn.TextColor3 = Palette.DangerRed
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

	local function addFeedLine(e: { [string]: any })
		feedCount += 1
		local mine = e.mine == true or (e.by ~= nil and (e.by == player.DisplayName or e.by == player.Name))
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
	-- Dark segment at the right end of the fill: the fuse the next burn would spend.
	local burnCost = Instance.new("Frame")
	burnCost.Name = "BurnCost"
	burnCost.AnchorPoint = Vector2.new(1, 0)
	burnCost.BorderSizePixel = 0
	burnCost.BackgroundColor3 = Palette.DangerRed:Lerp(Palette.Gunmetal, 0.75)
	burnCost.BackgroundTransparency = 0.2
	burnCost.ZIndex = 1
	burnCost.Visible = false
	burnCost.Parent = fuseBack
	local burnEdge = Instance.new("Frame") -- bright line where the burn would leave the fuse
	burnEdge.Name = "Edge"
	burnEdge.AnchorPoint = Vector2.new(1, 0)
	burnEdge.Position = UDim2.fromScale(0, 0)
	burnEdge.Size = UDim2.new(0, 2, 1, 0)
	burnEdge.BorderSizePixel = 0
	burnEdge.BackgroundColor3 = Palette.WarmWhite
	burnEdge.Parent = burnCost
	local fuseStroke = Instance.new("UIStroke")
	fuseStroke.Color = Palette.WarmWhite
	fuseStroke.Thickness = 0
	fuseStroke.Parent = fuseBack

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
	local keys = { Swing = "Click", Parry = "F", Dash = "Q", Skid = "Ctrl" }

	local scoreChips: { Frame } = {}
	local lastMessage: string? = nil
	local messageShownAt = 0

	local function rebuildScores()
		for _, chip in scoreChips do
			chip:Destroy()
		end
		scoreChips = {}
		local m = State.match
		if not m or m.state == "Idle" or State.inPractice() then
			chipsWidth = 0
			return
		end
		chipsWidth = -CHIP_GAP
		local side = State.mySide()
		for i, entry in m.scores do
			local color = entry.color or Palette.WarmWhite
			local nameW = TextService:GetTextSize(entry.label, CHIP_NAME_SIZE, Enum.Font.GothamBold, Vector2.new(1000, 100)).X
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

		-- Centre message fades after 2.5s (results message stays).
		if active and lastMessage and (os.clock() - messageShownAt < 2.5 or (m and m.state == "Results")) then
			centre.Text = lastMessage
		elseif active and m and m.state == "Countdown" then
			centre.Text = "GET READY"
		else
			centre.Text = ""
		end

		-- Objective hint
		local side = State.mySide()
		if active and side and m then
			if State.amCarrier() then
				hint.Text = "YOU HAVE THE BOMB - run it into the enemy goal!  [Q] burn fuse to sprint"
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
			hint.Text = "Match in progress - you'll be in the next one"
		else
			hint.Text = ""
		end

		if hint.Text ~= lastHint then
			lastHint = hint.Text
			hintWidth = TextService:GetTextSize(lastHint, hint.TextSize, hint.Font, Vector2.new(4000, 100)).X + 16
		end
		local width = topWidth()
		topBlock.Size = UDim2.fromOffset(width, 108)
		ChatClear.place(gui, topBlock, topScale, width, 0)

		-- Fuse bar
		local b = State.bomb
		if State.amCarrier() and not practicing and b and b.fuseEndsAt then
			local left = math.max(0, b.fuseEndsAt - nowServer)
			local frac = left / (b.fuseDuration or 12)
			fuseBack.Visible = true
			fuseFill.Size = UDim2.fromScale(math.clamp(frac, 0, 1), 1)
			fuseFill.BackgroundColor3 = if left < 4 then Palette.DangerRed else Palette.CoreGold
			fuseText.Text = ("FUSE %.1f"):format(left)
			-- Next burn's cost, clipped to what's left of the fuse.
			local duration = b.fuseDuration or 12
			local costFrac = math.min(Config.Burn.FuseCost / duration, frac)
			burnCost.Visible = costFrac > 0
			burnCost.Position = UDim2.fromScale(math.clamp(frac, 0, 1), 0)
			burnCost.Size = UDim2.fromScale(costFrac, 1)
			-- Flash while burning.
			if b.burnUntil ~= nil and b.burnUntil > nowServer then
				local pulse = 0.5 + 0.5 * math.sin(os.clock() * 24)
				fuseFill.BackgroundColor3 = fuseFill.BackgroundColor3:Lerp(Palette.WarmWhite, 0.4 + 0.5 * pulse)
				fuseStroke.Thickness = 2 + 2 * pulse
			else
				fuseStroke.Thickness = 0
			end
		else
			fuseBack.Visible = false
		end

		-- Cooldowns
		cdFrame.Visible = State.inMatch() or practicing
		local carrying = State.amCarrier()
		local recoverLeft = (State.cooldownReadyAt.Recovery or 0) - nowServer
		for action, l in cdLabels do
			-- Carriers get a Burn row in the Dash slot (same key).
			local shown = if action == "Dash" and carrying then "Burn" else action
			if action == "Swing" and carrying and not Config.Combat.CarrierCanSwing then
				l.Text = "SWING  CARRYING"
				l.TextColor3 = Color3.fromRGB(160, 160, 160)
				continue
			end
			if recoverLeft > 0.05 then
				l.Text = ("%s  RECOVERING %.1f"):format(string.upper(shown), recoverLeft)
				l.TextColor3 = Palette.DangerRed
				continue
			end
			local readyAt = State.cooldownReadyAt[shown] or 0
			local left = readyAt - nowServer
			local slowLeft = if shown == "Parry" then (State.cooldownReadyAt.ParrySlow or 0) - nowServer else 0
			local fuseAfter = if shown == "Burn" and b and b.fuseEndsAt then b.fuseEndsAt - nowServer - Config.Burn.FuseCost else nil
			if slowLeft > 0.05 then
				l.Text = ("PARRY [F]  MISSED %.1f"):format(slowLeft)
				l.TextColor3 = Palette.DangerRed
			elseif fuseAfter and fuseAfter < Config.Burn.MinFuseAfter then
				l.Text = "BURN [Q]  LOW FUSE"
				l.TextColor3 = Color3.fromRGB(160, 160, 160)
			elseif left > 0.05 then
				l.Text = ("%s [%s]  %.1f"):format(string.upper(shown), keys[action], left)
				l.TextColor3 = Color3.fromRGB(160, 160, 160)
			else
				l.Text = ("%s [%s]  READY"):format(string.upper(shown), keys[action])
				l.TextColor3 = Palette.Green
			end
		end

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
	end)
end

return Hud
