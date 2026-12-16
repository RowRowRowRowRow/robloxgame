--!strict
-- Predicted Skid driver for our own character. The server only validates and times it; we own our
-- physics, so we run MovementRules.skidStep each frame and apply it with a planar LinearVelocity
-- (XZ plane, so gravity, slopes, edges and jumps still work). SkidPose lowers the body.
--
-- Slide-jump chain: jumping mid-slide (after Skid.JumpCooldown) keeps the horizontal speed through
-- the air (no friction, slower steering). Landing with the slide key held, or pressing it within
-- Skid.LandWindow of landing, continues the slide with Skid.LandBoost and a fresh duration. Landing
-- without it ends the skid: back to walking pace. The server is told of each takeoff and landing
-- (Move_Skid phases "jump" / "land") so it can refuse swings and parries mid-air.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local PressSurface = require(Shared.PressSurface)
local AbilityMotion = require(Shared.AbilityMotion)
local MovementRules = require(Shared.Rules.MovementRules)
local CameraController = require(script.Parent.CameraController)
local CombatCues = require(script.Parent.CombatCues)
local SkidPose = require(script.Parent.SkidPose)
local State = require(script.Parent.State)

local SkidRemote = Net.event("Move_Skid")
local SkidEndRemote = Net.event("Move_SkidEnd")

local player = Players.LocalPlayer
local cfg = Config.Skid

local FOV_PUSH = 6 -- degrees; the cap from the design contract
local ZOOM_OUT = Config.Camera.SkidZoomOut

type Vec = { X: number, Z: number }

local SkidClient = {}

-- Slide-jump chain counter: chained landings in the current skid, and the session's best.
local chain = 0
local bestChain = 0

local active = false
local airborne = false -- mid slide-jump
local held = false -- the slide key (or the touch toggle) is down
local landedAt: number? = nil -- landed without the key: the land window is open since then
local speed = 0
local dir: Vec = { X = 0, Z = -1 }
local startedAt = 0 -- the slide's start, or its last landing (duration and jump cooldown count from here)
local lv: LinearVelocity? = nil
local rootPart: BasePart? = nil
local humanoidRef: Humanoid? = nil
local stateConn: RBXScriptConnection? = nil

----------------------------------------------------------------------------
-- Lower body: SkidPose bends the legs (on every client); here we also drop our own HipHeight
-- with the same eased weight, so the body really sits lower (it replicates as our root position).

local hipHumanoid: Humanoid? = nil
local hipModel: Model? = nil
local baseHipHeight = 0

local function updateHip()
	local humanoid, model = hipHumanoid, hipModel
	if not humanoid or not model then
		return
	end
	if not humanoid.Parent then
		hipHumanoid, hipModel = nil, nil
		return
	end
	local w = SkidPose.weight(model)
	humanoid.HipHeight = baseHipHeight - Config.SkidPose.HipDrop * w
	if w <= 0 and not active then
		humanoid.HipHeight = baseHipHeight
		hipHumanoid, hipModel = nil, nil
	end
end

----------------------------------------------------------------------------

local function flatVec(v: Vector3): Vec?
	local m = math.sqrt(v.X * v.X + v.Z * v.Z)
	if m < 1e-3 then
		return nil
	end
	return { X = v.X / m, Z = v.Z / m }
end

-- Camera look when the shoulder camera drives facing; otherwise (touch) the move direction.
local function wantedDir(humanoid: Humanoid): Vec?
	if CameraController.isShiftLocked() then
		local camera = Workspace.CurrentCamera
		if camera then
			return flatVec(camera.CFrame.LookVector)
		end
		return nil
	end
	return flatVec(humanoid.MoveDirection)
end

function SkidClient.isSkidding(): boolean
	return active
end

-- Chained landings in the current skid (0 until the first one).
function SkidClient.chainCount(): number
	return chain
end

-- Mid slide-jump (the server refuses swings and parries until we land).
function SkidClient.isAirborne(): boolean
	if not active or airborne then
		return active and airborne
	end
	-- Leaving a side without pressing jump is also airborne, but it must
	-- not fabricate a chain boost or a client "jump" remote on a crest.
	local root, h = rootPart, humanoidRef
	if root and h then
		local params = PressSurface.params(root.Position)
		if params then
			local reach = h.HipHeight + root.Size.Y / 2 + cfg.AirborneHeight
			return Workspace:Raycast(root.Position, -Vector3.yAxis * reach, params) == nil
		end
	end
	return false
end

-- Landed without the slide key, and a press now would still continue the chain.
function SkidClient.inLandWindow(): boolean
	local at = landedAt
	return active and at ~= nil and MovementRules.inLandWindow(os.clock() - at, cfg)
end

-- End the skid. The root keeps its horizontal velocity so momentum carries on.
-- `notifyServer` is false when the server is the one that ended it.
function SkidClient.stop(notifyServer: boolean)
	if not active then
		return
	end
	active, airborne, landedAt = false, false, nil
	if stateConn then
		stateConn:Disconnect()
		stateConn = nil
	end
	local root = rootPart
	local alive = humanoidRef ~= nil and humanoidRef.Health > 0
	if lv then
		lv:Destroy()
		lv = nil
	end
	-- Not on death: the server's K.O. ragdoll flings the body, and a write here would fight it.
	if root and root.Parent and alive then
		local v = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(dir.X * speed, v.Y, dir.Z * speed)
	end
	rootPart, humanoidRef = nil, nil
	CameraController.setFovPush(0)
	CameraController.setZoomPush(0)
	if hipModel then
		SkidPose.set(hipModel, false) -- eases out; updateHip restores the HipHeight with it
	end
	if notifyServer then
		SkidRemote:FireServer(false)
	end
end

-- Landed into a continued slide: boost, fresh duration, tell the server.
local function continueChain()
	landedAt = nil
	chain += 1
	local slides = chain + 1 -- the first landing makes two slides in a row
	local newBest = chain > bestChain and chain >= 2
	bestChain = math.max(bestChain, chain)
	CombatCues.callout(
		"chain",
		if newBest then ("CHAIN x%d  BEST!"):format(slides) else ("CHAIN x%d"):format(slides),
		Config.Palette.CoreGold,
		0.66,
		26,
		1.2
	)
	speed = MovementRules.skidLand(speed, State.amCarrier(), cfg)
	startedAt = os.clock()
	if hipModel then
		SkidPose.set(hipModel, true) -- a fresh slide: renews the pose's safety cap
	end
	SkidRemote:FireServer(true, "land")
end

local function onJump()
	if not active or airborne then
		return
	end
	local kept = MovementRules.skidJump(speed, os.clock() - startedAt, State.amCarrier(), cfg)
	if not kept then
		SkidClient.stop(true) -- too soon after the slide started: a plain jump ends it
		return
	end
	speed, airborne, landedAt = kept, true, nil
	SkidRemote:FireServer(true, "jump")
end

local function onLanded()
	if not active or not airborne then
		return
	end
	airborne = false
	if held then
		continueChain()
	else
		landedAt = os.clock() -- keep sliding for the land window; a press continues the chain
	end
end

-- The slide key went down. Starts a skid, continues a chain in the land window, or (mid-air) marks
-- the key as held so the landing continues the chain. True if a skid is now running.
function SkidClient.press(): boolean
	held = true
	if active then
		if airborne then
			return true
		end
		if SkidClient.inLandWindow() then
			continueChain()
		end
		return true
	end
	return SkidClient.begin()
end

-- The slide key came up. Mid-air the skid carries on (the landing decides); on the ground it ends.
function SkidClient.release()
	held = false
	if active and not airborne then
		SkidClient.stop(true)
	end
end

-- Try to start a skid; true if it started (and the server was told).
function SkidClient.begin(): boolean
	if active then
		return true
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not character or not humanoid or not root or humanoid.Health <= 0 then
		return false
	end
	local now = Workspace:GetServerTimeNow()
	if math.max(State.cooldownReadyAt.Skid or 0, State.cooldownReadyAt.NoSkid or 0) > now then
		return false
	end
	local carrier = State.amCarrier()
	if carrier and not cfg.CarrierCanSkid then
		return false
	end

	-- Out of a dash or a wall kick's carried momentum: take over that velocity (it is what we are
	-- actually moving at; a wall kick's is planar).
	local kb = root:FindFirstChild("KnockbackVelocity") :: LinearVelocity?
	local vel = if not kb then root.AssemblyLinearVelocity
		elseif kb.VelocityConstraintMode == Enum.VelocityConstraintMode.Plane then Vector3.new(kb.PlaneVelocity.X, 0, kb.PlaneVelocity.Y)
		else kb.VectorVelocity
	local startDir = flatVec(vel)
	if not startDir then
		return false
	end
	local boostReady = (State.cooldownReadyAt.SkidBoost or 0) <= now
	local entry = MovementRules.skidEntry(math.sqrt(vel.X * vel.X + vel.Z * vel.Z), boostReady, carrier, cfg)
	if not entry then
		return false
	end
	if kb then
		kb:Destroy()
	end

	local attachment = root:FindFirstChild("SkidAttachment") :: Attachment?
	if not attachment then
		local a = Instance.new("Attachment")
		a.Name = "SkidAttachment"
		a.Parent = root
		attachment = a
	end
	local c = Instance.new("LinearVelocity")
	c.Name = "SkidVelocity"
	c.Attachment0 = attachment
	c.RelativeTo = Enum.ActuatorRelativeTo.World
	c.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	c.PrimaryTangentAxis = Vector3.xAxis
	c.SecondaryTangentAxis = Vector3.zAxis
	c.PlaneVelocity = Vector2.new(startDir.X * entry, startDir.Z * entry)
	c.MaxForce = math.huge
	c.Parent = root

	active, airborne, landedAt = true, false, nil
	chain = 0
	speed, dir, startedAt = entry, startDir, os.clock()
	lv, rootPart, humanoidRef = c, root, humanoid
	stateConn = humanoid.StateChanged:Connect(function(_, new)
		if new == Enum.HumanoidStateType.Jumping then
			onJump()
		elseif new == Enum.HumanoidStateType.Landed
			or new == Enum.HumanoidStateType.Running
			or new == Enum.HumanoidStateType.RunningNoPhysics
		then
			onLanded()
		end
	end)
	SkidPose.set(character, true)
	if hipModel ~= character then
		hipHumanoid, hipModel, baseHipHeight = humanoid, character, humanoid.HipHeight
	end
	CameraController.setFovPush(FOV_PUSH)
	CameraController.setZoomPush(ZOOM_OUT)
	SkidRemote:FireServer(true)
	return true
end

function SkidClient.start()
	SkidEndRemote.OnClientEvent:Connect(function()
		SkidClient.stop(false)
	end)
	RunService.PreSimulation:Connect(function(dt: number)
		if active then
			local humanoid, root, c = humanoidRef, rootPart, lv
			if not humanoid or not root or not c or not root.Parent or not c.Parent or humanoid.Health <= 0 then
				SkidClient.stop(true)
			else
				local carrier = State.amCarrier()
				local character = player.Character
				local at = landedAt
				if at and not MovementRules.inLandWindow(os.clock() - at, cfg) then
					SkidClient.stop(true) -- landed without the slide key: the chain is broken
				else
					local inAir = SkidClient.isAirborne()
					speed, dir = MovementRules.skidStep(speed, dir, wantedDir(humanoid), dt, carrier, cfg, inAir)
					-- Across an enemy oil slick a skid speeds up instead of slowing.
					if not inAir and AbilityMotion.slickUnder(root, humanoid, character and character:GetAttribute("BR_Side") :: string?) then
						speed = math.min(speed + Config.Abilities.slick.SkidGain * dt, if carrier then cfg.CarrierMaxSpeed else cfg.MaxSpeed)
					end
					if not at and MovementRules.skidOver(speed, os.clock() - startedAt, cfg, carrier, inAir) then
						SkidClient.stop(true)
					else
						c.PlaneVelocity = Vector2.new(dir.X * speed, dir.Z * speed)
						if not inAir then
							PressSurface.skid(root, humanoid, c.PlaneVelocity, dt)
						end
					end
				end
			end
		end
		updateHip()
	end)
end

return SkidClient
