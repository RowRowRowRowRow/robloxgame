--!strict
-- The art on the coin shop's game pass cards: a small 3D model turning in a ViewportFrame over a turning
-- sunburst and a pulsing glow, plus a shine that sweeps the card and a moving gleam on its border.
-- "coins": two gold coins and a "2x". "spin": a hammer case with a gold lightning bolt.
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local K = require(script.Parent.CoreKit)
local ShieldFx = require(script.Parent.ShieldFx)

local P = Config.Palette
local GOLD, GOLD_DK, GOLD_LT = P.CoreGold, Color3.fromRGB(214, 150, 20), Color3.fromRGB(255, 236, 150)
local PassArt = {}

local function part(model: Model, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CastShadow = true, false, false
	p.Size, p.CFrame, p.Color = size, cf, color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = model
	return p
end

-- A coin facing the camera (+Z), centred on `at`.
local function coin(model: Model, at: Vector3)
	local face = CFrame.new(at) * CFrame.Angles(0, math.rad(90), 0)
	part(model, Vector3.new(0.34, 2.1, 2.1), face, GOLD_DK, nil, Enum.PartType.Cylinder)
	part(model, Vector3.new(0.4, 1.8, 1.8), face, GOLD, nil, Enum.PartType.Cylinder)
	part(model, Vector3.new(0.44, 1.36, 1.36), face, GOLD_DK, nil, Enum.PartType.Cylinder)
	part(model, Vector3.new(0.46, 1.2, 1.2), face, GOLD_LT, nil, Enum.PartType.Cylinder)
end

local function coins(): Model
	local m = Instance.new("Model")
	coin(m, Vector3.new(-0.55, -0.35, -0.4))
	coin(m, Vector3.new(0.55, 0.45, 0.2))
	return m
end

local function case(): (Model, { BasePart })
	local m = Instance.new("Model")
	local gun, lid, white = Color3.fromRGB(66, 78, 98), Color3.fromRGB(96, 110, 134), P.WarmWhite
	part(m, Vector3.new(2.5, 1.35, 1.6), CFrame.new(0, -0.45, 0), gun)
	part(m, Vector3.new(2.62, 0.38, 1.72), CFrame.new(0, 0.42, 0), lid)
	part(m, Vector3.new(2.54, 0.09, 1.64), CFrame.new(0, 0.2, 0), P.Blue, Enum.Material.Neon)
	for _, x in { -0.78, 0.78 } do
		part(m, Vector3.new(0.22, 1.86, 1.76), CFrame.new(x, -0.2, 0), white)
	end
	part(m, Vector3.new(0.42, 0.46, 0.12), CFrame.new(0, 0.12, 0.84), white)
	-- The bolt: three neon bars in a zigzag, standing out in front of the case.
	local bolt: { BasePart } = {}
	local z = 1.1
	local tilt = CFrame.Angles(0, 0, math.rad(-27))
	for _, seg in {
		{ Vector3.new(0.4, 1.2, 0.22), CFrame.new(0.12, 0.85, z) * tilt }, -- top, down to the left
		{ Vector3.new(0.95, 0.34, 0.22), CFrame.new(0.12, 0.3, z) }, -- the step back to the right
		{ Vector3.new(0.4, 1.4, 0.22), CFrame.new(0.06, -0.3, z) * tilt }, -- bottom, down to the left
	} do
		table.insert(bolt, part(m, seg[1], seg[2], GOLD, Enum.Material.Neon))
	end
	return m, bolt
end

local function circle(parent: Instance, color: Color3, transparency: number, scale: number): Frame
	local f = K.box(parent, "Glow", color, transparency)
	f.AnchorPoint, f.Position, f.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(scale, scale)
	K.corner(f).CornerRadius = UDim.new(1, 0)
	return f
end

-- Mounts the art in `art` (a square frame) and the shine on `card`. Returns a stop function.
function PassArt.mount(art: Frame, card: Frame, kind: string): () -> ()
	local color = if kind == "coins" then P.Orange else P.Blue
	-- Sunburst: bars through the centre, fading out to their ends.
	local rays = K.box(art, "Rays")
	rays.AnchorPoint, rays.Position, rays.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1.3, 1.3)
	for i = 0, 5 do
		local bar = K.box(rays, "Ray", color:Lerp(Color3.new(1, 1, 1), 0.5))
		bar.AnchorPoint, bar.Position, bar.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.16, 1)
		bar.Rotation = i * 30
		local fade = Instance.new("UIGradient")
		fade.Rotation = 90
		fade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.15), NumberSequenceKeypoint.new(1, 1),
		})
		fade.Parent = bar
	end
	local glow = circle(art, color, 0.4, 0.66)
	local core = circle(art, color:Lerp(Color3.new(1, 1, 1), 0.5), 0.55, 0.5)

	local view = Instance.new("ViewportFrame")
	view.Name = "Model"
	view.BackgroundTransparency = 1
	view.Size = UDim2.fromScale(1, 1)
	view.Ambient, view.LightColor = Color3.fromRGB(120, 110, 100), Color3.fromRGB(255, 250, 235)
	view.LightDirection = Vector3.new(-0.5, -0.7, -1)
	view.ZIndex = 3
	view.Parent = art
	local camera = Instance.new("Camera")
	camera.FieldOfView = 28
	camera.CFrame = CFrame.lookAt(Vector3.new(0, 0.4, 7.6), Vector3.new(0, 0.05, 0))
	camera.Parent = view
	view.CurrentCamera = camera

	local model: Model, bolt: { BasePart }
	if kind == "coins" then
		model, bolt = coins(), {}
	else
		model, bolt = case()
	end
	model.Parent = view
	local origin = model:GetPivot()

	local tagScale: UIScale? = nil
	if kind == "coins" then
		local t = K.text(art, "Times", K.HEAVY, 34, P.WarmWhite, 3)
		t.Text = "2x"
		t.Rotation = -10
		t.AnchorPoint, t.Position, t.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.74, 0.76), UDim2.fromScale(0.6, 0.38)
		t.TextScaled = true
		t.ZIndex = 5
		local s = Instance.new("UIScale")
		s.Parent = t
		tagScale = s
	end

	-- Shine: a soft white band crossing the card every few seconds (clipped to the card).
	local clip = K.box(card, "Shine")
	clip.Size, clip.ClipsDescendants, clip.ZIndex = UDim2.fromScale(1, 1), true, 2
	K.corner(clip, 10)
	local band = K.box(clip, "Band", Color3.new(1, 1, 1), 0)
	band.AnchorPoint, band.Size, band.Rotation = Vector2.new(0.5, 0.5), UDim2.new(0, 46, 3, 0), 18
	local bandFade = Instance.new("UIGradient")
	bandFade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.8), NumberSequenceKeypoint.new(1, 1),
	})
	bandFade.Parent = band

	-- A gleam running round the card's border.
	local border = card:FindFirstChildOfClass("UIStroke")
	local gleam: UIGradient? = nil
	if border then
		border.Color = Color3.new(1, 1, 1) -- the gradient gives the colour
		local g = Instance.new("UIGradient")
		g.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, GOLD), ColorSequenceKeypoint.new(0.45, GOLD),
			ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(0.55, GOLD), ColorSequenceKeypoint.new(1, GOLD),
		})
		g.Parent = border
		gleam = g
	end

	local started = os.clock()
	local conn = RunService.RenderStepped:Connect(function()
		local t = if ShieldFx.reducedMotion() then 0 else os.clock() - started
		rays.Rotation = t * 18
		local pulse = 1 + math.sin(t * 3) * 0.06
		glow.Size = UDim2.fromScale(0.66 * pulse, 0.66 * pulse)
		core.Size = UDim2.fromScale(0.5 / pulse, 0.5 / pulse)
		if kind == "coins" then
			model:PivotTo(origin * CFrame.new(0, math.sin(t * 2) * 0.12, 0) * CFrame.Angles(0, t * 1.6, 0))
			if tagScale then
				tagScale.Scale = 1 + math.max(0, math.sin(t * 4)) * 0.14
			end
		else
			model:PivotTo(origin * CFrame.new(0, math.sin(t * 2) * 0.1, 0) * CFrame.Angles(0, math.sin(t * 1.3) * 0.45, 0))
			local flash = (t % 1.6) < 0.12
			for _, b in bolt do
				b.Color = if flash then Color3.new(1, 1, 1) else GOLD
			end
		end
		local sweep = (t % 3.2) / 1.1 -- crosses in 1.1 s, then rests
		band.Visible = sweep <= 1
		band.Position = UDim2.fromScale(-0.2 + sweep * 1.4, 0.5)
		if gleam then
			gleam.Rotation = (t * 90) % 360
		end
	end)
	return function()
		conn:Disconnect()
	end
end

return PassArt
