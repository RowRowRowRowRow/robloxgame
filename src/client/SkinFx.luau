--!strict
-- Legendary and Exclusive hammer effects, client only. Each dressed hammer head gets a rig: a textured swing trail,
-- drifting particles, a light and, for Exclusives, a turning mark under the holder's feet. A rig dies with its head.
-- Contacts (slams and K.O.s) are in HammerKo, the moving parts in HammerMotion. Tunables: Config.HammerSkins.Fx.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Rigs = require(Shared.HammerRigs)
local Performance = require(script.Parent.Performance)
local ShieldFx = require(script.Parent.ShieldFx)
local FxKit = require(script.Parent.FxKit)
local HammerKo = require(script.Parent.HammerKo)

local SkinFx = {}
local F = Config.HammerSkins.Fx
local up = Vector3.yAxis
local WHITE = Color3.new(1, 1, 1)
local key = NumberSequenceKeypoint.new

-- step(now, show, still): show = on screen, in range and not hidden; still = reduced motion.
type Rig = { head: BasePart, parts: { Instance }, step: (number, boolean, boolean) -> (), stroke: (boolean) -> (), clear: () -> (), shown: boolean? }
type Live = { started: number, finish: number, step: (number) -> (), parts: { Instance } }

local rigs: { [BasePart]: Rig } = {}
local live: { Live } = {}

function SkinFx.has(id: string): boolean
	return HammerKo.has(id)
end

-- The character holding this hammer head (nil for display stands without a Humanoid).
local function holder(head: BasePart): Model?
	local node: Instance? = head.Parent
	while node and node ~= Workspace do
		if node:IsA("Model") and node:FindFirstChildOfClass("Humanoid") then
			return node
		end
		node = node.Parent
	end
	return nil
end

-- A point of the hammer's own frame (shared/HammerRigs) in the head part's space.
local function onHead(head: BasePart, id: string, p: Vector3): Vector3
	local spec = Rigs[id].parts[head:GetAttribute("BR_RigPart") :: any]
	if not spec then -- the standard hammer, when this skin's model didn't load
		return Vector3.new(0, p.Y - 3.6, p.Z) * 0.6
	end
	local d = p - spec.at
	return Vector3.new(-d.X, d.Y, -d.Z) -- the mesh is turned half round
end

local function build(head: BasePart, id: string, view: boolean): Rig
	local c = (F :: any)[id]
	local k = if view then F.ViewScale else F.WorldScale
	local parts: { Instance } = {}
	local function point(p: Vector3): Attachment
		local a = Instance.new("Attachment")
		a.Name, a.Position, a.Parent = "BR_SkinFx", p, head
		table.insert(parts, a)
		return a
	end

	-- Swing ribbons: the uploaded strip across the head's path (Split Orbit has one per moon).
	local main = head:FindFirstChild("SwingTrail") :: Trail?
	local ribbons: { Trail } = {}
	for i, band in c.Bands do
		local trail: Trail
		if i == 1 and main then
			trail = main;
			(trail.Attachment0 :: Attachment).Position = onHead(head, id, band[1]);
			(trail.Attachment1 :: Attachment).Position = onHead(head, id, band[2])
		else
			trail = Instance.new("Trail")
			trail.Name, trail.Enabled = "BR_SkinFx", false
			trail.Attachment0, trail.Attachment1 = point(onHead(head, id, band[1])), point(onHead(head, id, band[2]))
			trail.Parent = trail.Attachment0
		end
		trail.Texture, trail.TextureMode = c.Trail, Enum.TextureMode.Stretch
		trail.Color = ColorSequence.new(band[3] or WHITE)
		trail.LightEmission, trail.LightInfluence, trail.Brightness = 0.45, 0, 1.4
		trail.Transparency = NumberSequence.new({ key(0, 0), key(0.7, 0.1), key(1, 0.8) })
		trail.WidthScale = NumberSequence.new(1, 0.85)
		trail.FaceCamera = view
		ribbons[i] = trail
	end

	local mid = point(onHead(head, id, Vector3.new(0, 3.6, 0)))
	local function drift(spec: any): ParticleEmitter
		local e = Instance.new("ParticleEmitter")
		e.Enabled, e.Texture, e.Color = false, F.Textures[spec.Tex], ColorSequence.new(spec.Color)
		e.Size = NumberSequence.new({ key(0, 0), key(0.2, spec.Size * k), key(1, 0) })
		e.Rate, e.Lifetime = spec.Rate * (if view then F.ViewRate else 1), NumberRange.new(spec.Life * 0.7, spec.Life)
		e.Speed, e.Acceleration = NumberRange.new(spec.Speed * 0.5 * k, spec.Speed * k), up * spec.Rise * k
		e.SpreadAngle, e.Rotation, e.RotSpeed = Vector2.new(180, 180), NumberRange.new(0, 360), NumberRange.new(-120, 120)
		e.LightEmission, e.LightInfluence, e.Brightness = spec.Emission or 0.8, 0, 1.6
		e.Transparency = NumberSequence.new({ key(0, 0), key(0.6, 0.15), key(1, 1) })
		e.Parent = mid
		return e
	end
	local idle, shed = drift(c.Idle), drift(c.Shed)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = c.Light, 8 * k / F.WorldScale, 0, false
	light.Parent = mid

	-- The mark under an Exclusive's holder.
	local feet = if c.Exclusive and not view and not Performance.low() then holder(head) else nil
	local plate: Part? = nil
	local gui: SurfaceGui? = nil
	if feet then
		local p = Instance.new("Part")
		p.Name = "BR_ExclusiveFloor"
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Transparency, p.Size = 1, Vector3.new(F.FeetMark, 0.05, F.FeetMark)
		p.Parent = FxKit.folder()
		local g = Instance.new("SurfaceGui")
		g.Face, g.LightInfluence, g.Brightness, g.Enabled = Enum.NormalId.Top, 0, 1.2, false
		g.SizingMode, g.CanvasSize = Enum.SurfaceGuiSizingMode.FixedSize, Vector2.new(512, 512)
		g.Parent = p
		local image = Instance.new("ImageLabel")
		FxKit.cell(image, c.Atlas, 0)
		image.ImageTransparency = 0.5
		image.Parent = g
		plate, gui = p, g
		table.insert(parts, p)
	end
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	local floorY: number? = nil
	local nextCast = 0
	local swinging = false

	local function clear()
		for _, trail in ribbons do
			trail.Enabled = false
			trail:Clear()
		end
		shed:Clear()
	end
	return {
		head = head, parts = parts, clear = clear,
		stroke = function(on)
			swinging = on
			shed.Enabled = on
			for i, trail in ribbons do
				if i == 1 then
					trail.Lifetime *= if on then F.TrailStretch else 1
				else
					trail.Lifetime, trail.Enabled = ribbons[1].Lifetime, on
				end
			end
		end,
		step = function(now, show, still)
			idle.Enabled = show and not still
			local pulse = if still then 0.5 else 0.5 + 0.5 * math.sin(now * 2.6)
			light.Brightness = if show then (if swinging then 3 else 0.9 + 0.7 * pulse) * k / F.WorldScale else 0
			if plate and gui and feet then
				local root = feet:FindFirstChild("HumanoidRootPart")
				if show and root and root:IsA("BasePart") then
					if now >= nextCast then
						nextCast = now + 0.2
						ray.FilterDescendantsInstances = { feet, FxKit.folder() }
						local hit = Workspace:Raycast(root.Position, -up * 8, ray)
						floorY = if hit then hit.Position.Y else nil
					end
					gui.Enabled = floorY ~= nil
					if floorY then
						plate.CFrame = CFrame.new(root.Position.X, floorY + 0.06, root.Position.Z) * CFrame.Angles(0, if still then 0 else now * 0.5, 0)
					end
				else
					gui.Enabled = false
				end
			end
		end,
	}
end

local function drop(head: BasePart)
	local rig = rigs[head]
	if rig then
		rigs[head] = nil
		for _, part in rig.parts do
			part:Destroy()
		end
	end
end

-- Build (or rebuild) the rig on a hammer head. Called by HammerFx.dress on build and on skin change.
function SkinFx.dress(head: BasePart, id: string, firstPerson: boolean)
	drop(head)
	if SkinFx.has(id) then
		rigs[head] = build(head, id, firstPerson)
	end
end

-- Called with every change of the swing trail (HammerFx.stroke has just set its lifetime).
function SkinFx.stroke(head: Instance?, on: boolean, clear: boolean?): boolean
	local rig = if head and head:IsA("BasePart") then rigs[head] else nil
	if rig then
		rig.stroke(on and rig.shown ~= false)
		if clear then
			rig.clear()
		end
	end
	return rig ~= nil
end

-- True when this skin has its own contact effect (HammerFx then skips its generic sparks).
-- `head`: the hammer's head. `mine`: the local player landed it.
function SkinFx.contact(pos: Vector3, id: string, ko: boolean, head: BasePart?, victim: Model?, mine: boolean?): boolean
	local camera = Workspace.CurrentCamera
	if not SkinFx.has(id) or not camera then
		return false
	end
	-- Too busy: skip it rather than fall back to a different look. Your own K.O. always plays.
	if #live < (if Performance.low() then F.LowMaxActive else F.MaxActive) or (ko and mine) then
		local duration, step, parts = HammerKo.contact(pos, id, ko, victim, camera, mine == true, head)
		local now = os.clock()
		table.insert(live, { started = now, finish = now + duration, step = step, parts = parts })
	end
	return true
end

local function visible(head: BasePart): boolean
	return head:IsDescendantOf(Workspace) and head.LocalTransparencyModifier < 0.99 and head.Transparency < 0.99
end

RunService.RenderStepped:Connect(function()
	local now = os.clock()
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else nil
	local still = ShieldFx.reducedMotion()
	for head, rig in rigs do
		if not head.Parent then
			drop(head) -- destroyed
			continue
		end
		-- Nothing shows for a hammer that is detached (the viewmodel unparents itself), hidden for first
		-- person (the viewmodel draws its own), invisible (carried bomb, thrown hammer) or far away.
		local show = eye ~= nil and visible(head) and (head.Position - eye).Magnitude <= F.IdleDistance
		if show then
			rig.shown = true
			rig.step(now, true, still)
		elseif rig.shown ~= false then
			-- Hide once, clearing what is already in the air, then leave it alone until it shows again.
			rig.shown = false
			rig.stroke(false)
			rig.clear()
			rig.step(now, false, still)
			for _, part in rig.parts do
				for _, d in part:GetDescendants() do
					if d:IsA("ParticleEmitter") then
						d:Clear()
					end
				end
			end
		end
	end
	for i = #live, 1, -1 do
		local fx = live[i]
		local ok = true
		if now < fx.finish then
			local err
			ok, err = pcall(fx.step, now - fx.started)
			if not ok then
				warn("[BombRush] hammer effect stopped: " .. tostring(err)) -- never leave its pieces behind
			end
		end
		if now >= fx.finish or not ok then
			for _, part in fx.parts do
				part:Destroy()
			end
			table.remove(live, i)
		end
	end
end)

return SkinFx
