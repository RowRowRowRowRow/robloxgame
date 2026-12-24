--!strict
-- "Core Plate" mode vote (BR_Vote = "core"; mockup: art/ui/mockup/shots/3_lobby_vote.png). A rounded
-- gunmetal panel, the countdown in gold, and one card per mode with its icon, name, team size and a
-- dot per vote (yours white). Your pick gets a white outline and a YOUR PICK tag; once the vote
-- locks the winner reads WINNER and the others dim. Draw-only: VoteUi feeds update() a VoteView.

local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config)
local ChatClear = require(script.Parent.ChatClear)
local K = require(script.Parent.CoreKit)

export type VoteView = {
	mapName: string?,
	left: number,
	counts: { [string]: number },
	mine: string?,
	winner: string?,
	pad: boolean,
	touch: boolean,
	cursor: string,
	practice: boolean,
	canCast: boolean,
	preview: boolean,
}

local VoteCore = {}

local CARD_W, CARD_H, GAP, DOTS = 148, 112, 10, 8

local function modeLabel(mode: string): string
	local m = (Config.Modes :: any)[mode]
	return string.upper(if m then m.label else mode)
end

local function modeSize(mode: string): string
	local m = (Config.Modes :: any)[mode]
	if not m or not m.teams then
		return ("Up to %d players"):format(if m and m.maxPlayers then m.maxPlayers else 8)
	end
	local parts = {}
	for _ in m.teams do
		table.insert(parts, tostring(m.teamSize))
	end
	return table.concat(parts, " v ")
end

type Card = {
	panel: K.Panel,
	icon: ImageLabel,
	name: TextLabel,
	size: TextLabel,
	dots: { Frame },
	pick: K.Plate,
	pickText: TextLabel,
	pad: TextLabel,
	color: Color3,
}

function VoteCore.mount(gui: ScreenGui, modes: { string })
	local n = #modes
	local width = math.max(324, 28 + n * CARD_W + (n - 1) * GAP)
	local height = 48 + CARD_H + 46
	local root = K.box(gui, "CoreVote")
	root.AnchorPoint = Vector2.new(0.5, 0)
	root.Size = UDim2.fromOffset(width, height + K.LIP)
	root.Visible = false
	local scale = Instance.new("UIScale")
	scale.Parent = root
	local panel = K.panel(root, "Panel", 0, 0, width, height, K.GUN, 14)
	local title = K.text(panel.face, "Title", K.HEAVY, 17, K.WHITE)
	K.at(title, 14, 3, width - 96, 30)
	title.TextXAlignment = Enum.TextXAlignment.Left
	local timer = K.text(panel.face, "Timer", K.ROUND, 28, K.GOLD)
	K.at(timer, width - 78, 3, 64, 30)
	timer.TextXAlignment = Enum.TextXAlignment.Right

	local clicks: { [string]: TextButton } = {}
	local cards: { Card } = {}
	local x0 = (width - (n * CARD_W + (n - 1) * GAP)) / 2
	for i, mode in modes do
		local x = x0 + (i - 1) * (CARD_W + GAP)
		local colors = K.modeColors(mode)
		local card = K.panel(panel.face, mode, x, 48, CARD_W, CARD_H, K.CARD, 10, 46)
		K.panelColor(card, K.CARD, 46, K.GUN_HI)
		local icon = K.icon(card.face, mode, 46, UDim2.new(0.5, 0, 0, 20), Vector2.new(0.5, 0))
		local name = K.text(card.face, "Name", K.HEAVY, 15, K.WHITE)
		K.at(name, 4, 66, CARD_W - 8, 20)
		name.Text = modeLabel(mode)
		local size = K.text(card.face, "Size", K.BOLD, 12, K.DIM)
		K.at(size, 6, 86, CARD_W - 12, 16)
		size.Text = modeSize(mode)
		-- Vote dots along the bottom edge.
		local dots: { Frame } = {}
		for d = 1, DOTS do
			local dot = K.box(card.root, "Vote" .. d, colors[1])
			dot.AnchorPoint = Vector2.new(0.5, 0.5)
			dot.Size = UDim2.fromOffset(13, 13)
			dot.ZIndex = 4
			K.corner(dot)
			K.stroke(dot, K.NAVY, 2)
			dot.Visible = false
			dots[d] = dot
		end
		local pick, pickText = K.tag(card.root, "Pick", (CARD_W - 104) / 2, -12, 104, "YOUR PICK", K.WHITE, K.NAVY)
		pick.root.ZIndex = 4
		local pad = K.text(panel.face, "Pad", K.HEAVY, 12, K.GOLD)
		K.at(pad, x, 48 + CARD_H + 10, CARD_W, 16)
		local hit = K.hit(card.root, mode)
		clicks[mode] = hit
		cards[i] = { panel = card, icon = icon, name = name, size = size, dots = dots, pick = pick, pickText = pickText, pad = pad, color = colors[1] }
	end
	local footer = K.text(panel.face, "Footer", K.BOLD, 13, K.DIM)
	K.at(footer, 10, height - 21, width - 20, 18)

	local function update(v: VoteView)
		ChatClear.place(gui, root, scale, width, 8)
		scale.Scale = math.min(scale.Scale, K.scaleFor(gui, 0.6, 1.15))
		-- At ChatClear's scale floor, shift only as far as needed to clear a wide chat.
		if scale.Scale == 0.5 then
			local chat = ChatClear.corner(gui.Parent :: Instance)
			if chat and chat.Y > 8 then
				local half = width * scale.Scale / 2
				local centre = gui.AbsoluteSize.X / 2
				local shift = math.max(0, math.min(chat.X + 10 + half - centre, centre - half - 10))
				root.Position = UDim2.new(0.5, shift, 0, 8)
			end
		end
		title.Text = if v.winner then "Mode locked" else "Vote for next match"
		timer.Text = ("0:%02d"):format(math.clamp(v.left, 0, 59))
		for i, mode in modes do
			local c = cards[i]
			if mode == "Team2" then
				c.name.Text = if v.mapName then modeLabel(mode) .. "  " .. modeSize(mode) else modeLabel(mode)
				c.size.Text = v.mapName or modeSize(mode)
			end
			local picked = v.mine == mode
			local won = v.winner == mode
			local lost = v.winner ~= nil and not won
			c.panel.stroke.Color = if won then K.GREEN elseif picked then K.WHITE else K.NAVY
			c.panel.face.BackgroundTransparency = if lost then 0.45 else 0
			c.icon.ImageTransparency = if lost then 0.6 else 0
			c.name.TextTransparency = if lost then 0.5 else 0
			c.pick.root.Visible = picked or won
			K.paint(c.pick, if won then K.GREEN else K.WHITE)
			c.pickText.Text = if won then "WINNER" else "YOUR PICK"
			-- Dots: one per vote, yours first and white, centred under the card.
			local count = math.min(v.counts[mode] or 0, DOTS)
			for d, dot in c.dots do
				dot.Visible = d <= count
				dot.BackgroundColor3 = if picked and d == 1 then K.WHITE else c.color
				dot.Position = UDim2.new(0.5, (d - (count + 1) / 2) * 17, 0, CARD_H)
			end
			c.pad.Text = if v.pad and v.canCast then Config.Controls.VoteGamepadNames[i] or "" else ""
			clicks[mode].Interactable = v.canCast and not v.preview
		end
		footer.Text = if v.winner then modeLabel(v.winner) .. " it is - get ready"
			elseif not v.canCast then "Voting closed"
			elseif v.practice then (if v.pad then "D-pad" elseif v.touch then "Tap a mode" else v.cursor .. " + click") .. " to vote and join"
			elseif v.pad then "D-pad to vote"
			elseif v.touch then "Tap a mode to vote"
			else "Click a mode to vote"
	end

	return { root = root, clicks = clicks, update = update }
end

return VoteCore
