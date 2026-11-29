--!strict
-- Lobby vote panel at the top of the screen: a countdown and two buttons, TEAM 3v3 and
-- FREE-FOR-ALL, each with its live vote count. Your pick is outlined; click the other one to change
-- it. Shown while a vote is open and you're not in a match.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local State = require(script.Parent.State)

local player = Players.LocalPlayer

local VoteUi = {}

local OPTIONS = {
	{ mode = "Team", title = "TEAM 3v3", color = Color3.fromRGB(60, 200, 120) },
	{ mode = "FFA", title = "FREE-FOR-ALL", color = Color3.fromRGB(170, 90, 230) },
}

function VoteUi.start()
	local VoteRemote = Net.event("Lobby_Vote")

	local gui = Instance.new("ScreenGui")
	gui.Name = "BombRushVote"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0)
	panel.Position = UDim2.new(0.5, 0, 0, 8)
	panel.Size = UDim2.fromOffset(460, 124)
	panel.BackgroundColor3 = Color3.fromRGB(20, 20, 26)
	panel.BackgroundTransparency = 0.15
	panel.Parent = gui
	local panelCorner = Instance.new("UICorner")
	panelCorner.CornerRadius = UDim.new(0, 10)
	panelCorner.Parent = panel

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromOffset(0, 6)
	title.Size = UDim2.new(1, 0, 0, 30)
	title.Font = Enum.Font.GothamBlack
	title.TextSize = 22
	title.TextColor3 = Color3.new(1, 1, 1)
	title.Text = ""
	title.Parent = panel

	local buttons: { [string]: TextButton } = {}
	local strokes: { [string]: UIStroke } = {}
	for i, option in OPTIONS do
		local b = Instance.new("TextButton")
		b.Name = option.mode
		b.Position = if i == 1 then UDim2.new(0, 12, 0, 44) else UDim2.new(0.5, 6, 0, 44)
		b.Size = UDim2.new(0.5, -18, 0, 68)
		b.BackgroundColor3 = option.color
		b.Font = Enum.Font.GothamBlack
		b.TextSize = 20
		b.TextColor3 = Color3.new(1, 1, 1)
		b.TextStrokeTransparency = 0.5
		b.AutoButtonColor = true
		b.Parent = panel
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = b
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Color = Color3.new(1, 1, 1)
		stroke.Thickness = 4
		stroke.Enabled = false
		stroke.Parent = b
		b.Activated:Connect(function()
			VoteRemote:FireServer(option.mode)
		end)
		buttons[option.mode] = b
		strokes[option.mode] = stroke
	end

	RunService.RenderStepped:Connect(function()
		local v = State.vote
		local open = v ~= nil and v.active == true and not State.inMatch()
		gui.Enabled = open
		State.voteOpen = open
		if not open or not v then
			return
		end
		local left = math.max(0, math.ceil((v.endsAt or 0) - Workspace:GetServerTimeNow()))
		title.Text = ("VOTE FOR THE NEXT MATCH  -  %d"):format(left)
		local mine = v.votes and v.votes[tostring(player.UserId)]
		for _, option in OPTIONS do
			local n = (v.counts and v.counts[option.mode]) or 0
			buttons[option.mode].Text = ("%s\n%d %s"):format(option.title, n, if n == 1 then "vote" else "votes")
			strokes[option.mode].Enabled = mine == option.mode
		end
	end)
end

return VoteUi
