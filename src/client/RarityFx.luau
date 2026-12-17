--!strict
-- The finish on hammer tiles (locker cards, case reel and result cards). Common to Epic stay static;
-- Legendary and Exclusive tiles get a sheen sweeping across and a light travelling round the border,
-- so a high-rarity drop reads at a glance. Reduced motion keeps them still. Tunables:
-- Config.HammerSkins.TileFx.
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local ShieldFx = require(script.Parent.ShieldFx)
local Performance = require(script.Parent.Performance)

local RarityFx = {}
local tiles: { [string]: any } = Config.HammerSkins.TileFx
local key = NumberSequenceKeypoint.new

type Entry = {
	tile: GuiObject,
	sweep: UIGradient,
	glint: Frame,
	ring: UIGradient?,
	spec: any,
	phase: number,
}
local entries: { Entry } = {}

function RarityFx.animated(rarity: string?): boolean
	return rarity ~= nil and tiles[rarity] ~= nil
end

-- Dress a tile. `stroke` is its rarity border (left to the caller for thickness and selection);
-- `radius` matches the tile's corner. Does nothing for static rarities.
function RarityFx.apply(tile: GuiObject, stroke: UIStroke?, rarity: string?, radius: number)
	local spec = if rarity then tiles[rarity] else nil
	if not spec then
		return
	end
	local glint = Instance.new("Frame")
	glint.Name = "RaritySheen"
	glint.BackgroundColor3 = Color3.new(1, 1, 1)
	glint.BorderSizePixel = 0
	glint.Size = UDim2.fromScale(1, 1)
	glint.ZIndex = tile.ZIndex + 3 -- over the thumbnail and captions, under the hit button
	glint.Active = false
	glint.Parent = tile
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = glint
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
		stroke.Color = Color3.new(1, 1, 1) -- the gradient colours it
		ring = g
	end
	table.insert(entries, { tile = tile, sweep = sweep, glint = glint, ring = ring, spec = spec, phase = math.random() * spec.Period })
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
		if not still then
			local t = (now + e.phase) % spec.Period
			e.sweep.Offset = Vector2.new(math.min(t / spec.Sweep, 1) * 3 - 1.5, 0) -- one pass, then a rest
		end
		local ring = e.ring
		if ring then
			ring.Rotation = if still then 45 else (now * spec.Spin) % 360
			local dim = if still then 0 else spec.Dim * (0.5 + 0.5 * math.sin(now * math.pi * 2 * spec.Breathe + e.phase))
			ring.Transparency = NumberSequence.new(dim)
		end
	end
end)

return RarityFx
