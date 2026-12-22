--!strict
-- The dash-slot abilities that act at range or leave something in the arena: Rewind, Barricade,
-- Launch Pad, Tether, Oil Slick, Hammer Throw and Snare Mine (Config.Abilities, Rules/AbilityRules).
-- Combat calls in: `use` on a press, `resolve` when a wind-up ends, `strike` for a swing that may
-- break something, `slip` when someone escapes a chain, `step` every frame. Dash, Blink, Grapple and
-- Shockwave stay in Combat.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local AbilityMotion = require(Shared.AbilityMotion)
local AbilityRules = require(Shared.Rules.AbilityRules)
local CombatRules = require(Shared.Rules.CombatRules)
local ArtAssets = require(script.Parent.ArtAssets)
local Combatant = require(script.Parent.Combatant)

type Combatant = Combatant.Combatant

-- What Combat lends us (set there, so neither module requires the other twice).
export type Tools = {
	fx: (kind: string, position: Vector3, extra: any?) -> (),
	arenaParams: (match: any) -> RaycastParams,
	block: (match: any, parrier: Combatant, attacker: Combatant, now: number, stun: number) -> (),
}

type Placed = { kind: string, owner: Combatant, side: string, part: BasePart, dir: Vector3, armedAt: number, endsAt: number, last: { [Combatant]: number }, hp: number }
-- An oil slick still spilling: a puddle every TrailSpacing studs its owner moves until `untilT`.
type Spill = { owner: Combatant, model: Model?, untilT: number, last: Vector3, count: number }
type Thrown = { owner: Combatant, side: string, pos: Vector3, dir: Vector3, left: number, releasedAt: number, cooldownTill: number }
type Chain = { owner: Combatant, target: Combatant, ownerModel: Model?, targetModel: Model?, endsAt: number }
type World = { placed: { Placed }, thrown: { Thrown }, chains: { Chain }, spills: { Spill }, steppedAt: number }

local AB = Config.Abilities
-- What an enemy hammer can break, and the cue when it does.
local BREAK_CUE: { [string]: string } = { barricade = "barricadeBreak", mine = "mineBreak", pad = "padBreak" }

local Abilities = {}

local worlds: { [any]: World } = setmetatable({}, { __mode = "k" }) :: any
local tools: Tools

function Abilities.setup(t: Tools)
	tools = t
end

local function worldOf(match: any): World
	local w = worlds[match]
	if not w then
		w = { placed = {}, thrown = {}, chains = {}, spills = {}, steppedAt = 0 }
		worlds[match] = w
	end
	return w
end

local function flat(v: Vector3): Vector3?
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-3 then f.Unit else nil
end

local function facing(c: Combatant): Vector3
	return flat((c.root :: BasePart).CFrame.LookVector) or Vector3.new(0, 0, -1)
end

local function standing(c: Combatant): number
	return (if c.humanoid then c.humanoid.HipHeight else 2) + (c.root :: BasePart).Size.Y / 2
end

local function feetY(c: Combatant): number
	return (c.root :: BasePart).Position.Y - standing(c)
end

-- Can `c` be hit by `owner`'s side right now?
local function isTarget(match: any, owner: Combatant, c: Combatant, now: number): boolean
	return c ~= owner and c:isValid() and c.root ~= nil and match:isEnemy(owner, c) and not c:isInvulnerable(now)
end

-- Placed things -----------------------------------------------------------------------------------

local function removeAt(world: World, i: number)
	local d = table.remove(world.placed, i)
	if d then
		d.part:Destroy()
	end
end

local function wallAt(world: World, pos: Vector3): boolean
	for _, d in world.placed do
		if d.kind == "barricade" and math.abs(pos.Y - d.part.Position.Y) < AB.barricade.Height
			and (AbilityRules.inWall(pos, d.part.Position, d.dir, AB.barricade.Width, AB.barricade.Depth, 1))
		then
			return true
		end
	end
	return false
end

-- The floor spot up to `ahead` studs in front (stopped short of a wall), or nil: over nothing, or
-- within `gap` studs of a goal ring (a wall or a pad must not sit on the score spot).
local function spot(match: any, c: Combatant, dir: Vector3, ahead: number, gap: number?): RaycastResult?
	local params = tools.arenaParams(match)
	local from = (c.root :: BasePart).Position
	if ahead > 0 then
		local wall = workspace:Raycast(from, dir * (ahead + 1), params)
		from += dir * (if wall then math.max(0, wall.Distance - 1) else ahead)
	end
	local floor = workspace:Raycast(from + Vector3.yAxis, Vector3.new(0, -30, 0), params)
	if not floor or floor.Normal.Y < 0.7 or floor.Instance.Name == "Barricade" then
		return nil
	end
	if gap then
		for _, pad in match:goalPads() do
			local d = floor.Position - pad.center
			if Vector3.new(d.X, 0, d.Z).Magnitude < pad.radius + gap then
				return nil
			end
		end
	end
	return floor
end

-- `most`: how many of the owner's own may stand, the oldest going first (an oil trail: any number).
-- By default as many as the ability has charges, or one (a K.O. can make the next one ready early).
local function put(match: any, c: Combatant, kind: string, part: BasePart, dir: Vector3, now: number, most: number?)
	local world = worldOf(match)
	local spec = AB[kind]
	local limit = most or spec.Charges or 1
	local count = 1
	for i = #world.placed, 1, -1 do -- newest first
		if world.placed[i].kind == kind and world.placed[i].owner == c then
			count += 1
			if count > limit then
				removeAt(world, i)
			end
		end
	end
	part.Anchored = true
	part.CanTouch = false
	part:SetAttribute("BR_Kind", kind)
	part:SetAttribute("BR_Side", c.side)
	part:SetAttribute("BR_Color", c.color)
	part:SetAttribute("BR_ArmedAt", now + (spec.Arm or 0))
	part:SetAttribute("BR_EndsAt", now + spec.Duration)
	part.Parent = match:arenaModel()
	part:AddTag("BR_Placed") -- clients dress it (client/AbilityFx)
	table.insert(world.placed, {
		kind = kind, owner = c, side = c.side, part = part, dir = dir,
		armedAt = now + (spec.Arm or 0), endsAt = now + spec.Duration, last = {}, hp = spec.Hits or 1,
	})
end

-- A flat disc lying on the floor (tilted with a ramp), its axis up. CFrame's X axis is the cylinder's.
local function disc(floor: RaycastResult, radius: number, thickness: number, name: string): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(thickness, radius * 2, radius * 2)
	p.CanCollide, p.CanQuery, p.CastShadow = false, false, false
	local up = floor.Normal
	local side = up:Cross(Vector3.zAxis).Unit
	p.CFrame = CFrame.fromMatrix(floor.Position + up * (thickness / 2), up, side)
	return p
end

-- One oil puddle on `floor`. `trail`: a puddle of the trail behind the first (no splash on the client).
local function puddle(match: any, c: Combatant, floor: RaycastResult, radius: number, now: number, trail: boolean)
	local p = disc(floor, radius, 0.1, "OilSlick")
	p.Material, p.Color, p.Reflectance = Enum.Material.SmoothPlastic, AB.slick.Color, 0.12
	if trail then
		p:SetAttribute("BR_Trail", true)
	end
	put(match, c, "slick", p, Vector3.zero, now, math.huge)
	p:AddTag(AbilityMotion.SLICK_TAG)
end

-- A spill drops a puddle every TrailSpacing studs its owner moves along the floor, until it runs out.
local function stepSpills(match: any, world: World, now: number)
	local S = AB.slick
	for i = #world.spills, 1, -1 do
		local s = world.spills[i]
		local c = s.owner
		if now >= s.untilT or s.count >= S.TrailMax or c.model ~= s.model or not c:isValid() or not c.root
			or not table.find(match:combatants(), c)
		then
			table.remove(world.spills, i)
			continue
		end
		local pos = (c.root :: BasePart).Position
		local moved = Vector3.new(pos.X - s.last.X, 0, pos.Z - s.last.Z).Magnitude
		if moved > S.TrailJump then
			s.last = pos -- teleported (a rescue, a rewind, a blink): no oil along the way or at the far end yet
		elseif moved >= S.TrailSpacing then
			local floor = spot(match, c, facing(c), 0, nil)
			-- Only from the feet: in the air (a jump, a launch) nothing lands; try again next frame.
			if floor and math.abs(feetY(c) - floor.Position.Y) < S.TrailReach then
				s.last = floor.Position
				s.count += 1
				puddle(match, c, floor, S.TrailRadius, now, true)
			end
		end
	end
end

local function placeBarricade(match: any, c: Combatant, dir: Vector3, now: number): boolean
	local S = AB.barricade
	local floor = spot(match, c, dir, S.Ahead, S.GoalGap)
	if not floor then
		return false
	end
	local sunk = S.Sunk
	local wall = Instance.new("Part")
	wall.Name = "Barricade"
	wall.Size = Vector3.new(S.Width, S.Height + sunk, S.Depth)
	wall.Material = Enum.Material.DiamondPlate
	wall.Color = Config.Palette.Gunmetal
	local centre = floor.Position + Vector3.new(0, (S.Height - sunk) / 2, 0)
	wall.CFrame = CFrame.lookAt(centre, centre + dir)
	-- The modelled wall (Config.Art.BarricadeId), if it loaded: the Part stays as the invisible collision.
	local art = ArtAssets.clone("Barricade")
	if art then
		ArtAssets.tint(art, c.color)
		art:PivotTo(CFrame.lookAt(floor.Position, floor.Position + dir))
		art.Name = "Art"
		art.Parent = wall
		wall.Transparency = 1
		wall:SetAttribute("BR_Art", true) -- clients: the model brings its own lights
	end
	put(match, c, "barricade", wall, dir, now)
	-- Nobody ends up inside it: bodies in the way are nudged off the side they're on.
	for _, other in match:combatants() do
		local root = other.root
		if not root or not other:isValid() or math.abs(feetY(other) - floor.Position.Y) > S.Height then
			continue
		end
		local inside, side = AbilityRules.inWall(root.Position, centre, dir, S.Width, S.Depth, S.PushPad)
		if inside then
			match:endSkid(other, now, true)
			other:knockback(now, dir * (side * S.PushSpeed), S.PushTime, true)
		end
	end
	return true
end

-- Tether ------------------------------------------------------------------------------------------

local function unchain(world: World, i: number, broke: boolean, now: number)
	local ch = table.remove(world.chains, i) :: Chain
	if ch.owner.model == ch.ownerModel then
		ch.owner:setHolding(0)
	end
	if ch.target.model == ch.targetModel then
		ch.target:setChained(0)
		if not ch.target.player and ch.target.root then
			AbilityMotion.clear(ch.target.root)
		end
	end
	ch.owner:syncSkidBlock(now)
	ch.target:syncSkidBlock(now)
	local at = ch.target:position() or ch.owner:position()
	if at then
		tools.fx("tetherEnd", at, { model = ch.ownerModel, target = ch.targetModel, broke = broke })
	end
end

-- `c` got away (parried, dashed, was launched): every chain holding it breaks.
function Abilities.slip(match: any, c: Combatant, now: number)
	local world = worldOf(match)
	for i = #world.chains, 1, -1 do
		if world.chains[i].target == c then
			unchain(world, i, true, now)
		end
	end
end

local function fireTether(match: any, c: Combatant, aim: Vector3, now: number)
	local T = AB.tether
	local from = (c.root :: BasePart).Position
	local params = tools.arenaParams(match)
	local best: Combatant?, bestAngle = nil, T.HalfAngle
	for _, other in match:combatants() do
		if isTarget(match, c, other, now) then
			local d = (other.root :: BasePart).Position - from
			local angle = AbilityRules.angleTo(aim, d)
			if d.Magnitude <= T.Range and angle <= bestAngle and not workspace:Raycast(from, d, params) then
				best, bestAngle = other, angle
			end
		end
	end
	if not best then
		c.cooldowns:reset("Dash")
		c.cooldowns:use("Dash", now, T.MissCooldown)
		c:sendCooldown("Dash", now)
		tools.fx("tetherMiss", from, { model = c.model, to = from + aim * T.Range })
		return
	end
	local target = best
	if target:isParrying(now) then
		tools.block(match, target, c, now, Config.Combat.ParryStun)
		return
	end
	local world = worldOf(match)
	for i = #world.chains, 1, -1 do
		if world.chains[i].target == target or world.chains[i].owner == c then
			unchain(world, i, false, now) -- one chain per holder and per victim
		end
	end
	match:endSkid(target, now, true)
	match:endSkid(c, now, true)
	target:setChained(now + T.Duration)
	target:syncSkidBlock(now)
	c:setHolding(now + T.Duration)
	c:syncSkidBlock(now)
	table.insert(world.chains, { owner = c, target = target, ownerModel = c.model, targetModel = target.model, endsAt = now + T.Duration })
	tools.fx("tether", (target.root :: BasePart).Position, { model = c.model, target = target.model, duration = T.Duration })
end

-- Hammer throw ------------------------------------------------------------------------------------

-- One enemy hammer blow on a placed thing: it loses a hit, and breaks on its last.
local function damage(world: World, d: Placed)
	local i = table.find(world.placed, d)
	if not i then
		return
	end
	d.hp -= 1
	if d.hp <= 0 then
		tools.fx(BREAK_CUE[d.kind], d.part.Position, { color = d.owner.color })
		removeAt(world, i)
	else
		d.part:SetAttribute("BR_Hp", d.hp) -- clients show the damage
		tools.fx("barricadeHit", d.part.Position, { color = d.owner.color, left = d.hp })
	end
end

local function breakWall(world: World, part: Instance, side: string): boolean
	for _, d in world.placed do
		if d.part == part then
			if d.side == side then
				return false
			end
			damage(world, d)
			return true
		end
	end
	return false
end

local function throwHits(match: any, h: Thrown, target: Combatant, now: number)
	local S = AB.throw
	local at = (target.root :: BasePart).Position
	if target:isParrying(now) then
		tools.block(match, target, h.owner, now, Config.Combat.ParryStun)
		return
	end
	match:endSkid(target, now, true)
	if target.shieldHits > 0 then
		target:hitShield(now, true) -- the bomb stays in hand, as with a swing (Combat)
		tools.fx("shieldHit", at, { model = target.model, attacker = h.owner.model, left = target.shieldHits })
	end
	target:stun(now, S.Stun)
	target:sendReadyAt("Recovery", target.stunnedUntil)
	target:applySlow(now, S.SlowTime, S.Slow)
	h.owner:returnHammer(now, math.max(now, h.releasedAt + S.HitReturn))
	h.owner.cooldowns:release("Dash", h.cooldownTill, h.cooldownTill - (S.Cooldown - S.HitCooldown))
	h.owner:sendCooldown("Dash", now)
	tools.fx("throwHit", at, { model = target.model, attacker = h.owner.model, stun = S.Stun, back = S.HitReturn })
end

local function stepThrown(match: any, world: World, now: number, dt: number)
	local S = AB.throw
	for i = #world.thrown, 1, -1 do
		local h = world.thrown[i]
		if not table.find(match:combatants(), h.owner) then
			table.remove(world.thrown, i) -- its thrower left
			tools.fx("throwEnd", h.pos, { model = h.owner.model })
			continue
		end
		local go = math.min(h.left, S.Speed * dt)
		local to = h.pos + h.dir * go
		local params = tools.arenaParams(match)
		local wall = workspace:Raycast(h.pos, h.dir * go, params)
		if wall then
			to = wall.Position
		end
		local best: Combatant?, bestAt = nil, math.huge
		for _, c in match:combatants() do
			if isTarget(match, h.owner, c, now) then
				local at = (c.root :: BasePart).Position
				local f = AbilityRules.sweep(h.pos, to, at, S.Radius, S.BodyHalf)
				if f and f < bestAt and not workspace:Raycast(h.pos, at - h.pos, params) then -- not through a wall
					best, bestAt = c, f
				end
			end
		end
		h.pos, h.left = to, h.left - go
		if best or wall or h.left <= 1e-3 then
			table.remove(world.thrown, i)
			tools.fx("throwEnd", if best then (best.root :: BasePart).Position else to, { model = h.owner.model, wall = wall ~= nil and not best })
			if best then
				throwHits(match, h, best, now)
			elseif wall then
				breakWall(world, wall.Instance, h.side)
			end
		end
	end
end

-- Presses and wind-ups ----------------------------------------------------------------------------

-- A press of `kind`. Returns whether it is ours and went through. Placement is checked before the
-- cooldown is spent, so a press with nowhere to put it costs nothing.
function Abilities.use(match: any, c: Combatant, kind: string, dir: Vector3?, now: number): boolean
	local root = c.root
	local spec = AB[kind]
	if not root or not c.cooldowns:ready("Dash", now) or (spec.Charges and not c.cooldowns:ready(kind, now)) then
		return false
	end
	local aim = if dir and dir.Magnitude > 1e-3 then dir.Unit else facing(c)
	local heading = flat(aim) or facing(c)
	local pending: any = nil
	local ok = false
	if kind == "rewind" then
		local world = worldOf(match)
		local to = AbilityRules.rewindTo(c.trail, now, spec.Age, spec.MinAge, function(p)
			return wallAt(world, p)
		end)
		if to then
			ok = true
			pending = { kind = kind, at = now + spec.Windup, dir = Vector3.zero, to = to }
			tools.fx("rewindStart", root.Position, { model = c.model, to = to, windup = spec.Windup })
		end
	elseif kind == "barricade" then
		ok = placeBarricade(match, c, heading, now)
		if ok then
			tools.fx("barricade", root.Position, { model = c.model })
		end
	elseif kind == "pad" then
		local floor = spot(match, c, heading, spec.Ahead, spec.GoalGap)
		if floor then
			ok = true
			local p = disc(floor, spec.Radius, 0.4, "LaunchPad")
			p.Material, p.Color = Enum.Material.Metal, Config.Palette.Gunmetal
			p:SetAttribute("BR_Dir", heading)
			put(match, c, kind, p, heading, now)
		end
	elseif kind == "slick" then
		local floor = spot(match, c, heading, 0, nil)
		if floor then
			ok = true
			local world = worldOf(match)
			for i = #world.placed, 1, -1 do -- one spill at a time: the last one's puddles go
				if world.placed[i].kind == "slick" and world.placed[i].owner == c then
					removeAt(world, i)
				end
			end
			for i = #world.spills, 1, -1 do
				if world.spills[i].owner == c then
					table.remove(world.spills, i)
				end
			end
			puddle(match, c, floor, spec.Radius, now, false)
			table.insert(world.spills, { owner = c, model = c.model, untilT = now + spec.TrailTime, last = floor.Position, count = 0 })
		end
	elseif kind == "mine" then
		local floor = spot(match, c, heading, 0, nil)
		if floor then
			ok = true
			local p = disc(floor, 1.2, 0.5, "SnareMine")
			p.Material, p.Color = Enum.Material.Metal, Config.Palette.Gunmetal
			put(match, c, kind, p, heading, now)
		end
	elseif kind == "tether" or kind == "throw" then
		if kind == "throw" and not c.cooldowns:ready("Swing", now) then
			return false -- the hammer is still swinging (or not back yet)
		end
		ok = true
		if kind == "throw" then
			local pitch = math.clamp(CombatRules.pitchOf(aim), -spec.MaxPitch, spec.MaxPitch)
			aim = heading * math.cos(pitch) + Vector3.yAxis * math.sin(pitch)
		end
		c:unprotect() -- attacking ends spawn protection
		pending = { kind = kind, at = now + spec.Windup, dir = aim }
		tools.fx(kind .. "Start", root.Position, { model = c.model, dir = aim, windup = spec.Windup })
	end
	if not ok then
		tools.fx("abilityRefused", root.Position, { model = c.model })
		return false
	end
	if spec.Charges then -- counted on their own; the slot waits only once they are gone
		c.cooldowns:useCharge(kind, now, spec.Cooldown, spec.Charges)
		c.cooldowns:hold("Dash", c.cooldowns.readyAt[kind])
		c:sendCharges(kind)
	else
		c.cooldowns:use("Dash", now, spec.Cooldown)
	end
	c:sendCooldown("Dash", now)
	match:endSkid(c, now, true)
	c.pendingAbility = pending
	return true
end

-- The wind-up of `pending` ended and `c` may still act.
function Abilities.resolve(match: any, c: Combatant, pending: any, now: number)
	local root = c.root :: BasePart
	if pending.kind == "rewind" then
		local from = root.Position
		if wallAt(worldOf(match), pending.to) then
			tools.fx("abilityRefused", from, { model = c.model })
			return -- a barricade went up on the spot meanwhile
		end
		c:hop(now, pending.to - from)
		c.dashUntil = now
		c.dashEndPos = nil -- no momentum lunge from a predicted end point
		table.clear(c.trail)
		tools.fx("rewind", from, { model = c.model, to = pending.to })
	elseif pending.kind == "tether" then
		fireTether(match, c, pending.dir, now)
	elseif pending.kind == "throw" then
		local S = AB.throw
		c:throwHammer(now + S.Disarm)
		c.cooldowns:hold("Swing", now + S.Disarm)
		c:sendCooldown("Swing", now)
		local from = root.Position
		table.insert(worldOf(match).thrown, { owner = c, side = c.side, pos = from, dir = pending.dir, left = S.Range, releasedAt = now, cooldownTill = c.cooldowns.readyAt.Dash or 0 })
		tools.fx("throw", from, { model = c.model, dir = pending.dir, speed = S.Speed, range = S.Range, back = S.Disarm })
	end
end

-- A hammer swing by `attacker` came down (not parried): hit the enemy barricades, mines and launch pads
-- it reached (a barricade takes Hits blows, the others one). `from`: where it was swung from, or a slam's
-- landing point. Returns whether it hit any.
function Abilities.strike(match: any, attacker: Combatant, from: Vector3): boolean
	local world = worldOf(match)
	local CC = Config.Combat
	local slam = attacker.swingKind == "slam"
	local params = tools.arenaParams(match)
	local broke: { Placed } = {}
	for _, d in world.placed do
		if d.side == attacker.side or not BREAK_CUE[d.kind] then
			continue
		end
		local at = d.part.Position
		local points = { at + Vector3.yAxis }
		if d.kind == "barricade" then -- its ends too: it's wide
			local across = d.part.CFrame.RightVector * (AB.barricade.Width * 0.4)
			table.insert(points, at + across)
			table.insert(points, at - across)
			-- and the spot on it nearest the swing, so no gap between the samples is safe
			local right = d.part.CFrame.RightVector
			local half = AB.barricade.Width / 2
			table.insert(points, at + Vector3.yAxis + right * math.clamp((from - at):Dot(right), -half, half))
		end
		for _, p in points do
			local reach = if slam
				then CombatRules.inSlamRadius(from, p, attacker.slamRadius, CC.SlamHeight)
				else CombatRules.inSwingCone(from, attacker.swingDir, p, CC.SwingRange, CC.SwingHalfAngle, nil, CC.SwingVerticalHalfAngle, CC.SwingBodyHalfHeight)
			if reach then
				local hit = workspace:Raycast(from, p - from, params)
				if not hit or hit.Instance == d.part then
					table.insert(broke, d)
					break
				end
			end
		end
	end
	for _, d in broke do
		damage(world, d)
	end
	return #broke > 0
end

-- Every frame -------------------------------------------------------------------------------------

local function stepPlaced(match: any, world: World, now: number)
	local roster = match:combatants()
	for i = #world.placed, 1, -1 do
		local d = world.placed[i]
		if now >= d.endsAt or not d.part.Parent or not table.find(roster, d.owner) then
			removeAt(world, i)
			continue
		end
		if now < d.armedAt then
			continue
		end
		local at = d.part.Position
		if d.kind == "pad" then
			local S = AB.pad
			for _, c in roster do
				local root = c.root
				if not root or root.Anchored or not c:isValid() or c:isWindingUp() or c.pendingAbility or c:isKickAirborne(now)
					or now - (d.last[c] or -math.huge) < S.Again
					or not AbilityRules.onDisc(root.Position, feetY(c), at, S.Radius, S.Height)
				then
					continue
				end
				d.last[c] = now
				match:endSkid(c, now, true)
				Abilities.slip(match, c, now)
				c:knockback(now, d.dir * S.Forward + Vector3.new(0, S.Up, 0), S.Time, nil, Config.AntiCheat.ImpulseSlack)
				-- In the air like after a wall kick: a swing is a slam, parry and dash wait for the landing.
				c.wallKickAt = now
				c.kickAirUntil = now + Config.WallKick.AirTime
				tools.fx("padLaunch", at, { model = c.model })
			end
		elseif d.kind == "mine" then
			local S = AB.mine
			for _, c in roster do
				if isTarget(match, d.owner, c, now) and AbilityRules.onDisc((c.root :: BasePart).Position, feetY(c), at, S.Radius, S.Height) then
					match:endSkid(c, now, true)
					c:rootInPlace(now, S.Root)
					c:applySlow(now, S.Root + S.SlowTime, S.Slow) -- still limping for SlowTime once it lets go
					tools.fx("mineSnap", at, { model = c.model, duration = S.Root })
					removeAt(world, i)
					break
				end
			end
		end
	end
end

local function stepChains(match: any, world: World, now: number)
	local roster = match:combatants()
	for i = #world.chains, 1, -1 do
		local ch = world.chains[i]
		local o, t = ch.owner, ch.target
		if now >= ch.endsAt then
			unchain(world, i, false, now)
		elseif o.model ~= ch.ownerModel or t.model ~= ch.targetModel or not o:isValid() or not t:isValid()
			or o:isStunned(now) or match:carrier() == o or not table.find(roster, o) or not table.find(roster, t)
			or ((o.root :: BasePart).Position - (t.root :: BasePart).Position).Magnitude > AB.tether.Snap
		then
			unchain(world, i, true, now)
		end
	end
end

-- Bots are owned here, so oil and chains move them here. A bot walking into a barricade hops it.
local function stepBots(match: any, world: World, dt: number)
	for _, c in match:combatants() do
		local root, humanoid = c.root, c.humanoid
		if c.player or not root or not humanoid or root.Anchored or not c:isValid() then
			continue
		end
		local holder: BasePart? = nil
		for _, ch in world.chains do
			if ch.target == c then
				holder = ch.owner.root
			end
		end
		AbilityMotion.step(root, humanoid, c.side, holder, AB.slick.MaxSpeed, dt)
		for _, d in world.placed do
			if d.kind == "barricade" and humanoid.FloorMaterial ~= Enum.Material.Air then
				local near, side = AbilityRules.inWall(root.Position, d.part.Position, d.dir, AB.barricade.Width, AB.barricade.Depth, AB.barricade.BotHop)
				if near and humanoid.MoveDirection:Dot(d.dir) * side < -0.3 then
					humanoid.Jump = true
				end
			end
		end
	end
end

-- Remove everything (a goal, the end of play, the match closing).
function Abilities.clear(match: any, now: number)
	local world = worlds[match]
	if not world then
		return
	end
	for i = #world.chains, 1, -1 do
		unchain(world, i, false, now)
	end
	for i = #world.placed, 1, -1 do
		removeAt(world, i)
	end
	table.clear(world.spills)
	for _, h in world.thrown do
		tools.fx("throwEnd", h.pos, { model = h.owner.model })
	end
	table.clear(world.thrown)
	for _, c in match:combatants() do
		table.clear(c.trail)
		if not c.player and c.root then
			AbilityMotion.clear(c.root)
		end
	end
end

function Abilities.step(match: any, now: number)
	local world = worldOf(match)
	local dt = math.clamp(now - world.steppedAt, 0, 0.1)
	world.steppedAt = now
	for _, c in match:combatants() do
		c:updateHammer(now)
	end
	if not match:isLive() then
		Abilities.clear(match, now)
		return
	end
	local R = AB.rewind
	for _, c in match:combatants() do
		local pos = c:position()
		if pos and c.player and c:isValid() then
			AbilityRules.record(c.trail, now, pos, R.SampleEvery, R.Age)
		end
	end
	stepPlaced(match, world, now)
	stepSpills(match, world, now)
	stepThrown(match, world, now, dt)
	stepChains(match, world, now)
	stepBots(match, world, dt)
end

return Abilities
