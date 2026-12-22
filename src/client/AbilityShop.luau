--!strict
-- The abilities as data: one Card per ability, sorted by coin price (cheapest first, Config order
-- breaking ties). AbilityShopCodex draws the grid (chosen 2026-12-18 over a Claude variant; comparison
-- shot in art/ui/ability-shop/) and AbilityDetail the page a tile opens, where buying happens.
--
-- The skin is a module with one function:
--   build(content: ScrollingFrame, cards: { Card }, opts: Opts) -> number
-- It fills `content` (already cleared, full panel width, scrolls on Y) and returns the canvas height.
-- Each tile is a frame named after its ability, holding a button named "Main" that calls opts.open(id).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local ProgressUi = require(script.Parent.ProgressUi)
local Icons = require(script.Parent.Icons)

local ProgressRemote = Net.event("Progress_Request")
local items: { [string]: any } = Config.Progress.Items

-- "short": for sale, but not enough coins yet. "source": never sold; label says where it comes from.
export type Status = "loading" | "equipped" | "owned" | "buy" | "short" | "source"

export type Card = {
	id: string,
	name: string, -- full name ("Launch Pad")
	short: string, -- tile name ("Pad")
	role: string, -- "MOVE", "CONTROL"...
	detail: string, -- two or three sentences for its page
	icon: string, -- rbxassetid
	price: number, -- 0 = free / starter
	status: Status,
	label: string, -- the status in words: "EQUIPPED", "OWNED", "1,500", "DAY 7"...
	coinsShort: number, -- coins still needed (status "short")
}

export type Opts = {
	narrow: boolean, -- panel under 444 px wide (phones)
	width: number, -- content width in px
	open: (id: string) -> (),
}

local AbilityShop = {}

-- Ability ids by price, cheapest first; ties keep Config.Progress.AbilityOrder.
function AbilityShop.order(): { string }
	local order = Config.Progress.AbilityOrder
	local rank = {}
	for i, id in order do
		rank[id] = i
	end
	local ids = table.clone(order)
	table.sort(ids, function(a, b)
		local pa, pb = items[a].price or 0, items[b].price or 0
		if pa ~= pb then
			return pa < pb
		end
		return rank[a] < rank[b]
	end)
	return ids
end

function AbilityShop.card(id: string): Card
	local item, st = items[id], ProgressUi.state
	local card: Card = {
		id = id,
		name = item.name,
		short = item.tile or item.name,
		role = item.role,
		detail = item.detail,
		icon = Icons.ids[id] or Icons.ids.dash,
		price = item.price or 0,
		status = "loading",
		label = "...",
		coinsShort = 0,
	}
	if not st or not st.loaded then
		return card
	elseif st.owned[id] and st.active == id then
		card.status, card.label = "equipped", "EQUIPPED"
	elseif st.owned[id] then
		card.status, card.label = "owned", "OWNED"
	elseif item.source then
		card.status, card.label = "source", item.source
	elseif item.price then
		card.status, card.label = "buy", ProgressUi.format(item.price)
		if st.coins < item.price then
			card.status, card.coinsShort = "short", item.price - st.coins
		end
	end
	return card
end

function AbilityShop.cards(): { Card }
	local out = {}
	for i, id in AbilityShop.order() do
		out[i] = AbilityShop.card(id)
	end
	return out
end

-- All the client may ask for. The server checks the price and ownership and answers with a snapshot.
function AbilityShop.request(action: "buy" | "equip", id: string)
	ProgressRemote:FireServer(action, id)
end

-- The skin MenuUi draws with.
function AbilityShop.skin(): any
	return require(script.Parent.AbilityShopCodex) :: any
end

return AbilityShop
