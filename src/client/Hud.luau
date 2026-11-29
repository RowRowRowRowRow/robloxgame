--!strict
-- Grey-box HUD built from code: score, timer, centre message, objective hint, fuse bar, cooldowns,
-- respawn countdown.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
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
	t.TextColor3 = Color3.new(1, 1, 1)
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

	-- Top block: score row, timer and objective hint, kept clear of the chat window.
	local TOP_W = 600
	local topBlock = Instance.new("Frame")
	topBlock.Name = "TopBlock"
	topBlock.AnchorPoint = Vector2.new(0.5, 0)
	topBlock.Position = UDim2.new(0.5, 0, 0, 0)
	topBlock.Size = UDim2.fromOffset(TOP_W, 112)
	topBlock.BackgroundTransparency = 1
	topBlock.Parent = gui
	local topScale = Instance.new("UIScale")
	topScale.Parent = topBlock

	local top = Instance.new("Frame")
	top.Name = "Top"
	top.AnchorPoint = Vector2.new(0.5, 0)
	top.Position = UDim2.new(0.5, 0, 0, 8)
	top.Size = UDim2.fromOffset(520, 44)
	top.BackgroundTransparency = 1
	top.Parent = topBlock
	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.HorizontalAlignment = Enum.HorizontalAlignment.Center
	row.Padding = UDim.new(0, 10)
	row.SortOrder = Enum.SortOrder.LayoutOrder
	row.Parent = top

	local timer = label(topBlock, "Timer", UDim2.fromOffset(160, 30), UDim2.new(0.5, -80, 0, 54))
	local hint = label(topBlock, "Hint", UDim2.fromOffset(600, 24), UDim2.new(0.5, -300, 0, 86))
	hint.Font = Enum.Font.GothamBold
	local centre = label(gui, "Centre", UDim2.fromOffset(700, 70), UDim2.new(0.5, -350, 0.3, 0))
	local toast = label(gui, "Toast", UDim2.fromOffset(500, 28), UDim2.new(0.5, -250, 0.3, 80))
	toast.Font = Enum.Font.GothamBold

	-- AFK warning: move (or swing, parry, dash) to cancel it.
	local afkLabel = label(gui, "Afk", UDim2.fromOffset(640, 56), UDim2.new(0.5, -320, 0.56, 0))
	afkLabel.TextColor3 = Color3.fromRGB(255, 215, 60)

	-- Respawn countdown while you're dead. The server sets Players.RespawnTime from the same Config value.
	local respawn = label(gui, "Respawn", UDim2.fromOffset(520, 64), UDim2.new(0.5, -260, 0.45, 0))
	respawn.TextColor3 = Color3.fromRGB(255, 120, 90)
	local deadAt: number? = nil
	local function watchCharacter(character: Model)
		deadAt = nil
		local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
		if humanoid then
			humanoid.Died:Connect(function()
				if player.Character == character then
					deadAt = os.clock()
				end
			end)
		end
	end
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		task.spawn(watchCharacter, player.Character)
	end

	-- Fuse bar (only while you carry).
	local fuseBack = Instance.new("Frame")
	fuseBack.Name = "Fuse"
	fuseBack.AnchorPoint = Vector2.new(0.5, 1)
	fuseBack.Position = UDim2.new(0.5, 0, 1, -110)
	fuseBack.Size = UDim2.fromOffset(360, 22)
	fuseBack.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	fuseBack.BackgroundTransparency = 0.3
	fuseBack.Visible = false
	fuseBack.Parent = gui
	local fuseFill = Instance.new("Frame")
	fuseFill.Name = "Fill"
	fuseFill.Size = UDim2.fromScale(1, 1)
	fuseFill.BackgroundColor3 = Color3.fromRGB(255, 150, 40)
	fuseFill.BorderSizePixel = 0
	fuseFill.Parent = fuseBack
	local fuseText = label(fuseBack, "Text", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0))
	fuseText.ZIndex = 2

	-- Cooldowns (bottom-left, clear of the touch buttons).
	local cdFrame = Instance.new("Frame")
	cdFrame.Name = "Cooldowns"
	cdFrame.Position = UDim2.new(0, 12, 1, -140)
	cdFrame.Size = UDim2.fromOffset(200, 90)
	cdFrame.BackgroundTransparency = 1
	cdFrame.Parent = gui
	local cdList = Instance.new("UIListLayout")
	cdList.Parent = cdFrame
	local cdLabels: { [string]: TextLabel } = {}
	for i, action in { "Swing", "Parry", "Dash" } do
		local l = label(cdFrame, action, UDim2.fromOffset(200, 26), UDim2.new(), 20)
		l.LayoutOrder = i
		l.TextXAlignment = Enum.TextXAlignment.Left
		cdLabels[action] = l
	end
	local keys = { Swing = "Click", Parry = "F", Dash = "Q" }

	local scoreLabels: { TextLabel } = {}
	local lastMessage: string? = nil
	local messageShownAt = 0

	local function rebuildScores()
		for _, l in scoreLabels do
			l:Destroy()
		end
		scoreLabels = {}
		local m = State.match
		if not m or m.state == "Idle" then
			return
		end
		local wide = #m.scores <= 2 -- two sides get roomy labels; 4 teams / free-for-all get compact ones
		for i, entry in m.scores do
			local l = label(top, "Score" .. i, UDim2.fromOffset(if wide then 140 else 100, 40), UDim2.new())
			l.LayoutOrder = i
			l.Text = ("%s  %d"):format(entry.label, entry.score)
			l.TextColor3 = entry.color or Color3.new(1, 1, 1)
			if not wide then
				l.TextScaled = true
			end
			table.insert(scoreLabels, l)
		end
	end

	State.changed.Event:Connect(function(kind: string)
		if kind == "match" then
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
		local active = m ~= nil and m.state ~= "Idle"
		ChatClear.place(gui, topBlock, topScale, TOP_W, 0)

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
				hint.Text = "YOU HAVE THE BOMB - run it into the enemy goal!"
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
		elseif m and m.state ~= "Idle" then
			hint.Text = "Match in progress - you'll be in the next one"
		else
			hint.Text = ""
		end

		-- Fuse bar
		local b = State.bomb
		if State.amCarrier() and b and b.fuseEndsAt then
			local left = math.max(0, b.fuseEndsAt - nowServer)
			local frac = left / (b.fuseDuration or 12)
			fuseBack.Visible = true
			fuseFill.Size = UDim2.fromScale(math.clamp(frac, 0, 1), 1)
			fuseFill.BackgroundColor3 = if left < 4 then Color3.fromRGB(230, 50, 40) else Color3.fromRGB(255, 150, 40)
			fuseText.Text = ("FUSE %.1f"):format(left)
		else
			fuseBack.Visible = false
		end

		-- Cooldowns
		cdFrame.Visible = State.inMatch()
		for action, l in cdLabels do
			local readyAt = State.cooldownReadyAt[action] or 0
			local left = readyAt - nowServer
			if left > 0.05 then
				l.Text = ("%s [%s]  %.1f"):format(string.upper(action), keys[action], left)
				l.TextColor3 = Color3.fromRGB(160, 160, 160)
			else
				l.Text = ("%s [%s]  READY"):format(string.upper(action), keys[action])
				l.TextColor3 = Color3.fromRGB(140, 255, 140)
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
			local left = Config.Bomb.CarrierRespawnDelay - (os.clock() - deadAt)
			respawn.Text = if left > 0 then ("RESPAWNING IN %d"):format(math.ceil(left)) else "RESPAWNING..."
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
