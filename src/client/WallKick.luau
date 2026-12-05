--!strict
-- Wall kick for our own character, predicted (we own our physics). No new input: press jump again
-- while in the air next to any wall and we kick off it. The kick comes from our speed
-- (MovementRules.wallKick; the carrier's is weaker). One per airtime: touching the ground rearms it.
-- A press up to Config.WallKick.Buffer before reaching the wall still counts. The server checks each
-- kick (Move_WallKick) and stops us if it refuses one. After a kick, a swing is the slam; parry and
-- dash wait for the landing (Input asks isAirborne).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local MovementRules = require(Shared.Rules.MovementRules)
local CameraController = require(script.Parent.CameraController)
local Fx = require(script.Parent.Fx)
local SkidClient = require(script.Parent.SkidClient)
local State = require(script.Parent.State)

local KickRemote = Net.event("Move_WallKick")
local KickRefusedRemote = Net.event("Move_WallKickRefused")

local WK = Config.WallKick
local player = Players.LocalPlayer

-- A held jump key repeats JumpRequest every frame; a gap this long means a fresh press.
local PRESS_GAP = 0.12
-- Directions searched for a wall, besides our velocity and facing (8 around).
local COMPASS: { Vector3 } = {}
for i = 0, 7 do
	local a = i * math.pi / 4
	table.insert(COMPASS, Vector3.new(math.sin(a), 0, math.cos(a)))
end

local WallKick = {}

local airborneSince: number? = nil -- when we left the ground (nil: on it)
local usedThisAir = false
local bufferedUntil = 0
local kickedAt = 0
local landedSinceKick = true
local lastRequest = -math.huge
-- Recent horizontal velocities: hitting the wall stops us before the press is read, so the kick
-- uses the fastest of the last IMPACT_MEMORY seconds (the speed we came in with).
local IMPACT_MEMORY = 0.25
local recent: { { t: number, v: Vector3 } } = {}
local canKick: () -> boolean = function()
	return false
end

-- In the air after a kick (a swing is the slam; parry and dash wait for the landing).
function WallKick.isAirborne(): boolean
	return not landedSinceKick and os.clock() - kickedAt < WK.AirTime
end

-- Input decides when a kick is allowed (live play, not mid-swing or recovering).
function WallKick.setGate(gate: () -> boolean)
	canKick = gate
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true

-- Walls within reach, nearest first. Any solid, near-vertical surface that isn't a character counts.
local function findWalls(root: BasePart, character: Model): { RaycastResult }
	local exclude: { Instance } = { character }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(exclude, p.Character)
		end
	end
	rayParams.FilterDescendantsInstances = exclude
	local dirs = table.clone(COMPASS)
	local v = Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z)
	if v.Magnitude > 1 then
		table.insert(dirs, 1, v.Unit)
	end
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	if look.Magnitude > 0.1 then
		table.insert(dirs, look.Unit)
	end
	local found: { RaycastResult } = {}
	for _, d in dirs do
		for _, dy in { 0, -1.2 } do
			local hit = workspace:Raycast(root.Position + Vector3.new(0, dy, 0), d * WK.Reach, rayParams)
			if hit and math.abs(hit.Normal.Y) < 0.45 then
				local model = hit.Instance:FindFirstAncestorWhichIsA("Model")
				local isBody = model ~= nil and model:FindFirstChildOfClass("Humanoid") ~= nil -- e.g. the dummy
				if not isBody then
					table.insert(found, hit)
				end
			end
		end
	end
	table.sort(found, function(a, b)
		return a.Distance < b.Distance
	end)
	return found
end

local function tryKick(): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not character or not humanoid or not root or humanoid.Health <= 0 or not canKick() then
		return false
	end
	local since = airborneSince
	if usedThisAir or not since or os.clock() - since < WK.MinAirTime then
		return false
	end
	local v = Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z)
	for _, s in recent do
		if s.v.Magnitude > v.Magnitude then
			v = s.v
		end
	end
	-- The nearest wall we're moving into or along (in a corner, not one we're moving away from).
	local normal: Vector3, contact: Vector3, out: MovementRules.Dir?, up = Vector3.zero, Vector3.zero, nil, 0
	for _, hit in findWalls(root, character) do
		local n = Vector3.new(hit.Normal.X, 0, hit.Normal.Z).Unit
		out, up = MovementRules.wallKick({ X = v.X, Z = v.Z }, { X = n.X, Z = n.Z }, State.amCarrier(), WK)
		if out then
			normal, contact = n, hit.Position
			break
		end
	end
	if not out then
		return false
	end
	SkidClient.stop(true) -- a kick ends the skid
	usedThisAir, kickedAt, landedSinceKick = true, os.clock(), false
	local horizontal = Vector3.new(out.X, 0, out.Z)
	-- The pop up is set once (gravity takes it from there); the push off the wall is held for
	-- HoldTime, or the Humanoid's air control (still steering into the wall) would cancel it at once.
	-- Named like a knockback so a slam or a real knockback replaces it.
	local existing = root:FindFirstChild("KnockbackVelocity")
	if existing then
		existing:Destroy()
	end
	root.AssemblyLinearVelocity = Vector3.new(out.X, up, out.Z)
	local attachment = root:FindFirstChild("KnockbackAttachment") :: Attachment?
	if not attachment then
		local a = Instance.new("Attachment")
		a.Name = "KnockbackAttachment"
		a.Parent = root
		attachment = a
	end
	local lv = Instance.new("LinearVelocity")
	lv.Name = "KnockbackVelocity"
	lv.Attachment0 = attachment
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	lv.PrimaryTangentAxis = Vector3.xAxis
	lv.SecondaryTangentAxis = Vector3.zAxis
	lv.PlaneVelocity = Vector2.new(out.X, out.Z)
	lv.MaxForce = math.huge
	lv.Parent = root
	task.delay(WK.HoldTime, function()
		if lv.Parent then
			lv:Destroy()
		end
	end)
	table.clear(recent) -- the next kick starts from this one's speed
	if horizontal.Magnitude > 0.1 then
	-- Turn to face the way we kicked off, briefly: it reads as a push off the wall.
		root.CFrame = CFrame.lookAt(root.Position, root.Position + horizontal.Unit)
		CameraController.holdFacing(horizontal.Unit, WK.PoseTime * 0.6)
	end
	Fx.wallKick(contact, normal, character, State.amCarrier())
	KickRemote:FireServer(normal)
	return true
end

function WallKick.start()
	UserInputService.JumpRequest:Connect(function()
		local now = os.clock()
		local fresh = now - lastRequest > PRESS_GAP
		lastRequest = now
		-- Only a fresh press made in the air: the press that jumped us off the ground never kicks.
		if fresh and airborneSince ~= nil and not tryKick() then
			bufferedUntil = now + WK.Buffer
		end
	end)
	RunService.Heartbeat:Connect(function()
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not humanoid then
			return
		end
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local now = os.clock()
			local v = root.AssemblyLinearVelocity
			table.insert(recent, { t = now, v = Vector3.new(v.X, 0, v.Z) })
			while recent[1] and now - recent[1].t > IMPACT_MEMORY do
				table.remove(recent, 1)
			end
		end
		if humanoid.FloorMaterial == Enum.Material.Air then
			airborneSince = airborneSince or os.clock()
		else
			airborneSince, usedThisAir, bufferedUntil = nil, false, 0
			if os.clock() - kickedAt > 0.1 then
				landedSinceKick = true
			end
		end
		if bufferedUntil > os.clock() and tryKick() then
			bufferedUntil = 0
		end
	end)
	-- The server refused the kick (it already stopped us): undo the prediction's locks.
	KickRefusedRemote.OnClientEvent:Connect(function()
		landedSinceKick, usedThisAir = true, false
	end)
	player.CharacterAdded:Connect(function()
		airborneSince, usedThisAir, bufferedUntil, landedSinceKick = nil, false, 0, true
	end)
end

return WallKick
