--!strict
-- Applies a short forced velocity to a character root, then lets momentum carry.
-- Run it wherever the root is physically owned: the owning client for players, the server for bots.

local RunService = game:GetService("RunService")

local PressSurface = require(script.Parent.PressSurface)
local Knockback = {}

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true

-- stop: at the end, drop the horizontal velocity instead of carrying it on (a lunge lands where it
-- was aimed instead of drifting past it).
function Knockback.apply(root: BasePart, velocity: Vector3, duration: number, stop: boolean?)
	local params = PressSurface.params(root.Position)
	if params and duration > 0 and (velocity.X ~= 0 or velocity.Z ~= 0) then
		local delta = velocity * duration
		local travel = PressSurface.travel(root.Position, delta, params)
		if travel < delta.Magnitude then
			duration = travel / velocity.Magnitude
			stop = true
		end
	end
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

	if params and duration <= 0 then
		root.AssemblyLinearVelocity = Vector3.zero
		return
	end
	local lv = Instance.new("LinearVelocity")
	lv.Name = "KnockbackVelocity"
	lv.Attachment0 = attachment
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	lv.MaxForce = math.huge
	lv.VectorVelocity = velocity
	lv.Parent = root

	-- A push downward (the slam's descent) ends the moment the character reaches the ground:
	-- held on with unlimited force it would press the body into the floor, and the physics
	-- would then launch it back up.
	if velocity.Y < 0 then
		local model = root:FindFirstAncestorOfClass("Model")
		local humanoid = model and model:FindFirstChildOfClass("Humanoid")
		local standing = (if humanoid then humanoid.HipHeight else 2) + root.Size.Y / 2
		local conn: RBXScriptConnection? = nil
		conn = RunService.Heartbeat:Connect(function(dt)
			if not lv.Parent or not root.Parent then
				(conn :: RBXScriptConnection):Disconnect()
				return
			end
			groundParams.FilterDescendantsInstances = { model or root }
			groundParams.CollisionGroup = root.CollisionGroup -- what the body actually stands on
			local reach = standing + 0.5 - velocity.Y * dt
			local hit = workspace:Raycast(root.Position, Vector3.new(0, -reach, 0), params or groundParams)
			if hit then
				-- About to reach the floor this frame: put the body on it, at rest.
				(conn :: RBXScriptConnection):Disconnect()
				lv:Destroy()
				root.AssemblyLinearVelocity = Vector3.zero
				local drop = hit.Distance - standing
				if drop > 0.05 then
					root.CFrame -= Vector3.new(0, drop, 0)
				end
			end
		end)
	end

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
