--!strict
-- Presentation only. VoteUi owns input, eligibility, server time and player identity.
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config)
local K = require(script.Parent.ConceptKit)
local P = Config.Palette
local ink, paper, gold = P.Gunmetal, P.WarmWhite, P.CoreGold
local box, label = K.box, K.label
local VoteConcepts = {}

export type View = {
	left: number,
	counts: { [string]: number },
	mine: string?,
	winner: string?,
	cursor: string,
	pad: boolean,
	touch: boolean,
	practice: boolean,
	canCast: boolean,
	preview: boolean,
}

VoteConcepts.previewModes = { "FFA", "Team2", "Team4" }
VoteConcepts.fixture = {
	active = true,
	counts = { FFA = 2, Team2 = 4, Team4 = 0 },
	mine = "Team2",
	left = 8,
}

local function formatSize(mode: string): string
	local data = (Config.Modes :: any)[mode]
	if not data.teams then return "SOLO" end
	local sizes = {}
	for _ in data.teams do
		table.insert(sizes, tostring(data.teamSize))
	end
	return table.concat(sizes, "v")
end

local function ticket(parent: Frame, index: number, solo: boolean, mode: string)
	local w = if solo then 296 else 148
	local root = K.ribbon(parent, (index - 1) * 138, if solo then 0 else 36, w, 80, ink)
	local face, paint = K.ribbon(root, 4, 4, w - 8, 72, gold)
	local accent = if mode == "Team2" then gold elseif mode == "Team4" then P.Green else P.Violet
	local title = label(face, 14, 5, w - (if solo then 94 else 36), 32, K.italic, if solo then 28 else 19, ink, "")
	local detail = label(face, 10, 38, w - (if solo then 90 else 35), 25, K.bold, 14, ink, "")
	local tab = K.ribbon(root, if solo then w - 78 else w - 46, if solo then 13 else -9, if solo then 64 else 42, if solo then 54 else 25, ink)
	local count = label(tab, 4, 0, if solo then 56 else 34, if solo then 34 else 24, K.italic, if solo then 25 else 16, paper, "")
	if solo then
		label(tab, 2, 31, 52, 16, K.bold, 11, K.muted, "VOTES")
	end
	local underline = box(root, "Pick", 12, 75, w - 44, 5, paper)
	local size = formatSize(mode)
	local name = (Config.Modes :: any)[mode].label
	return root, function(total: number, picked: boolean, winner: boolean, dim: boolean, hint: string)
		paint(if dim then K.steel else accent)
		count.Text = tostring(total)
		underline.Visible = picked
		title.Text = if solo then "READY  ·  " .. size else name
		detail.Text = if winner then "WINNER" elseif picked then "YOUR PICK" elseif hint ~= "" then hint elseif solo then name else size
		title.TextColor3 = if dim then K.muted else ink
		detail.TextColor3 = title.TextColor3
	end
end

local function switch(parent: Frame, index: number, solo: boolean, mode: string)
	local root = K.plate(parent, 0, if solo then 0 else 36 + (index - 1) * 60, 324, if solo then 108 else 56)
	local y = if solo then 43 else 5
	if solo then
		label(root, 10, 4, 196, 34, K.black, 18, paper, (Config.Modes :: any)[mode].label .. "  /  " .. formatSize(mode))
	end
	local key = box(root, "Switch", 9, y, 306, if solo then 56 else 44, K.steel)
	local face = box(key, "Face", 0, 0, 306, if solo then 51 else 40, gold)
	local colors = if mode == "Team2" then { P.Orange, P.Blue } elseif mode == "Team4" then { P.Orange, P.Blue, P.Green, P.Violet } else { P.Violet }
	local diagram = box(face, "Sides", 8, if solo then 9 else 4, 32, 32, ink)
	for i, color in colors do
		local columns = math.min(2, #colors)
		local w, h = 24 / columns, if #colors == 4 then 12 else 24
		local cell = box(diagram, "Team", 5 + (i - 1) % columns * w, 5 + ((i - 1) // columns) * h, w - 2, h - 2, color)
		if #colors == 1 then
			cell.Size = UDim2.fromOffset(16, 16)
			cell.Position = UDim2.fromOffset(8, 8)
			cell.Rotation = 45
		end
	end
	label(face, 45, 1, 111, if solo then 48 else 37, K.round, if solo then 29 else 20, ink, if solo then "Ready" else (Config.Modes :: any)[mode].label)
	local lamp = K.dot(face, 162, if solo then 20 else 15, 10, ink)
	local status = label(face, 175, 0, 78, if solo then 50 else 40, K.black, 12, ink, "")
	local well = box(face, "Votes", 257, if solo then 6 else 4, 43, if solo then 39 else 32, ink)
	local count = label(well, 0, 0, 43, if solo then 38 else 31, K.round, 23, paper, "")
	return root, function(total: number, picked: boolean, winner: boolean, dim: boolean, hint: string)
		face.BackgroundColor3 = if dim then K.steel elseif picked or winner then P.Green elseif solo then gold else paper
		face.Position = UDim2.fromOffset(0, if picked then 3 else 0)
		lamp.BackgroundColor3 = if picked or winner then paper else K.steel
		status.Text = if winner then "WINNER" elseif picked then "YOUR PICK" elseif hint ~= "" then hint elseif solo then "VOTE" else formatSize(mode)
		count.Text = tostring(total)
	end
end

function VoteConcepts.mount(gui: ScreenGui, workshop: boolean, modes: { string })
	local solo = #modes == 1
	local width = if workshop then 324 elseif solo then 390 else 138 * #modes + 10
	local height = if workshop then (if solo then 108 else 36 + #modes * 60) elseif solo then 80 else 116
	local root = box(gui, if workshop then "Workshop" else "Circuit", 0, 0, width, height + 26)
	root.Visible = false
	local scale = K.scale(root, 0)
	local clicks: { [string]: TextButton } = {}
	local painters = {}
	local make = if workshop then switch else ticket
	for i, mode in modes do
		local row, draw = make(root, i, solo, mode)
		painters[i] = draw
		local hit = Instance.new("TextButton")
		hit.Name = mode
		hit.BackgroundTransparency = 1
		hit.Size = UDim2.new(1, if workshop or solo then 0 else -10, 1, 0)
		hit.Text = ""
		hit.Interactable = false
		hit.ZIndex = 5
		hit.Parent = row
		clicks[mode] = hit
	end
	local clock: TextLabel
	local heading: TextLabel? = nil
	if not solo then
		local bar = if workshop then K.plate(root, 0, 0, width, 33) else K.ribbon(root, 14, 0, width - 28, 33, ink)
		heading = label(bar, 12, 0, width - 130, 32, if workshop then K.black else K.italic, 18, paper, "")
		clock = label(bar, width - 116, 0, 70, 32, if workshop then K.round else K.italic, 23, gold, "")
	elseif workshop then
		clock = label(root, 215, 1, 92, 39, K.round, 27, gold, "")
	else
		local tail = K.ribbon(root, 276, 0, 114, 80, ink)
		for i = 0, 1 do
			box(tail, "Stripe", 91 + 6 * i, 9, 3, 60, if i == 0 then P.Orange else P.Blue).Rotation = 14
		end
		label(tail, 16, 8, 72, 19, K.bold, 12, K.muted, "START IN")
		clock = label(tail, 12, 25, 75, 44, K.italic, 34, paper, "")
	end
	local note = box(root, "Note", (width - 262) / 2, height + 2, 262, 24, ink)
	local footer = label(note, 3, 0, 256, 24, K.bold, 13, paper, "")
	local function update(v: View)
		K.place(gui, root, scale, width)
		clock.Text = tostring(v.left) .. "s"
		if heading then
			heading.Text = if v.winner then "MODE LOCKED" else "CHOOSE A MODE"
		end
		note.Visible = v.practice or v.winner ~= nil or not v.canCast or (v.pad and solo)
		footer.Text = if v.winner then (Config.Modes :: any)[v.winner].label .. " locked in"
			elseif not v.canCast then "Voting closed"
			elseif v.practice and v.pad and solo then (Config.Controls.VoteGamepadNames[1] or "D-pad") .. " to vote and join play"
			elseif v.practice then (if v.pad then "D-pad" elseif v.touch then "Tap" else "Hold " .. v.cursor) .. " to vote and join play"
			else Config.Controls.VoteGamepadNames[1] or ""
		for i, mode in modes do
			local hint = if v.pad and v.canCast then Config.Controls.VoteGamepadNames[i] or "" else ""
			painters[i](v.counts[mode] or 0, v.mine == mode, v.winner == mode, v.winner ~= nil and v.winner ~= mode, hint)
			clicks[mode].Interactable = v.canCast and not v.preview
		end
	end
	return { root = root, clicks = clicks, update = update }
end

return VoteConcepts
