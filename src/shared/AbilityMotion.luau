--!strict
-- Oil and the tether's chain act on the body through a planar LinearVelocity, like the skid. Run
-- AbilityMotion.step every physics step wherever the body is owned: the owning client for players
-- (client/AbilityFx), the server for bots (server/Abilities).

local CollectionService = game:GetService("CollectionService")

local Config = require(script.Parent.Config)
local AbilityRules = require(script.Parent.Rules.AbilityRules)

local AbilityMotion = {}

AbilityMotion.SLICK_TAG = "BR_Slick"
AbilityMotion.NAME = "AbilityVelocity"

-- The enemy slick `root` stands on, if any.
function AbilityMotion.slickUnder(root: BasePart, humanoid: Humanoid, side: string?): BasePart?
	if not side then
		return nil
	end
	local S = Config.Abilities.slick
	local feet = root.Position.Y - root.Size.Y / 2 - humanoid.HipHeight
	for _, part in CollectionService:GetTagged(AbilityMotion.SLICK_TAG) do
		if part:IsA("BasePart") and part:IsDescendantOf(workspace) and part:GetAttribute("BR_Side") ~= side
			and AbilityRules.onDisc(root.Position, feet, part.Position, part.Size.Y / 2, S.Height) -- each puddle its own size
		then
			return part
		end
	end
	return nil
end

function AbilityMotion.clear(root: BasePart)
	local lv = root:FindFirstChild(AbilityMotion.NAME)
	if lv then
		lv:Destroy()
	end
end

local function drive(root: BasePart, v: AbilityRules.Flat)
	local lv = root:FindFirstChild(AbilityMotion.NAME) :: LinearVelocity?
	if not lv then
		local attachment = root:FindFirstChild("AbilityAttachment") :: Attachment?
		if not attachment then
			local a = Instance.new("Attachment")
			a.Name = "AbilityAttachment"
			a.Parent = root
			attachment = a
		end
		local new = Instance.new("LinearVelocity")
		new.Name = AbilityMotion.NAME
		new.Attachment0 = attachment
		new.RelativeTo = Enum.ActuatorRelativeTo.World
		new.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
		new.PrimaryTangentAxis = Vector3.xAxis
		new.SecondaryTangentAxis = Vector3.zAxis
		new.MaxForce = math.huge
		new.PlaneVelocity = Vector2.new(v.X, v.Z)
		new.Parent = root
		return
	end
	lv.PlaneVelocity = Vector2.new(v.X, v.Z)
end

-- `holder`: the root of whoever has this body on a chain, or nil. `maxSpeed` caps the glide.
function AbilityMotion.step(root: BasePart, humanoid: Humanoid, side: string?, holder: BasePart?, maxSpeed: number, dt: number)
	-- A knockback, dash, wall kick or skid is driving the body: leave it alone.
	if humanoid.Health <= 0 or root:FindFirstChild("KnockbackVelocity") or root:FindFirstChild("SkidVelocity") then
		AbilityMotion.clear(root)
		return
	end
	local wish = { X = humanoid.MoveDirection.X * humanoid.WalkSpeed, Z = humanoid.MoveDirection.Z * humanoid.WalkSpeed }
	if holder and holder.Parent then
		local T = Config.Abilities.tether
		local d = root.Position - holder.Position
		-- Driven the whole time, not only when taut: a fresh constraint takes a moment to bite.
		drive(root, AbilityRules.leash({ X = d.X, Z = d.Z }, wish, T.Leash, T.PullGain, T.PullMax))
		return
	end
	if AbilityMotion.slickUnder(root, humanoid, side) then
		local now = root.AssemblyLinearVelocity
		drive(root, AbilityRules.glide({ X = now.X, Z = now.Z }, wish, Config.Abilities.slick.Grip, maxSpeed, dt))
		return
	end
	AbilityMotion.clear(root)
end

return AbilityMotion
