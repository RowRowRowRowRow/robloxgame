--!strict
-- Maps PC / gamepad / touch input to combat intents. The server validates everything.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local State = require(script.Parent.State)
local Controls = require(script.Parent.Controls)
local CameraController = require(script.Parent.CameraController)
local Fx = require(script.Parent.Fx)
local SkidClient = require(script.Parent.SkidClient)
local SwingAnim = require(script.Parent.SwingAnim)
local WallKick = require(script.Parent.WallKick)

local SwingRemote = Net.event("Combat_Swing")
local ParryRemote = Net.event("Combat_Parry")
local DashRemote = Net.event("Combat_Dash")
local ProgressUi = require(script.Parent.ProgressUi)

local player = Players.LocalPlayer
local DASH_FOV_PUSH = 3 -- degrees, for the dash's duration
local SWING_CUE_TIMEOUT = 0.25

local Input = {}

-- After a swing press you're committed for the wind-up: no swing, parry or dash.
local committedUntil = 0
local awaitingSwingCue = false
local dashUntil = 0
local parryUntil = 0
local parryBlocked = false
local parryBufferedUntil = 0 -- a parry pressed just too early is retried until this

-- True while the server says we're recovering (whiffed, or stunned by a parry).
local function recovering(): boolean
	return (State.cooldownReadyAt.Recovery or 0) > Workspace:GetServerTimeNow()
end

local function locked(): boolean
	return os.clock() < committedUntil or recovering()
end

local function root(): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function flat(v: Vector3): Vector3?
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-3 then f.Unit else nil
end

-- Aim where the camera looks on mouse/gamepad; where the character faces on touch.
local function aimDirection(): Vector3?
	local r = root()
	if not r then
		return nil
	end
	if Controls.touch() then
		return flat(r.CFrame.LookVector)
	end
	local camera = Workspace.CurrentCamera
	return if camera then flat(camera.CFrame.LookVector) else flat(r.CFrame.LookVector)
end

-- The hammer's full aim, pitch included. Left/right: the camera's look (as before). Up/down: toward
-- what the centre of the screen points at (the first thing the camera ray hits, else far along it),
-- from our root, so looking at an enemy above or below aims at them; the shoulder offset never turns
-- the swing sideways. Touch aims flat where the character faces. The server checks the pitch.
local aimRay = RaycastParams.new()
aimRay.FilterType = Enum.RaycastFilterType.Exclude
local function aimDirection3D(): Vector3?
	local r = root()
	local camera = Workspace.CurrentCamera
	if not r or not camera or Controls.touch() then
		return aimDirection()
	end
	aimRay.FilterDescendantsInstances = { player.Character :: Instance }
	local origin, look = camera.CFrame.Position, camera.CFrame.LookVector
	local hit = Workspace:Raycast(origin, look * 200, aimRay)
	local target = if hit then hit.Position else origin + look * 200
	local yaw = flat(look)
	if not yaw then
		return aimDirection()
	end
	local d = target - r.Position
	local across = Vector3.new(d.X, 0, d.Z).Magnitude
	-- Something hit right beside us (a wall at our shoulder): use the camera's own pitch.
	local pitch = if across < 1 then math.asin(math.clamp(look.Y, -1, 1)) else math.atan2(d.Y, across)
	return yaw * math.cos(pitch) + Vector3.yAxis * math.sin(pitch)
end

local function faceDirection(dir: Vector3)
	local r = root()
	if r then
		r.CFrame = CFrame.lookAt(r.Position, r.Position + dir)
	end
end

-- Combat actions apply in a match or in the practice room.
local function inPlay(): boolean
	return not State.menuOpen and UserInputService:GetFocusedTextBox() == nil
		and (State.inMatch() or State.inPractice())
end

local function inLivePlay(): boolean
	local m = State.match
	return State.inPractice() or (m ~= nil and m.state == "Live")
end

local function cooldownReady(action: string, now: number): boolean
	return (State.cooldownReadyAt[action] or 0) <= now
end

-- Bomb Bash, the carrier's attack (on the swing input): a short shove where the camera looks.
-- Committed for its wind-up, like a swing.
local function bash(): Enum.ContextActionResult
	local clock = os.clock()
	if locked() or not inLivePlay() or not cooldownReady("Bash", Workspace:GetServerTimeNow())
		or SkidClient.isAirborne() or clock < dashUntil or (clock < parryUntil and not parryBlocked)
	then
		return Enum.ContextActionResult.Sink
	end
	SkidClient.stop(true) -- the bash plants your feet: it ends the skid
	WallKick.stopCarry() -- and a wall kick's carried momentum
	local dir = aimDirection()
	if dir then
		faceDirection(dir)
	end
	committedUntil = os.clock() + Config.Bash.Windup
	SwingAnim.playBash(player.Character) -- the shoulder ram starts now; the server sends the lunge
	Fx.ownBash() -- the first-person shove
	SwingRemote:FireServer(dir)
	return Enum.ContextActionResult.Sink
end

local function onSwing(_: string, inputState: Enum.UserInputState): Enum.ContextActionResult
	if inputState ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	if not inPlay() then
		return Enum.ContextActionResult.Pass
	end
	if State.amCarrier() and not Config.Combat.CarrierCanSwing then
		return bash()
	end
	local now = os.clock()
	if locked() or not inLivePlay() or not cooldownReady("Swing", Workspace:GetServerTimeNow())
		or now < dashUntil or (now < parryUntil and not parryBlocked)
	then
		return Enum.ContextActionResult.Sink
	end
	if SkidClient.isAirborne() or WallKick.isAirborne() then
		-- Mid slide-jump or after a wall kick: the big slam. The server lifts us and ends the skid.
		-- Full 3D aim: if the server still sees us on the ground it makes this a hammer swing, and
		-- that one keeps the pitch (the slam flattens it).
		local dir = aimDirection3D()
		local flatDir = dir and flat(dir)
		if flatDir then
			faceDirection(flatDir)
		end
		SwingAnim.play(player.Character, true)
		Fx.ownSwing(true)
		local deadline = now + Config.Combat.SlamWindup
		committedUntil = deadline
		awaitingSwingCue = true
		task.delay(SWING_CUE_TIMEOUT, function()
			if awaitingSwingCue and committedUntil == deadline then
				awaitingSwingCue = false
				committedUntil = 0
			end
		end)
		SwingRemote:FireServer(dir)
		return Enum.ContextActionResult.Sink
	end
	SkidClient.stop(true) -- a swing ends the skid first: normal wind-up speed, no lunge
	local dir = aimDirection3D() -- pitch included: the server's hit check uses it
	local flatDir = dir and flat(dir)
	if flatDir then
		faceDirection(flatDir) -- immediate visual feedback; the server uses the sent direction
	end
	SwingAnim.play(player.Character)
	Fx.ownSwing(false)
	local deadline = now + Config.Combat.SwingWindup
	committedUntil = deadline
	awaitingSwingCue = true
	task.delay(SWING_CUE_TIMEOUT, function()
		if awaitingSwingCue and committedUntil == deadline then
			awaitingSwingCue = false
			committedUntil = 0
		end
	end)
	SwingRemote:FireServer(dir)
	return Enum.ContextActionResult.Sink
end

-- Raise the parry if it looks usable. False: not yet, so the press is worth keeping for a moment.
local function tryParry(): boolean
	if not Config.Combat.ParryEnabled or (State.amCarrier() and not Config.Combat.CarrierCanParry) then
		return true -- switched off (the carrier bashes instead): drop the press
	end
	if locked() or SkidClient.isAirborne() or WallKick.isAirborne() -- mid slide-jump or wall kick: land first
		or not cooldownReady("Parry", Workspace:GetServerTimeNow())
	then
		return false
	end
	if SkidClient.isSkidding() then
		SkidClient.stop(true) -- a parry breaks the skid
	end
	local now = os.clock()
	if inLivePlay() and now >= parryUntil then
		parryUntil = now + Config.Combat.ParryWindow
		Fx.ownParry()
		parryBlocked = false
	end
	ParryRemote:FireServer()
	return true
end

local function onParry(_: string, inputState: Enum.UserInputState): Enum.ContextActionResult
	if inputState ~= Enum.UserInputState.Begin or not inPlay() then
		return Enum.ContextActionResult.Pass
	end
	parryBufferedUntil = if tryParry() or not inLivePlay() then 0 else os.clock() + Config.Combat.ParryBuffer
	return Enum.ContextActionResult.Sink
end

-- Hold to skid (touch: tap to toggle). A press starts a skid, or continues a slide-jump chain when
-- held through a landing or pressed just after it; a release ends a skid on the ground.
local function onSkid(_: string, inputState: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	-- Toggle for a touch press (the on-screen button), by the input itself: the preferred device can
	-- change between a press and its release.
	local toggle = input.UserInputType == Enum.UserInputType.Touch
	if inputState ~= Enum.UserInputState.Begin then
		if not toggle then
			SkidClient.release() -- no-op when not skidding; mid-air the landing decides
		end
		return Enum.ContextActionResult.Pass
	end
	if not inPlay() then
		return Enum.ContextActionResult.Pass
	end
	if toggle and SkidClient.isSkidding() and not SkidClient.inLandWindow() then
		SkidClient.release() -- second tap: let go
		return Enum.ContextActionResult.Sink
	end
	if locked() or not inLivePlay() then
		return Enum.ContextActionResult.Sink
	end
	SkidClient.press() -- checks speed and cooldown, tells the server
	return Enum.ContextActionResult.Sink
end

local function onDash(_: string, inputState: Enum.UserInputState): Enum.ContextActionResult
	if inputState ~= Enum.UserInputState.Begin or not inPlay() then
		return Enum.ContextActionResult.Pass
	end
	local now = Workspace:GetServerTimeNow()
	if State.amCarrier() and not Config.Combat.CarrierCanDash then
		return Enum.ContextActionResult.Sink -- carriers can't dash (their Bomb Bash is the swing button)
	end
	if locked() or not inLivePlay() or not cooldownReady("Dash", now) or not cooldownReady("Rooted", now)
		or WallKick.isAirborne() -- no dash in the air after a wall kick
	then
		return Enum.ContextActionResult.Sink
	end
	SkidClient.stop(true) -- an accepted dash ends the skid
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local moveDir = humanoid and flat(humanoid.MoveDirection)
	local ability = ProgressUi.active() -- the dash slot may hold another ability (server/Combat useAbility)
	local spec = (Config.Abilities :: any)[ability]
	local aim = spec and spec.Aim
	if aim == "look" then
		DashRemote:FireServer(Workspace.CurrentCamera.CFrame.LookVector) -- hook where you look, up or down
	elseif aim == "target" then
		DashRemote:FireServer(aimDirection3D()) -- at what the crosshair is on
	elseif aim == "flat" then
		DashRemote:FireServer(aimDirection())
	else
		DashRemote:FireServer(moveDir or aimDirection())
	end
	-- A short FOV push when the dash will be accepted (Dash only: the others move on the server's cue).
	if ability == "dash" then
		dashUntil = os.clock() + Config.Combat.DashDuration
		CameraController.setFovPush(DASH_FOV_PUSH)
		task.delay(Config.Combat.DashDuration + 0.1, function()
			if not SkidClient.isSkidding() then -- a skid out of the dash keeps its own push
				CameraController.setFovPush(0)
			end
		end)
	end
	return Enum.ContextActionResult.Sink
end

function Input.start()
	-- Wall kicks need live play (match or practice) and no committed swing or recovery.
	WallKick.setGate(function()
		return inLivePlay() and inPlay() and not locked() and os.clock() >= dashUntil
	end)
	RunService.Heartbeat:Connect(function()
		if parryBufferedUntil > 0 and (os.clock() > parryBufferedUntil or not inPlay() or not inLivePlay() or tryParry()) then
			parryBufferedUntil = 0
		end
	end)
	player.CharacterAdded:Connect(function()
		committedUntil, dashUntil, parryUntil, parryBufferedUntil = 0, 0, 0, 0
		parryBlocked = false
		awaitingSwingCue = false
	end)
	Net.event("Fx_Cue").OnClientEvent:Connect(function(kind: string, _: Vector3, extra: any)
		local character = player.Character
		if not character or typeof(extra) ~= "table" then
			return
		end
		if kind == "parry" and extra.parrier == character then
			parryBlocked = true
		elseif extra.model == character then
			if kind == "parryStart" then
				local window = if typeof(extra.window) == "number" then extra.window else Config.Combat.ParryWindow
				parryUntil = os.clock() + window
				parryBlocked = false
			elseif kind == "parryMiss" or kind == "parryCancel" then
				parryUntil = 0
			elseif kind == "swing" then
				awaitingSwingCue = false
				parryUntil = 0
			end
		end
	end)

	-- Device buttons stay mounted. Rebind just the desktop inputs, preserving the
	-- original Begin/End handlers (including slide release and carrier Bash).
	ContextActionService:BindAction("BR_Swing", onSwing, true, Enum.KeyCode.ButtonR2)
	ContextActionService:BindAction("BR_Parry", onParry, true, Enum.KeyCode.ButtonL2)
	ContextActionService:BindAction("BR_Dash", onDash, true, Enum.KeyCode.ButtonX)
	ContextActionService:BindAction("BR_Skid", onSkid, true, Enum.KeyCode.ButtonB)
	local function bindDesktop()
		local key = Controls.input
		ContextActionService:BindAction("BR_SwingKeys", onSwing, false, key("Swing"))
		ContextActionService:BindAction("BR_ParryKeys", onParry, false, key("Parry"), key("ParryAlt"))
		ContextActionService:BindAction("BR_DashKeys", onDash, false, key("Dash"))
		ContextActionService:BindAction("BR_SkidKeys", onSkid, false, key("Skid"), key("SkidAlt"))
	end
	bindDesktop()
	State.changed.Event:Connect(function(kind)
		if kind == "binds" then
			bindDesktop()
		end
	end)

	ContextActionService:SetTitle("BR_Swing", "SWING")
	ContextActionService:SetTitle("BR_Parry", "PARRY")
	-- The ability's name, with its charges left if it has them (touch has no HUD tiles).
	local titles = 0
	local function titleAbility()
		titles += 1
		local this = titles
		local title = string.upper(ProgressUi.abilityName())
		local charges, recharge, duration = ProgressUi.charges(Workspace:GetServerTimeNow())
		if charges then
			title ..= " " .. charges
			if recharge then
				task.delay((1 - recharge) * duration + 0.05, function()
					if titles == this then
						titleAbility()
					end
				end)
			end
		end
		ContextActionService:SetTitle("BR_Dash", title)
	end
	titleAbility()
	ProgressUi.changed.Event:Connect(titleAbility)
	State.changed.Event:Connect(function(kind: string)
		if kind == "cooldown" then
			titleAbility()
		end
	end)
	ContextActionService:SetTitle("BR_Skid", "SKID")
	-- These are our four CAS buttons. Leave Roblox's jump and movement controls alone.
	if UserInputService.TouchEnabled then
		for _, action in { "BR_Swing", "BR_Parry", "BR_Dash", "BR_Skid" } do
			task.spawn(function()
				local button = ContextActionService:GetButton(action)
				if button then
					local function update(kind: string)
						if kind == "visibility" then
							button.Visible = not State.overlayOpen
						end
					end
					State.changed.Event:Connect(update)
					update("visibility")
				end
			end)
		end
	end
	-- Carriers can't dash; the same key is Bomb Bash (the server decides which).
	local carrying = false
	State.changed.Event:Connect(function(kind: string)
		if kind ~= "bomb" and kind ~= "practice" then
			return
		end
		local now = State.amCarrier()
		if now ~= carrying then
			carrying = now
			ContextActionService:SetTitle("BR_Swing", if now then "BASH" else "SWING")
		end
	end)
	-- Touch button layout (ignored on non-touch devices).
	ContextActionService:SetPosition("BR_Swing", UDim2.new(1, -95, 1, -170))
	ContextActionService:SetPosition("BR_Parry", UDim2.new(1, -170, 1, -100))
	ContextActionService:SetPosition("BR_Dash", UDim2.new(1, -175, 1, -190))
	ContextActionService:SetPosition("BR_Skid", UDim2.new(1, -250, 1, -165)) -- left of PARRY, below-left of DASH
end

return Input
