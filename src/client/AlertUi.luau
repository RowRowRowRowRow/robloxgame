--!strict
-- An admin's announcement: a clean plate at the top middle of the screen, over everything else, for
-- Config.Admin.AnnounceHold seconds. From this server's admins, or the owner to every server (server/Admin).
-- The text has already been through Roblox's filter on the server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local ChatClear = require(script.Parent.ChatClear)
local K = require(script.Parent.CoreKit)
local Fx = require(script.Parent.Fx)
local ShieldFx = require(script.Parent.ShieldFx)
local State = require(script.Parent.State)

local WIDTH = 540
local EDGE = 5 -- room around the plate for its outline, inside the fading group
local ONE_LINE = 40 -- characters that fit on one line; longer messages get a taller plate
local TOP = 10
local TOP_BUSY = 84 -- design px: clear of the score and timer in a match, and of the intermission plate
local MAX_WAITING = 5 -- this server's; one to every server always gets its turn

local AlertUi = {}

type Alert = { text: string, global: boolean }

function AlertUi.start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "BombRushAlert"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 90 -- over the menus: it is short, and rare
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = playerGui
	local root = K.box(gui, "Alert")
	root.AnchorPoint = Vector2.new(0.5, 0)

	local function show(alert: Alert)
		local textHeight = if (utf8.len(alert.text) or #alert.text) > ONE_LINE then 50 else 28
		local height = 34 + textHeight + 12
		root.Size = UDim2.fromOffset(WIDTH, height + 2 * EDGE + K.LIP)
		root:ClearAllChildren()
		local scale = Instance.new("UIScale")
		scale.Parent = root
		local group = Instance.new("CanvasGroup")
		group.BackgroundTransparency = 1
		group.Size = UDim2.fromScale(1, 1)
		group.Parent = root
		local face = K.panel(group, "Plate", EDGE, EDGE, WIDTH - 2 * EDGE, height, K.GUN, 14, 5).face
		local color = if alert.global then K.GOLD else K.BLUE
		local title = K.text(face, "Title", K.HEAVY, 13, color)
		K.at(title, 0, 11, WIDTH - 2 * EDGE, 18)
		title.Text = if alert.global then "GLOBAL ANNOUNCEMENT" else "ANNOUNCEMENT"
		local message = K.text(face, "Message", K.BOLD, 20, K.WHITE)
		K.at(message, 20, 32, WIDTH - 2 * EDGE - 40, textHeight)
		message.TextWrapped = true
		message.TextScaled = true
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 20
		limit.Parent = message
		message.Text = alert.text

		local function place()
			local vote = State.vote
			local busy = State.inMatch() or (vote ~= nil and vote.active == true)
			ChatClear.place(gui, root, scale, WIDTH, if busy then TOP_BUSY * K.scaleFor(gui) else TOP)
		end
		place()
		gui.Enabled = true
		Fx.ui("QuestNotice")
		local slide = if ShieldFx.reducedMotion() then 0 else -24
		group.GroupTransparency, group.Position = 1, UDim2.fromOffset(0, slide)
		TweenService:Create(group, TweenInfo.new(0.3, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
			GroupTransparency = 0, Position = UDim2.new(),
		}):Play()
		local ends = os.clock() + Config.Admin.AnnounceHold
		while os.clock() < ends do
			task.wait(0.25)
			place() -- a match may start, or the chat open, while it is up
		end
		local leave = TweenService:Create(group, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			GroupTransparency = 1, Position = UDim2.fromOffset(0, slide),
		})
		leave:Play()
		leave.Completed:Wait()
		gui.Enabled = false
	end

	-- One at a time, in the order they came.
	local waiting: { Alert } = {}
	local showing = false
	Net.event("Alert").OnClientEvent:Connect(function(text: string, global: boolean)
		if #waiting >= MAX_WAITING and not global then
			return
		end
		table.insert(waiting, { text = text, global = global })
		if showing then
			return
		end
		showing = true
		while #waiting > 0 do
			show(table.remove(waiting, 1) :: Alert)
		end
		showing = false
	end)
end

return AlertUi
