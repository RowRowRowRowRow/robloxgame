--!strict
-- Which shop sound a new Progress_State calls for. Pure: snapshots in, a Config.Sounds name out.
local RewardCues = {}

-- `bought` counts the Robux purchases the server has confirmed this session, so a cancelled prompt
-- or a big payout never sounds like one.
function RewardCues.next(old: any, new: any): string?
	if not old or not old.loaded or not new.loaded then
		return nil -- the first load isn't news
	end
	if new.bought > old.bought then
		return "Purchase"
	end
	if new.calendarDay ~= old.calendarDay then
		return nil -- a daily reward's item: the claim has its own sound
	end
	for id in new.owned do
		if not old.owned[id] then
			return "CoinBuy"
		end
	end
	return nil
end

return RewardCues
