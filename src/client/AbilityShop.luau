--!strict
-- The abilities page as data: one Card per ability, sorted by coin price (cheapest first, Config
-- order breaking ties), with the action each card's button runs. AbilityShopCodex draws it (chosen
-- 2026-12-18 over a Claude variant; comparison shot in art/ui/ability-shop/).
--
-- The skin is a module with one function:
--   build(content: ScrollingFrame, cards: { Card }, opts: Opts) -> number
-- It fills `content` (already cleared, full panel width, scrolls on Y) and returns the canvas height.
-- It must not touch remotes: every button calls card.run (nil = not pressable) or card.try.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local ProgressUi = require(script.Parent.ProgressUi)
local CaseUi = require(script.Parent.CaseUi)
local Icons = require(script.Parent.Icons)

local ProgressRemote = Net.event("Progress_Request")

export type Status = "loading" | "equipped" | "owned" | "pick" | "buy" | "short" | "source"

export type Card = {
	id: string,
	name: string, -- full name ("Launch Pad")
	short: string, -- tile name ("Pad")
	blurb: string,
	icon: string, -- rbxassetid
	price: number, -- 0 = free / starter
	status: Status,
	label: string, -- what the main button says: "EQUIPPED", "EQUIP", "FREE PICK", "1,500", "DAY 7"...
	trial: boolean, -- free to try today (not owned)
	onTrial: boolean, -- trial and currently equipped
	coinsShort: number, -- coins still needed (status "short")
	run: (() -> ())?, -- main button; nil = not pressable
	try: (() -> ())?, -- TRY button for a trial; nil when none
}

export type Opts = {
	narrow: boolean, -- panel under 444 px wide (phones)
	width: number, -- content width in px
	coins: number,
	pickLevel: number?, -- set when a free pick is waiting
}

local AbilityShop = {}

-- Ability ids by price, cheapest first; ties keep Config.Progress.AbilityOrder.
function AbilityShop.order(): { string }
	local items, order = Config.Progress.Items, Config.Progress.AbilityOrder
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

function AbilityShop.cards(): ({ Card }, { coins: number, pickLevel: number? })
	local st = ProgressUi.state
	local loaded = st ~= nil and st.loaded == true
	local out: { Card } = {}
	for _, id in AbilityShop.order() do
		local item = Config.Progress.Items[id]
		local owned = loaded and st.owned and st.owned[id] == true
		local trial = loaded and st.trial == id and not owned
		local current = loaded and st.active == id
		local card: Card = {
			id = id,
			name = item.name,
			short = item.tile or item.name,
			blurb = if trial then (if current then "On trial today" else "Free to try today") else item.blurb,
			icon = Icons.ids[id] or Icons.ids.dash,
			price = item.price or 0,
			status = "loading",
			label = "...",
			trial = trial,
			onTrial = trial and current,
			coinsShort = 0,
		}
		if loaded then
			if trial and not current then
				card.try = function()
					ProgressRemote:FireServer("equip", id)
				end
			end
			if current and owned then
				card.status, card.label = "equipped", "EQUIPPED"
			elseif owned then
				card.status, card.label = "owned", "EQUIP"
				card.run = function()
					ProgressRemote:FireServer("equip", id)
				end
			elseif st.canPick then
				card.status, card.label = "pick", if current then "KEEP FREE" else "FREE PICK"
				card.run = function()
					ProgressRemote:FireServer("pick", id)
				end
			elseif item.source then
				card.status, card.label = "source", item.source
			elseif item.price then
				local short = item.price - st.coins
				card.label = ProgressUi.format(item.price)
				if short > 0 then
					card.status, card.coinsShort = "short", short
					card.run = function()
						CaseUi.needCoins(short, true)
					end
				else
					card.status = "buy"
					card.run = function()
						ProgressRemote:FireServer("buy", id)
					end
				end
			end
		end
		table.insert(out, card)
	end
	return out, { coins = if loaded then st.coins else 0, pickLevel = if loaded and st.canPick then st.pickLevel else nil }
end

-- The skin MenuUi draws with.
function AbilityShop.skin(): any
	return require(script.Parent.AbilityShopCodex) :: any
end

return AbilityShop
