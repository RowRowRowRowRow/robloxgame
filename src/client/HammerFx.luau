--!strict
-- Client-only finishes, downstroke ribbons and server-confirmed contact effects.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Workspace = game:GetService("Workspace")
local Config = require(Shared.Config)
local HammerModel = require(Shared.HammerModel)
local Performance = require(script.Parent.Performance)
local SkinFx = require(script.Parent.SkinFx)

local HammerFx = {}
local C = Config.HammerSkins
type Style = typeof(C.Styles.classic)
local styles: { [string]: Style } = C.Styles

function HammerFx.skin(hammer: Instance?): string
	local id = if hammer then hammer:GetAttribute("BR_HammerSkin") else nil
	return if typeof(id) == "string" and styles[id] then id else Config.Progress.DefaultSkin
end

-- Reserve a slot for the local viewmodel. Trails retain history after being disabled.
local viewTrail: Trail? = nil
local tails: { [Trail]: number } = setmetatable({}, { __mode = "k" }) :: any

local paired: { [Trail]: boolean } = setmetatable({}, { __mode = "k" }) :: any

function HammerFx.hasRecovery(id: string): boolean
	return SkinFx.has(id)
end

function HammerFx.reflect(head: Instance?, delay: number)
	SkinFx.reflect(head, delay)
end

function HammerFx.clear(trail: Trail?)
	if trail then
		SkinFx.stroke(trail.Parent, false, true)
	end
	if trail and (trail.Enabled or tails[trail] or trail == viewTrail) then
		tails[trail] = nil
		if trail == viewTrail then
			viewTrail = nil
		end
		trail.Enabled = false
		trail:Clear()
	end
end

function HammerFx.stroke(trail: Trail, enabled: boolean, firstPerson: boolean, progress: number?)
	if firstPerson then
		viewTrail = trail
	end
	-- Skin extras ride along only with a trail that was let in (the cap below).
	if not enabled then
		SkinFx.stroke(trail.Parent, false)
		if trail.Enabled then
			trail.Enabled = false
		end
		return
	end
	local low = Performance.low()
	local now = os.clock()
	if not firstPerson and not trail.Enabled then
		local slots = (if low then C.LowTrailCap else C.TrailCap) - (if viewTrail and paired[viewTrail] then 2 else 1)
		for other, untilTime in tails do
			if untilTime <= now then
				tails[other] = nil
			elseif other ~= trail and other ~= viewTrail and other.Parent then
				slots -= if paired[other] then 2 else 1
			end
		end
		if slots < (if paired[trail] then 2 else 1) then
			SkinFx.stroke(trail.Parent, false)
			return
		end
	end
	local life = (if firstPerson then C.ViewTrailLife else C.TrailLife) * (if low then C.LowTrailScale else 1)
	trail.Lifetime = life
	trail.Enabled = true
	local skinned = SkinFx.stroke(trail.Parent, true, false, progress)
	tails[trail] = now + life * (if skinned and not paired[trail] and not low then C.Fx.ExtraTrailLife else 1)
end

local function ribbon(head: BasePart, id: string, firstPerson: boolean): Trail
	local trail = head:FindFirstChild("SwingTrail") :: Trail?
	if not trail then
		local face = Instance.new("Attachment")
		face.Name = "TrailTop"
		face.Parent = head
		local blade = Instance.new("Attachment")
		blade.Name = "TrailBottom"
		blade.Parent = head
		trail = Instance.new("Trail")
		trail.Name = "SwingTrail"
		trail.Attachment0, trail.Attachment1 = face, blade
		trail.Transparency = NumberSequence.new(C.TrailAlpha, 1)
		trail.LightEmission = C.TrailEmission
		trail.FaceCamera = true
		trail.Enabled = false
		trail.Parent = head
	end
	HammerFx.clear(trail)
	local top, bottom = trail.Attachment0 :: Attachment, trail.Attachment1 :: Attachment
	top.Position = Vector3.new(0, 0, -head.Size.Z * 0.6)
	bottom.Position = Vector3.new(0, 0, head.Size.Z)
	if paired[trail] then
		trail.Texture = ""
	end
	local style = styles[id]
	local fx = (C.Fx :: any)[id]
	paired[trail] = id == "binary" or (fx ~= nil and (fx.Stroke ~= nil or fx.Paired == true))
	local width = if fx and fx.TrailWidth then fx.TrailWidth else style.Width
	-- Restore the defaults too, since changing skins reuses the same Trail.
	trail.Color = ColorSequence.new(style.Seam, style.Tail)
	trail.LightEmission = C.TrailEmission
	trail.Transparency = NumberSequence.new(C.TrailAlpha, 1)
	if fx and fx.Accent then
		local arc = C.Fx.Arc
		width = if fx.Exclusive then arc.ExclusiveWidth else arc.Width
		if firstPerson then
			width *= C.Fx.ViewScale / C.Fx.WorldScale
		end
		trail.Color = ColorSequence.new(fx.Accent, fx.Accent:Lerp(Config.Palette.Gunmetal, arc.Shade))
		trail.LightEmission = 0
		trail.Transparency = NumberSequence.new(arc.Alpha, 1)
	end
	if fx and fx.TrailWave then
		-- A streamer that ripples along its length.
		local key = NumberSequenceKeypoint.new
		trail.WidthScale = NumberSequence.new({
			key(0, width), key(0.25, width * 0.62), key(0.5, width), key(0.75, width * 0.55), key(1, 0),
		})
	elseif id == "thunder" then
		-- Broken, bright pulses along the lightning ribbon.
		local key = NumberSequenceKeypoint.new
		trail.WidthScale = NumberSequence.new({
			key(0, style.Width), key(0.22, C.PulseWidth), key(0.25, style.Width),
			key(0.55, C.PulseWidth), key(0.58, style.Width), key(1, 0),
		})
	else
		trail.WidthScale = NumberSequence.new(width, 0)
	end
	return trail
end

-- Only the code-built HammerModel uses these untagged team lights. Imported
-- Neon can be a fixed colour, including the gold core on Core Breaker.
local fallbackGlow: { [string]: boolean } = { PanelL = true, PanelR = true, HeadRing = true, CollarGlow = true }

-- Called on build or skin change, before mounting the first-person gauntlets.
function HammerFx.dress(hammer: Instance, id: string, teamParts: { BasePart }?, firstPerson: boolean?): Trail?
	local trail: Trail? = nil
	for _, part in hammer:GetDescendants() do
		if part:IsA("BasePart") then
			local painted = HammerModel.paint(part, styles[id])
			if teamParts and not painted then
				local fallback = fallbackGlow[part.Name] and part:IsA("Part") and part.Material == Enum.Material.Neon
				if part:GetAttribute("BR_Team") or fallback then
					table.insert(teamParts, part)
				end
			end
			if part.Name == "Head" then
				trail = ribbon(part, id, firstPerson == true)
				SkinFx.dress(part, id, firstPerson == true)
			end
		end
	end
	return trail
end

-- A single short bolt at the victim, in the camera plane so it reads edge-on too.
local function bolt(pos: Vector3, right: Vector3, style: Style)
	local points: { Attachment } = {}
	for i, offset in C.BoltPath do
		local point = Instance.new("Attachment")
		point.Parent = Workspace.Terrain
		point.WorldPosition = pos + right * offset.X + Vector3.yAxis * offset.Y
		points[i] = point
		if i > 1 then
			local beam = Instance.new("Beam")
			beam.Attachment0, beam.Attachment1 = points[i - 1], point
			beam.Width0, beam.Width1 = C.BoltWidth, C.BoltWidth
			beam.Color = ColorSequence.new(style.Tail, style.Seam)
			beam.FaceCamera, beam.LightEmission = true, 1
			beam.Parent = point
		end
	end
	task.delay(C.BoltLife, function()
		for _, point in points do
			point:Destroy()
		end
	end)
end

local active = 0
local boltReady = 0
function HammerFx.contact(pos: Vector3, attacker: Model?, ko: boolean, victim: Model?)
	local camera = Workspace.CurrentCamera
	local low = Performance.low()
	if not camera or (camera.CFrame.Position - pos).Magnitude > C.MaxDistance
		or active >= (if low then C.LowMaxBursts else C.MaxBursts) then
		return
	end
	local hammer = attacker and attacker:FindFirstChild("Hammer")
	local id = HammerFx.skin(hammer)
	local head = if id == "binary" and hammer then hammer:FindFirstChild("Head", true) else nil
	local mine = attacker ~= nil and Players.LocalPlayer ~= nil and attacker == Players.LocalPlayer.Character
	if SkinFx.contact(pos, id, ko, if head and head:IsA("BasePart") then head else nil, victim, mine) then
		return -- Legendary and Exclusive skins bring their own burst
	end
	local style = styles[id]
	local point = Instance.new("Attachment")
	point.Name = "HammerContact"
	point.Parent = Workspace.Terrain
	point.WorldPosition = pos
	local sparks = Instance.new("ParticleEmitter")
	sparks.Enabled, sparks.Rate = false, 0
	sparks.Color = ColorSequence.new(style.Tail, style.Seam)
	sparks.LightEmission = 1
	sparks.Orientation = Enum.ParticleOrientation.VelocityParallel
	sparks.Size = NumberSequence.new(style.Size, 0)
	sparks.Squash = NumberSequence.new(style.Squash)
	sparks.Lifetime = C.Lifetime
	sparks.Speed = style.Speed
	sparks.Acceleration = Vector3.yAxis * style.Lift
	local spread = if ko then C.KOSpread else C.ImpactSpread
	sparks.SpreadAngle = Vector2.new(spread, spread)
	sparks.Parent = point
	if not Performance.emitHammer(sparks, if ko then C.KOCount else C.ImpactCount) then
		point:Destroy()
		return
	end
	active += 1
	task.delay(C.Lifetime.Max, function()
		point:Destroy()
		active -= 1
	end)
	if ko and id == "thunder" and not low and os.clock() >= boltReady then
		boltReady = os.clock() + C.BoltLife
		bolt(pos, camera.CFrame.RightVector, style)
	end
end

return HammerFx
