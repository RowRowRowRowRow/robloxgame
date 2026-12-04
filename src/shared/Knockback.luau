--!strict
-- Applies a short forced velocity to a character root, then lets momentum carry.
-- Run it wherever the root is physically owned: the owning client for players, the server for bots.

local Knockback = {}

-- stop: at the end, drop the horizontal velocity instead of carrying it on (a lunge lands where it
-- was aimed instead of drifting past it).
function Knockback.apply(root: BasePart, velocity: Vector3, duration: number, stop: boolean?)
	local attachment = root:FindFirstChild("KnockbackAttachment") :: Attachment?
	if not attachment then
		local a = Instance.new("Attachment")
		a.Name = "KnockbackAttachment"
		a.Parent = root
		attachment = a
	end

	-- Replace any knockback already in progress.
	local existing = root:FindFirstChild("KnockbackVelocity")
	if existing then
		existing:Destroy()
	end

	local lv = Instance.new("LinearVelocity")
	lv.Name = "KnockbackVelocity"
	lv.Attachment0 = attachment
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	lv.MaxForce = math.huge
	lv.VectorVelocity = velocity
	lv.Parent = root

	task.delay(duration, function()
		if lv.Parent then
			lv:Destroy()
			if root.Parent then
				root.AssemblyLinearVelocity = if stop
					then Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
					else velocity
			end
		end
	end)
end

return Knockback
