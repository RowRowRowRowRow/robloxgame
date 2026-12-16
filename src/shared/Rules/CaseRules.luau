--!strict
-- Hammer cases (Config.Progress.Cases): what is inside, the exact odds, and opening one. Pure: random
-- numbers in [0, 1) are passed in. The odds shown to players come from contents(), the same table
-- roll() uses, and never depend on the player: no pity, no boosts (docs/systems/cases.md).

local CaseRules = {}

export type Tier = { title: string, chance: number, each: number, refund: number, ids: { string } }
export type Result = { id: string, rarity: string, new: boolean, coins: number } -- coins: the duplicate payout

-- The tiers a case holds, lowest first, with percentages. `titles` is the rarity order.
function CaseRules.contents(cfg: any, titles: { string }, kind: string): { Tier }
	local case = cfg.Cases[kind]
	local tiers: { Tier } = {}
	for _, title in titles do
		local chance = case.odds[title]
		if chance and chance > 0 then
			local ids = {}
			for _, id in cfg.SkinOrder do
				local item = cfg.Items[id]
				if item.case and item.rarity == title then
					table.insert(ids, id)
				end
			end
			assert(#ids > 0, "No hammer for case rarity " .. title)
			table.insert(tiers, { title = title, chance = chance, each = chance / #ids, refund = case.refund[title], ids = ids })
		end
	end
	return tiers
end

-- One draw: `a` picks the rarity, `b` the hammer evenly within it.
function CaseRules.roll(tiers: { Tier }, a: number, b: number): (string, Tier)
	local total = 0
	for _, tier in tiers do
		total += tier.chance
	end
	local at = a * total
	local picked = tiers[#tiers]
	for _, tier in tiers do
		if at < tier.chance then
			picked = tier
			break
		end
		at -= tier.chance
	end
	return picked.ids[math.min(#picked.ids, math.floor(b * #picked.ids) + 1)], picked
end

-- What opening would use or lack. pay: "free" or "coins" (hammer case), "credit" (a bought premium case).
-- restricted: true or nil (unknown) blocks every paid roll; earned cases always open.
function CaseRules.check(cfg: any, p: any, kind: string, pay: string, count: number, restricted: boolean?): (boolean, string?)
	local case = cfg.Cases[kind]
	if type(case) ~= "table" or (count ~= 1 and count ~= cfg.Cases.Bulk) then
		return false, "unknown"
	end
	if pay == "credit" then
		if kind ~= "premium" or count ~= 1 then
			return false, "unknown"
		end
		return p.cases.premium >= 1, if p.cases.premium >= 1 then nil else "changed"
	elseif kind ~= "hammer" then
		return false, "unknown"
	elseif pay == "free" then
		if count ~= 1 then
			return false, "unknown"
		end
		return p.cases.free >= 1, if p.cases.free >= 1 then nil else "changed"
	elseif pay == "coins" then
		if restricted ~= false then
			return false, "restricted"
		end
		local ok = p.coins >= case.price * count
		return ok, if ok then nil else "coins"
	end
	return false, "unknown"
end

-- Take the cost and give the hammers in one step (no yields, so one save holds both or neither).
function CaseRules.open(cfg: any, titles: { string }, p: any, kind: string, pay: string, count: number, restricted: boolean?, random: () -> number): ({ Result }?, string?)
	local ok, why = CaseRules.check(cfg, p, kind, pay, count, restricted)
	if not ok then
		return nil, why
	end
	local tiers = CaseRules.contents(cfg, titles, kind)
	if pay == "coins" then
		p.coins -= cfg.Cases[kind].price * count
	elseif pay == "free" then
		p.cases.free -= 1
	else
		p.cases.premium -= 1
	end
	local results: { Result } = {}
	for _ = 1, count do
		local id, tier = CaseRules.roll(tiers, random(), random())
		local new = not p.owned[id]
		local coins = if new then 0 else tier.refund
		p.owned[id] = true
		p.coins += coins
		table.insert(results, { id = id, rarity = tier.title, new = new, coins = coins })
	end
	return results, nil
end

-- A percentage for display: up to four decimals, no trailing zeros ("4.5714%", "32%").
function CaseRules.percent(n: number): string
	local s = string.format("%.4f", n):gsub("0+$", ""):gsub("%.$", "")
	return s .. "%"
end

return CaseRules
