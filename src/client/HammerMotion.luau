--!strict
-- The moving parts of the Legendary and Exclusive hammers, and each one's own swing style. Client only, cosmetic:
-- strike times come from Config.Swing, so every hammer lands when the server resolves the hit.
--   bind(model)  a mover for a rigged hammer (ArtAssets sets BR_Rig), or nil. Held hammers are moved through their
--                welds, anchored copies (first person, locker turntable) by CFrame.
--   phase        how charged the wind-up is, and the kick that fades after the hit
--   flair        roll on the shaft, body turn, swing-plane tilt, lean and hop, on top of the shared swing poses
-- Part and pivot positions: shared/HammerRigs (generated from the Blender models).
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Rigs = require(Shared.HammerRigs)

local HammerMotion = {}
local sin, cos, abs, floor, rad = math.sin, math.cos, math.abs, math.floor, math.rad
local at, turn = CFrame.new, CFrame.Angles
local HALF = CFrame.Angles(0, math.pi, 0) -- the importer turns every mesh half round
HammerMotion.HALF = HALF

type Pose = { [string]: CFrame }
local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Where each pivot goes: `t` a running clock, `c` the wind-up's charge (0-1), `k` the kick after the hit (1 to 0).
local poses: { [string]: (P: Pose, t: number, c: number, k: number) -> () } = {
	binary = function(P, t, c, k)
		P.planet = turn(0, t * 0.7, 0)
		P.ring = turn(0.5 * sin(t * 0.5) + c * 3, t * 0.9, 0.35 * cos(t * 0.4))
		local w, s = t * 0.45 + k * 2, 0.22 * sin(t * 0.8) + c * 0.5
		P.moonA, P.moonB = turn(w + s, 0, 0), turn(w - s, 0, 0)
	end,
	kiln = function(P, t, c, k)
		for i = 0, 3 do
			local n = t * 0.5 + i * 0.25
			local step = floor(n) + smooth((n % 1) / 0.45)
			P["course" .. i] = turn(0, 0, (if i % 2 == 1 then -1 else 1) * (step * rad(36) + c * 1.9 + k * 0.25 * sin(k * 20)))
		end
		P.crown = at(0, 0.05 + 0.05 * sin(t * 2.2) + c * 0.38 + k * 0.25 * abs(sin(k * 9)), 0) * turn(0, t * 0.5 + c * 2, 0)
		P.bellows = at(0, 0, 0.05 * sin(t * 2.2) - c * 0.24)
	end,
	prism = function(P, t, c, k)
		for i = 0, 4 do
			local fold = 0.07 + 0.07 * sin(t * 1.3 + i * 0.4) + c * 0.93 - k * 0.3
			P["blade" .. i] = turn((2 - i) * rad(29) * fold - c * 0.5, 0, 0)
		end
		P.gem = at(0, 0.05 * sin(t * 1.7), 0) * turn(0, t * 0.8 + c * 5, 0)
	end,
	tempest = function(P, t, c, k)
		for i = 0, 5 do
			local a = i * 1.05
			local out = 0.02 * sin(t * 1.6 + i * 1.3) + c * 0.07 - k * 0.08 * cos(k * 12)
			P["puff" .. i] = at(cos(a) * out, out * 1.4, sin(a) * out)
		end
		local out = c * 0.3 + c * 0.03 * sin(t * 70)
		P.boltL = at(-(0.04 + 0.04 * sin(t * 1.9)) - out, 0, 0)
		P.boltR = at(0.04 + 0.04 * sin(t * 1.9 + 1) + out, 0, 0)
		P.sun = turn(0, 0, t * 0.5 + c * 3)
	end,
	corebreaker = function(P, t, c, k)
		local rig = Rigs.corebreaker.pivots
		for i = 0, 9 do
			local n = "plate" .. i
			P[n] = at((rig[n].at - rig.core.at).Unit * (0.03 + 0.035 * sin(t * 1.8 + i * 0.63) + c * 0.34))
		end
		P.core = turn(t * 0.4, t * 0.6, 0)
		P.clampA, P.clampB = at(0.02 + c * 0.2, 0, 0), at(-0.02 - c * 0.2, 0, 0)
		P.face = at(0, 0, c * 0.26 - k * 0.12 + 0.02 * sin(t * 1.8))
	end,
	skipper = function(P, t, c, k)
		local clap = if sin(t * 0.9) > 0.2 then math.max(0, sin(t * 6)) else 0
		local f = 0.1 + clap * 0.28 + c * 0.75 - k * 0.1
		P.flipL, P.flipR = turn(c * 0.5, f, 0), turn(c * 0.5, -f, 0)
		-- Open eyes keep the lids tucked inside the head.
		P.lids = if t % 3.1 > 2.97 or k > 0.25 then CFrame.identity else at(0, 0, 0.32)
		P.cap = at(0, 0.03 * abs(sin(t * 3)) + c * 0.1 + k * 0.5 * abs(sin(k * 5)), 0) * turn(0, 0, 0.06 * sin(t * 1.7) + k * 0.35 * sin(k * 12))
		P.tail = turn(0.22 * sin(t * 2.4) - c * 0.6 + k * 0.5, 0, 0)
	end,
	victorylap = function(P, t, c, k)
		local inner = -0.12 - 0.2 * sin(t * 2.6) + c * 0.5 - k * 0.75
		local outer = -0.05 - 0.25 * sin(t * 2.6 - 0.7) + c * 0.5 - k * 0.55
		local sweep = -0.1 + c * 0.5 - k * 0.3
		P.wingR, P.wingL = turn(sweep, 0, inner), turn(sweep, 0, -inner)
		P.wingR2, P.wingL2 = turn(0, 0, outer), turn(0, 0, -outer)
		P.star = at(0, 0.06 * sin(t * 2) + c * 0.1 + k * 0.3, 0) * turn(0, t * 1.3 + c * 8, 0)
	end,
}

type Item = { part: BasePart, pivot: string?, rel: CFrame, weld: Weld? }
export type Mover = { id: string, step: (t: number, c: number, k: number, roll: number?) -> () }

function HammerMotion.bind(model: Instance): Mover?
	local id = model:GetAttribute("BR_Rig")
	local rig = if type(id) == "string" then Rigs[id] else nil
	local handle = model:FindFirstChild("Handle", true)
	if not rig or not handle or not handle:IsA("BasePart") then
		return nil
	end
	local shaft = rig.parts[handle:GetAttribute("BR_RigPart") :: any]
	local scale = if shaft then handle.Size.Y / shaft.size.Y else 1 -- 1 unless the model was scaled
	local items: { Item } = {}
	for _, part in model:GetDescendants() do
		local name = part:GetAttribute("BR_RigPart")
		local spec = if type(name) == "string" and part:IsA("BasePart") then rig.parts[name] else nil
		if spec and type(name) == "string" then
			local pivot = name:match("^(.-)_")
			local p = if pivot then rig.pivots[pivot] else nil
			local weld = part:FindFirstChild("BR_RigWeld")
			table.insert(items, {
				part = part :: BasePart, pivot = if p then pivot else nil,
				rel = at((spec.at - (if p then p.at else Vector3.zero)) * scale) * HALF,
				weld = if weld and weld:IsA("Weld") then weld else nil,
			})
		end
	end
	-- Parents before the pivots that hang from them.
	local order: { string } = {}
	for name, p in rig.pivots do
		if not p.parent then
			table.insert(order, 1, name)
		else
			table.insert(order, name)
		end
	end
	local pose = poses[id :: string]
	local P: Pose, W: Pose = {}, {}
	local grip = handle:FindFirstChild("BR_GripWeld")
	local gripRest = if grip and grip:IsA("Weld") then grip.C0 else nil
	local rolled = false
	local moved: { BasePart }, to = {}, {} :: { CFrame }
	return {
		id = id :: string,
		step = function(t, c, k, roll)
			table.clear(P)
			pose(P, t, c, k)
			for _, name in order do
				local p = rig.pivots[name]
				local base = if p.parent then W[p.parent] * at((p.at - rig.pivots[p.parent].at) * scale) else at(p.at * scale)
				local o = P[name] or CFrame.identity
				W[name] = base * (o.Rotation + o.Position * scale)
			end
			local offset = (handle :: BasePart).PivotOffset
			local frame = (handle :: BasePart).CFrame * offset
			local turned = roll ~= nil and abs(roll) > 1e-3
			local world = (handle :: BasePart):FindFirstAncestorOfClass("Workspace") -- nil in a menu's preview
			table.clear(moved)
			table.clear(to)
			for _, item in items do
				if item.weld then
					if item.pivot then
						item.weld.C0 = offset * W[item.pivot] * item.rel
					end
				elseif item.part.Anchored and (item.pivot or turned) then
					local cf = frame * (if turned then turn(0, roll :: number, 0) else CFrame.identity) * (if item.pivot then W[item.pivot] else CFrame.identity) * item.rel
					if world then
						table.insert(moved, item.part)
						table.insert(to, cf)
					else
						item.part.CFrame = cf
					end
				end
			end
			if world and #moved > 0 then
				world:BulkMoveTo(moved, to, Enum.BulkMoveMode.FireCFrameChanged)
			end
			-- A held hammer rolls in the hand.
			if gripRest and grip and grip:IsA("Weld") and (turned or rolled) then
				rolled = turned
				grip.C0 = if turned then gripRest * offset * turn(0, roll :: number, 0) * offset:Inverse() else gripRest
			end
		end,
	}
end

-- Charge and kick `t` seconds into a swing.
function HammerMotion.phase(slam: boolean, t: number?): (number, number)
	if not t or t < 0 then
		return 0, 0
	end
	local S = Config.Swing
	local raise, strike = if slam then S.SlamRaiseTime else S.WindupTime, if slam then S.SlamStrikeTime else S.StrikeTime
	local kick = if t > strike then math.exp(-(t - strike) * 4.5) else 0
	return smooth(t / raise) * (1 - smooth((t - strike + 0.05) / 0.07)), if kick > 0.01 then kick else 0
end

export type Flair = { roll: number, yaw: number, tilt: number, lean: number, hop: number }
local NONE: Flair = { roll = 0, yaw = 0, tilt = 0, lean = 0, hop = 0 }
HammerMotion.NONE = NONE

-- `t` seconds into `id`'s swing: angles in degrees (0 or a whole turn at the end), hop in studs. Config.HammerSkins.Flair.
function HammerMotion.flair(id: string, slam: boolean, t: number?): Flair
	local entry = (Config.HammerSkins.Flair :: any)[id]
	local keys = entry and entry[if slam then "Slam" else "Swing"]
	if not keys or not t or t <= 0 then
		return NONE
	end
	local a = { 0, 0, 0, 0, 0, 0 }
	for _, b in keys do
		if t <= b[1] then
			local x = (t - a[1]) / math.max(b[1] - a[1], 1e-3)
			-- Ease out of the ready stance, accelerate into the strike.
			x = if b[7] then x * x else 1 - (1 - x) ^ 2
			local function mix(i: number): number
				return a[i] + (b[i] - a[i]) * x
			end
			return { roll = mix(2), yaw = mix(3), tilt = mix(4), lean = mix(5), hop = mix(6) }
		end
		a = b
	end
	return NONE
end

return HammerMotion
