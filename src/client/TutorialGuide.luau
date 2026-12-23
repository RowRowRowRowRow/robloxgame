--!strict
-- "Go there": the first-join tutorial's pointers. A big bouncing arrow over the target, chevrons running along the
-- floor to it, a glowing spot under it, a glow on the enemy to deal with, and an arrow at the edge of the screen when
-- the target is out of view. All local, and nothing collides. client/Tutorial says what to point at.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)
local K = require(script.Parent.CoreKit)
local Screen = require(script.Parent.Screen)
local ShieldFx = require(script.Parent.ShieldFx)

local P = Config.Palette
local G = Config.TutorialGuide

export type Target = {
	at: Vector3?, -- a spot on the floor (or the bomb)...
	model: Model?, -- ...or an enemy, followed as it moves
	path: Vector3?, -- where the chevrons lead, if not to the target itself
	spot: boolean?, -- light up the floor there
	danger: boolean?, -- its hammer is up: the glow turns red
}

local TutorialGuide = {}

local folder: Folder? = nil
local arrow: Model
local chevrons: { { BasePart } } = {}
local disc: Part
local column: Part
local glow: Highlight
local edge: TextLabel
local gui: ScreenGui
local target: Target? = nil
local since = 0

local function piece(parent: Instance, className: string, size: Vector3, color: Color3): BasePart
	local p = Instance.new(className) :: BasePart
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.Neon
	p.Parent = parent
	return p
end

-- A chunky arrow pointing down, its tip at the model's pivot and its flat side facing +Z.
local function buildArrow(parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = "Arrow"
	local w, h, deep = G.ArrowWidth / 2, G.ArrowWidth * 0.6, G.ArrowWidth * 0.3
	for _, side in { -1, 1 } do -- two upside-down wedges, back to back
		local wedge = piece(model, "WedgePart", Vector3.new(deep, h, w), G.Color)
		wedge.CFrame = CFrame.fromMatrix(Vector3.new(side * w / 2, h / 2, 0), Vector3.new(0, 0, -side), -Vector3.yAxis, Vector3.new(-side, 0, 0))
	end
	local shaft = piece(model, "Part", Vector3.new(w, h * 0.9, deep), G.Color)
	shaft.CFrame = CFrame.new(0, h * 1.45, 0)
	model.WorldPivot = CFrame.identity
	local outline = Instance.new("Highlight")
	outline.FillTransparency = 1
	outline.OutlineColor = K.NAVY
	outline.DepthMode = Enum.HighlightDepthMode.Occluded
	outline.Parent = model
	model.Parent = parent
	return model
end

function TutorialGuide.mount(screen: ScreenGui)
	gui = screen
	local f = Instance.new("Folder")
	f.Name = "BR_TutorialGuide"
	folder = f
	arrow = buildArrow(f)
	for i = 1, G.Chevrons do
		local pair = {}
		for side = 1, 2 do
			pair[side] = piece(f, "Part", Vector3.new(0.7, 0.08, 2.6), G.Color)
		end
		chevrons[i] = pair
	end
	disc = piece(f, "Part", Vector3.new(0.1, 1, 1), G.Color) :: Part
	disc.Shape = Enum.PartType.Cylinder
	disc.Transparency = 0.45
	column = piece(f, "Part", Vector3.new(G.ColumnHeight, 1, 1), G.Color) :: Part
	column.Shape = Enum.PartType.Cylinder
	column.Transparency = 0.93
	glow = Instance.new("Highlight")
	glow.Name = "Glow"
	glow.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	glow.Enabled = false
	glow.Parent = f

	edge = K.text(gui, "Edge", K.HEAVY, 84, P.Green, 5)
	edge.AnchorPoint = Vector2.new(0.5, 0.5)
	edge.Size = UDim2.fromOffset(100, 100)
	edge.Text = "▲"
	edge.Visible = false
end

-- nil: nothing to point at.
function TutorialGuide.point(to: Target?)
	target = to
	since = os.clock()
	if folder then
		folder.Parent = if to then Workspace else nil
	end
	if not to then
		glow.Enabled, glow.Adornee = false, nil
		edge.Visible = false
	end
end

local FLAT = CFrame.Angles(0, 0, math.rad(90)) -- cylinders run along X: stand them on end
local AWAY = CFrame.new(0, -500, 0)

-- The arrow at the edge of the screen, toward a target that isn't in view.
local function stepEdge(camera: Camera, at: Vector3, pulse: number)
	local _, onScreen = camera:WorldToViewportPoint(at)
	local rel = camera.CFrame:PointToObjectSpace(at)
	edge.Visible = not onScreen
	if onScreen then
		return
	end
	local size = Screen.size(gui)
	-- Left or right is all there is to say: turning round finds everything in a lane.
	local side = if rel.X >= 0 then 1 else -1
	local inset = 70 + 14 * pulse + Screen.edge(gui)
	edge.Position = UDim2.fromOffset(if side > 0 then size.X - inset else inset, size.Y * 0.45)
	edge.Rotation = 90 * side
end

-- Every frame while a lesson runs.
function TutorialGuide.step(floorY: number)
	local to, camera = target, Workspace.CurrentCamera
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not to or not camera or not root or not root:IsA("BasePart") then
		return
	end
	local model = to.model
	local body = if model then model:FindFirstChild("HumanoidRootPart") else nil
	local at = if body and body:IsA("BasePart") then body.Position else to.at
	local now = os.clock()
	local still = ShieldFx.reducedMotion()
	local pulse = if still then 0.5 else 0.5 + 0.5 * math.sin(now * G.PulseRate)
	if not at then
		arrow:PivotTo(AWAY)
		disc.CFrame, column.CFrame = AWAY, AWAY
		for _, pair in chevrons do
			pair[1].CFrame, pair[2].CFrame = AWAY, AWAY
		end
		edge.Visible = false
		return
	end
	local floor = Vector3.new(at.X, floorY, at.Z)

	-- The arrow drops in from above, then bounces, always facing you.
	local drop = if still then 0 else math.max(0, 1 - (now - since) / G.DropTime) ^ 2 * G.DropHeight
	local lift = if model then G.OverEnemy else G.OverSpot
	local reached = model ~= nil and (at - root.Position).Magnitude < G.ArrowNear
	local tip = floor + Vector3.new(0, lift + pulse * G.Bounce + drop, 0)
	local toCamera = camera.CFrame.Position - tip
	local yaw = math.atan2(toCamera.X, toCamera.Z)
	arrow:PivotTo(if reached then AWAY else CFrame.new(tip) * CFrame.Angles(0, yaw, 0))

	if to.spot then
		local size = G.SpotSize * (0.9 + 0.1 * pulse)
		disc.Size = Vector3.new(0.1, size, size)
		disc.CFrame = CFrame.new(floor + Vector3.new(0, 0.08, 0)) * FLAT
		column.Size = Vector3.new(G.ColumnHeight, size, size)
		column.CFrame = CFrame.new(floor + Vector3.new(0, G.ColumnHeight / 2, 0)) * FLAT
	else
		disc.CFrame, column.CFrame = AWAY, AWAY
	end

	-- Chevrons march along the floor from you to the target.
	local goal = if to.path then Vector3.new(to.path.X, floorY, to.path.Z) else floor
	local from = Vector3.new(root.Position.X, floorY, root.Position.Z)
	local way = goal - from
	local distance = way.Magnitude
	local flow = if still then 0 else (now * G.ChevronSpeed) % G.ChevronGap
	for i, pair in chevrons do
		local left = i * G.ChevronGap - flow -- studs short of the target
		if distance < 1 or left < G.ChevronStop or left > distance - G.ChevronStart then
			pair[1].CFrame, pair[2].CFrame = AWAY, AWAY
			continue
		end
		local dir = way.Unit
		local here = CFrame.lookAt(goal - dir * left + Vector3.new(0, 0.12, 0), goal + Vector3.new(0, 0.12, 0))
		local fade = math.clamp((distance - G.ChevronStart - left) / G.ChevronGap, 0, 1)
		for side, p in pair do
			local s = if side == 1 then -1 else 1
			p.CFrame = here * CFrame.new(s * 0.85, 0, 0) * CFrame.Angles(0, s * math.rad(42), 0)
			p.Transparency = 1 - 0.9 * fade
		end
	end

	glow.Adornee = model
	glow.Enabled = model ~= nil
	if model then
		local color = if to.danger then P.DangerRed else P.Green
		glow.FillColor, glow.OutlineColor = color, color
		glow.FillTransparency = if to.danger then 0.75 - 0.35 * pulse else 0.95 - 0.15 * pulse -- keep the enemy's own colour
	end
	stepEdge(camera, at, pulse)
end

return TutorialGuide
