-- Hammer cases: the odds, opening, free cases and bought premium credits (Rules/CaseRules, ProgressRules).
local r = require("@lune/roblox")
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Cases = require("../src/shared/Rules/CaseRules")
local Progress = require("../src/shared/Rules/ProgressRules")

return function(suite, test, eq, near)
	suite("Hammer cases")
	local config = luau.load(fs.readFile("src/shared/Config.luau"), { environment = table.clone(r) })()
	local cfg = table.clone(config.Progress)
	cfg.Cases = table.clone(cfg.Cases)
	cfg.Cases.premium = table.clone(cfg.Cases.premium)
	cfg.Cases.premium.productId = 77
	local titles = {}
	for i, tier in config.HammerSkins.Rarities do
		titles[i] = tier.title
	end
	local function seeded(seed)
		return function()
			seed = (seed * 48271) % 2147483647
			return seed / 2147483647
		end
	end
	local function fresh(coins)
		local p = Progress.new(cfg)
		p.coins = coins or 0
		return p
	end
	local function open(p, kind, pay, count, restricted, random)
		return Cases.open(cfg, titles, p, kind, pay, count or 1, restricted, random or seeded(5))
	end

	test("odds add up to exactly 100, per hammer too, and only case hammers are inside", function()
		for _, kind in { "hammer", "premium" } do
			local total, each, seen = 0, 0, {}
			for _, tier in Cases.contents(cfg, titles, kind) do
				total += tier.chance
				for _, id in tier.ids do
					each += tier.each
					seen[id] = true
					eq(cfg.Items[id].rarity, tier.title)
				end
				eq(tier.refund > 0, true)
			end
			eq(total, 100)
			near(each, 100)
			for _, id in { "classic", "corebreaker", "skipper", "victorylap", "blink" } do
				eq(seen[id], nil, id)
			end
			eq(seen.hotdog and seen.coil and seen.kiln, true)
			for _, id in { "ember", "frost", "thunder" } do -- taken out of the game 2026-12-23
				eq(seen[id] or cfg.Items[id], nil, id)
			end
			eq(seen.rivet == nil, kind == "premium")
			-- Every rarity in the odds is a real one (a typo would silently vanish from the sum above).
			for title in cfg.Cases[kind].odds do
				eq(table.find(titles, title) ~= nil, true, title)
			end
		end
	end)

	test("a large sample matches the advertised odds, per rarity and per hammer", function()
		for _, kind in { "hammer", "premium" } do
			local tiers, random, n = Cases.contents(cfg, titles, kind), seeded(11), 200000
			local byTier, byId = {}, {}
			for _ = 1, n do
				local id, tier = Cases.roll(tiers, random(), random())
				byTier[tier.title] = (byTier[tier.title] or 0) + 1
				byId[id] = (byId[id] or 0) + 1
			end
			for _, tier in tiers do
				eq(math.abs(byTier[tier.title] / n * 100 - tier.chance) < 0.5, true, tier.title)
				for _, id in tier.ids do
					eq(math.abs(byId[id] / n * 100 - tier.each) < 0.4, true, id)
				end
			end
		end
	end)

	test("the edges of the random range stay inside the case", function()
		local tiers = Cases.contents(cfg, titles, "hammer")
		eq(select(2, Cases.roll(tiers, 0, 0)).title, "Common")
		eq(select(2, Cases.roll(tiers, 0.5, 0)).title, "Rare")
		local id, tier = Cases.roll(tiers, 1 - 1e-12, 1 - 1e-12)
		eq(tier.title, "Legendary")
		eq(id, tier.ids[#tier.ids])
	end)

	test("coins: pays the price once, gives the hammer, and short players keep everything", function()
		local p = fresh(250)
		local got = open(p, "hammer", "coins", 1, false)
		eq(#got, 1)
		eq(got[1].new, true)
		eq(p.owned[got[1].id], true)
		eq(p.coins, 0)
		eq(p.cases.free, 3)
		p = fresh(249)
		local none, why = open(p, "hammer", "coins", 1, false)
		eq(none, nil)
		eq(why, "coins")
		eq(p.coins, 249)
	end)

	test("a duplicate pays its coins, and never a case", function()
		for _, tier in Cases.contents(cfg, titles, "hammer") do
			eq(tier.refund < cfg.Cases.hammer.price, true, tier.title)
			local p = fresh(250)
			for id in cfg.Items do
				p.owned[id] = true
			end
			local a = if tier.title == "Common" then 0 elseif tier.title == "Rare" then 0.6 elseif tier.title == "Epic" then 0.9 else 0.99
			local got = open(p, "hammer", "coins", 1, false, function() return a end)
			eq(got[1].rarity, tier.title)
			eq(got[1].new, false)
			eq(got[1].coins, tier.refund)
			eq(p.coins, tier.refund)
			eq(p.cases.free, 3)
			eq(p.cases.premium, 0)
		end
	end)

	test("cases open one at a time: no open 5", function()
		local p = fresh(1e6)
		eq(open(p, "hammer", "coins", 5, false), nil)
		eq(p.coins, 1e6)
		for _, bad in { 0, 2, 5, -1, 0.5, 1e9, 0 / 0, math.huge } do
			local rich = fresh(1e6)
			eq(open(rich, "hammer", "coins", bad, false), nil)
			eq(rich.coins, 1e6)
		end
	end)

	test("restricted and unknown players can't pay coins, but earned cases open", function()
		for _, restricted in { true, "unknown" } do
			local flag = if restricted == true then true else nil
			local p = fresh(1000)
			local _, why = open(p, "hammer", "coins", 1, flag)
			eq(why, "restricted")
			eq(p.coins, 1000)
			eq(#open(p, "hammer", "free", 1, flag), 1)
			eq(p.cases.free, 2)
		end
	end)

	test("free and credit only open what they should, never five, never below zero", function()
		local p = fresh(1000)
		p.cases.free = 0
		eq(select(2, open(p, "hammer", "free", 1, false)), "changed")
		p.cases.free = 9
		eq(open(p, "hammer", "free", 5, false), nil)
		eq(open(p, "premium", "free", 1, false), nil)
		eq(open(p, "premium", "coins", 1, false), nil)
		eq(select(2, open(p, "premium", "credit", 1, false)), "changed")
		eq(open(p, "nope", "coins", 1, false), nil)
		eq(open(p, "Bulk", "coins", 1, false), nil)
		p.cases.premium = 1
		eq(open(p, "hammer", "credit", 1, false), nil)
		local got = open(p, "premium", "credit", 1, true)
		eq(got[1].rarity ~= "Common", true)
		eq(p.cases.premium, 0)
		eq(p.cases.free, 9)
		eq(p.coins, 1000)
	end)

	test("every profile gets the starting cases once; saved counts survive, bad ones don't", function()
		eq(Progress.normalize(cfg, { coins = 5 }).cases.free, 3)
		local p = fresh()
		p.cases.free, p.cases.premium = 0, 2
		local back = Progress.normalize(cfg, p)
		eq(back.cases.free, 0)
		eq(back.cases.premium, 2)
		for _, bad in { -4, 0 / 0, math.huge, "9", {} } do
			local clean = Progress.normalize(cfg, { cases = { free = bad, premium = bad } })
			eq(clean.cases.free, 0)
			eq(clean.cases.premium, 0)
		end
	end)

	local function summary(over)
		local s = { friends = 0, finished = true, won = false, kos = 0, steals = 0, blocks = 0, goals = 0,
			relays = 0, assists = 0, pickups = 0, slamKos = 0, botKos = 0 }
		for k, v in over or {} do
			s[k] = v
		end
		return s
	end

	test("levels and a full set of daily quests earn free cases, quests once a day", function()
		local p = fresh()
		Progress.rollDay(cfg, p, 10, 1)
		p.cases.free = 0
		for _, q in p.daily.quests do
			q.progress, q.target, q.done, q.coins, q.xp = 1, 1, true, 0, 0
		end
		for i = 1, #p.daily.quests - 1 do
			eq((Progress.claimQuest(cfg, p, i)), true)
		end
		eq(p.daily.casePaid, false)
		eq(p.cases.free, 0)
		eq((Progress.claimQuest(cfg, p, #p.daily.quests)), true)
		eq(p.cases.free, cfg.Cases.FreePerQuests)
		eq(p.daily.casePaid, true)
		p.xp = cfg.FirstLevelXp - 1
		local report = Progress.applyMatch(cfg, p, summary(), 10, 1)
		assert(#report.rewards > 0 and report.levelAfter <= cfg.Cases.FreeLevelMax)
		eq(report.cases, #report.rewards)
		eq(Progress.normalize(cfg, p).daily.casePaid, true)
		Progress.rollDay(cfg, p, 11, 1)
		eq(p.daily.casePaid, false)
	end)

	test("a level gives a case up to FreeLevelMax, then coins only", function()
		local p = fresh()
		p.cases.free, p.xp, p.coins = 0, 0, 0
		local last = cfg.Cases.FreeLevelMax
		local need = 0
		for lv = 1, last + 1 do
			need += Progress.xpToNext(cfg, lv)
		end
		Progress.rollDay(cfg, p, 10, 1)
		local q = p.daily.quests[1]
		q.done, q.claimed, q.coins, q.xp = true, false, 0, need -- one claim crosses every level up to last + 2
		local ok, rewards = Progress.claimQuest(cfg, p, 1)
		eq(ok, true)
		eq((Progress.level(cfg, p.xp)), last + 2)
		eq(#(rewards :: any), last + 1)
		eq(p.cases.free, last - 1) -- levels 2 to last
		local coins = 0
		for lv = 2, last + 2 do
			coins += (Progress.levelReward(cfg, lv))
		end
		eq(p.coins, coins)
	end)

	test("level styles start at 1, rise, and each has its own font", function()
		local list, fonts = config.LevelStyles, {}
		eq(list[1].at, 1)
		for i, style in list do
			assert(i == 1 or style.at > list[i - 1].at)
			eq(Progress.milestone(list, style.at), i)
			eq(Progress.milestone(list, style.at - 1), math.max(1, i - 1))
			assert(not fonts[tostring(style.font)])
			fonts[tostring(style.font)] = true
		end
		eq(Progress.milestone(list, 9999), #list)
	end)

	test("a Robux Exclusive listing grants its item once and never clashes with another product", function()
		local shop = table.clone(cfg)
		shop.ItemProducts = { { item = "skipper", productId = 501 } }
		shop.Items = table.clone(cfg.Items)
		shop.Items.skipper = { kind = "skin", name = "Rink Captain", rarity = "Exclusive" }
		local p = fresh()
		eq(Progress.itemPack(shop, 501).item, "skipper")
		eq(Progress.depositPurchase(shop, p, 501, "rink-1"), true)
		eq(p.owned.skipper, true)
		eq(p.coins, 0)
		eq(Progress.depositPurchase(shop, p, 501, "rink-1"), false)
		eq(Progress.depositPurchase(shop, p, 501, "rink-2"), true) -- a repeat purchase still clears its receipt
		for _, bad in { 0, -1, 0.5, "501" } do
			eq(Progress.itemPack(shop, bad), nil)
		end
		shop.ItemProducts = { { item = "nothing", productId = 502 } }
		eq(Progress.itemPack(shop, 502), nil)
		-- One id in two catalogues grants nothing at all.
		shop.ItemProducts = { { item = "skipper", productId = 77 } } -- the premium case's id
		eq(Progress.itemPack(shop, 77), nil)
		eq(Progress.casePack(shop, 77), false)
		eq(Progress.depositPurchase(shop, fresh(), 77, "case-1"), false)
		local coinId = cfg.CoinPacks[1].productId
		shop.ItemProducts = { { item = "skipper", productId = coinId } }
		eq(Progress.itemPack(shop, coinId), nil)
		eq(Progress.coinPack(shop, coinId), nil)
		eq(Progress.depositPurchase(shop, fresh(), coinId, "coin-1"), false)
		shop.ItemProducts = { { item = "skipper", productId = 501 }, { item = "skipper", productId = 501 } }
		eq(Progress.itemPack(shop, 501), nil)
	end)

	test("a premium purchase saves one credit, once, and the two catalogues never mix", function()
		local p = fresh()
		eq(Progress.depositPurchase(cfg, p, 77, "buy-1"), true)
		eq(p.cases.premium, 1)
		eq(p.coins, 0)
		eq(Progress.depositPurchase(cfg, p, 77, "buy-1"), false)
		eq(p.cases.premium, 1)
		eq(Progress.depositPurchase(cfg, Progress.normalize(cfg, p), 77, "buy-1"), false)
		eq(Progress.depositPurchase(cfg, p, 78, "buy-2"), false)
		local off = table.clone(cfg)
		off.Cases = table.clone(cfg.Cases)
		off.Cases.premium = table.clone(cfg.Cases.premium)
		for _, bad in { 0, -1, 0.5 } do
			off.Cases.premium.productId = bad
			eq(Progress.casePack(off, bad), false)
		end
		-- The same id in both catalogues sells neither.
		off.Cases.premium.productId = cfg.CoinPacks[1].productId
		eq(Progress.casePack(off, cfg.CoinPacks[1].productId), false)
		eq(Progress.coinPack(off, cfg.CoinPacks[1].productId), nil)
	end)

	test("the shipped product ids are distinct", function()
		local seen = {}
		for _, pack in config.Progress.CoinPacks do
			eq(seen[pack.productId], nil)
			seen[pack.productId] = true
		end
		eq(seen[config.Progress.Cases.premium.productId], nil)
	end)

	test("percentages read cleanly", function()
		eq(Cases.percent(50), "50%")
		eq(Cases.percent(12.5), "12.5%")
		eq(Cases.percent(32 / 7), "4.5714%")
		eq(Cases.percent(100), "100%")
	end)
end
