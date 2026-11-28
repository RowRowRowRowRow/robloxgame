--!strict
-- Pure lobby-queue logic: which occupied pad gets the single pitch next.

export type Pad = {
	mode: string,
	since: number?, -- server time the pad became occupied while the pitch was free; nil = empty
}

local QueueRules = {}

-- Index of the pad whose match should start now, or nil if none has waited `startDelay`.
-- The pad that has waited longest wins. On a tie (both pads fill the moment a match ends,
-- because auto-requeue drops everyone back on their pad), the mode that did NOT play last
-- wins, so a busy Team pad can't starve the FFA pad forever.
function QueueRules.choosePad(pads: { Pad }, now: number, startDelay: number, lastMode: string?): number?
	local best: number? = nil
	for i, pad in pads do
		local since = pad.since
		if since == nil or now - since < startDelay then
			continue
		end
		if best == nil then
			best = i
			continue
		end
		local bestSince = pads[best].since :: number
		local waitedLonger = since < bestSince - 1e-6
		local tied = math.abs(since - bestSince) <= 1e-6
		if waitedLonger or (tied and pads[best].mode == lastMode and pad.mode ~= lastMode) then
			best = i
		end
	end
	return best
end

return QueueRules
