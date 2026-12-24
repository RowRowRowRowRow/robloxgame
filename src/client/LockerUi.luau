--!strict
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Rules = require(Shared.Rules.LockerRules)
local Progress = require(script.Parent.ProgressUi)
local K = require(script.Parent.CoreKit)
local Controls = require(script.Parent.Controls)
local ShieldFx = require(script.Parent.ShieldFx)
local Icons = require(script.Parent.Icons)
local RarityFx = require(script.Parent.RarityFx)
local C, S = Config.Progress, Config.HammerSkins.Showcase
local tiers = Config.HammerSkins.Rarities
local E = Config.HammerSkins.Equipped
local fill = Config.HammerSkins.TileFill
local Locker = {}

local function caption(parent: Instance, name: string, font: Font, maxSize: number, color: Color3, outline: number?): TextLabel
	local label = K.text(parent, name, font, maxSize, color, outline)
	label.TextScaled = true
	label.TextWrapped = false
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = maxSize
	limit.Parent = label
	return label
end

-- A flat picture of a hammer (art/scripts/skin_icons.py): no live 3D on this page.
local function picture(parent: Instance, id: string): ImageLabel
	local image = Icons.image(parent, id, 0)
	image.Image = Icons.skins[id] or ""
	image.ZIndex = 3
	return image
end

local function card(list: ScrollingFrame, id: string, rank: number)
	local item, tier = C.Items[id], tiers[rank]
	local tile = K.box(list, id)
	local shadow = K.box(tile, "Shadow", K.NAVY)
	shadow.Position, shadow.Size = UDim2.fromOffset(-4, 4), UDim2.fromScale(1, 1)
	K.corner(shadow, 6)
	local face = K.box(tile, "Face", fill.Flat[item.rarity])
	face.Size = UDim2.fromScale(1, 1)
	K.corner(face, 6)
	local border = K.stroke(face, K.NAVY, 2)
	RarityFx.flat(face, border, item.rarity, 6)
	local icon = picture(tile, id)
	local name = caption(tile, "Name", K.ROUND, 21, tier.color, 2.5)
	name.Text, name.ZIndex = item.name, 4
	local lock = K.icon(tile, "lock", 20, UDim2.new(1, -4, 0, 4), Vector2.new(1, 0))
	lock.Name, lock.ZIndex = "Lock", 5
	-- Equipped: a white ring just outside the tile and a white pill at the top, so it never fights
	-- the rarity colour or covers the name.
	local ring = K.box(tile, "EquippedRing")
	ring.Position, ring.Size = UDim2.fromOffset(-E.RingGap, -E.RingGap), UDim2.new(1, E.RingGap * 2, 1, E.RingGap * 2)
	K.corner(ring, 6 + E.RingGap)
	K.stroke(ring, E.Ring, E.RingThickness)
	ring.Visible = false
	local pill = K.box(tile, "EquippedPill", E.Pill)
	pill.AnchorPoint = Vector2.new(0.5, 0)
	pill.ZIndex = 6
	K.corner(pill)
	K.stroke(pill, K.NAVY, 1.5)
	local tick = K.box(pill, "Check")
	tick.Size = UDim2.fromOffset(11, 11)
	for _, leg in { { 1, 5, 2.5, 5, -45 }, { 4.5, 1, 2.5, 10, 40 } } do
		local stroke = K.box(tick, "Leg", K.NAVY)
		K.at(stroke, leg[1], leg[2], leg[3], leg[4])
		stroke.Rotation, stroke.ZIndex = leg[5], 7
	end
	local word = caption(pill, "Word", K.HEAVY, 11, K.NAVY)
	word.Position, word.Size = UDim2.fromOffset(20, 2), UDim2.new(1, -24, 1, -4)
	word.Text, word.ZIndex = E.Text, 7
	pill.Visible = false
	return {
		tile = tile, face = face, border = border, hit = K.hit(tile, id), ring = ring, pill = pill, tick = tick, word = word,
		tier = tier, icon = icon, lock = lock, name = name,
	}
end

function Locker.mount(body: Frame, panel: Frame, close: TextButton, list: ScrollingFrame, remote: RemoteEvent, cases: () -> ())
	local ids = C.SkinOrder
	local cards = {}
	for i, id in ids do
		cards[i] = card(list, id, Rules.rank(tiers, C.Items[id].rarity))
	end
	local stage = K.box(body, "Showcase", Config.Palette.PlateLight)
	K.corner(stage, 12)
	K.stroke(stage, K.NAVY, K.INK)
	local shade = Instance.new("UIGradient")
	shade.Rotation = 68
	shade.Parent = stage
	local disc = K.box(stage, "Disc", K.WHITE)
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	K.corner(disc)
	local hero = picture(stage, ids[1])
	hero.Name, hero.AnchorPoint = "Picture", Vector2.new(0.5, 0.5)
	local heroScale = Instance.new("UIScale")
	heroScale.Parent = hero
	local title = K.text(stage, "Rarity", K.HEAVY, 24, K.WHITE, 2)
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.TextScaled = true
	title.TextWrapped = false
	local scale = Instance.new("UIScale")
	scale.Parent = title
	local name = caption(stage, "Name", K.ROUND, 24, K.WHITE)
	local blurb = caption(stage, "Blurb", K.BOLD, 13, K.WHITE)
	blurb.TextWrapped = true
	local action = K.plate(stage, "Action", 0, 0, 120, 44)
	local label = caption(action.face, "Label", K.HEAVY, 17, K.NAVY)
	label.Size, label.Position = UDim2.new(1, -22, 1, -6), UDim2.fromOffset(11, 3)
	local button = K.hit(action.face, "Confirm")
	local selected = 0
	local waiting = true
	local started = 0
	local layout: typeof(Rules.layout(0, 0, 0))

	local function reveal(index: number)
		local k = panel.AbsoluteSize.X / panel.Size.X.Offset
		if k > 0 then
			list.CanvasPosition = Vector2.new(0, Rules.reveal(layout, index, list.CanvasPosition.Y / k) * k)
		end
	end

	local function navigation()
		local columns = layout.columns
		local target = cards[selected].hit
		local edge = if button.Selectable then button else close
		close.NextSelectionDown = target
		button.NextSelectionLeft, button.NextSelectionUp = target, target
		button.NextSelectionRight, button.NextSelectionDown = close, close
		for i, entry in cards do
			local hit = entry.hit
			hit.NextSelectionUp = if i > columns then cards[i - columns].hit else close
			hit.NextSelectionDown = if i + columns <= #ids then cards[i + columns].hit else edge
			hit.NextSelectionLeft = if (i - 1) % columns == 0 then close else cards[i - 1].hit
			hit.NextSelectionRight = if i % columns == 0 or i == #ids then edge else cards[i + 1].hit
		end
	end

	local function resize()
		local d = Rules.layout(panel.Size.X.Offset, panel.Size.Y.Offset, #ids)
		layout = d
		K.at(list, 14, 66 + d.listY, d.listW, d.listH)
		list.CanvasSize = UDim2.fromOffset(0, d.canvasH)
		for i, entry in cards do
			local col, row = (i - 1) % d.columns, (i - 1) // d.columns
			local w, h = d.cellW - 12, d.pitch - 12
			K.at(entry.tile, 7 + col * d.cellW, 5 + row * d.pitch, w, h)
			K.at(entry.icon, 3, 2, w - 6, h - 12) -- the name overlaps the picture's foot
			K.at(entry.name, 4, h - 20, w - 8, 23)
			-- Short tiles keep only the pill's tick, in the lock's corner, so the hammer stays clear.
			local full = h >= 100
			entry.word.Visible = full
			entry.tick.Position = UDim2.fromOffset(if full then 8 else 3, 3)
			entry.pill.Size = UDim2.fromOffset(if full then 86 else 17, 17)
			entry.pill.Position = if full then UDim2.new(0.5, 0, 0, 4) else UDim2.new(1, -13, 0, 4)
		end
		K.at(stage, 14 + d.previewX, 66, d.previewW, d.previewH)
		local size = math.min(d.modelW, d.modelH)
		for part, share in { [disc] = 0.86, [hero] = 1 } do
			K.at(part, d.modelW / 2, d.modelY + d.modelH / 2, size * share, size * share)
		end
		local w, h = d.infoW, d.previewH
		local x = d.previewW - w
		K.at(title, x + w / 2, 19, w - 20, 24)
		K.at(name, x + 6, 32, w - 12, 22)
		K.at(blurb, x + 7, h - 92, w - 14, 32)
		blurb.Visible = d.blurb
		K.at(action.root, x + 7, h - 56 - K.PAD, w - 14, 44 + K.PAD + K.LIP)
		action.face.Size = UDim2.fromOffset(w - 14, 44)
		if selected > 0 then
			navigation()
			reveal(selected)
		end
	end

	local function refresh()
		local state = Progress.state
		local id = ids[selected]
		local item = C.Items[id]
		local mode = Rules.action(item, id, state)
		local enabled = mode == "equip" or mode == "case"
		if not enabled and GuiService.SelectedObject == button then
			GuiService.SelectedObject = cards[selected].hit
		end
		button.Selectable, button.Interactable = enabled, enabled
		local color = if mode == "case" then K.GOLD elseif mode == "equip" then K.GREEN else K.STEEL
		K.paint(action, color)
		label.TextColor3 = if color == K.STEEL then K.WHITE else K.NAVY
		if mode == "case" then
			label.Text = "OPEN CASES"
		elseif mode == "source" then
			label.Text = item.source or "LOCKED"
		else
			label.Text = string.upper(mode)
		end
		for i, entry in cards do
			local status = Rules.action(C.Items[ids[i]], ids[i], state)
			local equipped = status == "equipped"
			entry.lock.Visible = status == "case" or status == "source"
			entry.ring.Visible, entry.pill.Visible = equipped, equipped
		end
		navigation()
	end

	local function pop()
		local k = if ShieldFx.reducedMotion() then 1 else Rules.pop(S, os.clock() - started)
		scale.Scale, heroScale.Scale = k, k
	end

	local function choose(index: number)
		if index == selected then
			refresh()
			return
		end
		selected = index
		started = os.clock()
		local id = ids[index]
		local item, tier = C.Items[id], cards[index].tier
		for i, entry in cards do
			local active = i == index
			entry.hit.Name = if active then "SelectedSkin" else ids[i]
			-- Legendary and Exclusive borders carry their travelling light, whatever the colour set here.
			entry.border.Thickness = if active then 3 else 2
			entry.border.Color = if active or RarityFx.animated(entry.tier.title) then K.WHITE else K.NAVY
			local paint = fill.Flat[entry.tier.title]
			entry.face.BackgroundColor3 = if active then paint:Lerp(K.WHITE, 0.2) else paint
		end
		title.Text, title.TextColor3 = string.upper(tier.title), tier.color
		name.Text, blurb.Text = item.name, item.blurb
		shade.Color = ColorSequence.new(K.GUN:Lerp(tier.color, 0.32), K.NAVY)
		disc.BackgroundColor3 = fill.Flat[tier.title]
		hero.Image = Icons.skins[id] or ""
		pop()
		refresh()
		reveal(index)
	end

	for i, entry in cards do
		local function selectCard()
			waiting = false
			choose(i)
		end
		entry.hit.Activated:Connect(function()
			selectCard()
			-- A from any column moves to the action. Only a second press confirms.
			if Controls.gamepad() and button.Selectable then
				GuiService.SelectedObject = button
			end
		end)
		entry.hit.SelectionGained:Connect(function()
			if Controls.gamepad() and selected ~= i then
				selectCard()
			end
		end)
	end
	button.Activated:Connect(function()
		local id = ids[selected]
		local mode = Rules.action(C.Items[id], id, Progress.state)
		if mode == "equip" then
			remote:FireServer("equip", id)
		elseif mode == "case" then
			cases()
		end
	end)
	local function update()
		local state = Progress.state
		if waiting and state and state.loaded then
			waiting = false
			local focused = selected > 0 and GuiService.SelectedObject == cards[selected].hit
			choose(table.find(ids, state.equipped.skin) or 1)
			if focused then
				GuiService.SelectedObject = cards[selected].hit
			end
		elseif selected == 0 then
			choose(table.find(ids, C.DefaultSkin) or 1)
		else
			refresh()
		end
	end
	resize()
	update()
	local sizeChanged = panel:GetPropertyChangedSignal("Size"):Connect(resize)
	local changed = Progress.changed.Event:Connect(update)
	local drawing = RunService.RenderStepped:Connect(pop)
	body.Destroying:Once(function()
		drawing:Disconnect()
		changed:Disconnect()
		sizeChanged:Disconnect()
	end)
end

return Locker
