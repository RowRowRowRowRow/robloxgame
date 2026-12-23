--!strict
-- Pure order of the intermission standings (client/StandingsUi).

export type Entry = { name: string, wins: number, goals: number, kos: number }

local StandingsRules = {}

-- Best first, column by column as the board reads: wins, then goals, then K.O.s, then the name.
function StandingsRules.before(a: Entry, b: Entry): boolean
	if a.wins ~= b.wins then
		return a.wins > b.wins
	elseif a.goals ~= b.goals then
		return a.goals > b.goals
	elseif a.kos ~= b.kos then
		return a.kos > b.kos
	end
	return a.name < b.name
end

-- Which of `count` places to show in `rows` rows: the top ones, but the last row is yours if you're further down.
function StandingsRules.places(count: number, mine: number, rows: number): { number }
	local out = {}
	for i = 1, math.min(count, rows) do
		out[i] = i
	end
	if #out > 0 and mine > #out and mine <= count then
		out[#out] = mine
	end
	return out
end

return StandingsRules
