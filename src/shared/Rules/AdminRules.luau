--!strict
-- Who may do what with the admin tools (server/Admin). Pure: no Roblox APIs. The server asks this again for
-- every request; a client's copy only decides what its panel draws, so changing it there gains nothing.

export type Role = "owner" | "admin"
-- v goes up with every change, so a slow read can't bring back an older list.
export type Record = { v: number, admins: { [string]: { name: string, at: number } } }
export type Entry = { at: number, by: string, text: string }
-- owner: the owner only. target: "here" someone in this server, "any" any account.
-- against: done to someone, so the owner, fellow admins and yourself are off limits (AdminRules.refusal).
-- own: fine on yourself, which is also who is meant when nobody is named.
export type Action = { owner: boolean?, target: string?, against: boolean?, own: boolean? }

local AdminRules = {}

local ACTIONS: { [string]: Action } = {
	sync = {},
	kick = { target = "here", against = true },
	ban = { target = "any", against = true },
	mute = { target = "here", against = true },
	lobby = { target = "here", against = true },
	kill = { target = "here", against = true },
	god = { target = "here", own = true },
	ungod = { target = "here", against = true, own = true },
	coins = { target = "here" },
	item = { target = "here" },
	bots = {},
	restart = {},
	finish = {},
	lock = {},
	unlock = {},
	announce = {},
	alert = { owner = true },
	log = { owner = true },
	unban = { owner = true, target = "any" },
	admin = { owner = true, target = "any" },
	unadmin = { owner = true, target = "any" },
}
AdminRules.ACTIONS = ACTIONS

-- The chat commands (server/Admin makes one TextChatCommand for each).
AdminRules.COMMANDS = { "kick", "ban", "unban", "kill", "god", "ungod", "lock", "unlock", "admin", "unadmin" }

function AdminRules.role(owners: { [number]: boolean }, admins: { [string]: any }, userId: number): Role?
	if owners[userId] then
		return "owner"
	end
	return if admins[tostring(userId)] then "admin" else nil
end

-- Why `role` can't do `action` to this target. nil: they can.
function AdminRules.refusal(role: Role?, action: string, actorId: number, targetId: number?, targetRole: Role?): string?
	local rule = ACTIONS[action]
	if not role or not rule then
		return "You can't do that."
	elseif rule.owner and role ~= "owner" then
		return "Only the owner can do that."
	elseif rule.target and not targetId then
		return "Pick a player."
	elseif rule.against then
		if targetId == actorId then
			return if rule.own then nil else "You can't do that to yourself."
		elseif targetRole == "owner" then
			return "You can't do that to the owner."
		elseif targetRole and role ~= "owner" then
			return "Only the owner can do that to an admin."
		end
	end
	return nil
end

-- What people type ------------------------------------------------------------------------------------

-- A Roblox user id typed as text. 15 digits stay exact in a number.
function AdminRules.userId(text: any): number?
	if type(text) ~= "string" or #text > 15 or not text:match("^%d+$") then
		return nil
	end
	local id = tonumber(text) :: number
	return if id > 0 then id else nil
end

-- A whole number from 1 to `most` (also false for NaN, infinity and anything that isn't a number).
function AdminRules.whole(v: any, most: number): boolean
	return type(v) == "number" and v % 1 == 0 and v >= 1 and v <= most
end

-- "/ban 123 7 aimbot" -> "ban", { target = "123", days = 7, note = "aimbot" }. nil: not one of ours.
function AdminRules.command(text: any): (string?, { [string]: any })
	local words = {}
	if type(text) == "string" and #text <= 400 then
		for word in text:gmatch("%S+") do
			table.insert(words, word)
		end
	end
	local name = if words[1] then words[1]:lower():match("^/(%a+)$") else nil
	if not name or not table.find(AdminRules.COMMANDS, name) then
		return nil, {}
	end
	local req: { [string]: any } = { target = words[2] }
	local from = 3
	if name == "ban" and words[3] then
		local days = words[3]:match("^(%d+)d?$")
		if days then
			req.days = tonumber(days)
			from = 4
		end
	end
	if words[from] then
		req.note = table.concat(words, " ", from)
		if not AdminRules.userId(words[2]) then
			req.target = table.concat(words, " ", 2) -- "Alex Smith" is someone's display name, not Alex and a note
		end
	end
	return name, req
end

-- The admin list ---------------------------------------------------------------------------------------

-- The stored list; empty if nothing is stored yet. nil if it is malformed: a bad record must never make an admin.
function AdminRules.read(raw: any): Record?
	if raw == nil then
		return { v = 0, admins = {} }
	elseif type(raw) ~= "table" or type(raw.admins) ~= "table" or not AdminRules.whole(raw.v, 2 ^ 53) then
		return nil
	end
	local out: Record = { v = raw.v, admins = {} }
	for id, row in raw.admins do
		if not AdminRules.userId(id) or type(row) ~= "table" or type(row.name) ~= "string" or type(row.at) ~= "number" then
			return nil
		end
		out.admins[id] = { name = row.name, at = row.at }
	end
	return out
end

-- A copy of `list` with this account added (`name` given) or removed.
function AdminRules.changed(list: Record, userId: number, name: string?, at: number): Record
	local admins = table.clone(list.admins)
	admins[tostring(userId)] = if name then { name = name, at = at } else nil
	return { v = list.v + 1, admins = admins }
end

-- The accounts in the list, oldest first.
function AdminRules.listed(list: Record): { { id: number, name: string, at: number } }
	local out = {}
	for id, row in list.admins do
		table.insert(out, { id = tonumber(id) :: number, name = row.name, at = row.at })
	end
	table.sort(out, function(a, b)
		return if a.at == b.at then a.id < b.id else a.at < b.at
	end)
	return out
end

-- Limits and the log -----------------------------------------------------------------------------------

export type Window = { at: number, n: number }
-- Take `n` from a budget of `limit.Most` per `limit.Seconds`. False (nothing taken) if it isn't there.
function AdminRules.spend(window: Window, limit: { Most: number, Seconds: number }, n: number, now: number): boolean
	if now - window.at >= limit.Seconds then
		window.at, window.n = now, 0
	end
	if window.n + n > limit.Most then
		return false
	end
	window.n += n
	return true
end

-- The stored log with `fresh` added, newest last, at most `keep` long.
function AdminRules.logged(raw: any, fresh: { Entry }, keep: number): { Entry }
	local all: { Entry } = {}
	for _, source in { if type(raw) == "table" then raw else {}, fresh } do
		for _, e in ipairs(source) do
			if type(e) == "table" and type(e.at) == "number" and type(e.by) == "string" and type(e.text) == "string" then
				table.insert(all, { at = e.at, by = e.by, text = e.text })
			end
		end
	end
	return table.move(all, math.max(1, #all - keep + 1), #all, 1, {})
end

return AdminRules
