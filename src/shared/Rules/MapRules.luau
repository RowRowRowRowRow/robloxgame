--!strict
local MapRules = {}

-- A peek is pure. Commit the returned cursor only after the roster actually starts.
function MapRules.peek(maps: { string }, cursor: number, available: { [string]: any }, pin: string?): (string?, number)
	local pinned = pin and table.find(maps, pin)
	if pin and pinned and available[pin] then
		return pin, pinned % #maps + 1
	end
	for offset = 0, #maps - 1 do
		local i = (cursor - 1 + offset) % #maps + 1
		if available[maps[i]] then
			return maps[i], i % #maps + 1
		end
	end
	return nil, cursor
end

return MapRules
