--!strict
-- Local studs, origin at the kick-off spot on the floor. The long sides are
-- discontinuities. Everywhere else the height is piecewise linear in X.
local PressRules = {}
export type Vec = { X: number, Y: number, Z: number }
export type Layout = {
	X: number, Z: number, Length: number, Width: number, Height: number, Run: number,
	DropInset: number, BallY: number, Clearance: number, Corner: number, Flank: number,
	RootClearance: number, RiseSpeed: number, FallSpeed: number,
	DetourReach: number, DetourChance: number, FlankChance: number, FuseReserve: number,
}
export type Graph = { nodes: { Vec }, distances: { { number } }, edges: { { number } }, layout: Layout }

local function point(x: number, y: number, z: number): Vec
	return { X = x, Y = y, Z = z }
end

function PressRules.height(p: Layout, x: number, z: number): number
	if math.abs(math.abs(z) - p.Z) > p.Width / 2 then
		return 0
	end
	local run = math.abs(math.abs(x) - p.X) - p.Length / 2
	return p.Height * (1 - math.clamp(run / p.Run, 0, 1))
end

-- Move away from the drop edge on the same surface. In particular, don't
-- project a floor pickup onto the top of a bed beside it.
local function inset(p: Layout, x: number, z: number, margin: number): Vec
	local h = PressRules.height(p, x, z)
	if math.abs(math.abs(x) - p.X) <= p.Length / 2 + p.Run then
		local dz = math.abs(z) - p.Z
		local edge = p.Width / 2
		if math.abs(math.abs(dz) - edge) < margin then
			z = math.sign(z) * (p.Z + math.sign(dz) * (if math.abs(dz) <= edge then edge - margin else edge + margin))
		end
	end
	return point(x, h, z)
end

function PressRules.drop(p: Layout, at: Vec): Vec
	local spot = inset(p, at.X, at.Z, p.DropInset)
	if at.Y < spot.Y then -- a void fall or an invalid position inside a solid
		return point(0, p.BallY, 0)
	end
	spot.Y += p.BallY
	return spot
end

-- Clip the parameter of a line to one axis-aligned slab.
local function interval(a: number, d: number, centre: number, half: number): (number, number)
	if d == 0 then
		if math.abs(a - centre) <= half then
			return 0, 1
		end
		return 1, 0
	end
	local t1, t2 = (centre - half - a) / d, (centre + half - a) / d
	return math.max(0, math.min(t1, t2)), math.min(1, math.max(t1, t2))
end

local signs = { -1, 1 }
-- Check the whole sweep, including slow entry and origins inside a solid.
-- Extrema of surface minus root height occur at a side, crest or endpoint.
function PressRules.clear(p: Layout, a: Vec, b: Vec, margin: number, arc: number?): boolean
	if math.min(a.Y, b.Y) < margin then
		return false
	end
	if math.min(a.Y, b.Y) > p.Height + margin then
		return true
	end
	local dx, dy, dz = b.X - a.X, b.Y - a.Y, b.Z - a.Z
	for _, sx in signs do
		local cx = sx * p.X
		local x0, x1 = interval(a.X, dx, cx, p.Length / 2 + p.Run)
		if x0 > x1 then
			continue
		end
		for _, sz in signs do
			local z0, z1 = interval(a.Z, dz, sz * p.Z, p.Width / 2)
			local lo, hi = math.max(x0, z0), math.min(x1, z1)
			if lo > hi then
				continue
			end
			for _, t in { lo, hi } do
				if a.Y + dy * t + (arc or 0) * t * (1 - t) < PressRules.height(p, a.X + dx * t, sz * p.Z) + margin then
					return false
				end
			end
			if dx ~= 0 then
				for _, side in signs do
					local t = (cx + side * p.Length / 2 - a.X) / dx
					if lo < t and t < hi and a.Y + dy * t + (arc or 0) * t * (1 - t) < p.Height + margin then
						return false
					end
				end
			end
		end
	end
	return true
end

function PressRules.validTravel(p: Layout, a: Vec, b: Vec, elapsed: number, tolerance: number, gravity: number): boolean
	local dy = b.Y - a.Y
	if math.abs(dy) > (if dy > 0 then p.RiseSpeed else p.FallSpeed) * elapsed + tolerance then
		return false
	end
	-- A network gap can replace a legal jump off a deck with a chord
	-- through its corner. Allow gravity's curve only when leaving or
	-- arriving on a raised surface. Never excuse entry inside a solid.
	local raised = PressRules.height(p, a.X, a.Z) > 0 or PressRules.height(p, b.X, b.Z) > 0
	local arc = if raised then gravity * elapsed ^ 2 / 2 else 0
	return PressRules.clear(p, a, b, p.RootClearance, arc)
end

-- Price a walking segment, or reject it. For the entire interval between
-- the toes the line must stay in a single lane, with clearance on both sides.
function PressRules.cost(p: Layout, a: Vec, b: Vec, clearance: number): number
	local dx, dz = b.X - a.X, b.Z - a.Z
	local plane = math.sqrt(dx * dx + dz * dz)
	local slope = math.sqrt(plane * plane + (dx * p.Height / p.Run) ^ 2)
	local cost = plane
	clearance = math.max(0, clearance - 1e-5) -- float32 Vector3 at the edge of a safe lane
	for _, sx in signs do
		local cx = sx * p.X
		local lo, hi = interval(a.X, dx, cx, p.Length / 2 + p.Run)
		if lo > hi then
			continue
		end
		for _, sz in signs do
			local z1 = a.Z + lo * dz - sz * p.Z
			local z2 = a.Z + hi * dz - sz * p.Z
			local edge = p.Width / 2
			if math.min(z1, z2) >= edge + clearance or math.max(z1, z2) <= -edge - clearance then
				continue
			end
			if math.max(math.abs(z1), math.abs(z2)) > edge - clearance then
				return math.huge
			end
			local start, finish = interval(a.X, dx, cx, p.Length / 2)
			cost += (hi - lo - math.max(0, finish - start)) * (slope - plane)
		end
	end
	return cost
end

-- Compute shortest distances once per pitch. Arbitrary endpoints attach
-- to visible nodes at decision time. No pathfinding runs on the physics tick.
function PressRules.build(p: Layout, goalX: number): Graph
	local nodes: { Vec } = {}
	local function add(x: number, z: number)
		table.insert(nodes, point(x, PressRules.height(p, x, z), z))
	end
	add(0, 0)
	for _, sx in signs do
		add(sx * goalX, 0)
		add(0, sx * p.Z)
		add(0, sx * p.Flank)
		for _, sz in signs do
			add(sx * p.X, sz * p.Z)
			for _, side in signs do
				local crest = p.X + side * p.Length / 2
				local toe = crest + side * p.Run
				add(sx * crest, sz * p.Z)
				add(sx * toe, sz * p.Z)
				local corner = sx * (toe + side * p.Corner)
				for _, edge in signs do
					add(corner, sz * (p.Z + edge * (p.Width / 2 + p.Corner)))
				end
			end
		end
	end
	local distances: { { number } } = {}
	local edges: { { number } } = {}
	for i, a in nodes do
		distances[i], edges[i] = {}, {}
		for j, b in nodes do
			local cost = PressRules.cost(p, a, b, p.Clearance)
			distances[i][j] = cost
			if i ~= j and cost < math.huge then
				table.insert(edges[i], j)
			end
		end
	end
	for k, row in distances do
		for _, other in distances do
			local toK = other[k]
			for j, cost in row do
				other[j] = math.min(other[j], toK + cost)
			end
		end
	end
	return { layout = p, nodes = nodes, distances = distances, edges = edges }
end

function PressRules.waypoint(g: Graph, pos: Vec, target: Vec): Vec
	local p = g.layout
	local a = inset(p, pos.X, pos.Z, p.Clearance)
	local b = inset(p, target.X, target.Z, p.Clearance)
	if PressRules.cost(p, a, b, p.Clearance) < math.huge then
		return b
	end
	local best, waypoint, farthest = math.huge, a, 0
	local exits: { [number]: number } = {}
	for i, n in g.nodes do
		local d = PressRules.cost(p, n, b, p.Clearance)
		if d < math.huge then
			exits[i] = d
		end
	end
	for i, n in g.nodes do
		local start = PressRules.cost(p, a, n, p.Clearance)
		if start >= best then
			continue
		end
		for j, finish in exits do
			local total = start + g.distances[i][j] + finish
			-- Prefer a farther visible point on the same shortest path.
			if total < best - 1e-6 or (math.abs(total - best) <= 1e-6 and start > farthest) then
				best, waypoint, farthest = total, n, start
			end
		end
	end
	return waypoint
end

-- Do not let a steering arc, dodge, or slide enter the side of a bed.
-- When shoved right up against the side, allow parallel motion and escape.
function PressRules.safe(p: Layout, pos: Vec, to: Vec): boolean
	local a = inset(p, pos.X, pos.Z, p.Clearance)
	if a.Z == pos.Z then
		return PressRules.cost(p, pos, to, p.Clearance) < math.huge
	end
	if (a.Z - pos.Z) * (to.Z - pos.Z) < 0 then
		return false
	end
	local b = inset(p, to.X, to.Z, p.Clearance)
	return PressRules.cost(p, a, b, p.Clearance) < math.huge
		and PressRules.cost(p, pos, to, 0) < math.huge
end

function PressRules.opening(p: Layout, pos: Vec, role: string?, round: number): Vec?
	local s = if pos.Z < 0 then -1 else 1
	if role == "support" then
		return point(math.sign(pos.X) * p.X, p.Height, s * p.Z)
	elseif role == "attack" and math.abs(pos.Z) > p.Z and round % 2 == 1 then
		return point(0, 0, s * p.Flank)
	end
	return nil
end

-- On a contested pickup near halfway, occasionally take the lane away
-- from the visible defender. Budget the actual trip with a fuse reserve. Returns the points to pass
-- in order: the far corner alone would not do, as the shortest way there is down the centre.
function PressRules.diversion(p: Layout, pos: Vec, enemy: Vec, goal: Vec, roll: number, flankRoll: number, fuse: number, speed: number): { Vec }?
	if roll >= p.DetourChance or math.abs(pos.X) > p.DetourReach
		or (enemy.X - pos.X) * goal.X <= 0 then
		return nil
	end
	local side = if enemy.Z > pos.Z then -1 else 1
	local high = flankRoll >= p.FlankChance
	local lane = point(0, 0, side * (if high then p.Z else p.Flank))
	local endX = p.X + p.Length / 2 + p.Run + p.Corner
	local exit = point(math.sign(goal.X) * endX, 0, lane.Z)
	local distance = PressRules.cost(p, pos, lane, p.Clearance)
		+ PressRules.cost(p, lane, exit, p.Clearance) + PressRules.cost(p, exit, goal, p.Clearance)
	if distance > (fuse - p.FuseReserve) * speed then
		return nil
	end
	return if high then { point(math.sign(goal.X) * p.X, p.Height, lane.Z) } else { lane, exit }
end

function PressRules.escape(graph: Graph, here: Vec, away: number): Vec?
	local nearest, best = nil :: Vec?, math.huge
	for _, n in graph.nodes do
		local d = PressRules.cost(graph.layout, here, n, 0)
		if d > away and d < best then
			nearest, best = n, d
		end
	end
	return nearest
end

-- A horizontal warning radius projected onto the actual surface. Split each
-- chord at ramp crests and toes, and never stretch a band across a vertical side.
export type Band = { x: number, y: number, z: number, length: number, width: number, angle: number }
function PressRules.bands(p: Layout, at: Vec, radius: number, step: number): { Band }
	local bands: { Band } = {}
	local z = at.Z - radius
	while z < at.Z + radius do
		local last = math.min(z + step, at.Z + radius)
		for _, s in signs do
			for _, e in signs do
				local edge = s * p.Z + e * p.Width / 2
				if edge > z then
					last = math.min(last, edge)
				end
			end
		end
		local mid = (z + last) / 2
		local dx = math.sqrt(math.max(0, radius ^ 2 - (mid - at.Z) ^ 2))
		local x = at.X - dx
		while x < at.X + dx do
			local finish = at.X + dx
			for _, s in signs do
				for _, e in signs do
					local crest = s * p.X + e * p.Length / 2
					for _, cut in { crest, crest + e * p.Run } do
						if cut > x then
							finish = math.min(finish, cut)
						end
					end
				end
			end
			local h1, h2 = PressRules.height(p, x, mid), PressRules.height(p, finish, mid)
			table.insert(bands, { x = (x + finish) / 2, y = (h1 + h2) / 2, z = mid,
				length = math.sqrt((finish - x) ^ 2 + (h2 - h1) ^ 2), width = last - z,
				angle = math.atan2(h2 - h1, finish - x) })
			x = finish
		end
		z = last
	end
	return bands
end

-- Follow the tangent through the crest and toe of a ramp. Never drive down
-- a vertical side, snap an airborne slider to the ground or cancel a jump.
function PressRules.slideY(p: Layout, a: Vec, b: Vec, dt: number): number?
	if dt <= 0 or math.abs(math.abs(a.Z) - p.Z) > p.Width / 2 or math.abs(math.abs(b.Z) - p.Z) > p.Width / 2 then
		return nil
	end
	local h = PressRules.height(p, a.X, a.Z)
	local nextH = PressRules.height(p, b.X, b.Z)
	if h == nextH and (h == p.Height or h == 0) then
		return nil
	end
	return (nextH - h) / dt
end

return PressRules
