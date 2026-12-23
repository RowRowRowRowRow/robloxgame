-- The real server/Progress against a fake DataStore that can stall or fail mid-write: a premium case paid
-- with Robux must be granted exactly once, and what happens during the write must survive it.
local r = require("@lune/roblox")
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local task = require("@lune/task")

return function(suite, test, eq)
	suite("Case purchases on the server")
	local function boot(restricted)
		local env = table.clone(r)
		local w = { sent = {}, records = {}, mode = "ok", policy = restricted }
		local function load(path)
			return luau.load(fs.readFile("src/" .. path .. ".luau"), { environment = env, debugName = path })()
		end
		local cfg = load("shared/Config")
		cfg.Progress.Cases.premium.productId = 77
		cfg.Progress.UnlockAll = {}
		local function rules(name)
			return require("../src/shared/Rules/" .. name)
		end
		local net = { event = function(name)
			return { FireClient = function(_, _, ...) table.insert(w.sent, { name, ... }) end }
		end }
		local shared = { Config = cfg, Net = net, Rules = {
			CaseRules = rules("CaseRules"), ProgressRules = rules("ProgressRules"),
			SettingsRules = rules("SettingsRules"), RelayRules = rules("RelayRules") } }
		local player = { UserId = 9, Parent = true, SetAttribute = function() end, GetAttribute = function() end }
		local leaving
		local quiet = { Connect = function() end }
		local store = { UpdateAsync = function(_, key, change)
			local new = change(w.records[key])
			if w.mode == "stall" then
				repeat task.wait() until w.mode ~= "stall"
			end
			if w.mode == "fail" then
				error("write failed")
			end
			if new then
				w.records[key] = new
			end
			if w.mode == "timeout" then -- committed, but the caller is told it failed
				error("timed out")
			end
			return new
		end }
		local services = {
			DataStoreService = { GetDataStore = function() return store end },
			HttpService = { GenerateGUID = function() return tostring(math.random()) end },
			MarketplaceService = { PromptGamePassPurchaseFinished = quiet, UserOwnsGamePassAsync = function() return false end },
			PolicyService = { GetPolicyInfoForPlayerAsync = function()
				if w.policy == nil then
					error("no policy")
				end
				return { ArePaidRandomItemsRestricted = w.policy }
			end },
			Players = { PlayerAdded = quiet, PlayerRemoving = { Connect = function(_, fn) leaving = fn end },
				GetPlayers = function() return { player } end,
				GetPlayerByUserId = function(_, id) return if id == 9 and player.Parent then player else nil end },
			ReplicatedStorage = { WaitForChild = function() return shared end },
		}
		env.game = { GetService = function(_, name) return services[name] end, BindToClose = function() end }
		env.workspace = { GetServerTimeNow = function() return os.time() end }
		env.script = { Parent = { PromoCodes = {}, PlayerStats = { setLevel = function() end, add = function() end } } }
		env.require = function(m) return m end
		env.task, env.warn = task, function() end
		env.Random = { new = function() return { NextNumber = function() return math.random() end } end }
		env.Enum = setmetatable({ ProductPurchaseDecision = { NotProcessedYet = "retry", PurchaseGranted = "granted" } },
			{ __index = function(_, k) return r.Enum[k] end })
		w.progress = load("server/Progress")
		w.progress.start()
		task.wait(0.1)
		w.player = player
		w.saved = function() return w.records.u_9.profile end
		w.state = function()
			for i = #w.sent, 1, -1 do
				if w.sent[i][1] == "Progress_State" then
					return w.sent[i][2]
				end
			end
			return nil
		end
		w.results = function()
			local n = 0
			for _, e in w.sent do
				n += if e[1] == "Case_Result" and e[4] then 1 else 0
			end
			return n
		end
		w.buy = function(id) return w.progress.processReceipt({ PlayerId = 9, ProductId = 77, PurchaseId = id }) end
		w.leave = function() player.Parent = nil leaving(player) end
		return w
	end

	test("a bought premium case is saved, opens itself once, and a replayed receipt adds nothing", function()
		local w = boot(false)
		eq(w.buy("a"), "granted")
		task.wait(0.1)
		eq(w.results(), 1)
		eq(w.state().cases.premium, 0)
		eq(w.saved().cases.premium, 0)
		eq(w.buy("a"), "granted")
		task.wait(0.1)
		eq(w.results(), 1)
		eq(w.state().cases.premium, 0)
	end)

	test("bought during a match: the credit waits, then opens without paying again", function()
		local w = boot(false)
		w.progress.canOpenCase = function() return false end
		eq(w.buy("a"), "granted")
		task.wait(0.1)
		eq(w.results(), 0)
		eq(w.saved().cases.premium, 1)
		w.progress.canOpenCase = function() return true end
		w.progress.openCase(w.player, "premium", "credit", 1)
		task.wait(0.1)
		eq(w.results(), 1)
		eq(w.saved().cases.premium, 0)
	end)

	test("a failed or timed-out write is retried to exactly one credit", function()
		for _, mode in { "fail", "timeout" } do
			local w = boot(false)
			w.progress.canOpenCase = function() return false end
			w.mode = mode
			eq(w.buy("a"), "retry", mode)
			eq(w.state().cases.premium, 0, mode)
			w.mode = "ok"
			eq(w.buy("a"), "granted", mode)
			task.wait(0.1)
			eq(w.state().cases.premium, 1, mode)
			eq(w.saved().cases.premium, 1, mode)
			eq(#w.saved().receipts, 1, mode)
		end
	end)

	test("opening other cases while the purchase is being written loses nothing", function()
		local w = boot(false)
		w.progress.canOpenCase = function() return false end
		eq(w.buy("a"), "granted")
		w.mode = "stall"
		local second
		task.spawn(function() second = w.buy("b") end)
		task.wait(0.05)
		w.progress.canOpenCase = function() return true end
		w.progress.openCase(w.player, "premium", "credit", 1) -- spends the first credit mid-write
		w.progress.openCase(w.player, "hammer", "free", 1)
		w.progress.canOpenCase = function() return false end
		w.mode = "ok"
		task.wait(0.2)
		eq(second, "granted")
		eq(w.state().cases.premium, 1)
		eq(w.state().cases.free, 2)
		eq(w.saved().cases.premium, 1)
		eq(w.saved().cases.free, 2)
		eq(w.results(), 2)
	end)

	test("leaving mid-purchase never grants without saving", function()
		local w = boot(false)
		w.mode = "stall"
		local got
		task.spawn(function() got = w.buy("a") end)
		task.wait(0.05)
		task.spawn(w.leave)
		w.mode = "ok"
		task.wait(0.4)
		-- Roblox asks again until granted: either answer is safe as long as the record agrees.
		eq(got == "retry" or w.saved().cases.premium == 1, true)
		eq(w.saved().cases.premium <= 1, true)
		eq(#w.saved().receipts, w.saved().cases.premium)
	end)

	test("nothing is spent while saving is broken, during a match, or by restricted players", function()
		local w = boot(false)
		w.mode = "fail"
		w.progress.openCase(w.player, "hammer", "free", 1) -- allowed: the failure isn't known yet
		task.wait(0.05)
		local before = w.results()
		w.progress.openCase(w.player, "hammer", "free", 1)
		eq(w.results(), before)
		w = boot(false)
		w.progress.canOpenCase = function() return false end
		w.progress.openCase(w.player, "hammer", "free", 1)
		eq(w.results(), 0)
		for _, policy in { true, "unknown" } do
			w = boot(if policy == true then true else nil)
			eq(w.state().cases.paid, false)
			w.progress.openCase(w.player, "hammer", "coins", 1)
			eq(w.results(), 0)
			w.progress.openCase(w.player, "hammer", "free", 1)
			eq(w.results(), 1)
		end
		eq(boot(false).state().cases.paid, true)
	end)

	test("the tutorial: offered once, paid once, and both are saved together", function()
		local w = boot(false)
		eq(w.progress.isNew(w.player), true)
		eq(w.state().newcomer, true)
		w.progress.tutorialOffered(w.player)
		task.wait(0.1)
		eq(w.saved().tutorialOffered, true)
		eq(w.progress.isNew(w.player), true) -- the popup is still up
		eq(w.progress.tutorialOver(w.player, true), 250)
		eq(w.progress.tutorialOver(w.player, true), 0)
		task.wait(0.1)
		eq(w.saved().coins, 250)
		eq(w.saved().tutorial, true)
		eq(w.state().newcomer, false)

		w = boot(false)
		w.progress.tutorialOffered(w.player)
		eq(w.progress.tutorialOver(w.player, false), 0) -- skipped
		eq(w.progress.tutorialOver(w.player, true), 0) -- and it can't be finished after that
		task.wait(0.1)
		eq(w.saved().coins, 0)
		eq(w.progress.isNew(w.player), false)
	end)

	test("an admin's gift is saved, and refused while nothing can be saved", function()
		local w = boot(false)
		local before = w.saved().coins
		eq(w.progress.give(w.player, 500, nil), true)
		eq(w.progress.give(w.player, nil, "hotdog"), true)
		task.wait(0.1)
		eq(w.saved().coins, before + 500)
		eq(w.saved().owned.hotdog, true)
		eq(w.progress.give(w.player, nil, "hotdog"), false) -- already theirs
		for _, bad in { 0, -5, 1.5, 0 / 0, math.huge, 1e12 } do
			eq(w.progress.give(w.player, bad, nil), false, tostring(bad))
		end
		eq(w.progress.give(w.player, nil, "nope"), false)
		w.mode = "fail"
		eq(w.progress.give(w.player, 1, nil), true) -- the write that finds out
		task.wait(0.1)
		eq(w.progress.give(w.player, 1000, nil), false)
		eq(w.progress.give(w.player, nil, "melon"), false)
		eq(w.progress.info(w.player).coins, before + 501)
		eq(w.progress.give({ UserId = 77 }, 5, nil), false) -- no session
	end)
end
