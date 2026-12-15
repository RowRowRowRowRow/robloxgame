--!strict
-- Team-coloured name tags over every combatant (players and bots; the server tags each body with
-- BR_Side / BR_Color / BR_Name, Combatant.attach). Teammates' tags show through walls so you can
-- find your team; enemies' only in plain sight. In the lobby every tag is neutral warm white.
-- Roblox's own overhead names are hidden on tagged bodies.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local State = require(script.Parent.State)

local Palette = Config.Palette
local player = Players.LocalPlayer

local Nameplates = {}

-- `humanoid`/`display`: the Roblox overhead name hidden while our plate shows, restored on remove.
type Plate = { gui: BillboardGui, label: TextLabel, stroke: UIStroke, humanoid: Humanoid?, display: Enum.HumanoidDisplayDistanceType? }
local plates: { [Model]: Plate } = {}

local function build(model: Model): Plate?
	local head = model:FindFirstChild("Head") :: BasePart?
	if not head then
		return nil
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "BR_Nameplate"
	gui.Size = UDim2.fromOffset(160, 26)
	gui.StudsOffset = Vector3.new(0, 2.4, 0)
	gui.MaxDistance = 140
	gui.LightInfluence = 0
	gui.Adornee = head
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color = Palette.Gunmetal
	stroke.Thickness = 2
	stroke.Parent = label
	gui.Parent = head
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local display = if humanoid then humanoid.DisplayDistanceType else nil
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	return { gui = gui, label = label, stroke = stroke, humanoid = humanoid, display = display }
end

local function refresh(model: Model, plate: Plate)
	plate.gui.Enabled = not State.uiHidden
	local name = model:GetAttribute("BR_Name")
	local side = model:GetAttribute("BR_Side")
	local color = model:GetAttribute("BR_Color")
	plate.label.Text = if typeof(name) == "string" then name else model.Name
	local inPlay = State.inMatch() or State.inPractice()
	local mine = State.mySide()
	local ally = inPlay and mine ~= nil and side == mine
	plate.label.TextColor3 = if inPlay and typeof(color) == "Color3" then color:Lerp(Palette.WarmWhite, 0.15) else Palette.WarmWhite
	plate.gui.AlwaysOnTop = ally -- find your team through walls
	plate.label.TextTransparency = if ally or not inPlay then 0 else 0.1
end

local function add(model: Instance)
	if not model:IsA("Model") or model == player.Character or plates[model] then
		return
	end
	local plate = build(model)
	if plate then
		plates[model] = plate
		refresh(model, plate)
	end
end

local function remove(model: Instance)
	local plate = plates[model :: Model]
	if plate then
		plate.gui:Destroy()
		-- Out of play (back in the lobby): bring back the normal overhead name.
		if plate.humanoid and plate.display and plate.humanoid.Parent then
			plate.humanoid.DisplayDistanceType = plate.display
		end
		plates[model :: Model] = nil
	end
end

function Nameplates.start()
	CollectionService:GetInstanceAddedSignal("BR_Combatant"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("BR_Combatant"):Connect(remove)
	for _, m in CollectionService:GetTagged("BR_Combatant") do
		add(m)
	end
	-- Sides and colours change between matches and practice; a few refreshes a second is plenty.
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.25 then
			return
		end
		acc = 0
		for _, m in CollectionService:GetTagged("BR_Combatant") do
			if not plates[m :: Model] then
				add(m) -- a body whose head hadn't loaded when it was tagged
			end
		end
		for model, plate in plates do
			if not model.Parent or not plate.gui.Parent then
				remove(model)
			else
				refresh(model, plate)
			end
		end
	end)
end

return Nameplates
