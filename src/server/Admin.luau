--!strict
-- Admin commands and the admin panel (Config.Admin; Rules/AdminRules; client/AdminUi; docs/systems/admin.md).
--
-- The rules that keep it safe:
-- - Who is asking comes from Roblox (the player behind the remote or the chat message), never from what the
--   client sent. Owners are the user ids in Config.Admin.Owners; admins are the list saved in the data store.
-- - Both doors, the panel's remote and the chat commands, go through run(), which checks the role for every
--   request and again after anything that yields. The client's button and panel are only drawing.
-- - Someone who isn't an admin gets no answer at all, and is never sent any admin state.
-- - If the list can't be read, nobody but the owner is an admin (after Config.Admin.StaleAfter, if it could before).

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local AdminRules = require(Shared.Rules.AdminRules)
local Match = require(script.Parent.Match)
local Practice = require(script.Parent.Practice)
local Progress = require(script.Parent.Progress)

local A = Config.Admin
local StateRemote = Net.event("Admin_State")
local ResultRemote = Net.event("Admin_Result")
local NotifyRemote = Net.event("Notify")
local AlertRemote = Net.event("Alert")

type Target = { id: number, name: string, player: Player? }
type Call = { actor: Player, role: AdminRules.Role, req: { [string]: any }, target: Target? }

local Admin = {}

local match: Match.Match
local practice: Practice.Practice
local store: DataStore? = nil
local list: AdminRules.Record = { v = 0, admins = {} } -- as last read or saved
local readAt = -math.huge -- os.clock() of that
local dropped: { [number]: boolean } = {} -- removed here, but the save failed: not an admin here whatever the list says
local shown: { [Player]: AdminRules.Role } = {} -- who has been sent the panel, and as what
local muted: { [number]: boolean } = {} -- user ids, until this server closes
local silenced: { [TextSource]: boolean } = {} -- the chat sources a mute turned off (Roblox keeps some off itself)
local budgets: { [string]: AdminRules.Window } = {} -- by user id, so rejoining doesn't refill it
local announcedAt: { [number]: number } = {}
local alertsSeen: { [string]: boolean } = {} -- a message can arrive twice, and this server's own comes back to it
local locked = false -- only admins can join, until this server closes
local warned: { [Player]: boolean } = {}
local log: { AdminRules.Entry } = {} -- the saved log as last read
local unsaved: { AdminRules.Entry } = {}
local flushing = false

local function roleOf(userId: number): AdminRules.Role?
	local trusted = os.clock() - readAt < A.StaleAfter and not dropped[userId]
	return AdminRules.role(A.Owners, if trusted then list.admins else {}, userId)
end

-- What the panel shows. Only ever sent to admins.
local function snapshot(role: AdminRules.Role): { [string]: any }
	local rows = {}
	for _, p in Players:GetPlayers() do
		local info = Progress.info(p)
		table.insert(rows, {
			id = p.UserId,
			name = p.Name,
			display = p.DisplayName,
			role = roleOf(p.UserId),
			muted = muted[p.UserId] == true,
			god = p:GetAttribute("BR_God") == true,
			where = if match:combatantFor(p) then "In the match" elseif practice:has(p) then "In practice" else "In the lobby",
			level = info.level,
			coins = info.coins,
			owned = info.owned,
		})
	end
	local owner = role == "owner"
	return {
		role = role,
		bots = match.botsEnabled,
		locked = locked,
		players = rows,
		admins = if owner then AdminRules.listed(list) else nil,
		log = if owner then AdminRules.logged(log, unsaved, A.LogKeep) else nil,
	}
end

-- Send the panel's state to a player who should have it, or take it away from one who shouldn't any more.
local function push(player: Player)
	local role = roleOf(player.UserId)
	player:SetAttribute("BR_Role", role) -- everyone sees it: the tag over their head in the lobby (client/Nameplates)
	if role then
		shown[player] = role
		StateRemote:FireClient(player, snapshot(role))
	elseif shown[player] then
		shown[player] = nil
		player:SetAttribute("BR_God", nil) -- a removed admin doesn't keep it
		StateRemote:FireClient(player, nil)
	end
end

local function pushAll()
	for p in shown do
		if not roleOf(p.UserId) then
			p:SetAttribute("BR_God", nil) -- before anyone is sent a list with it in
		end
	end
	for _, p in Players:GetPlayers() do
		push(p)
	end
end

-- The saved admin list -----------------------------------------------------------------------------------

local function applyMute(d: Instance)
	if d:IsA("TextSource") and muted[d.UserId] and d.CanSend then
		d.CanSend = false
		silenced[d] = true
	end
end

local function setMuted(userId: number, on: boolean)
	muted[userId] = if on then true else nil
	if on then
		for _, d in TextChatService:GetDescendants() do
			applyMute(d)
		end
		return
	end
	for source in silenced do
		if source.UserId == userId then
			silenced[source] = nil
			source.CanSend = true
		end
	end
end

local function adopt(new: AdminRules.Record)
	list, readAt = new, os.clock()
	for id in muted do
		if roleOf(id) then
			setMuted(id, false) -- made an admin, perhaps on another server
		end
	end
	pushAll()
end

local function reload()
	local st = store
	if not st then
		return
	end
	local ok, raw = pcall(function()
		local options = Instance.new("DataStoreGetOptions")
		options.UseCache = false -- a removed admin must lose it now, not when a cached copy runs out
		return st:GetAsync("admins", options)
	end)
	local new = if ok then AdminRules.read(raw) else nil
	if not new then
		warn("[Admin] couldn't read the admin list: " .. (if ok then "malformed" else tostring(raw)))
		pushAll() -- takes the panel away once the last good read is too old
	elseif new.v == list.v then
		local wasStale = os.clock() - readAt >= A.StaleAfter
		readAt = os.clock()
		if wasStale then
			pushAll()
		end
	elseif new.v > list.v or raw == nil then -- lower: a read that started before a newer change. nil: wiped by hand
		adopt(new)
	end
end

-- Add (name given) or remove an admin, save it, and tell the other servers. False if it wasn't saved.
local function change(userId: number, name: string?): boolean
	local st, at = store, os.time()
	if st then
		local ok, saved = pcall(function()
			return (st:UpdateAsync("admins", function(old)
				local before = AdminRules.read(old)
				if not before then
					return nil -- damaged: leave it to be looked at, rather than replace everyone in it
				end
				local new = AdminRules.changed(before, userId, name, at)
				local ids = {}
				for _, row in AdminRules.listed(new) do
					table.insert(ids, row.id)
				end
				return new, ids
			end))
		end)
		local new = if ok and saved then AdminRules.read(saved) else nil
		if new then
			if new.v >= list.v then -- else a newer change was answered first
				dropped[userId] = nil
				adopt(new)
			end
			task.spawn(pcall, function()
				MessagingService:PublishAsync(A.Topic, true) -- only says "read the list again"
			end)
			return true
		end
		warn("[Admin] couldn't save the admin list: " .. tostring(saved))
	end
	if not name then
		dropped[userId] = true -- at least here they lose it at once
		pushAll()
	end
	return false
end

-- The log -------------------------------------------------------------------------------------------------

local function flush()
	local st = store
	if not st or flushing or #unsaved == 0 then
		return
	end
	flushing = true
	local count = #unsaved
	local batch = table.move(unsaved, 1, count, 1, {})
	local ok, saved = pcall(function()
		return (st:UpdateAsync("log", function(old)
			return AdminRules.logged(old, batch, A.LogKeep)
		end))
	end)
	if ok and type(saved) == "table" then
		log = saved
		for _ = 1, count do
			table.remove(unsaved, 1)
		end
	else
		warn("[Admin] couldn't save the log: " .. tostring(saved))
	end
	flushing = false
end

local function record(actor: Player, text: string)
	print(("[Admin] %s (%d): %s"):format(actor.Name, actor.UserId, text))
	table.insert(unsaved, { at = os.time(), by = actor.Name, text = text })
	if #unsaved > A.LogKeep and not flushing then
		table.remove(unsaved, 1)
	end
end

-- Helpers for the actions --------------------------------------------------------------------------------

-- The account a request names: an id, or the exact username of someone here. Yields for ids not here.
local function resolve(text: any, here: boolean): (Target?, string?)
	if type(text) ~= "string" or #text > 40 then
		return nil, "Add a player ID."
	end
	local id = AdminRules.userId(text)
	local player: Player? = nil
	if id then
		player = Players:GetPlayerByUserId(id)
	else
		for _, p in Players:GetPlayers() do
			if p.Name:lower() == text:lower() then
				player = p
			end
		end
	end
	if player then
		return { id = player.UserId, name = player.Name, player = player }, nil
	elseif not id then
		return nil, "That isn't a player ID. It's the number in their profile link."
	elseif here then
		return nil, "They aren't in this server."
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(id)
	end)
	if not ok or type(name) ~= "string" then
		return nil, "Roblox didn't find a player with that ID."
	end
	return { id = id, name = name, player = nil }, nil
end

-- Admins have budgets (Config.Admin.Budgets), so one bad or stolen account can only do so much. The owner has none.
local function afford(call: Call, budget: string, n: number): boolean
	if call.role == "owner" then
		return true
	end
	local key = call.actor.UserId .. ":" .. budget
	local window = budgets[key] or { at = os.clock(), n = 0 }
	budgets[key] = window
	return AdminRules.spend(window, (A.Budgets :: any)[budget], n, os.clock())
end
local OVER = "You've reached the limit for now. Try again later, or ask the owner."

local function reasonText(id: any): string
	for _, reason in A.Reasons do
		if reason.id == id then
			return reason.text
		end
	end
	return A.Reasons[#A.Reasons].text
end

-- For actions that yielded: may they still do this?
local function stillMay(call: Call, action: string): boolean
	local target = call.target
	return AdminRules.refusal(roleOf(call.actor.UserId), action, call.actor.UserId, target and target.id,
		if target then roleOf(target.id) else nil) == nil
end

-- The actions ----------------------------------------------------------------------------------------------
-- Each returns whether it worked and what to tell the admin (which is also the log line). run() has already
-- checked the role and the target.

local DO: { [string]: (call: Call) -> (boolean, string) } = {}

function DO.kick(call)
	local target = call.target :: Target
	if not afford(call, "Remove", 1) then
		return false, OVER
	end
	local why = reasonText(call.req.reason);
	(target.player :: Player):Kick(("An admin removed you from this server for %s."):format(why))
	return true, ("Kicked %s (%d) for %s."):format(target.name, target.id, why)
end

function DO.ban(call)
	local target, days = call.target :: Target, call.req.days
	if days ~= nil and not AdminRules.whole(days, A.MaxBanDays) then
		return false, ("A ban lasts 1 to %d days. Leave the days out to ban for good."):format(A.MaxBanDays)
	elseif not afford(call, "Remove", 1) then
		return false, OVER
	end
	local why, note = reasonText(call.req.reason), call.req.note
	local ok, err = pcall(function()
		Players:BanAsync({
			UserIds = { target.id },
			Duration = if days then days * 86400 else -1,
			DisplayReason = ("You're banned for %s."):format(why),
			-- Shown only on the Bans page of the Creator Hub.
			PrivateReason = ("By %s (%d)%s"):format(call.actor.Name, call.actor.UserId,
				if type(note) == "string" then ": " .. note:sub(1, 200) else ""),
			-- Roblox can carry a ban to the same person's other accounts. Only for the owner's bans: otherwise
			-- an admin could aim one at the owner by banning an account the owner also uses.
			ExcludeAltAccounts = call.role ~= "owner",
			ApplyToUniverse = true,
		})
	end)
	local who = ("%s (%d)"):format(target.name, target.id)
	local here = Players:GetPlayerByUserId(target.id)
	local kicked = here ~= nil and stillMay(call, "ban")
	if here and kicked then
		here:Kick(("You're banned for %s."):format(why)) -- Roblox removes them too, a moment later
	end
	if not ok then
		warn(("[Admin] ban of %d failed: %s"):format(target.id, tostring(err)))
		if kicked then
			record(call.actor, ("Kicked %s for %s (Roblox didn't save the ban)."):format(who, why))
		end
		return false, if kicked then ("Roblox didn't save the ban, so %s was only kicked. Ban them again."):format(who)
			else ("Roblox didn't save the ban of %s. Try again."):format(who)
	end
	return true, ("Banned %s %s for %s."):format(who,
		if not days then "for good" elseif days == 1 then "for 1 day" else ("for %d days"):format(days), why)
end

function DO.unban(call)
	local target = call.target :: Target
	local ok, err = pcall(function()
		Players:UnbanAsync({ UserIds = { target.id }, ApplyToUniverse = true })
	end)
	if not ok then
		warn(("[Admin] unban of %d failed: %s"):format(target.id, tostring(err)))
		return false, ("Roblox didn't save that. %s may still be banned: try again."):format(target.name)
	end
	return true, ("Unbanned %s (%d)."):format(target.name, target.id)
end

function DO.mute(call)
	local target, on = call.target :: Target, call.req.on
	if type(on) ~= "boolean" then
		return false, "Mute or unmute?"
	end
	setMuted(target.id, on)
	return true, ("%s %s (%d)."):format(if on then "Muted" else "Unmuted", target.name, target.id)
end

function DO.lobby(call)
	local target = call.target :: Target
	local player = target.player :: Player
	if match:combatantFor(player) then
		if practice:has(player) then
			practice:leave(player, false) -- in both while a match is being set up (Match.start)
		end
		match:sendToLobby(player, "An admin sent you to the lobby.", true)
	elseif practice:has(player) then
		practice:leave(player, true)
		NotifyRemote:FireClient(player, "An admin sent you to the lobby.")
	else
		return false, ("%s is already in the lobby."):format(target.name)
	end
	return true, ("Sent %s (%d) to the lobby."):format(target.name, target.id)
end

-- As if they had pressed Reset: Match and Practice already handle that. God mode doesn't stop it.
function DO.kill(call)
	local target = call.target :: Target
	local character = (target.player :: Player).Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return false, ("%s is already down."):format(target.name)
	end
	humanoid.Health = 0
	return true, ("Killed %s (%d)."):format(target.name, target.id)
end

local function setGod(call: Call, on: boolean): (boolean, string)
	local target = call.target :: Target
	local player = target.player :: Player
	if (player:GetAttribute("BR_God") == true) == on then
		return false, ("God mode is already %s for %s."):format(if on then "on" else "off", target.name)
	end
	player:SetAttribute("BR_God", if on then true else nil)
	if player ~= call.actor then
		NotifyRemote:FireClient(player, if on then "An admin gave you god mode." else "God mode is off.")
	end
	return true, ("Turned god mode %s for %s (%d)."):format(if on then "on" else "off", target.name, target.id)
end

function DO.god(call)
	return setGod(call, true)
end

function DO.ungod(call)
	return setGod(call, false)
end

function DO.coins(call)
	local target, coins = call.target :: Target, call.req.coins
	if not AdminRules.whole(coins, A.MaxCoins) then
		return false, ("Give 1 to %d coins at a time."):format(A.MaxCoins)
	elseif not afford(call, "Coins", coins) then
		return false, OVER
	end
	local ok, why = Progress.give(target.player :: Player, coins, nil)
	if not ok then
		return false, why or "That didn't work."
	end
	NotifyRemote:FireClient(target.player :: Player, ("An admin gave you %d coins!"):format(coins))
	return true, ("Gave %s (%d) %d coins."):format(target.name, target.id, coins)
end

function DO.item(call)
	local target, id = call.target :: Target, call.req.item
	local item = if type(id) == "string" then Config.Progress.Items[id] else nil
	if not item then
		return false, "Pick an item."
	elseif not afford(call, "Items", 1) then
		return false, OVER
	end
	local ok, why = Progress.give(target.player :: Player, nil, id)
	if not ok then
		return false, why or "That didn't work."
	end
	NotifyRemote:FireClient(target.player :: Player, ("An admin gave you %s!"):format(item.name))
	return true, ("Gave %s (%d) %s."):format(target.name, target.id, item.name)
end

function DO.bots(call)
	local on = call.req.on
	if type(on) ~= "boolean" then
		return false, "On or off?"
	end
	match:setBots(on)
	return true, if on then "Turned bots on." else "Turned bots off."
end

function DO.restart(_call)
	if not match:restart() then
		return false, "There's no match to restart."
	end
	return true, "Restarted the match."
end

function DO.finish(_call)
	if not match:abort() then
		return false, "There's no match to end."
	end
	return true, "Ended the match."
end

-- Roblox has no way to close a server to newcomers, so they are turned away as they arrive (Admin.start).
function DO.lock(_call)
	if locked then
		return false, "This server is already locked."
	end
	locked = true
	return true, "Locked this server. Only admins can join."
end

function DO.unlock(_call)
	if not locked then
		return false, "This server isn't locked."
	end
	locked = false
	return true, "Unlocked this server."
end

-- The message in a request, checked and through Roblox's filter; or nil and why not. Yields.
local function filtered(call: Call, action: string): (string?, string)
	local text = call.req.text
	local length = if type(text) == "string" then utf8.len(text) else nil
	if not length or length > A.AnnounceMax or not text:find("%S") then
		return nil, ("Write a message of up to %d characters."):format(A.AnnounceMax)
	end
	local actor, now = call.actor, os.clock()
	local wait = A.AnnounceEvery - (now - (announcedAt[actor.UserId] or -math.huge))
	if wait > 0 then
		return nil, ("Wait %d seconds before the next announcement."):format(math.ceil(wait))
	end
	announcedAt[actor.UserId] = now -- before the filter yields, or two at once would both pass
	local ok, clean = pcall(function()
		return TextService:FilterStringAsync(text, actor.UserId):GetNonChatStringForBroadcastAsync()
	end)
	if not ok or type(clean) ~= "string" then
		announcedAt[actor.UserId] = nil
		return nil, "Roblox's text filter didn't answer. Try again."
	elseif not stillMay(call, action) then
		return nil, ""
	end
	return clean, ""
end

function DO.announce(call)
	local text, why = filtered(call, "announce")
	if not text then
		return false, why
	end
	AlertRemote:FireAllClients(text, false)
	return true, "Told this server: " .. text
end

-- Show an announcement for every server here, once.
local function showAlert(id: string, text: string)
	if not alertsSeen[id] then
		alertsSeen[id] = true
		AlertRemote:FireAllClients(text, true)
	end
end

function DO.alert(call)
	local text, why = filtered(call, "alert")
	if not text then
		return false, why
	end
	local id = HttpService:GenerateGUID(false)
	local ok, err = pcall(function()
		MessagingService:PublishAsync(A.AlertTopic, { id = id, text = text })
	end)
	if not ok then
		warn("[Admin] couldn't send the alert: " .. tostring(err))
		announcedAt[call.actor.UserId] = nil
		return false, "Roblox couldn't send that to the other servers. Try again."
	end
	showAlert(id, text)
	return true, "Told every server: " .. text
end

function DO.log(_call)
	local st = store
	if st then
		local ok, raw = pcall(function()
			return st:GetAsync("log")
		end)
		if ok then
			log = AdminRules.logged(raw, {}, A.LogKeep)
		end
	end
	return true, ""
end

function DO.admin(call)
	local target = call.target :: Target
	local role = roleOf(target.id)
	if role then
		return false, if role == "owner" then "That's the owner." else ("%s is already an admin."):format(target.name)
	elseif #AdminRules.listed(list) >= A.MaxAdmins then
		return false, ("There can be %d admins. Remove one first."):format(A.MaxAdmins)
	elseif not change(target.id, target.name) then
		return false, ("That didn't save, so %s isn't an admin. Try again."):format(target.name)
	end
	if target.player and target.player.Parent then
		NotifyRemote:FireClient(target.player, "You're an admin now. Open ADMIN on the left.")
	end
	return true, ("Made %s (%d) an admin."):format(target.name, target.id)
end

function DO.unadmin(call)
	local target = call.target :: Target
	if not list.admins[tostring(target.id)] then -- not roleOf: a removal that didn't save can be tried again
		return false, ("%s isn't an admin."):format(target.name)
	elseif not change(target.id, nil) then
		return false, ("That didn't save: %s is only removed in this server. Try again."):format(target.name)
	end
	return true, ("Removed %s (%d) as an admin."):format(target.name, target.id)
end

-- The one way in for the panel and the chat commands ----------------------------------------------------

local function run(actor: Player, action: string, req: { [string]: any }, chat: boolean)
	local rule = AdminRules.ACTIONS[action]
	if not roleOf(actor.UserId) or not rule then
		if not warned[actor] and actor.Parent then
			warned[actor] = true
			warn(("[Admin] ignored %q from %s (%d)"):format(action:sub(1, 20), actor.Name, actor.UserId))
		end
		return
	end
	local function reply(ok: boolean, text: string)
		-- Someone who lost their role during a slow request hears nothing more about it.
		if actor.Parent and roleOf(actor.UserId) then
			if text ~= "" then
				ResultRemote:FireClient(actor, ok, text, chat, action)
			end
			push(actor)
		end
	end
	if action == "sync" then
		push(actor)
		return
	end
	local target: Target? = nil
	if rule.own and req.target == nil then
		target = { id = actor.UserId, name = actor.Name, player = actor }
	elseif rule.target then
		if rule.owner and roleOf(actor.UserId) ~= "owner" then
			return reply(false, "Only the owner can do that.")
		end
		local why
		target, why = resolve(req.target, rule.target == "here")
		if not target then
			return reply(false, why or "Pick a player.")
		end
	end
	-- After resolve, which can yield: roles as they are at this moment.
	local role = roleOf(actor.UserId)
	local no = AdminRules.refusal(role, action, actor.UserId, target and target.id,
		if target then roleOf(target.id) else nil)
	if no then
		return reply(false, no)
	end
	local ok, text = DO[action]({ actor = actor, role = role :: AdminRules.Role, req = req, target = target })
	if ok and text ~= "" then
		record(actor, text)
	end
	reply(ok, text)
	if ok then
		for other in shown do
			if other ~= actor then
				push(other)
			end
		end
	end
end

-- Hear a MessagingService topic, trying again until Roblox accepts the subscription. Only this game's own
-- servers can publish to it.
local function listen(topic: string, heard: (any) -> ())
	task.spawn(function()
		while not pcall(function()
			MessagingService:SubscribeAsync(topic, heard)
		end) do
			task.wait(A.Refresh)
		end
	end)
end

-- The panel's remote. init.server has checked the types and the rate.
function Admin.request(player: Player, action: string, req: { [string]: any })
	run(player, action, req, false)
end

-- `allowed`: the shared rate limit, for chat commands.
function Admin.start(m: Match.Match, p: Practice.Practice, allowed: (Player) -> boolean)
	match, practice = m, p
	local ok, res = pcall(function()
		return DataStoreService:GetDataStore(A.Store)
	end)
	if ok then
		store = res
	else
		warn("[Admin] no data store, so only the owner is an admin: " .. tostring(res))
	end

	for _, name in AdminRules.COMMANDS do
		local command = Instance.new("TextChatCommand")
		command.Name = "BR_" .. name
		command.PrimaryAlias = "/" .. name
		command.AutocompleteVisible = false -- players needn't see them suggested
		command.Triggered:Connect(function(source: TextSource, text: string)
			local player = Players:GetPlayerByUserId(source.UserId)
			local action, req = AdminRules.command(text)
			if player and action and roleOf(player.UserId) and allowed(player) then
				run(player, action, req, true)
			end
		end)
		command.Parent = TextChatService
	end
	TextChatService.DescendantAdded:Connect(function(d)
		task.defer(applyMute, d) -- a muted player who rejoined, or changed team channel
	end)
	TextChatService.DescendantRemoving:Connect(function(d)
		silenced[d :: any] = nil
	end)

	Players.PlayerAdded:Connect(function(player)
		if locked and not roleOf(player.UserId) then
			player:Kick("This server is locked right now. Try again later.")
			return
		end
		push(player)
		for other in shown do
			if other ~= player then
				push(other)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		shown[player], warned[player] = nil, nil
		task.defer(function()
			for other in shown do
				push(other)
			end
		end)
	end)
	pushAll() -- the owner, before the list has been read

	listen(A.Topic, reload)
	listen(A.AlertTopic, function(message: any)
		local data = message.Data
		if type(data) == "table" and type(data.id) == "string" and type(data.text) == "string" and #data.text <= 4 * A.AnnounceMax then
			showAlert(data.id, data.text)
		end
	end)
	task.spawn(function()
		reload()
		while true do -- in case a message is missed
			task.wait(A.Refresh)
			reload()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(A.LogFlush)
			flush()
		end
	end)
	game:BindToClose(function()
		while flushing do
			task.wait(0.1)
		end
		flush()
	end)
end

return Admin
