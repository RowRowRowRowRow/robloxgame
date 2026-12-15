--!strict
-- The field guide. Device labels follow the same PreferredInput changes as the HUD.
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config)
local K = require(script.Parent.CoreKit)
local Controls = require(script.Parent.Controls)
local Progress = require(script.Parent.ProgressUi)

local Codex = {}
local PAGES = { "GOAL", "CONTROLS", "MODES", "ABILITIES" }

local function line(parent: Frame, y: number, h: number, icon: string?, title: string, detail: string, color: Color3?)
	local f = K.box(parent, "Entry", K.NAVY)
	K.at(f, 0, y, 472, h)
	K.corner(f, 7)
	if icon then
		K.icon(f, icon, h - 4, UDim2.fromOffset(5, 2))
	end
	local x = if icon then h + 8 else 5
	local name = K.text(f, "Action", K.HEAVY, 13, color or K.WHITE)
	K.at(name, x, 0, 108, h)
	name.Text = title
	local info = K.text(f, "Description", K.BOLD, 13, K.WHITE)
	K.at(info, x + 116, 0, 345 - x, h)
	info.TextXAlignment = Enum.TextXAlignment.Left
	info.TextWrapped = true
	info.Text = detail
end

local function goal(parent: Frame)
	local m, bomb = Config.Match, Config.Bomb
	line(parent, 0, 39, "core", "PICK UP", "Touch the bomb at midfield. Knock out the carrier to make them drop it.", K.GOLD)
	line(parent, 42, 39, "goal", "SCORE", "Stand on an enemy ring with the bomb. Jumping over it won't score.")
	line(parent, 84, 39, "kaboom", "FUSE", ("%g s while carried. %s At zero, the carrier is out."):format(
		bomb.FuseDuration, if bomb.FuseResetsOnPickup then "Resets on pickup." else "Stealing keeps the time left."))
	line(parent, 126, 39, "win", "WIN", ("Reach %d goals or lead after %d:%02d. Tied? The next goal wins."):format(
		m.GoalsToWin, m.MatchDuration // 60, m.MatchDuration % 60), K.GREEN)
end

local function controls(parent: Frame)
	local key = Controls.label
	local swing, jump = key("Swing"), key("Jump")
	local bash = if Controls.touch() then "BASH" else swing
	local slot = if Controls.touch() then Progress.abilityName() else key("Dash")
	line(parent, 0, 31, nil, if bash == swing then swing else swing .. " / " .. bash, "One hammer hit lands a K.O. With the bomb, Bash shoves a rival instead.", K.GOLD)
	line(parent, 34, 31, nil, key("Parry"), "Parry just before impact to stun the attacker. A miss slows you.")
	line(parent, 68, 31, nil, slot, "Use your Locker ability. Carrying locks the ability and parry.")
	line(parent, 102, 31, nil, key("Skid") .. " + " .. jump, (if Controls.touch() then "Tap to toggle a slide." else "Hold to slide.") .. " Jump while sliding to keep speed.")
	line(parent, 136, 31, nil, jump .. " x2", "Jump again by a wall to kick off. Swing after a wall kick or slide-jump to slam.")
end

local function modes(parent: Frame)
	local order = table.clone(Config.ModeOrder)
	local other = {}
	for id in Config.Modes do
		if not table.find(order, id) then
			table.insert(other, id)
		end
	end
	table.sort(other)
	for _, id in other do
		table.insert(order, id)
	end
	for i, id in order do
		local mode = Config.Modes[id]
		local live = table.find(Config.ModeOrder, id) ~= nil
		local status = if live then "On the ballot" else "Out of rotation"
		local rule = if mode.teams then ("%d per team. Score on any other team's ring."):format(mode.teamSize)
			else ("Up to %d solo players. Either ring scores."):format(mode.maxPlayers)
		line(parent, (i - 1) * 56, 51, id, mode.label, status .. "\n" .. rule, if live then K.GREEN else K.DIM)
	end
end

local function abilities(parent: Frame)
	for i, id in Config.Progress.AbilityOrder do
		local item = Config.Progress.Items[id]
		local cd = if id == "dash" then Config.Combat.DashCooldown else Config.Abilities[id].Cooldown
		line(parent, (i - 1) * 36, 33, id, item.name, ("%g s  /  %s"):format(cd, item.blurb),
			if id == Progress.active() then K.GREEN else K.WHITE)
	end
	local note = K.text(parent, "Refresh", K.BOLD, 12, K.GOLD)
	K.at(note, 0, 144, 472, 22)
	local c = Config.Combat
	note.Text = if c.DashResetOnKO and c.DashResetOnGoal then "Your K.O. or any goal refreshes the slot. Equip in the Locker."
		else "Choose your ability in the Locker before the match."
end

function Codex.mount(b: Frame)
	local content = K.box(b, "Page")
	K.at(content, 16, 116, 472, 168)
	local pages = { goal, controls, modes, abilities }
	local tabs: { TextButton } = {}
	local current = 1
	local device = K.text(b, "Movement", K.BOLD, 12, K.WHITE)
	K.at(device, 174, 12, 247, 42)
	device.TextXAlignment = Enum.TextXAlignment.Right
	local function draw(index: number)
		current = index
		device.Visible = index == 2
		device.Text = if Controls.touch() then "Move with the stick. Face your target.\nTap the top bar to open a menu."
			elseif Controls.gamepad() then "Left stick to move. Right stick to aim.\n" .. Controls.label("Menu") .. " opens the menu."
			else "WASD to move. Mouse to aim.\n" .. Controls.label("Menu") .. " frees the cursor."
		for i, tab in tabs do
			tab.BackgroundColor3 = if i == index then K.WHITE else K.NAVY
			tab.TextColor3 = if i == index then K.NAVY else K.WHITE
		end
		content:ClearAllChildren()
		pages[index](content)
	end
	for i, title in PAGES do
		local tab = K.hit(b, title)
		K.at(tab, 16 + (i - 1) * 120, 64, 112, 48)
		tab.BackgroundTransparency = 0
		tab.Text, tab.FontFace, tab.TextSize = title, K.HEAVY, 14
		K.corner(tab, 9)
		tab.Activated:Connect(function()
			draw(i)
		end)
		tabs[i] = tab
	end
	draw(1)
	local function update()
		if b.Parent then
			draw(current)
		end
	end
	local deviceChanged = Controls.onChanged(update)
	local profile = Progress.changed.Event:Connect(update)
	b.Destroying:Once(function()
		deviceChanged:Disconnect()
		profile:Disconnect()
	end)
end

return Codex
