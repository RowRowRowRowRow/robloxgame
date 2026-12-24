--!strict
-- Static case-card thumbnails and one shared turntable for the calendar and case results.
-- The locker shows flat pictures instead (Icons.skins).
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local HammerModel = require(Shared.HammerModel)
local ArtTemplates = require(script.Parent.ArtTemplates)
local HammerMotion = require(script.Parent.HammerMotion)
local S = Config.HammerSkins.Showcase
local styles: { [string]: typeof(Config.HammerSkins.Styles.classic) } = Config.HammerSkins.Styles
local models: { [string]: string } = Config.HammerSkins.Models

local Preview = {}

function Preview.model(skin: string, template: Model?): Model
	local accent = Config.Palette.WarmWhite
	local model = if template then template:Clone() else HammerModel.build(Config.ViewModel.ShaftLength, 1, accent).model
	ArtTemplates.tint(model, accent)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			HammerModel.paint(part, styles[skin])
		end
	end
	return model
end

local function corners(model: Model, visit: (Vector3) -> ())
	local pivot = model:GetPivot()
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local cf = pivot:ToObjectSpace(part.CFrame)
			local h = part.Size / 2
			for _, x in { -h.X, h.X } do
				for _, y in { -h.Y, h.Y } do
					for _, z in { -h.Z, h.Z } do
						visit(cf * Vector3.new(x, y, z))
					end
				end
			end
		end
	end
end

-- Bound the circles swept by the corners so the turntable fits at every yaw.
local function frame(model: Model, aspect: number, tilt: number): CFrame
	local s, c = math.sin(tilt), math.cos(tilt)
	local left, right, bottom, top, depth = math.huge, -math.huge, math.huge, -math.huge, 0
	corners(model, function(p)
		local radius = math.sqrt(p.X * p.X + p.Z * p.Z)
		left = math.min(left, -p.Y * s - radius * c)
		right = math.max(right, -p.Y * s + radius * c)
		bottom = math.min(bottom, p.Y * c - radius * s)
		top = math.max(top, p.Y * c + radius * s)
		depth = math.max(depth, radius)
	end)
	local span = math.max(top - bottom, (right - left) / aspect)
	local distance = depth + span * S.Padding / (2 * math.tan(math.rad(S.FieldOfView) / 2))
	return CFrame.new((left + right) / 2, (top + bottom) / 2, distance)
end

local function viewport(at: UDim2, size: UDim2): (ViewportFrame, Camera)
	local view = Instance.new("ViewportFrame")
	view.Name = "Model"
	view.BackgroundTransparency = 1
	view.AnchorPoint = Vector2.new(0.5, 0.5)
	view.Position, view.Size = at, size
	view.Ambient, view.LightColor = S.Ambient, S.Light
	view.LightDirection = S.LightDirection
	view.ZIndex = 4
	local cam = Instance.new("Camera")
	cam.FieldOfView = S.FieldOfView
	cam.Parent = view
	view.CurrentCamera = cam
	return view, cam
end

-- Wait for the exact silhouette. Repaints share the standard template.
function Preview.cardTemplate(skin: string): Model?
	local source = ArtTemplates.get(models[skin] or "Hammer")
	return if source and source:FindFirstChild("Head", true) then source else nil
end

-- A fixed pose needs only its actual frustum, leaving more pixels for the head.
-- Measure each corner against the four sloped sides, including perspective.
function Preview.thumbnail(skin: string, source: Model, width: number, height: number): ViewportFrame
	local view, cam = viewport(UDim2.new(0.5, 0, 0, 27 + height / 2), UDim2.fromOffset(width, height))
	local model = Preview.model(skin, source)
	local aspect = width / height
	local topDown = skin == "hotdog" or skin == "piepress"
	local pitch = if topDown then S.Tilt + S.NarrowTilt else S.NarrowTilt
	-- Reserve a third of the diagonal's rise for the head above the shaft.
	local tilt = math.atan(aspect * 1.5)
	local pose = CFrame.Angles(0, 0, tilt) * CFrame.Angles(pitch, 0, 0) * CFrame.Angles(0, S.StartYaw, 0)
	local ty = math.tan(math.rad(S.FieldOfView) / 2)
	local tx = ty * aspect
	local left, right, bottom, top = math.huge, -math.huge, math.huge, -math.huge
	corners(model, function(point)
		local p = pose * point
		left = math.min(left, p.X - p.Z * tx)
		right = math.max(right, p.X + p.Z * tx)
		bottom = math.min(bottom, p.Y - p.Z * ty)
		top = math.max(top, p.Y + p.Z * ty)
	end)
	local distance = math.max((right - left) / (2 * tx), (top - bottom) / (2 * ty))
	cam.CFrame = CFrame.new((left + right) / 2, (bottom + top) / 2, distance)
	model:PivotTo(pose)
	model.Parent = view
	return view
end

function Preview.turntable(cell: Frame, skin: string, at: UDim2, size: UDim2, closeUp: boolean): (number) -> ()
	local view, cam = viewport(at, size)
	view.Parent = cell

	local model: Model? = nil
	local mover: HammerMotion.Mover? = nil
	local source: Model? = nil
	local added: RBXScriptConnection? = nil
	local dirty = true
	local lastSize = Vector2.zero
	local lastTime: number? = nil
	local tilt = S.CalendarTilt
	view.Destroying:Once(function()
		if added then
			added:Disconnect()
		end
	end)
	local function spin(t: number)
		local template = ArtTemplates.get(ArtTemplates.hammer(skin))
		if template and not template:FindFirstChild("Head", true) then
			template = nil
		end
		if dirty or source ~= template then
			if added then
				added:Disconnect()
			end
			if model then
				model:Destroy()
			end
			source = template
			model = Preview.model(skin, template)
			model.Parent = view
			mover = HammerMotion.bind(model)
			dirty = false
			if template then
				added = template.DescendantAdded:Connect(function()
					dirty = true
				end)
			end
			lastSize = Vector2.zero
			lastTime = nil
			cam.CFrame = S.CalendarCamera
		end
		local current = model :: Model
		local pixels = view.AbsoluteSize
		if not closeUp and pixels ~= lastSize and pixels.X > 0 and pixels.Y > 0 then
			lastSize = pixels
			local aspect = pixels.X / pixels.Y
			tilt = if aspect < 0.85 then S.NarrowTilt else S.Tilt
			cam.CFrame = frame(current, aspect, tilt)
		elseif t == lastTime then
			return -- reduced motion
		end
		lastTime = t
		local yaw = (if closeUp then S.CalendarYaw else S.StartYaw) + t * S.TurnRate
		current:PivotTo(CFrame.Angles(0, 0, tilt) * CFrame.Angles(0, yaw, 0))
		if mover then
			mover.step(t, 0, 0) -- the hammer's own idle
		end
	end
	spin(0)
	return spin
end

return Preview
