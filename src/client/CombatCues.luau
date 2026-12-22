--!strict
-- Screen-space combat cues (cosmetic only): the off-screen attacker chevron, the vignette shown to a
-- player whose parry missed, and the small "KO name" toast for your own kills. World-space cues
-- (outlines, tags, sounds) live in Fx.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Palette = Config.Palette
local Screen = require(script.Parent.Screen)

local player = Players.LocalPlayer

-- Layout sizes only; the ranges and angles come from Config.Combat.
local MARKER_RANGE_EXTRA = 3 -- studs past SwingRange within which an attacker gets a marker
local MARKER_ANGLE_EXTRA = math.rad(15) -- aimed "at you" with some slack
local CHEVRON_SIZE = 34
local EDGE_MARGIN = 28
local VIGNETTE_EDGE = 0.18 -- of the screen, each side

local CombatCues = {}

local gui: ScreenGui? = nil

local function ensureGui(): ScreenGui?
	if gui and gui.Parent then
		return gui
	end
	local pg = player:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return nil
	end
	local g = Instance.new("ScreenGui")
	g.Name = "CombatCues"
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = false
	g.DisplayOrder = 40
	g.Parent = pg
	gui = g
	return g
end

local function myRoot(): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Is the local character inside the cone of a swing from `origin` along `dir`, widened by the
-- given range and angle margins?
-- allAround: any direction counts (a slam's landing circle).
function CombatCues.inCone(origin: Vector3, dir: Vector3, rangeExtra: number, angleExtra: number, range: number?, allAround: boolean?): boolean
	local r = myRoot()
	if not r then
		return false
	end
	local d = r.Position - origin
	local flatD = Vector3.new(d.X, 0, d.Z)
	local flatDir = Vector3.new(dir.X, 0, dir.Z)
	if flatD.Magnitude > (range or Config.Combat.SwingRange) + rangeExtra then
		return false
	end
	if allAround or flatD.Magnitude < 1e-3 or flatDir.Magnitude < 1e-3 then
		return true -- in reach all round, or on top of the swinger
	end
	local cos = math.clamp(flatD.Unit:Dot(flatDir.Unit), -1, 1)
	return math.acos(cos) <= Config.Combat.SwingHalfAngle + angleExtra
end

----------------------------------------------------------------------------
-- Off-screen attacker chevrons: one per winding-up enemy that is aimed at you and off-screen.

type Marker = { label: TextLabel, endsAt: number }
local markers: { [Model]: Marker } = {}
local markerConn: RBXScriptConnection? = nil

local function removeMarker(model: Model)
	local m = markers[model]
	if m then
		markers[model] = nil
		m.label:Destroy()
	end
end

local function stepMarkers()
	local g, camera = gui, Workspace.CurrentCamera
	if not g or not camera then
		return
	end
	local now = os.clock()
	local size = g.AbsoluteSize
	local half = size / 2
	for model, m in markers do
		local root = model:FindFirstChild("HumanoidRootPart")
		if now >= m.endsAt or not model.Parent or not root or not root:IsA("BasePart") then
			removeMarker(model)
			continue
		end
		local _, onScreen = camera:WorldToViewportPoint(root.Position)
		local rel = camera.CFrame:PointToObjectSpace(root.Position)
		if onScreen and rel.Z < 0 then
			m.label.Visible = false
			continue
		end
		-- Direction on screen: right is +X, up is +Y in camera space; behind us still points sideways/down.
		local sx, sy = rel.X, -rel.Y
		if rel.Z > 0 and math.abs(sx) < 1e-3 and math.abs(sy) < 1e-3 then
			sy = 1
		end
		local v = Vector2.new(sx, sy)
		if v.Magnitude < 1e-3 then
			v = Vector2.new(0, 1)
		end
		v = v.Unit
		local limitX, limitY = half.X - EDGE_MARGIN, half.Y - EDGE_MARGIN
		local k = math.min(if math.abs(v.X) > 1e-3 then limitX / math.abs(v.X) else math.huge, if math.abs(v.Y) > 1e-3 then limitY / math.abs(v.Y) else math.huge)
		local p = half + v * k
		m.label.Visible = true
		m.label.Position = UDim2.fromOffset(p.X, p.Y)
		m.label.Rotation = math.deg(math.atan2(v.X, -v.Y))
	end
	if next(markers) == nil and markerConn then
		markerConn:Disconnect()
		markerConn = nil
	end
end

-- An enemy began a wind-up at `origin` aiming along `dir` for `duration` seconds.
-- range: the attack's reach (default: the hammer's).
function CombatCues.attackerMarker(model: Model, origin: Vector3, dir: Vector3, duration: number, range: number?, allAround: boolean?)
	if not CombatCues.inCone(origin, dir, MARKER_RANGE_EXTRA, MARKER_ANGLE_EXTRA, range, allAround) then
		return
	end
	local g = ensureGui()
	if not g then
		return
	end
	removeMarker(model)
	local l = Instance.new("TextLabel")
	l.Name = "AttackerMarker"
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Size = UDim2.fromOffset(CHEVRON_SIZE, CHEVRON_SIZE)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.GothamBlack
	l.TextSize = CHEVRON_SIZE
	l.Text = "▲"
	l.TextColor3 = Palette.DangerRed
	l.TextStrokeColor3 = Palette.Gunmetal
	l.TextStrokeTransparency = 0.2
	l.Visible = false
	l.Parent = g
	markers[model] = { label = l, endsAt = os.clock() + duration }
	if not markerConn then
		markerConn = RunService.RenderStepped:Connect(stepMarkers)
	end
end

function CombatCues.clearMarker(model: Model)
	removeMarker(model)
end

----------------------------------------------------------------------------
-- Your own missed parry: a dark, desaturated frame around the screen for the lockout.

local vignette: Frame? = nil

local function ensureVignette(): Frame?
	if vignette and vignette.Parent then
		return vignette
	end
	local g = ensureGui()
	if not g then
		return nil
	end
	local root = Instance.new("Frame")
	root.Name = "MissVignette"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.Visible = false
	root.Parent = g
	-- Each strip fades from the screen edge inwards; the gradient runs along `rotation`.
	local function strip(pos: UDim2, size: UDim2, anchor: Vector2, rotation: number)
		local f = Instance.new("Frame")
		f.AnchorPoint = anchor
		f.Position = pos
		f.Size = size
		f.BorderSizePixel = 0
		f.BackgroundColor3 = Palette.Gunmetal
		f.BackgroundTransparency = 0
		local grad = Instance.new("UIGradient")
		grad.Rotation = rotation
		grad.Transparency = NumberSequence.new(0.45, 1)
		grad.Parent = f
		f.Parent = root
	end
	strip(UDim2.fromScale(0, 0), UDim2.fromScale(1, VIGNETTE_EDGE), Vector2.zero, 90)
	strip(UDim2.fromScale(0, 1), UDim2.fromScale(1, VIGNETTE_EDGE), Vector2.new(0, 1), 270)
	strip(UDim2.fromScale(0, 0), UDim2.fromScale(VIGNETTE_EDGE, 1), Vector2.zero, 0)
	strip(UDim2.fromScale(1, 0), UDim2.fromScale(VIGNETTE_EDGE, 1), Vector2.new(1, 0), 180)
	vignette = root
	return root
end

local vignetteToken = 0

function CombatCues.missVignette(duration: number)
	local v = ensureVignette()
	if not v then
		return
	end
	vignetteToken += 1
	local token = vignetteToken
	v.Visible = true
	-- Fade the whole group by tweening each strip's background (the gradient keeps the edge shape).
	for _, f in v:GetChildren() do
		if f:IsA("Frame") then
			f.BackgroundTransparency = 0
		end
	end
	task.delay(math.max(duration - 0.2, 0), function()
		if token ~= vignetteToken then
			return
		end
		for _, f in v:GetChildren() do
			if f:IsA("Frame") then
				TweenService:Create(f, TweenInfo.new(0.2), { BackgroundTransparency = 1 }):Play()
			end
		end
		task.delay(0.22, function()
			if token == vignetteToken then
				v.Visible = false
			end
		end)
	end)
end

----------------------------------------------------------------------------
-- Killer confirmation: a small centre toast.

local TOAST_TIME = 1
local toastLabel: TextLabel? = nil
local toastToken = 0
local callouts: { [string]: { label: TextLabel, token: number } } = {} -- CombatCues.callout

-- Knocked out: the red respawn call is the only text on screen (Hud), so these wait for the next life.
local function amDown(): boolean
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health <= 0
end

-- Hide whatever is showing (you were just knocked out).
function CombatCues.hideCalls()
	if toastLabel then
		toastToken += 1
		toastLabel.Visible = false
	end
	for _, e in callouts do
		e.token += 1
		e.label.Visible = false
	end
end

function CombatCues.koToast(victim: string)
	if amDown() then
		return
	end
	local g = ensureGui()
	if not g then
		return
	end
	if not toastLabel or not toastLabel.Parent then
		local l = Instance.new("TextLabel")
		l.Name = "KoToast"
		l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.Position = UDim2.fromScale(0.5, 0.58)
		l.Size = UDim2.fromOffset(280, 34)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.GothamBlack
		l.TextSize = 24 * Screen.scale()
		l.TextColor3 = Palette.WarmWhite
		l.TextStrokeColor3 = Palette.Gunmetal
		l.Parent = g
		toastLabel = l
	end
	local l = toastLabel :: TextLabel
	toastToken += 1
	local token = toastToken
	l.Text = "KO  " .. victim
	l.Visible = true
	l.TextTransparency = 0
	l.TextStrokeTransparency = 0.2
	task.delay(TOAST_TIME - 0.25, function()
		if token ~= toastToken then
			return
		end
		TweenService:Create(l, TweenInfo.new(0.25), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		task.delay(0.27, function()
			if token == toastToken then
				l.Visible = false
			end
		end)
	end)
end

-- A short text callout on screen, one per `key` (a newer one replaces it). `y` is the screen-height
-- fraction of its centre. Used for the slide-jump chain counter, the photo finish banner and the
-- sparring toast.
function CombatCues.callout(key: string, text: string, color: Color3, y: number, textSize: number, duration: number)
	if amDown() then
		return
	end
	local g = ensureGui()
	if not g then
		return
	end
	textSize = math.floor(textSize * Screen.scale())
	local entry = callouts[key]
	if not entry or not entry.label.Parent then
		local l = Instance.new("TextLabel")
		l.Name = "Callout_" .. key
		l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.Size = UDim2.fromOffset(520, textSize + 12)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.GothamBlack
		l.TextStrokeColor3 = Palette.Gunmetal
		l.Parent = g
		entry = { label = l, token = 0 }
		callouts[key] = entry
	end
	local e = entry :: { label: TextLabel, token: number }
	local l = e.label
	e.token += 1
	local token = e.token
	l.Position = UDim2.fromScale(0.5, y)
	l.TextSize = textSize
	l.TextColor3 = color
	l.Text = text
	l.Visible = true
	l.TextTransparency = 0
	l.TextStrokeTransparency = 0.2
	-- A small pop: start slightly larger and settle.
	l.TextSize = math.floor(textSize * 1.25)
	TweenService:Create(l, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { TextSize = textSize }):Play()
	task.delay(math.max(duration - 0.25, 0), function()
		if token ~= e.token then
			return
		end
		TweenService:Create(l, TweenInfo.new(0.25), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		task.delay(0.27, function()
			if token == e.token then
				l.Visible = false
			end
		end)
	end)
end

return CombatCues
