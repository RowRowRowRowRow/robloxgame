--!strict
-- The one-time popup that asks a new player, in the lobby, whether they want the tutorial. server/Tutorial opens it and
-- takes one answer. Both buttons are the same size, and closing it any other way (menu key, B) is a skip.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Controls = require(script.Parent.Controls)
local Fx = require(script.Parent.Fx)
local K = require(script.Parent.CoreKit)
local Screen = require(script.Parent.Screen)
local ShieldFx = require(script.Parent.ShieldFx)
local State = require(script.Parent.State)

local W, H = 460, 278
local AnswerRemote = Net.event("Tutorial_Answer")

local TutorialOffer = {}

local gui: ScreenGui? = nil
local loop: RBXScriptConnection? = nil
local device: RBXScriptConnection? = nil

local function close()
	if loop then
		loop:Disconnect()
		loop = nil
	end
	if device then
		device:Disconnect()
		device = nil
	end
	local g = gui
	if g then
		gui = nil
		local selected = GuiService.SelectedObject
		if selected and selected:IsDescendantOf(g) then
			GuiService.SelectedObject = nil
		end
		g:Destroy()
		State.menuOpen = State.overlayOpen -- a panel under it keeps the cursor
	end
end

local function answer(yes: boolean)
	if gui then
		AnswerRemote:FireServer(if yes then "yes" else "no")
		close()
	end
end

local function line(parent: Instance, text: string, font: Font, size: number, color: Color3, y: number)
	local t = K.text(parent, "Text", font, size, color)
	t.Text = text
	K.at(t, 20, y, W - 40, size + 8)
end

local function button(parent: Instance, name: string, text: string, color: Color3, x: number, yes: boolean): TextButton
	local plate = K.plate(parent, name, x, H - 74, 204, 52, color)
	local t = K.text(plate.face, "Text", K.HEAVY, 20, K.NAVY)
	t.Text = text
	local hit = K.hit(plate.face, "Hit")
	hit.Activated:Connect(function()
		answer(yes)
	end)
	return hit
end

local function open()
	local g = Instance.new("ScreenGui")
	g.Name = "BR_TutorialOffer"
	g.ResetOnSpawn, g.IgnoreGuiInset = false, true
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.DisplayOrder = 70 -- over the menus (60) and the top bar (61)
	gui = g
	State.menuOpen = true -- frees the mouse and stops combat input

	local back = Instance.new("TextButton") -- keeps clicks off the menus underneath
	back.Name, back.Text, back.AutoButtonColor, back.Selectable = "Backdrop", "", false, false
	back.BackgroundColor3, back.BackgroundTransparency, back.BorderSizePixel = K.NAVY, 0.45, 0
	back.Size = UDim2.fromScale(1, 1)
	back.Parent = g

	local panel = K.panel(g, "Panel", 0, 0, W, H, K.GUN, 14, 12)
	panel.root.AnchorPoint, panel.root.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	K.keepSelection(panel.root)
	line(panel.face, "NEW HERE?", K.HEAVY, 34, K.WHITE, 24)
	line(panel.face, "Learn the moves in about a minute.", K.BOLD, 18, K.WHITE, 72)
	local prize = K.box(panel.face, "Prize", K.NAVY)
	K.at(prize, W / 2 - 105, 112, 210, 66)
	K.corner(prize, 12)
	K.icon(prize, "coin", 52, UDim2.fromOffset(20, 7))
	local amount = K.text(prize, "Amount", K.ROUND, 44, K.GOLD)
	amount.Text = "+" .. Config.Progress.TutorialCoins
	K.at(amount, 76, 0, 122, 66)
	local yes = button(panel.face, "Yes", "PLAY TUTORIAL", K.GREEN, 20, true)
	button(panel.face, "No", "SKIP", K.WHITE, W - 224, false)

	local scale = Instance.new("UIScale")
	scale.Parent = panel.root
	g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local function fit(): number
		local s = Screen.size(g)
		return math.min(K.scaleFor(g, 0.85, 1.35), (s.X - 16) / W, (s.Y - 16) / (H + K.LIP))
	end
	scale.Scale = fit()
	if not ShieldFx.reducedMotion() then
		scale.Scale *= 0.7
		TweenService:Create(scale, TweenInfo.new(Config.TutorialGuide.OfferPop, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = fit() }):Play()
	end
	g:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		scale.Scale = fit()
	end)
	AnswerRemote:FireServer("shown")
	Fx.ui("QuestNotice")
	local function focus()
		if gui == g then
			GuiService.SelectedObject = if Controls.gamepad() then yes else nil
		end
	end
	focus()
	device = Controls.onChanged(function()
		task.defer(focus) -- after the menu's own go at it (MenuUi)
	end)
end

function TutorialOffer.start()
	Net.event("Tutorial_Offer").OnClientEvent:Connect(function(show: boolean)
		close()
		if show ~= true then
			return
		end
		loop = RunService.RenderStepped:Connect(function()
			if not gui then
				if not State.menuOpen and not State.overlayOpen then -- not over a panel they already opened
					open()
				end
			elseif not State.menuOpen then
				answer(false) -- the menu key or B closed it
			end
		end)
	end)
end

return TutorialOffer
