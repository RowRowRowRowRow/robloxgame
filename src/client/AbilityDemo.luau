--!strict
-- A small looping diagram of what each dash-slot ability does, for its detail page: a coach's tactics
-- board seen from above (Launch Pad is seen from the side). You are orange, enemies are blue.
--   Each DEMOS entry builds its pieces once and returns pose(t), a pure function of loop time, so the
--   runner can draw any moment directly. Reduced motion holds the entry's `key` moment instead.
--   Units: at least 290 x 150 centred on (0, 0), scaled to fit; ctx.hw and ctx.hh are the real half
--   sizes, for pieces that come from off the board. Angles are degrees clockwise from "right".

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)
local K = require(script.Parent.CoreKit)
local ShieldFx = require(script.Parent.ShieldFx)

local AbilityDemo = {}

local AB = Config.Abilities
local CB = Config.Combat
local MIN_W, MIN_H = 290, 150
local R = 13 -- a player's radius
local LIP = 3 -- how much deeper a piece's outline is at the foot
local REACH = R + 18 -- from a player's centre to the middle of the hammer's head
local SPAN = 100 -- the stage's own size: pieces sit on it by scale, as a UDim offset only holds whole units
local SWEEP = 46 -- how far a crescent's middle trails the hammer, so its front edge is at the head
local GROUND = 54 -- the floor's height on the board when it is seen from the side
local FADE_IN, FADE_OUT = 0.18, 0.3
local CENTRE = Vector2.new(0.5, 0.5)
local PALE = Color3.new(1, 1, 1)
local IRON = Color3.fromHex("5B677A") -- a step above steel, so metal reads on a dark page

type Ease = (number) -> number
type Keys = { { any } } -- { time, value, ease into it (smooth if left out) }
type Ctx = { stage: Frame, hw: number, hh: number }
type Pose = (t: number) -> ()
type Demo = { len: number, key: number, side: boolean?, build: (ctx: Ctx) -> Pose }
type Ring = { f: Frame, s: UIStroke }
type Actor = {
	root: Frame,
	ink: Frame,
	fill: Frame,
	light: Color3, -- the fill's own colour; its gradient darkens all but the top band
	shade: UIGradient,
	arm: Frame?,
	head: Frame?,
	hammer: { Frame },
	rims: { UIStroke }, -- the hammer's outlines
}

-- Timing -------------------------------------------------------------------------------------------

local function linear(f: number): number
	return f
end

local function smooth(f: number): number
	return f * f * (3 - 2 * f)
end

local function inQuad(f: number): number
	return f * f
end

local function outQuad(f: number): number
	return 1 - (1 - f) ^ 2
end

local function outCubic(f: number): number
	return 1 - (1 - f) ^ 3
end

local function outBack(f: number): number
	return 1 + 2.9 * (f - 1) ^ 3 + 1.9 * (f - 1) ^ 2
end

-- How far t is from a to b, 0 to 1.
local function seg(t: number, a: number, b: number): number
	return math.clamp((t - a) / (b - a), 0, 1)
end

local function mix(a: number, b: number, f: number): number
	return a + (b - a) * f
end

-- 0 up to 1 over `rise` seconds at a, back to 0 over `fall` seconds at b.
local function window(t: number, a: number, rise: number, b: number, fall: number): number
	return math.min(seg(t, a, a + rise), 1 - seg(t, b, b + fall))
end

-- A shake that starts at t0 and dies away.
local function wobble(t: number, t0: number, amp: number, speed: number?, decay: number?): number
	local dt = t - t0
	return if dt <= 0 then 0 else amp * math.exp(-dt * (decay or 9)) * math.sin(dt * (speed or 32))
end

local function track(keys: Keys, t: number): number
	local from = keys[1]
	if t <= from[1] then
		return from[2]
	end
	for i = 2, #keys do
		local to = keys[i]
		if t < to[1] then
			local ease: Ease = to[3] or smooth
			return mix(from[2], to[2], ease((t - from[1]) / (to[1] - from[1])))
		end
		from = to
	end
	return from[2]
end

-- A point on a cubic curve, given as { x0, y0, x1, y1, x2, y2, x3, y3 }.
local function curve(c: { number }, f: number): (number, number)
	local g = 1 - f
	local a, b, d, e = g * g * g, 3 * g * g * f, 3 * g * f * f, f * f * f
	return a * c[1] + b * c[3] + d * c[5] + e * c[7], a * c[2] + b * c[4] + d * c[6] + e * c[8]
end

local function heading(dx: number, dy: number): number
	return math.deg(math.atan2(dy, dx))
end

local function curveAngle(c: { number }, f: number): number
	local x0, y0 = curve(c, math.max(f - 0.01, 0))
	local x1, y1 = curve(c, math.min(f + 0.01, 1))
	return heading(x1 - x0, y1 - y0)
end

-- Pieces -------------------------------------------------------------------------------------------

-- put and size place a piece on the stage; seat places a piece inside another one.
local function put(f: GuiObject, x: number, y: number, deg: number?)
	f.Position = UDim2.fromScale(x / SPAN, y / SPAN)
	if deg then
		f.Rotation = deg
	end
end

local function size(f: GuiObject, w: number, h: number)
	f.Size = UDim2.fromScale(math.max(w, 0) / SPAN, math.max(h, 0) / SPAN)
end

local function seat(f: GuiObject, x: number, y: number, deg: number?)
	f.Position = UDim2.fromOffset(x, y)
	f.Rotation = deg or 0
end

local function alpha(f: GuiObject, a: number)
	f.BackgroundTransparency = 1 - math.clamp(a, 0, 1)
end

-- A flat shape placed by its centre. radius nil: fully round; 0: square.
local function shape(parent: Instance, name: string, color: Color3, z: number, w: number, h: number, radius: number?, a: number?): Frame
	local f = K.box(parent, name, color, 1 - (a or 1))
	f.AnchorPoint, f.ZIndex, f.Size = CENTRE, z, UDim2.fromOffset(w, h)
	if radius ~= 0 then
		K.corner(f, radius)
	end
	return f
end

local function ring(parent: Instance, name: string, color: Color3, z: number): Ring
	local f = shape(parent, name, color, z, 0, 0, nil, 0)
	return { f = f, s = K.stroke(f, color, 1, 1) }
end

-- `radius` is the outer edge.
local function ringAt(r: Ring, x: number, y: number, radius: number, thick: number, a: number)
	local th = math.min(thick, radius / 2)
	put(r.f, x, y)
	size(r.f, (radius - th) * 2, (radius - th) * 2)
	r.s.Thickness = th
	r.s.Transparency = 1 - math.clamp(a, 0, 1)
end

-- A crescent: a ring whose stroke is only painted on the side facing `deg`.
local function arc(parent: Instance, name: string, color: Color3, z: number): Ring
	local r = ring(parent, name, color, z)
	local g = Instance.new("UIGradient")
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.66, 1),
		NumberSequenceKeypoint.new(0.86, 0), NumberSequenceKeypoint.new(1, 0),
	})
	g.Parent = r.s
	return r
end

local function arcAt(r: Ring, x: number, y: number, radius: number, thick: number, deg: number, a: number)
	ringAt(r, x, y, radius, thick, a)
	r.f.Rotation = deg
end

-- Impact rays, `reach` long at most, flying out from a point as f goes 0 to 1 (nothing at either end).
local function burst(parent: Instance, name: string, color: Color3, z: number, count: number): { Frame }
	local rays = {}
	for i = 1, count do
		rays[i] = shape(parent, name .. i, color, z, 0, 0, 0)
	end
	return rays
end

-- `from` turns the rays; `sweep` keeps them to part of the circle (up off the ground, say).
local function burstAt(rays: { Frame }, x: number, y: number, reach: number, f: number, from: number?, sweep: number?)
	local step = if sweep then sweep / (#rays - 1) else 360 / #rays
	for i, ray in rays do
		local live = f > 0 and f < 1
		ray.Visible = live
		if live then
			local deg = (from or 0) + (i - 1) * step
			local out = reach * (0.5 + 0.5 * outCubic(f)) * (if i % 2 == 0 then 0.86 else 1)
			size(ray, reach * 0.5 * (1 - f) + 2, 4.5 * (1 - f) + 1)
			put(ray, x + math.cos(math.rad(deg)) * out, y + math.sin(math.rad(deg)) * out, deg)
		end
	end
end

-- A run of dashes or dots along a path.
local function marks(parent: Instance, name: string, color: Color3, z: number, count: number, w: number, h: number, radius: number?): { Frame }
	local out = {}
	for i = 1, count do
		out[i] = shape(parent, name .. i, color, z, w, h, radius, 0)
	end
	return out
end

-- A player's piece: a two-tone disc on a navy outline that is deeper at the foot, like the menu plates.
-- `armed` adds the hammer, which points where they face.
local function actor(parent: Instance, name: string, color: Color3, z: number, armed: boolean): Actor
	local root = K.box(parent, name)
	root.AnchorPoint, root.ZIndex = CENTRE, z
	local arm: Frame?, head: Frame? = nil, nil
	local hammer: { Frame }, rims: { UIStroke } = {}, {}
	if armed then
		local a = K.box(root, "Arm")
		a.AnchorPoint, a.Position, a.Size = CENTRE, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(R * 2, R * 2)
		local handle = shape(a, "Handle", IRON, 1, 20, 5, 0)
		seat(handle, R * 2 + 6, R)
		local top = shape(a, "Head", K.WHITE, 2, 11, 21, 3)
		seat(top, R + REACH, R)
		hammer, rims = { handle, top }, { K.stroke(handle, K.NAVY, 2.5), K.stroke(top, K.NAVY, 2.5) }
		arm, head = a, top
	end
	local ink = K.box(root, "Ink", K.NAVY, 0)
	ink.AnchorPoint, ink.Size, ink.ZIndex = CENTRE, UDim2.new(1, K.INK * 2 + LIP, 1, K.INK * 2 + LIP), 2
	K.corner(ink)
	local light = color:Lerp(PALE, 0.42)
	local fill = K.box(root, "Fill", light, 0)
	fill.Size, fill.ZIndex = UDim2.fromScale(1, 1), 3
	K.corner(fill)
	-- A gradient multiplies the fill, so flashing the fill white keeps the two tones.
	local base = Color3.new(color.R / light.R, color.G / light.G, color.B / light.B)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, PALE), ColorSequenceKeypoint.new(0.36, PALE),
		ColorSequenceKeypoint.new(0.37, base), ColorSequenceKeypoint.new(1, base),
	})
	g.Parent = fill
	return { root = root, ink = ink, fill = fill, light = light, shade = g, arm = arm, head = head, hammer = hammer, rims = rims }
end

-- along, across: squash and stretch on an axis turned by `axis`. The light still comes from the top.
local function pose(a: Actor, x: number, y: number, facing: number, along: number?, across: number?, axis: number?)
	local turn = axis or 0
	put(a.root, x, y, turn)
	size(a.root, R * 2 * (along or 1), R * 2 * (across or 1))
	local drop = LIP / 2 / (R * 2)
	a.ink.Position = UDim2.fromScale(0.5 + math.sin(math.rad(turn)) * drop, 0.5 + math.cos(math.rad(turn)) * drop)
	a.shade.Rotation = 90 - turn
	if a.arm then
		a.arm.Rotation = facing - turn
	end
end

-- On top of a pose: the hammer rocks and the body bobs, as much as f says they are running.
local function run(a: Actor, t: number, f: number)
	if f <= 0 then
		return
	end
	local bob = 1 + math.abs(math.sin(t * 13)) * 0.09 * f
	local s = a.root.Size
	a.root.Size = UDim2.fromScale(s.X.Scale * bob, s.Y.Scale * bob)
	if a.arm then
		a.arm.Rotation += math.sin(t * 26) * 9 * f
	end
end

local function tint(a: Actor, color: Color3, f: number)
	a.fill.BackgroundColor3 = a.light:Lerp(color, math.clamp(f, 0, 1))
end

-- The game's own tell: an enemy's hammer glows red while it winds up.
local function heat(a: Actor, f: number)
	if a.head then
		a.head.BackgroundColor3 = K.WHITE:Lerp(K.RED, math.clamp(f, 0, 1))
	end
end

-- Knock every piece aside, for the moment something lands.
local function jolt(ctx: Ctx, amount: number, vertical: boolean?)
	ctx.stage.Position = if vertical then UDim2.fromScale(0.5, 0.5 + amount / (ctx.hh * 2)) else UDim2.fromScale(0.5 + amount / (ctx.hw * 2), 0.5)
end

-- Abilities ----------------------------------------------------------------------------------------

local DEMOS: { [string]: Demo } = {}

-- A burst straight through a swing. Time slows while the arc crosses you, or nobody would see it miss.
DEMOS.dash = {
	len = 2.9,
	key = 1.24,
	build = function(ctx)
		local s = ctx.stage
		local Y, FY = 18, -33
		local GO = 1
		local strike = GO + 0.07
		local windup = strike - CB.SwingWindup - 0.1
		local zone = arc(s, "Zone", K.RED, 2)
		local ghosts = marks(s, "Ghost", K.ORANGE, 3, 5, R * 2, R * 2)
		local streaks = marks(s, "Streak", K.WHITE, 3, 3, 0, 0, 0)
		local swipe = arc(s, "Swipe", K.RED, 4)
		local foe = actor(s, "Enemy", K.BLUE, 5, true)
		local you = actor(s, "You", K.ORANGE, 6, true)
		local xs: Keys = {
			{ 0.7, -98 }, { GO, -107, outCubic }, { GO + 0.09, -32, inQuad }, { GO + 0.37, 26, linear },
			{ GO + 0.46, 90, linear }, { GO + 0.68, 100, outCubic },
		}
		local arms: Keys = {
			{ windup, 112 }, { strike - 0.08, -14, outCubic }, { strike, -8 }, { strike + 0.36, 172, linear },
			{ strike + 0.6, 190, outCubic }, { 2.3, 100 },
		}
		local dropped = { GO + 0.01, GO + 0.05, GO + 0.08, GO + 0.395, GO + 0.435 }
		for i, g in ghosts do
			put(g, track(xs, dropped[i]), Y)
		end
		local lengths = { 34, 54, 28 }
		return function(t)
			local x = track(xs, t)
			local fast = window(t, GO, 0.04, GO + 0.44, 0.14)
			local through = window(t, GO + 0.03, 0.05, GO + 0.38, 0.12) -- swings pass through you
			local lean = window(t, 0.7, 0.25, GO, 0.04)
			local bump = wobble(t, GO + 0.48, 0.16)
			pose(you, x, Y, 0, 1 + fast * 0.28 - lean * 0.14 - bump, 1 - fast * 0.16 + lean * 0.1 + bump)
			tint(you, PALE, through * 0.75)
			you.ink.BackgroundColor3 = K.NAVY:Lerp(K.WHITE, through)
			for i, g in ghosts do
				local age = t - dropped[i]
				alpha(g, if age < 0 then 0 else mix(0.6, 0.2, seg(age, 0.12, 0.65)))
			end
			for i, b in streaks do
				local len = lengths[i] * fast
				size(b, len, 3.5)
				put(b, x - R - 8 - len / 2, Y + (i - 2) * 9)
				alpha(b, fast * 0.85)
			end
			local swing = track(arms, t)
			pose(foe, 0, FY, swing, 1 + wobble(t, strike + 0.36, 0.1), 1)
			heat(foe, window(t, windup, 0.12, strike + 0.34, 0.15))
			arcAt(zone, 0, FY, 62, 22, 90, window(t, windup, 0.2, strike + 0.3, 0.2) * 0.32)
			arcAt(swipe, 0, FY, 61, 20, swing - SWEEP, window(t, strike, 0.06, strike + 0.33, 0.18))
		end
	end,
}

-- Gone from one place, there in the next: the dots are where you would have been, not something moving.
DEMOS.blink = {
	len = 2.8,
	key = 1.12,
	build = function(ctx)
		local s = ctx.stage
		local OUT, IN = 0.85, 0.98
		local x0, y0, x1, y1 = -94, 24, 92, -20
		local along = heading(x1 - x0, y1 - y0)
		local dots = marks(s, "Dot", K.WHITE, 2, 8, 5, 5)
		local left = ring(s, "Left", K.ORANGE, 2)
		local pulse = ring(s, "Pulse", K.WHITE, 3) -- closes in where you leave, opens where you land
		local sparks = burst(s, "Spark", K.WHITE, 3, 6)
		local foe = actor(s, "Enemy", K.BLUE, 4, true)
		local you = actor(s, "You", K.ORANGE, 5, true)
		local turns: Keys = { { 1.32, along + 180 }, { 1.56, along + 372, outCubic }, { 1.7, along + 360 } }
		for i, d in dots do
			local f = i / (#dots + 1)
			put(d, mix(x0, x1, f), mix(y0, y1, f))
		end
		return function(t)
			local there = t >= IN
			local gone = seg(t, OUT - 0.09, OUT)
			local lean = window(t, 0.55, 0.2, OUT - 0.09, 0.05)
			if there then
				local f = outBack(seg(t, IN, IN + 0.2))
				pose(you, x1, y1, along, 0.1 + 0.9 * f, 1.7 - 0.7 * f)
			else
				pose(you, x0, y0, along, (1 - lean * 0.12) * (1 - gone), 1 + lean * 0.1 + gone * 0.8)
			end
			you.root.Visible = there or t < OUT
			tint(you, PALE, if there then 1 - seg(t, IN, IN + 0.22) else gone)
			for i, d in dots do
				local f = i / (#dots + 1)
				alpha(d, seg(t, OUT + 0.02 + f * 0.09, OUT + 0.04 + f * 0.09) * mix(0.95, 0.5, seg(t, 1.7, 2.1)))
			end
			ringAt(left, x0, y0, R + 2, 3, seg(t, OUT, OUT + 0.05) * mix(0.9, 0.6, seg(t, 1.7, 2.1)))
			if there then
				local f = seg(t, IN, IN + 0.45)
				ringAt(pulse, x1, y1, mix(14, 42, outCubic(f)), mix(8, 1, f), 1 - f)
			else
				local f = seg(t, 0.55, OUT)
				ringAt(pulse, x0, y0, mix(36, 8, inQuad(f)), 3, if f < 1 then f * 0.9 else 0)
			end
			burstAt(sparks, x1, y1, 36, seg(t, IN, IN + 0.36), 30)
			-- Then the enemy finds you behind them.
			pose(foe, 0, 2, track(turns, t), 1 - wobble(t, 1.34, 0.1), 1 + wobble(t, 1.34, 0.1))
		end
	end,
}

local ROPE = 7 -- pieces of the grapple's rope

DEMOS.grapple = {
	len = 2.9,
	key = 1.4,
	build = function(ctx)
		local s = ctx.stage
		local FIRE, LATCH, PULL, LAND = 0.78, 1.02, 1.2, 1.56
		local face = 112 -- the wall's near side
		local x0, y0, hx, hy = -100, 36, face, -24
		local along = heading(hx - x0, hy - y0)
		local cos, sin = math.cos(math.rad(along)), math.sin(math.rad(along))
		local span = math.sqrt((hx - x0) ^ 2 + (hy - y0) ^ 2)
		local depth = ctx.hw - face + 20
		local wall = shape(s, "Wall", K.STEEL, 3, 0, 0, 0)
		size(wall, depth, ctx.hh * 2 + 20)
		put(wall, face + depth / 2, 0)
		K.stroke(wall, K.NAVY, K.INK)
		local edge = shape(s, "WallEdge", IRON, 3, 0, 0, 0)
		size(edge, 7, ctx.hh * 2 + 20)
		put(edge, face + 3.5, 0)
		local sparks = burst(s, "Spark", K.WHITE, 4, 5)
		local under = marks(s, "RopeInk", K.NAVY, 4, ROPE, 0, 0, 0)
		local over = marks(s, "Rope", K.WHITE, 4, ROPE, 0, 0, 0)
		for i in over do
			alpha(under[i], 1)
			alpha(over[i], 1)
		end
		local ghosts = marks(s, "Ghost", K.ORANGE, 3, 3, R * 2, R * 2)
		local hook = K.box(s, "Hook")
		hook.AnchorPoint, hook.ZIndex = CENTRE, 5
		hook.Size = UDim2.fromOffset(20, 20)
		for _, side in { -1, 1 } do
			local tine = shape(hook, "Tine", K.WHITE, 1, 14, 5, 0)
			seat(tine, 12, 10 + side * 5, side * 28)
			K.stroke(tine, K.NAVY, 2.5)
		end
		local hub = shape(hook, "Hub", IRON, 2, 9, 9)
		seat(hub, 6, 10)
		K.stroke(hub, K.NAVY, 2.5)
		local you = actor(s, "You", K.ORANGE, 6, true)
		local reel: Keys = { { LATCH, 0 }, { PULL, -5, outCubic }, { LAND, span - R - 10, inQuad } }
		-- The hammer stays out behind: the free hand throws the hook.
		local arms: Keys = {
			{ 0.4, along + 70 }, { FIRE - 0.08, along + 40, outCubic }, { FIRE + 0.06, along + 135, outCubic },
			{ PULL, along + 120 }, { PULL + 0.2, along + 175 }, { LAND, along + 170 }, { LAND + 0.25, along + 112, outBack },
		}
		local passed = {} -- when you go through each afterimage
		for i, g in ghosts do
			local d = span * (i * 0.24 - 0.1)
			put(g, x0 + cos * d, y0 + sin * d)
			passed[i] = PULL + (LAND - PULL) * math.sqrt((d + 5) / (span - R - 5))
		end
		return function(t)
			local at = track(reel, t)
			local fly = outCubic(seg(t, FIRE, LATCH))
			local fast = window(t, PULL, 0.12, LAND - 0.02, 0.02)
			local squash = wobble(t, LAND - 0.03, 0.36, 26, 10) + window(t, FIRE - 0.2, 0.15, FIRE, 0.05) * 0.1
			local x, y = x0 + cos * at, y0 + sin * at
			pose(you, x, y, track(arms, t), 1 + fast * 0.24 - squash, 1 - fast * 0.14 + squash, along)
			for i, g in ghosts do
				alpha(g, if t < passed[i] then 0 else mix(0.55, 0.2, seg(t, passed[i] + 0.05, passed[i] + 0.5)))
			end
			-- Loose while it flies, then it snaps straight and hums.
			local live = t >= FIRE and t < LAND + 0.02
			local from = at + R + 2
			local to = math.max(mix(R + 2, span - 7, fly), from)
			local slack = if t < LATCH then 9 * seg(t, FIRE, FIRE + 0.08) else math.cos((t - LATCH) * 60) * 7 * math.exp(-(t - LATCH) * 14)
			local px, py = 0, 0
			for i = 0, ROPE do
				local f = i / ROPE
				local d = mix(from, to, f)
				local side = math.sin(f * math.pi * 3 + (t - FIRE) * 14) * math.sin(f * math.pi) * slack
				local qx, qy = x0 + cos * d - sin * side, y0 + sin * d + cos * side
				if i > 0 then
					local len = math.sqrt((qx - px) ^ 2 + (qy - py) ^ 2)
					local deg = heading(qx - px, qy - py)
					for _, piece in { under[i], over[i] } do
						piece.Visible = live
						put(piece, (px + qx) / 2, (py + qy) / 2, deg)
					end
					size(under[i], len + 3, 8)
					size(over[i], len + 1.5, 3.5)
				end
				px, py = qx, qy
			end
			hook.Visible = live
			put(hook, x0 + cos * to, y0 + sin * to, along)
			local hit = if t < LAND then seg(t, LATCH, LATCH + 0.3) else seg(t, LAND, LAND + 0.32)
			burstAt(sparks, hx - 4, hy, if t < LAND then 26 else 34, hit, 108)
			jolt(ctx, wobble(t, LATCH, 1.5, 60, 14) + wobble(t, LAND, 4, 55, 12))
		end
	end,
}

DEMOS.shockwave = {
	len = 3,
	key = 1.46,
	build = function(ctx)
		local s = ctx.stage
		local A = AB.shockwave
		local TELL, HIT = 0.95, 0.95 + A.Windup * 1.4
		local REACHED = 100 -- the ring's edge
		local tell = ring(s, "Tell", K.RED, 2)
		local disc = shape(s, "Disc", K.WHITE, 2, 0, 0, nil, 0)
		local wave = ring(s, "Wave", K.WHITE, 3)
		local after = ring(s, "After", K.WHITE, 3)
		-- Angle, where they stand, where they end up: three ways out that all fit a wide, low board.
		local pushes = { { -27, 40, 104 }, { 40, 42, 84 }, { 180, 41, 106 } }
		local foes: { Actor }, skids: { Frame } = {}, {}
		for i in pushes do
			skids[i * 2 - 1] = shape(s, "Skid", K.WHITE, 2, 0, 3, 0, 0)
			skids[i * 2] = shape(s, "Skid", K.WHITE, 2, 0, 3, 0, 0)
			foes[i] = actor(s, "Enemy" .. i, K.BLUE, 4, false)
		end
		local you = actor(s, "You", K.ORANGE, 5, true)
		local spin: Keys = { { TELL, -60 }, { HIT - 0.06, -200, outCubic }, { HIT + 0.05, 20, linear }, { HIT + 0.4, 60, outCubic }, { 2.3, -20 } }
		return function(t)
			local crouch = window(t, TELL, 0.2, HIT - 0.05, 0.05)
			local slam = wobble(t, HIT, 0.3, 26, 9)
			pose(you, 0, 0, track(spin, t), 1 - crouch * 0.12 + slam, 1 - crouch * 0.12 + slam)
			tint(you, PALE, window(t, HIT - 0.04, 0.04, HIT + 0.04, 0.2) * 0.9)
			local grow = seg(t, TELL, HIT)
			ringAt(tell, 0, 0, mix(R + 6, REACHED, grow), 4, window(t, TELL, 0.05, HIT, 0.08) * 0.9)
			local f = seg(t, HIT, HIT + 0.5)
			local reach = mix(R, REACHED, outCubic(f))
			ringAt(wave, 0, 0, reach, mix(15, 3, f), if f > 0 then 1 - f * f else 0)
			ringAt(after, 0, 0, reach * 0.72, mix(7, 1, f), if f > 0 then 0.6 * (1 - f) else 0)
			size(disc, reach * 2, reach * 2)
			alpha(disc, if f > 0 then 0.28 * (1 - f) else 0)
			for i, push in pushes do
				local hit = HIT + 0.03
				local cos, sin = math.cos(math.rad(push[1])), math.sin(math.rad(push[1]))
				local out = outCubic(seg(t, hit, hit + A.PushTime * 1.8))
				-- In they come, out they go, and a step back in: pushed, still in play.
				local r = mix(push[2] + 30, push[2], smooth(seg(t, 0.2 + i * 0.05, 0.75 + i * 0.05)))
				r = mix(r, push[3], out) - 7 * smooth(seg(t, 2.1, 2.45))
				local x, y = cos * r, sin * r
				local walk = window(t, 0.2, 0.1, 0.8, 0.1) + window(t, 2.05, 0.1, 2.4, 0.1)
				local give = wobble(t, hit, 0.26, 22, 6)
				pose(foes[i], x, y, 0, 1 - give, 1 + give, push[1])
				run(foes[i], t + i, walk)
				tint(foes[i], PALE, window(t, hit, 0.02, hit + 0.06, 0.16))
				for side = 0, 1 do
					local line = skids[i * 2 - side]
					local off = (side * 2 - 1) * 6
					local len = math.max(mix(push[2], push[3], out) - push[2] - 4, 0)
					local mid = push[2] + len / 2
					size(line, len, 3)
					put(line, cos * mid - sin * off, sin * mid + cos * off, push[1])
					alpha(line, mix(0.5, 0.25, seg(t, HIT + 0.75, 2.2)))
				end
			end
			jolt(ctx, wobble(t, HIT, 5, 60, 11), true)
		end
	end,
}

DEMOS.rewind = {
	len = 3.4,
	key = 1.81,
	build = function(ctx)
		local s = ctx.stage
		local A = AB.rewind
		local RUN, STOP = 0.4, 1.42
		local PRESS = 1.36
		local BACK = PRESS + A.Windup
		local HOME = BACK + 0.2
		local path = { -100, 24, -82, -84, -20, 88, 62, -6 }
		local x0, y0, xe, ye = path[1], path[2], path[7], path[8]
		local dashes = marks(s, "Step", K.WHITE, 2, 11, 9, 3, 0)
		local ghost = shape(s, "Ghost", K.ORANGE, 2, R * 2, R * 2, nil, 0)
		local rim = ring(s, "GhostRim", K.WHITE, 2)
		local clock = K.text(s, "Age", K.HEAVY, 15, K.WHITE, 2)
		clock.AnchorPoint, clock.ZIndex = CENTRE, 3
		clock.Text = ("-%g s"):format(A.Age)
		size(clock, 60, 18)
		put(clock, x0, y0 + R + 20)
		local outline = clock:FindFirstChildOfClass("UIStroke") :: UIStroke
		local empty = ring(s, "Empty", K.ORANGE, 2)
		local streaks = marks(s, "Streak", K.ORANGE, 3, 2, R * 2, R * 2)
		local swipe = arc(s, "Swipe", K.RED, 4)
		local foe = actor(s, "Enemy", K.BLUE, 5, true)
		local you = actor(s, "You", K.ORANGE, 6, true)
		local fx, fy = 118, -26
		local aim = heading(xe - fx, ye - fy)
		local strike = BACK + 0.08
		local arms: Keys = {
			{ strike - CB.SwingWindup, aim }, { strike - 0.08, aim + 105, outCubic }, { strike, aim + 100 },
			{ strike + 0.18, aim - 75, linear }, { strike + 0.4, aim - 95, outCubic }, { 2.7, aim - 10 },
		}
		local foeX: Keys = { { 0.75, ctx.hw + 30 }, { 1.3, fx, outCubic } }
		put(ghost, x0, y0)
		local steps = {} -- how far along the path each dash lies
		for i, d in dashes do
			steps[i] = (i - 0.2) / #dashes * 0.93 + 0.03
			local x, y = curve(path, steps[i])
			put(d, x, y, curveAngle(path, steps[i]))
		end
		-- Along the path: out at a run, then back over it in a blur.
		local function progress(t: number): number
			return if t < BACK then smooth(seg(t, RUN, STOP)) else 1 - smooth(seg(t, BACK, HOME))
		end
		return function(t)
			local f = progress(t)
			local x, y = curve(path, f)
			local returning = window(t, BACK, 0.03, HOME - 0.03, 0.05)
			local out = window(t, RUN, 0.15, STOP - 0.2, 0.2)
			local pop = wobble(t, HOME, 0.24, 26, 9)
			local dir = if t < STOP then curveAngle(path, math.min(f, 0.96)) else curveAngle(path, 0.96)
			if t >= HOME - 0.05 then
				dir = mix(curveAngle(path, 0.96), 0, smooth(seg(t, HOME - 0.05, HOME + 0.25)))
			end
			pose(you, x, y, dir, 1 - returning * 0.25 + pop, 1 - returning * 0.25 + pop)
			run(you, t, out)
			local charge = window(t, PRESS, A.Windup, BACK, 0.08)
			tint(you, PALE, math.max(charge * 0.7, returning, window(t, HOME, 0.01, HOME + 0.02, 0.25)))
			for i, b in streaks do
				local bx, by = curve(path, math.min(progress(t - i * 0.03), 1))
				put(b, bx, by)
				alpha(b, returning * (0.7 - i * 0.2))
			end
			for i, d in dashes do
				local laid = if t < BACK then seg(f, steps[i], steps[i] + 0.05) else 1
				alpha(d, laid * (0.5 + 0.5 * math.max(charge, returning)))
			end
			-- Where you were: marked as you leave it, bright through the wind-up.
			local kept = window(t, RUN + 0.1, 0.2, HOME - 0.04, 0.05)
			alpha(ghost, kept * (0.4 + 0.25 * charge))
			local beat = math.max(math.sin((t - PRESS) * 22), 0) * charge
			local landed = seg(t, HOME - 0.02, HOME + 0.42)
			if landed > 0 then
				ringAt(rim, x0, y0, mix(R, 44, outCubic(landed)), mix(7, 1, landed), 1 - landed)
			else
				ringAt(rim, x0, y0, R + 3 + beat * 5, 2.5, kept * 0.95)
			end
			clock.TextTransparency = 1 - math.max(kept, seg(t, HOME - 0.04, HOME))
			outline.Transparency = clock.TextTransparency
			ringAt(empty, xe, ye, R + 2, 3, seg(t, BACK + 0.02, BACK + 0.06) * 0.8)
			local swing = track(arms, t)
			local wx = track(foeX, t)
			pose(foe, wx, fy, swing)
			run(foe, t, window(t, 0.75, 0.1, 1.15, 0.1))
			heat(foe, window(t, strike - CB.SwingWindup, 0.12, strike + 0.18, 0.15))
			arcAt(swipe, wx, fy, 74, 22, swing + SWEEP, window(t, strike, 0.04, strike + 0.17, 0.2))
		end
	end,
}

DEMOS.barricade = {
	len = 3.4,
	key = 2.34,
	build = function(ctx)
		local s = ctx.stage
		local A = AB.barricade
		local STUD = 5.2 -- units per stud: the wall nearly fills the board, as it does a lane
		local UP = 0.62
		local HOME = -90
		local tall = math.min(A.Width * STUD, ctx.hh * 2 - 26)
		local THICK = 26
		local dust = marks(s, "Dust", K.WHITE, 2, 2, 0, 0)
		local you = actor(s, "You", K.ORANGE, 3, true)
		local wx = HOME + 16 + A.Ahead * STUD
		local wall = K.box(s, "Wall")
		wall.AnchorPoint, wall.ZIndex = CENTRE, 5
		local lip = K.box(wall, "Lip", K.NAVY, 0)
		lip.Position, lip.Size = UDim2.fromOffset(-K.INK, -K.INK), UDim2.new(1, K.INK * 2, 1, K.INK * 2 + K.LIP)
		K.corner(lip, 7)
		local face = K.box(wall, "Face", IRON, 0)
		face.Size, face.ZIndex, face.ClipsDescendants = UDim2.fromScale(1, 1), 2, true
		K.corner(face, 4)
		local crest = K.box(face, "Crest", K.WHITE, 0.72) -- the lit top band every plate has
		crest.Size = UDim2.new(1, 0, 0, 8)
		-- One lamp per blow it can take. Where a blow lands, one goes out and the wall cracks.
		local lamps: { Frame } = {}
		for i = 1, A.Hits do
			local lamp = shape(wall, "Lamp", K.ORANGE, 3, 10, 14, 3)
			lamp.Position = UDim2.fromScale(0.5, i / (A.Hits + 1))
			K.stroke(lamp, K.NAVY, 2)
			lamps[i] = lamp
		end
		local shown = math.clamp(A.Hits - 1, 1, 2) -- it is still standing at the end
		local order = { math.ceil(A.Hits / 2), A.Hits, 1 }
		-- Forks running in from the struck side: x, y, length and turn of each piece.
		local fork = { { 7, 1, 14, -20 }, { -6, 7, 16, -28 }, { 3, -9, 20, 50 }, { 4, 13, 18, -58 } }
		local cracks: { { Frame } } = {}
		for i = 1, shown do
			local set = {}
			for j, c in fork do
				local bar = shape(wall, "Crack", K.NAVY, 4, c[3], 4, 0, 0)
				bar.Position = UDim2.new(0.5, c[1], order[i] / (A.Hits + 1), c[2])
				bar.Rotation = c[4]
				set[j] = bar
			end
			cracks[i] = set
		end
		local chips = burst(s, "Chip", K.WHITE, 6, 5)
		local foe = actor(s, "Enemy", K.BLUE, 7, true)
		local touch = wx + THICK / 2 + K.INK + R + 2 -- standing against the wall
		local stand = touch + 13 -- a hammer's length off it
		local MEET = 1.06
		local first, gap = 1.62, 0.5
		local xs: Keys = {
			{ 0.55, ctx.hw + 24 }, { MEET, touch, linear }, { MEET + 0.18, stand + 8, outCubic }, { MEET + 0.34, stand },
		}
		local ys: Keys = { { MEET + 0.18, 0 } }
		local swings: Keys = { { MEET + 0.06, 276 } }
		for i = 1, shown do
			local hit = first + (i - 1) * gap
			local y = (order[i] / (A.Hits + 1) - 0.5) * tall
			table.insert(ys, { hit - 0.18, y })
			table.insert(swings, { hit - 0.1, 300, outCubic })
			table.insert(swings, { hit, 178, inQuad })
			table.insert(swings, { hit + 0.18, 215, outCubic })
			if i < shown then
				table.insert(ys, { hit + 0.12, y })
			end
		end
		local arms: Keys = { { 0.3, 0 }, { UP - 0.05, -80, outCubic }, { UP + 0.04, 6, inQuad }, { UP + 0.2, 6 }, { 1.3, -62 } }
		return function(t)
			local shove = wobble(t, MEET, -3, 40, 12)
			local hits = 0
			for i = 1, shown do
				local at = first + (i - 1) * gap
				shove += wobble(t, at, -5, 40, 12)
				if t >= at then
					hits = i
				end
				lamps[order[i]].BackgroundColor3 = K.ORANGE:Lerp(K.NAVY, seg(t, at, at + 0.05) * 0.8)
				for j, bar in cracks[i] do
					alpha(bar, seg(t, at + j * 0.012, at + j * 0.012 + 0.03))
				end
			end
			-- Out of the floor from the middle, a little past its size, and home.
			local rise = outBack(seg(t, UP, UP + 0.26))
			wall.Visible = t >= UP
			put(wall, wx + shove, -2)
			size(wall, mix(10, THICK, rise), tall * mix(0.15, 1, rise))
			local puff = seg(t, UP + 0.05, UP + 0.65)
			for i, d in dust do
				local wide = mix(20, 60, outCubic(puff))
				size(d, wide, wide)
				put(d, wx, (i * 2 - 3) * tall * 0.44)
				alpha(d, if puff > 0 then 0.32 * (1 - puff) else 0)
			end
			local plant = window(t, 0.35, 0.2, UP - 0.03, 0.06)
			local set = wobble(t, UP, 0.16)
			pose(you, HOME - plant * 5, 0, track(arms, t), 1 - plant * 0.12 + set, 1 + plant * 0.08 - set)
			local bump = wobble(t, MEET, 0.32, 26, 9)
			pose(foe, track(xs, t) + wobble(t, first, 4) + wobble(t, first + gap, 4), track(ys, t), track(swings, t), 1 - bump, 1 + bump)
			run(foe, t, window(t, 0.5, 0.05, MEET - 0.03, 0.03))
			heat(foe, window(t, first - 0.3, 0.15, first + (shown - 1) * gap, 0.1))
			local last = math.max(hits, 1)
			local at = first + (last - 1) * gap
			burstAt(chips, wx + THICK / 2 + 2, (order[last] / (A.Hits + 1) - 0.5) * tall, 34, seg(t, at, at + 0.34), -70, 140)
			jolt(ctx, if hits > 0 then wobble(t, at, -3, 60, 13) else wobble(t, UP + 0.1, 2, 60, 13))
		end
	end,
}

-- Seen from the side, because the point is height.
DEMOS.pad = {
	len = 3.1,
	key = 1.79,
	side = true,
	build = function(ctx)
		local s = ctx.stage
		local feet = GROUND - R - K.INK
		local padX = -66
		local base = shape(s, "Pad", IRON, 4, 54, 9, 4)
		K.stroke(base, K.NAVY, K.INK)
		local glow = shape(s, "PadLight", K.ORANGE, 4, 44, 7, 3)
		K.stroke(glow, K.NAVY, K.INK)
		local arrows: { { Frame } } = {}
		for i = 1, 2 do
			arrows[i] = marks(s, "Arrow", K.WHITE, 3, 2, 18, 5, 0)
		end
		local dots = marks(s, "Dot", K.WHITE, 2, 11, 5, 5)
		local foe = actor(s, "Enemy", K.BLUE, 5, false)
		local you = actor(s, "You", K.ORANGE, 6, true)
		local streaks = marks(s, "Streak", K.WHITE, 3, 2, 3.5, 30, 0)
		local shock = shape(s, "Shock", K.WHITE, 3, 0, 0)
		local dust = burst(s, "Dust", K.WHITE, 4, 6)
		local UP, TOP, DIVE, LAND = 0.98, 1.46, 1.68, 1.88
		local landX = 98
		-- Onto the pad, then the flight: up fast, a held breath at the top, down hard.
		local xs: Keys = { { 0.2, -ctx.hw - 20 }, { 0.72, padX, linear } }
		local ys: Keys = { { 0.52, feet }, { 0.64, feet - 16, outCubic }, { 0.74, feet - 9, inQuad }, { 0.94, feet - 5 }, { UP, feet - 9, inQuad } }
		local arch = { padX, feet - 9, -34, -62, 66, -62, landX, feet }
		local flight: Keys = { { UP, 0 }, { TOP, 0.47, outQuad }, { DIVE, 0.58, linear }, { LAND, 1, inQuad } }
		put(base, padX, GROUND - 3)
		put(shock, landX, GROUND + 1.5)
		for i, d in dots do
			put(d, curve(arch, i / (#dots + 1)))
		end
		local arms: Keys = { { 1.1, 0 }, { TOP + 0.06, -128, outCubic }, { DIVE, -140 }, { LAND, 42, inQuad }, { LAND + 0.5, 42 }, { LAND + 0.8, 0 } }
		return function(t)
			local x, y = track(xs, t), track(ys, t)
			if t >= UP then
				x, y = curve(arch, track(flight, t))
			end
			local rising = window(t, UP, 0.04, TOP - 0.25, 0.2)
			local diving = window(t, DIVE, 0.08, LAND - 0.02, 0.02)
			local crouch = window(t, 0.74, 0.16, UP - 0.03, 0.03)
			local flat = wobble(t, LAND - 0.02, 0.4, 24, 9)
			local sy = 1 + (rising + diving) * 0.22 - crouch * 0.3 - flat
			pose(you, x, y + (1 - sy) * R * (if crouch > 0 or t > LAND then 1 else 0), track(arms, t), 2 - sy, sy, 0)
			-- The plate gives under you, then throws.
			local press = crouch * 5 - window(t, UP - 0.01, 0.03, UP + 0.03, 0.2) * 8
			put(glow, padX, GROUND - 9 + press)
			glow.BackgroundColor3 = K.ORANGE:Lerp(PALE, window(t, UP - 0.02, 0.02, UP + 0.05, 0.3) * 0.8)
			for i, pair in arrows do
				local fired = seg(t, UP, UP + 0.4)
				local idle = (t * 1.6 + i * 0.5) % 1
				local lift = if fired > 0 then outCubic(fired) * 34 + i * 13 else idle * 26 + 4
				local a = if fired > 0 then 1 - fired else math.sin(idle * math.pi) * (1 - seg(t, 0.6, 0.75))
				if t > 2.3 then -- armed again for whoever comes next
					a = math.sin(idle * math.pi) * seg(t, 2.3, 2.5)
					lift = idle * 26 + 4
				end
				for side, bar in pair do
					put(bar, padX + (side * 2 - 3) * 6.5, GROUND - 16 - lift, (side * 2 - 3) * 38)
					alpha(bar, a)
				end
			end
			for i, d in dots do
				local f = i / (#dots + 1)
				alpha(d, 0.75 * seg(if t < UP then 0 else track(flight, t), f + 0.05, f + 0.1 - f * 0.05))
			end
			for i, b in streaks do
				size(b, 3.5, 30 * math.max(rising, diving))
				put(b, x + (i * 2 - 3) * 9 + (if diving > 0 then -20 else -14), y + (if diving > 0 then -32 else 34), if diving > 0 then -32 else 24)
				alpha(b, math.max(rising, diving) * 0.8)
			end
			-- They can only watch you go over.
			local duck = window(t, 1.2, 0.12, 1.6, 0.3)
			pose(foe, 14, feet + duck * 3, 0, 1 + duck * 0.12, 1 - duck * 0.18)
			local f = seg(t, LAND, LAND + 0.42)
			size(shock, mix(30, 96, outCubic(f)), mix(9, 2, f))
			alpha(shock, if f > 0 then 1 - f else 0)
			burstAt(dust, landX, GROUND - 4, 40, seg(t, LAND, LAND + 0.36), 188, 164)
			jolt(ctx, wobble(t, UP, 2.5, 60, 13) + wobble(t, LAND, 5, 55, 11), true)
		end
	end,
}

DEMOS.tether = {
	len = 3.2,
	key = 1.62,
	build = function(ctx)
		local s = ctx.stage
		local A = AB.tether
		local LINKS = 9
		local FIRE = 0.72
		local LATCH = FIRE + A.Windup
		local LET_GO = LATCH + math.clamp(A.Duration, 0.8, 1.35)
		local hx, hy = -84, 6
		local LEASH = 106
		local limit = ring(s, "Leash", K.WHITE, 2)
		local cord = shape(s, "Cord", K.NAVY, 3, 0, 5, 0)
		local links: { Frame }, rims: { UIStroke? } = {}, {}
		for i = 1, LINKS do
			-- Alternately face on (a loop) and edge on (a bar), as a chain lies.
			local loop = i % 2 == 1
			links[i] = shape(s, "Link" .. i, if loop then K.NAVY else K.STEEL:Lerp(PALE, 0.35), if loop then 4 else 5, if loop then 11 else 12, if loop then 7 else 4, if loop then nil else 0)
			rims[i] = if loop then K.stroke(links[i], K.WHITE, 2.5) else nil
		end
		local foe = actor(s, "Enemy", K.BLUE, 6, false)
		local you = actor(s, "You", K.ORANGE, 6, true)
		local heave = marks(s, "Heave", K.WHITE, 5, 3, 10, 3, 0)
		local snap = burst(s, "Snap", K.WHITE, 4, 6)
		local edge = hx + LEASH
		local xs: Keys = {
			{ 0.2, -34 }, { 0.5, -26, inQuad }, { LATCH, 2, linear }, { LATCH + 0.2, edge + 9, linear }, { LATCH + 0.36, edge - 4, outCubic },
			{ LATCH + 0.5, edge }, { LET_GO, edge + 3 }, { LET_GO + 0.36, 112, outCubic }, { LET_GO + 0.6, 118 },
		}
		-- The hammer is held back: the chain comes from the other hand.
		local arms: Keys = { { 0.4, -75 }, { FIRE - 0.04, -50, outCubic }, { FIRE + 0.08, -140, outCubic }, { LATCH + 0.3, -120 }, { LET_GO, -115 }, { LET_GO + 0.12, -160, outCubic }, { LET_GO + 0.6, -60 } }
		return function(t)
			local held = window(t, LATCH + 0.16, 0.1, LET_GO, 0.03)
			local x = track(xs, t) + math.sin(t * 41) * 1.6 * held
			local y = 4 + math.sin(t * 17) * 2.5 * held
			-- You dig in and lean away while they pull.
			local pull = wobble(t, LATCH + 0.18, 6, 24, 7) - held * 5
			pose(you, hx + pull, hy, track(arms, t), 1 + held * 0.05, 1, 0)
			local go = window(t, 0.25, 0.1, LATCH, 0.05) + window(t, LET_GO, 0.03, LET_GO + 0.3, 0.1)
			pose(foe, x, y, 0, 1 + held * 0.2 + wobble(t, LET_GO, 0.16), 1 - held * 0.13 - wobble(t, LET_GO, 0.16), math.sin(t * 19) * 8 * held)
			run(foe, t, math.max(go, held * 0.6))
			for i, b in heave do
				local beat = (t * 3.4 + i / 3) % 1
				put(b, x + R + 9 + beat * 9, y + (i - 2) * 10, (i - 2) * 18)
				alpha(b, held * (1 - beat))
			end
			ringAt(limit, hx, hy, LEASH + R + 6, 3, math.max(window(t, LATCH, 0.15, LET_GO, 0.3) * (0.35 + 0.3 * math.max(math.sin(t * 10), 0)), 0.18 * seg(t, LET_GO, LET_GO + 0.3)))
			-- The chain: out from the hand, slack at first, straight at the leash; its links drop when it goes.
			local shot = outCubic(seg(t, FIRE, LATCH))
			local fall = seg(t, LET_GO, LET_GO + 0.5)
			local ax, bx = hx + pull + R, mix(hx + R, (if t < LET_GO then x else edge) - R, shot)
			local by = mix(hy, if t < LET_GO then y else 4, shot)
			local sag = 15 * shot * (1 - seg(x, 0, edge)) * (if t < LET_GO then 1 else 0)
			local live = t >= FIRE and fall < 1
			cord.Visible = live and fall == 0 and sag < 2
			local span = math.max(bx - ax, 0)
			put(cord, (ax + bx) / 2, (hy + by) / 2, heading(span, by - hy))
			size(cord, span, 5)
			for i, l in links do
				local f = (i - 0.5) / LINKS
				l.Visible = live
				local spread = outCubic(fall) * (if i % 2 == 0 then 13 else -11)
				put(l, mix(ax, bx, f) + (f - 0.5) * -30 * outCubic(fall), mix(hy, by, f) + sag * 4 * f * (1 - f) + spread,
					math.deg(math.atan(sag * 4 * (1 - 2 * f) / math.max(span, 1))) + fall * (i * 53 - 200))
				size(l, (if i % 2 == 1 then 11 else 12) * math.clamp(span / 60, 0.3, 1), if i % 2 == 1 then 7 else 4)
				alpha(l, 1 - fall)
				local rim = rims[i]
				if rim then
					rim.Transparency = fall
				end
			end
			burstAt(snap, if t < LET_GO then x - R else mix(hx, edge, 0.5), if t < LET_GO then y else 5, 28,
				if t < LET_GO then seg(t, LATCH, LATCH + 0.28) else seg(t, LET_GO, LET_GO + 0.3), 30)
			tint(foe, PALE, window(t, LATCH, 0.02, LATCH + 0.05, 0.15))
			jolt(ctx, wobble(t, LATCH + 0.18, 3, 55, 12))
		end
	end,
}

DEMOS.slick = {
	len = 3.4,
	key = 1.66,
	build = function(ctx)
		local s = ctx.stage
		local A = AB.slick
		local BIG = 25 -- the first puddle; the trail's keep their true size beside it
		local small = BIG * A.TrailRadius / A.Radius
		local path = { -ctx.hw - 30, 16, -10, 38, 84, 42, 100, -42 }
		local at = { 0.4, 0.51, 0.59, 0.67, 0.75, 0.83, 0.91 }
		local START, STOP = 0.1, 1.3
		-- All the rims lie under all the oil, so the puddles run together into one trail.
		local rims: { Frame }, oil: { Frame }, laid: { number } = {}, {}, {}
		for i, f in at do
			local r = if i == 1 then BIG else small
			rims[i] = shape(s, "Rim" .. i, K.ORANGE, 2, 0, 0)
			oil[i] = shape(s, "Oil" .. i, A.Color, 3, 0, 0)
			put(rims[i], curve(path, f))
			put(oil[i], curve(path, f))
			laid[i] = r
		end
		local gx, gy = curve(path, at[1])
		local glint = shape(s, "Glint", K.WHITE, 4, 14, 4, nil, 0)
		put(glint, gx - 7, gy - 12, -24)
		local scuffs = marks(s, "Scuff", K.WHITE, 4, 2, 0, 3, 0)
		local foe = actor(s, "Enemy", K.BLUE, 5, true)
		local you = actor(s, "You", K.ORANGE, 6, true)
		-- The enemy runs your line until the oil, then keeps the direction they had.
		local LAG = 0.5
		local function runner(t: number): number
			return seg(t, START, STOP)
		end
		local lost = at[1] - 0.07
		local slipT = START + LAG + lost * (STOP - START)
		local sx, sy = curve(path, lost)
		local drift = curveAngle(path, lost)
		local dirX, dirY = math.cos(math.rad(drift + 6)), math.sin(math.rad(drift + 6))
		local room = 126 - sx
		return function(t)
			local f = runner(t)
			local x, y = curve(path, f)
			local dir = curveAngle(path, math.min(f, 0.97))
			local going = window(t, START, 0.05, STOP - 0.15, 0.15)
			local look = smooth(seg(t, STOP + 0.05, STOP + 0.35)) -- then turn to watch
			pose(you, x, y, dir + look * 215, 1 - wobble(t, STOP, 0.14), 1 + wobble(t, STOP, 0.14), 0)
			run(you, t, going)
			for i, rim in rims do
				local born = START + at[i] * (STOP - START)
				local d = laid[i] * 2 * outBack(seg(t, born, born + 0.22))
				size(rim, if t > born then d + 5 else 0, if t > born then d + 5 else 0)
				size(oil[i], d, d)
				oil[i].Visible = t > born
				rim.Visible = t > born
			end
			alpha(glint, 0.75 * seg(t, START + at[1] * (STOP - START) + 0.15, START + at[1] * (STOP - START) + 0.3))
			if t < slipT then
				local g = runner(t - LAG)
				local ex, ey = curve(path, g)
				pose(foe, ex, ey, curveAngle(path, g))
				run(foe, t, 1)
			else
				local slide = outCubic(seg(t, slipT, slipT + 1.15))
				local sway = math.sin(slide * 11) * (1 - slide)
				pose(foe, sx + dirX * room * slide, sy + dirY * room * slide, drift + 540 * slide, 1 + sway * 0.16, 1 - sway * 0.16, drift)
			end
			local slide = outCubic(seg(t, slipT, slipT + 1.15))
			local len = room * slide
			for i, m in scuffs do
				local off = (i * 2 - 3) * 7
				size(m, len, 3)
				put(m, sx + dirX * len / 2 - dirY * off, sy + dirY * len / 2 + dirX * off, drift + 6)
				alpha(m, mix(0.45, 0.25, seg(t, slipT + 1, slipT + 1.6)))
			end
		end
	end,
}

DEMOS.throw = {
	len = 3.3,
	key = 1.32,
	build = function(ctx)
		local s = ctx.stage
		local A = AB.throw
		local FREE = 0.82
		local HIT = FREE + 0.24
		local BACK = FREE + math.clamp(A.HitReturn, 0.6, 1.6)
		local HY = 0
		local hx, ex = -98, 74 -- your hand's side, and where it hits
		local lane = marks(s, "Lane", K.WHITE, 2, 8, 9, 3, 0)
		local foe = actor(s, "Enemy", K.BLUE, 4, false)
		local you = actor(s, "You", K.ORANGE, 5, true)
		local swoosh = arc(s, "Swoosh", K.WHITE, 6)
		-- The thrown hammer, spun about its balance point near the head.
		local thrown = K.box(s, "Thrown")
		thrown.AnchorPoint, thrown.ZIndex, thrown.Size = CENTRE, 7, UDim2.fromOffset(40, 40)
		local handle = shape(thrown, "Handle", IRON, 1, 20, 6, 0)
		seat(handle, 12, 20)
		K.stroke(handle, K.NAVY, 2.5)
		local top = shape(thrown, "Head", K.WHITE, 2, 13, 24, 3)
		seat(top, 27, 20)
		K.stroke(top, K.NAVY, 2.5)
		local stars = marks(s, "Star", K.WHITE, 8, 3, 6, 6, 0)
		local hit = burst(s, "Hit", K.WHITE, 3, 7)
		local pace = 96 -- units per second at a run
		local slowEnd = math.min(HIT + 0.3 + A.SlowTime, 2.7)
		local xs: Keys = {
			{ 0.2, ex + pace * (HIT - 0.2) }, { HIT, ex, linear }, { HIT + 0.16, ex + 17, outCubic }, { HIT + 0.16 + A.Stun, ex + 17 },
			{ slowEnd, ex + 17 - pace * A.Slow * (slowEnd - HIT - 0.16 - A.Stun), linear },
		}
		local arms: Keys = { { 0.45, 0 }, { FREE - 0.08, -130, outCubic }, { FREE + 0.02, 30, inQuad }, { FREE + 0.3, 10 }, { BACK, 0 }, { BACK + 0.08, 48, outCubic }, { BACK + 0.35, -40 }, { BACK + 0.6, -30 } }
		return function(t)
			local gone = t >= FREE and t < BACK
			local catch = wobble(t, BACK, 0.2, 26, 9)
			local lean = window(t, 0.45, 0.25, FREE - 0.06, 0.05)
			pose(you, hx - lean * 6 + wobble(t, FREE, 8, 20, 9), HY, track(arms, t), 1 - lean * 0.12 + catch, 1 + lean * 0.08 - catch)
			-- An empty hand: only the outline of where the hammer was.
			for _, f in you.hammer do
				alpha(f, if gone then 0 else 1)
			end
			for _, rim in you.rims do
				rim.Color, rim.Transparency = if gone then K.WHITE else K.NAVY, if gone then 0.72 else 0
			end
			local out = seg(t, FREE, HIT)
			local home = seg(t, HIT + 0.1, BACK)
			local from = hx + REACH
			local px = if home > 0 then mix(ex - 14, from, home * home) else mix(from, ex - 14, out)
			local lift = math.sin(home * math.pi) * -30
			thrown.Visible = gone
			put(thrown, px, HY + lift, t * 1150)
			swoosh.f.Visible = gone
			arcAt(swoosh, px, HY + lift, 26, 6, t * 1150 + 180, if home > 0 then 0.35 else 0.8)
			for i, d in lane do
				local dx = mix(from + 4, ex - 30, (i - 0.5) / #lane)
				put(d, dx, HY)
				alpha(d, seg(px, dx, dx + 6) * 0.8 * (if t < FREE then 0 else mix(1, 0.35, seg(t, HIT + 0.25, HIT + 0.75))))
			end
			local x = track(xs, t)
			local dazed = window(t, HIT, 0.02, slowEnd - 0.1, 0.25)
			local stunned = window(t, HIT, 0.02, HIT + 0.16 + A.Stun, 0.1)
			local walk = window(t, 0.2, 0.05, HIT, 0.02)
			local bump = wobble(t, HIT, 0.3, 26, 8)
			-- A slowed step drags: half the rhythm of the run, and it sways.
			local drag = (dazed - stunned) * math.sin(t * 9)
			pose(foe, x + math.sin(t * 46) * 2 * stunned, HY + drag * 3, 180, 1 - bump + drag * 0.05, 1 + bump - drag * 0.05)
			run(foe, t, walk)
			tint(foe, K.STEEL, dazed * 0.55 - window(t, HIT, 0.01, HIT + 0.03, 0.1))
			for i, st in stars do
				local a = t * 5 + i * math.pi * 2 / 3
				put(st, x + math.cos(a) * 19, HY - 17 + math.sin(a) * 6, 45)
				alpha(st, dazed)
			end
			burstAt(hit, ex - 12, HY, 40, seg(t, HIT, HIT + 0.34), 12)
			jolt(ctx, wobble(t, HIT, 4, 60, 12))
		end
	end,
}

DEMOS.mine = {
	len = 3.5,
	key = 2.3,
	build = function(ctx)
		local s = ctx.stage
		local A = AB.mine
		local mx, my = 6, 8
		local SET = 0.55
		local ARMED = SET + math.clamp(A.Arm, 0.5, 1.2)
		local SNAP = ARMED + 0.55
		local reach = 34
		local timer = ring(s, "Arming", K.WHITE, 2)
		local alarm = ring(s, "Alarm", K.RED, 2)
		local plate = shape(s, "Mine", IRON, 3, 26, 26)
		K.stroke(plate, K.NAVY, K.INK)
		local dome = shape(s, "Dome", K.RED, 4, 13, 13)
		K.stroke(dome, K.NAVY, 2)
		local foe = actor(s, "Enemy", K.BLUE, 5, false)
		local TEETH = 6
		local teeth: { Frame } = {}
		for i = 1, TEETH do
			local tooth = shape(s, "Tooth" .. i, IRON, 6, 9, 13, 2)
			K.stroke(tooth, K.NAVY, 2.5)
			teeth[i] = tooth
		end
		local you = actor(s, "You", K.ORANGE, 7, true)
		local shock = burst(s, "Shock", K.RED, 4, 6)
		local xs: Keys = { { SET + 0.08, mx }, { SET + 0.7, -94 }, { SET + 0.8, -96 } }
		local foeX: Keys = { { SNAP - 0.75, ctx.hw + 26 }, { SNAP, mx, linear } }
		return function(t)
			local stoop = window(t, 0.25, 0.18, SET, 0.12)
			local leave = window(t, SET + 0.1, 0.1, SET + 0.55, 0.15)
			local face = mix(90, 180, smooth(seg(t, SET + 0.02, SET + 0.2))) + 180 * smooth(seg(t, SET + 0.75, SET + 1))
			pose(you, track(xs, t), my, face, 1 + stoop * 0.14, 1 - stoop * 0.16)
			run(you, t, leave)
			local placed = outBack(seg(t, SET - 0.05, SET + 0.15))
			local shut = seg(t, SNAP, SNAP + 0.06)
			plate.Visible, dome.Visible = t >= SET - 0.05, t >= SET - 0.05
			put(plate, mx, my)
			put(dome, mx, my)
			size(plate, 26 * placed, 26 * placed)
			-- Dull while it arms; then the once-a-beat blink it has in the arena.
			local since = t - ARMED
			local blink = if since < 0 then 0 else 1 - seg(since % 0.42, 0.14, 0.3)
			dome.BackgroundColor3 = K.STEEL:Lerp(K.RED, if t >= SNAP then 1 else blink)
			size(dome, (12 + blink * 3) * placed, (12 + blink * 3) * placed)
			local wait = seg(t, SET + 0.15, ARMED)
			ringAt(timer, mx, my, mix(reach, 15, wait), 2.5, if wait > 0 and wait < 1 then 0.35 + wait * 0.4 else 0)
			if t < SNAP then
				local p = seg(since % 0.42, 0, 0.4)
				ringAt(alarm, mx, my, mix(16, reach, outCubic(p)), 3, if since >= 0 then 1 - p else 0)
			else
				local p = seg(t, SNAP, SNAP + 0.4)
				ringAt(alarm, mx, my, mix(20, 58, outCubic(p)), mix(9, 1, p), 1 - p)
			end
			burstAt(shock, mx, my, 42, seg(t, SNAP + 0.02, SNAP + 0.36), 30)
			-- Teeth lie open round the plate, then stand up shut round whoever stepped in.
			local open = 15 * placed
			local grip = wobble(t, SNAP + 0.05, 3, 40, 11)
			for i, tooth in teeth do
				local deg = (i - 0.5) * 360 / TEETH
				local r = mix(open, R + 7, outCubic(shut)) + grip
				tooth.Visible = t >= SET - 0.05
				tooth.ZIndex = if shut > 0 then 6 else 2
				size(tooth, mix(9, 12, shut) * placed, mix(8, 9, shut) * placed)
				put(tooth, mx + math.cos(math.rad(deg)) * r, my + math.sin(math.rad(deg)) * r, deg)
				tooth.BackgroundColor3 = IRON:Lerp(K.WHITE, shut * 0.55)
			end
			-- Rooted: they strain against it and get nowhere.
			local strain = window(t, SNAP + 0.14, 0.05, SNAP + 0.1 + A.Root, 0.15)
			local bump = wobble(t, SNAP, 0.26, 26, 9)
			local walk = window(t, SNAP - 0.75, 0.05, SNAP, 0.01)
			pose(foe, track(foeX, t) + math.sin(t * 34) * 2 * strain, my, 180, 1 + strain * 0.08 - bump, 1 - strain * 0.05 + bump, math.sin(t * 27) * 8 * strain)
			run(foe, t, walk)
			tint(foe, PALE, window(t, SNAP, 0.01, SNAP + 0.05, 0.14))
			jolt(ctx, wobble(t, SNAP, 4, 60, 12))
		end
	end,
}

-- Runner -------------------------------------------------------------------------------------------

-- What the pieces stand on, which stays put while they fade from one loop to the next: faint touchlines,
-- the halfway line and its circle, or the floor seen from the side.
local function markings(root: Frame, ctx: Ctx, unit: number, side: boolean?)
	if side then
		local top = 0.5 + GROUND / (ctx.hh * 2)
		local earth = K.box(root, "Ground", K.STEEL, 0.45)
		earth.Position, earth.Size = UDim2.fromScale(0, top), UDim2.fromScale(1, 1 - top)
		local line = K.box(root, "GroundLine", K.WHITE, 0.25)
		line.Position, line.Size = UDim2.fromScale(0, top), UDim2.fromScale(1, 1.5 / ctx.hh)
		return
	end
	local function mark(name: string, w: number, h: number, a: number): Frame
		local f = K.box(root, name, K.WHITE, 1 - a)
		f.AnchorPoint, f.Position, f.Size = CENTRE, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(w / (ctx.hw * 2), h / (ctx.hh * 2))
		return f
	end
	K.stroke(mark("Touchlines", ctx.hw * 2 - 14, ctx.hh * 2 - 14, 0), K.WHITE, 2 * unit, 0.9)
	mark("Halfway", 2, ctx.hh * 2 - 14, 0.1)
	local spot = mark("Spot", 76, 76, 0)
	K.corner(spot)
	K.stroke(spot, K.WHITE, 2 * unit, 0.9)
end

-- Whether any of `f` can be seen: shown all the way up, and inside whatever clips it.
local function onScreen(f: GuiObject): boolean
	local lo, hi = f.AbsolutePosition, f.AbsolutePosition + f.AbsoluteSize
	local up: Instance? = f
	while up do
		if up:IsA("GuiObject") then
			if not up.Visible then
				return false
			end
			if up.ClipsDescendants then
				lo, hi = lo:Max(up.AbsolutePosition), hi:Min(up.AbsolutePosition + up.AbsoluteSize)
			end
		elseif up:IsA("LayerCollector") then
			lo, hi = lo:Max(up.AbsolutePosition), hi:Min(up.AbsolutePosition + up.AbsoluteSize)
			return up.Enabled and hi.X > lo.X and hi.Y > lo.Y
		end
		up = up.Parent
	end
	return false
end

-- Draws ability `id` in the w x h area at `parent`'s top left, replacing any diagram already there.
-- The returned function stops it on the frame it has reached; destroying the area stops it too.
function AbilityDemo.mount(parent: GuiObject, id: string, w: number, h: number): () -> ()
	local old = parent:FindFirstChild("AbilityDemo")
	if old then
		old:Destroy()
	end
	local root = K.box(parent, "AbilityDemo")
	root.ClipsDescendants = true
	root.Size = UDim2.fromOffset(w, h)
	local unit = math.min(w / MIN_W, h / MIN_H)
	local play = Instance.new("CanvasGroup") -- fades the pieces as one, and clips the turned ones
	play.Name = "Play"
	play.BackgroundTransparency, play.BorderSizePixel = 1, 0
	play.Size, play.ZIndex = UDim2.fromScale(1, 1), 2
	play.Parent = root
	local stage = K.box(play, "Stage")
	stage.Position, stage.Size = UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(SPAN, SPAN) -- its top left is the centre
	local scale = Instance.new("UIScale")
	scale.Scale = unit
	scale.Parent = stage
	local ctx: Ctx = { stage = stage, hw = w / unit / 2, hh = h / unit / 2 }

	local demo = DEMOS[id]
	markings(root, ctx, unit, demo ~= nil and demo.side)
	if not demo then
		return function() end
	end
	local draw, len = demo.build(ctx), demo.len
	if ShieldFx.reducedMotion() then
		draw(demo.key)
		return function() end
	end

	local t = 0
	local function show()
		play.GroupTransparency = 1 - window(t, 0, FADE_IN, len - FADE_OUT, FADE_OUT)
		draw(t)
	end
	show()
	local conn: RBXScriptConnection? = nil
	local function stop()
		if conn then
			conn:Disconnect()
			conn = nil
		end
	end
	conn = RunService.RenderStepped:Connect(function(dt: number)
		if onScreen(root) then
			t = (t + math.min(dt, 0.1)) % len -- a hitch shouldn't skip the point of it
			show()
		end
	end)
	root.Destroying:Connect(stop)
	return stop
end

return AbilityDemo
