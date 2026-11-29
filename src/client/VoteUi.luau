--!strict
-- Lobby vote panel at the top of the screen:
--   "Game Starting in N Seconds"
--   [ Vote for the next gamemode ]
--   three slanted buttons (Free-for-all, 2 Teams, 4 Teams), each with a vote-count badge.
-- Your pick is outlined in white; click another to change it. When the result is certain the
-- vote locks: the winner stays bright, the others dim. Shown while a vote is open and you're not
-- in a match.
-- The panel keeps clear of the chat window (top-left): if they'd overlap, it moves right of the
-- chat, shrinking to fit, or drops below it when even that won't fit.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local State = require(script.Parent.State)

local player = Players.LocalPlayer

local VoteUi = {}

-- Gradient colours per mode (top, bottom), in Config.ModeOrder.
local COLORS: { [string]: { Color3 } } = {
	FFA = { Color3.fromRGB(255, 205, 60), Color3.fromRGB(235, 135, 20) },
	Team2 = { Color3.fromRGB(95, 180, 255), Color3.fromRGB(35, 105, 215) },
	Team4 = { Color3.fromRGB(130, 235, 85), Color3.fromRGB(45, 165, 40) },
}

local BUTTON_W, BUTTON_H, SLANT = 168, 54, 16
local STRIP = 2 -- strip height in px; the slant is built from these
local OUTLINE = Color3.fromRGB(18, 22, 34)
local SELECTED = Color3.new(1, 1, 1)
local MARGIN = 8 -- gap kept between the panel and the chat window / screen edge
local MIN_SCALE = 0.75 -- smallest the panel shrinks to fit beside the chat
local TOP = 6

-- Bottom-right corner of the visible chat window (legacy chat or TextChatService), in the
-- coordinates of a ScreenGui with the default GUI inset, or nil when no chat is showing.
local function chatCorner(playerGui: Instance): Vector2?
	if TextChatService.ChatVersion == Enum.ChatVersion.TextChatService then
		local window = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
		if not window or not window.Enabled then
			return nil
		end
		local corner = window.AbsolutePosition + window.AbsoluteSize
		local bar = TextChatService:FindFirstChildOfClass("ChatInputBarConfiguration")
		if bar and bar.Enabled then
			corner = corner:Max(bar.AbsolutePosition + bar.AbsoluteSize)
		end
		return if corner.X > 0 and corner.Y > 0 then corner else nil
	end
	local chat = playerGui:FindFirstChild("Chat")
	local frame = chat and chat:FindFirstChild("Frame")
	if not chat or not chat:IsA("ScreenGui") or not chat.Enabled or not frame or not frame:IsA("GuiObject") or not frame.Visible then
		return nil
	end
	return frame.AbsolutePosition + frame.AbsoluteSize
end

local function textStroke(label: TextLabel, thickness: number)
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.Color = OUTLINE
	s.Thickness = thickness
	s.Parent = label
end

type SlantButton = {
	root: Frame,
	border: { Frame },
	fill: { { frame: Frame, color: Color3 } },
	label: TextLabel,
	count: TextLabel,
	click: TextButton,
}

-- A parallelogram leaning right ("/"), drawn as horizontal strips: each strip is a dark outline
-- frame with a colour-graded fill inset by 2 px, shifted right a little more towards the top.
local function slantButton(parent: Instance, x: number, y: number, text: string, top: Color3, bottom: Color3): SlantButton
	local root = Instance.new("Frame")
	root.BackgroundTransparency = 1
	root.Position = UDim2.fromOffset(x, y)
	root.Size = UDim2.fromOffset(BUTTON_W, BUTTON_H)
	root.Parent = parent

	local rows = BUTTON_H // STRIP
	local border: { Frame } = {}
	local fill: { { frame: Frame, color: Color3 } } = {}
	local width = BUTTON_W - SLANT
	for i = 0, rows - 1 do
		local shift = math.floor(SLANT * (1 - i / (rows - 1)) + 0.5)
		local edge = Instance.new("Frame")
		edge.BorderSizePixel = 0
		edge.BackgroundColor3 = OUTLINE
		edge.Position = UDim2.fromOffset(shift, i * STRIP)
		edge.Size = UDim2.fromOffset(width, STRIP)
		edge.Parent = root
		table.insert(border, edge)
		if i > 0 and i < rows - 1 then
			local color = top:Lerp(bottom, i / (rows - 1))
			local f = Instance.new("Frame")
			f.BorderSizePixel = 0
			f.BackgroundColor3 = color
			f.Position = UDim2.fromOffset(shift + 3, i * STRIP)
			f.Size = UDim2.fromOffset(width - 6, STRIP)
			f.ZIndex = 2
			f.Parent = root
			table.insert(fill, { frame = f, color = color })
		end
	end

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromOffset(SLANT / 2, 0)
	label.Size = UDim2.fromOffset(width, BUTTON_H)
	label.Font = Enum.Font.GothamBlack
	label.TextSize = 22
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = text
	label.ZIndex = 3
	label.Parent = root
	textStroke(label, 2)

	-- Vote-count badge on the top-right corner.
	local badge = Instance.new("Frame")
	badge.Position = UDim2.fromOffset(BUTTON_W - 22, -12)
	badge.Size = UDim2.fromOffset(28, 28)
	badge.BackgroundColor3 = Color3.fromRGB(28, 30, 38)
	badge.ZIndex = 4
	badge.Parent = root
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = badge
	local badgeStroke = Instance.new("UIStroke")
	badgeStroke.Color = Color3.new(1, 1, 1)
	badgeStroke.Thickness = 2
	badgeStroke.Parent = badge
	local count = Instance.new("TextLabel")
	count.BackgroundTransparency = 1
	count.Size = UDim2.fromScale(1, 1)
	count.Font = Enum.Font.GothamBlack
	count.TextSize = 18
	count.TextColor3 = Color3.new(1, 1, 1)
	count.Text = "0"
	count.ZIndex = 5
	count.Parent = badge

	local click = Instance.new("TextButton")
	click.BackgroundTransparency = 1
	click.Size = UDim2.fromScale(1, 1)
	click.Text = ""
	click.ZIndex = 6
	click.Parent = root
	local scale = Instance.new("UIScale")
	scale.Parent = root
	click.MouseEnter:Connect(function()
		scale.Scale = 1.05
	end)
	click.MouseLeave:Connect(function()
		scale.Scale = 1
	end)

	return { root = root, border = border, fill = fill, label = label, count = count, click = click }
end

local function styleButton(b: SlantButton, picked: boolean, dimmed: boolean)
	local edgeColor = if picked then SELECTED else OUTLINE
	for _, edge in b.border do
		edge.BackgroundColor3 = edgeColor
	end
	for _, f in b.fill do
		f.frame.BackgroundColor3 = if dimmed then f.color:Lerp(Color3.new(0, 0, 0), 0.55) else f.color
	end
	b.label.TextTransparency = if dimmed then 0.45 else 0
end

function VoteUi.start()
	local VoteRemote = Net.event("Lobby_Vote")
	local modes: { string } = Config.ModeOrder

	local gui = Instance.new("ScreenGui")
	gui.Name = "BombRushVote"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	local width = 20 * 2 + BUTTON_W * #modes + 16 * (#modes - 1)
	local root = Instance.new("Frame")
	root.Name = "Root"
	root.BackgroundTransparency = 1
	root.AnchorPoint = Vector2.new(0.5, 0)
	root.Position = UDim2.new(0.5, 0, 0, TOP)
	root.Size = UDim2.fromOffset(width, 170)
	root.Parent = gui
	local rootScale = Instance.new("UIScale")
	rootScale.Parent = root

	-- Centred at the top unless that overlaps the chat window; see the header comment.
	local function placeClearOfChat()
		local screen = gui.AbsoluteSize
		local chat = chatCorner(gui.Parent :: Instance)
		local x, y, scale = screen.X / 2, TOP, 1
		if chat and (screen.X - width) / 2 < chat.X + MARGIN then
			local room = screen.X - chat.X - 2 * MARGIN
			if room >= width * MIN_SCALE then
				scale = math.min(1, room / width)
				x = chat.X + MARGIN + width * scale / 2
			else
				y = chat.Y + MARGIN
				scale = math.clamp((screen.X - 2 * MARGIN) / width, 0.5, 1)
			end
		end
		root.Position = UDim2.fromOffset(x, y)
		rootScale.Scale = scale
	end

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, 0, 0, 40)
	title.Font = Enum.Font.GothamBlack
	title.TextSize = 30
	title.TextColor3 = Color3.new(1, 1, 1)
	title.Parent = root
	textStroke(title, 3)

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.Position = UDim2.fromOffset(0, 44)
	panel.Size = UDim2.new(1, 0, 0, 122)
	panel.BackgroundColor3 = Color3.fromRGB(24, 34, 58)
	panel.BackgroundTransparency = 0.2
	panel.Parent = root
	local panelCorner = Instance.new("UICorner")
	panelCorner.CornerRadius = UDim.new(0, 6)
	panelCorner.Parent = panel
	local panelStroke = Instance.new("UIStroke")
	panelStroke.Color = Color3.fromRGB(170, 190, 255)
	panelStroke.Transparency = 0.55
	panelStroke.Thickness = 2
	panelStroke.Parent = panel

	local header = Instance.new("TextLabel")
	header.Name = "Header"
	header.BackgroundTransparency = 1
	header.Position = UDim2.fromOffset(0, 6)
	header.Size = UDim2.new(1, 0, 0, 32)
	header.Font = Enum.Font.GothamBold
	header.TextSize = 24
	header.TextColor3 = Color3.new(1, 1, 1)
	header.Parent = panel
	textStroke(header, 2)

	local buttons: { [string]: SlantButton } = {}
	for i, mode in modes do
		local colors = COLORS[mode] or { Color3.new(0.8, 0.8, 0.8), Color3.new(0.5, 0.5, 0.5) }
		local label = (Config.Modes :: any)[mode].label
		local b = slantButton(panel, 20 + (i - 1) * (BUTTON_W + 16), 52, label, colors[1], colors[2])
		b.root.Name = mode
		b.click.Activated:Connect(function()
			VoteRemote:FireServer(mode)
		end)
		buttons[mode] = b
	end

	RunService.RenderStepped:Connect(function()
		local v = State.vote
		local open = v ~= nil and v.active == true and not State.inMatch()
		gui.Enabled = open
		State.voteOpen = open
		if not open or not v then
			return
		end
		placeClearOfChat()
		local left = math.max(0, math.ceil((v.endsAt or 0) - Workspace:GetServerTimeNow()))
		title.Text = ("Game Starting in %d %s"):format(left, if left == 1 then "Second" else "Seconds")
		local winner = if v.locked then v.winner else nil
		header.Text = if winner then ("%s wins!"):format((Config.Modes :: any)[winner].label) else "Vote for the next gamemode"
		local mine = v.votes and v.votes[tostring(player.UserId)]
		for _, mode in modes do
			local b = buttons[mode]
			b.count.Text = tostring((v.counts and v.counts[mode]) or 0)
			styleButton(b, mine == mode, winner ~= nil and winner ~= mode)
		end
	end)
end

return VoteUi
