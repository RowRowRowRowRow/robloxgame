--!strict
local Players = game:GetService("Players")
local Market = game:GetService("MarketplaceService")
local GuiService = game:GetService("GuiService")
local Input = game:GetService("UserInputService")
local Run = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local K = require(script.Parent.CoreKit)
local ChatClear = require(script.Parent.ChatClear)
local Controls = require(script.Parent.Controls)
local Preview = require(script.Parent.HammerPreview)
local Performance = require(script.Parent.Performance)
local Progress = require(script.Parent.ProgressUi)
local ShieldFx = require(script.Parent.ShieldFx)
local State = require(script.Parent.State)
local C = Config.Progress
local S = C.Featured.Codex
local id = C.Featured.Item
local item = (C.Items :: any)[id]
local player = Players.LocalPlayer
local tier = Config.HammerSkins.TileFx.Exclusive
local pink = tier.Colors[1]
local frost = Config.HammerSkins.Fx.skipper
local ROBUX = utf8.char(0xE002) -- the Robux icon, in every Roblox font
local Page = {}

local function label(parent: Instance, text: string, color: Color3, size: number, x: number, y: number, w: number, h: number): TextLabel
	local t = K.text(parent, "Text", K.HEAVY, size, color)
	K.at(t, x, y, w, h)
	t.TextScaled, t.TextWrapped, t.Text = true, false, text
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize, limit.Parent = size, t
	return t
end

local function action(parent: Frame, name: string, text: string, color: Color3, x: number, y: number, w: number, h: number)
	local plate = K.plate(parent, name, x, y, w, h, color)
	-- Keep the words clear of the slanted ends (the slant cap is about 21-23 px).
	local t = label(plate.face, text, K.NAVY, h * 0.5, 26, 0, w - 52, h)
	return { plate = plate, text = t, hit = K.hit(plate.face, name) }
end

-- ParticleEmitters don't render in a ViewportFrame. Project the turning head
-- with the preview camera and use the actual mist and glint textures in 2D.
local function turntable(cell: Frame)
	local spin = Preview.turntable(cell, id, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.96, 0.94), false)
	local view = cell:FindFirstChildOfClass("ViewportFrame") :: ViewportFrame
	local function sprite(texture: string, color: Color3, z: number): ImageLabel
		local image = Instance.new("ImageLabel")
		image.BackgroundTransparency = 1
		image.Image, image.ImageColor3, image.ZIndex = texture, color, z
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		image.Parent = view
		return image
	end
	local textures = Config.HammerSkins.Fx.Textures
	local mist = sprite(textures.Smoke, frost.Accent, 1)
	mist.ImageTransparency = frost.Mist.Alpha
	local g = frost.Glints
	local stars: { ImageLabel } = {}
	for i = 1, g.Count do
		stars[i] = sprite(textures.Star, if i % 3 == 0 then pink else frost.Accent, 2)
	end
	local last: number? = nil
	local previous = Vector2.zero
	local head: BasePart? = nil
	return function(t: number)
		spin(t)
		local cam = view.CurrentCamera
		local size = view.AbsoluteSize
		if not cam or size.X <= 0 or size.Y <= 0 then
			return
		end
		if not head or not head.Parent then
			head = view:FindFirstChild("Head", true) :: BasePart?
			last = nil
		end
		if not head or (last == t and size == previous) then
			return
		end
		last, previous = t, size
		local p = cam.CFrame:PointToObjectSpace(head.Position)
		local k = 0.5 / (-p.Z * math.tan(math.rad(cam.FieldOfView / 2)))
		local aspect = size.Y / size.X
		local x, y = 0.5 + p.X * k * aspect, 0.5 - p.Y * k
		local fog = frost.Mist.Spec[1] * k
		mist.Position, mist.Size = UDim2.fromScale(x, y), UDim2.fromScale(fog * aspect, fog)
		mist.Rotation = t * tier.Spin
		for i, star in stars do
			local a = t * g.Turn + i * 2 * math.pi / g.Count
			local r = g.Spec[1] * k * (0.5 + 0.25 * math.cos(a))
			star.Visible = not Performance.low() or i % 2 == 1
			star.Size = UDim2.fromScale(r * aspect, r)
			star.Position = UDim2.fromScale(x + math.cos(a) * g.Radius * k * aspect, y + math.sin(a) * g.Bob * k)
			star.Rotation = math.deg(a)
		end
	end
end

function Page.start(): (() -> (), () -> string)
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "FeaturedCaptain", false, 71
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	local shade = K.box(gui, "Backdrop", K.NAVY, 0.18)
	shade.Visible, shade.Active, shade.Size = false, true, UDim2.fromScale(1, 1)
	local card = K.panel(shade, "Showcase", 0, 0, 800, 440, K.NAVY, 18)
	card.root.AnchorPoint, card.root.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	K.keepSelection(card.root)
	local scale = Instance.new("UIScale")
	scale.Parent = card.root
	local function fit()
		local size = gui.AbsoluteSize
		scale.Scale = math.min(size.X / 834, size.Y / 474, K.scaleFor(gui))
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	local face = card.face
	local cell = K.box(face, "Crease", K.GUN)
	K.at(cell, 20, 20, 384, 400)
	K.corner(cell, 13)
	local rim = K.stroke(cell, K.WHITE, 3)
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, pink), ColorSequenceKeypoint.new(0.4, K.WHITE),
		ColorSequenceKeypoint.new(0.7, tier.Colors[3]), ColorSequenceKeypoint.new(1, pink),
	})
	gradient.Parent = rim
	-- Match the goal net and the three swept feathers on the crossbar.
	for _, direction in { -1, 1 } do
		for i = -5, 5 do
			local cord = K.box(cell, "Net", K.WHITE, 0.91)
			cord.AnchorPoint = Vector2.new(0.5, 0.5)
			K.at(cord, 192 + i * 32, 194, 2, (175 - math.abs(i) * 32) * 2)
			cord.Position = UDim2.fromOffset(192 + i * 32, 194 + direction * i * 32)
			cord.Rotation = direction * 45
		end
	end
	for i, color in { K.WHITE, pink, frost.Accent } do
		local stripe = K.box(face, "Wing", color)
		K.at(stripe, 607, 35 + i * 7, 94 - i * 12, 4)
		stripe.Rotation = -6
	end
	local dragHint = label(cell, "DRAG TO ROTATE", K.DIM, 14, 86, 368, 212, 24)
	dragHint.Visible = not Controls.gamepad()
	local badge = K.box(face, "Rarity", pink)
	K.at(badge, 426, 36, 178, 26)
	label(badge, string.upper(item.rarity), K.NAVY, 17, 0, 0, 178, 26)
	local name = label(face, string.upper(item.name), K.WHITE, 45, 432, 76, 342, 56)
	name.TextXAlignment = Enum.TextXAlignment.Left
	local blurb = label(face, item.blurb, K.WHITE, 20, 434, 138, 336, 52)
	blurb.FontFace, blurb.TextWrapped, blurb.TextXAlignment = K.BOLD, true, Enum.TextXAlignment.Left
	local status = label(face, "HAMMER SKIN", frost.Accent, 16, 430, 211, 344, 24)
	local buy = action(face, "Buy", "", K.GREEN, 425, 244, 354, 52)
	local try = action(face, "Practice", "TRY IT", frost.Accent, 425, 312, 354, 52)
	label(face, "Borrow it until you leave practice.", K.WHITE, 16, 428, 379, 348, 26).FontFace = K.BOLD
	local exit = action(face, "Close", "X", K.WHITE, 717, 19, 66, 44)

	local banner = K.panel(gui, "Trial", 0, 0, 520, 58)
	banner.root.Visible, banner.root.AnchorPoint = false, Vector2.new(0.5, 0)
	local bs = Instance.new("UIScale")
	bs.Parent = banner.root
	local trying = label(banner.face, "Trying " .. item.name, frost.Accent, 19, 10, 0, 217, 36)
	local hint = label(banner.face, "", K.WHITE, 13, 10, 33, 217, 18)
	hint.FontFace = K.BOLD
	local quick = action(banner.face, "Buy", "", K.GREEN, 232, 6, 282, 44)
	local product = 0
	for _, offer in C.ItemProducts do
		if offer.item == id then
			product = offer.productId
		end
	end
	local price: string? = nil -- in Robux: "499"
	local message = "COMING SOON"
	local loading, prompting = false, false
	local function refresh()
		local snap = Progress.state
		local owned = snap and snap.owned[id]
		local equipped = owned and snap.equipped.skin == id
		local enabled = snap ~= nil and not prompting and (if owned then not equipped else price ~= nil)
		local text = if equipped then "EQUIPPED" elseif owned then "EQUIP" elseif prompting then "CHECKOUT"
			elseif price then "BUY  •  " .. price .. " Robux" else message
		status.Text = if owned then "OWNED" else "HAMMER SKIN"
		for _, button in { buy, quick } do
			K.paint(button.plate, if enabled then pink else K.STEEL)
			button.text.TextColor3 = if enabled then K.NAVY else K.WHITE
			button.text.Text = text
			button.hit.Active, button.hit.Selectable = enabled, enabled
		end
	end
	local function fetch()
		if product <= 0 or loading then
			return
		end
		loading, price, message = true, nil, "CHECKING PRICE"
		refresh()
		task.spawn(function()
			for attempt = 1, C.ShopPriceTries do
				local ok, info = pcall(function()
					return Market:GetProductInfoAsync(product, Enum.InfoType.Product)
				end)
				if ok and type(info) == "table" then
					if info.IsForSale == false then
						message = "OFF SALE"
						break
					elseif info.IsForSale and type(info.PriceInRobux) == "number" and info.PriceInRobux > 0 then
						price = Progress.format(info.PriceInRobux)
						break
					end
				end
				message = "PRICE UNAVAILABLE"
				if attempt < C.ShopPriceTries then
					task.wait(C.ShopPriceRetry * attempt)
				end
			end
			loading = false
			refresh()
		end)
	end
	local function purchase()
		local snap = Progress.state
		if not snap or prompting then
			return
		end
		if snap.owned[id] then
			if snap.equipped.skin ~= id then
				Net.event("Progress_Request"):FireServer("equip", id)
			end
		elseif price and product > 0 then
			prompting = true
			refresh()
			local ok = pcall(function()
				Market:PromptProductPurchase(player, product)
			end)
			if not ok then
				prompting = false
				refresh()
				status.Text = "CHECKOUT FAILED • TRY AGAIN"
			end
		end
	end
	Market.PromptProductPurchaseFinished:Connect(function(userId, productId, purchased)
		if userId == player.UserId and productId == product then
			-- Only a receipt snapshot can confirm ownership. Avoid offering a second checkout meanwhile.
			prompting = purchased and not (Progress.state and Progress.state.owned[id])
			refresh()
		end
	end)
	buy.hit.Activated:Connect(purchase)
	quick.hit.Activated:Connect(purchase)
	local function trial()
		local snap = Progress.state
		local show = State.inPractice() and snap ~= nil and snap.trial == id and not State.overlayOpen
		if show and not banner.root.Visible then
			fetch()
		end
		banner.root.Visible = show
		if show then
			ChatClear.place(gui, banner.root, bs, 520, S.BannerTop)
		end
	end
	local function bannerControls()
		local pad = Controls.gamepad()
		local selectable = quick.hit.Selectable and not Controls.touch()
		hint.Visible = selectable and not State.menuOpen
		trying.Position = UDim2.fromOffset(10, if hint.Visible then 0 else 11)
		hint.Text = Controls.label("Menu") .. (if pad then "  •  Select offer" else "  •  Free cursor")
		if pad and State.menuOpen and selectable and not State.overlayOpen then
			GuiService.SelectedObject = quick.hit
		end
	end
	local cursorOpen = false
	banner.root:GetPropertyChangedSignal("Visible"):Connect(function()
		if banner.root.Visible then
			cursorOpen = State.menuOpen
			bannerControls()
			Run:BindToRenderStep("BR_CaptainOffer", Enum.RenderPriority.Last.Value, function()
				if State.menuOpen ~= cursorOpen then
					cursorOpen = State.menuOpen
					bannerControls()
				end
			end)
		else
			Run:UnbindFromRenderStep("BR_CaptainOffer")
			if GuiService.SelectedObject == quick.hit then
				GuiService.SelectedObject = nil
			end
		end
	end)
	Controls.onChanged(function()
		dragHint.Visible = not Controls.gamepad()
		if banner.root.Visible then
			bannerControls()
		end
	end)
	quick.hit:GetPropertyChangedSignal("Selectable"):Connect(function()
		if banner.root.Visible then
			bannerControls()
		end
	end)
	Progress.changed.Event:Connect(function()
		if Progress.state.owned[id] then
			prompting = false
		end
		refresh()
		trial()
	end)
	State.changed.Event:Connect(function(kind)
		if kind == "practice" or kind == "visibility" then
			trial()
		end
	end)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(trial)
	trial()
	refresh()

	local drag: InputObject? = nil
	local startX, startTime, t = 0, 0, 0
	local loop: RBXScriptConnection? = nil
	local function close()
		if not shade.Visible then
			return
		end
		if loop then
			loop:Disconnect()
			loop = nil
		end
		drag, shade.Visible, State.menuOpen = nil, false, false
		if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(shade) then
			GuiService.SelectedObject = nil
		end
		local view = cell:FindFirstChildOfClass("ViewportFrame")
		if view then
			view:Destroy()
		end
	end
	exit.hit.Activated:Connect(close)
	try.hit.Activated:Connect(function()
		close()
		Net.event("Shop_Try"):FireServer(id)
	end)
	Input.InputBegan:Connect(function(input)
		if shade.Visible and (input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB) then
			close()
		end
	end)
	cell.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			drag, startX, startTime = input, input.Position.X, t
		end
	end)
	Input.InputChanged:Connect(function(input)
		if drag and (input == drag or (drag.UserInputType == Enum.UserInputType.MouseButton1
			and input.UserInputType == Enum.UserInputType.MouseMovement)) then
			local turns = (input.Position.X - startX) / math.max(cell.AbsoluteSize.X, 1) * S.DragTurns
			t = startTime + turns * 2 * math.pi / Config.HammerSkins.Showcase.TurnRate
		end
	end)
	Input.InputEnded:Connect(function(input)
		if input == drag then
			drag = nil
		end
	end)
	fetch()
	local function open()
		if State.inMatch() or State.inPractice() or State.menuOpen then
			return
		end
		fit()
		shade.Visible, State.menuOpen, t = true, true, 0
		if not price then
			fetch()
		end
		local spin = turntable(cell)
		local elapsed = 0
		if Controls.gamepad() then
			GuiService.SelectedObject = if buy.hit.Selectable then buy.hit else try.hit
		end
		loop = Run.RenderStepped:Connect(function(dt)
			if not State.menuOpen or State.inMatch() or State.inPractice() then
				close()
				return
			end
			elapsed += dt
			if Performance.low() and elapsed < 1 / S.LowFps then
				return
			end
			if not drag and not ShieldFx.reducedMotion() then
				t += elapsed
			end
			elapsed = 0
			spin(t)
			gradient.Rotation = t * tier.Spin
		end)
	end
	return open, function()
		return if price then ROBUX .. " " .. price else message
	end
end

return Page
