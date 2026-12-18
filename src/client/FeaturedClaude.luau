--!strict
-- Claude's build of the featured Exclusive stand (Config.Progress.Featured). Built here, seen only by you:
-- your own avatar turns on a lit dais presenting the hammer (with its skin effects), a NEW! title floats
-- above, a framed NEW ITEM sign and a BUY pedestal stand beside it. E opens the item page: the camera flies
-- to the stand (particles can't show in a ViewportFrame) and a side panel offers BUY / EQUIP, TRY IT
-- (Shop_Try: practice with the skin lent) and a K.O. preview. In practice, a banner offers the buy while
-- you try it. The server grants and checks everything (Progress.processReceipt, Shop_Try).
local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local ArtTemplates = require(script.Parent.ArtTemplates)
local ChatClear = require(script.Parent.ChatClear)
local Controls = require(script.Parent.Controls)
local HammerFx = require(script.Parent.HammerFx)
local HammerPreview = require(script.Parent.HammerPreview)
local K = require(script.Parent.CoreKit)
local ProgressUi = require(script.Parent.ProgressUi)
local ShieldFx = require(script.Parent.ShieldFx)
local SkinFx = require(script.Parent.SkinFx)
local State = require(script.Parent.State)

local FE = Config.Progress.Featured
local F = FE.Claude
local P = Config.Palette
local ID: string = FE.Item
local item = (Config.Progress.Items :: any)[ID]
local spec = (Config.HammerSkins.Catalogue :: any)[ID]
local style = (Config.HammerSkins.Styles :: any)[ID]
local rarityColor = P.CoreGold
for _, r in Config.HammerSkins.Rarities do
	if item and r.title == item.rarity then
		rarityColor = r.color
	end
end
local MINT: Color3 = style and style.Seam or P.Mint
local TRIM: Color3 = spec and spec.trim or P.Violet
local player = Players.LocalPlayer
local tau = 2 * math.pi

local M = {}

local productId = 0
for _, row in Config.Progress.ItemProducts do
	if row.item == ID then
		productId = row.productId
	end
end

-- Price ------------------------------------------------------------------------------------------------

local priceText = if productId > 0 then "LOADING..." else "COMING SOON"
local onSale = false
local listeners: { () -> () } = {}
local function changed()
	for _, fn in listeners do
		task.spawn(fn)
	end
end

local function fetchPrice()
	if productId <= 0 then
		return
	end
	for attempt = 1, Config.Progress.ShopPriceTries do
		local ok, info = pcall(function()
			return MarketplaceService:GetProductInfoAsync(productId, Enum.InfoType.Product)
		end)
		if ok and type(info) == "table" then
			local cost = info.PriceInRobux
			if info.IsForSale == true and type(cost) == "number" and cost > 0 then
				priceText, onSale = ProgressUi.format(cost) .. " Robux", true
				break
			elseif info.IsForSale == false then
				priceText = "OFF SALE"
				break
			end
		end
		priceText = "PRICE UNAVAILABLE"
		task.wait(Config.Progress.ShopPriceRetry * attempt)
	end
	changed()
end

local function owned(): boolean
	local s = ProgressUi.state
	return s ~= nil and s.owned ~= nil and s.owned[ID] == true
end

local function equipped(): boolean
	local s = ProgressUi.state
	return s ~= nil and s.equipped ~= nil and s.equipped.skin == ID
end

local function trying(): boolean
	local s = ProgressUi.state
	return s ~= nil and s.trial == ID
end

local function buy()
	if onSale and not owned() then
		MarketplaceService:PromptProductPurchase(player, productId)
	end
end

-- The stand ---------------------------------------------------------------------------------------------

local origin: Vector3 = Config.Halls.Lobby.origin
local at = origin + FE.At
local face = origin + Vector3.new(FE.Face.X, FE.At.Y, FE.Face.Z)
local base = CFrame.lookAt(at, face) -- -Z faces the spawn side
local folder: Folder? = nil
local feet: Vector3? = nil -- where the avatar stands: the Resurfacer's driver deck (AnchorAvatar)
local beacons: { PointLight } = {}
local avatar: Model? = nil
local hammer: Model? = nil
local prompt: ProximityPrompt? = nil
local pedestalText: TextLabel? = nil -- the scoreboard's price line
local relabel: () -> ()

local function part(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Size, p.CFrame, p.Color = size, cf, color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Shape = shape or Enum.PartType.Block
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = folder
	return p
end

-- "The Resurfacer" (art/scripts/featured_claude.py, Config.Art.Featured.Claude): a toy ice-resurfacing
-- machine on a patch of fresh ice. Your avatar rides its driver deck holding the hammer up like a trophy;
-- the scoreboard visor on its roll cage carries the name and the price. Without the model, a plain deck.
local function anchor(model: Model, name: string): BasePart?
	local a = model:FindFirstChild(name .. "__void", true)
	if a and a:IsA("BasePart") then
		a.Transparency = 1
		return a
	end
	return nil
end

local function buildScoreboard(spotAt: Vector3)
	local b = F.Board
	local board = part("Scoreboard", Vector3.new(b.Size.X, b.Size.Y, 0.05), CFrame.new(spotAt) * base.Rotation * CFrame.new(0, 0, -b.Out), K.NAVY)
	board.Transparency = 1
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.LightInfluence, gui.PixelsPerStud = Enum.NormalId.Front, 0, 70
	gui.ResetOnSpawn = false
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.Adornee = board
	local name = K.text(gui, "Name", K.HEAVY, 80, rarityColor, 4)
	name.TextScaled, name.Size, name.Position = true, UDim2.fromScale(0.9, 0.42), UDim2.fromScale(0.05, 0.08)
	name.Text = string.upper(if item then item.name else ID)
	local rule = K.box(gui, "Rule", MINT, 0)
	rule.Position, rule.Size = UDim2.fromScale(0.08, 0.53), UDim2.fromScale(0.84, 0.025)
	local price = K.text(gui, "Price", K.HEAVY, 80, P.WarmWhite, 4)
	price.TextScaled, price.Size, price.Position = true, UDim2.fromScale(0.8, 0.34), UDim2.fromScale(0.1, 0.6)
	pedestalText = price
	gui.Parent = player:WaitForChild("PlayerGui")
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness, glow.Shadows = rarityColor, F.Light.Range, F.Light.Brightness, false
	glow.Parent = board
end

local function buildPrompt()
	local spot = part("PromptSpot", Vector3.one * 0.4, base * CFrame.new(F.PromptAt), P.WarmWhite)
	spot.Transparency = 1
	local p = Instance.new("ProximityPrompt")
	p.Name = "FeaturedPrompt"
	p.ActionText, p.ObjectText = "View", if item then item.name else ID
	p.KeyboardKeyCode, p.GamepadKeyCode = Enum.KeyCode.E, Enum.KeyCode.ButtonX
	p.HoldDuration, p.MaxActivationDistance, p.RequiresLineOfSight = 0, FE.Prompt, false
	p.Parent = spot
	prompt = p
end

-- Yields up to F.ModelWait for the uploaded model (the server replicates its art all at once).
local function buildStand()
	local art = (Config.Art.Featured :: any).Claude
	local waited = 0
	while art.id > 0 and not ArtTemplates.get(art.name) and waited < F.ModelWait do
		task.wait(0.5)
		waited += 0.5
	end
	local template = ArtTemplates.get(art.name)
	local boardAt = (base * CFrame.new(0, 9.75, 0)).Position
	if template then
		local m = template:Clone()
		m:PivotTo(base * CFrame.Angles(0, art.turn, 0))
		m.Parent = folder
		local a = anchor(m, "AnchorAvatar")
		local b = anchor(m, "AnchorBoard")
		feet = if a then a.Position else base.Position + Vector3.new(0, 3, 0)
		if b then
			boardAt = b.Position
		end
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and d.Name:match("^Beacons__") then
				-- Both domes are one mesh: a light at each end of its long axis.
				local along = if d.Size.X >= d.Size.Z then Vector3.xAxis * (d.Size.X / 2 - 0.4) else Vector3.zAxis * (d.Size.Z / 2 - 0.4)
				for _, side in { -1, 1 } do
					local spot = Instance.new("Attachment")
					spot.Position = along * side
					spot.Parent = d
					local l = Instance.new("PointLight")
					l.Color, l.Range, l.Brightness, l.Shadows = P.CoreGold, 8, 0, false
					l.Parent = spot
					table.insert(beacons, l)
				end
			end
		end
	else
		part("Deck", Vector3.new(6, 1, 6), base * CFrame.new(0, 0.5, 0), P.Gunmetal, Enum.Material.Metal)
		feet = base.Position + Vector3.new(0, 1, 0)
	end
	buildScoreboard(boardAt)
	local key = part("KeyLight", Vector3.one * 0.2, base * CFrame.new(0, 16, -6) * CFrame.Angles(math.rad(-65), 0, 0), P.WarmWhite)
	key.Transparency = 1
	local spot = Instance.new("SpotLight")
	spot.Face, spot.Angle, spot.Range, spot.Brightness, spot.Color = Enum.NormalId.Front, 45, 26, 2.5, P.WarmWhite
	spot.Parent = key
	relabel()
end

local function findJoint(model: Model, partName: string, jointName: string): Instance?
	local p = model:FindFirstChild(partName)
	local j = p and p:FindFirstChild(jointName)
	return if j and (j:IsA("Motor6D") or j:IsA("AnimationConstraint")) then j else nil
end

local function setTransform(joint: Instance?, cf: CFrame)
	if joint then
		(joint :: any).Transform = cf
	end
end

-- A painted hammer for display: the uploaded model once it loads, else the code-built one.
local function displayHammer(): Model?
	local template = HammerPreview.cardTemplate(ID)
	local m = HammerPreview.model(ID, template)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide, d.CanQuery, d.CanTouch, d.CastShadow = false, false, false, false
		end
	end
	return m
end

local function shaftOf(m: Model): BasePart?
	local h = m:FindFirstChild("Handle", true)
	if h and h:IsA("BasePart") then
		return h
	end
	return m.PrimaryPart
end

-- Your own avatar (a local copy), posed presenting the hammer upright in the right fist.
local function buildAvatar()
	if avatar then
		avatar:Destroy()
		avatar, hammer = nil, nil
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or not feet then
		return
	end
	local was = character.Archivable
	character.Archivable = true
	local ok, copy = pcall(function()
		return character:Clone()
	end)
	character.Archivable = was
	if not ok or not copy then
		return
	end
	local model = copy :: Model
	model.Name = "FeaturedAvatar"
	-- A copy taken in practice would carry its combatant tags (name plates, hammer posing): drop them all.
	for _, d in { model :: Instance, unpack(model:GetDescendants()) } do
		for _, tag in d:GetTags() do
			d:RemoveTag(tag)
		end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Tool") or d:IsA("ForceField") or d:IsA("Animator")
			or d:IsA("ProximityPrompt") or d:IsA("BillboardGui") or (d:IsA("Model") and d.Name == "Hammer")
		then
			d:Destroy()
		end
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or not root then
		model:Destroy()
		return
	end
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.BreakJointsOnDeath = false
	hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
			d.Anchored = d == root
		elseif d:IsA("Motor6D") or d:IsA("AnimationConstraint") then
			(d :: any).Transform = CFrame.identity
		end
	end
	-- Stand on the deck: the root sits HipHeight + half its height above the feet.
	local stand = feet :: Vector3
	root.CFrame = CFrame.new(stand.X, stand.Y + hum.HipHeight + root.Size.Y / 2, stand.Z) * base.Rotation
	local pose = F.Pose
	setTransform(findJoint(model, "RightUpperArm", "RightShoulder"), CFrame.Angles(math.rad(pose.Shoulder), 0, math.rad(pose.Out)))
	setTransform(findJoint(model, "RightLowerArm", "RightElbow"), CFrame.Angles(math.rad(pose.Elbow), 0, 0))
	setTransform(findJoint(model, "LeftUpperArm", "LeftShoulder"), CFrame.Angles(0, 0, math.rad(-6)))
	model.Parent = folder
	avatar = model
	-- Hold the hammer once the joints have moved the hand (a frame or two).
	task.delay(0.15, function()
		if avatar ~= model then
			return
		end
		local hand = model:FindFirstChild("RightHand") or model:FindFirstChild("Right Arm")
		local m = displayHammer()
		local shaft = m and shaftOf(m)
		if not m or not shaft or not hand or not hand:IsA("BasePart") then
			if m then
				m:Destroy()
			end
			return
		end
		-- Upright beside the body, the fist Hold of the way up the shaft, tipped a little outward.
		local up = CFrame.lookAt(Vector3.zero, base.LookVector) * CFrame.Angles(0, 0, math.rad(-pose.Out))
		-- The shaft's centre sits (0.5 - Hold) of its length above the fist.
		local pivotToShaft = m:GetPivot():ToObjectSpace(shaft.CFrame)
		local shaftCf = CFrame.new(hand.Position) * up.Rotation * CFrame.new(0, shaft.Size.Y * (0.5 - pose.Hold), 0)
		m:PivotTo(shaftCf * pivotToShaft:Inverse())
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored, d.Massless = false, true
				local w = Instance.new("WeldConstraint")
				w.Part0, w.Part1 = hand, d
				w.Parent = d
			end
		end
		m.Name = "Hammer"
		m.Parent = model
		m:SetAttribute("BR_HammerSkin", ID)
		HammerFx.dress(m, ID, nil)
		hammer = m
	end)
end

function relabel()
	if pedestalText then
		pedestalText.Text = if owned() then (if equipped() then "EQUIPPED" else "OWNED") else priceText
	end
	if prompt then
		prompt.ActionText = if owned() then "View" else "View  ·  " .. priceText
	end
end

-- The item page -----------------------------------------------------------------------------------------

local gui: ScreenGui? = nil
local pageOpen = false
local yaw, camT = 0, 0
local dragging = false
local savedCamera: Enum.CameraType? = nil
local savedFov = 70
local actionButton: TextButton? = nil
local actionWords: TextLabel? = nil
local actionPlate: any = nil
local priceLabel: TextLabel? = nil

local function label(parent: Instance, text: string, font: Font, size: number, color: Color3, x: number, y: number, w: number, h: number): TextLabel
	local t = K.text(parent, "Text", font, size, color, 2)
	t.Text = text
	t.TextScaled, t.TextWrapped = true, h > size * 1.6
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = size
	limit.Parent = t
	K.at(t, x, y, w, h)
	return t
end

local function button(parent: Instance, text: string, color: Color3, x: number, y: number, w: number, run: () -> ()): (TextButton, TextLabel, any)
	local plate = K.plate(parent, "Button", x, y, w, 44, color)
	local t = label(plate.face, text, K.HEAVY, 18, K.NAVY, 16, 4, w - 32, 36)
	t.TextStrokeTransparency = 1
	local hit = K.hit(plate.face, "Hit")
	hit.Activated:Connect(run)
	return hit, t, plate
end

local close: () -> ()

local function refreshPage()
	if not actionButton or not actionWords then
		return
	end
	local words, color, live
	if equipped() then
		words, color, live = "EQUIPPED", K.STEEL, false
	elseif owned() then
		words, color, live = "EQUIP", MINT, true
	elseif onSale then
		words, color, live = "BUY  ·  " .. priceText, P.Green, true
	else
		words, color, live = priceText, K.STEEL, false
	end
	actionWords.Text = words
	actionWords.TextColor3 = if live then K.NAVY else K.DIM
	K.paint(actionPlate, color)
	actionButton.Interactable = live
	if priceLabel then
		priceLabel.Text = if owned() then "IN YOUR LOCKER" else priceText
	end
end

local function act()
	if owned() then
		if not equipped() then
			Net.event("Progress_Request"):FireServer("equip", ID)
		end
	else
		buy()
	end
end

local function preview()
	if hammer then
		local head = hammer:FindFirstChild("Head", true)
		if head and head:IsA("BasePart") then
			local pos = head.Position + base.LookVector * 1.2
			if not SkinFx.contact(pos, ID, true) then
				HammerFx.contact(pos, avatar, true)
			end
		end
	end
end

local function buildPage()
	local g = Instance.new("ScreenGui")
	g.Name = "FeaturedPage"
	g.ResetOnSpawn, g.IgnoreGuiInset, g.Enabled, g.DisplayOrder = false, true, false, 8
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local pw, ph = F.Panel.Width, F.Panel.Height
	local holder = K.box(g, "Holder")
	holder.AnchorPoint = Vector2.new(1, 0.5)
	holder.Position, holder.Size = UDim2.new(1, -36, 0.5, 0), UDim2.fromOffset(pw, ph)
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	local function fit()
		local s = g.AbsoluteSize
		scale.Scale = math.clamp(math.min(s.Y / (ph + 80), s.X / (pw * 2.4)), 0.55, 1.15)
	end
	g:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	local pn = K.panel(holder, "Panel", 0, 0, pw, ph, K.NAVY)
	local body = pn.face
	pn.stroke.Color, pn.stroke.Thickness = rarityColor, 3
	local x, w = 26, pw - 52
	local tag = K.box(body, "Rarity", rarityColor, 0)
	K.at(tag, x, 22, 118, 26)
	K.corner(tag, 6)
	label(tag, string.upper(if item then item.rarity else ""), K.HEAVY, 15, K.NAVY, 8, 3, 102, 20).TextStrokeTransparency = 1
	local new = K.box(body, "New", TRIM, 0)
	K.at(new, x + 128, 22, 64, 26)
	K.corner(new, 6)
	label(new, "NEW!", K.HEAVY, 15, P.WarmWhite, 6, 3, 52, 20)
	label(body, string.upper(if item then item.name else ID), K.HEAVY, 38, P.WarmWhite, x, 58, w, 48).TextXAlignment = Enum.TextXAlignment.Left
	label(body, if item then item.blurb else "", K.BOLD, 17, K.DIM, x, 110, w, 24).TextXAlignment = Enum.TextXAlignment.Left
	local facts = {
		"Signature idle aura, skate-blade swing ribbons and frost hit bursts.",
		"Its own K.O. finale: an ice ring that shatters, confetti cannons and a crowd wave.",
		"Cosmetic only. Yours for good.",
	}
	for i, f in facts do
		local dot = K.box(body, "Dot", MINT, 0)
		K.at(dot, x, 152 + (i - 1) * 46 + 7, 8, 8)
		K.corner(dot, 4)
		label(body, f, K.BOLD, 15, P.WarmWhite, x + 18, 146 + (i - 1) * 46, w - 18, 40).TextXAlignment = Enum.TextXAlignment.Left
	end
	priceLabel = label(body, priceText, K.HEAVY, 22, P.CoreGold, x, 290, w, 28)
	local b, t, pl = button(body, "", P.Green, x, 326, w, act)
	actionButton, actionWords, actionPlate = b, t, pl
	local half = (w - 12) / 2
	button(body, "TRY IT", P.Blue, x, 382, half, function()
		Net.event("Shop_Try"):FireServer(ID)
		close()
	end)
	button(body, "PREVIEW K.O.", P.Violet, x + half + 12, 382, half, preview)
	local hint = label(body, "", K.BOLD, 13, K.DIM, x, 436, w, 20)
	hint.Name = "Hint"
	local shut = K.box(body, "Close", K.GUN, 0)
	K.at(shut, pw - 56, 18, 36, 36)
	K.corner(shut, 18)
	K.stroke(shut, K.STEEL, 2)
	label(shut, "X", K.HEAVY, 18, P.WarmWhite, 0, 6, 36, 24)
	K.hit(shut, "Hit").Activated:Connect(function()
		close()
	end)
	local function hints()
		hint.Text = if Controls.gamepad() then "B: CLOSE   ·   RIGHT STICK: TURN" elseif Controls.touch() then "DRAG TO TURN" else "ESC: CLOSE   ·   DRAG TO TURN"
	end
	Controls.onChanged(hints)
	hints()
	g.Parent = player:WaitForChild("PlayerGui")
	fit()
	gui = g
end

local function open()
	if pageOpen or State.menuOpen or State.inMatch() or State.inPractice() then
		return
	end
	if not gui then
		buildPage()
	end
	pageOpen = true
	State.menuOpen = true
	local camera = Workspace.CurrentCamera
	if camera then
		savedCamera, savedFov = camera.CameraType, camera.FieldOfView
		camera.CameraType = Enum.CameraType.Scriptable
	end
	-- Start the orbit from where you're looking from, so the flight is short.
	local fromCam = camera and camera.CFrame.Position - at or -base.LookVector
	yaw, camT = math.atan2(fromCam.X, fromCam.Z), 0
	refreshPage()
	if gui then
		gui.Enabled = true
		if Controls.gamepad() and actionButton then
			GuiService.SelectedObject = actionButton
		end
	end
end

close = function()
	if not pageOpen then
		return
	end
	pageOpen = false
	State.menuOpen = false
	if gui then
		gui.Enabled = false
	end
	GuiService.SelectedObject = nil
	local camera = Workspace.CurrentCamera
	if camera then
		camera.CameraType = savedCamera or Enum.CameraType.Custom
		camera.FieldOfView = savedFov
	end
end

local function stepCamera(dt: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local c = F.Camera
	local still = ShieldFx.reducedMotion()
	if not dragging and not still then
		yaw += c.Orbit * dt
	end
	if Controls.gamepad() then
		for _, state in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
			if state.KeyCode == Enum.KeyCode.Thumbstick2 and math.abs(state.Position.X) > 0.2 then
				yaw -= state.Position.X * dt * 2
			end
		end
	end
	camT = math.min(1, camT + dt / c.Ease)
	local focus = at + Vector3.new(0, c.Aim, 0)
	-- Look a little past the stand so it sits in the left half, clear of the panel.
	local eye = focus + Vector3.new(math.sin(yaw), 0, math.cos(yaw)) * c.Distance + Vector3.new(0, c.Height - c.Aim, 0)
	local right = Vector3.new(math.cos(yaw), 0, -math.sin(yaw))
	local goal = CFrame.lookAt(eye + right * c.Side, focus + right * c.Side)
	local k = if still then 1 else 1 - (1 - camT) ^ 3
	camera.CFrame = camera.CFrame:Lerp(goal, if camT >= 1 then 1 else k)
	camera.FieldOfView = c.Fov
end

-- The trial banner ---------------------------------------------------------------------------------------

local banner: ScreenGui? = nil
local bannerBlock: Frame? = nil
local bannerScale: UIScale? = nil

local function buildBanner()
	local g = Instance.new("ScreenGui")
	g.Name = "FeaturedTrial"
	g.ResetOnSpawn, g.Enabled, g.DisplayOrder = false, false, 5
	local block = K.box(g, "Block", K.NAVY, 0.08)
	block.AnchorPoint = Vector2.new(0.5, 0)
	block.Size = UDim2.fromOffset(420, 58)
	K.corner(block, 12)
	K.stroke(block, rarityColor, 2)
	local scale = Instance.new("UIScale")
	scale.Parent = block
	local words = label(block, "TRYING " .. string.upper(if item then item.name else ID), K.HEAVY, 18, MINT, 16, 6, 250, 24)
	words.TextXAlignment = Enum.TextXAlignment.Left
	local sub = label(block, "Leave practice to give it back", K.BOLD, 12, K.DIM, 16, 31, 250, 18)
	sub.TextXAlignment = Enum.TextXAlignment.Left
	local plate = K.plate(block, "Buy", 276, 7, 132, 44, P.Green)
	local t = label(plate.face, "BUY", K.HEAVY, 17, K.NAVY, 12, 4, 108, 34)
	t.TextStrokeTransparency = 1
	K.hit(plate.face, "Hit").Activated:Connect(function()
		if onSale then
			buy()
		end
	end)
	g.Parent = player:WaitForChild("PlayerGui")
	banner, bannerBlock, bannerScale = g, block, scale
	local function place()
		if banner and bannerBlock and bannerScale then
			ChatClear.place(banner, bannerBlock, bannerScale, 420, 86)
		end
	end
	g:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	place()
end

local function refreshBanner()
	if banner then
		banner.Enabled = trying() and not owned()
	end
end

-- Start ---------------------------------------------------------------------------------------------

function M.start()
	local f = Instance.new("Folder")
	f.Name = "BR_FeaturedStand"
	f.Parent = Workspace
	folder = f
	buildPrompt()
	buildBanner()
	task.spawn(buildStand)
	task.spawn(fetchPrice)
	table.insert(listeners, relabel)
	table.insert(listeners, refreshPage)
	table.insert(listeners, refreshBanner)
	ProgressUi.changed.Event:Connect(changed)
	relabel()

	-- The avatar copy follows your current look; wait for the hammer art a moment before falling back.
	local function rebuild()
		task.delay(2, function()
			local waited = 0
			while not feet and waited < F.ModelWait + 1 do
				task.wait(0.5)
				waited += 0.5
			end
			waited = 0
			while not HammerPreview.cardTemplate(ID) and waited < F.TemplateWait do
				task.wait(0.5)
				waited += 0.5
			end
			buildAvatar()
		end)
	end
	player.CharacterAdded:Connect(rebuild) -- rebuild waits a moment for the appearance to arrive
	if player.Character then
		rebuild()
	end

	if prompt then
		prompt.Triggered:Connect(open)
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		if not pageOpen then
			return
		end
		if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB then
			close()
		elseif not processed and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			dragging = true
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if pageOpen and dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			yaw -= input.Delta.X * F.Camera.Drag
		end
	end)

	local start = os.clock()
	RunService.RenderStepped:Connect(function(dt)
		local away = State.inMatch() or State.inPractice()
		if pageOpen and (away or not player.Character or not State.menuOpen) then -- the menu took over
			close()
		end
		if prompt then
			prompt.Enabled = not away and not pageOpen
		end
		local camera = Workspace.CurrentCamera
		local far = if camera then (camera.CFrame.Position - at).Magnitude else 0
		if far > F.Range and not pageOpen then
			return -- nothing moves while you're away from it
		end
		local now = os.clock() - start
		local still = ShieldFx.reducedMotion()
		local t = if still then 0 else now
		for i, l in beacons do
			l.Brightness = if still then 1.2 else 1.2 + 1.2 * math.sin(t * tau * F.Beacon.Hz + i * math.pi)
		end
		if pageOpen then
			stepCamera(dt)
		end
	end)
end

return M
