--!strict
-- MenuUi supplies the shared window and dismissal. Only confirmed Progress_State
-- snapshots change balances or receipts. Server time interpolates the labels.
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local C = Config.Progress
local Rules = require(Shared.Rules.ProgressRules)
local LockerRules = require(Shared.Rules.LockerRules)
local Net = require(Shared.Net)
local K = require(script.Parent.CoreKit)
local Controls = require(script.Parent.Controls)
local HammerPreview = require(script.Parent.HammerPreview)
local ShieldFx = require(script.Parent.ShieldFx)
local Progress = require(script.Parent.ProgressUi)
local Fx = require(script.Parent.Fx)
local Claim = Net.event("Progress_Claim")

local RewardUi = {}
local STATUS = {
	retry = "Try again in a moment.",
	invalid = "Not a code. Check the spelling.",
	expired = "This code has expired.",
	used = "Already used.",
}
local function label(parent: Instance, value: string, x: number, y: number, width: number, height: number, size: number, color: Color3): TextLabel
	local l = K.text(parent, "Label", K.BOLD, size, color)
	K.at(l, x, y, width, height)
	l.Text = value
	return l
end

local function action(parent: Instance, x: number, y: number, w: number, title: string, fn: () -> ())
	local plate = K.plate(parent, title, x, y, w, 52, K.GOLD)
	local caption = K.text(plate.face, "Caption", K.HEAVY, 16, K.NAVY)
	caption.Text = title
	local hit = K.hit(plate.face, title)
	hit.Activated:Connect(fn)
	local wasOn: boolean? = nil
	return function(on: boolean, value: string)
		if on ~= wasOn then
			wasOn = on
			K.paint(plate, if on then K.GOLD else K.STEEL)
			caption.TextColor3 = if on then K.NAVY else K.WHITE
			hit.Interactable = on
			hit.Selectable = on
		end
		caption.Text = value
	end
end

local function clock(seconds: number): string
	local n = math.max(0, math.ceil(seconds))
	return ("%02d:%02d"):format(n // 60, n % 60)
end

-- A day that gives an item is a prize card: wider, lit in its own colour, with a glint sweeping over it
-- and twinkles. A hammer carries its locker tag. Returns what to do each frame (t: seconds).
local function prizeCard(cell: Frame, stroke: UIStroke, color: Color3, tier: { title: string, color: Color3 }?): (number, boolean) -> ()
	cell.BackgroundColor3 = Color3.new(1, 1, 1) -- the gradient colours it
	local back = Instance.new("UIGradient")
	back.Color = ColorSequence.new(color:Lerp(K.NAVY, 0.3), K.NAVY)
	back.Rotation = 90
	back.Parent = cell
	local glint = K.box(cell, "Glint", Color3.new(1, 1, 1))
	glint.Size = UDim2.fromScale(1, 1)
	glint.ZIndex = 5
	K.corner(glint, 10)
	local sweep = Instance.new("UIGradient")
	sweep.Rotation = 25
	local key = NumberSequenceKeypoint.new
	sweep.Transparency = NumberSequence.new({ key(0, 1), key(0.4, 1), key(0.5, 0.35), key(0.6, 1), key(1, 1) })
	sweep.Parent = glint
	local stars = {}
	for n, at in { { 0.12, 0.2 }, { 0.88, 0.3 }, { 0.16, 0.52 }, { 0.84, 0.56 } } do
		local star = K.box(cell, "Twinkle", Color3.new(1, 1, 1))
		star.AnchorPoint = Vector2.new(0.5, 0.5)
		star.Position = UDim2.fromScale(at[1], at[2])
		star.Rotation = 45
		star.ZIndex = 6
		stars[n] = star
	end
	if tier then
		local tag = K.box(cell, tier.title, tier.color)
		tag.AnchorPoint = Vector2.new(0.5, 0.5)
		K.at(tag, cell.Size.X.Offset / 2, 0, 94, 20)
		tag.Rotation = -4
		tag.ZIndex = 8
		K.corner(tag, 6)
		K.stroke(tag, K.NAVY, 3)
		local word = K.text(tag, "Word", K.HEAVY, 13, K.NAVY)
		word.Text = string.upper(tier.title) .. "!"
		word.ZIndex = 9
	end
	stroke.Color = color
	return function(t: number, live: boolean)
		glint.Visible = live
		sweep.Offset = Vector2.new(math.min(t % 2.6 / 0.9, 1) * 2.4 - 1.2, 0) -- one pass, then a rest
		stroke.Thickness = if live then 3.5 + math.sin(t * 3) else 3
		for n, star in stars do
			local k = if live then math.max(0, math.sin(t * 2.2 + n * 1.7)) ^ 3 else 0
			star.Size = UDim2.fromOffset(7 * k, 7 * k)
			star.Visible = k > 0.05
		end
	end
end

-- The calendar panel's width: every day's card (prize days are wider) with 16 px margins.
local CARD_W, PRIZE_W, CARD_GAP = 52, 88, 6
function RewardUi.calendarWidth(): number
	local w = 32 - CARD_GAP
	for _, pay in C.Calendar do
		w += (if pay.item or pay.case then PRIZE_W else CARD_W) + CARD_GAP
	end
	return math.max(w, 504)
end

local function calendar(b: Frame, claim: (number, number) -> ())
	local cells = {}
	local effects: { (number) -> () } = {}
	local x = 16
	for i, pay in C.Calendar do
		local item = if pay.item then C.Items[pay.item] else nil
		-- A Premium Case day shows as a prize card like an item day.
		local case = if pay.case then C.Cases[pay.case] else nil
		local prize = item ~= nil or case ~= nil
		local w = if prize then PRIZE_W else CARD_W
		local cell = K.box(b, "Day" .. i, K.NAVY)
		K.at(cell, x, if prize then 70 else 86, w, if prize then 136 else 120)
		x += w + CARD_GAP
		K.corner(cell, 10)
		local stroke = K.stroke(cell, K.GOLD, 3)
		local top = if prize then 10 else 5
		local name = label(cell, "DAY " .. i, 0, top, w, 18, if prize then 14 else 12, K.WHITE)
		name.FontFace = K.HEAVY
		name.ZIndex = 3
		local amount = label(cell, "+" .. pay.coins, 0, 54, w, 23, 22, K.GOLD)
		amount.FontFace = K.ROUND
		local xp = label(cell, "+" .. pay.xp .. " XP", 0, if prize then 108 else 78, w, 14, 11, K.GREEN)
		local state = label(cell, "", 0, if prize then 121 else 99, w, 13, 10, K.WHITE)
		local extra: TextLabel? = nil
		local live = false
		if item then
			local tiers = Config.HammerSkins.Rarities
			local tier = if item.kind == "skin" then tiers[LockerRules.rank(tiers, item.rarity)] else nil
			local glow = prizeCard(cell, stroke, if item.price == nil then K.GOLD else K.VIOLET, tier)
			local spin = if item.kind == "skin" then HammerPreview.turntable(cell, pay.item,
				UDim2.fromOffset(w / 2, 54), UDim2.fromOffset(84, 50), true) else nil
			if not spin then
				K.icon(cell, if item.kind == "ability" then pay.item else "skins", 50, UDim2.fromOffset(w / 2, 52), Vector2.new(0.5, 0.5))
			end
			table.insert(effects, function(t: number)
				glow(t, live)
				if spin then
					spin(t)
				end
			end)
			K.at(amount, 0, 79, w, 15)
			amount.Text, amount.TextSize, amount.TextColor3 = string.upper(item.name), if #item.name > 8 then 15 else 20, K.WHITE
			local line = label(cell, "", 0, 94, w, 14, 14, K.GOLD)
			line.FontFace = K.ROUND
			extra = line
			for _, l in { amount, line, xp, state } do
				l.ZIndex = 3
			end
		elseif case then
			local glow = prizeCard(cell, stroke, K.GOLD, nil)
			K.icon(cell, "reward", 50, UDim2.fromOffset(w / 2, 52), Vector2.new(0.5, 0.5))
			table.insert(effects, function(t: number)
				glow(t, live)
			end)
			K.at(amount, 0, 80, w, 27)
			amount.Text, amount.TextSize, amount.TextColor3 = string.upper(case.name), 17, K.GOLD
			amount.TextWrapped = true
			for _, l in { amount, xp, state } do
				l.ZIndex = 3
			end
		else
			K.icon(cell, "coin", 27, UDim2.fromOffset(w / 2, 39), Vector2.new(0.5, 0.5))
		end
		cells[i] = function(step: number, ready: boolean, owned: { [string]: boolean })
			local today = i == step
			local done = i < step or (today and not ready)
			live = not done and not ShieldFx.reducedMotion()
			if extra then
				extra.Text = if owned[pay.item] and not done then "OWNED  +" .. (pay.coins + pay.ifOwned)
					elseif pay.coins > 0 then ("+%d COINS"):format(pay.coins)
					else ""
			elseif not case then -- a prize card keeps its own look
				cell.BackgroundColor3 = if today then K.STEEL else K.NAVY
				stroke.Enabled = today
			end
			name.Text = if today then "TODAY" else "DAY " .. i
			name.TextColor3 = if today and not prize then K.GOLD else K.WHITE
			local nextUp = prize and not ready and i == step % #C.Calendar + 1
			state.Text = if done then "CLAIMED" elseif today then "DAY " .. i elseif nextUp then "TOMORROW" else "LATER"
			state.TextColor3 = if done then K.GREEN elseif today or nextUp then K.GOLD elseif prize then K.WHITE else K.DIM
		end
	end
	local t0 = os.clock()
	local drawing = RunService.RenderStepped:Connect(function()
		local t = if ShieldFx.reducedMotion() then 0.9 else os.clock() - t0
		for _, effect in effects do
			effect(t)
		end
	end)
	b.Destroying:Connect(function()
		drawing:Disconnect()
	end)
	local day, step = -1, 0
	local update = action(b, RewardUi.calendarWidth() - 189, 217, 172, "CLAIM", function()
		claim(step, day)
	end)
	local info = label(b, "", 20, 213, RewardUi.calendarWidth() - 221, 60, 15, K.WHITE)
	info.TextXAlignment = Enum.TextXAlignment.Left
	info.TextWrapped = true
	-- Always name the next prize and how many claims away it is.
	local function tease(ready: boolean, owned: { [string]: boolean }): string
		local n = #C.Calendar
		local first = if ready then 0 else 1 -- today's claim, or tomorrow's
		for away = first, first + n - 1 do
			local pay = C.Calendar[(step - 1 + away) % n + 1]
			local item = if pay.item then C.Items[pay.item] else nil
			local case = if pay.case then C.Cases[pay.case] else nil
			if item or case then
				local what = if case then ("a FREE %s"):format(string.upper(case.name))
					elseif owned[pay.item] then ("%d coins"):format(pay.coins + pay.ifOwned)
					else string.upper(item.name)
				if away == 0 then
					return ("%s is ready. Claim it now!"):format(what)
				elseif away == 1 then
					return ("Come back TOMORROW for %s!"):format(what)
				end
				return ""
			end
		end
		return ""
	end
	return function(view, message: string?, busy: boolean)
		step, day = view.step, view.day
		for _, set in cells do
			set(step, view.ready, view.owned)
		end
		info.Text = message or tease(view.ready, view.owned)
		info.TextColor3 = if message then K.WHITE else K.GOLD
		update(view.canClaim and view.ready and not busy, if busy then "SAVING" elseif view.ready then "CLAIM DAY " .. step else "CLAIMED")
	end
end

local ROW_TOP, ROW_PITCH = 66, 63
function RewardUi.playtimeHeight(): number
	return ROW_TOP + #C.Playtime * ROW_PITCH + 38
end

local function playtime(b: Frame, claim: (number, number) -> ())
	local day = -1
	local rows = {}
	for i, pay in C.Playtime do
		local row = K.box(b, "Milestone" .. i, K.NAVY)
		K.at(row, 16, ROW_TOP + (i - 1) * ROW_PITCH, 472, 59)
		K.corner(row, 10)
		local title = label(row, ("%d MIN"):format(pay.seconds / 60), 12, 3, 82, 30, 17, K.WHITE)
		title.FontFace = K.HEAVY
		K.icon(row, "coin", 24, UDim2.fromOffset(106, 7))
		label(row, "+" .. pay.coins, 133, 4, 48, 30, 23, K.GOLD).FontFace = K.ROUND
		label(row, "+" .. pay.xp .. " XP", 202, 4, 84, 30, 15, K.GREEN)
		local track = K.box(row, "Track", K.STEEL)
		K.at(track, 18, 40, 268, 8)
		K.corner(track)
		local fill = K.box(track, "Fill", K.GOLD)
		K.corner(fill)
		local update = action(row, 306, 2, 160, "CLAIM", function()
			claim(i, day)
		end)
		rows[i] = function(view, busy: boolean)
			local left = pay.seconds - view.played
			local paid = view.paid[Rules.milestoneKey(pay.seconds)]
			fill.Size = UDim2.fromScale(math.clamp(view.played / pay.seconds, 0, 1), 1)
			fill.BackgroundColor3 = if paid then K.GREEN else K.GOLD
			update(view.canClaim and not busy and not paid and left <= 0,
				if paid then "CLAIMED" elseif left > 0 then clock(left) elseif busy then "SAVING" else "CLAIM")
		end
	end
	local info = label(b, "", 16, ROW_TOP + #C.Playtime * ROW_PITCH + 3, 472, 24, 14, K.WHITE)
	return function(view, message: string?, busy: boolean)
		day = view.day
		for _, update in rows do
			update(view, busy)
		end
		info.Text = message or ("%s %s today   /   Counts while you fight or practice"):format(if view.active then "Played" else "PAUSED at", clock(math.floor(view.played)))
	end
end

local function codes(b: Frame, submit: (string) -> ())
	local field = K.box(b, "Entry", K.NAVY)
	K.at(field, 20, 88, 292, 52)
	K.corner(field, 10)
	local outline = K.stroke(field, K.STEEL, 2)
	local input = Instance.new("TextBox")
	input.Name = "PromoCode"
	input.FontFace = K.BOLD
	input.TextSize = 17
	input.PlaceholderText = "Enter a promo code"
	input.PlaceholderColor3 = K.DIM
	input.TextColor3 = K.WHITE
	input.ClearTextOnFocus = false
	input.MultiLine = false
	input.Text = ""
	input.BackgroundTransparency = 1
	input.ClipsDescendants = true
	input.Selectable = false
	K.at(input, 10, 0, 272, 52)
	input.Parent = field
	-- A selectable entry target also invokes the console's native keyboard.
	local edit = K.hit(field, "EnterCode")
	edit.Activated:Connect(function()
		input:CaptureFocus()
	end)
	input.Focused:Connect(function()
		edit.Visible = false
		outline.Color = K.GOLD
	end)
	input.FocusLost:Connect(function(enter)
		edit.Visible = true
		outline.Color = K.STEEL
		if enter and b.Parent then
			submit(input.Text)
		end
	end)
	local update = action(b, 326, 88, 158, "REDEEM", function()
		submit(input.Text)
	end)
	local info = label(b, "", 20, 150, 464, 46, 16, K.WHITE)
	info.TextWrapped = true
	label(b, ("Once per player   /   Up to %d characters   /   Any case"):format(C.CodeMaxBytes), 12, 202, 480, 25, 13, K.DIM)
	return function(_view, message: string?, busy: boolean)
		info.Text = message or "Enter a code to collect coins and XP."
		update(not busy, if busy then "CHECKING" else "REDEEM")
	end
end

-- `offer(ready)` is called with each up-to-date snapshot: is today's calendar day unclaimed and claimable?
function RewardUi.start(badge: (boolean, number, { any }, { number }) -> (), offer: (boolean) -> ())
	local render: ((any, string?, boolean) -> ())? = nil
	local kind: string? = nil
	local body: Frame? = nil
	local pending: string? = nil
	local sentAt, lastSync, tickAt = -math.huge, -math.huge, -1
	local shownDay = -1
	local message: string? = nil
	local function refresh()
		local s = Progress.state
		local now = workspace:GetServerTimeNow()
		local day = Rules.day(now)
		if day ~= shownDay then
			shownDay = day
			if kind ~= "code" then
				message = nil
			end
		end
		if s and s.loaded and s.day < day and os.clock() - lastSync >= C.ClaimTimeout then
			lastSync = os.clock()
			Net.event("Progress_Request"):FireServer("sync")
		end
		local valid = s and s.loaded and s.day == day
		local canClaim = valid and s.saving
		local step, ready = Rules.calendar(C, if valid then s.calendarStep else 0, if valid then s.calendarDay else -1, day)
		local played = if valid then s.played + math.max(0, math.min(now, s.countUntil) - s.asOf) else 0
		local paid = if valid then s.paid else {}
		local timed = {}
		if canClaim then
			for _, row in C.Playtime do
				if played >= row.seconds and not paid[Rules.milestoneKey(row.seconds)] then
					table.insert(timed, row.seconds)
				end
			end
		end
		badge(canClaim == true and ready, if valid then day else -1, if valid then s.quests else {}, timed)
		if valid then
			-- Studio has no saving, so claims fail there, but the panel still shows for testing.
			offer(ready and (canClaim == true or RunService:IsStudio()))
		end
		if pending and os.clock() - sentAt >= C.ClaimTimeout then
			if kind == pending then
				message = STATUS.retry
			end
			pending = nil
		end
		if render and body and body.Parent then
			local note = if not valid then "Loading today's progress..." elseif not canClaim then "Saving unavailable. Try again in a moment." else nil
			render({ day = day, step = step, ready = ready, canClaim = canClaim, played = played, paid = paid,
				active = valid and now < s.countUntil, owned = if s and s.owned then s.owned else {} },
				message or note, pending ~= nil)
			if Controls.gamepad() and not GuiService.SelectedObject and not UserInputService:GetFocusedTextBox() then
				GuiService:Select(body)
			end
		end
	end
	local function submit(value: any, day: number?)
		if not kind or pending then
			return
		end
		if kind == "code" and #value > C.CodeMaxBytes then
			Fx.ui("Denied")
			message = ("Use a shorter code (up to %d characters)."):format(C.CodeMaxBytes)
		elseif kind == "code" and not value:find("%S") then
			Fx.ui("Denied")
			message = STATUS.invalid
		elseif os.clock() - sentAt < 1 / Config.RateLimit.Progress_Claim then
			message = STATUS.retry
		else
			pending, sentAt = kind, os.clock()
			message = "Checking reward..."
			Claim:FireServer(kind, value, day)
		end
		refresh()
	end
	Net.event("Progress_ClaimResult").OnClientEvent:Connect(function(key, status, coins, xp, big, item, case)
		Fx.ui(if status ~= "paid" then "Denied" elseif big then "BigClaim" else "CoinClaim")
		if pending == key then
			pending = nil
		end
		if key == kind then
			local given = if item then C.Items[item] else nil
			local gotCase = if status == "paid" and type(case) == "string" then C.Cases[case] else nil
			message = if gotCase then ("A %s is yours! Open it at the case stands.  +%d XP"):format(gotCase.name, xp)
				elseif status == "paid" and given then ("%s is yours! Equip it in %s.%s  +%d XP"):format(given.name, if given.kind == "ability" then "ABILITIES" else "LOCKER", if coins > 0 then ("  +%d coins"):format(coins) else "", xp)
				elseif status == "paid" then ("%s  +%d coins   +%d XP"):format(if key == "code" then "Redeemed!" else "Claimed!", coins, xp)
				else STATUS[status] or STATUS.retry
		end
		refresh()
	end)
	Progress.changed.Event:Connect(refresh)
	RunService.Heartbeat:Connect(function()
		local second = math.floor(workspace:GetServerTimeNow())
		if second ~= tickAt then
			tickAt = second
			refresh()
		end
	end)
	return function(key: string?, parent: Frame?)
		kind, body, render, message = key, parent, nil, nil
		if key and parent then
			if key == "code" then
				render = codes(parent, submit)
			elseif key == "calendar" then
				render = calendar(parent, submit)
			else
				render = playtime(parent, submit)
			end
			refresh()
		end
	end
end

return RewardUi
