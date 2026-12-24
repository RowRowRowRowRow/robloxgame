--!strict
-- The two cases in the lobby (server/World.buildCases): a hammer turning over each, the odds sign that pops
-- up when you come near, and what your prompt says it costs. Prices and free cases differ per player, so
-- the prompts are labelled and answered here; the server checks everything again (Progress.openCase).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local CaseRules = require(Shared.Rules.CaseRules)
local CaseUi = require(script.Parent.CaseUi)
local Controls = require(script.Parent.Controls)
local HammerPreview = require(script.Parent.HammerPreview)
local Icons = require(script.Parent.Icons)
local K = require(script.Parent.CoreKit)
local ShieldFx = require(script.Parent.ShieldFx)
local State = require(script.Parent.State)

local S = Config.Progress.Cases.Stand
local show: { [string]: string } = S.Show
local cases: { [string]: any } = Config.Progress.Cases
local player = Players.LocalPlayer
local Stands = {}

type Stand = {
	kind: string, at: Vector3, facing: CFrame, open: ProximityPrompt, details: ProximityPrompt,
	sign: BillboardGui, scale: UIScale, price: TextLabel, shown: number, hammer: Model?,
	title: BillboardGui, count: TextLabel, hint: TextButton,
}
local stands: { Stand } = {}

local function line(parent: Instance, value: string, font: Font, color: Color3, x: number, y: number, w: number, h: number): TextLabel
	local t = K.text(parent, "Line", font, 20, color)
	t.TextScaled = true -- never set TextWrapped = false after this: it switches TextScaled off
	t.Position, t.Size = UDim2.fromScale(x, y), UDim2.fromScale(w, h)
	t.Text = value
	return t
end

local function buildSign(kind: string, base: BasePart): (BillboardGui, UIScale, TextLabel, TextButton)
	local color = if kind == "premium" then K.GOLD else K.WHITE
	local sign = Instance.new("BillboardGui")
	sign.Name = "CaseSign"
	sign.ResetOnSpawn = false
	sign.Size = UDim2.fromScale(S.SignSize.X, S.SignSize.Y)
	sign.StudsOffsetWorldSpace = Vector3.new(0, S.SignHeight, 0)
	sign.LightInfluence, sign.AlwaysOnTop, sign.Enabled, sign.Active = 0, true, false, true
	sign.Adornee = base
	local face = K.box(sign, "Face", K.NAVY, 0.08)
	face.AnchorPoint, face.Position, face.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.96, 0.96)
	K.corner(face).CornerRadius = UDim.new(0.06, 0)
	K.stroke(face, color, 2)
	local scale = Instance.new("UIScale")
	scale.Scale = 0
	scale.Parent = face
	line(face, string.upper(cases[kind].name), K.HEAVY, color, 0.05, 0.03, 0.9, 0.17)
	local contents = CaseUi.contents(kind)
	local h = 0.52 / #contents
	for i, tier in contents do
		local y = 0.2 + (i - 1) * h
		local tall = math.min(h, 0.15)
		local ink = CaseUi.colors[tier.title]
		line(face, string.upper(tier.title), K.HEAVY, ink, 0.06, y, 0.56, tall).TextXAlignment = Enum.TextXAlignment.Left
		line(face, CaseRules.percent(tier.chance), K.HEAVY, ink, 0.64, y, 0.3, tall).TextXAlignment = Enum.TextXAlignment.Right
	end
	local price = line(face, "", K.ROUND, K.GOLD, 0.05, 0.73, 0.9, 0.13)
	-- Stands in for the Details prompt (its own UI is hidden): small, and tappable on touch screens.
	local hint = K.hit(face, "Details")
	hint.Position, hint.Size = UDim2.fromScale(0.05, 0.87), UDim2.fromScale(0.9, 0.1)
	hint.Activated:Connect(function()
		CaseUi.show(kind)
	end)
	line(hint, "", K.BOLD, K.DIM, 0, 0, 1, 1).Name = "Words"
	sign.Parent = player:WaitForChild("PlayerGui")
	return sign, scale, price, hint
end

-- What shows from further off: the case's name, at the height of the odds sign, and in green below it how many you
-- have to open (nothing at none).
local function buildTitle(kind: string, base: BasePart): (BillboardGui, TextLabel)
	local title = Instance.new("BillboardGui")
	title.Name = "CaseTitle"
	title.ResetOnSpawn = false
	local tall = S.TitleSize.Y + S.CountHeight
	title.Size = UDim2.fromScale(S.TitleSize.X, tall)
	title.StudsOffsetWorldSpace = Vector3.new(0, S.SignHeight - S.CountHeight / 2, 0) -- the name stays put
	title.LightInfluence, title.Enabled = 0, false
	title.Adornee = base
	local t = K.text(title, "Name", K.HEAVY, 20, if kind == "premium" then K.GOLD else K.WHITE, 2)
	t.TextScaled = true
	t.Size = UDim2.fromScale(1, S.TitleSize.Y / tall)
	t.Text = string.upper(cases[kind].name)
	local count = K.text(title, "Count", K.HEAVY, 20, K.GREEN, 2)
	count.TextScaled = true
	count.Position, count.Size = UDim2.fromScale(0, S.TitleSize.Y / tall), UDim2.fromScale(1, S.CountHeight / tall)
	title.Parent = player:WaitForChild("PlayerGui")
	return title, count
end

local function relabel()
	for _, s in stands do
		local pay, words = CaseUi.offer(s.kind)
		s.price.Text = words
		local waiting = CaseUi.waiting(s.kind)
		s.count.Text = if waiting > 0 then waiting .. " TO OPEN" else ""
		s.price.TextColor3 = if pay == "free" or pay == "credit" then K.GREEN elseif pay then K.GOLD else K.DIM
		s.open.ObjectText = cases[s.kind].name
		s.open.ActionText = if pay then "Open  ·  " .. words else words
		s.details.ObjectText, s.details.ActionText = "All the odds", "Details"
		local key = if Controls.gamepad() then Controls.padName("R3") elseif Controls.touch() then "TAP" else S.DetailsKey.Name
		local hintText = s.hint:FindFirstChild("Words") :: TextLabel
		hintText.Text = ("[%s] ALL THE ODDS"):format(key)
	end
end

local function add(model: Instance)
	local kind = model:GetAttribute("Case")
	local base = model:WaitForChild("Base", 10)
	local open = base and base:WaitForChild("Open", 10)
	local details = base and base:WaitForChild("Details", 10)
	if typeof(kind) ~= "string" or not base or not base:IsA("BasePart")
		or not open or not open:IsA("ProximityPrompt") or not details or not details:IsA("ProximityPrompt")
	then
		return
	end
	for _, s in stands do
		if s.open == open then
			return
		end
	end
	details.Style = Enum.ProximityPromptStyle.Custom -- the sign's own small hint shows it instead
	local sign, scale, price, hint = buildSign(kind, base)
	local title, count = buildTitle(kind, base)
	table.insert(stands, {
		kind = kind, at = base.Position, facing = base.CFrame, open = open, details = details,
		sign = sign, scale = scale, price = price, shown = 0, hammer = nil, title = title, count = count, hint = hint,
	})
	open.Triggered:Connect(function()
		CaseUi.act(kind, 1)
	end)
	details.Triggered:Connect(function()
		CaseUi.show(kind)
	end)
	relabel()
end

-- The hammer over the case: its real model, once the art has loaded.
local function showHammer(s: Stand)
	local id = show[s.kind]
	local source = HammerPreview.cardTemplate(id)
	if not source then
		return
	end
	local model = HammerPreview.model(id, source)
	model.Name = "CaseHammer"
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide, d.CanQuery, d.CanTouch, d.CastShadow = false, false, false, false
		end
	end
	model:ScaleTo(model:GetScale() * S.HammerScale)
	model.Parent = workspace
	s.hammer = model
end

function Stands.start()
	for _, m in CollectionService:GetTagged("BR_CaseStand") do
		task.spawn(add, m)
	end
	CollectionService:GetInstanceAddedSignal("BR_CaseStand"):Connect(add)
	CaseUi.changed.Event:Connect(relabel)
	Controls.onChanged(relabel)
	local nextTry = 0
	RunService.RenderStepped:Connect(function(dt)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local here = if root and root:IsA("BasePart") then root.Position else nil
		local away = State.inMatch() or State.inPractice() or State.menuOpen
		local now = os.clock()
		local try = now >= nextTry
		if try then
			nextTry = now + 1
		end
		local still = ShieldFx.reducedMotion()
		-- The prompts' ranges overlap between the cases: only the nearest one shows its sign and takes the key.
		local nearest: Stand?, best = nil, math.huge
		for _, s in stands do
			local far = if here then (here - s.at).Magnitude else math.huge
			if far < best then
				nearest, best = s, far
			end
		end
		for _, s in stands do
			local far = if here then (here - s.at).Magnitude else math.huge
			local near = not away and s == nearest and far < S.Sign
			if near then
				Icons.preloadSkins() -- ready before the reel, however the case is paid for
			end
			s.title.Enabled = not away and not near and s.shown == 0 and far < S.Title
			s.shown = if still then (if near then 1 else 0) else math.clamp(s.shown + (if near then dt else -dt) / S.PopTime, 0, 1)
			s.sign.Enabled = s.shown > 0
			local k = s.shown - 1
			s.scale.Scale = math.max(0, 1 + 2.7 * k ^ 3 + 1.7 * k ^ 2) -- ease out with a small overshoot
			s.open.Enabled, s.details.Enabled = near, near
			if not s.hammer and try then
				showHammer(s)
			end
			local hammer = s.hammer
			if hammer and far < 120 then
				local t = if still then 0 else now
				hammer:PivotTo(s.facing * CFrame.new(0, S.HammerHeight + math.sin(t * 1.6) * S.Hover, 0)
					* CFrame.Angles(0, t * S.Turn, 0) * CFrame.Angles(0, 0, math.rad(35)))
			end
		end
	end)
end

return Stands
