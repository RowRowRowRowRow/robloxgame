--!strict
-- Queries shared by the physics owner and server. Dressing and characters
-- must never qualify as a support, an occluder or a wall.
local Config = require(script.Parent.Config)
local PressRules = require(script.Parent.Rules.PressRules)
local PressSurface = {}
local origin = Config.Halls.Presses.origin
local cached: RaycastParams? = nil
local observed: Instance? = nil

function PressSurface.params(at: Vector3): RaycastParams?
	if math.abs(at.X - origin.X) > Config.Rectangle.Length / 2 or math.abs(at.Z - origin.Z) > Config.Rectangle.Width / 2 then
		return nil
	end
	if not cached then
		local arena = workspace:FindFirstChild("Presses")
		if not arena then
			return nil
		end
		local solids: { Instance } = {}
		for _, child in arena:GetChildren() do
			if child:IsA("BasePart") and child.CanCollide then
				table.insert(solids, child)
			end
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = solids
		params.RespectCanCollide = true
		cached = params
		if observed ~= arena then
			observed = arena
			local function invalidate()
				cached = nil
			end
			arena.ChildAdded:Connect(invalidate)
			arena.ChildRemoved:Connect(invalidate)
		end
	end
	return cached
end

-- Shapecasts omit initial overlaps. A centre ray also catches a player
-- already touching a wall when the burst begins.
function PressSurface.travel(from: Vector3, delta: Vector3, params: RaycastParams): number
	local distance = delta.Magnitude
	if distance == 0 then
		return 0
	end
	local p = Config.Presses
	local hit = workspace:Spherecast(from, p.BodyRadius, delta, params)
	local centre = workspace:Raycast(from, delta, params)
	if centre then
		distance = math.min(distance, math.max(0, centre.Distance - p.BodyRadius))
	end
	return if hit then math.min(distance, math.max(0, hit.Distance - p.SurfacePadding)) else distance
end

function PressSurface.skid(root: BasePart, humanoid: Humanoid, planar: Vector2, dt: number)
	local pos = root.Position - origin
	local p = Config.Presses
	if math.abs(pos.X) > Config.Rectangle.Length / 2 or humanoid:GetState() == Enum.HumanoidStateType.Jumping then
		return
	end
	local v = root.AssemblyLinearVelocity
	local gap = pos.Y - humanoid.HipHeight - root.Size.Y / 2 - PressRules.height(p, pos.X, pos.Z)
	if math.abs(gap) > p.CrestSnap or v.Y > Config.Skid.MaxSpeed * p.Height / p.Run + p.CrestSnap then
		return
	end
	local ahead = pos + Vector3.new(planar.X, 0, planar.Y) * dt
	local vy = PressRules.slideY(p, pos, ahead, dt)
	if vy then
		root.AssemblyLinearVelocity = Vector3.new(v.X, vy, v.Z)
	end
end

return PressSurface
