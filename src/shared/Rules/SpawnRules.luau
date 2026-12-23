--!strict
-- Pure choice of where a body comes into a running match (server Match._spawnFor).

local SpawnRules = {}

type Vec = { X: number, Y: number, Z: number }

-- Which of `spawns` to use (its index): a random one with nobody in `bodies` within `clearance` studs of it across
-- the floor, else the one with the most room. roll: 0 to 1, picks among the clear ones.
function SpawnRules.pick(spawns: { Vec }, bodies: { Vec }, clearance: number, roll: number): number
	local clear: { number } = {}
	local best, bestRoom = 1, -1
	for i, s in spawns do
		local room = math.huge
		for _, b in bodies do
			room = math.min(room, math.sqrt((b.X - s.X) ^ 2 + (b.Z - s.Z) ^ 2))
		end
		if room >= clearance then
			table.insert(clear, i)
		end
		if room > bestRoom then
			best, bestRoom = i, room
		end
	end
	return if #clear > 0 then clear[math.min(#clear, math.floor(roll * #clear) + 1)] else best
end

return SpawnRules
