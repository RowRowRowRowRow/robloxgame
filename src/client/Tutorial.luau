--!strict
-- What a new player sees in the tutorial, once they said yes to it (client/TutorialOffer; server/Tutorial decides everything; this draws State.lesson).
-- One big prompt at a time: a picture, a few words and the button to press, drawn as the real key, pad button or touch
-- button and pressing itself. Stars across the top count the steps, every step ends in a cheer, and when an enemy
-- swings the world stops and loses its colour until the right button is pressed.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local TutorialRules = require(Shared.Rules.TutorialRules)
local CameraController = require(script.Parent.CameraController)
local ChatClear = require(script.Parent.ChatClear)
local Controls = require(script.Parent.Controls)
local Fx = require(script.Parent.Fx)
local Icons = require(script.Parent.Icons)
local K = require(script.Parent.CoreKit)
local Screen = require(script.Parent.Screen)
local ShieldFx = require(script.Parent.ShieldFx)
local SkidClient = require(script.Parent.SkidClient)
local State = require(script.Parent.State)
local SwingAnim = require(script.Parent.SwingAnim)
local TouchControls = require(script.Parent.TouchControls)
local TutorialGuide = require(script.Parent.TutorialGuide)

local G = Config.TutorialGuide
local P = Config.Palette
local player = Players.LocalPlayer

local Tutorial = {}

-- far: the words until the button works (you have to get there first). keys: what to press, and `hold` or tap it.
-- Without keys the arrow says it all. cheer: shouted when it's done (the goal has the game's own GOAL! sweep).
type Say = { text: string, far: string?, icon: string?, keys: string?, hold: boolean?, cheer: string }
local SAY: { [string]: Say } = {
	walk = { text = "GO TO THE ARROW!", keys = "Move", hold = true, cheer = "NICE!" },
	jump = { text = "JUMP OVER!", keys = "Jump", cheer = "WHEE!" },
	slide = { text = "RUN AND SLIDE!", keys = "Skid", hold = true, cheer = "SO FAST!" },
	swing = { text = "HIT!", far = "GO GET THEM!", icon = "swing", keys = "Swing", cheer = "K.O.!" },
	parry = { text = "BLOCK!", far = "HERE THEY COME!", icon = "parry", keys = "Parry", cheer = "BLOCKED!" },
	dash = { text = "DASH PAST!", far = "KEEP GOING!", icon = "dash", keys = "Dash", cheer = "WHOOSH!" },
	grab = { text = "GRAB THE BOMB!", icon = "core", cheer = "GOT IT!" },
	bash = { text = "BASH!", far = "RUN AT THEM!", icon = "bash", keys = "Swing", cheer = "BAM!" },
	score = { text = "RUN TO THE GOAL!", icon = "goal", cheer = "" },
	done = { text = "YOU DID IT!", icon = "win", cheer = "" },
}

local gui: ScreenGui
local stars: Frame
local starsScale: UIScale
local starLabels: { TextLabel } = {}
local card: Frame
local cardScale: UIScale
local icon: ImageLabel
local words: TextLabel
local keyRow: Frame
local cheer: TextLabel
local cheerScale: UIScale
local cover: Frame
local grey: ColorCorrectionEffect
local vignette: Frame

local STAR = 30 -- px
local cheerUntil, cardAt = 0, 0
local pressed = false -- they pressed it: wait for the server without asking again
local frozen = false
local freezeToken = 0
local heldEnemy: Model? = nil

----------------------------------------------------------------------------
-- Keys

type Cap = { face: GuiObject, hold: boolean, delay: number }
local caps: { Cap } = {}
-- Touch: rings and arrows over the game's own buttons, drawn here so that nothing covers them.
type Mark = { ring: Frame, button: GuiObject }
local marks: { Mark } = {}
local placeAt = 0
local keysFor = ""

local function clearKeys()
	table.clear(caps)
	for _, child in keyRow:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	for _, mark in marks do
		mark.ring:Destroy()
	end
	table.clear(marks)
end

-- One key cap, `w` px wide, with its lip under it.
local function cap(parent: Instance, text: string, w: number, hold: boolean, delay: number?): Frame
	local holder = K.box(parent, "Key")
	holder.Size = UDim2.fromOffset(w, 60)
	local lip = K.box(holder, "Lip", K.NAVY)
	K.at(lip, 0, 7, w, 52)
	K.corner(lip, 12)
	K.stroke(lip, K.NAVY, 4)
	local face = K.box(holder, "Face", K.WHITE)
	K.at(face, 0, 0, w, 50)
	K.corner(face, 12)
	K.stroke(face, K.NAVY, 4)
	local t = K.text(face, "Text", K.ROUND, if #text > 2 then 28 else 38, K.NAVY)
	t.Text = string.upper(text)
	table.insert(caps, { face = face, hold = hold, delay = delay or 0 })
	return holder
end

-- A mouse with the button to click lit up (1 left, 2 right).
local function mouse(parent: Instance, button: number)
	local holder = K.box(parent, "Mouse")
	holder.Size = UDim2.fromOffset(58, 78)
	local body = K.box(holder, "Body", K.WHITE)
	K.at(body, 0, 0, 58, 76)
	K.corner(body, 27)
	K.stroke(body, K.NAVY, 4)
	local lit = K.box(holder, "Lit", K.GREEN)
	K.at(lit, if button == 1 then 5 else 31, 5, 22, 30)
	K.corner(lit, 10)
	K.stroke(lit, K.NAVY, 3)
	local wheel = K.box(holder, "Wheel", K.NAVY)
	K.at(wheel, 26, 12, 6, 16)
	K.corner(wheel, 3)
	table.insert(caps, { face = lit, hold = false, delay = 0 })
end

local PAD: { [string]: Enum.KeyCode } = {
	Move = Enum.KeyCode.Thumbstick1, Jump = Enum.KeyCode.ButtonA, Swing = Enum.KeyCode.ButtonR2, Parry = Enum.KeyCode.ButtonL2,
	Dash = Enum.KeyCode.ButtonX, Skid = Enum.KeyCode.ButtonB,
}

-- Asking where a button is makes Roblox lay the screen out, so this runs a few times a second, not every frame.
local function placeMarks()
	placeAt = os.clock() + 0.3
	for _, mark in marks do
		local button = mark.button
		local centre = button.AbsolutePosition + button.AbsoluteSize / 2 - gui.AbsolutePosition
		local size = button.AbsoluteSize.X * 1.3
		mark.ring.Position = UDim2.fromOffset(centre.X, centre.Y)
		mark.ring.Size = UDim2.fromOffset(size, size)
	end
end

-- Light up one of the touch buttons: a ring round it, and an arrow bouncing down onto it (or up, for the thumbstick).
local function markButton(button: Instance?, up: boolean?)
	if not button or not button:IsA("GuiObject") then
		return
	end
	local ring = K.box(gui, "Mark")
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	K.corner(ring)
	K.stroke(ring, K.GREEN, 6)
	local pointer = K.text(ring, if up then "Up" else "Down", K.HEAVY, 44, K.GREEN, 4)
	pointer.Text = if up then "▲" else "▼"
	pointer.AnchorPoint = Vector2.new(0.5, 1)
	pointer.Size = UDim2.fromOffset(60, 44)
	table.insert(marks, { ring = ring, button = button })
	table.insert(caps, { face = pointer, hold = up == true, delay = 0 })
	placeMarks()
end

-- One of Roblox's own touch controls.
local function robloxControl(name: string): Instance?
	local touch = player:WaitForChild("PlayerGui"):FindFirstChild("TouchGui")
	return touch and touch:FindFirstChild(name, true)
end

-- The last card: what finishing earned.
local function drawCoins(coins: number)
	local row = K.box(keyRow, "Coins")
	row.AutomaticSize = Enum.AutomaticSize.X
	row.Size = UDim2.fromOffset(0, 64)
	Icons.image(row, "coin", 58, UDim2.fromOffset(0, 3))
	local amount = K.text(row, "Amount", K.ROUND, 60, K.GOLD, 5)
	amount.Text = "+" .. coins
	amount.AutomaticSize = Enum.AutomaticSize.X
	amount.Position, amount.Size = UDim2.fromOffset(68, 0), UDim2.fromOffset(0, 64)
end

local function drawKeys(say: Say)
	clearKeys()
	local coins = State.lesson and State.lesson.coins
	if type(coins) == "number" and coins > 0 then
		drawCoins(coins)
		return
	end
	local action = say.keys
	if not action then
		return
	end
	local hold = say.hold == true
	local device = Controls.device()
	if device == "Touch" then
		if action == "Move" then
			markButton(robloxControl("ThumbstickStart") or robloxControl("ThumbstickFrame"), true)
		elseif action == "Jump" then
			markButton(robloxControl("JumpButton"))
		else
			markButton(TouchControls.button(action))
		end
		return
	elseif device == "Gamepad" then
		local label = (Config.Controls.Labels :: any)[action]
		local image = UserInputService:GetImageForKeyCode(PAD[action])
		if image ~= "" then
			local holder = K.box(keyRow, "Pad")
			holder.Size = UDim2.fromOffset(76, 76)
			local im = Instance.new("ImageLabel")
			im.BackgroundTransparency = 1
			im.Image = image
			im.Size = UDim2.fromScale(1, 1)
			im.Parent = holder
			table.insert(caps, { face = im, hold = hold, delay = 0 })
		else
			cap(keyRow, if label then Controls.padName(label.Gamepad) else "STICK", if label then 64 else 110, hold)
		end
		return
	end
	if action == "Move" then
		-- W A S D as they sit on the keyboard, with the one that matters pressing itself.
		local pad = K.box(keyRow, "Move")
		pad.Size = UDim2.fromOffset(188, 124)
		for i, key in { { "W", 64, 0 }, { "A", 0, 62 }, { "S", 64, 62 }, { "D", 128, 62 } } do
			local holder = cap(pad, key[1] :: string, 58, true)
			holder.Position = UDim2.fromOffset(key[2] :: number, key[3] :: number)
			if i > 1 then
				caps[#caps] = nil
			else
				(caps[#caps].face :: Frame).BackgroundColor3 = K.GREEN
			end
		end
		return
	end
	local key = if action == "Jump" then "SPACE" else Controls.key(action)
	if key == "LMB" or key == "RMB" then
		mouse(keyRow, if key == "LMB" then 1 else 2)
	else
		cap(keyRow, key, if #key > 4 then 170 elseif #key > 1 then 92 else 62, hold)
	end
end

----------------------------------------------------------------------------
-- The card, the stars and the cheers

local function refresh()
	local lesson = State.lesson
	if not lesson then
		return
	end
	local say = SAY[lesson.step]
	local able = lesson.ready or say.far == nil
	words.Text = if able then say.text else say.far :: string
	words.TextColor3 = if lesson.frozen then P.DangerRed else P.WarmWhite
	words.TextSize = if lesson.frozen or lesson.step == TutorialRules.DONE then 70 else 52
	icon.Image = if say.icon then Icons.ids[say.icon] or "" else ""
	icon.Visible = say.icon ~= nil
	-- Rebuilt only when what it shows changes.
	local key = ("%s %s %s %s"):format(lesson.step, tostring(able and not pressed), Controls.device(), Controls.label("Swing"))
	if key ~= keysFor then
		keysFor = key
		if able and not pressed then
			drawKeys(say)
		else
			clearKeys()
		end
	end
	for i, star in starLabels do
		star.TextColor3 = if i < lesson.index then P.CoreGold else K.STEEL
	end
end

local function sayCheer(step: string)
	cheer.Text = SAY[step] and SAY[step].cheer or ""
	cheer.Visible = cheer.Text ~= ""
	cheer.TextTransparency = 0
	cheerScale.Scale = 0.3
	TweenService:Create(cheerScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = K.scaleFor(gui, 0.55, 1.3) }):Play()
	cheerUntil = os.clock() + G.CheerTime
	local index = table.find(TutorialRules.STEPS, step) or 1
	Fx.ui("QuestNotice", 1 + 0.04 * (index - 1)) -- a little higher each time
	local star = starLabels[index]
	if star then
		star.TextSize = STAR * 2
		TweenService:Create(star, TweenInfo.new(0.5, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), { TextSize = STAR }):Play()
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local camera = Workspace.CurrentCamera
	if root and root:IsA("BasePart") and camera and not ShieldFx.reducedMotion() then
		local look = camera.CFrame.LookVector
		Fx.confetti(root.Position + Vector3.new(look.X, 0, look.Z) * 9, G.Color, G.Confetti)
	end
end

----------------------------------------------------------------------------
-- The held swing

local function myRoot(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- Turn the view to the enemy, so nobody misses it by looking the other way.
local function lookAtEnemy(enemy: Model, token: number)
	local body, root, camera = enemy:FindFirstChild("HumanoidRootPart"), myRoot(), Workspace.CurrentCamera
	if not body or not body:IsA("BasePart") or not root or not camera then
		return
	end
	local from = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
	local to = (body.Position - root.Position) * Vector3.new(1, 0, 1)
	if from.Magnitude < 1e-3 or to.Magnitude < 1e-3 or from.Unit:Dot(to.Unit) > math.cos(math.rad(G.TurnOver)) then
		return -- in view already
	end
	local a, b = CFrame.lookAt(Vector3.zero, from), CFrame.lookAt(Vector3.zero, to)
	local t0 = os.clock()
	repeat
		local k = math.clamp((os.clock() - t0) / G.TurnTime, 0, 1)
		CameraController.face(a:Lerp(b, k * k * (3 - 2 * k)).LookVector)
		RunService.RenderStepped:Wait()
	until k >= 1 or token ~= freezeToken
end

local function setFrozen(on: boolean, enemy: Model?)
	if on == frozen then
		return
	end
	frozen = on
	freezeToken += 1
	local token = freezeToken
	local root = myRoot()
	if on then
		SkidClient.stop(true)
	end
	if root then
		root.Anchored = on -- our own body is ours to hold: at once, and until the server says go
		root.AssemblyLinearVelocity = Vector3.zero
	end
	local info = TweenInfo.new(if on then G.FreezeIn else G.FreezeOut)
	TweenService:Create(grey, info, { Saturation = if on then -0.85 else 0, Contrast = if on then 0.12 else 0 }):Play()
	vignette.Visible = on
	if on and enemy then
		heldEnemy = enemy
		Fx.ui("ShockwaveCharge", 0.6)
		task.spawn(lookAtEnemy, enemy, token)
		-- Let the hammer go up, then hold it there.
		task.delay(Config.Swing.WindupTime, function()
			if token == freezeToken then
				SwingAnim.hold(enemy, true)
			end
		end)
	elseif heldEnemy then
		SwingAnim.hold(heldEnemy, false)
		heldEnemy = nil
	end
end

----------------------------------------------------------------------------
-- Building it

-- A layer over the whole screen: under the top bar and round the notch too.
local function fullScreen(name: string, order: number): ScreenGui
	local g = Instance.new("ScreenGui")
	g.Name = name
	g.ResetOnSpawn = false
	g.ScreenInsets = Enum.ScreenInsets.None
	g.DisplayOrder = order
	g.Parent = player:WaitForChild("PlayerGui")
	return g
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "BR_Tutorial"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 45
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false

	-- The world stops: dark edges, so all that's left is the enemy and the button.
	vignette = K.box(fullScreen("BR_TutorialEdges", 44), "Vignette")
	vignette.Size = UDim2.fromScale(1, 1)
	vignette.Visible = false
	for _, e in { { 0, 0, 1, 0.24, 90 }, { 0, 0.76, 1, 0.24, 270 }, { 0, 0, 0.18, 1, 0 }, { 0.82, 0, 0.18, 1, 180 } } do
		local strip = K.box(vignette, "Edge", K.NAVY)
		strip.Position, strip.Size = UDim2.fromScale(e[1], e[2]), UDim2.fromScale(e[3], e[4])
		local fade = Instance.new("UIGradient")
		fade.Rotation = e[5]
		fade.Transparency = NumberSequence.new(0.35, 1)
		fade.Parent = strip
	end

	stars = K.box(gui, "Stars")
	stars.AnchorPoint = Vector2.new(0.5, 0)
	stars.Size = UDim2.fromOffset(#TutorialRules.STEPS * (STAR + 6), STAR + 10)
	starsScale = Instance.new("UIScale")
	starsScale.Parent = stars
	for i in TutorialRules.STEPS do
		local star = K.text(stars, "Star" .. i, K.ROUND, STAR, K.STEEL, 3)
		star.Text = "★"
		K.at(star, (i - 1) * (STAR + 6), 0, STAR + 6, STAR + 10)
		starLabels[i] = star
	end

	card = K.box(gui, "Card")
	card.AnchorPoint = Vector2.new(0.5, 1)
	card.AutomaticSize = Enum.AutomaticSize.XY
	cardScale = Instance.new("UIScale")
	cardScale.Parent = card
	local column = Instance.new("UIListLayout")
	column.HorizontalAlignment = Enum.HorizontalAlignment.Center
	column.SortOrder = Enum.SortOrder.LayoutOrder
	column.Padding = UDim.new(0, 8)
	column.Parent = card
	local top = K.box(card, "Say")
	top.LayoutOrder = 1
	top.AutomaticSize = Enum.AutomaticSize.X
	top.Size = UDim2.fromOffset(0, 72)
	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.VerticalAlignment = Enum.VerticalAlignment.Center
	row.SortOrder = Enum.SortOrder.LayoutOrder
	row.Padding = UDim.new(0, 12)
	row.Parent = top
	icon = Icons.image(top, "swing", 68)
	icon.LayoutOrder = 1
	words = K.text(top, "Words", K.ROUND, 52, P.WarmWhite, 5)
	words.LayoutOrder = 2
	words.AutomaticSize = Enum.AutomaticSize.X
	words.Size = UDim2.fromOffset(0, 72)
	keyRow = K.box(card, "Keys")
	keyRow.LayoutOrder = 2
	keyRow.AutomaticSize = Enum.AutomaticSize.XY

	cheer = K.text(gui, "Cheer", K.ROUND, 78, P.Green, 6)
	cheer.AnchorPoint = Vector2.new(0.5, 0.5)
	cheer.Position = UDim2.fromScale(0.5, 0.3)
	cheer.Size = UDim2.fromOffset(600, 90)
	cheer.Visible = false
	cheerScale = Instance.new("UIScale")
	cheerScale.Parent = cheer

	cover = K.box(fullScreen("BR_TutorialCover", 100), "Cover", Color3.new())
	cover.Size = UDim2.fromScale(1, 1)
	cover.BackgroundTransparency = 1

	grey = Instance.new("ColorCorrectionEffect")
	grey.Name = "BR_TutorialFreeze"
	grey.Parent = Lighting

	TutorialGuide.mount(gui)
	gui.Parent = player:WaitForChild("PlayerGui")
end

----------------------------------------------------------------------------
-- Following the server

local shownStep: string? = nil

local function onLesson()
	local lesson = State.lesson
	if not lesson then
		if shownStep then -- not gui.Enabled: an open menu hides it, and the body must still be let go
			setFrozen(false, nil)
			clearKeys()
			TutorialGuide.point(nil)
			keysFor, shownStep = "", nil
			cheer.Visible = false
			-- Back in the lobby: come out of the dark there.
			card.Visible, stars.Visible = false, false
			TweenService:Create(cover, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
			task.delay(0.6, function()
				if not State.lesson then
					gui.Enabled = false
				end
			end)
		end
		return
	end
	if not gui then
		build()
	end
	local now = os.clock()
	if shownStep == nil then
		gui.Enabled = true -- a menu that was open closes by itself (MenuUi, on entering practice)
		card.Visible, stars.Visible = true, true
		cover.BackgroundTransparency = 0
		TweenService:Create(cover, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
	end
	if type(lesson.praise) == "string" then
		sayCheer(lesson.praise)
	end
	if lesson.step ~= shownStep then
		shownStep = lesson.step
		pressed = false
		cardAt = if lesson.step == TutorialRules.DONE then now + G.DoneAfter elseif lesson.praise then now + G.CheerTime * 0.8 else now
		if lesson.step == TutorialRules.DONE then
			Fx.ui("BigClaim")
			task.delay(Config.Tutorial.DoneTime - 0.5, function()
				if State.lesson and State.lesson.step == TutorialRules.DONE then
					TweenService:Create(cover, TweenInfo.new(0.4), { BackgroundTransparency = 0 }):Play()
				end
			end)
		end
	end
	local enemy = if typeof(lesson.enemy) == "Instance" and lesson.enemy:IsA("Model") then lesson.enemy else nil
	setFrozen(lesson.frozen == true, enemy)
	local at = if typeof(lesson.target) == "Vector3" then lesson.target else nil
	if lesson.step == TutorialRules.DONE then
		TutorialGuide.point(nil)
	else
		TutorialGuide.point({
			at = at,
			model = enemy,
			path = if enemy then at else nil,
			spot = at ~= nil and lesson.step ~= "grab" and enemy == nil, -- the bomb has its own ring
			danger = lesson.frozen,
		})
	end
	refresh()
end

local function step()
	local lesson = State.lesson
	if not lesson or not gui then
		return
	end
	local now = os.clock()
	TutorialGuide.step(Config.Tutorial.Origin.Y) -- the lanes' floor

	local size = Screen.size(gui)
	ChatClear.place(gui, stars, starsScale, stars.Size.X.Offset, 8)
	-- The card pops in under the middle of the screen, clear of the ability tiles. While time stands still it's bigger.
	local fit = math.min(K.scaleFor(gui, 0.55, 1.3), size.X / 640)
	local pop = math.clamp((now - cardAt) / 0.25, 0, 1)
	card.Visible = now >= cardAt and not State.menuOpen
	cardScale.Scale = fit * (if frozen then 1.25 else 1) * (0.6 + 0.4 * (1 - (1 - pop) ^ 3))
	card.Position = UDim2.fromScale(0.5, if Controls.touch() then 0.76 else 0.79) -- touch: over the row of buttons

	if cheer.Visible then
		local left = cheerUntil - now
		if left <= 0 then
			cheer.Visible = false
		else
			cheer.TextTransparency = math.clamp(1 - left / 0.25, 0, 1)
		end
	end

	if #marks > 0 and now >= placeAt then
		placeMarks()
	end
	-- The keys press themselves: a tap every so often, or a long hold.
	local still = ShieldFx.reducedMotion()
	for _, c in caps do
		local t = (now * (if c.hold then G.HoldRate else G.TapRate) + c.delay) % 1
		local down = if still then false elseif c.hold then t < 0.7 else t < 0.3
		local face = c.face
		if face.Name == "Down" then
			face.Position = UDim2.new(0.5, 0, 0, if down then 6 else -8)
		elseif face.Name == "Up" then
			face.Position = UDim2.fromScale(0.5, 1 - 0.9 * math.min(t / 0.7, 1)) -- push the stick up
		elseif face.Name == "Lit" then
			face.BackgroundTransparency = if down then 0 else 0.65
		else
			face.Position = UDim2.fromOffset(0, if down then 7 else 0)
		end
	end
end

function Tutorial.start()
	State.changed.Event:Connect(function(kind: string, action: any)
		if kind == "lesson" then
			onLesson()
		elseif kind == "binds" then
			keysFor = ""
			refresh()
		elseif kind == "answered" and State.lesson and action == TutorialRules.ACTION[State.lesson.step] and frozen then
			pressed = true -- the server's go is on its way
			refresh()
		end
	end)
	Controls.onChanged(refresh)
	RunService.RenderStepped:Connect(step)
	if State.lesson then
		onLesson()
	end
end

return Tutorial
