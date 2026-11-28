--!strict
-- Ring buffer of timestamped positions for lag-compensated hit checks.
-- Positions are opaque (Vector3 at runtime, plain tables in Lune tests).

local PositionHistory = {}
PositionHistory.__index = PositionHistory

type Sample = { t: number, pos: any }

export type History = typeof(setmetatable({} :: { samples: { Sample }, keep: number }, PositionHistory))

function PositionHistory.new(keepSeconds: number): History
	return setmetatable({ samples = {}, keep = keepSeconds }, PositionHistory)
end

function PositionHistory.push(self: History, t: number, pos: any)
	table.insert(self.samples, { t = t, pos = pos })
	-- Drop samples older than the window, always keeping the newest.
	local cutoff = t - self.keep
	local firstKept = 1
	while firstKept < #self.samples and self.samples[firstKept].t < cutoff do
		firstKept += 1
	end
	if firstKept > 1 then
		self.samples = table.move(self.samples, firstKept, #self.samples, 1, {})
	end
end

-- Nearest recorded sample to time `t` (no interpolation: grey-box precision is enough).
function PositionHistory.at(self: History, t: number): any?
	local best: Sample? = nil
	local bestDt = math.huge
	for _, s in self.samples do
		local dt = math.abs(s.t - t)
		if dt < bestDt then
			best, bestDt = s, dt
		end
	end
	return if best then best.pos else nil
end

function PositionHistory.size(self: History): number
	return #self.samples
end

return PositionHistory
