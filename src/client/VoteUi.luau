--!strict
-- Lobby vote panel at the top of the screen:
--   "Game Starting in N Seconds"
--   [ Vote for the next gamemode ]
--   three slanted buttons (Free-for-all, 2 Teams, 4 Teams), each with a vote-count badge.
-- Your pick is outlined in white; click another to change it. When the result is certain the
-- vote locks: the winner stays bright, the others dim. Shown while a vote is open and you're not
-- in a match.
-- The panel stays top-centre and scales down to clear the chat window (see ChatClear).

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local VoteRules = require(Shared.Rules.VoteRules)
local Net = require(Shared.Net)
local ChatClear = require(script.Parent.ChatClear)
local State = require(script.Parent.State)
local ProgressUi = require(script.Parent.ProgressUi)
local Controls = require(script.Parent.Controls)
local Concepts = require(script.Parent.VoteConcepts)
local Toybox = require(script.Parent.UiToybox)
local Jumbotron = require(script.Parent.UiJumbotron)
local Icons = require(script.Parent.Icons)

-- Vote styles picked by the player attribute BR_Vote ("core" by default; "legacy" = the panel below).
local SKINS: { [string]: (ScreenGui, { string }) -> any } = {
	codexA = function(g, ms) return Concepts.mount(g, false, ms) end,
	codexB = function(g, ms) return Concepts.mount(g, true, ms) end,
	claudeA = Toybox.vote.mount, -- Claude's "Toybox"
	claudeB = Jumbotron.vote.mount, -- Claude's "Jumbotron"
	core = require(script.Parent.VoteCore).mount, -- "Core Plate", the default
}
local Palette = Config.Palette

local player = Players.LocalPlayer

local VoteUi = {}

-- Gradient colours per mode (top, bottom), in Config.ModeOrder.
-- 2 Teams is Orange-dominant with a Blue foot (the gradient is eased, see slantButton), so it
-- doesn't pass through a muddy mid-tone.
local COLORS: { [string]: { Color3 } } = {
	FFA = { Palette.Violet:Lerp(Palette.WarmWhite, 0.2), Palette.Violet:Lerp(Palette.Gunmetal, 0.3) },
	Team2 = { Palette.Orange, Palette.Blue },
	Team4 = { Palette.Green:Lerp(Palette.WarmWhite, 0.15), Palette.Green:Lerp(Palette.Gunmetal, 0.3) },
}

local BUTTON_W, BUTTON_H, SLANT = 168, 54, 16
local STRIP = 2 -- strip height in px; the slant is built from these
local OUTLINE = Palette.Gunmetal:Lerp(Color3.new(0, 0, 0), 0.4)
local SELECTED = Palette.WarmWhite
local TOP = 6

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
	icon: ImageLabel?,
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
			local color = top:Lerp(bottom, (i / (rows - 1)) ^ 3)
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
	label.TextColor3 = Palette.WarmWhite
	label.Text = text
	label.ZIndex = 3
	label.Parent = root
	textStroke(label, 2)

	-- Vote-count badge on the top-right corner.
	local badge = Instance.new("Frame")
	badge.Position = UDim2.fromOffset(BUTTON_W - 22, -12)
	badge.Size = UDim2.fromOffset(28, 28)
	badge.BackgroundColor3 = Palette.Gunmetal
	badge.ZIndex = 4
	badge.Parent = root
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = badge
	local badgeStroke = Instance.new("UIStroke")
	badgeStroke.Color = Palette.WarmWhite
	badgeStroke.Thickness = 2
	badgeStroke.Parent = badge
	local count = Instance.new("TextLabel")
	count.BackgroundTransparency = 1
	count.Size = UDim2.fromScale(1, 1)
	count.Font = Enum.Font.GothamBlack
	count.TextSize = 18
	count.TextColor3 = Palette.WarmWhite
	count.Text = "0"
	count.ZIndex = 5
	count.Parent = badge

	local click = Instance.new("TextButton")
	click.BackgroundTransparency = 1
	click.Size = UDim2.fromScale(1, 1)
	click.Text = ""
	click.Active = true
	click.Interactable = false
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
	if b.icon then
		b.icon.ImageTransparency = if dimmed then 0.45 else 0
	end
end

function VoteUi.start()
	local VoteRemote = Net.event("Lobby_Vote")
	local modes: { string } = Config.ModeOrder

	local gui = Instance.new("ScreenGui")
	gui.Name = "BombRushVote"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	local defaultLayers = gui.ZIndexBehavior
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


	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, 0, 0, 40)
	title.Font = Enum.Font.FredokaOne
	title.TextSize = 30
	title.TextColor3 = Palette.WarmWhite
	title.Parent = root
	textStroke(title, 3)

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.Position = UDim2.fromOffset(0, 44)
	panel.Size = UDim2.new(1, 0, 0, 122)
	panel.BackgroundColor3 = Palette.Gunmetal
	panel.BackgroundTransparency = 0.2
	panel.Parent = root
	local panelCorner = Instance.new("UICorner")
	panelCorner.CornerRadius = UDim.new(0, 6)
	panelCorner.Parent = panel
	local panelStroke = Instance.new("UIStroke")
	panelStroke.Color = Palette.WarmWhite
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
	header.TextColor3 = Palette.WarmWhite
	header.Parent = panel
	textStroke(header, 2)

	local buttons: { [string]: SlantButton } = {}
	local defaultClicks: { [string]: TextButton } = {}
	local activeClicks = defaultClicks
	local preview = false
	local padHints: { TextLabel } = {}
	local function cast(mode: string): boolean
		local v = State.vote
		if not player:GetAttribute("BR_Afk") and not State.overlayOpen and not preview and v and not State.inMatch()
			and VoteRules.canCast(v.active == true, v.locked == true, Workspace:GetServerTimeNow(), v.endsAt or 0)
		then
			VoteRemote:FireServer(mode)
			return true
		end
		return false
	end
	for i, mode in modes do
		local colors = COLORS[mode] or { Color3.new(0.8, 0.8, 0.8), Color3.new(0.5, 0.5, 0.5) }
		local label = (Config.Modes :: any)[mode].label
		local b = slantButton(panel, 20 + (i - 1) * (BUTTON_W + 16), 52, label, colors[1], colors[2])
		b.root.Name = mode
		-- The mode's icon on the left of the button; the label moves over to make room.
		local icon = Icons.image(b.root, mode, BUTTON_H + 6, UDim2.fromOffset(SLANT / 2 - 2, -3))
		icon.ZIndex = 4
		b.label.Position = UDim2.fromOffset(SLANT / 2 + BUTTON_H - 4, 0)
		b.label.Size = UDim2.fromOffset(BUTTON_W - BUTTON_H - 4, BUTTON_H)
		b.label.TextScaled = true
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = 22
		cap.Parent = b.label
		b.icon = icon
		b.click.Activated:Connect(function()
			cast(mode)
		end)
		buttons[mode] = b
		defaultClicks[mode] = b.click
		-- Gamepad: which D-pad direction votes for this mode (Config.Controls.VoteGamepad).
		local pad = Instance.new("TextLabel")
		pad.BackgroundTransparency = 1
		pad.Position = UDim2.fromOffset(20 + (i - 1) * (BUTTON_W + 16), 52 + BUTTON_H + 1)
		pad.Size = UDim2.fromOffset(BUTTON_W - SLANT, 14)
		pad.Font = Enum.Font.GothamBlack
		pad.TextSize = 13
		pad.TextColor3 = Palette.CoreGold
		pad.Text = Config.Controls.VoteGamepadNames[i] or ""
		pad.Parent = panel
		table.insert(padHints, pad)
	end

	if player:GetAttribute("BR_Vote") == nil then
		player:SetAttribute("BR_Vote", "core")
	end
	local variants: { [string]: any } = {}
	local samples: { [string]: any } = {}
	for name, mount in SKINS do
		variants[name] = mount(gui, modes)
		samples[name] = mount(gui, Concepts.previewModes)
	end
	for _, skin in variants do
		for mode, click in skin.clicks do
			click.Activated:Connect(function()
				if activeClicks == skin.clicks then
					cast(mode)
				end
			end)
		end
	end

	-- Vote buttons take precedence over the practice swing action on mouse clicks.
	ContextActionService:BindActionAtPriority("BR_VoteClick", function(_, inputState)
		if inputState == Enum.UserInputState.Begin and gui.Enabled and State.inPractice() then
			local inset = GuiService:GetGuiInset()
			local pointer = UserInputService:GetMouseLocation() - inset
			for _, click in activeClicks do
				local topLeft = click.AbsolutePosition
				local bottomRight = topLeft + click.AbsoluteSize
				if pointer.X >= topLeft.X and pointer.X < bottomRight.X
					and pointer.Y >= topLeft.Y and pointer.Y < bottomRight.Y
				then
					return Enum.ContextActionResult.Sink
				end
			end
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.ContextActionPriority.High.Value, Enum.UserInputType.MouseButton1)

	-- Gamepad: the D-pad votes (left, up, right, down = the modes in order), anywhere, no cursor needed.
	ContextActionService:BindActionAtPriority("BR_VotePad", function(_, inputState, input)
		if inputState ~= Enum.UserInputState.Begin or not gui.Enabled or State.menuOpen then
			return Enum.ContextActionResult.Pass
		end
		local index = table.find(Config.Controls.VoteGamepad, input.KeyCode)
		local mode = index and modes[index]
		if mode and cast(mode) then
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.ContextActionPriority.High.Value, 
		Config.Controls.VoteGamepad[1], Config.Controls.VoteGamepad[2], Config.Controls.VoteGamepad[3], Config.Controls.VoteGamepad[4])

	RunService.RenderStepped:Connect(function()
		local style = player:GetAttribute("BR_Vote")
		local sample = player:GetAttribute("BR_VotePreview")
		local skins = if sample == "multi" then samples else variants
		local skin = if typeof(style) == "string" then skins[style] else nil
		preview = skin ~= nil and (sample == true or sample == "multi")
		local live = State.vote
		local open = not player:GetAttribute("BR_Afk") and live ~= nil and live.active == true and not State.inMatch()
		local hud = player:GetAttribute("BR_Hud")
		local hudPreview = typeof(hud) == "string" and SKINS[hud] ~= nil and player:GetAttribute("BR_HudPreview") == true
		-- Always recompute from the live ballot, including the first frame after restoring.
		gui.Enabled = not State.overlayOpen and ((open and not hudPreview) or preview)
		-- One writer for the camera's lobby cursor flag. Rewards can outlast the vote.
		State.voteOpen = (gui.Enabled and open) or ProgressUi.rewardsVisible()
		if not gui.Enabled then
			return
		end
		local v: any = if preview then Concepts.fixture else live
		root.Visible = skin == nil
		gui.DisplayOrder = if skin then 9 else 5
		gui.ZIndexBehavior = if skin then Enum.ZIndexBehavior.Sibling else defaultLayers
		for _, item in variants do
			item.root.Visible = item == skin
		end
		for _, item in samples do
			item.root.Visible = item == skin
		end
		activeClicks = if skin then skin.clicks else defaultClicks
		local now = Workspace:GetServerTimeNow()
		local endsAt = v.endsAt or 0
		local canCast = preview or VoteRules.canCast(open, v.locked == true, now, endsAt)
		local left = if preview then v.left else math.max(0, math.ceil(endsAt - now))
		local winner = if v.locked then v.winner else nil
		local mine = if preview then v.mine else v.votes and v.votes[tostring(player.UserId)]
		local mapName = v.nextMap and (Config.MapNames :: any)[v.nextMap]
		if skin then
			skin.update({
				mapName = mapName,
				left = left, winner = winner, mine = mine, counts = v.counts or {},
				cursor = Controls.key("VoteCursor"), pad = Controls.gamepad(), practice = State.inPractice(), touch = Controls.touch(),
				canCast = canCast, preview = preview,
			})
			return
		end
		ChatClear.place(gui, root, rootScale, width, TOP)
		title.Text = ("Game Starting in %d %s"):format(left, if left == 1 then "Second" else "Seconds")
		header.Text = if winner then ("%s wins!"):format((Config.Modes :: any)[winner].label) elseif canCast and Controls.gamepad() then "D-pad to vote" elseif State.inPractice() and canCast then "Hold " .. Controls.key("VoteCursor") .. " to vote" else "Vote for the next gamemode"
		for _, p in padHints do
			p.Visible = canCast and Controls.gamepad()
		end
		for _, mode in modes do
			local b = buttons[mode]
			if mode == "Team2" and mapName then
				b.label.Text = Config.Modes.Team2.label .. "\n" .. mapName
			end
			b.click.Interactable = canCast
			b.count.Text = tostring((v.counts and v.counts[mode]) or 0)
			styleButton(b, mine == mode, winner ~= nil and winner ~= mode)
		end
	end)
end

return VoteUi
