--!strict
-- Hammer cases on screen (docs/systems/cases.md): the odds panel, the reel and the result. The server has
-- already rolled and saved before a reel starts; nothing here decides anything. CaseStands (the cases in
-- the lobby) and the locker open it.
local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local CaseRules = require(Shared.Rules.CaseRules)
local LockerRules = require(Shared.Rules.LockerRules)
local Controls = require(script.Parent.Controls)
local Fx = require(script.Parent.Fx)
local HammerPreview = require(script.Parent.HammerPreview)
local RarityFx = require(script.Parent.RarityFx)
local K = require(script.Parent.CoreKit)
local ProgressUi = require(script.Parent.ProgressUi)
local ShieldFx = require(script.Parent.ShieldFx)
local State = require(script.Parent.State)

local C = Config.Progress
local cases: { [string]: any } = C.Cases
local items: { [string]: any } = C.Items
local reel = C.Cases.Reel
local tiers = Config.HammerSkins.Rarities
local player = Players.LocalPlayer
local OpenRemote = Net.event("Case_Open")
local ProgressRemote = Net.event("Progress_Request")

local W, H = 640, 470
local CaseUi = {}
CaseUi.changed = Instance.new("BindableEvent") -- prices and labels
CaseUi.busy = false -- a case is being opened
CaseUi.toCoinShop = nil :: (() -> ())? -- set by MenuUi: opens the coin shop

local titles: { string } = {}
local colors: { [string]: Color3 } = {}
for i, tier in tiers do
	titles[i], colors[tier.title] = tier.title, tier.color
end
CaseUi.colors = colors

function CaseUi.contents(kind: string): { CaseRules.Tier }
	return CaseRules.contents(C, titles, kind)
end

local function rank(title: string): number
	return LockerRules.rank(tiers, title)
end

local function bestOf(results: { CaseRules.Result }): number
	local best = 1
	for i, r in results do
		if rank(r.rarity) > rank(results[best].rarity) then
			best = i
		end
	end
	return best
end

-- Paying ---------------------------------------------------------------------------------------------

local premiumPrice: string? = nil
local premiumNote = "LOADING..."
local function fetchPrice()
	local id: number = C.Cases.premium.productId
	if id <= 0 then
		return
	end
	for attempt = 1, C.ShopPriceTries do
		local ok, info = pcall(function()
			return MarketplaceService:GetProductInfoAsync(id, Enum.InfoType.Product)
		end)
		if ok and type(info) == "table" then
			local cost = info.PriceInRobux
			if info.IsForSale == true and type(cost) == "number" and cost > 0 then
				premiumPrice = ProgressUi.format(cost) .. " Robux"
				break
			elseif info.IsForSale == false then
				premiumNote = "OFF SALE"
				break
			end
		end
		premiumNote = "PRICE UNAVAILABLE"
		task.wait(C.ShopPriceRetry * attempt)
	end
	CaseUi.changed:Fire()
end

-- How many of this case you have to open: free Hammer Cases, or bought and won Premium Cases.
function CaseUi.waiting(kind: string): number
	local s = ProgressUi.state
	if not s or not s.loaded then
		return 0
	end
	return if kind == "hammer" then s.cases.free else s.cases.premium
end

-- How opening this case would be paid for right now (nil: it can't be), and the words that say so.
function CaseUi.offer(kind: string): (string?, string)
	local s = ProgressUi.state
	if not s or not s.loaded then
		return nil, "LOADING..."
	end
	local mine = s.cases
	if kind == "hammer" then
		if mine.free > 0 then
			return "free", ("FREE (%d left)"):format(mine.free)
		elseif mine.paid then
			return "coins", ProgressUi.format(C.Cases.hammer.price) .. " coins"
		end
		return nil, "EARN FREE CASES"
	elseif mine.premium > 0 then
		return "credit", ("FREE (%d to open)"):format(mine.premium)
	elseif C.Cases.premium.productId <= 0 then
		return nil, "COMING SOON"
	elseif not mine.paid then
		return nil, "NOT AVAILABLE"
	elseif not s.saving or s.offline then
		return nil, "CLOSED: NOT SAVING"
	elseif premiumPrice then
		return "robux", premiumPrice :: string
	end
	return nil, premiumNote
end

-- The Instant Spin pass (Config.Progress.Cases.InstantPass): the reel stops at once. Cosmetic only.
local instantId: number = C.Cases.InstantPass.passId
local instantOwned = false
local instantKnown = false -- ownership looked up (or bought)
local instantPrice: string? = nil
local function fetchInstant()
	if instantId <= 0 then
		return
	end
	local ok, owns = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, instantId)
	end)
	instantOwned = instantOwned or (ok and owns == true)
	instantKnown = instantKnown or ok or instantOwned
	CaseUi.changed:Fire()
	local got, info = pcall(function()
		return MarketplaceService:GetProductInfoAsync(instantId, Enum.InfoType.GamePass)
	end)
	if got and type(info) == "table" and info.IsForSale == true and type(info.PriceInRobux) == "number" then
		instantPrice = ProgressUi.format(info.PriceInRobux) .. " Robux"
	end
end

-- Owns Instant Spin: true, false, or nil while it's still being checked.
function CaseUi.instantOwned(): boolean?
	return if instantKnown then instantOwned else nil
end
CaseUi.instantId = instantId

local function paidAllowed(): boolean
	local s = ProgressUi.state
	return s ~= nil and s.loaded and s.cases.paid
end

-- The screen ------------------------------------------------------------------------------------------

local gui: ScreenGui
local panel: Frame
local page: Frame? = nil
local frameFn: ((number) -> ())? = nil -- what the current page animates
local skip: (() -> ())? = nil
local waitingSince: number? = nil
local keepMenu = false -- the open page came from the menu: closing it leaves the menu open

local function fit()
	local s = gui.AbsoluteSize
	local size = panel.Size
	local scale = panel:FindFirstChildOfClass("UIScale") :: UIScale
	scale.Scale = math.clamp(math.min((s.X - 16) / size.X.Offset, (s.Y - 16) / size.Y.Offset), 0.3, 1.35)
end

local function hide()
	gui.Enabled = false
	local selected = GuiService.SelectedObject
	if selected and selected:IsDescendantOf(gui) then
		GuiService.SelectedObject = nil
	end
	if page then
		page:Destroy()
		page = nil
	end
	frameFn, skip = nil, nil
end

local function close()
	hide()
	if not keepMenu then
		State.menuOpen = false
	end
	keepMenu = false
end

local function newPage(w: number?, h: number?): Frame
	if page then
		page:Destroy()
	end
	frameFn, skip, keepMenu = nil, nil, false
	panel.Size = UDim2.fromOffset(w or W, h or H)
	local p = K.box(panel, "Page")
	p.Size = UDim2.fromScale(1, 1)
	page = p
	gui.Enabled = true
	State.menuOpen = true -- frees the mouse and stops combat input
	fit()
	return p
end

local function label(parent: Instance, value: string, font: Font, size: number, color: Color3, x: number, y: number, w: number, h: number): TextLabel
	local t = K.text(parent, "Text", font, size, color)
	t.Text = value
	t.TextScaled = true
	t.TextWrapped = h > size * 1.6
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = size
	limit.Parent = t
	K.at(t, x, y, w, h)
	return t
end

-- A slanted button; greyed out and dead without `run`.
local function button(parent: Instance, value: string, color: Color3, x: number, y: number, w: number, run: (() -> ())?): TextButton
	local plate = K.plate(parent, "Button", x, y, w, 44, if run then color else K.STEEL)
	local t = label(plate.face, value, K.HEAVY, 17, if run then K.NAVY else K.DIM, 16, 4, w - 32, 36)
	t.TextWrapped = false
	local hit = K.hit(plate.face, "Hit")
	hit.Selectable, hit.Interactable = run ~= nil, run ~= nil
	if run then
		hit.Activated:Connect(run)
	end
	return hit
end

local function focus(b: TextButton)
	if Controls.gamepad() then
		GuiService.SelectedObject = b
	end
end

-- Open `count` the way offer() says. Used by the world prompt and every button here.
function CaseUi.act(kind: string, count: number)
	if CaseUi.busy then
		return
	end
	local pay = CaseUi.offer(kind)
	if count ~= 1 then
		return -- one at a time
	end
	if pay == "robux" then
		pcall(function()
			MarketplaceService:PromptProductPurchase(player, C.Cases.premium.productId)
		end)
		return -- the server opens it once the purchase is saved
	elseif not pay then
		Fx.ui("Denied")
		CaseUi.show(kind)
		return
	end
	local short = C.Cases.hammer.price * count - ProgressUi.state.coins
	if pay == "coins" and short > 0 then
		CaseUi.needCoins(short)
		return
	end
	CaseUi.busy, waitingSince = true, os.clock()
	OpenRemote:FireServer(kind, pay, count)
end

-- Not enough coins: how many more, and a way to the coin shop. `fromMenu`: closing goes back to the menu.
function CaseUi.needCoins(short: number, fromMenu: boolean?)
	Fx.ui("Denied")
	local pw, ph = 420, 230
	local p = newPage(pw, ph)
	keepMenu = fromMenu == true
	label(p, "NOT ENOUGH COINS", K.HEAVY, 28, K.GOLD, 24, 22, pw - 48, 36)
	label(p, ("You need %s more coins."):format(ProgressUi.format(short)), K.BOLD, 18, K.WHITE, 24, 72, pw - 48, 26)
	local shop = CaseUi.toCoinShop
	local get = button(p, "GET COINS", K.GOLD, 18, ph - 72, 230, if shop then function()
		keepMenu = true -- the shop opens in the menu
		close()
		shop()
	end else nil)
	local back = button(p, "CLOSE", K.WHITE, 260, ph - 72, 142, close)
	focus(if shop then get else back)
end

-- The odds panel: every hammer with its own chance, as Roblox requires before a paid roll.
function CaseUi.show(kind: string, note: string?)
	local p = newPage()
	for i, key in { "hammer", "premium" } do
		local on = key == kind
		local tab = K.plate(p, key, 18 + (i - 1) * 206, 16, 200, 44, if not on then K.CARD elseif key == "premium" then K.GOLD else K.WHITE)
		local t = label(tab.face, string.upper(cases[key].name), K.HEAVY, 16, if on then K.NAVY else K.WHITE, 14, 4, 172, 36)
		t.TextWrapped = false
		K.hit(tab.face, "Hit").Activated:Connect(function()
			CaseUi.show(key)
		end)
	end
	local x = button(p, "X", K.WHITE, W - 78, 16, 60, close)

	local list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency, list.BorderSizePixel = 1, 0
	list.ScrollBarThickness, list.ScrollBarImageColor3 = 5, K.DIM
	list.Selectable = false
	K.at(list, 18, 72, W - 36, H - 176)
	list.Parent = p
	local state = ProgressUi.state
	local owned: { [string]: boolean } = if state and state.owned then state.owned else {}
	local y, rounded = 0, false
	for _, tier in CaseUi.contents(kind) do
		local color = colors[tier.title]
		local row = K.box(list, tier.title, K.NAVY:Lerp(color, 0.2))
		K.at(row, 0, y, W - 48, 30)
		K.corner(row, 7)
		local name = label(row, string.upper(tier.title) .. "  " .. CaseRules.percent(tier.chance), K.HEAVY, 17, color, 12, 4, 250, 22)
		name.TextXAlignment = Enum.TextXAlignment.Left
		local dup = label(row, ("Duplicate: +%d coins"):format(tier.refund), K.BOLD, 13, K.GOLD, W - 260, 6, 200, 18)
		dup.TextXAlignment = Enum.TextXAlignment.Right
		y += 34
		local each = CaseRules.percent(tier.each)
		rounded = rounded or tonumber((each:gsub("%%", ""))) ~= tier.each
		for i, id in tier.ids do
			local col = (i - 1) % 2
			local at = 8 + col * ((W - 48) / 2)
			local line = label(list, items[id].name .. (if owned[id] then "  (owned)" else ""), K.BOLD, 14,
				if owned[id] then K.DIM else K.WHITE, at, y, 190, 20)
			line.TextXAlignment = Enum.TextXAlignment.Left
			local chance = label(list, each, K.BOLD, 14, color, at + 192, y, 80, 20)
			chance.TextXAlignment = Enum.TextXAlignment.Right
			if col == 1 or i == #tier.ids then
				y += 22
			end
		end
		y += 6
	end
	list.CanvasSize = UDim2.fromOffset(0, y)

	local loaded = state ~= nil and state.loaded
	local text = note or (if loaded and not paidAllowed()
		then "Paid cases aren't available for your account. Claim all your daily quests for a free Hammer Case."
		else "The same odds for everyone, every time." .. (if rounded then " Probabilities are rounded; the total of those shown may not equal 100%." else ""))
	label(p, text, K.BOLD, 13, if note then K.GOLD else K.DIM, 24, H - 100, W - 48, 32)
	local pay, words = CaseUi.offer(kind)
	local go: TextButton
	if kind == "hammer" then
		go = button(p, if pay then "OPEN  ·  " .. words else words, K.GREEN, 140, H - 62, 360, if pay then function()
			CaseUi.act(kind, 1)
		end else nil)
	else
		go = button(p, if pay then "OPEN  ·  " .. words else words, K.GOLD, 140, H - 62, 360, if pay then function()
			CaseUi.act(kind, 1)
		end else nil)
	end
	focus(if pay then go else x)
end

-- A still picture of a hammer (nothing until its art has loaded; the name is always there).
local function picture(parent: Instance, id: string, w: number, h: number, y: number)
	local source = HammerPreview.cardTemplate(id)
	if source then
		local view = HammerPreview.thumbnail(id, source, w, h)
		view.Position = UDim2.new(0.5, 0, 0, y + h / 2)
		view.Parent = parent
	end
end

local function hammerCard(parent: Instance, id: string, w: number, h: number): Frame
	local color = colors[items[id].rarity]
	local card = K.box(parent, id, Config.HammerSkins.TileFill.Selected)
	card.Size = UDim2.fromOffset(w, h)
	K.corner(card, 8)
	RarityFx.apply(card, K.stroke(card, color, 2), items[id].rarity, 8)
	local name = K.text(card, "Text", K.ROUND, 15, K.WHITE, Config.HammerSkins.TileFill.Outline)
	K.at(name, 4, h - 26, w - 8, 20)
	name.Text = items[id].name
	name.TextScaled = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 15
	limit.Parent = name
	name.TextWrapped = false
	return card
end

local function finish(kind: string, results: { CaseRules.Result })
	local p = newPage()
	CaseUi.busy = false
	local started = os.clock()
	local coins = 0
	for _, r in results do
		coins += r.coins
	end
	local top = results[bestOf(results)]
	local item = items[top.id]
	Fx.ui(C.Cases.Sounds.Reveal[top.rarity] or C.Cases.Sounds.Reveal.Common)
	local title = K.text(p, "Rarity", K.HEAVY, 34, colors[top.rarity], 2.5)
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	K.at(title, W / 2, 34, 340, 40)
	title.Text = string.upper(top.rarity) .. "!"
	local scale = Instance.new("UIScale")
	scale.Parent = title
	local spin: ((number) -> ())? = nil
	if #results == 1 then
		label(p, item.name, K.ROUND, 30, K.WHITE, 40, 56, W - 80, 34)
		local mount = K.box(p, "Turntable")
		K.at(mount, 120, 92, W - 240, 236)
		spin = HammerPreview.turntable(mount, top.id, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), false)
		label(p, if top.new then item.blurb else ("You already have it: +%d coins"):format(top.coins), K.BOLD, 16,
			if top.new then K.WHITE else K.GOLD, 40, 336, W - 80, 24)
	else
		local w = 112
		local gap = (W - 36 - w * #results) / (#results - 1)
		for i, r in results do
			local card = hammerCard(p, r.id, w, 190)
			card.Position = UDim2.fromOffset(18 + (i - 1) * (w + gap), 92)
			label(card, string.upper(r.rarity), K.HEAVY, 13, colors[r.rarity], 4, 8, w - 8, 18)
			picture(card, r.id, w - 10, 100, 30)
			label(card, if r.new then "NEW!" else ("+%d coins"):format(r.coins), K.HEAVY, 13, if r.new then K.GREEN else K.GOLD, 4, 138, w - 8, 18)
		end
		label(p, if coins > 0 then ("Duplicates: +%s coins"):format(ProgressUi.format(coins)) else "All new!", K.BOLD, 16, K.GOLD, 40, 302, W - 80, 24)
	end
	local pay, words = CaseUi.offer(kind)
	local y = H - 70
	local first: TextButton
	if #results == 1 and top.new then
		first = button(p, "EQUIP", K.GREEN, 18, y, 180, function()
			ProgressRemote:FireServer("equip", top.id)
			close()
		end)
		button(p, if pay then "AGAIN  ·  " .. words else words, K.GOLD, 210, y, 282, if pay then function()
			CaseUi.act(kind, 1)
		end else nil)
		button(p, "DONE", K.WHITE, 504, y, 118, close)
	else
		button(p, if pay then "AGAIN  ·  " .. words else words, K.GOLD, 18, y, 434, if pay then function()
			CaseUi.act(kind, 1)
		end else nil)
		first = button(p, "DONE", K.WHITE, 464, y, 158, close)
	end
	button(p, "DETAILS", K.DIM, W - 138, 12, 120, function()
		CaseUi.show(kind)
	end)
	focus(first)
	frameFn = function(now: number)
		local still = ShieldFx.reducedMotion()
		scale.Scale = if still then 1 else LockerRules.pop(Config.HammerSkins.Showcase, now - started)
		if spin then
			spin(if still then 0 else now - started)
		end
	end
end

-- The reel: cards drawn with the case's real odds, stopping dead on the hammer the server rolled.
-- It can't be skipped; the Instant Spin pass (or reduced motion) goes straight to the result.
local function play(kind: string, results: { CaseRules.Result })
	Fx.ui(C.Cases.Sounds.Open)
	if ShieldFx.reducedMotion() or instantOwned then
		finish(kind, results)
		return
	end
	local p = newPage()
	local contents = CaseUi.contents(kind)
	local won = results[bestOf(results)].id
	local rng = Random.new()
	label(p, string.upper(cases[kind].name) .. (if #results > 1 then "  x" .. #results else ""), K.HEAVY, 28,
		if kind == "premium" then K.GOLD else K.WHITE, 40, 60, W - 80, 36)
	local window = K.box(p, "Window", K.NAVY)
	window.ClipsDescendants = true
	local view = W - 36
	K.at(window, 18, 130, view, 170)
	K.corner(window, 10)
	local strip = K.box(window, "Strip")
	strip.Size = UDim2.fromScale(1, 1)
	local pitch = reel.CardW
	local cards: { { id: string, frame: Frame } } = {}
	for i = 1, reel.Cards do
		local id = won
		if i ~= reel.Stop then
			id = CaseRules.roll(contents, rng:NextNumber(), rng:NextNumber())
		end
		local card = hammerCard(strip, id, pitch - 10, 150)
		card.Position = UDim2.fromOffset((i - 1) * pitch + 5, 10)
		cards[i] = { id = id, frame = card }
	end
	local mark = K.box(p, "Mark", K.GOLD)
	mark.ZIndex = 5
	K.at(mark, W / 2 - 2, 122, 4, 186)
	K.corner(mark, 2)
	local from = view / 2 - pitch * 1.5
	local to = view / 2 - (reel.Stop - 0.5) * pitch
	strip.Position = UDim2.fromOffset(from, 0)
	local over = false
	local function stop()
		if not over then
			over = true
			finish(kind, results)
		end
	end
	skip = function() end -- B does nothing while it spins
	if instantId > 0 and not instantOwned then
		local offer = button(p, if instantPrice then "INSTANT SPIN  ·  " .. instantPrice else "GET INSTANT SPIN", K.GOLD, 140, 330, 360, function()
			pcall(function()
				MarketplaceService:PromptGamePassPurchase(player, instantId)
			end)
		end)
		focus(offer)
	end
	local started, lastCard, built = os.clock(), 0, 0
	frameFn = function(now: number)
		for _ = 1, 2 do -- two pictures a frame, in the order they pass
			built += 1
			local card = cards[built]
			if card then
				picture(card.frame, card.id, pitch - 18, 108, 10)
			end
		end
		local t = math.clamp((now - started) / reel.Time, 0, 1)
		local at = from + (to - from) * (1 - (1 - t) ^ 4)
		strip.Position = UDim2.fromOffset(at, 0)
		local index = math.floor((view / 2 - at) / pitch)
		if index ~= lastCard then
			lastCard = index
			Fx.ui(C.Cases.Sounds.Tick)
		end
		if now - started >= reel.Time + reel.Hold then
			stop()
		end
	end
end

function CaseUi.start()
	gui = Instance.new("ScreenGui")
	gui.Name = "BombRushCases"
	gui.ResetOnSpawn, gui.IgnoreGuiInset = false, true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder, gui.Enabled = 70, false -- over the menus (60) and top bar (61)
	local back = Instance.new("TextButton") -- also keeps clicks off the menus underneath
	back.Name, back.Text, back.AutoButtonColor, back.Selectable = "Backdrop", "", false, false
	back.BackgroundColor3, back.BackgroundTransparency, back.BorderSizePixel = K.NAVY, 0.35, 0
	back.Size = UDim2.fromScale(1, 1)
	back.Parent = gui
	panel = K.box(gui, "Panel", K.GUN)
	panel.AnchorPoint, panel.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(W, H)
	panel.Active, panel.ZIndex = true, 2
	K.corner(panel, 14)
	K.stroke(panel, K.NAVY, 4)
	K.keepSelection(panel)
	Instance.new("UIScale").Parent = panel
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	gui.Parent = player:WaitForChild("PlayerGui")

	Net.event("Case_Result").OnClientEvent:Connect(function(kind: string, _pay: string, results: { CaseRules.Result }?)
		waitingSince = nil
		if not results or State.inMatch() then
			CaseUi.busy = false -- refused, or already theirs and in the locker
			return
		end
		CaseUi.busy = true
		play(kind, results)
	end)
	ProgressUi.changed.Event:Connect(function()
		CaseUi.changed:Fire()
	end)
	UserInputService.InputBegan:Connect(function(input)
		if gui.Enabled and input.KeyCode == Enum.KeyCode.ButtonB then
			if skip then
				skip()
			else
				close()
			end
		end
	end)
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		if waitingSince and now - waitingSince > C.ClaimTimeout then
			waitingSince, CaseUi.busy = nil, false
		end
		if not gui.Enabled then
			return
		elseif State.inMatch() or not State.menuOpen then -- a match began, or the menu key closed everything
			if State.inMatch() then
				close()
			else
				hide()
			end
			CaseUi.busy = waitingSince ~= nil
		elseif frameFn then
			frameFn(now)
		end
	end)
	task.spawn(fetchPrice)
	task.spawn(fetchInstant)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(who, id, bought)
		if who == player and id == instantId and bought then
			instantOwned, instantKnown = true, true
			CaseUi.changed:Fire()
		end
	end)
end

return CaseUi
