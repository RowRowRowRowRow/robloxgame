--!strict
-- Name tags over every player, and over bots in play (the server tags each body in play with BR_Side / BR_Color /
-- BR_Name, Combatant.attach), with the player's level badge in front of the name (LevelBadge; BR_Level on the
-- Player, set by server/Progress). In play they are team-coloured, teammates' show through walls so you can find
-- your team, and enemies' only in plain sight. In the lobby they are neutral warm white, and you see your own.
-- Roblox's own overhead names are hidden on tagged bodies.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local LevelBadge = require(script.Parent.LevelBadge)
local ShieldFx = require(script.Parent.ShieldFx)
local State = require(script.Parent.State)

local Palette = Config.Palette
local player = Players.LocalPlayer

local Nameplates = {}

local MOVE_WITHIN = 70 -- studs from the camera: badges further away stand still
local FULL_WITHIN = 22 -- full size this near the camera, then smaller with distance so a crowd's tags don't pile up...
local SMALLEST, SMALLEST_IN_PLAY = 0.55, 0.8 -- ...down to this

-- `humanoid`/`display`: the Roblox overhead name hidden while our plate shows, restored on remove.
type Plate = {
	gui: BillboardGui, scale: UIScale, label: TextLabel, badge: typeof(LevelBadge.new(nil :: any)), head: BasePart, owner: Player?,
	humanoid: Humanoid?, display: Enum.HumanoidDisplayDistanceType?,
}
local plates: { [Model]: Plate } = {}

local function build(model: Model): Plate?
	local head = model:FindFirstChild("Head") :: BasePart?
	if not head then
		return nil
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "BR_Nameplate"
	gui.Size = UDim2.fromOffset(380, 48)
	gui.StudsOffset = Vector3.new(0, 2.4, 0)
	gui.MaxDistance = 140
	gui.LightInfluence = 0
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Adornee = head
	local holder = Instance.new("Frame")
	holder.Name = "Holder"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint, holder.Position = Vector2.new(0.5, 1), UDim2.fromScale(0.5, 1) -- shrink toward the head
	holder.Size = UDim2.fromScale(1, 1)
	holder.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.HorizontalAlignment = Enum.HorizontalAlignment.Center
	row.VerticalAlignment = Enum.VerticalAlignment.Center
	row.SortOrder = Enum.SortOrder.LayoutOrder
	row.Padding = UDim.new(0, 7)
	row.Parent = holder
	local badge = LevelBadge.new(holder)
	badge.root.LayoutOrder = 1
	local label = Instance.new("TextLabel")
	label.Name = "PlayerName"
	label.LayoutOrder = 2
	label.BackgroundTransparency = 1
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromOffset(0, LevelBadge.HEIGHT)
	label.Font = Enum.Font.GothamBlack
	label.TextSize = 18
	label.Parent = holder
	local stroke = Instance.new("UIStroke")
	stroke.Color = Palette.Gunmetal
	stroke.Thickness = 2
	stroke.Parent = label
	gui.Parent = head
	return { gui = gui, scale = scale, label = label, badge = badge, head = head, owner = nil, humanoid = nil, display = nil }
end

local function refresh(model: Model, plate: Plate)
	-- Looked up here, not once: either can replicate after the head and the tag.
	local owner = plate.owner or Players:GetPlayerFromCharacter(model)
	plate.owner = owner
	if not plate.humanoid then
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if humanoid then
			plate.humanoid, plate.display = humanoid, humanoid.DisplayDistanceType
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
	end
	local name = model:GetAttribute("BR_Name")
	local side = model:GetAttribute("BR_Side")
	local color = model:GetAttribute("BR_Color")
	plate.label.Text = if typeof(name) == "string" then name elseif owner then owner.DisplayName else model.Name
	local inPlay = State.inMatch() or State.inPractice()
	local mine = State.mySide()
	local ally = inPlay and mine ~= nil and side == mine
	plate.gui.Enabled = owner ~= player or not inPlay
	plate.label.TextColor3 = if inPlay and typeof(color) == "Color3" then color:Lerp(Palette.WarmWhite, 0.15) else Palette.WarmWhite
	plate.gui.AlwaysOnTop = ally -- find your team through walls
	plate.label.TextTransparency = if ally or not inPlay then 0 else 0.1
	local level = if owner then owner:GetAttribute("BR_Level") else nil
	LevelBadge.set(plate.badge, if typeof(level) == "number" then level else 0, side ~= nil)
end

local function add(model: Instance?)
	if not model or not model:IsA("Model") or not model.Parent or plates[model] then
		return
	end
	local plate = build(model)
	if plate then
		plates[model] = plate
		refresh(model, plate)
	end
end

local function remove(model: Model)
	local plate = plates[model]
	if plate then
		plate.gui:Destroy()
		if plate.humanoid and plate.display and plate.humanoid.Parent then
			plate.humanoid.DisplayDistanceType = plate.display
		end
		plates[model] = nil
	end
end

function Nameplates.start()
	CollectionService:GetInstanceAddedSignal("BR_Combatant"):Connect(add)
	-- Out of play a player keeps the plate (as in the lobby); a bot's goes.
	CollectionService:GetInstanceRemovedSignal("BR_Combatant"):Connect(function(model)
		local plate = plates[model :: Model]
		if plate and not plate.owner then
			remove(model :: Model)
		end
	end)
	-- New bodies, sides, colours and levels: a few looks a second is plenty.
	local acc = 0.25
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.25 then
			return
		end
		acc = 0
		for _, m in CollectionService:GetTagged("BR_Combatant") do
			add(m) -- also a body whose head hadn't loaded when it was tagged
		end
		for _, p in Players:GetPlayers() do
			add(p.Character)
		end
		for model, plate in plates do
			if not model.Parent or not plate.gui.Parent then
				remove(model)
			else
				refresh(model, plate)
			end
		end
	end)
	RunService.RenderStepped:Connect(function()
		local now, still = os.clock(), ShieldFx.reducedMotion()
		local camera = workspace.CurrentCamera
		local from = if camera then camera.CFrame.Position else Vector3.zero
		local smallest = if State.inMatch() or State.inPractice() then SMALLEST_IN_PLAY else SMALLEST
		for _, plate in plates do
			if plate.gui.Enabled then
				local distance = (plate.head.Position - from).Magnitude
				plate.scale.Scale = math.clamp(math.floor(FULL_WITHIN / math.max(distance, 1) * 20 + 0.5) / 20, smallest, 1)
				LevelBadge.step(plate.badge, now, still or distance > MOVE_WITHIN)
			end
		end
	end)
end

return Nameplates
