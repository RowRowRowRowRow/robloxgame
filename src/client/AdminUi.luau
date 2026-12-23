--!strict
-- The admin panel (server/Admin; docs/systems/admin.md). MenuUi shows its button and opens it only once the
-- server has sent this player admin state. It is only a drawing: it can ask, and the server decides every time.
--
-- Three tabs (players, server, and for the owner the log). A player, someone here or an ID typed in, opens a
-- page with everything that can be done to them. Kick, ban and gifts have a page of their own to choose the details.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local AdminRules = require(Shared.Rules.AdminRules)
local K = require(script.Parent.CoreKit)
local State = require(script.Parent.State)

local A = Config.Admin
local me = Players.LocalPlayer
local RequestRemote = Net.event("Admin_Request")

type Button = (parent: Instance, label: string, size: UDim2, pos: UDim2, color: Color3) -> TextButton
type Row = { [string]: any } -- a player in the server's snapshot

local AdminUi = {
	WIDTH = 560,
	HEIGHT = 430,
	state = nil :: { [string]: any }?, -- the server's last snapshot; nil: not an admin
	changed = Instance.new("BindableEvent"),
}

local TOUCH = UserInputService.TouchEnabled
local BTN = if TOUCH then 42 else 36 -- a button's height (plus its lip)
local GAP = 12
local TOP = 62 + BTN + 14 -- where the page starts, under the title and tabs
local FOOT = 34 -- the result line
local ROLE_COLOR: { [string]: Color3 } = { owner = K.GOLD, admin = K.VIOLET }

-- What is open. Kept while the panel is closed, so a slip on X loses nothing.
local tab = "players"
local who: number? = nil -- the player page's user id
local page: string? = nil -- "kick", "ban", "coins" or "item", over the player page
local pick: { [string]: any } = {} -- the choices on that page
local typed: { [string]: string } = {} -- text boxes, by name
local armed: string? = nil -- the button waiting for its second press
local armedAt = 0 -- os.clock() of that first press
local sent: { [string]: string } = {} -- messages on their way, by action (also the text box's name)
local result: { ok: boolean, text: string, at: number }? = nil
local redraw: (() -> ())? = nil
local names: { [number]: string } = {} -- looked up for people who aren't here ("" while asking or unknown)

local function send(action: string, req: { [string]: any }?)
	RequestRemote:FireServer(action, req or {})
end

local function format(n: number): string
	local s = tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (s:gsub("^,", ""))
end

local function rowFor(id: number): Row?
	local s = AdminUi.state
	if s then
		for _, row in s.players do
			if row.id == id then
				return row
			end
		end
	end
	return nil
end

local function isAdmin(id: number): boolean
	local row, s = rowFor(id), AdminUi.state
	if row and row.role == "admin" then
		return true
	end
	for _, a in (if s and s.admins then s.admins else {}) :: { any } do
		if a.id == id then
			return true
		end
	end
	return false
end

-- The name to show for an account, asking Roblox for people who aren't in this server.
local function nameOf(id: number): string
	local row = rowFor(id)
	if row then
		return row.display
	elseif not names[id] then
		names[id] = ""
		task.spawn(function()
			local ok, name = pcall(function()
				return Players:GetNameFromUserIdAsync(id)
			end)
			names[id] = if ok then name else "No such player"
			if redraw and who == id then
				redraw()
			end
		end)
	end
	return if names[id] == "" then "..." else names[id]
end

local function ago(at: number): string
	local s = math.max(0, os.time() - at)
	if s < 60 then
		return "just now"
	elseif s < 3600 then
		return ("%d min ago"):format(s // 60)
	elseif s < 86400 then
		return ("%d h ago"):format(s // 3600)
	end
	return ("%d d ago"):format(s // 86400)
end

-- One level up. False: already at the top, so the caller closes the panel.
function AdminUi.back(): boolean
	armed = nil
	if page then
		page = nil
	elseif who then
		who = nil
	else
		return false
	end
	if redraw then
		redraw()
	end
	return true
end

function AdminUi.mount(body: Frame, panel: Frame, button: Button)
	local tabs = K.box(body, "Tabs")
	tabs.Position = UDim2.fromOffset(16, 62)
	local content = Instance.new("ScrollingFrame")
	content.Name = "Page"
	content.BackgroundTransparency = 1
	content.BorderSizePixel = 0
	content.ScrollBarThickness = 5
	content.ScrollBarImageColor3 = K.DIM
	content.ScrollingDirection = Enum.ScrollingDirection.Y
	content.Position = UDim2.fromOffset(0, TOP)
	content.Size = UDim2.new(1, 0, 1, -TOP - FOOT)
	content.Selectable = false
	content.Active = true
	content.Parent = body
	local foot = K.text(body, "Result", K.BOLD, 14, K.WHITE)
	foot.Position = UDim2.new(0, 18, 1, -FOOT + 2)
	foot.Size = UDim2.new(1, -36, 0, FOOT - 8)
	foot.TextXAlignment = Enum.TextXAlignment.Left
	foot.TextTruncate = Enum.TextTruncate.AtEnd

	local stale, shownPage = false, ""
	local w = 0 -- the page's inner width
	local y = 0 -- where the next row goes
	local matchLine: TextLabel? = nil
	local draw: () -> ()
	local refresh: () -> () -- draw, but not under a button being held down

	local function go(change: () -> ())
		armed = nil
		change()
		draw()
	end

	-- Pieces -------------------------------------------------------------------------------------------
	local function label(parent: Instance, value: string, font: Font, size: number, color: Color3, x: number, top: number, width: number, height: number): TextLabel
		local t = K.text(parent, "Label", font, size, color)
		K.at(t, x, top, width, height)
		t.Text = value
		t.TextXAlignment = Enum.TextXAlignment.Left
		t.TextTruncate = Enum.TextTruncate.AtEnd
		return t
	end
	local function heading(value: string)
		label(content, value, K.HEAVY, 13, K.DIM, 18, y, w, 18)
		y += 24
	end
	local function note(value: string)
		local t = label(content, value, K.BOLD, 13, K.DIM, 18, y, w - 4, 34)
		t.TextWrapped = true
		t.TextYAlignment = Enum.TextYAlignment.Top
		y += 38
	end
	local function act(parent: Instance, text: string, x: number, top: number, width: number, color: Color3, run: () -> ()): TextButton
		local b = button(parent, text, UDim2.fromOffset(width, BTN), UDim2.fromOffset(x, top), color)
		b.Name = text
		b.TextSize = 15
		b.TextScaled = true
		b.TextWrapped = false
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 7), UDim.new(0, 7)
		pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 8), UDim.new(0, 8)
		pad.Parent = b
		local lip = b:FindFirstChild("Lip") :: Frame? -- padding moves children too: put the lip back under the edge
		if lip then
			lip.Position += UDim2.fromOffset(0, 8)
			lip.Size += UDim2.fromOffset(14, 0)
		end
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 15
		limit.Parent = b
		b.Activated:Connect(run)
		return b
	end
	-- A button that asks again before it does anything.
	local function twice(parent: Instance, key: string, text: string, x: number, top: number, width: number, color: Color3, run: () -> ()): TextButton
		local b = act(parent, if armed == key then "PRESS AGAIN" else text, x, top, width, if armed == key then K.RED else color, function()
			if armed == key then
				armed = nil
				run()
			else
				local at = os.clock()
				armed, armedAt = key, at
				task.delay(4, function()
					if armed == key and armedAt == at then
						armed = nil
						refresh()
					end
				end)
			end
			draw()
		end)
		b.Name = key -- the same button before and after, for the gamepad's selection
		return b
	end
	-- Buttons side by side, wrapping: { text, color, run, chosen? }.
	local function grid(items: { any }, least: number)
		local cols = math.clamp((w + GAP) // (least + GAP), 1, math.max(1, #items))
		local each = math.floor((w - (cols - 1) * GAP) / cols)
		for i, item in items do
			local b = act(content, item[1], 16 + (i - 1) % cols * (each + GAP), y + (i - 1) // cols * (BTN + GAP), each, item[2], item[3])
			if item[4] then
				local s = b:FindFirstChildOfClass("UIStroke")
				if s then
					s.Color = K.WHITE
				end
			end
		end
		y += math.ceil(#items / cols) * (BTN + GAP) + 4
	end
	-- Choices: the picked one is lit.
	local function choose(key: string, options: { { any } }, least: number)
		local items = {}
		for _, option in options do
			local value, text = option[1], option[2]
			local on = pick[key] == value
			table.insert(items, { text, if on then K.BLUE else K.STEEL, function()
				go(function()
					pick[key] = value
				end)
			end, on })
		end
		grid(items, least)
	end
	-- A text box with a button on its right. Enter does the same as the button. `most`: characters.
	-- `sure`: only the button sends it, and only on its second press.
	local function entry(key: string, hint: string, most: number, text: string, color: Color3, run: (string) -> (), sure: boolean?)
		local bw = math.min(130, math.floor(w * 0.36))
		local box = K.box(content, key, K.NAVY)
		K.at(box, 16, y, w - bw - GAP, BTN)
		K.corner(box, 8)
		local outline = K.stroke(box, K.STEEL, 2)
		local input = Instance.new("TextBox")
		input.Name = "Input"
		input.FontFace, input.TextSize = K.BOLD, 15
		input.PlaceholderText, input.PlaceholderColor3 = hint, K.DIM
		input.TextColor3 = K.WHITE
		input.TextXAlignment = Enum.TextXAlignment.Left
		input.ClearTextOnFocus = false
		input.ClipsDescendants = true
		input.BackgroundTransparency = 1
		input.Selectable = false
		input.Text = typed[key] or ""
		input.Position = UDim2.fromOffset(12, 0)
		input.Size = UDim2.new(1, -24, 1, 0)
		input.Parent = box
		local sendButton: TextButton? = nil
		local edit = K.hit(box, "Edit") -- what a gamepad selects; it also brings up a console's keyboard
		edit.Activated:Connect(function()
			input:CaptureFocus()
		end)
		input:GetPropertyChangedSignal("Text"):Connect(function()
			local length = utf8.len(input.Text)
			if length and length > most then
				input.Text = input.Text:sub(1, utf8.offset(input.Text, most + 1) - 1)
			end
			typed[key] = input.Text
			if armed == "send " .. key and sendButton then
				armed = nil -- a different message needs its own two presses
				sendButton.Text, sendButton.BackgroundColor3 = text, color
			end
		end)
		input.Focused:Connect(function()
			edit.Visible = false
			outline.Color = K.GOLD
		end)
		input.FocusLost:Connect(function(enter)
			edit.Visible = true
			outline.Color = K.STEEL
			if enter and not sure then
				run(input.Text)
			elseif stale then
				task.delay(0.3, function() -- after the click that took the focus away has landed
					if stale then
						refresh()
					end
				end)
			end
		end)
		local function press()
			run(typed[key] or "")
		end
		if sure then
			sendButton = twice(content, "send " .. key, text, 16 + w - bw, y, bw, color, press)
		else
			act(content, text, 16 + w - bw, y, bw, color, press)
		end
		y += BTN + GAP + 4
	end
	local function face(parent: Instance, id: number, x: number, top: number, size: number)
		local im = Instance.new("ImageLabel")
		im.Name = "Face"
		im.BackgroundColor3 = K.STEEL
		im.BorderSizePixel = 0
		im.Image = ("rbxthumb://type=AvatarHeadShot&id=%d&w=100&h=100"):format(math.max(id, 1))
		K.at(im, x, top, size, size)
		im.Parent = parent
		K.corner(im)
	end
	-- A pressable row with a face: a name, a line under it, and tags on the right.
	local function person(id: number, name: string, detail: string, marks: { { any } })
		local f = K.box(content, "Player" .. id, K.CARD)
		K.at(f, 16, y, w, 52)
		K.corner(f, 9)
		face(f, id, 7, 6, 40)
		local right = w - 34
		label(f, ">", K.HEAVY, 17, K.DIM, w - 24, 0, 16, 52)
		for _, mark in marks do
			local mw = #mark[1] * 9 + 16
			right -= mw
			local tag = K.box(f, mark[1], mark[2])
			K.at(tag, right, 16, mw, 20)
			K.corner(tag, 5)
			K.text(tag, "Text", K.HEAVY, 12, K.NAVY).Text = mark[1]
			right -= 6
		end
		label(f, name, K.HEAVY, 16, K.WHITE, 56, 6, right - 60, 22)
		label(f, detail, K.BOLD, 12, K.DIM, 56, 28, right - 60, 16)
		local hit = K.hit(f, "Open")
		local function light(color: Color3)
			return function()
				f.BackgroundColor3 = color
			end
		end
		hit.MouseEnter:Connect(light(K.STEEL))
		hit.MouseLeave:Connect(light(K.CARD))
		hit.SelectionGained:Connect(light(K.STEEL))
		hit.SelectionLost:Connect(light(K.CARD))
		hit.Activated:Connect(function()
			go(function()
				who, page = id, nil
			end)
		end)
		y += 58
	end
	local function find(text: string)
		local id = AdminRules.userId((text:gsub("%s", "")))
		if id then
			go(function()
				who, page, typed.find = id, nil, nil
			end)
		else
			result = { ok = false, text = "Type a player ID: the number in their profile link.", at = os.clock() }
			AdminUi.changed:Fire("result")
		end
	end

	-- Pages --------------------------------------------------------------------------------------------
	local function playersPage(s: any)
		for _, row in s.players do
			local marks = {}
			if row.role then
				table.insert(marks, { string.upper(row.role), ROLE_COLOR[row.role] })
			end
			if row.muted then
				table.insert(marks, { "MUTED", K.ORANGE })
			end
			if row.god then
				table.insert(marks, { "GOD", K.GREEN })
			end
			person(row.id, row.display .. (if row.id == me.UserId then " (you)" else ""), "@" .. row.name .. "   " .. row.where, marks)
		end
		y += 6
		heading("SOMEONE WHO ISN'T HERE")
		entry("find", "Player ID", 40, "FIND", K.BLUE, find) -- longer than any id: a cut-off one is someone else's
		if s.role == "owner" then
			heading(("ADMINS (%d)"):format(#s.admins))
			for _, a in s.admins do
				person(a.id, a.name, ("ID %d   since %s"):format(a.id, ago(a.at)), {})
			end
			if #s.admins == 0 then
				note("Nobody yet. Open a player and press MAKE ADMIN, or type /admin and their player ID in chat.")
			end
		end
	end

	local function serverPage(s: any)
		local function row(title: string, detail: string, addButton: (Frame, number, number) -> ())
			local f = K.box(content, title, K.CARD)
			K.at(f, 16, y, w, 58)
			K.corner(f, 9)
			local bw = 124
			label(f, title, K.HEAVY, 16, K.WHITE, 14, 8, w - bw - 36, 22)
			label(f, detail, K.BOLD, 12, K.DIM, 14, 31, w - bw - 36, 16)
			addButton(f, w - bw - 10, (58 - BTN) / 2 - 2)
			y += 66
		end
		matchLine = label(content, "", K.BOLD, 14, K.GOLD, 18, y, w - 4, 20)
		y += 28
		row("Bots", "Fill empty places with bots", function(f, x, top)
			act(f, if s.bots then "ON" else "OFF", x, top, 124, if s.bots then K.GREEN else K.STEEL, function()
				send("bots", { on = not s.bots })
			end)
		end)
		row("Restart match", "Same players, 0-0, full clock", function(f, x, top)
			twice(f, "restart", "RESTART", x, top, 124, K.ORANGE, function()
				send("restart")
			end)
		end)
		row("End match", "Everyone goes back to the lobby", function(f, x, top)
			twice(f, "finish", "END", x, top, 124, K.ORANGE, function()
				send("finish")
			end)
		end)
		row("Lock server", if s.locked then "Locked: only admins can join" else "Stop anyone else from joining", function(f, x, top)
			act(f, if s.locked then "UNLOCK" else "LOCK", x, top, 124, if s.locked then K.GREEN else K.STEEL, function()
				send(if s.locked then "unlock" else "lock")
			end)
		end)
		y += 4
		local hint = ("Up to %d characters"):format(A.AnnounceMax)
		heading("ANNOUNCE IN THIS SERVER")
		entry("announce", hint, A.AnnounceMax, "SEND", K.BLUE, function(text)
			sent.announce = text
			send("announce", { text = text })
		end)
		if s.role == "owner" then
			heading("ANNOUNCE IN EVERY SERVER")
			entry("alert", hint, A.AnnounceMax, "SEND TO ALL", K.GOLD, function(text)
				sent.alert = text
				send("alert", { text = text })
			end, true)
		end
	end

	local function logPage(s: any)
		if #s.log == 0 then
			note("Nothing yet. Everything admins do, in any server, is listed here.")
		end
		for i = #s.log, 1, -1 do
			local e = s.log[i]
			local f = K.box(content, "Entry", K.CARD)
			K.at(f, 16, y, w, 46)
			K.corner(f, 8)
			label(f, e.text, K.BOLD, 14, K.WHITE, 12, 5, w - 24, 20)
			label(f, e.by .. "   " .. ago(e.at), K.BOLD, 12, K.DIM, 12, 25, w - 24, 16)
			y += 52
		end
	end

	-- Who this page is about, with the way back. `status`: where they are and what they have.
	local function header(id: number, status: boolean?)
		local row = rowFor(id)
		act(content, "<", 16, y + 8, 40, K.STEEL, function()
			AdminUi.back()
		end)
		face(content, id, 70, y, 54)
		local top = if status and row then y - 3 else y + 3
		label(content, nameOf(id), K.HEAVY, 21, K.WHITE, 136, top, w - 130, 26)
		local detail = if row then ("@%s   ID %d"):format(row.name, id) else ("ID %d   not in this server"):format(id)
		label(content, detail, K.BOLD, 13, K.DIM, 136, top + 25, w - 130, 18)
		if status and row then
			label(content, row.where .. (if row.level then ("   Level %d   %s coins"):format(row.level, format(row.coins)) else ""),
				K.BOLD, 13, K.GOLD, 136, top + 43, w - 130, 18)
		end
		y += 68
	end

	local function playerPage(s: any, id: number)
		local row = rowFor(id)
		local target = tostring(id)
		header(id, true)
		if row then
			heading("GIVE")
			local function open(name: string)
				return function()
					go(function()
						page, pick = name, {}
					end)
				end
			end
			local gifts: { any } = { { "COINS", K.GOLD, open("coins") }, { "HAMMER OR ABILITY", K.GOLD, open("item") } }
			local power = if row.god then "ungod" else "god"
			if not AdminRules.refusal(s.role, power, me.UserId, id, row.role) then
				table.insert(gifts, { if row.god then "STOP GOD MODE" else "GOD MODE", if row.god then K.GREEN else K.STEEL, function()
					send(power, { target = target })
				end })
			end
			grid(gifts, 150)
		end
		-- Offer only what the server would allow (the same rules).
		local role: any = if isAdmin(id) then "admin" elseif row then row.role else nil
		local why = AdminRules.refusal(s.role, "kick", me.UserId, id, role)
		if not why then
			heading("MANAGE")
			local items: { any } = {}
			if row then
				table.insert(items, { if row.muted then "UNMUTE CHAT" else "MUTE CHAT", K.STEEL, function()
					send("mute", { target = target, on = not row.muted })
				end })
				if row.where ~= "In the lobby" then
					table.insert(items, { "SEND TO LOBBY", K.STEEL, function()
						send("lobby", { target = target })
					end })
				end
			end
			local function open(name: string)
				return function()
					go(function()
						page, pick = name, { reason = A.Reasons[1].id, days = 0 }
					end)
				end
			end
			if row then
				table.insert(items, { "KILL", K.STEEL, function()
					send("kill", { target = target })
				end })
				table.insert(items, { "KICK", K.ORANGE, open("kick") })
			end
			table.insert(items, { "BAN", K.RED, open("ban") })
			if s.role == "owner" and not row then
				table.insert(items, { "UNBAN", K.GREEN, function()
					send("unban", { target = target })
				end })
			end
			grid(items, 118)
		elseif id ~= me.UserId then
			note(why)
		end
		if s.role == "owner" and role ~= "owner" then
			heading("ADMIN")
			if role == "admin" then
				twice(content, "unadmin", "REMOVE ADMIN", 16, y, math.min(w, 220), K.ORANGE, function()
					send("unadmin", { target = target })
				end)
			else
				twice(content, "admin", "MAKE ADMIN", 16, y, math.min(w, 220), K.VIOLET, function()
					send("admin", { target = target })
				end)
			end
			y += BTN + GAP
			note("Admins can kick, ban, mute, give things and run the server. They can't add admins, unban, announce to every server, or act against you or each other.")
		end
	end

	local function removePage(id: number)
		local ban = page == "ban"
		header(id)
		heading("WHY")
		local reasons = {}
		for _, reason in A.Reasons do
			table.insert(reasons, { reason.id, string.upper(reason.label) })
		end
		choose("reason", reasons, 100)
		local length = ""
		if ban then
			heading("HOW LONG")
			local options: { { any } } = {}
			for _, days in A.BanDays do
				table.insert(options, { days, if days == 1 then "1 DAY" else days .. " DAYS" })
			end
			table.insert(options, { 0, "FOR GOOD" })
			choose("days", options, 100)
			for _, option in options do
				if option[1] == pick.days then
					length = if option[1] == 0 then " FOR GOOD" else " FOR " .. option[2]
				end
			end
		end
		act(content, (if ban then "BAN " else "KICK ") .. string.upper(nameOf(id)) .. length, 16, y + 4, w, if ban then K.RED else K.ORANGE, function()
			send(page :: string, {
				target = tostring(id), reason = pick.reason,
				days = if ban and pick.days > 0 then pick.days else nil,
			})
			go(function()
				page = nil
			end)
		end)
		y += BTN + GAP + 8
	end

	local function coinsPage(id: number)
		header(id, true)
		heading("GIVE COINS")
		local function give(coins: number?)
			if coins and AdminRules.whole(coins, A.MaxCoins) then
				typed.coins = nil
				send("coins", { target = tostring(id), coins = coins })
			else
				result = { ok = false, text = ("Type a number from 1 to %s."):format(format(A.MaxCoins)), at = os.clock() }
				AdminUi.changed:Fire("result")
			end
		end
		local items = {}
		for _, coins in A.CoinGifts do
			table.insert(items, { "+" .. format(coins), K.GOLD, function()
				give(coins)
			end })
		end
		grid(items, 90)
		entry("coins", "Another amount", 12, "GIVE", K.GOLD, function(text)
			give(tonumber((text:gsub("[%s,]", ""))))
		end)
	end

	local function itemPage(id: number)
		header(id)
		local row = rowFor(id)
		local owned = if row and row.owned then row.owned else {}
		local P = Config.Progress
		local colors = {}
		for _, tier in Config.HammerSkins.Rarities do
			colors[tier.title] = tier.color
		end
		local cols = math.max(1, (w + 8) // 230)
		local each = math.floor((w - (cols - 1) * 8) / cols)
		for _, group in { { "HAMMERS", P.SkinOrder }, { "ABILITIES", P.AbilityOrder } } do
			heading(group[1] :: string)
			local n = 0
			for _, itemId in group[2] :: { string } do
				local item = P.Items[itemId]
				if not item then
					continue
				end
				local has = owned[itemId] == true
				local f = K.box(content, itemId, K.CARD)
				K.at(f, 16 + n % cols * (each + 8), y + n // cols * 50, each, 44)
				K.corner(f, 8)
				local ink = colors[item.rarity] or K.BLUE
				local stripe = K.box(f, "Stripe", ink)
				K.at(stripe, 0, 9, 4, 26)
				label(f, item.name, K.HEAVY, 14, if has then K.DIM else K.WHITE, 13, 4, each - 94, 20)
				label(f, if has then "Owned" else item.rarity or "Ability", K.BOLD, 12, if has then K.DIM else ink, 13, 23, each - 20, 16)
				if not has then
					twice(f, "item " .. itemId, "GIVE", each - 74, (44 - BTN) / 2 - 1, 66, K.GOLD, function()
						send("item", { target = tostring(id), item = itemId })
					end)
				end
				n += 1
			end
			y += math.ceil(n / cols) * 50 + 8
		end
	end

	-- Drawing ------------------------------------------------------------------------------------------
	local function paintFoot()
		local r = result
		foot.Text = if r and os.clock() - r.at < 8 then r.text else ""
		foot.TextColor3 = if r and r.ok then K.GREEN else K.ORANGE
	end
	local function paintMatch()
		local m, line = State.match, matchLine
		if not line or not line.Parent then
			return
		elseif not m or m.state == "Idle" then
			line.Text = "No match is running."
			return
		end
		local scores = {}
		for _, side in m.scores do
			table.insert(scores, ("%s %d"):format(side.label, side.score))
		end
		local mode = (Config.Modes :: any)[m.mode]
		line.Text = ("%s   %s   %s"):format(if mode then mode.label else m.mode,
			if m.state == "Results" then "Finished" elseif m.state == "Countdown" then "Starting" else "Playing", table.concat(scores, "  -  "))
	end

	local function keyOf(b: Instance): string
		return (b.Parent :: Instance).Name .. "/" .. b.Name
	end
	-- Drawing again replaces every button: put a gamepad's selection back on the same one, or the first.
	local function reselect(key: string)
		local first: GuiObject? = nil
		for _, area in { content, tabs } :: { Instance } do
			for _, d in area:GetDescendants() do
				if d:IsA("TextButton") and d.Visible then
					if keyOf(d) == key then
						GuiService.SelectedObject = d
						return
					end
					first = first or d
				end
			end
		end
		GuiService.SelectedObject = first
	end

	draw = function()
		local s = AdminUi.state
		if not s or not body.Parent then
			return
		end
		local focused = UserInputService:GetFocusedTextBox()
		if focused and focused:IsDescendantOf(content) then
			stale = true -- don't take away a box being typed in
			return
		end
		stale = false
		if tab == "log" and s.role ~= "owner" then
			tab = "players"
		end
		if (page == "kick" or page == "coins" or page == "item") and who and not rowFor(who) then
			page = nil -- they left
		end
		local selected = GuiService.SelectedObject
		local held = if selected and (selected:IsDescendantOf(content) or selected:IsDescendantOf(tabs)) then keyOf(selected) else nil
		w = panel.Size.X.Offset - 32
		y = 4
		matchLine = nil
		tabs:ClearAllChildren()
		content:ClearAllChildren()

		local list = { { "players", "PLAYERS" }, { "server", "SERVER" } }
		if s.role == "owner" then
			table.insert(list, { "log", "LOG" })
		end
		local each = math.min(130, math.floor((w - (#list - 1) * GAP) / #list))
		for i, t in list do
			act(tabs, t[2], (i - 1) * (each + GAP), 0, each, if tab == t[1] then K.BLUE else K.STEEL, function()
				if t[1] == "log" then
					send("log") -- what the other servers have added
				end
				go(function()
					tab, who, page = t[1], nil, nil
				end)
			end)
		end

		if tab == "server" then
			serverPage(s)
			paintMatch()
		elseif tab == "log" then
			logPage(s)
		elseif not who then
			playersPage(s)
		elseif page == "kick" or page == "ban" then
			removePage(who)
		elseif page == "coins" then
			coinsPage(who)
		elseif page == "item" then
			itemPage(who)
		else
			playerPage(s, who)
		end
		content.CanvasSize = UDim2.fromOffset(0, y + 8)
		local now = ("%s/%s/%s"):format(tab, tostring(who), tostring(page))
		if now ~= shownPage then
			shownPage = now
			content.CanvasPosition = Vector2.zero
		end
		if held then
			reselect(held)
		end
		paintFoot()
	end

	-- News from the server. Not while a button is held down: replacing it would lose the click.
	local waiting = false
	refresh = function()
		waiting = false
		if redraw ~= draw then
			return
		end
		for _, d in body:GetDescendants() do
			if d:IsA("GuiButton") and d.GuiState == Enum.GuiState.Press then
				waiting = true
				task.delay(0.1, refresh)
				return
			end
		end
		draw()
	end

	redraw = draw
	draw()
	send("sync") -- coins and places as they are now
	local conns = {
		AdminUi.changed.Event:Connect(function(kind: string)
			if kind == "result" then
				paintFoot()
				task.delay(8.1, function()
					if body.Parent then
						paintFoot()
					end
				end)
			elseif not waiting then
				refresh()
			end
		end),
		State.changed.Event:Connect(function(kind: string)
			if kind == "match" then
				paintMatch()
			end
		end),
		panel:GetPropertyChangedSignal("Size"):Connect(function()
			if panel.Size.X.Offset - 32 ~= w then
				draw()
			end
		end),
	}
	body.Destroying:Once(function()
		if redraw == draw then
			redraw = nil
		end
		armed = nil
		for _, conn in conns do
			conn:Disconnect()
		end
	end)
end

-- `changed(isAdmin)`: this player got or lost the panel.
function AdminUi.start(changed: (boolean) -> ())
	Net.event("Admin_State").OnClientEvent:Connect(function(state: { [string]: any }?)
		local was = AdminUi.state ~= nil
		AdminUi.state = state
		if not state then
			tab, who, page = "players", nil, nil
			table.clear(typed)
		end
		if was ~= (state ~= nil) then
			changed(state ~= nil)
		end
		AdminUi.changed:Fire("state")
	end)
	Net.event("Admin_Result").OnClientEvent:Connect(function(ok: boolean, text: string, chat: boolean, action: string)
		result = { ok = ok, text = text, at = os.clock() }
		if sent[action] and not chat then
			if ok and typed[action] == sent[action] then
				typed[action] = nil -- it has gone out: the new state, right behind this, draws the box empty
			end
			sent[action] = nil
		end
		AdminUi.changed:Fire("result")
		if chat then
			local channels = TextChatService:FindFirstChild("TextChannels")
			local general = channels and channels:FindFirstChild("RBXGeneral")
			if general and general:IsA("TextChannel") then
				-- System messages are rich text: show anything typed as it is.
				local plain = text:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
				general:DisplaySystemMessage(("<font color=\"#%s\">[Admin] %s</font>"):format((if ok then K.GREEN else K.ORANGE):ToHex(), plain))
			end
		end
	end)
end

return AdminUi
