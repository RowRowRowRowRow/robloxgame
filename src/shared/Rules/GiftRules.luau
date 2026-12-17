--!strict
-- Compare only loaded snapshots within one UTC day. The first snapshot sets
-- the baseline, but outstanding playtime claims still count on rejoin.
local GiftRules = {}

export type Notice = { key: string, title: string, detail: string, seconds: number? }
function GiftRules.new()
	return { day = -1, seen = {} :: { [string]: boolean }, unread = 0, ready = 0, queue = {} :: { Notice }, unclaimed = 0 }
end

type Inbox = typeof(GiftRules.new())

export type Counts = { [string]: number }
function GiftRules.counts(box: Inbox, daily: boolean): Counts
	local calendar = if daily then 1 else 0
	-- Finished quests stay badged until claimed, even after a rejoin.
	local quests = math.max(box.unread, box.unclaimed)
	return { calendar = calendar, quests = quests, playtime = box.ready, gift = quests + box.ready + calendar }
end

function GiftRules.read(box: Inbox)
	box.unread = 0
	for i = #box.queue, 1, -1 do
		if box.queue[i].key == "quests" then
			table.remove(box.queue, i)
		end
	end
end

function GiftRules.update(box: Inbox, day: number, quests: { any }, ready: { number })
	local baseline = day ~= box.day
	if baseline then
		box.day, box.unread = day, 0
		table.clear(box.seen)
		table.clear(box.queue)
	end
	box.unclaimed = 0
	for _, q in quests do
		if q.done and q.claimed == false then
			box.unclaimed += 1
		end
		if q.done and not box.seen[q.label] then
			box.seen[q.label] = true
			if not baseline then
				box.unread += 1
				table.insert(box.queue, { key = "quests", title = "QUEST COMPLETE   CLAIM +" .. q.coins .. " coins", detail = q.label })
			end
		end
	end
	box.ready = #ready
	for i = #box.queue, 1, -1 do
		local seconds = box.queue[i].seconds
		if seconds and not table.find(ready, seconds) then
			table.remove(box.queue, i)
		end
	end
	for _, seconds in ready do
		local key = tostring(seconds)
		if not box.seen[key] then
			box.seen[key] = true
			if not baseline then
				table.insert(box.queue, { key = "playtime", seconds = seconds, title = "PLAYTIME REWARD READY", detail = (seconds / 60) .. " min played" })
			end
		end
	end
end

return GiftRules
