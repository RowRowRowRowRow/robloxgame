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
local HammerPreview = require(script.Parent.HammerPreview)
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

-- The flat finish stays visible until this card's art is ready.
local function swatch(tile: Frame, id: string): Frame
	local paint = Config.HammerSkins.Styles[id]
	local mark = K.box(tile, "Finish")
	mark.AnchorPoint = Vector2.new(0.5, 0.5)
	mark.Rotation = -38
	local function part(x: number, y: number, w: number, h: number, color: Color3, radius: number): Frame
		local piece = K.box(mark, "Inlay", color)
		K.at(piece, x, y, w, h)
		K.corner(piece, radius)
		return piece
	end
	K.stroke(part(30, 17, 8, 49, K.STEEL, 3), K.NAVY, 2)
	for _, y in { 36, 44, 52 } do
		part(29, y, 10, 4, K.NAVY, 1)
	end
	part(28, 60, 12, 5, paint.Tail, 2)
	K.stroke(part(9, 7, 50, 23, paint.Head, 5), K.NAVY, 2)
	part(10, 9, 47, 5, paint.Head:Lerp(K.WHITE, 0.35), 2)
	for _, x in { 12, 50 } do
		K.stroke(part(x - 3, 4, 12, 29, K.STEEL, 4), K.NAVY, 2)
		part(x, 6, 6, 25, paint.Seam, 2)
	end
	K.stroke(part(26, 10, 16, 16, K.NAVY, 8), paint.Tail, 1)
	part(29, 13, 10, 10, paint.Seam, 5)
	return mark
end

local function card(list: ScrollingFrame, id: string, rank: number)
	local item, tier = C.Items[id], tiers[rank]
	local tile = K.box(list, id, fill.Normal)
	K.corner(tile, 8)
	local border = K.stroke(tile, tier.color, 1)
	RarityFx.apply(tile, border, item.rarity, 8)
	local marks = K.box(tile, "Rank")
	marks.AnchorPoint = Vector2.new(0.5, 0)
	marks.Position = UDim2.new(0.5, 0, 0, 5)
	marks.Size = UDim2.fromOffset(rank * 10 - 4, 5)
	for i = 1, rank do
		local mark = K.box(marks, "Mark", tier.color)
		K.at(mark, (i - 1) * 10, 0, 6, 5)
		mark.Rotation = 14
	end
	local rarity = caption(tile, "Rarity", K.HEAVY, 13, tier.color, fill.Outline)
	rarity.Position, rarity.Size = UDim2.fromOffset(5, 12), UDim2.new(1, -10, 0, 14)
	rarity.Text = string.upper(tier.title)
	local name = caption(tile, "Name", K.ROUND, 19, K.WHITE, fill.Outline)
	local icon = swatch(tile, id)
	local iconScale = Instance.new("UIScale")
	iconScale.Parent = icon
	name.Text = item.name
	local status = caption(tile, "Status", K.BOLD, 12, K.WHITE, fill.Outline)
	status.Position, status.Size = UDim2.new(0, 4, 1, -18), UDim2.new(1, -8, 0, 14)
	-- Equipped: a white ring just outside the rarity border and a white pill at the foot, so it
	-- never fights the rarity colour.
	local ring = K.box(tile, "EquippedRing")
	ring.Position, ring.Size = UDim2.fromOffset(-E.RingGap, -E.RingGap), UDim2.new(1, E.RingGap * 2, 1, E.RingGap * 2)
	K.corner(ring, 8 + E.RingGap)
	K.stroke(ring, E.Ring, E.RingThickness)
	ring.Visible = false
	local pill = K.box(tile, "EquippedPill", E.Pill)
	pill.AnchorPoint = Vector2.new(0.5, 1)
	pill.Position, pill.Size = UDim2.new(0.5, 0, 1, -3), UDim2.fromOffset(86, 17)
	pill.ZIndex = 6
	K.corner(pill)
	K.stroke(pill, K.NAVY, 1.5)
	local tick = K.box(pill, "Check")
	tick.Position, tick.Size = UDim2.fromOffset(8, 3), UDim2.fromOffset(11, 11)
	for _, leg in { { 1, 5, 2.5, 5, -45 }, { 4.5, 1, 2.5, 10, 40 } } do
		local stroke = K.box(tick, "Leg", K.NAVY)
		K.at(stroke, leg[1], leg[2], leg[3], leg[4])
		stroke.Rotation, stroke.ZIndex = leg[5], 7
	end
	local word = caption(pill, "Word", K.HEAVY, 11, K.NAVY)
	word.Position, word.Size = UDim2.fromOffset(20, 2), UDim2.new(1, -24, 1, -4)
	word.Text, word.ZIndex = E.Text, 7
	pill.Visible = false
	local hit = K.hit(tile, id)
	return {
		tile = tile, border = border, hit = hit, status = status, ring = ring, pill = pill,
		tier = tier, icon = icon, iconScale = iconScale, name = name,
		view = nil :: ViewportFrame?, watch = nil :: RBXScriptConnection?,
	}
end

local function release(entry: { view: ViewportFrame?, watch: RBXScriptConnection? })
	if entry.watch then
		entry.watch:Disconnect()
		entry.watch = nil
	end
	if entry.view then
		entry.view:Destroy()
		entry.view = nil
	end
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
	local mount = K.box(stage, "Turntable")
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
	local spin: (number) -> ()
	local layout: typeof(Rules.layout(0, 0, 0))
	local first, last, retry = 1, 0, 0

	-- The existing panel clock budgets one clone per frame. Once the nearby
	-- cards are ready, only scrolling, resizing or late geometry wakes this up.
	local function thumbnails(now: number)
		if layout.thumbnailH == 0 or panel.AbsoluteSize.X <= 0 then
			return
		end
		local offset = list.CanvasPosition.Y * panel.Size.X.Offset / panel.AbsoluteSize.X
		local a, b = Rules.thumbnailRange(layout, offset, #ids)
		if a ~= first or b ~= last then
			for i = first, last do
				if i < a or i > b then
					release(cards[i])
					cards[i].icon.Visible = true
				end
			end
			first, last, retry = a, b, 0
		end
		if now < retry then
			return
		end
		retry = math.huge
		for i = first, last do
			local entry = cards[i]
			if entry.view then
				continue
			end
			local source = HammerPreview.cardTemplate(ids[i])
			if not source then
				retry = now + Config.HammerSkins.RefreshSeconds
				continue
			end
			local view = HammerPreview.thumbnail(ids[i], source, layout.cellW - 16, layout.thumbnailH)
			entry.view = view
			view.Parent = entry.tile
			entry.icon.Visible = false
			entry.watch = source.DescendantAdded:Connect(function(part)
				if part:IsA("BasePart") then
					release(entry)
					entry.icon.Visible = true
					retry = 0
				end
			end)
			retry = 0
			break
		end
	end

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
		local reframe = not layout or d.cellW ~= layout.cellW or d.thumbnailH ~= layout.thumbnailH
		if reframe then
			first, last, retry = 1, 0, 0
		end
		layout = d
		K.at(list, 14, 66 + d.listY, d.listW, d.listH)
		list.CanvasSize = UDim2.fromOffset(0, d.canvasH)
		for i, entry in cards do
			local col, row = (i - 1) % d.columns, (i - 1) // d.columns
			K.at(entry.tile, 5 + col * d.cellW, 5 + row * d.pitch, d.cellW - 10, d.pitch - 10)
			if reframe then
				release(entry)
			end
			local tall = d.thumbnailH > 0
			entry.icon.Visible = tall and not entry.view
			entry.iconScale.Scale = math.clamp((d.pitch - 84) / 86, 0.5, 1)
			K.at(entry.icon, (d.cellW - 10) / 2, (d.pitch - 24) / 2, 68, 68)
			local top = if tall then d.pitch - 51 else 26
			K.at(entry.name, 4, top, d.cellW - 18, d.pitch - top - 29)
		end
		K.at(stage, 14 + d.previewX, 66, d.previewW, d.previewH)
		K.at(mount, 0, d.modelY, d.modelW, d.modelH)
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
			local skin = C.Items[ids[i]]
			local status = Rules.action(skin, ids[i], state)
			entry.status.Text = if status == "case" then "FROM CASES"
				elseif status == "loading" then "..."
				elseif status == "source" then skin.source or "LOCKED"
				elseif status == "equip" then "OWNED" else "EQUIPPED"
			entry.status.TextColor3 = if status == "case" then K.GOLD else K.WHITE
			local equipped = status == "equipped"
			entry.status.Visible = not equipped
			entry.ring.Visible, entry.pill.Visible = equipped, equipped
		end
		navigation()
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
			-- Legendary and Exclusive keep a solid border so their travelling light reads.
			local loud = RarityFx.animated(entry.tier.title)
			entry.border.Thickness = if active then 3 elseif loud then 2 else 1
			entry.border.Transparency = if active or loud then 0 else 0.5
			entry.tile.BackgroundColor3 = if active then fill.Selected else fill.Normal
		end
		title.Text, title.TextColor3 = string.upper(tier.title), tier.color
		name.Text, blurb.Text = item.name, item.blurb
		scale.Scale = if ShieldFx.reducedMotion() then 1 else S.PopFrom
		shade.Color = ColorSequence.new(K.GUN:Lerp(tier.color, 0.32), K.NAVY)
		mount:ClearAllChildren()
		spin = HammerPreview.turntable(mount, id, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), false)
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
	local drawing = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local still = ShieldFx.reducedMotion()
		scale.Scale = if still then 1 else Rules.pop(S, now - started)
		spin(if still then 0 else now - started)
		thumbnails(now)
	end)
	body.Destroying:Once(function()
		drawing:Disconnect()
		for _, entry in cards do
			release(entry)
		end
		changed:Disconnect()
		sizeChanged:Disconnect()
	end)
end

return Locker
