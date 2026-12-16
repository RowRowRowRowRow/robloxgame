--!strict
-- Two split clamps frame the carrier. The powered jaws fly off, leaving the bare catches.
-- CarryView and the HUD use the same clock, including when the camera changes mid-hit.

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local State = require(script.Parent.State)
local CameraController = require(script.Parent.CameraController)
local Rules = require(Shared.Rules.ShieldRules)

local S, P = Config.ShieldFx, Config.Palette
local player = Players.LocalPlayer
local ShieldFx = {}

type Jaw = {
	side: number, half: number,
	plate: Part, rail: Part, bolt: Part, cable: Part,
	catch: Part, stripe: Part,
}
type Rig = { folder: Folder, jaws: { Jaw }, anchor: Part, split: BillboardGui, bars: { Frame } }
type Carrier = { state: Rules.State, rig: Rig, launch: CFrame? }
local carriers: { [Model]: Carrier } = {}
local spare: { Rig } = {}
-- A break that beat its carrier's tag here (a hit in the same frame as the pickup).
local early: { [Model]: { left: number, attacker: boolean, untilTime: number } } = setmetatable({}, { __mode = "k" }) :: any

function ShieldFx.get(model: Model?): Rules.State?
	local c = model and carriers[model]
	return if c then c.state else nil
end

function ShieldFx.reducedMotion(): boolean
	return GuiService.ReducedMotionEnabled or not State.settings.shake
end

-- Four hooked corners. Draw the gold inside a solid border so it survives arena bloom.
local function buildSplit(rig: Rig)
	local split = rig.split
	split.Name = "Split"
	split.Enabled, split.AlwaysOnTop, split.LightInfluence = false, false, 0
	split.Parent = rig.anchor
	local function bar(x: number, y: number, w: number, h: number, gold: boolean)
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.BackgroundColor3 = if gold then P.CoreGold else P.Gunmetal
		f.ZIndex = if gold then 2 else 1
		f.AnchorPoint = Vector2.new(x, y)
		local dx = if gold then 0.02 else 0
		local dy = dx * S.BracketSize.X / S.BracketSize.Y
		f.Position = UDim2.fromScale(x + (1 - 2 * x) * dx, y + (1 - 2 * y) * dy)
		f.Size = UDim2.fromScale(w - 2 * dx, h - 2 * dy)
		f.Parent = split
		table.insert(rig.bars, f)
	end
	for x = 0, 1 do
		for y = 0, 1 do
			for _, gold in { false, true } do
				bar(x, y, 0.09, 0.44, gold)
				bar(x, y, 0.19, 0.23, gold)
			end
		end
	end
end

local function newRig(): Rig
	local folder = Instance.new("Folder")
	folder.Name = "BR_CoreClamps"
	local function part(name: string, size: Vector3, color: Color3): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.Color = name, size, color
		p.Material = Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		p.Parent = folder
		return p
	end
	local anchor = part("Socket", Vector3.one, P.Gunmetal)
	anchor.Transparency = 1
	local rig: Rig = { folder = folder, jaws = {}, anchor = anchor, split = Instance.new("BillboardGui"), bars = {} }
	buildSplit(rig)
	local size = S.JawSize
	for _, side in { -1, 1 } do
		for _, half in { -1, 1 } do
			table.insert(rig.jaws, {
				side = side, half = half,
				plate = part("Jaw", size, P.Gunmetal),
				rail = part("Rail", size * Vector3.new(0.38, 0.88, 1.08), P.CoreGold),
				bolt = part("Pin", Vector3.one * 0.32, P.CoreGold),
				cable = part("Lead", Vector3.one, P.CoreGold),
				catch = part("Catch", S.CatchSize, P.Gunmetal),
				stripe = part("Cut", S.CatchSize * Vector3.new(0.52, 0.8, 1.12), P.CoreGold),
			})
		end
	end
	return rig
end

local function attach(model: Instance)
	if not model:IsA("Model") or carriers[model] then
		return
	end
	local hits = Rules.read(Config.Bomb.ShieldHits, model:HasTag("BombCarrier"), model:GetAttribute("BR_Shield"))
	if hits then
		local state = Rules.new(hits)
		local cue = early[model]
		early[model] = nil
		if cue and cue.left == hits and os.clock() < cue.untilTime then
			state = Rules.new(hits + 1) -- show the hit it has already taken
			Rules.cue(state, cue.left, cue.attacker, cue.untilTime)
		end
		carriers[model] = { state = state, rig = table.remove(spare) or newRig() }
	end
end

local function detach(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local c = carriers[model]
	if c then
		carriers[model] = nil
		c.rig.folder.Parent = nil
		table.insert(spare, c.rig)
		local rim = model:FindFirstChild("SideHighlight") :: Highlight?
		if rim then
			rim.OutlineTransparency = 0 -- same server value on a drop, so it won't be resent
		end
	end
end

-- Face the viewer in azimuth so neither pair crosses the bomb, arms or bash tell.
local function facing(at: Vector3, cam: Camera): CFrame
	local delta = (at - cam.CFrame.Position) * Vector3.new(1, 0, 1)
	return if delta.Magnitude > 1e-3 then CFrame.lookAt(at, at + delta) else CFrame.new(at)
end

local function flight(y: number, speed: number, t: number): number
	local g = S.Gravity
	local landing = math.sqrt(speed * speed + 2 * g * (y - S.Floor))
	local contact = (speed + landing) / g
	if t > contact then
		t, y, speed = t - contact, S.Floor, landing * S.Bounce
	end
	return math.max(S.Floor, y + speed * t - g * t * t / 2)
end

local function drawJaw(j: Jaw, base: CFrame, cam: Camera, age: number, broken: boolean, hover: number, low: boolean, still: boolean)
	local side, half = j.side, j.half
	local t = math.max(age - S.PinchTime, 0)
	local k = math.clamp(t / (S.BreakTime - S.PinchTime), 0, 1)
	local hit = math.max(0, 1 - age / S.HitTime)
	local y = half * S.JawSize.Y * 0.57
	local x = S.Radius + hover
	local roll, tumble = side * half * S.Tilt, 0
	local fade = 0
	if broken then
		fade = math.clamp((k - S.FadeStart) / (1 - S.FadeStart), 0, 1)
		if not still then
			x -= S.HitRecoil * math.min(1, age / S.PinchTime)
			x += S.ThrowSpeed * t * (1 - S.Drag * k)
			y = flight(y, if half > 0 then S.Lift else S.LowerLift, t)
			roll += side * half * S.Spin * t * (if low then 0.4 else 1)
			-- Bank without turning edge-on to the viewer.
			tumble = if low then 0 else half * 0.65 * math.sin(S.Spin * t)
		end
	elseif not still then
		x -= hit * S.HitRecoil
	end
	local pose = base * CFrame.new(side * x, y, 0) * CFrame.Angles(tumble, 0, roll)
	local distance = (cam.CFrame.Position - pose.Position).Magnitude
	fade = math.max(fade, math.clamp(2 - distance / S.NearFade, 0, 1))
	j.plate.CFrame = pose
	j.rail.CFrame = pose * CFrame.new(-side * S.JawSize.X * 0.23, 0, 0)
	j.rail.Color = if broken then P.CoreGold else P.CoreGold:Lerp(P.WarmWhite, hit)
	j.plate.Transparency, j.rail.Transparency = fade, fade
	j.bolt.Transparency = if low then 1 else fade
	if not low then
		j.bolt.CFrame = pose * CFrame.new(side * 0.28, -half * 0.86, S.JawSize.Z / 2) * CFrame.Angles(0, 0, math.pi / 4)
	end
	-- Each lead stretches from the old socket, then tears back towards the flying plate.
	local lead = j.cable
	if broken and not low and not still and t > 0 and t < S.CableTime then
		local f = t / S.CableTime
		local socket = base:PointToWorldSpace(Vector3.new(side * S.Radius, half * 0.4, 0))
		local start = socket:Lerp(pose.Position, f * f)
		local length = (pose.Position - start).Magnitude
		lead.Size = Vector3.new(S.CableWidth, S.CableWidth, length)
		lead.CFrame = CFrame.lookAt(start, pose.Position) * CFrame.new(0, 0, -length / 2)
		lead.Transparency = math.max(fade, f * f)
	else
		lead.Transparency = 1
	end
end

local function drawSplit(rig: Rig, at: Vector3, cam: Camera, age: number, still: boolean)
	local split = rig.split
	local size = S.BracketSize
	-- Keep a minimum projected width. Grow upwards from the feet, clear of the floor.
	local depth = -cam.CFrame:PointToObjectSpace(at).Z
	local height = 2 * depth * math.tan(math.rad(cam.FieldOfView) / 2)
	local scale = math.max(1, height * S.BracketMin / size.X)
	local closed = if still then 0 else math.max(0, 1 - age / S.BracketSnap) ^ 2
	local fade = math.clamp((age - S.BracketFade) / (S.BreakTime - S.BracketFade), 0, 1)
	rig.anchor.CFrame = CFrame.new(at)
	split.Size = UDim2.fromScale(size.X * scale * (1 - 0.34 * closed), size.Y * scale)
	split.StudsOffset = Vector3.new(0, size.Y * scale / 2 - 2.45, 0)
	for _, bar in rig.bars do
		bar.BackgroundTransparency = fade
	end
end

local function draw(c: Carrier, base: CFrame, cam: Camera, now: number, low: boolean, still: boolean)
	local s = c.state
	local broken = s.hits == 0
	local age = if s.hitAt then now - s.hitAt else math.huge
	local hover = if still or broken then 0 else S.Hover * math.sin(now * S.HoverRate)
	local slow = if broken then Rules.slowLeft(s.hitAt, now, Config.Bomb.ShieldBreakSlow) else 0
	local bursting = broken and age < S.BreakTime
	c.rig.split.Enabled = bursting
	if bursting then
		drawSplit(c.rig, base.Position, cam, age, still)
	end
	for _, j in c.rig.jaws do
		-- The two halves of each empty socket form a down chevron at the hip.
		if broken then
			local drop = if still then 0 else slow * S.CatchDrop
			local catch = base * CFrame.new(j.side * S.CatchRadius + j.half * S.CatchSize.Y * 0.32, -0.85 - drop, 0)
				* CFrame.Angles(0, 0, -j.half * math.pi / 4)
			j.catch.CFrame, j.stripe.CFrame = catch, catch
		end
		j.catch.Transparency = if broken then 0 else 1
		j.stripe.Transparency = j.catch.Transparency
		if not broken or bursting then
			drawJaw(j, if still then base else c.launch or base, cam, age, broken, hover, low, still)
		else
			j.plate.Transparency, j.rail.Transparency, j.bolt.Transparency, j.cable.Transparency = 1, 1, 1, 1
		end
	end
	if not c.rig.folder.Parent then
		c.rig.folder.Parent = Workspace
	end
end

function ShieldFx.start(playSound: (string, number?) -> ())
	if Config.Bomb.ShieldHits <= 0 then
		return
	end
	CollectionService:GetInstanceAddedSignal("BombCarrier"):Connect(attach)
	CollectionService:GetInstanceRemovedSignal("BombCarrier"):Connect(detach)
	for _, m in CollectionService:GetTagged("BombCarrier") do
		attach(m)
	end
	Net.event("Fx_Cue").OnClientEvent:Connect(function(kind: string, _: Vector3, extra: any)
		if kind ~= "shieldHit" or type(extra) ~= "table" or type(extra.left) ~= "number" then
			return
		end
		local c = carriers[extra.model]
		local attacker = player.Character ~= nil and extra.attacker == player.Character
		local expires = os.clock() + S.BreakTime
		if c then
			Rules.cue(c.state, extra.left, attacker, expires)
		elseif typeof(extra.model) == "Instance" and extra.model:IsA("Model") then
			early[extra.model] = { left = extra.left, attacker = attacker, untilTime = expires }
		end
	end)

	RunService:BindToRenderStep("BR_Shield", Enum.RenderPriority.Camera.Value + 2, function()
		if not next(carriers) then
			return
		end
		local now, cam = os.clock(), Workspace.CurrentCamera
		local still = ShieldFx.reducedMotion()
		local low = still or player:GetAttribute("LowSpec") == true
		for model, c in carriers do
			local hits = Rules.read(Config.Bomb.ShieldHits, model:HasTag("BombCarrier"), model:GetAttribute("BR_Shield"))
			local hum = model:FindFirstChildOfClass("Humanoid")
			if not hits or (hum and hum.Health <= 0) then
				detach(model)
				continue
			end
			local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root or not model:IsDescendantOf(Workspace) or not cam then
				-- Stream back in settled, without playing a hit from before the gap.
				if c.state.hits ~= hits or c.state.hitAt or c.state.cueLeft then
					c.state, c.launch = Rules.new(hits), nil
				end
				c.rig.folder.Parent = nil
				continue
			end
			local impact, attacker = Rules.step(c.state, hits, now, S.DropWait)
			local mine = model == player.Character
			local broken = c.state.hits == 0
			local base = facing(root.Position, cam)
			if not broken then
				c.launch = nil
			elseif impact then
				c.launch = base
				if mine and not still then
					CameraController.kick(S.Kick, S.KickTime)
				end
			end
			local fresh = c.state.hitAt ~= nil and now - c.state.hitAt < S.BreakTime -- a very late cue stays silent
			if broken and fresh and ((mine and impact) or attacker) then
				playSound("ShieldBreak")
			end
			local rim = model:FindFirstChild("SideHighlight") :: Highlight?
			if rim then
				rim.OutlineTransparency = if broken then S.RimOff else 0
			end
			if (mine and CameraController.isFirstPersonActive()) or (cam.CFrame.Position - root.Position).Magnitude < S.NearFade then
				c.rig.folder.Parent = nil
			else
				draw(c, base, cam, now, low, still)
			end
		end
	end)
end

return ShieldFx
