--!strict
-- Shared keyboard/mouse policy. Only data from the configured schema can reach a profile.
local Rules = {}
type Binds = { [string]: string }

function Rules.defaults(c: any): any
	local values: any = table.clone(c.Defaults)
	values.binds = table.clone(c.Binds)
	return values
end

local function allowed(c: any, action: string, key: any): boolean
	return c.Binds[action] ~= nil and type(key) == "string" and #key <= c.KeyLength
		and table.find(c.Keys, key) ~= nil
		and not (c.KeyboardOnly[action] and string.sub(key, 1, 5) == "Mouse")
end

-- Atomic swap, including undo. Never move a mouse button onto a native keyboard action.
function Rules.bind(c: any, binds: Binds, action: string, key: string): boolean
	if not allowed(c, action, key) then
		return false
	end
	for other, current in binds do
		if current == key then
			local replacement = binds[action]
			if not allowed(c, other, replacement) then
				-- A mouse action took a keyboard-only action's key. Prefer its
				-- default, then the first free keyboard key in the allowlist.
				local used = {}
				for _, value in binds do
					used[value] = true
				end
				replacement = c.Binds[other]
				if used[replacement] then
					for _, candidate in c.Keys do
						if not used[candidate] and allowed(c, other, candidate) then
							replacement = candidate
							break
						end
					end
				end
				if used[replacement] then
					return false
				end
			end
			binds[other] = replacement
			break
		end
	end
	binds[action] = key
	return true
end

local function validField(default: any, value: any): boolean
	return type(value) == type(default) and (type(value) ~= "number" or (value >= 0 and value <= 1))
end

-- Stored profiles can predate the current schema. Reserve saved keys before
-- defaults, then fill gaps in allowlist order without starving keyboard-only rows.
function Rules.load(c: any, raw: any): any
	if raw == nil then
		return nil
	end
	local stored = if type(raw) == "table" then raw else {}
	local result = Rules.defaults(c)
	for name, default in c.Defaults do
		if validField(default, stored[name]) then
			result[name] = stored[name]
		end
	end

	local saved = if type(stored.binds) == "table" then stored.binds else {}
	local actions: { string } = {}
	local keyboardNeeded = 0
	for action in c.Binds do
		table.insert(actions, action)
		if c.KeyboardOnly[action] then
			keyboardNeeded += 1
		end
	end
	table.sort(actions) -- alphabetical tie-break for duplicate saved keys
	local keyboardFree = 0
	for _, key in c.Keys do
		if #key <= c.KeyLength and key:sub(1, 5) ~= "Mouse" then
			keyboardFree += 1
		end
	end
	local used: { [string]: boolean } = {}
	local binds: Binds = {}
	local function assign(action: string, key: any): boolean
		if not allowed(c, action, key) or used[key] then
			return false
		end
		if key:sub(1, 5) ~= "Mouse" then
			if c.KeyboardOnly[action] then
				keyboardNeeded -= 1
			elseif keyboardFree <= keyboardNeeded then
				return false
			end
			keyboardFree -= 1
		end
		binds[action], used[key] = key, true
		return true
	end
	for _, source in { saved, c.Binds } do
		for _, action in actions do
			if not binds[action] then
				assign(action, source[action])
			end
		end
	end
	for _, action in actions do
		if not binds[action] then
			for _, key in c.Keys do
				if assign(action, key) then
					break
				end
			end
			assert(binds[action], "Config.Settings lacks enough allowed keys for " .. action)
		end
	end
	result.binds = binds
	return result
end

function Rules.validate(c: any, raw: any): any
	if type(raw) ~= "table" or type(raw.binds) ~= "table" then
		return nil
	end
	local result = Rules.defaults(c)
	for name, default in c.Defaults do
		local value = raw[name]
		if not validField(default, value) then
			return nil
		end
		result[name] = value
	end
	local seen = {}
	for action in c.Binds do
		local key = raw.binds[action]
		if not allowed(c, action, key) or seen[key] then
			return nil
		end
		seen[key] = true
		result.binds[action] = key
	end
	return result
end

return Rules
