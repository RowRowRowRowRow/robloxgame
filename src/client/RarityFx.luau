--!strict
-- Shared locker and case card finish. Only TileFx tiers enter the animation loop.
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local ShieldFx = require(script.Parent.ShieldFx)
local Performance = require(script.Parent.Performance)

local RarityFx = {}
local tiles: { [string]: any } = Config.HammerSkins.TileFx
local fill = Config.HammerSkins.TileFill
local key = NumberSequenceKeypoint.new
local point = ColorSequenceKeypoint.new

-- Vertical light behind the thumbnail, shaded across the sides by a second gradient.
local faces: { [string]: ColorSequence } = {}
for rarity, tier in fill.Tiers do
	local function tint(amount: number): Color3
		return fill.Base:Lerp(tier.Color, tier.Strength * amount)
	end
	faces[rarity] = ColorSequence.new({
		point(0, tint(fill.Header)), point(0.19, tint(fill.Header)),
		point(0.34, tint(0.82)), point(0.46, tint(1)), point(0.59, tint(0.68)),
		point(0.66, tint(fill.Foot)), point(1, fill.Base),
	})
end
local shade = NumberSequence.new({
	key(0, 1 - fill.EdgeShade), key(0.42, 1), key(0.58, 1), key(1, 1 - fill.EdgeShade),
})
local halo = NumberSequence.new({
	key(0, 1), key(0.2, 1), key(0.39, 0.12), key(0.46, 0), key(0.65, 1), key(1, 1),
})

local streaks = NumberSequence.new({
	key(0, 1), key(0.3, 1), key(0.301, 0.86), key(0.46, 0.86), key(0.461, 1),
	key(0.52, 1), key(0.521, 0.86), key(0.58, 0.86), key(0.581, 1), key(1, 1),
})

local function layer(tile: GuiObject, radius: number, name: string, color: Color3): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.Size = UDim2.fromScale(1, 1)
	frame.ZIndex = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = frame
	frame.Parent = tile
	return frame
end

type Entry = {
	tile: GuiObject,
	sweep: UIGradient,
	glint: Frame,
	glow: Frame?,
	stroke: UIStroke?,
	ring: UIGradient?,
	spec: any,
	phase: number,
}
local entries: { Entry } = {}

function RarityFx.animated(rarity: string?): boolean
	return rarity ~= nil and tiles[rarity] ~= nil
end

-- The sheen across the face and the light round the border (Legendary and Exclusive).
local function animate(tile: GuiObject, stroke: UIStroke?, spec: any, radius: number, glow: Frame?)
	local glint = layer(tile, radius, "RaritySheen", fill.Selected)
	local sweep = Instance.new("UIGradient")
	sweep.Rotation = 25
	local band: { NumberSequenceKeypoint } = { key(0, 1) }
	local n = spec.Bands
	for i = 1, n do
		local c = (i - 0.5) / n * 0.5 + 0.25 -- bands spread over the middle half
		table.insert(band, key(c - 0.07, 1))
		table.insert(band, key(c, 1 - spec.Sheen))
		table.insert(band, key(c + 0.07, 1))
	end
	table.insert(band, key(1, 1))
	sweep.Transparency = NumberSequence.new(band)
	sweep.Offset = Vector2.new(-1.5, 0)
	sweep.Parent = glint
	local ring: UIGradient? = nil
	if stroke then
		local colours: { ColorSequenceKeypoint } = {}
		for i, c in spec.Colors do
			colours[i] = ColorSequenceKeypoint.new((i - 1) / (#spec.Colors - 1), c)
		end
		local g = Instance.new("UIGradient")
		g.Color = ColorSequence.new(colours)
		g.Parent = stroke
		stroke.Color = fill.Selected -- the gradient colours it
		ring = g
	end
	table.insert(entries, {
		tile = tile, sweep = sweep, glint = glint, glow = glow, ring = ring, stroke = stroke,
		spec = spec, phase = math.random() * spec.Period,
	})
end

-- The locker's flat tile: two pale diagonal stripes over its rarity colour (TileFill.Flat). Apply before the content.
function RarityFx.flat(tile: GuiObject, stroke: UIStroke?, rarity: string, radius: number)
	local stripes = Instance.new("UIGradient")
	stripes.Rotation = -45
	stripes.Transparency = streaks
	stripes.Parent = layer(tile, radius, "Stripes", fill.Selected)
	if tiles[rarity] then
		animate(tile, stroke, tiles[rarity], radius, nil)
	end
end

-- Apply before the content so the sheen passes beneath the captions.
function RarityFx.apply(tile: GuiObject, stroke: UIStroke?, rarity: string?, radius: number)
	if not rarity or not faces[rarity] then
		return
	end
	local face = Instance.new("UIGradient")
	face.Rotation = 90
	face.Color = faces[rarity]
	face.Parent = tile
	local spec = tiles[rarity]
	local glow: Frame? = nil
	if spec then
		glow = layer(tile, radius, "RarityGlow", spec.Glow)
		glow.BackgroundTransparency = 1
		local light = Instance.new("UIGradient")
		light.Rotation = 90
		light.Transparency = halo
		light.Parent = glow
	end
	local vignette = Instance.new("UIGradient")
	vignette.Transparency = shade
	vignette.Parent = layer(tile, radius, "EdgeShade", fill.Base)
	if not glow then
		return
	end
	animate(tile, stroke, spec, radius, glow)
end

-- On screen: every ancestor shown, up to an enabled ScreenGui.
local function onScreen(tile: GuiObject): boolean
	local node: Instance? = tile
	while node do
		if node:IsA("GuiObject") then
			if not node.Visible then
				return false
			end
		elseif node:IsA("LayerCollector") then
			return node.Enabled
		end
		node = node.Parent
	end
	return false
end

RunService.RenderStepped:Connect(function()
	if #entries == 0 then
		return
	end
	local now = os.clock()
	local still = ShieldFx.reducedMotion() or Performance.low() -- low spec: the finish holds still
	for i = #entries, 1, -1 do
		local e = entries[i]
		if not e.tile.Parent then
			table.remove(entries, i)
			continue
		end
		if not onScreen(e.tile) then
			continue
		end
		local spec = e.spec
		e.glint.Visible = not still
		local pulse = if still then fill.StillGlow else 0.5 + 0.5 * math.sin((now + e.phase) * math.pi * 2 * spec.GlowRate)
		if e.glow then
			e.glow.BackgroundTransparency = 1 - spec.GlowPeak * pulse
		end
		if not still then
			local t = (now + e.phase) % spec.Period
			e.sweep.Offset = Vector2.new(math.min(t / spec.Sweep, 1) * 3 - 1.5, 0) -- one pass, then a rest
		end
		local ring, stroke = e.ring, e.stroke
		if ring and stroke then
			ring.Rotation = if still then 45 else (now * spec.Spin) % 360
			local dim = if still then 0 else spec.Dim * (0.5 + 0.5 * math.sin(now * math.pi * 2 * spec.Breathe + e.phase))
			stroke.Transparency = dim
		end
	end
end)

return RarityFx
