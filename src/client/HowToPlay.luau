--!strict
-- First-join card: what the game is and the controls, once per session. Closed by its button, any
-- key, a tap or click anywhere (after 1.5 s), or when a match the player is in counts down.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local State = require(script.Parent.State)
local Controls = require(script.Parent.Controls)

local Palette = Config.Palette
local player = Players.LocalPlayer

local HowToPlay = {}

local W, H = 560, 430

local LINES_KEYBOARD = {
	{ "CLICK", "Swing the hammer  (Bomb Bash while carrying)" },
	{ "F / RMB", "Parry: block a swing, stun the attacker" },
	{ "Q", "Dash  (8 s; ready again on a K.O. or goal)" },
	{ "CTRL", "Slide; jump while sliding to keep your speed" },
	{ "SPACE x2", "Jump, then jump again at a wall to wall-kick" },
	{ "AIR + CLICK", "Slam: the faster you are, the bigger it hits" },
}
local LINES_GAMEPAD = {
	{ "R2", "Swing the hammer  (Bomb Bash while carrying)" },
	{ "L2", "Parry: block a swing, stun the attacker" },
	{ "X", "Dash  (8 s; ready again on a K.O. or goal)" },
	{ "B", "Slide; jump while sliding to keep your speed" },
	{ "A x2", "Jump, then jump again at a wall to wall-kick" },
	{ "AIR + R2", "Slam: the faster you are, the bigger it hits" },
}
local LINES_TOUCH = {
	{ "SWING", "Swing the hammer  (BASH while carrying)" },
	{ "PARRY", "Block a swing, stun the attacker" },
	{ "DASH", "Dash  (8 s; ready again on a K.O. or goal)" },
	{ "SKID", "Slide; jump while sliding to keep your speed" },
	{ "JUMP x2", "Jump, then jump again at a wall to wall-kick" },
	{ "AIR + SWING", "Slam: the faster you are, the bigger it hits" },
}

-- Show the card (the menu's HOW TO PLAY button reopens it). One at a time.
function HowToPlay.show()
	if player:FindFirstChild("PlayerGui") and (player :: any).PlayerGui:FindFirstChild("BombRushHowToPlay") then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "BombRushHowToPlay"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20
	gui.IgnoreGuiInset = true
	gui.Parent = player:WaitForChild("PlayerGui")

	local card = Instance.new("Frame")
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromOffset(W, H)
	card.BackgroundColor3 = Palette.Gunmetal
	card.BackgroundTransparency = 0.04
	card.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 16)
	corner.Parent = card
	local stroke = Instance.new("UIStroke")
	stroke.Color = Palette.CoreGold
	stroke.Thickness = 2
	stroke.Parent = card
	local scale = Instance.new("UIScale")
	scale.Parent = card
	local function fit()
		local s = gui.AbsoluteSize
		if s.X > 0 then
			scale.Scale = math.min(1, (s.X - 24) / W, (s.Y - 24) / H)
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()

	local function label(text: string, size: UDim2, pos: UDim2, font: Enum.Font, color: Color3?, scaled: boolean?): TextLabel
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = size
		t.Position = pos
		t.Font = font
		t.Text = text
		t.TextColor3 = color or Palette.WarmWhite
		t.TextScaled = scaled ~= false
		t.TextWrapped = true
		t.Parent = card
		return t
	end

	label("BOMB RUSH", UDim2.fromOffset(W - 40, 48), UDim2.fromOffset(20, 16), Enum.Font.FredokaOne, Palette.CoreGold)
	local goal = label(
		"Grab the bomb from the middle and stand on the enemy team's goal ring with it before the fuse burns out. One hammer hit knocks anyone out.",
		UDim2.fromOffset(W - 48, 58),
		UDim2.fromOffset(24, 70),
		Enum.Font.GothamBold,
		nil,
		false
	)
	goal.TextSize = 16

	local device = Controls.device()
	local y = 140
	for _, line in (if device == "Touch" then LINES_TOUCH elseif device == "Gamepad" then LINES_GAMEPAD else LINES_KEYBOARD) do
		local key = label(line[1], UDim2.fromOffset(130, 26), UDim2.fromOffset(24, y), Enum.Font.GothamBlack, Palette.CoreGold)
		key.TextXAlignment = Enum.TextXAlignment.Right
		local what = label(line[2], UDim2.fromOffset(W - 200, 26), UDim2.fromOffset(170, y), Enum.Font.GothamBold, nil, false)
		what.TextSize = 16
		what.TextXAlignment = Enum.TextXAlignment.Left
		y += 34
	end

	local play = Instance.new("TextButton")
	play.Size = UDim2.fromOffset(200, 46)
	play.Position = UDim2.new(0.5, -100, 0, H - 64)
	play.BackgroundColor3 = Palette.CoreGold
	play.Font = Enum.Font.FredokaOne
	play.Text = if device == "Touch" then "LET'S GO" elseif device == "Gamepad" then "PRESS ANY BUTTON" else "PRESS ANY KEY" -- the shoulder camera holds the mouse
	play.TextScaled = true
	play.TextColor3 = Palette.Gunmetal
	play.Parent = card
	local pc = Instance.new("UICorner")
	pc.CornerRadius = UDim.new(0, 10)
	pc.Parent = play

	-- The shoulder camera holds the mouse; free it while the card is up so its button can be clicked.
	State.menuOpen = true
	local closed = false
	local inputConn: RBXScriptConnection? = nil
	local stateConn: RBXScriptConnection? = nil
	local function close()
		if closed then
			return
		end
		closed = true
		State.menuOpen = false
		if inputConn then
			inputConn:Disconnect()
		end
		if stateConn then
			stateConn:Disconnect()
		end
		local t = TweenService:Create(scale, TweenInfo.new(0.18), { Scale = scale.Scale * 0.85 })
		t:Play()
		t.Completed:Connect(function()
			gui:Destroy()
		end)
	end
	play.Activated:Connect(close)
	-- Any key closes it (not just moving the mouse); give it a moment so a held key from spawning doesn't.
	task.delay(1.5, function()
		if closed then
			return
		end
		inputConn = UserInputService.InputBegan:Connect(function(input, processed)
			if processed then
				return
			end
			local t = input.UserInputType
			if t == Enum.UserInputType.Keyboard or t == Enum.UserInputType.Gamepad1
				or t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseButton1
			then
				close()
			end
		end)
	end)
	-- A match we're in starting: get out of the way.
	stateConn = State.changed.Event:Connect(function(kind: string)
		if kind == "match" and State.inMatch() and State.match and State.match.state == "Countdown" then
			close()
		end
	end)
end

-- Once on join.
function HowToPlay.start()
	HowToPlay.show()
end

return HowToPlay
