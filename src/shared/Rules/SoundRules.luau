--!strict
-- Pure maths for sound variation: no Roblox APIs. Fx uses it to vary each play of an effect.

local SoundRules = {}

-- A random offset in [-1, 1] that keeps at least `gap` away from `last` (the previous play's
-- offset), so two plays in a row never come out nearly identical. `roll` is a uniform 0..1 random
-- number; it is spread evenly over the allowed range. With no `last`, any offset is allowed.
function SoundRules.pickOffset(roll: number, last: number?, gap: number): number
	if last == nil or gap <= 0 then
		return roll * 2 - 1
	end
	local lo, hi = last - gap, last + gap
	local left = math.max(0, lo + 1) -- length of [-1, lo]
	local right = math.max(0, 1 - hi) -- length of [hi, 1]
	local total = left + right
	if total <= 0 then
		return roll * 2 - 1
	end
	local x = roll * total
	if x < left or right <= 0 then
		return -1 + x
	end
	return hi + (x - left)
end

return SoundRules
