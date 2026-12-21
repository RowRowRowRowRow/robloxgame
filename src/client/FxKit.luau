--!strict
-- Building blocks for the hammer effects (client/HammerKo, client/SkinFx): easing, atlas cards and floor plates,
-- thrown pieces, solid parts, one-shot particles and pieces of the hammer models. An effect lists everything it makes
-- in `parts`, which its owner destroys when it ends.
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Rigs = require(Shared.HammerRigs)
local Performance = require(script.Parent.Performance)
local ArtTemplates = require(script.Parent.ArtTemplates)
local HammerMotion = require(script.Parent.HammerMotion)

local FxKit = {}
local F = Config.HammerSkins.Fx
local v3, up = Vector3.new, Vector3.yAxis
local WHITE = Color3.new(1, 1, 1)
local key = NumberSequenceKeypoint.new

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end
local function smooth(x: number): number
	local t = clamp01(x)
	return t * t * (3 - 2 * t)
end
local function outCubic(x: number): number
	return 1 - (1 - clamp01(x)) ^ 3
end
local function outBack(x: number): number
	local t = clamp01(x)
	return 1 + 2.9 * (t - 1) ^ 3 + 1.9 * (t - 1) ^ 2
end
-- 0 before a, 1 between b and c, 0 after d, smooth ramps.
local function window(t: number, a: number, b: number, c: number, d: number): number
	return smooth((t - a) / (b - a)) * (1 - smooth((t - c) / (d - c)))
end
FxKit.ease = { clamp01 = clamp01, smooth = smooth, outCubic = outCubic, outBack = outBack, window = window }

function FxKit.rand(a: number, b: number): number
	return a + math.random() * (b - a)
end

local folder: Folder? = nil
function FxKit.folder(): Folder
	if not folder or not folder.Parent then
		local f = Instance.new("Folder")
		f.Name = "BR_HammerFx"
		f.Parent = Workspace
		folder = f
	end
	return folder :: Folder
end

local function quiet(p: BasePart)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.Massless = true, false, false, false, false, true
end

-- Show cell `index` of a 2x2 atlas: 0 floor mark, 1 flash, 2 and 3 the hammer's own particles.
function FxKit.cell(image: ImageLabel, atlas: string, index: number)
	image.Image = atlas
	image.ImageRectOffset = Vector2.new((index % 2) * 512, (index // 2) * 512)
	image.ImageRectSize = Vector2.new(512, 512)
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromScale(1, 1)
end

export type Card = (pos: Vector3, size: number, roll: number, alpha: number, tint: Color3?) -> ()
export type Plate = (pos: Vector3, size: number, spin: number, alpha: number) -> ()
export type Mesh = (cf: CFrame, scale: number, alpha: number?) -> ()
export type Kit = {
	card: (index: number) -> Card, plate: () -> Plate, solid: (Enum.PartType, Enum.Material, Color3) -> Part,
	burst: (texture: string, colors: { Color3 }, pos: Vector3, count: number, size: number, speed: NumberRange, life: NumberRange, gravity: number, o: any?) -> (),
	mesh: (id: string, pivot: string) -> Mesh?, light: PointLight, folder: Folder,
}

function FxKit.new(id: string, at: Vector3, parts: { Instance }): Kit
	local c = (F :: any)[id]
	local group = Instance.new("Folder")
	group.Name = "BR_HammerFx_" .. id
	group.Parent = FxKit.folder()
	table.insert(parts, group)
	local anchor = Instance.new("Part")
	quiet(anchor)
	anchor.Transparency, anchor.Size, anchor.CFrame = 1, Vector3.one * 0.2, CFrame.new(at)
	anchor.Parent = group
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = c.Light, 18, 0, false
	light.Parent = anchor
	local left = if Performance.low() then F.LowContactCap else F.ContactCap

	return {
		light = light, folder = group,
		-- A camera-facing card.
		card = function(index)
			local a = Instance.new("Attachment")
			a.Parent = anchor
			local gui = Instance.new("BillboardGui")
			gui.LightInfluence, gui.Enabled, gui.Brightness = 0, false, c.Brightness
			gui.Parent = a
			local image = Instance.new("ImageLabel")
			FxKit.cell(image, c.Atlas, index)
			image.Parent = gui
			return function(pos, size, roll, alpha, tint)
				local on = alpha < 0.995 and size > 0.01
				gui.Enabled = on
				if on then
					a.WorldPosition = pos
					gui.Size = UDim2.fromScale(size, size)
					image.ImageTransparency, image.Rotation, image.ImageColor3 = alpha, math.deg(roll), tint or WHITE
				end
			end
		end,
		-- The hammer's floor mark, lying flat.
		plate = function()
			local p = Instance.new("Part")
			quiet(p)
			p.Transparency, p.Size = 1, v3(1, 0.05, 1)
			p.Parent = group
			local gui = Instance.new("SurfaceGui")
			gui.Face, gui.LightInfluence, gui.Brightness = Enum.NormalId.Top, 0, c.Brightness
			gui.SizingMode, gui.CanvasSize, gui.Enabled = Enum.SurfaceGuiSizingMode.FixedSize, Vector2.new(512, 512), false
			gui.Parent = p
			local image = Instance.new("ImageLabel")
			FxKit.cell(image, c.Atlas, 0)
			image.Parent = gui
			return function(pos, size, spin, alpha)
				local on = alpha < 0.995 and size > 0.05
				gui.Enabled = on
				if on then
					p.Size = v3(size, 0.05, size)
					p.CFrame = CFrame.new(pos + up * 0.06) * CFrame.Angles(0, spin, 0)
					image.ImageTransparency = alpha
				end
			end
		end,
		solid = function(shape, material, colour)
			local p = Instance.new("Part")
			quiet(p)
			p.Shape, p.Material, p.Color, p.Transparency = shape, material, colour, 1
			p.Parent = group
			return p
		end,
		-- One-shot particles, within the contact's budget.
		burst = function(texture, colors, pos, count, size, speed, life, gravity, o)
			local a = Instance.new("Attachment")
			a.Parent = anchor
			a.WorldPosition = pos
			for _, colour in colors do
				local n = math.min(left, math.ceil(count / #colors * (if Performance.low() then Config.Performance.ParticleScale else 1)))
				if n <= 0 then
					return
				end
				left -= n
				local e = Instance.new("ParticleEmitter")
				e.Enabled, e.Rate, e.Texture, e.Color = false, 0, texture, ColorSequence.new(colour)
				e.Size = NumberSequence.new({ key(0, size * 0.4), key(0.12, size), key(1, size * 0.35) })
				e.Speed, e.Lifetime, e.Acceleration, e.Drag = speed, life, -up * gravity, 2
				e.SpreadAngle, e.EmissionDirection = Vector2.new(180, 180), Enum.NormalId.Top
				e.Rotation, e.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-220, 220)
				e.LightEmission, e.LightInfluence, e.Brightness = 0.8, 0, 2
				e.Transparency = NumberSequence.new({ key(0, 0), key(0.65, 0.1), key(1, 1) })
				for prop, value in o or {} do
					(e :: any)[prop] = value
				end
				e.Parent = a
				e:Emit(n)
			end
		end,
		-- The parts on one pivot of a hammer model, or nil if that model isn't loaded.
		mesh = function(from, pivot)
			local template = ArtTemplates.get((Config.HammerSkins.Models :: any)[from] or from)
			local rig = Rigs[if from == "HammerExtras" then "extras" else from]
			if not template or not rig or template:GetAttribute("BR_Rig") == nil then
				return nil
			end
			local list: { { part: BasePart, size: Vector3, at: Vector3 } } = {}
			for name, spec in rig.parts do
				if name:match("^(.-)_") == pivot then
					for _, d in template:GetDescendants() do
						if d:IsA("BasePart") and d:GetAttribute("BR_RigPart") == name then
							local p = d:Clone()
							p:ClearAllChildren()
							quiet(p)
							p.Transparency, p.Color = 1, WHITE -- full strength: these are lit only for a moment
							p.Parent = group
							table.insert(list, { part = p, size = spec.size, at = spec.at - rig.pivots[pivot].at })
						end
					end
				end
			end
			return function(cf, scale, alpha)
				for _, m in list do
					local hidden = scale < 0.02
					m.part.Transparency = if hidden then 1 else alpha or 0
					if not hidden then
						m.part.Size = m.size * scale
						m.part.CFrame = cf * CFrame.new(m.at * scale) * HammerMotion.HALF
					end
				end
			end
		end,
	}
end

return FxKit
