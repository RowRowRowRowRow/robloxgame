-- Admin tools: the rules, then the real server/Admin against fake Roblox services. Most of these are about
-- who must NOT be able to do something.
local r = require("@lune/roblox")
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local task = require("@lune/task")
local Rules = require("../src/shared/Rules/AdminRules")

return function(suite, test, eq)
	suite("AdminRules")

	test("only the owner may add or remove admins, unban or read the log", function()
		for _, action in { "admin", "unadmin", "unban", "log", "alert" } do
			eq(Rules.refusal("owner", action, 1, 5, nil), nil)
			eq(Rules.refusal("admin", action, 2, 5, nil), "Only the owner can do that.")
		end
	end)

	test("without a role, or for an unknown action, nothing is allowed", function()
		for action in Rules.ACTIONS do
			eq(Rules.refusal(nil, action, 9, 5, nil) ~= nil, true, action)
		end
		eq(Rules.refusal("owner", "nonsense", 1, 5, nil) ~= nil, true)
	end)

	test("nobody can act against the owner, an admin can't against an admin, nobody against themselves", function()
		for _, action in { "kick", "ban", "mute", "lobby", "kill" } do
			eq(Rules.refusal("admin", action, 2, 1, "owner") ~= nil, true, action)
			eq(Rules.refusal("admin", action, 2, 3, "admin") ~= nil, true, action)
			eq(Rules.refusal("admin", action, 2, 2, "admin") ~= nil, true, action)
			eq(Rules.refusal("owner", action, 1, 1, "owner") ~= nil, true, action)
			eq(Rules.refusal("owner", action, 1, 3, "admin"), nil, action)
			eq(Rules.refusal("admin", action, 2, 5, nil), nil, action)
		end
		eq(Rules.refusal("admin", "coins", 2, 2, "admin"), nil)
		eq(Rules.refusal("admin", "ungod", 2, 2, "admin"), nil) -- your own is yours to end
		eq(Rules.refusal("admin", "ungod", 2, 1, "owner") ~= nil, true)
		eq(Rules.refusal("admin", "ungod", 2, 3, "admin") ~= nil, true)
	end)

	test("ids and amounts: only plain whole numbers", function()
		eq(Rules.userId("202186284"), 202186284)
		for _, bad in { "", "0", "-5", "1.5", "1e5", " 12", "0x10", "abc", "1234567890123456", 12, {}, false } do
			eq(Rules.userId(bad), nil, tostring(bad))
		end
		eq(Rules.whole(1, 10) and Rules.whole(10, 10), true)
		for _, bad in { 0, -1, 1.5, 11, 0 / 0, math.huge, -math.huge, "5", {} } do
			eq(Rules.whole(bad, 10), false, tostring(bad))
		end
	end)

	test("chat commands", function()
		local name, req = Rules.command("/ban 123")
		eq(name, "ban") eq(req.target, "123") eq(req.days, nil) eq(req.note, nil)
		name, req = Rules.command("/BAN 123 7d  aim bot")
		eq(name, "ban") eq(req.days, 7) eq(req.note, "aim bot")
		name, req = Rules.command("/ban 123 cheating 3")
		eq(req.days, nil) eq(req.note, "cheating 3")
		name, req = Rules.command("/kick 5 7")
		eq(name, "kick") eq(req.days, nil)
		eq((Rules.command("/admin")), "admin")
		name, req = Rules.command("/kill Alex Smith") -- a display name: must not reach someone called Alex
		eq(name, "kill") eq(req.target, "Alex Smith")
		eq(select(2, Rules.command("/ban Alex 7")).target, "Alex")
		eq(select(2, Rules.command("/ban Alex 7 Smith")).target, "Alex 7 Smith")
		for _, other in { "", "ban 5", "/e dance", "/coins 5 5", "//ban 5", "/ban" .. (" x"):rep(300), 5 } do
			eq((Rules.command(other)), nil, tostring(other))
		end
	end)

	test("a malformed saved list never makes an admin", function()
		for _, raw in { 5, "x", {}, { v = 1, admins = 5 }, { v = 1, admins = { true } }, { v = 1, admins = { abc = { name = "a", at = 1 } } },
			{ v = 3, admins = { ["7"] = true } }, { v = 3, admins = { ["7"] = {} } }, { admins = { ["7"] = { name = "a", at = 1 } } } } do
			eq(Rules.read(raw), nil)
		end
		local list = Rules.changed(Rules.read(nil), 7, "Seven", 100)
		eq(list.v, 1)
		eq(Rules.role({ [1] = true }, list.admins, 7), "admin")
		eq(Rules.role({ [1] = true }, list.admins, 1), "owner")
		eq(Rules.role({ [1] = true }, list.admins, 8), nil)
		local without = Rules.changed(Rules.read(list), 7, nil, 101)
		eq(without.v, 2)
		eq(Rules.role({ [1] = true }, without.admins, 7), nil)
		eq(#Rules.listed(list), 1) -- the original is untouched
	end)

	test("a budget refuses what is over it, takes nothing then, and refills after its time", function()
		local w, limit = { at = 0, n = 0 }, { Most = 10, Seconds = 60 }
		eq(Rules.spend(w, limit, 8, 1), true)
		eq(Rules.spend(w, limit, 3, 2), false)
		eq(Rules.spend(w, limit, 2, 3), true)
		eq(Rules.spend(w, limit, 1, 59), false)
		eq(Rules.spend(w, limit, 1, 60), true)
	end)

	test("the log keeps the newest and drops malformed rows", function()
		local out = Rules.logged({ { at = 1, by = "a", text = "one" }, 5, { at = 2 } }, { { at = 3, by = "a", text = "three" }, { at = 4, by = "a", text = "four" } }, 2)
		eq(#out, 2) eq(out[1].text, "three") eq(out[2].text, "four")
		eq(#Rules.logged(nil, {}, 5), 0)
	end)

	suite("Admin on the server")
	local OWNER, ADMIN, OTHER, GUEST = 1, 2, 3, 4
	-- mode: "ok", "fail" (data store errors); w.slow: name lookups wait until it is false.
	local function boot(saved, mode)
		local env = table.clone(r)
		local w = { sent = {}, records = { admins = saved }, mode = mode or "ok", bans = {}, kicked = {}, unbans = {}, done = {}, commands = {}, warns = 0, banOk = true }
		local function load(path)
			return luau.load(fs.readFile("src/" .. path .. ".luau"), { environment = env, debugName = path })()
		end
		local cfg = load("shared/Config")
		cfg.Admin.Owners = { [OWNER] = true }
		w.cfg = cfg
		local net = { event = function(name)
			return {
				FireClient = function(_, player, ...) table.insert(w.sent, { name, player.UserId, ... }) end,
				FireAllClients = function(_, ...) table.insert(w.sent, { name, "all", ... }) end,
			}
		end }
		local players = {}
		local function join(id)
			local p = { UserId = id, Name = "User" .. id, DisplayName = "Name" .. id, Parent = true }
			local set = {}
			p.GetAttribute = function(_, name) return set[name] end
			p.SetAttribute = function(_, name, value) set[name] = value end
			p.humanoid = { Health = 100 }
			p.Character = { FindFirstChildOfClass = function() return p.humanoid end }
			p.Kick = function(_, why)
				w.kicked[id] = why
				p.Parent = nil
				table.remove(players, table.find(players, p))
			end
			table.insert(players, p)
			w[id] = p
			return p
		end
		for _, id in { OWNER, ADMIN, OTHER, GUEST } do
			join(id)
		end
		local function source(id, canSend)
			return { UserId = id, CanSend = canSend, IsA = function(_, class) return class == "TextSource" end }
		end
		-- The guest's general channel, Roblox's system channel (always off), and someone else's.
		w.source, w.sources = source, { source(GUEST, true), source(GUEST, false), source(OTHER, true) }
		local quiet = { Connect = function() end }
		local store = {
			GetAsync = function(_, key)
				if w.mode == "fail" then error("down") end
				return w.records[key]
			end,
			UpdateAsync = function(_, key, change)
				if w.mode == "fail" then error("down") end
				local new = change(w.records[key])
				if new == nil then return nil end
				w.records[key] = new
				if w.hold == new.v then -- this answer is late
					while w.hold do task.wait() end
				end
				return new
			end,
		}
		local services = {
			DataStoreService = { GetDataStore = function() return store end },
			HttpService = { GenerateGUID = function() return tostring(math.random()) end },
			MessagingService = {
				PublishAsync = function(_, topic, data)
					if w.mute then error("down") end
					if topic == w.cfg.Admin.AlertTopic then
						w.alert = data
						w.hear({ Data = data }) -- it comes back to the server that sent it
					else
						w.published = true
					end
				end,
				SubscribeAsync = function(_, topic, fn)
					if topic == w.cfg.Admin.AlertTopic then w.hear = fn else w.message = fn end
				end,
			},
			Players = {
				PlayerAdded = { Connect = function(_, fn) w.added = fn end }, PlayerRemoving = quiet,
				GetPlayers = function() return table.clone(players) end,
				GetPlayerByUserId = function(_, id)
					for _, p in players do
						if p.UserId == id then return p end
					end
					return nil
				end,
				GetNameFromUserIdAsync = function(_, id)
					while w.slow do task.wait() end
					if id == 404 then error("no such user") end
					return "Away" .. id
				end,
				BanAsync = function(_, config)
					if not w.banOk then error("HTTP 504") end
					table.insert(w.bans, config)
				end,
				UnbanAsync = function(_, config) table.insert(w.unbans, config) end,
			},
			ReplicatedStorage = { WaitForChild = function() return { Config = cfg, Net = net, Rules = { AdminRules = Rules } } end },
			TextChatService = { GetDescendants = function() return w.sources end, DescendantAdded = { Connect = function(_, fn) w.sourceAdded = fn end }, DescendantRemoving = quiet },
			TextService = { FilterStringAsync = function(_, text)
				while w.slow do task.wait() end
				return { GetNonChatStringForBroadcastAsync = function() return (text:gsub("bad", "###")) end }
			end },
		}
		env.Instance = { new = function()
			local command
			command = { Triggered = { Connect = function(_, fn) w.commands[command.PrimaryAlias] = fn end } }
			return command
		end }
		local match = { botsEnabled = true, combatantFor = function() return nil end }
		function match.setBots(self, on) self.botsEnabled = on end
		function match.restart() table.insert(w.done, "restart") return true end
		function match.abort() table.insert(w.done, "abort") return true end
		local progress = {
			info = function() return {} end,
			give = function(player, coins, id)
				table.insert(w.done, { player.UserId, coins or id })
				return true
			end,
		}
		env.os = setmetatable({ clock = function() return os.clock() + (w.later or 0) end }, { __index = os })
		env.game = { GetService = function(_, name) return services[name] end, BindToClose = function() end }
		env.script = { Parent = { Match = {}, Practice = {}, Progress = progress } }
		env.require = function(m) return m end
		env.task = task
		env.print = function() end
		env.warn = function() w.warns += 1 end
		w.admin = load("server/Admin")
		w.admin.start(match, { has = function() return false end }, function() return w.limited ~= true end)
		task.wait(0.05)
		w.match, w.join = match, join
		w.ask = function(id, action, req)
			table.clear(w.sent)
			w.admin.request(w[id], action, req or {})
		end
		-- What the last request answered: ok, text.
		w.answer = function(id)
			for i = #w.sent, 1, -1 do
				if w.sent[i][1] == "Admin_Result" and w.sent[i][2] == id then
					return w.sent[i][3], w.sent[i][4]
				end
			end
			return nil, nil
		end
		w.state = function(id)
			for i = #w.sent, 1, -1 do
				if w.sent[i][1] == "Admin_State" and w.sent[i][2] == id then
					return w.sent[i][3]
				end
			end
			return nil
		end
		w.say = function(id, text)
			table.clear(w.sent)
			w.commands[text:match("^%S+")]({ UserId = id }, text)
		end
		w.heard = function(id)
			for _, e in w.sent do
				if e[2] == id then return true end
			end
			return false
		end
		return w
	end
	local LIST = { v = 1, admins = { ["2"] = { name = "User2", at = 1 }, ["3"] = { name = "User3", at = 2 } } }

	test("only the owner and saved admins are sent the panel", function()
		local w = boot(LIST)
		eq(w.state(OWNER).role, "owner")
		eq(#w.state(OWNER).admins, 2)
		eq(w.state(ADMIN).role, "admin")
		eq(w.state(ADMIN).admins, nil) -- the list and the log are the owner's
		eq(w.state(ADMIN).log, nil)
		eq(w.heard(GUEST), false)
	end)

	test("everyone can see who the owner and the admins are, and a removed admin's tag goes", function()
		local w = boot(LIST)
		local function tag(id) return w[id]:GetAttribute("BR_Role") end
		eq(tag(OWNER), "owner") eq(tag(ADMIN), "admin") eq(tag(GUEST), nil)
		w.say(OWNER, "/admin 4")
		eq(tag(GUEST), "admin")
		w.say(OWNER, "/unadmin 2")
		eq(tag(ADMIN), nil)
		w.added(w.join(8))
		eq(w[8]:GetAttribute("BR_Role"), nil)
		local down = boot(LIST, "fail") -- the list can't be read
		eq(down[OWNER]:GetAttribute("BR_Role"), "owner") eq(down[ADMIN]:GetAttribute("BR_Role"), nil)
	end)

	test("someone who isn't an admin gets nothing done and no answer, by remote or by chat", function()
		local w = boot(LIST)
		for action in Rules.ACTIONS do
			w.ask(GUEST, action, { target = "3", coins = 5, item = "hotdog", on = false, text = "hi" })
			eq(#w.sent, 0, action)
		end
		for command in w.commands do
			w.say(GUEST, command .. " 3")
			eq(#w.sent, 0, command)
		end
		eq(#w.bans + #w.unbans + #w.done, 0)
		eq(next(w.kicked), nil)
		eq(w.match.botsEnabled, true)
		eq(w.records.admins.v, 1)
		eq(w.alert, nil) eq(w[GUEST]:GetAttribute("BR_God"), nil) eq(w[OTHER].humanoid.Health, 100)
		w.added(w.join(5)) -- the server isn't locked either
		eq(next(w.kicked), nil)
	end)

	test("an admin can't make admins, remove them, unban, or touch the owner or another admin", function()
		local w = boot(LIST)
		for _, action in { "admin", "unadmin", "unban", "log", "alert" } do
			w.ask(ADMIN, action, { target = "4", text = "hi" })
			eq(w.answer(ADMIN), false, action)
		end
		w.say(ADMIN, "/admin 4")
		w.say(ADMIN, "/unadmin 3")
		for _, target in { "1", "3", "2", "User1" } do
			for _, action in { "kick", "ban", "mute", "lobby", "kill" } do
				w.ask(ADMIN, action, { target = target, on = true })
				eq(w.answer(ADMIN), false, action .. target)
			end
		end
		eq(w.records.admins.v, 1)
		eq(#w.bans + #w.unbans, 0)
		eq(next(w.kicked), nil)
		eq(w.alert, nil)
		eq(w[OWNER].humanoid.Health + w[OTHER].humanoid.Health, 200)
	end)

	test("/kick and /ban work for admins; /ban reaches people who aren't here", function()
		local w = boot(LIST)
		w.say(ADMIN, "/ban 987654 7 aimbot")
		eq(w.answer(ADMIN), true)
		local ban = w.bans[1]
		eq(ban.UserIds[1], 987654) eq(ban.Duration, 7 * 86400) eq(ban.ApplyToUniverse, true)
		eq(ban.ExcludeAltAccounts, true) -- an admin's ban can't spread to the owner through a shared account
		eq(ban.PrivateReason, "By User2 (2): aimbot")
		eq(ban.DisplayReason:find("aimbot"), nil) -- typed text isn't shown to anyone
		w.say(ADMIN, "/kick 4")
		eq(w.kicked[GUEST] ~= nil, true)
		w.say(OWNER, "/ban 987654")
		eq(w.bans[2].Duration, -1) eq(w.bans[2].ExcludeAltAccounts, false)
		w.say(ADMIN, "/ban 404")
		eq(w.answer(ADMIN), false) eq(#w.bans, 2)
		w.say(ADMIN, "/kick 987654")
		eq(w.answer(ADMIN), false)
	end)

	test("a ban Roblox refuses is reported as not saved", function()
		local w = boot(LIST)
		w.banOk = false
		w.ask(OWNER, "ban", { target = "4" })
		local ok, text = w.answer(OWNER)
		eq(ok, false) eq(text:find("didn't save") ~= nil, true)
		eq(w.kicked[GUEST] ~= nil, true)
		w.ask(OWNER, "log")
		eq(#w.state(OWNER).log, 1) -- the kick is on record
	end)

	test("/admin gives the panel, /unadmin takes it away, and both are saved", function()
		local w = boot(nil)
		eq(w.heard(ADMIN), false)
		w.say(OWNER, "/admin 4")
		eq(w.state(GUEST).role, "admin")
		eq(w.records.admins.admins["4"].name, "User4")
		eq(w.published, true)
		w.ask(GUEST, "bots", { on = false })
		eq(w.match.botsEnabled, false)
		w.say(OWNER, "/unadmin 4")
		eq(w.records.admins.admins["4"], nil)
		eq(w.state(GUEST), nil)
		w.ask(GUEST, "bots", { on = true })
		eq(w.match.botsEnabled, false) eq(#w.sent, 0)
		w.say(OWNER, "/admin 555") -- not in the server
		eq(w.records.admins.admins["555"].name, "Away555")
		w.say(OWNER, "/admin 1")
		eq(w.answer(OWNER), false)
	end)

	test("an admin removed elsewhere loses it when the list is read again", function()
		local w = boot(LIST)
		w.records.admins = Rules.changed(LIST, ADMIN, nil, 5)
		w.message()
		w.ask(ADMIN, "restart")
		eq(#w.done, 0) eq(#w.sent, 0)
	end)

	test("an admin removed while a slow ban is being looked up doesn't get to ban", function()
		local w = boot(LIST)
		w.slow = true
		task.spawn(w.ask, ADMIN, "ban", { target = "777" })
		w.records.admins = Rules.changed(LIST, ADMIN, nil, 5)
		w.message()
		w.slow = false
		task.wait(0.05)
		eq(#w.bans, 0)
	end)

	test("when the data store is down only the owner is an admin, and nothing unsaved is given", function()
		local w = boot(LIST, "fail")
		w.ask(ADMIN, "restart")
		eq(#w.done, 0) eq(#w.sent, 0)
		w.ask(OWNER, "admin", { target = "4" })
		eq(w.answer(OWNER), false)
		w.ask(GUEST, "restart")
		eq(#w.done, 0)
		w.ask(OWNER, "restart")
		eq(#w.done, 1)
	end)

	test("removing an admin works at once here even if it can't be saved", function()
		local w = boot(LIST)
		w.mode = "fail"
		w.ask(OWNER, "unadmin", { target = "2" })
		eq(w.answer(OWNER), false)
		w.ask(ADMIN, "restart")
		eq(#w.done, 0)
		w.message() -- another server's change, with them still in the list
		w.ask(ADMIN, "restart")
		eq(#w.done, 0)
		w.mode = "ok"
		w.ask(OWNER, "unadmin", { target = "2" }) -- and it can be tried again
		eq(w.answer(OWNER), true)
		eq(w.records.admins.admins["2"], nil)
		w.ask(OWNER, "admin", { target = "2" })
		w.ask(ADMIN, "restart")
		eq(#w.done, 1)
	end)

	test("a list that can't be read any more stops counting, and counts again once it can", function()
		for _, broken in { "fail", "malformed" } do
			local w = boot(LIST)
			if broken == "fail" then w.mode = "fail" else w.records.admins = { v = 9, admins = "?" } end
			w.message()
			w.ask(ADMIN, "restart")
			eq(#w.done, 1, broken) -- a short outage
			w.later = 700
			w.message()
			w.ask(ADMIN, "restart")
			eq(#w.done, 1, broken)
			w.ask(OWNER, "restart")
			eq(#w.done, 2, broken)
			w.mode, w.records.admins = "ok", LIST
			w.message()
			w.ask(ADMIN, "restart")
			eq(#w.done, 3, broken)
		end
	end)

	test("a late answer to an older change can't bring back an admin removed since", function()
		local w = boot(LIST)
		w.hold = 2
		task.spawn(w.ask, OWNER, "admin", { target = "4" })
		w.ask(OWNER, "unadmin", { target = "2" })
		w.hold = nil
		task.wait(0.05)
		w.ask(ADMIN, "restart")
		eq(#w.done, 0)
		w.ask(GUEST, "restart")
		eq(#w.done, 1) -- the older change itself still counts
	end)

	test("a damaged saved list is left alone, not replaced", function()
		local w = boot({ v = 5, admins = { ["2"] = "?" } })
		w.ask(ADMIN, "restart")
		eq(#w.done, 0)
		w.ask(OWNER, "admin", { target = "4" })
		eq(w.answer(OWNER), false)
		eq(w.records.admins.v, 5)
		w.ask(GUEST, "restart")
		eq(#w.done, 0)
	end)

	test("an admin removed while their announcement is being filtered doesn't send it", function()
		local w = boot(LIST)
		w.slow = true
		task.spawn(w.ask, ADMIN, "announce", { text = "hello" })
		w.records.admins = Rules.changed(LIST, ADMIN, nil, 5)
		w.message()
		table.clear(w.sent)
		w.slow = false
		task.wait(0.05)
		eq(#w.sent, 0)
	end)

	test("malformed requests do nothing", function()
		local w = boot(LIST)
		for _, coins in { 0, -50, 1.5, 0 / 0, math.huge, 100001, "500", {} } do
			w.ask(OWNER, "coins", { target = "4", coins = coins })
			eq(w.answer(OWNER), false, tostring(coins))
		end
		for _, id in { "nope", 5, {}, "__index" } do
			w.ask(OWNER, "item", { target = "4", item = id })
			eq(w.answer(OWNER), false)
		end
		for _, target in { 4, {}, false, "", ("9"):rep(500) } do
			w.ask(OWNER, "kick", { target = target })
			eq(w.answer(OWNER), false)
		end
		for _, days in { 0, -1, 1.5, 0 / 0, 99999, "7" } do
			w.ask(OWNER, "ban", { target = "4", days = days })
			eq(w.answer(OWNER), false)
		end
		w.ask(OWNER, "bots", { on = "no" })
		w.ask(OWNER, "announce", { text = ("x"):rep(101) })
		w.ask(OWNER, "announce", { text = "   " })
		w.ask(OWNER, "announce", { text = "\255" })
		eq(w.answer(OWNER), false)
		eq(#w.done + #w.bans, 0) eq(next(w.kicked), nil) eq(w.match.botsEnabled, true)
	end)

	test("gifts reach the player, and an admin's run out", function()
		local w = boot(LIST)
		w.ask(ADMIN, "item", { target = "4", item = "hotdog" })
		eq(w.done[1][2], "hotdog")
		for _ = 1, 3 do
			w.ask(ADMIN, "coins", { target = "4", coins = 100000 })
		end
		eq(#w.done, 3) -- 250,000 an hour: the third 100,000 is refused
		eq(w.answer(ADMIN), false)
		for _ = 1, 3 do
			w.ask(OWNER, "coins", { target = "4", coins = 100000 })
		end
		eq(#w.done, 6)
	end)

	test("announcements are filtered, and one a minute", function()
		local w = boot(LIST)
		w.ask(ADMIN, "announce", { text = "a bad word" })
		eq(w.sent[1][1], "Alert") eq(w.sent[1][3], "a ### word") eq(w.sent[1][4], false)
		w.ask(ADMIN, "announce", { text = "again" })
		eq(w.answer(ADMIN), false)
	end)

	local function alerts(w)
		local n = 0
		for _, e in w.sent do
			n += if e[1] == "Alert" then 1 else 0
		end
		return n
	end
	test("the owner's alert reaches every server, filtered, and shows once in each", function()
		local w = boot(LIST)
		w.ask(OWNER, "alert", { text = "a bad update" })
		eq(w.answer(OWNER), true)
		eq(w.alert.text, "a ### update")
		eq(alerts(w), 1)
		local other = boot(LIST) -- another server hears it, twice
		table.clear(other.sent)
		other.hear({ Data = w.alert })
		other.hear({ Data = w.alert })
		eq(alerts(other), 1)
		eq(other.sent[1][3], "a ### update") eq(other.sent[1][4], true)
		for _, bad in { false, "text", {}, { id = 5, text = "x" }, { id = "a" }, { id = "a", text = ("x"):rep(401) } } do
			other.hear({ Data = bad })
		end
		eq(alerts(other), 1)
	end)

	test("an alert Roblox can't send isn't shown, and can be tried again at once", function()
		local w = boot(LIST)
		w.mute = true
		w.ask(OWNER, "alert", { text = "hello" })
		eq(w.answer(OWNER), false) eq(alerts(w), 0)
		w.mute = false
		w.ask(OWNER, "alert", { text = "hello" })
		eq(w.answer(OWNER), true) eq(alerts(w), 1)
	end)

	test("/lock turns newcomers away but not admins, until /unlock", function()
		local w = boot({ v = 1, admins = { ["2"] = { name = "User2", at = 1 }, ["6"] = { name = "User6", at = 1 } } })
		w.say(ADMIN, "/lock")
		eq(w.answer(ADMIN), true) eq(w.state(ADMIN).locked, true)
		w.added(w.join(5))
		eq(w.kicked[5] ~= nil, true)
		w.added(w.join(6))
		eq(w.kicked[6], nil)
		eq(w.kicked[GUEST], nil) -- people already here stay
		w.say(ADMIN, "/lock")
		eq(w.answer(ADMIN), false)
		w.say(ADMIN, "/unlock")
		w.added(w.join(7))
		eq(w.kicked[7], nil)
	end)

	test("/god, /ungod and /kill", function()
		local w = boot(LIST)
		w.say(ADMIN, "/god")
		eq(w[ADMIN]:GetAttribute("BR_God"), true) -- nobody named: yourself
		w.say(ADMIN, "/god 4")
		eq(w[GUEST]:GetAttribute("BR_God"), true)
		w.say(ADMIN, "/ungod 4")
		eq(w[GUEST]:GetAttribute("BR_God"), nil)
		w.say(OWNER, "/god")
		w.say(ADMIN, "/ungod 1")
		eq(w[OWNER]:GetAttribute("BR_God"), true)
		w.say(ADMIN, "/kill 4")
		eq(w[GUEST].humanoid.Health, 0)
		w.say(ADMIN, "/kill 4")
		eq(w.answer(ADMIN), false)
		w.say(ADMIN, "/kill")
		eq(w.answer(ADMIN), false) eq(w[ADMIN].humanoid.Health, 100)
		w.say(OWNER, "/unadmin 2") -- a removed admin loses it, in what the others are sent too
		eq(w[ADMIN]:GetAttribute("BR_God"), nil)
		for _, e in w.sent do
			if e[1] == "Admin_State" and e[3] then
				eq(e[3].players[2].god, false)
			end
		end
	end)

	test("mute silences only that player, holds when they come back, and unmute leaves Roblox's own silence", function()
		local w = boot(LIST)
		w.ask(ADMIN, "mute", { target = "4", on = true })
		eq(w.sources[1].CanSend, false) eq(w.sources[3].CanSend, true)
		local again = w.source(GUEST, true)
		w.sourceAdded(again)
		task.wait()
		eq(again.CanSend, false)
		w.ask(ADMIN, "mute", { target = "4", on = false })
		eq(w.sources[1].CanSend, true) eq(again.CanSend, true)
		eq(w.sources[2].CanSend, false)
		w.ask(ADMIN, "mute", { target = "4", on = true })
		w.ask(OWNER, "admin", { target = "4" })
		eq(w.sources[1].CanSend, true) -- admins aren't muted
	end)

	test("chat commands share the rate limit", function()
		local w = boot(LIST)
		w.limited = true
		w.say(OWNER, "/kick 4")
		eq(next(w.kicked), nil)
	end)

	suite("Match admin tools")
	-- The real server/Match with bodies, bomb and broadcasts stubbed out.
	local function matchWith(mode, sides, roster)
		local env = table.clone(r)
		local function load(path)
			return luau.load(fs.readFile("src/" .. path .. ".luau"), { environment = env, debugName = path })()
		end
		local function noop() end
		local cfg = load("shared/Config")
		local w = { log = {}, told = {}, humans = nil, spawned = 0, despawned = 0 }
		local function note(name)
			return function() table.insert(w.log, name) end
		end
		local shared = { Config = cfg, Net = { event = noop, unreliable = noop }, Rules = {
			MatchRules = require("../src/shared/Rules/MatchRules"), MapRules = {}, PressRules = {},
			StatsRules = require("../src/shared/Rules/StatsRules"), LateJoinRules = require("../src/shared/Rules/LateJoinRules"), SpawnRules = require("../src/shared/Rules/SpawnRules"),
		} }
		shared.Net.event = function(name)
			return { FireClient = function(_, player, text) table.insert(w.told, { name, player, text }) end }
		end
		local services = { ReplicatedStorage = { WaitForChild = function() return shared end },
			Teams = { FindFirstChild = function(_, name) return name end }, Players = { GetPlayers = function() return {} end } }
		env.game = { GetService = function(_, k) return services[k] end }
		env.workspace = { GetServerTimeNow = function() return 100 end }
		env.task = { spawn = function(fn, ...) fn(...) end, delay = function(_, fn, ...) fn(...) end, wait = noop, defer = noop }
		env.script = { Parent = {
			Combat = { clearAbilities = noop, cancelWindup = noop },
			Combatant = { new = function(id, name, player, side)
				return { id = id, name = name, player = player, side = side, detachVisuals = noop, resetCombatState = noop,
					isValid = function() return true end, position = noop, attach = function(c, model) c.model = model end,
					protect = function(c) c.protected = true end }
			end },
			Telemetry = { begin = note("begin"), finish = note("finish"), register = noop, roster = function(roster)
				w.humans = 0
				for _, c in roster do
					w.humans += if c.player then 1 else 0
				end
			end },
			Progress = { matchStart = note("start"), matchEnd = note("end"), joined = noop, left = function(player) w.left = player end },
			Bots = {
				spawn = function(_, side)
					w.spawned += 1
					return { id = "B" .. w.spawned, name = "Bot", side = side, position = noop, isValid = function() return true end, resetCombatState = noop, protect = noop, detachVisuals = noop }
				end,
				despawn = function() w.despawned += 1 end,
			},
		} }
		env.require = function(module) return module end
		local Match = load("server/Match")
		local m = setmetatable({
			mode = mode, botsEnabled = true, generation = 1, roster = {}, byPlayer = {}, acLast = {}, sideInfo = {},
			pitch = { teamSpawns = {
				Orange = { r.Vector3.new(-50, 0, -40), r.Vector3.new(-50, 0, 0), r.Vector3.new(-50, 0, 40) },
				Blue = { r.Vector3.new(50, 0, -40), r.Vector3.new(50, 0, 0), r.Vector3.new(50, 0, 40) },
			} },
			sitOut = {}, bomb = { reset = noop }, bombPart = { Position = r.Vector3.new(0, 0, 0) }, rules = shared.Rules.MatchRules.new(cfg.Match),
			botRespawnSeq = {}, botRespawnPending = {}, resetSlot = {},
			carrier = noop, endSkid = function(_, c) c.skidEnded = true end, _respawnAll = noop, _placeBombAtCentre = noop, _broadcast = noop,
			_broadcastBomb = noop, _teleport = noop, _returnPlayerToLobby = noop,
			_spawnPoint = function() return nil, nil end,
		}, Match)
		for i, side in roster do
			local human = side:sub(1, 1) ~= "-"
			side = side:gsub("^-", "")
			local c = { id = "C" .. i, name = "C" .. i, side = side, position = function() return r.Vector3.new(i, 0, 0) end, detachVisuals = noop, isValid = function() return true end, resetCombatState = noop, player = if human then { UserId = i, Parent = true } else nil }
			table.insert(m.roster, c)
			if c.player then
				m.byPlayer[c.player] = c
			end
		end
		m.rules:start(sides, 100)
		m.rules:update(1000)
		return m, w
	end

	test("restart: 0-0 and a new countdown for the same players, paying nothing", function()
		local m, w = matchWith("Team2", { "Orange", "Blue" }, { "Orange", "-Blue" })
		m.rules:goal("Orange", 1001)
		eq(m.rules.scores.Orange, 1)
		eq(m:restart(), true)
		eq(m.rules.state, "Countdown") eq(m.rules.scores.Orange, 0) eq(#m.roster, 2)
		eq(table.concat(w.log, ","), "finish,end,begin,start")
		m.rules.state = "Results"
		eq(m:restart(), false)
		m.rules.state = "Idle"
		eq(m:restart(), false)
	end)

	test("abort: the match ends and the roster is empty", function()
		local m = matchWith("Team2", { "Orange", "Blue" }, { "Orange", "-Blue" })
		local player = m.roster[1]
		eq(m:abort(), true)
		eq(m.rules.state, "Idle") eq(#m.roster, 0) eq(player.skidEnded, true)
		eq(m:abort(), false)
	end)

	test("bots off takes them out of the match; on again fills each team exactly", function()
		local m, w = matchWith("Team2", { "Orange", "Blue" }, { "Orange", "-Orange", "-Blue", "-Blue" })
		m:restart() -- so there are stats
		eq(#m.stats.order, 4)
		m:setBots(false)
		eq(#m.roster, 1) eq(w.despawned, 3) eq(#m.stats.order, 1)
		m:_backfill("Blue")
		eq(#m.roster, 1) eq(w.spawned, 0)
		m:setBots(true)
		eq(m:_sideCount("Orange"), 4) eq(m:_sideCount("Blue"), 4)
		m:_backfill("Blue") -- one too many is thrown away
		eq(m:_sideCount("Blue"), 4)
	end)

	-- A player standing in the lobby.
	local function newcomer(id, body)
		local attributes = {}
		local root = {}
		local character = {
			FindFirstChildOfClass = function() return { Health = 100 } end,
			FindFirstChild = function() return root end,
		}
		return {
			UserId = id, DisplayName = "New" .. id, Parent = true, Character = if body == false then nil else character,
			GetAttribute = function(_, k) return attributes[k] end,
			SetAttribute = function(_, k, v) attributes[k] = v end,
		}
	end
	local FULL = { "Orange", "-Orange", "-Orange", "-Orange", "-Blue", "-Blue", "-Blue", "-Blue" }

	test("joining late: a player takes a bot's place on the side with fewer players", function()
		local m, w = matchWith("Team2", { "Orange", "Blue" }, FULL)
		m:restart() -- so there are stats
		m.rules:update(1000)
		local gone = m.roster[8] -- Blue's furthest from the bomb
		local player = newcomer(50)
		eq(m:joinLate(player), true)
		local c = m.byPlayer[player]
		eq(c.side, "Blue") eq(player.Team, "Blue") eq(c.model, player.Character) eq(c.protected, true)
		eq(#m.roster, 8) eq(m:_sideCount("Blue"), 4) eq(table.find(m.roster, gone), nil)
		eq(w.despawned, 1) eq(w.humans, 2)
		eq(m.stats.rows[gone.id], nil) eq(m.stats.rows.P50.side, "Blue") eq(#m.stats.order, 8)
		eq(w.told[#w.told][2], player)
		eq(m:joinLate(player), false) -- already in
		eq(#m.roster, 8)
	end)

	test("joining late: the carrier is never the bot that goes", function()
		local m, w = matchWith("Team2", { "Orange", "Blue" }, FULL)
		local carrier = m.roster[8]
		m.carrier = function() return carrier end
		m.dropBomb = function() error("dropped the bomb") end
		eq(m:joinLate(newcomer(50)), true)
		eq(table.find(m.roster, carrier) ~= nil, true) eq(w.despawned, 1)
		local alone, w2 = matchWith("Team2", { "Orange", "Blue" }, { "Orange", "Orange", "Orange", "Orange", "Blue", "Blue", "Blue", "-Blue" })
		alone.carrier = function() return alone.roster[8] end
		eq(alone:joinLate(newcomer(50)), false) -- Blue's last bot has it: ask again in a moment
		eq(w2.despawned, 0) eq(#alone.roster, 8)
	end)

	test("joining late: eight players are never more than eight", function()
		local m = matchWith("Team2", { "Orange", "Blue" }, FULL)
		for id = 50, 56 do
			eq(m:joinLate(newcomer(id)), true, tostring(id))
		end
		eq(m:_sideCount("Orange"), 4) eq(m:_sideCount("Blue"), 4) eq(m:_humanCount(), 8)
		eq(m:joinLate(newcomer(57)), false)
		eq(#m.roster, 8)
	end)

	test("joining late: they arrive where nobody is standing", function()
		local m = matchWith("Team2", { "Orange", "Blue" }, FULL)
		for i, z in { -40, 0 } do -- two of Blue on their spawns, everyone else far off
			m.roster[4 + i].position = function() return r.Vector3.new(50, 0, z) end
		end
		m.roster[8].position = function() return r.Vector3.new(0, 0, 900) end -- the bot that goes
		local placed
		m._spawnPoint = function(_, _, index) placed = index end
		eq(m:joinLate(newcomer(50)), true)
		eq(placed, 3)
	end)

	test("joining late: with bots off they fill an empty slot", function()
		local m, w = matchWith("Team2", { "Orange", "Blue" }, { "Orange" })
		eq(m:joinLate(newcomer(50)), true)
		eq(m:_sideCount("Blue"), 1) eq(w.despawned, 0)
	end)

	test("joining late: not at the end, without a body, or after an admin sent them out", function()
		local m, w = matchWith("Team2", { "Orange", "Blue" }, FULL)
		eq(m:joinLate(newcomer(50, false)), false)
		local sent = newcomer(51)
		eq(m:joinLate(sent), true)
		m.sendToLobby(m, sent, nil, true)
		eq(m.byPlayer[sent], nil) eq(#m.roster, 8) -- a bot is back in the slot
		eq(w.left, sent) -- their rewards from this match are dropped
		eq(m:joinLate(sent), false)
		local again = newcomer(51) -- they left the server and came back
		eq(m:joinLate(again), false) eq(again:GetAttribute("BR_SitOut"), true)
		local afk = newcomer(52)
		eq(m:joinLate(afk), true)
		m:sendToLobby(afk) -- AFK: back once they move (Vote)
		eq(m:joinLate(afk), true)
		m.rules.pendingWinner = "Orange"
		eq(m:joinLate(newcomer(53)), false)
		m.rules.pendingWinner = nil
		m.rules.suddenDeath = true
		eq(m:joinLate(newcomer(53)), false)
		m.rules.suddenDeath = false
		m.rules.state = "Results"
		eq(m:joinLate(newcomer(53)), false)
		eq(#m.roster, 8)
	end)

	test("bots off in a free-for-all removes their sides", function()
		local m = matchWith("FFA", { "C1", "C2" }, { "C1", "-C2" })
		m:setBots(false)
		eq(#m.rules.sides, 1) eq(m.rules.sides[1], "C1")
	end)
end
