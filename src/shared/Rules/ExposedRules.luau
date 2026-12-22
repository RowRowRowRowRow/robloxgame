--!strict
-- The carrier's own screen once their shield is gone (client/ExposedFx): where the iris leaves stand and how
-- bright everything is, from the time since the break. Presentation only, pure maths.
-- Lengths are in units of a ninth of the screen height, from the screen's centre, y up. A leaf's `angle` is the way
-- its back faces, in degrees; `back` is how far its cutting edge stands from the centre.
local ExposedRules = {}

export type Tuning = { [string]: any }
export type Light = { spill: number, fuse: number, flash: number, star: number, world: number, heat: number }

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end
local function mix(a: number, b: number, k: number): number
	return a + (b - a) * k
end
local function out(k: number): number
	return 1 - (1 - k) ^ 3
end

-- How far the centre is from the edge of the screen's box, facing `angle`: a leaf standing there just touches its
-- corner, so the same bite shows on a phone, a monitor and an ultrawide.
function ExposedRules.support(angle: number, aspect: number): number
	local a = math.rad(angle)
	return 4.5 * (aspect * math.abs(math.cos(a)) + math.abs(math.sin(a)))
end

-- 0 on a full fuse, 1 as it runs out: slow at first, then it bears down.
function ExposedRules.pressure(share: number): number
	return clamp01(1 - share) ^ 1.6
end

-- 0 until the last `LowTime` seconds, 1 for the last half of them.
function ExposedRules.heat(C: Tuning, left: number): number
	return clamp01((C.LowTime - left) / (C.LowTime / 2))
end

-- The seconds the whole break takes, before the leaves are at rest.
function ExposedRules.breakTime(C: Tuning): number
	return C.Slam + C.Shut + C.Open + C.Settle + C.Stagger
end

-- Leaf i's (angle, back) at rest. Each hangs a little out of line.
local function rest(C: Tuning, i: number, aspect: number, bite: number, pressure: number): (number, number)
	local angle = C.RestAngles[i] + C.Jam[i]
	return angle, ExposedRules.support(angle, aspect) - C.Bites[i] * bite * (1 + C.Close * pressure)
end

-- Where leaf i stands `t` seconds into the break. `bite` scales how much of it shows at rest.
function ExposedRules.leaf(C: Tuning, i: number, t: number, aspect: number, bite: number, pressure: number): (number, number)
	local restAngle, restBack = rest(C, i, aspect, bite, pressure)
	local offBack = ExposedRules.support(C.RestAngles[i], aspect) + C.OffScreen
	local shutAngle = 22.5 + 45 * (i - 1) + C.ShutTwist
	if t < C.Slam then
		local k = clamp01(t / C.Slam)
		k *= k -- it lands at full speed
		return mix(restAngle + C.SlamTwist, shutAngle, k), mix(offBack, C.Pinhole, k)
	end
	t -= C.Slam
	if t < C.Shut then -- pressing against each other, the light building behind them
		return shutAngle, C.Pinhole + C.Strain * t / C.Shut
	end
	t -= C.Shut
	local wideAngle, wideBack = restAngle + C.WideTwist, restBack + C.WideBack
	if t < C.Open then
		local k = out(clamp01(t / C.Open))
		return mix(shutAngle, wideAngle, k), mix(C.Pinhole + C.Strain, wideBack, k)
	end
	-- They swing back in and jam, one after another.
	t -= C.Open + C.Stagger * ((i * 3) % 8) / 8
	local v = clamp01(t / C.Settle)
	local swing = (1 - v) * math.exp(-3 * v) * math.cos(v * math.pi * 2.5)
	return restAngle + C.WideTwist * swing, restBack + C.WideBack * swing
end

-- How bright each layer is, `t` seconds in. `flash` and `star` are the one-shot burst; `world` is the bomb's own
-- star in the arena.
function ExposedRules.light(C: Tuning, t: number, pressure: number, heat: number): Light
	local calm = mix(C.SpillRest, C.SpillLate, math.max(pressure, heat))
	local star = mix(C.StarRest, C.StarLate, pressure)
	local opened = C.Slam + C.Shut
	if t < C.Slam then
		local k = clamp01(t / C.Slam)
		return { spill = k * 0.7, fuse = k, flash = 0, star = 0, world = 0, heat = heat }
	elseif t < opened then
		local k = clamp01((t - C.Slam) / C.Shut)
		return { spill = mix(0.7, 1, k), fuse = 1, flash = k * k * C.Leak, star = mix(0.35, 1, k), world = 0, heat = heat }
	end
	local k = clamp01((t - opened) / C.Afterglow)
	local fade = (1 - k) ^ 2
	return { spill = mix(calm, 1, fade), fuse = 1, flash = (1 - clamp01((t - opened) / C.FlashTime)) ^ 2, star = 1 - clamp01((t - opened) / (C.Open * 1.5)),
		world = mix(star, 1, fade), heat = heat }
end

-- One flying scrap: the way it goes (radians), its speed, spin and size, all from its number.
function ExposedRules.scrap(n: number, count: number): (number, number, number, number)
	local function r(k: number): number -- a fixed scatter
		local x = math.sin(n * 12.9898 + k * 78.233) * 43758.5453
		return x - math.floor(x)
	end
	return (n - 1 + r(1) * 0.8) / count * math.pi * 2, mix(0.65, 1.25, r(2)), mix(-1, 1, r(3)), mix(0.75, 1.3, r(4))
end

return ExposedRules
