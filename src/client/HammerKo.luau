--!strict
-- The seven Legendary and Exclusive hammers' K.O. finishers and slam bursts. Client only.
-- Rowan's rule (2026-12-21): a K.O. animation lasts 1 to 1.5 seconds, floor mark and all. Config.HammerSkins.Fx.<id>.Ko.Time.
--   binary       Eclipse         the moons close over the victim, the sun goes dark, a constellation is left
--   kiln         Fired           a kiln stacks up round the victim, bursts, and leaves a glazed, crowned statue
--   prism        Origami         the victim folds into a paper bird that flies off, drawing a rainbow
--   tempest      Sunstrike       a sunlit cloud, one gold bolt, a rainbow
--   corebreaker  Core Breach     the hammer's own plates seal the victim in, then breach
--   skipper      Freeze Frame    flash-frozen, slapped away like a puck, shattered
--   victorylap   Podium Finish   up on the podium while the star takes a lap and lands on top
-- Everything happens where the hit landed, framed by the camera's yaw. The victim's real body is hidden behind a frozen
-- copy while it plays (not for the victim, whose camera follows it). No text on a kill, by request.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Rigs = require(Shared.HammerRigs)
local Performance = require(script.Parent.Performance)
local ShieldFx = require(script.Parent.ShieldFx)
local FxKit = require(script.Parent.FxKit)

local HammerKo = {}
local F = Config.HammerSkins.Fx
local T = F.Textures
local E = FxKit.ease
local smooth, outCubic, outBack, window, clamp01, rand = E.smooth, E.outCubic, E.outBack, E.window, E.clamp01, FxKit.rand
local sin, cos, pi, max, min = math.sin, math.cos, math.pi, math.max, math.min
local tau = 2 * pi
local v3, up = Vector3.new, Vector3.yAxis
local cf, turn = CFrame.new, CFrame.Angles
local hex = Color3.fromHex
local WHITE = Color3.new(1, 1, 1)
local range = NumberRange.new

type Puppet = { place: (CFrame) -> (), tint: (Color3, number) -> (), hide: () -> () }
type Ctx = {
	id: string, pos: Vector3, floor: Vector3, yaw: CFrame, right: Vector3, back: Vector3,
	low: boolean, mine: boolean, parts: { Instance }, kit: FxKit.Kit, victim: Model?, puppet: Puppet?,
	from: Vector3, -- the hammer's head when it landed
}
type Step = (t: number) -> ()

local function groundUnder(victim: Model?, pos: Vector3): Vector3
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	local skip: { Instance } = { FxKit.folder() }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(skip, player.Character)
		end
	end
	if victim then
		table.insert(skip, victim)
	end
	ray.FilterDescendantsInstances = skip
	local hit = Workspace:Raycast(pos + up, -up * 12, ray)
	return if hit then hit.Position else pos - up * F.Floor
end

-- The victim, frozen ------------------------------------------------------------------------------------

local KEEP = { "BasePart", "DataModelMesh", "Decal", "Clothing", "CharacterAppearance", "SurfaceAppearance", "Accessory", "Humanoid", "Folder", "Model" }
local hiding: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

local function hideBody(body: Model, time: number)
	local stamp = (hiding[body] or 0) + 1
	hiding[body] = stamp
	local off: { Instance } = {}
	local function set(value: number)
		for _, d in body:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then
				d.LocalTransparencyModifier = value
			elseif d:IsA("Highlight") or d:IsA("BillboardGui") then
				if value == 1 and d.Enabled then
					d.Enabled = false
					table.insert(off, d)
				end
			end
		end
	end
	set(1)
	-- Practice puts a K.O.'d player straight back on their feet; anyone else's old body is gone by then.
	local function show()
		if hiding[body] == stamp then
			hiding[body] = nil
			if body.Parent then
				set(0)
				for _, d in off do
					(d :: any).Enabled = true
				end
			end
		end
	end
	task.delay(time, function()
		local humanoid = body:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			show()
		end
	end)
	task.delay(F.BodyHidden, show)
end

local function puppet(victim: Model?, floor: Vector3, folder: Folder, face: Vector3, time: number): Puppet?
	local me = Players.LocalPlayer
	local root = victim and victim:FindFirstChild("HumanoidRootPart")
	if not victim or not root or not root:IsA("BasePart") or (me and victim == me.Character) then
		return nil
	end
	local wasArchivable = victim.Archivable
	victim.Archivable = true
	local copy = victim:Clone()
	victim.Archivable = wasArchivable
	if not copy then
		return nil
	end
	for _, tag in copy:GetTags() do
		copy:RemoveTag(tag)
	end
	local held = copy:FindFirstChild("Hammer")
	if held then
		held:Destroy()
	end
	local body: { { part: BasePart, color: Color3 } } = {}
	for _, d in copy:GetDescendants() do
		if d.Parent == nil then
			continue
		end
		local keep = false
		for _, class in KEEP do
			keep = keep or d:IsA(class)
		end
		if not keep then
			d:Destroy()
			continue
		end
		for _, tag in d:GetTags() do
			d:RemoveTag(tag)
		end
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery = true, false, false, false
			table.insert(body, { part = d, color = d.Color })
		elseif d:IsA("Humanoid") then
			d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			d.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
			d.RequiresNeck, d.BreakJointsOnDeath, d.EvaluateStateMachine = false, false, false
		end
	end
	local copyRoot = copy:FindFirstChild("HumanoidRootPart")
	if not copyRoot or not copyRoot:IsA("BasePart") then
		copy:Destroy()
		return nil
	end
	-- Its feet, measured with the root upright, so `place` takes a point on the floor.
	copy.PrimaryPart = copyRoot
	copy.Name = "BR_KoPuppet"
	copy:PivotTo(cf(floor) * CFrame.lookAlong(Vector3.zero, face))
	local low = math.huge
	for _, b in body do
		local half = b.part.Size / 2
		local r = b.part.CFrame
		low = min(low, r.Y - math.abs(r.RightVector.Y) * half.X - math.abs(r.UpVector.Y) * half.Y - math.abs(r.LookVector.Y) * half.Z)
	end
	local lift = math.clamp(floor.Y - low, 1, 4)
	copy.Parent = folder
	hideBody(victim, time)
	local stand = turn(0, math.atan2(-face.X, -face.Z), 0)
	return {
		place = function(at)
			copy:PivotTo(at * stand * cf(0, lift, 0))
		end,
		tint = function(color, amount)
			for _, b in body do
				b.part.Color = b.color:Lerp(color, amount)
				if amount > 0.7 then
					b.part.Material = Enum.Material.SmoothPlastic
					if b.part:IsA("MeshPart") then
						b.part.TextureID = ""
					end
				end
			end
			if amount > 0.7 then
				for _, d in copy:GetDescendants() do
					if d:IsA("Clothing") or d:IsA("SurfaceAppearance") or d:IsA("ShirtGraphic") then
						d:Destroy()
					elseif d:IsA("SpecialMesh") then
						d.TextureId = ""
					end
				end
			end
		end,
		hide = function()
			copy.Parent = nil
		end,
	}
end

-- Shared bits ---------------------------------------------------------------------------------------------

-- Run each cue once when its time comes.
local function cues(list: { { any } }): Step
	local done = 0
	return function(t)
		while list[done + 1] and t >= list[done + 1][1] do
			done += 1
			list[done][2]()
		end
	end
end

local none = function(_cf: CFrame, _scale: number, _alpha: number?) end

-- Thrown solids: out along a ring, up, down, one small bounce, shrinking at the end of `life`.
type Bit = { set: (CFrame, number) -> (), a: number, speed: number, lift: number, size: number, spin: Vector3, y: number, r: number }
local function thrown(ctx: Ctx, n: number, make: (i: number) -> (CFrame, number) -> (), speed: NumberRange, lift: NumberRange, size: NumberRange, y: NumberRange, r: number)
	local bits: { Bit } = {}
	for i = 1, n do
		table.insert(bits, {
			set = make(i), a = tau * i / n + rand(-0.3, 0.3), speed = rand(speed.Min, speed.Max), lift = rand(lift.Min, lift.Max),
			size = rand(size.Min, size.Max), spin = v3(rand(-9, 9), rand(-9, 9), rand(-9, 9)), y = rand(y.Min, y.Max), r = r,
		})
	end
	return function(origin: Vector3, t: number, life: number)
		for _, b in bits do
			if t < 0 or t >= life then
				b.set(cf(origin), 0)
				continue
			end
			local h = b.y + b.lift * t - 24 * t * t
			local dir = ctx.right * cos(b.a) + ctx.back * sin(b.a)
			b.set(cf(origin + dir * (b.r + b.speed * t) + up * max(0.2, h)) * turn(b.spin.X * t, b.spin.Y * t, b.spin.Z * t),
				b.size * (1 - smooth((t / life - 0.6) / 0.4)))
		end
	end
end

local function solidBit(ctx: Ctx, shape: Enum.PartType, material: Enum.Material, colors: { Color3 }, size: Vector3)
	return function(i: number)
		local p = ctx.kit.solid(shape, material, colors[(i - 1) % #colors + 1])
		return function(at: CFrame, k: number)
			p.Transparency = if k < 0.02 then 1 else 0
			if k >= 0.02 then
				p.Size, p.CFrame = size * k, at
			end
		end
	end
end

local function flash(ctx: Ctx, pos: Vector3, at: number, size: number, life: number): Step
	local card = ctx.kit.card(1)
	return function(t)
		local u = (t - at) / life
		card(pos - ctx.back * 1.4, if u < 0 then 0 else size * (0.35 + 0.65 * outCubic(u * 1.6)), u * 0.5, if u < 0 then 1 else smooth((u - 0.25) / 0.75))
	end
end

local function mark(ctx: Ctx, pos: Vector3, at: number, size: number, stop: number): Step
	local plate = ctx.kit.plate()
	return function(t)
		plate(pos, size * outCubic((t - at) / 0.22), (t - at) * 0.4, if t < at then 1 else smooth((t - stop + 0.3) / 0.3))
	end
end

-- A see-through neon column that shoots up and thins out.
local function column(ctx: Ctx, pos: Vector3, at: number, life: number, radius: number, color: Color3, hot: Color3): Step
	local outer = ctx.kit.solid(Enum.PartType.Cylinder, Enum.Material.Neon, color)
	local inner = ctx.kit.solid(Enum.PartType.Cylinder, Enum.Material.Neon, hot)
	return function(t)
		local u = (t - at) / life
		if u < 0 or u >= 1 then
			outer.Transparency, inner.Transparency = 1, 1
			return
		end
		local h = 26 * outCubic(u * 3)
		local r = radius * (1 - 0.75 * u * u) * outBack(u * 5)
		for i, p in { outer, inner } do
			local w = r * (if i == 1 then 2 else 1.15)
			p.Size, p.CFrame = v3(h, w, w), cf(pos + up * h / 2) * turn(0, 0, pi / 2)
		end
		outer.Transparency, inner.Transparency = 0.55 + 0.45 * smooth(u), 0.15 + 0.85 * smooth((u - 0.3) / 0.7)
	end
end

-- A short ribbon behind something that flies: returns a function that moves it.
local function streamer(ctx: Ctx, width: number, life: number): (CFrame, boolean) -> ()
	local c = (F :: any)[ctx.id]
	local p = ctx.kit.solid(Enum.PartType.Block, Enum.Material.SmoothPlastic, WHITE)
	p.Size = Vector3.one * 0.1
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = v3(0, width / 2, 0), v3(0, -width / 2, 0)
	a.Parent, b.Parent = p, p
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1, trail.Texture, trail.TextureMode = a, b, c.Trail, Enum.TextureMode.Stretch
	trail.Lifetime, trail.LightEmission, trail.LightInfluence, trail.Enabled = life, 0.5, 0, false
	trail.Transparency = NumberSequence.new(0, 0.4)
	trail.Parent = p
	return function(at, on)
		p.CFrame = at
		trail.Enabled = on
	end
end

-- The killer's own moment on an Exclusive: an edge glow in the hammer's colour. No text, by request.
local function edgeGlow(ctx: Ctx, at: number): Step
	local player = Players.LocalPlayer
	local pg = player and player:FindFirstChildOfClass("PlayerGui")
	local c = (F :: any)[ctx.id]
	if not ctx.mine or not c.Exclusive or not pg then
		return function() end
	end
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.IgnoreGuiInset, gui.ResetOnSpawn, gui.DisplayOrder, gui.Enabled = "BR_ExclusiveKO", true, false, 40, false
	table.insert(ctx.parts, gui)
	local edges: { Frame } = {}
	for i, spec in { { 0, 0, 1, 0.16, 90 }, { 0, 0.84, 1, 0.16, -90 }, { 0, 0, 0.1, 1, 0 }, { 0.9, 0, 0.1, 1, 180 } } do
		local f = Instance.new("Frame")
		f.BorderSizePixel, f.BackgroundColor3 = 0, c.Light
		f.Position, f.Size = UDim2.fromScale(spec[1], spec[2]), UDim2.fromScale(spec[3], spec[4])
		local g = Instance.new("UIGradient")
		g.Rotation, g.Transparency = spec[5], NumberSequence.new(0.25, 1)
		g.Parent = f
		f.Parent = gui
		edges[i] = f
	end
	gui.Parent = pg
	return function(t)
		local u = (t - at) / 0.65
		gui.Enabled = u > 0 and u < 1
		for _, f in edges do
			f.BackgroundTransparency = 0.15 + 0.85 * max(smooth((u - 0.4) / 0.6), 1 - smooth(u / 0.1))
		end
	end
end

local function glow(ctx: Ctx, at: number, power: number): Step
	local light = ctx.kit.light
	return function(t)
		light.Brightness = max(light.Brightness, power * window(t, at - 0.02, at + 0.03, at + 0.08, at + 0.5))
	end
end

-- Several steps, one after another. The light is the brightest that any of them asks for.
local function all(ctx: Ctx, list: { Step }): Step
	return function(t)
		ctx.kit.light.Brightness = 0
		for _, step in list do
			step(t)
		end
	end
end

local builds: { [string]: (ctx: Ctx) -> Step } = {}
local slams: { [string]: (ctx: Ctx) -> Step } = {}

-- Split Orbit -----------------------------------------------------------------------------------------------

builds.binary = function(ctx)
	local kit, c = ctx.kit, F.binary
	local BURST = c.Ko.Burst
	local centre = ctx.floor + up * 3.4
	local moonA, moonB = kit.mesh("binary", "moonA") or none, kit.mesh("binary", "moonB") or none
	local hole = kit.solid(Enum.PartType.Ball, Enum.Material.SmoothPlastic, hex("08040f"))
	local corona = kit.card(1)
	-- The victim, drawn in stars.
	local joints = { v3(0, 5.6, 0), v3(0, 4.5, 0), v3(-1.3, 4.1, 0), v3(1.3, 4.1, 0), v3(-1.9, 2.8, 0), v3(1.8, 5.2, 0), v3(0, 2.8, 0), v3(-0.8, 1, 0), v3(0.8, 1, 0) }
	local stars, lines = {}, {}
	for i, j in joints do
		stars[i] = { draw = kit.card(2), at = j }
	end
	if not ctx.low then
		for _, l in { { 1, 2 }, { 2, 3 }, { 2, 4 }, { 3, 5 }, { 4, 6 }, { 2, 7 }, { 7, 8 }, { 7, 9 } } do
			local p = kit.solid(Enum.PartType.Block, Enum.Material.Neon, c.Hot)
			table.insert(lines, { part = p, a = joints[l[1]], b = joints[l[2]] })
		end
	end
	local face = ctx.yaw * turn(0, pi / 2, 0) -- the crescents lie across the view
	return all(ctx, {
		cues({
			{ BURST, function()
				kit.burst(T.Star, { c.Hot, c.Light, WHITE }, centre, 60, 1.1, range(12, 30), range(0.35, 0.65), 4)
				kit.burst(T.Ring, { c.Light }, centre, 8, 1.6, range(8, 18), range(0.3, 0.5), 0)
			end },
		}),
		function(t)
			local close, out = smooth(t / 0.42), smooth((t - BURST) / 0.32)
			for i, moon in { moonA, moonB } do
				local d = if i == 1 then 1 else -1
				local off = ctx.right * d * (8 * (1 - close) + 9 * out) + up * d * 2.5 * out
				moon(cf(centre + off) * face * turn((1 - close) * 5 * d + t * 1.5 + out * 7 * d, 0, 0), 3 * outBack(t / 0.18) * (1 - out))
			end
			local eclipse = outBack((t - 0.3) / 0.2) * (1 - smooth((t - BURST + 0.05) / 0.06))
			local on = t > 0.3 and eclipse > 0.02
			hole.Transparency = if on then 0 else 1
			if on then
				hole.Size, hole.CFrame = Vector3.one * 4.2 * eclipse, cf(centre)
			end
			corona(centre + ctx.back * 2.4, 13 * eclipse, t, if on then 0.05 else 1)
			if ctx.puppet then
				if t < 0.4 then
					ctx.puppet.place(cf(ctx.floor + up * 0.8 * smooth(t / 0.35)) * turn(0, t * 6, 0))
				else
					ctx.puppet.hide()
				end
			end
			-- The constellation drifts up and goes out.
			local show = window(t, BURST + 0.08, BURST + 0.2, c.Ko.Time - 0.22, c.Ko.Time)
			local base = ctx.floor + up * (t - BURST) * 0.8
			local function spot(p: Vector3): Vector3
				return base + ctx.right * p.X + up * p.Y
			end
			for _, s in stars do
				s.draw(spot(s.at), 1.5 * show + 0.01, 0, 1 - show)
			end
			for _, l in lines do
				local a, b = spot(l.a), spot(l.b)
				l.part.Transparency = 1 - 0.8 * show
				l.part.Size, l.part.CFrame = v3(0.07, 0.07, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b)
			end
		end,
		flash(ctx, centre, BURST, 15, 0.45), mark(ctx, ctx.floor, BURST - 0.03, 15, c.Ko.Time), glow(ctx, BURST, 6),
	})
end

slams.binary = function(ctx)
	local rocks = {}
	for i = 1, if ctx.low then 5 else 11 do
		local p = ctx.kit.solid(Enum.PartType.Block, Enum.Material.Neon, if i % 3 == 0 then F.binary.Hot else hex("7a4fe0"))
		table.insert(rocks, { p = p, r = rand(2.4, 6), a = rand(0, tau), h = rand(1, 3.4), s = rand(0.25, 0.6) })
	end
	return function(t)
		for i, k in rocks do
			local size = k.s * outBack(t / 0.2) * (1 - smooth((t - 0.6) / 0.35))
			k.p.Transparency = if size < 0.03 then 1 else 0
			local a = k.a + t * 6 / math.sqrt(k.r)
			k.p.Size = Vector3.one * max(size, 0.05)
			k.p.CFrame = cf(ctx.floor + v3(cos(a) * k.r, k.h * smooth(t / 0.4), sin(a) * k.r)) * turn(t * 3 + i, t * 2, 0)
		end
	end
end

-- Kiln Crown ------------------------------------------------------------------------------------------------

builds.kiln = function(ctx)
	local kit, c = ctx.kit, F.kiln
	local BURST = c.Ko.Burst
	local rows, round = (if ctx.low then 4 else 7), (if ctx.low then 7 else 9)
	local colors = { hex("c9451f"), hex("f0713a"), hex("fff0d0"), hex("d9502a"), hex("8c3a6a"), hex("ff9a52"), hex("c9451f") }
	local radii = { 2, 2, 2, 2, 1.9, 1.5, 0.85 }
	local tall = 6.4 / rows
	local bricks: { { p: Part, r: number, y: number, a: number, at: number, out: number, lift: number, spin: number } } = {}
	local list: { BasePart }, places: { CFrame } = {}, {}
	for row = 1, rows do
		for i = 1, round do
			local r = if ctx.low then 2 else radii[row]
			local p = kit.solid(Enum.PartType.Block, Enum.Material.SmoothPlastic, colors[(row * 3 + i) % #colors + 1])
			p.Size = v3(tau * r / round * 0.94, tall * 0.94, 0.55)
			table.insert(bricks, { p = p, r = r, y = (row - 0.5) * tall, a = tau * (i + (row % 2) / 2) / round, at = 0.02 + row * 0.035 + i * 0.004,
				out = rand(9, 19), lift = rand(5, 15), spin = rand(-9, 9) })
			table.insert(list, p)
			table.insert(places, cf(ctx.floor))
		end
	end
	local fire = kit.solid(Enum.PartType.Cylinder, Enum.Material.Neon, hex("ff7a1f"))
	fire.Size, fire.CFrame = v3(5.6, 3.3, 3.3), cf(ctx.floor + up * 2.9) * turn(0, 0, pi / 2)
	local crown = kit.mesh("kiln", "crown") or none
	local glazed = false
	local steps: { Step } = {
		cues({
			{ 0.32, function()
				kit.burst(T.Puff, { hex("ff8a2a"), hex("ffd08a") }, ctx.floor + up * 6.6, 16, 2.2, range(3, 8), range(0.3, 0.5), -6)
			end },
			{ BURST, function()
				kit.burst(T.Star, { c.Hot, c.Light, hex("ff5a1c") }, ctx.floor + up * 3, 66, 0.8, range(18, 38), range(0.3, 0.6), 30)
			end },
		}),
		function(t)
			local after = t - BURST
			for i, b in bricks do
				local inn = outCubic((t - b.at) / 0.2)
				local r = b.r + 7 * (1 - inn) + (if after > 0 then b.out * after else 0)
				local a = b.a + 1.4 * (1 - inn)
				local y = b.y + 4 * (1 - inn) + (if after > 0 then b.lift * after - 22 * after * after else 0)
				local shake = if after < 0 then 0.05 * sin(t * 70 + i) * smooth((t - 0.38) / 0.2) else 0
				places[i] = cf(ctx.floor + v3(cos(a) * (r + shake), max(0.3, y), sin(a) * (r + shake)))
					* turn(0, -a + pi / 2, 0) * turn(b.spin * max(after, 0), 0, b.spin * max(after, 0) * 0.6)
				b.p.Transparency = if t < b.at then 1 else smooth((after - 0.35) / 0.3)
			end
			Workspace:BulkMoveTo(list, places, Enum.BulkMoveMode.FireCFrameChanged)
			fire.Transparency = if t > 0.16 and after < 0.02 then 0.1 else 1
			local land = clamp01((after - 0.02) / 0.2)
			local settle = clamp01((after - 0.22) / 0.16)
			local leave = 1 - smooth((t - c.Ko.Time + 0.14) / 0.14)
			crown(cf(ctx.floor + up * ((5.1 + 4 * (1 - land * land) + 0.7 * sin(settle * pi) * (1 - settle)) * leave)) * turn(0, t * 2, 0),
				if after < 0.02 then 0 else 1.7 * leave)
			local statue = ctx.puppet
			if statue then
				statue.place(cf(ctx.floor))
				if after > -0.08 and not glazed then
					glazed = true
					statue.tint(hex("d9481c"), 0.85)
				end
				if t > c.Ko.Time - 0.05 then
					statue.hide()
				end
			end
		end,
		flash(ctx, ctx.floor + up * 3.2, BURST, 17, 0.4), mark(ctx, ctx.floor, 0.05, 13, c.Ko.Time), glow(ctx, BURST, 7), glow(ctx, 0.35, 2.5),
	}
	return all(ctx, steps)
end

slams.kiln = function(ctx)
	local fly = thrown(ctx, if ctx.low then 6 else 16, solidBit(ctx, Enum.PartType.Block, Enum.Material.SmoothPlastic,
		{ hex("d9502a"), hex("fff0d0"), hex("ff8b4a"), hex("8c3a6a") }, v3(1.1, 0.55, 0.6)), range(3, 9), range(9, 17), range(0.5, 1.1), range(0.2, 0.6), 1.5)
	local once = cues({ { 0, function()
		ctx.kit.burst(T.Puff, { hex("ff8a2a"), hex("ffd08a") }, ctx.floor + up * 0.6, 14, 2.4, range(6, 14), range(0.3, 0.55), -4)
	end } })
	return function(t)
		once(t)
		fly(ctx.floor, t, 0.95)
	end
end

-- Sky Fold --------------------------------------------------------------------------------------------------

local SPECTRUM = { hex("35e0ff"), hex("4f8dff"), hex("9a6bff"), hex("ff66c4"), hex("ffa98a") }

builds.prism = function(ctx)
	local kit, c = ctx.kit, F.prism
	local OPEN, POP = c.Ko.Open, c.Ko.Burst
	local centre = ctx.floor + up * 3
	local body, wingL, wingR = kit.mesh("HammerExtras", "body") or none, kit.mesh("HammerExtras", "wingL") or none, kit.mesh("HammerExtras", "wingR") or none
	-- The sheets the victim folds into.
	local sheets = {}
	for i = 1, 6 do
		local p = kit.solid(Enum.PartType.Block, Enum.Material.SmoothPlastic, SPECTRUM[(i - 1) % 5 + 1])
		table.insert(sheets, { p = p, x = (i - 1) % 2 - 0.5, y = math.floor((i - 1) / 2) - 1 })
	end
	local ribbon = streamer(ctx, 1.5, 0.55)
	local function path(t: number): Vector3
		local u = clamp01((t - OPEN - 0.12) / (POP - OPEN - 0.12))
		local e = u * u * (3 - 2 * u)
		local a = -pi / 2 + e * 6.6
		local r = 3.6 * sin(min(1, u * 1.7) * pi / 2)
		return centre + ctx.right * cos(a) * r + ctx.back * (sin(a) + 1.6) * r * 0.8 + up * (e * 2.8 + 0.3 * sin(t * 9)) -- low and beyond the hit, so it stays in a first-person view
	end
	local last = path(POP)
	return all(ctx, {
		cues({
			{ 0, function()
				kit.burst(T.Shard, SPECTRUM, centre, 26, 0.9, range(8, 20), range(0.3, 0.55), 16)
			end },
			{ OPEN, function()
				kit.burst(T.Star, { WHITE, c.Light }, centre, 20, 1, range(5, 14), range(0.3, 0.5), 2)
			end },
			{ POP, function()
				kit.burst(T.Shard, SPECTRUM, last, 50, 1, range(9, 24), range(0.25, 0.42), 14)
				kit.burst(T.Star, { WHITE }, last, 16, 1.2, range(6, 16), range(0.25, 0.4), 0)
			end },
		}),
		function(t)
			-- Flat paper panels swing shut into one sheet, which crumples into the bird.
			local fold, crumple = smooth((t - 0.04) / 0.18), smooth((t - 0.2) / (OPEN - 0.2))
			for i, s in sheets do
				local on = t > 0.02 and t < OPEN + 0.03
				s.p.Transparency = if on then 0 else 1
				if on then
					local k = 1 - 0.82 * crumple
					s.p.Size = v3(1.7 * k, 1.75 * k, 0.07)
					s.p.CFrame = cf(centre) * ctx.yaw * turn(crumple * 5, 0, crumple * 3 * (if i % 2 == 0 then 1 else -1))
						* cf(s.x * 1.72 * k, s.y * 1.78 * k, 0) * turn(0, (1 - fold) * pi * 0.7 * (if s.x > 0 then 1 else -1), 0)
				end
			end
			if ctx.puppet then
				if t < 0.12 then
					ctx.puppet.place(cf(ctx.floor))
				else
					ctx.puppet.hide()
				end
			end
			local b = t - OPEN
			local size = 1.7 * outBack(b / 0.16) * (1 - smooth((t - POP + 0.03) / 0.04))
			if b > 0 and size > 0.02 then
				local p = path(t)
				local ahead = path(t + 0.03) - p
				local flat = v3(ahead.X, ahead.Y * 0.4, ahead.Z)
				local frame = if flat.Magnitude > 0.02 then CFrame.lookAt(p, p + flat) * turn(0, 0, -0.35) else cf(p) * ctx.yaw * turn(0, pi / 2, 0)
				local flap = 0.15 + 0.8 * sin(b * 22) * smooth(b / 0.15) + 1.3 * (1 - smooth(b / 0.16))
				body(frame, size)
				wingR(frame * turn(0, 0, flap), size)
				wingL(frame * turn(0, 0, -flap), size)
				ribbon(cf(p), b > 0.1)
			else
				body(cf(centre), 0)
				wingL(cf(centre), 0)
				wingR(cf(centre), 0)
				ribbon(cf(if b > 0 then last else centre), false)
			end
		end,
		flash(ctx, centre, 0, 9, 0.3), flash(ctx, last, POP, 11, c.Ko.Time - POP), mark(ctx, ctx.floor, 0, 11, 0.9), glow(ctx, OPEN, 4), glow(ctx, POP, 5),
	})
end

-- Spikes that push up through the floor and sink again (Sky Fold's crystals, Rink Captain's ice).
local function spikes(ctx: Ctx, n: number, colors: { Color3 }, material: Enum.Material, reflect: number, reach: number, tall: number): Step
	local list = {}
	for i = 1, n do
		local color = colors[(i - 1) % #colors + 1]
		local pair = {}
		for j = 1, 2 do -- two wedges back to back make a ridge
			local p = ctx.kit.solid(Enum.PartType.Wedge, material, if j == 1 then color else color:Lerp(WHITE, 0.35))
			p.Reflectance = reflect
			pair[j] = p
		end
		table.insert(list, { pair = pair, a = i * 2.4, r = reach * math.sqrt((i + 0.6) / n) + 0.6, h = rand(0.45, 1) * tall, w = rand(0.5, 0.95) })
	end
	return function(t)
		for _, s in list do
			local k = outBack((t - s.r * 0.03) / 0.14) * (1 - smooth((t - 0.65) / 0.25))
			local h, w = s.h * k, s.w
			local dir = v3(cos(s.a), 0, sin(s.a))
			local frame = CFrame.lookAt(ctx.floor + dir * s.r, ctx.floor + dir * (s.r + 1)) * turn(-0.45, 0, 0)
			for j, p in s.pair do
				p.Transparency = if h < 0.08 then 1 else 0
				if h >= 0.08 then
					p.Size = v3(w, h, w * 0.6)
					p.CFrame = frame * turn(0, if j == 1 then 0 else pi, 0) * cf(0, h / 2 - 0.1, -w * 0.3)
				end
			end
		end
	end
end

slams.prism = function(ctx)
	local crystals = spikes(ctx, if ctx.low then 7 else 16, SPECTRUM, Enum.Material.SmoothPlastic, 0.15, 5, 3.4)
	local once = cues({ { 0, function()
		ctx.kit.burst(T.Shard, SPECTRUM, ctx.floor + up * 0.6, 40, 1, range(10, 24), range(0.35, 0.65), 22)
	end } })
	return function(t)
		once(t)
		crystals(t)
	end
end

-- Cloud Nine ------------------------------------------------------------------------------------------------

builds.tempest = function(ctx)
	local kit, c = ctx.kit, F.tempest
	local HIT = c.Ko.Burst
	local sky = ctx.floor + up * 9
	local puffs = {}
	for i = 1, if ctx.low then 7 else 15 do
		local p = kit.solid(Enum.PartType.Ball, Enum.Material.SmoothPlastic, if i % 3 == 0 then hex("fff0cf") elseif i % 3 == 1 then WHITE else hex("e6f5ff"))
		table.insert(puffs, { p = p, a = i * 2.4, r = 3.4 * math.sqrt((i - 1) / 15), y = rand(-0.4, 0.9), s = rand(2.6, 4.2), at = rand(0, 0.12) })
	end
	local bolt = kit.mesh("tempest", "boltR") or none
	-- The rainbow: five bent beams, one inside the other.
	local bands = {}
	for i, color in { hex("ff4b4b"), hex("ffa23a"), hex("ffe84a"), hex("4fe07a"), hex("4aa8ff"), hex("a56bff") } do
		local r = 6.4 - i * 0.36
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Parent, b.Parent = Workspace.Terrain, Workspace.Terrain
		table.insert(ctx.parts, a)
		table.insert(ctx.parts, b)
		local base = ctx.floor + ctx.back * 1.5 + up * 0.2
		a.WorldCFrame = CFrame.fromMatrix(base - ctx.right * r, up, ctx.right)
		b.WorldCFrame = CFrame.fromMatrix(base + ctx.right * r, -up, ctx.right)
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = a, b
		beam.CurveSize0, beam.CurveSize1, beam.Segments = r * 4 / 3, r * 4 / 3, 24
		beam.Width0, beam.Width1, beam.FaceCamera = 0.38, 0.38, true
		beam.Color, beam.LightEmission, beam.LightInfluence, beam.Transparency = ColorSequence.new(color), 0.35, 0, NumberSequence.new(1)
		beam.Parent = a
		table.insert(bands, beam)
	end
	local key = NumberSequenceKeypoint.new
	return all(ctx, {
		cues({
			{ HIT, function()
				kit.burst(T.Star, { c.Light, c.Hot }, ctx.floor + up, 54, 0.9, range(14, 34), range(0.3, 0.6), 24)
				kit.burst(T.Puff, { WHITE, hex("dff3ff") }, ctx.floor + up * 0.6, 18, 3, range(10, 20), range(0.35, 0.6), 0, { LightEmission = 0.1, Brightness = 1 })
			end },
			{ HIT + 0.3, function()
				kit.burst(T.Star, { hex("ffe27a"), WHITE }, ctx.floor + up * 5, 26, 0.9, range(3, 12), range(0.3, 0.55), 3)
			end },
		}),
		function(t)
			local after = t - HIT - 0.16
			for i, p in puffs do
				local inn = outCubic((t - p.at) / 0.24)
				local out = max(after, 0)
				local r = p.r + 8 * (1 - inn) + out * 14
				local s = p.s * inn * (1 - smooth(out / 0.45)) * (1 + 0.04 * sin(t * 9 + i))
				p.p.Transparency = if s < 0.1 then 1 else 0
				if s >= 0.1 then
					p.p.Size = Vector3.one * s
					p.p.CFrame = cf(sky + ctx.right * cos(p.a) * r * 1.2 + ctx.back * sin(p.a) * r + up * (p.y + out * 4))
				end
			end
			local down = clamp01((t - HIT + 0.05) / 0.05)
			local fade = smooth((t - HIT - 0.14) / 0.14)
			bolt(cf(ctx.floor + up * (4.7 + 5 * (1 - down)) - ctx.back * 0.4) * ctx.yaw * turn(0, -pi / 2, 0), if t < HIT - 0.05 then 0 else 4.6 * (1 - fade))
			local p = ctx.puppet
			if p then
				local q = t - HIT
				if q < 0 then
					p.place(cf(ctx.floor))
				elseif q < 0.55 then
					p.place(cf(ctx.floor + up * (4 * q + 46 * q * q)) * turn(q * 7, q * 12, 0))
				else
					p.hide()
				end
			end
			-- It draws itself from left to right, then goes out.
			local draw = smooth((t - HIT - 0.12) / 0.3)
			local alpha = 0.12 + 0.88 * smooth((t - c.Ko.Time + 0.25) / 0.25)
			for _, beam in bands do
				beam.Transparency = if draw <= 0.02 then NumberSequence.new(1)
					elseif draw >= 0.97 then NumberSequence.new(alpha)
					else NumberSequence.new({ key(0, alpha), key(draw, alpha), key(min(draw + 0.02, 0.995), 1), key(1, 1) })
			end
		end,
		flash(ctx, ctx.floor + up * 2.5, HIT, 17, 0.42), mark(ctx, ctx.floor, HIT, 15, c.Ko.Time), glow(ctx, HIT, 7),
	})
end

slams.tempest = function(ctx)
	local bolts = {}
	for i = 1, if ctx.low then 3 else 6 do
		table.insert(bolts, { set = ctx.kit.mesh("tempest", "boltR") or none, a = tau * i / 6 + 0.3, at = 0.05 + i * 0.045 })
	end
	local once = cues({ { 0, function()
		ctx.kit.burst(T.Puff, { WHITE, hex("dff3ff") }, ctx.floor + up * 0.8, 24, 3, range(12, 20), range(0.4, 0.7), 0, { LightEmission = 0.1, Brightness = 1 })
		ctx.kit.burst(T.Star, { F.tempest.Light }, ctx.floor + up * 0.5, 22, 0.8, range(10, 24), range(0.3, 0.6), 20)
	end } })
	return function(t)
		once(t)
		for _, b in bolts do
			local q = t - b.at
			local p = ctx.floor + v3(cos(b.a) * 4, 2.3 + 6 * (1 - clamp01(q / 0.06)), sin(b.a) * 4)
			b.set(cf(p) * turn(0, -b.a, 0), if q < 0 then 0 else 2.2 * (1 - smooth((q - 0.28) / 0.2)))
		end
	end
end

-- Core Breaker ----------------------------------------------------------------------------------------------

builds.corebreaker = function(ctx)
	local kit, c = ctx.kit, F.corebreaker
	local SEAL, BREACH = c.Ko.Seal, c.Ko.Burst
	local centre = ctx.floor + up * 3.1
	local pivots = Rigs.corebreaker.pivots
	local plates = {}
	for i = 0, 9 do
		table.insert(plates, { set = kit.mesh("corebreaker", "plate" .. i) or none, dir = (pivots["plate" .. i].at - pivots.core.at).Unit, spin = rand(-8, 8), wait = i * 0.012 })
	end
	local core = kit.solid(Enum.PartType.Ball, Enum.Material.Neon, hex("ffa526"))
	return all(ctx, {
		cues({
			{ SEAL, function()
				kit.burst(T.Star, { c.Light, hex("8fc4ff") }, centre, 24, 0.7, range(10, 20), range(0.2, 0.4), 12)
			end },
			{ BREACH, function()
				kit.burst(T.Star, { c.Hot, c.Light, hex("ff8a1f") }, centre, 80, 0.9, range(22, 52), range(0.3, 0.65), 26)
				kit.burst(T.Ring, { c.Light, WHITE }, centre, 18, 1.8, range(10, 30), range(0.25, 0.5), 0)
			end },
		}),
		function(t)
			local seal, squeeze, after = smooth((t - 0.1) / (SEAL - 0.1)), smooth((t - SEAL) / (BREACH - SEAL)), t - BREACH
			local size = 3.7 * (1 - 0.5 * squeeze) * (1 + (if t > SEAL and after < 0 then 0.03 * sin(t * 110) else 0))
			for _, p in plates do
				local fly = outCubic((t - p.wait) / 0.22)
				local spin = (1 - seal) * 3.5
				local gap = 1 + 1.1 * (1 - seal) + 0.25 * squeeze
				local rot = turn(0, spin, 0)
				local seat = centre + rot * (p.dir * 0.7 * size * gap)
				local at, s, tumble = ctx.from:Lerp(seat, fly), 1 + (size - 1) * fly, 0
				if after > 0 then
					at = centre + rot * p.dir * (1.6 + 26 * after - 10 * after * after) + up * (5 * after - 14 * after * after)
					at = v3(at.X, max(at.Y, ctx.floor.Y + 0.4), at.Z)
					s, tumble = 1.9 * (1 - smooth((after - 0.35) / 0.25)), after * p.spin
				end
				p.set(cf(at) * rot * turn(tumble, tumble * 0.7, 0), s)
			end
			local on = t > 0.16 and after < 0.04
			core.Transparency = if on then 0 else 1
			if on then
				core.Size, core.CFrame = Vector3.one * size * 1.32 * smooth((t - 0.16) / 0.16), cf(centre)
				core.Color = hex("ff8a14"):Lerp(hex("fff2c0"), squeeze)
			end
			if ctx.puppet then
				if t < SEAL then
					ctx.puppet.place(cf(ctx.floor + up * 0.5 * smooth(t / 0.25)) * turn(0, sin(t * 40) * 0.15, 0))
				else
					ctx.puppet.hide()
				end
			end
		end,
		column(ctx, ctx.floor, BREACH, 0.55, 2.6, hex("ffa526"), hex("fff2c0")),
		flash(ctx, centre, BREACH, 24, 0.5), mark(ctx, ctx.floor, BREACH, 20, c.Ko.Time), glow(ctx, BREACH, 10), glow(ctx, SEAL, 2), edgeGlow(ctx, BREACH - 0.02),
	})
end

slams.corebreaker = function(ctx)
	local jet = column(ctx, ctx.floor, 0, 0.5, 1.5, hex("ffa526"), hex("fff2c0"))
	local tiles = {}
	for i = 1, if ctx.low then 8 else 22 do
		local r = 1.8 + 4.4 * math.sqrt(i / 22)
		table.insert(tiles, { p = ctx.kit.solid(Enum.PartType.Cylinder, Enum.Material.Metal, if i % 4 == 0 then hex("ffc21f") else hex("3a62c8")), a = i * 2.4, r = r })
	end
	local once = cues({ { 0, function()
		ctx.kit.burst(T.Star, { F.corebreaker.Hot, F.corebreaker.Light }, ctx.floor + up * 0.6, 44, 0.8, range(16, 38), range(0.3, 0.6), 30)
	end } })
	return function(t)
		once(t)
		jet(t)
		for _, k in tiles do
			local q = (t - k.r * 0.045) / 0.4
			local h = if q > 0 and q < 1 then sin(q * pi) * (2.6 - k.r * 0.3) else 0
			k.p.Transparency = if h < 0.05 then 1 else 0
			if h >= 0.05 then
				k.p.Size, k.p.CFrame = v3(h, 1.1, 1.1), cf(ctx.floor + v3(cos(k.a) * k.r, h / 2, sin(k.a) * k.r)) * turn(0, 0, pi / 2)
			end
		end
	end
end

-- Rink Captain ----------------------------------------------------------------------------------------------

builds.skipper = function(ctx)
	local kit, c = ctx.kit, F.skipper
	local SLAP, SHATTER = c.Ko.Slap, c.Ko.Burst
	local block = kit.solid(Enum.PartType.Block, Enum.Material.Glass, hex("8fdcff"))
	block.Reflectance = 0.08
	local size = v3(3.9, 6.2, 3.4)
	local slide = c.Ko.Slide
	local far = ctx.floor + ctx.back * slide
	local chunks = thrown(ctx, if ctx.low then 8 else 26, function(i)
		local shape = if i % 3 == 0 then Enum.PartType.Wedge else Enum.PartType.Block
		return solidBit(ctx, shape, Enum.Material.Glass, { hex("a8e6ff"), hex("d9f7ff"), hex("6cc9f5") }, v3(1.2, rand(0.9, 1.8), rand(0.7, 1.1)))(i)
	end, range(5, 15), range(5, 17), range(0.45, 1.25), range(0.4, 5), 0.8)
	local tinted = false
	return all(ctx, {
		cues({
			{ 0, function()
				kit.burst(T.Flake, { WHITE, hex("9fe8ff") }, ctx.pos, 26, 1.1, range(6, 16), range(0.35, 0.6), 6)
			end },
			{ SLAP, function()
				kit.burst(T.Puff, { WHITE }, ctx.floor + up * 0.5, 12, 1.8, range(5, 12), range(0.25, 0.45), 4)
			end },
			{ SHATTER, function()
				kit.burst(T.Flake, { WHITE, hex("9fe8ff") }, far + up * 3, 40, 1.4, range(10, 26), range(0.35, 0.65), 12)
				kit.burst(T.Square, { hex("ff4f6d"), hex("ffd23f"), hex("38c8ff"), WHITE }, far + up * 4, 56, 0.4, range(14, 34), range(0.45, 0.7), 34)
			end },
		}),
		function(t)
			-- It slows, spinning, like a puck.
			local u = clamp01((t - SLAP) / (SHATTER - SLAP))
			local go = 1 - (1 - u) ^ 1.6
			local base = ctx.floor + ctx.back * slide * go
			local spin = turn(0, go * 7, 0)
			local grow = outBack(t / 0.14)
			local on = t < SHATTER
			block.Transparency = if on then 0.45 else 1
			if on then
				block.Size = v3(size.X, max(0.1, size.Y * grow), size.Z)
				block.CFrame = cf(base + up * size.Y * grow / 2) * ctx.yaw * spin
			end
			if ctx.puppet then
				if on then
					ctx.puppet.place(cf(base + up * 0.5) * spin * turn(-0.08, 0, 0.06))
					if not tinted and t > 0.06 then
						tinted = true
						ctx.puppet.tint(hex("9fe4ff"), 0.6)
					end
				else
					ctx.puppet.hide()
				end
			end
			chunks(far, t - SHATTER, c.Ko.Time - SHATTER)
		end,
		flash(ctx, ctx.pos, 0.08, 14, 0.3), flash(ctx, far + up * 3, SHATTER, 17, 0.45), mark(ctx, ctx.floor + ctx.back * slide / 2, 0, 17, c.Ko.Time),
		glow(ctx, 0.08, 4), glow(ctx, SHATTER, 6), edgeGlow(ctx, SHATTER - 0.02),
	})
end

slams.skipper = function(ctx)
	local ice = spikes(ctx, if ctx.low then 8 else 20, { hex("a8ecff"), hex("6cc9f5"), hex("e6fbff") }, Enum.Material.Glass, 0.1, 5.4, 4)
	local once = cues({ { 0, function()
		ctx.kit.burst(T.Flake, { WHITE, hex("9fe8ff") }, ctx.floor + up * 0.8, 36, 1.2, range(10, 24), range(0.4, 0.7), 16)
		ctx.kit.burst(T.Puff, { WHITE }, ctx.floor + up * 0.5, 12, 2, range(9, 16), range(0.3, 0.55), 0)
	end } })
	return function(t)
		once(t)
		ice(t)
	end
end

-- Victory Lap -----------------------------------------------------------------------------------------------

builds.victorylap = function(ctx)
	local kit, c = ctx.kit, F.victorylap
	local LAND = c.Ko.Burst
	local steps = {}
	for i, s in { { 0, 2.3, 3.1 }, { -2.95, 1.5, 2.7 }, { 2.95, 1, 2.7 } } do
		local slab = kit.solid(Enum.PartType.Block, Enum.Material.SmoothPlastic, hex("2c4bd0"))
		local trim = kit.solid(Enum.PartType.Block, Enum.Material.Metal, hex("ffc23a"))
		steps[i] = { slab = slab, trim = trim, x = s[1], h = s[2], w = s[3] }
	end
	local top = 2.3
	local star = kit.mesh("victorylap", "star") or none
	local ribbon = streamer(ctx, 1.4, 0.35)
	local peak = ctx.floor + up * (top + 7)
	local function path(t: number): Vector3
		local u = clamp01(t / (LAND - 0.16))
		local a = -pi * 0.4 + u * 7.6
		local r = 4.7 * smooth(u * 4) * (1 - 0.6 * smooth((u - 0.8) / 0.2))
		local lap = ctx.floor + (ctx.right * cos(a) + ctx.back * sin(a)) * r + up * (2.6 + 6 * u * u)
		lap = ctx.from:Lerp(lap, smooth(u * 5))
		local dive = clamp01((t - LAND + 0.16) / 0.16)
		if dive > 0 then
			lap = lap:Lerp(peak, smooth(dive * 2))
			lap = if dive > 0.5 then peak:Lerp(ctx.floor + up * (top + 3), ((dive - 0.5) * 2) ^ 2) else lap
		end
		return lap
	end
	local fire = {}
	for i, f in { { -5, 8, "ff5c9a" }, { 4.6, 9.4, "4fc8ff" }, { 0.5, 11, "ffd23f" } } do
		table.insert(fire, { at = LAND + 0.1 + i * 0.09, p = ctx.floor + ctx.right * (f[1] :: number) + up * (f[2] :: number) + ctx.back * 3, color = hex(f[3] :: string) })
	end
	local impact = ctx.floor + up * (top + 3)
	local list: { { any } } = {
		{ 0.03, function()
			kit.burst(T.Puff, { hex("fff3d6") }, ctx.floor + up * 0.5, 12, 2, range(8, 15), range(0.25, 0.45), 0)
		end },
		{ LAND, function()
			kit.burst(T.Star, { c.Hot, c.Light, WHITE }, impact, 48, 1.2, range(14, 34), range(0.3, 0.6), 14)
			kit.burst(T.Feather, { WHITE, hex("ffe0a0"), hex("cfe0ff") }, impact, 18, 1.3, range(6, 16), range(0.4, 0.65), 6)
			kit.burst(T.Square, { hex("ff4f8b"), hex("ffd23f"), hex("38c8ff"), WHITE }, impact + up * 3, 40, 0.4, range(10, 26), range(0.4, 0.62), 26)
		end },
	}
	for _, f in fire do
		table.insert(list, { f.at, function()
			kit.burst(T.Star, { f.color, WHITE }, f.p, 16, 0.9, range(16, 20), range(0.25, 0.38), 8)
		end })
	end
	return all(ctx, {
		cues(list),
		function(t)
			local rise = outBack((t - 0.02) / 0.22) * (1 - smooth((t - c.Ko.Time + 0.18) / 0.18))
			for _, s in steps do
				local h = max(0.05, s.h * rise)
				local base = ctx.floor + ctx.right * s.x
				local on = t > 0.02 and rise > 0.03
				s.slab.Transparency, s.trim.Transparency = if on then 0 else 1, if on then 0 else 1
				s.slab.Size, s.slab.CFrame = v3(s.w, h, 3.2), cf(base + up * h / 2) * ctx.yaw
				s.trim.Size, s.trim.CFrame = v3(s.w + 0.16, 0.24, 3.36), cf(base + up * h) * ctx.yaw
			end
			local stand = ctx.floor + up * top * rise
			local after = t - LAND
			if ctx.puppet then
				if after < 0 then
					ctx.puppet.place(cf(stand) * turn(0, sin(t * 14) * 0.2, sin(t * 18) * 0.1))
				elseif after < 0.5 then
					ctx.puppet.place(cf(ctx.floor + up * (top + 16 * after - 14 * after * after) + ctx.back * 24 * after + ctx.right * 5 * after) * turn(-after * 12, 0, after * 4))
				else
					ctx.puppet.hide()
				end
			end
			if after < 0 then
				local p = path(t)
				star(cf(p) * turn(0, t * 13, 0), 1 + 1.3 * smooth(t / 0.2))
				ribbon(cf(p), t > 0.02)
			else
				local hop = after / 0.26
				star(cf(stand + up * (1.55 + 1.1 * max(0, sin(min(hop, 1) * pi)) * rise)) * ctx.yaw * turn(0, after * 5, 0), 2.4 * max(rise, 0))
				ribbon(cf(impact), false)
			end
		end,
		flash(ctx, impact, LAND, 20, 0.45), mark(ctx, ctx.floor, 0.04, 17, c.Ko.Time), glow(ctx, LAND, 8), edgeGlow(ctx, LAND - 0.02),
	})
end

slams.victorylap = function(ctx)
	local fly = thrown(ctx, if ctx.low then 5 else 12, function()
		local set = ctx.kit.mesh("victorylap", "star") or none
		return function(at: CFrame, k: number)
			set(at, k)
		end
	end, range(4, 10), range(10, 18), range(0.6, 1.1), range(0.3, 0.8), 1.2)
	local once = cues({ { 0, function()
		ctx.kit.burst(T.Star, { F.victorylap.Hot, F.victorylap.Light }, ctx.floor + up * 0.6, 34, 1, range(12, 28), range(0.35, 0.65), 22)
		ctx.kit.burst(T.Feather, { WHITE, hex("ffe0a0"), hex("cfe0ff") }, ctx.floor + up * 0.8, 18, 1.3, range(8, 18), range(0.45, 0.75), 8)
		ctx.kit.burst(T.Square, { hex("ff4f8b"), hex("ffd23f"), hex("38c8ff"), WHITE }, ctx.floor + up, 36, 0.4, range(12, 28), range(0.45, 0.75), 28)
	end } })
	return function(t)
		once(t)
		fly(ctx.floor, t, 0.95)
	end
end

-- Play ------------------------------------------------------------------------------------------------------

function HammerKo.has(id: string): boolean
	return builds[id] ~= nil and (F :: any)[id] ~= nil
end

-- A contact: the K.O. finisher, or a slam's burst (`pos` is then on the floor). `mine`: the local player landed it.
-- `head`: the hammer's head. Returns the duration, step(age) and the instances to destroy.
function HammerKo.contact(pos: Vector3, id: string, ko: boolean, victim: Model?, camera: Camera, mine: boolean, head: BasePart?): (number, Step, { Instance })
	local c = (F :: any)[id]
	local parts: { Instance } = {}
	local _, angle = camera.CFrame:ToOrientation()
	local yaw = turn(0, angle, 0)
	local floor = if ko then groundUnder(victim, pos) else pos - up * 0.45
	local ctx: Ctx = {
		id = id, pos = pos, floor = floor, yaw = yaw, right = yaw.RightVector, back = yaw.LookVector,
		low = Performance.low(), mine = mine, parts = parts, kit = FxKit.new(id, pos, parts), victim = victim, puppet = nil,
		from = if head then head.Position else pos,
	}
	local time = if ko then c.Ko.Time else F.SlamTime
	if ShieldFx.reducedMotion() then
		-- Reduced motion: the floor mark and a soft glow, no moving pieces and no flash.
		local plate = ctx.kit.plate()
		return time, function(t)
			plate(floor, if ko then 13 else 10, 0, 0.1 + 0.9 * smooth(t / time))
		end, parts
	end
	if not ko then
		return time, all(ctx, { slams[id](ctx), mark(ctx, floor, 0, 14, time), flash(ctx, floor + up * 1.2, 0, 9, 0.35), glow(ctx, 0, 4) }), parts
	end
	if not ctx.low then
		local ok, body = pcall(puppet, victim, floor, ctx.kit.folder, -ctx.back, time)
		ctx.puppet = if ok then body else nil
	end
	return time, builds[id](ctx), parts
end

return HammerKo
