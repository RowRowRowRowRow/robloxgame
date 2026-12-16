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
local Net = require(Shared.Net)
local K = require(script.Parent.CoreKit)
local Controls = require(script.Parent.Controls)
local Icons = require(script.Parent.Icons)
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

local function calendar(b: Frame, claim: (number, number) -> ())
	local cells = {}
	for i, pay in C.Calendar do
		local x = 16 + (i - 1) * 68
		local cell = K.box(b, "Day" .. i, K.NAVY)
		K.at(cell, x, 72, 62, 119)
		K.corner(cell, 10)
		local stroke = K.stroke(cell, K.GOLD, 3)
		local name = label(cell, "DAY " .. i, 0, 5, 62, 18, 12, K.DIM)
		name.FontFace = K.HEAVY
		local art = K.icon(cell, "coin", 29, UDim2.fromOffset(17, 25))
		local amount = label(cell, "", 0, 53, 62, 23, 21, K.GOLD)
		amount.FontFace, amount.TextWrapped = K.ROUND, true
		local item = if pay.item then C.Items[pay.item] else nil
		label(cell, "+" .. pay.xp .. " XP", 0, 76, 62, 18, 12, K.GREEN)
		local state = label(cell, "", 0, 97, 62, 16, 10, K.WHITE)
		cells[i] = function(step: number, ready: boolean, owned: { [string]: boolean })
			local today = i == step
			local done = i < step or (today and not ready)
			local give = item ~= nil and (done or not owned[pay.item])
			art.Image = Icons.ids[if not give then "coin" elseif item.kind == "ability" then pay.item else "skins"]
			amount.Text = if give then string.upper(item.name) else "+" .. (pay.coins + (if item then pay.ifOwned else 0))
			amount.TextSize = if give then 11 else 21
			cell.BackgroundColor3 = if today then K.STEEL else K.NAVY
			stroke.Enabled = today
			name.Text = if today then "TODAY" else "DAY " .. i
			name.TextColor3 = if today then K.GOLD else K.WHITE
			state.Text = if done then "CLAIMED" elseif today then "DAY " .. i else "LATER"
			state.TextColor3 = if done then K.GREEN elseif today then K.GOLD else K.DIM
		end
	end
	local day, step = -1, 0
	local update = action(b, 315, 209, 172, "CLAIM", function()
		claim(step, day)
	end)
	local info = label(b, "", 20, 205, 283, 60, 14, K.WHITE)
	info.TextXAlignment = Enum.TextXAlignment.Left
	info.TextWrapped = true
	info.TextSize = 13
	return function(view, message: string?, busy: boolean)
		step, day = view.step, view.day
		for _, set in cells do
			set(step, view.ready, view.owned)
		end
		info.Text = message or "DAY 2: Blink, yours to keep.\nDAY 7: the Core Breaker hammer + 500 coins.\nMissed a day? Keep your place."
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
		label(row, "+" .. pay.coins, 133, 4, 44, 30, 19, K.GOLD).FontFace = K.ROUND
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
	Net.event("Progress_ClaimResult").OnClientEvent:Connect(function(key, status, coins, xp, big, item)
		Fx.ui(if status ~= "paid" then "Denied" elseif big then "BigClaim" else "CoinClaim")
		if pending == key then
			pending = nil
		end
		if key == kind then
			local given = if item then C.Items[item] else nil
			message = if status == "paid" and given then ("%s is yours! Equip it in %s.%s  +%d XP"):format(given.name, if given.kind == "ability" then "ABILITIES" else "LOCKER", if coins > 0 then ("  +%d coins"):format(coins) else "", xp)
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
