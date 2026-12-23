--!strict
-- Name tags over every player, and over bots in play (the server tags each body in play with BR_Side / BR_Color /
-- BR_Name, Combatant.attach), with the player's level badge in front of the name (LevelBadge; BR_Level on the
-- Player, set by server/Progress; on the body for a bot, so its tag looks like anyone's). In play they are
-- team-coloured, teammates' show through walls so you can find your team, and enemies' only in plain sight. In the
-- lobby they are neutral warm white, you see your own, and the owner and admins have a tag above their name
-- (Config.RoleStyles; BR_Role on the Player, set by server/Admin).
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
local ROW, TALL = 48, 100 -- px: the level and name along the bottom of the plate, and the whole plate with room for a role tag
local ROLE_TALL = 28

-- `humanoid`/`display`: the Roblox overhead name hidden while our plate shows, restored on remove.
type Plate = {
	gui: BillboardGui, scale: UIScale, label: TextLabel, badge: typeof(LevelBadge.new(nil :: any)), role: typeof(LevelBadge.new(nil :: any)),
	head: BasePart, owner: Player?,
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
	gui.Size = UDim2.fromOffset(380, TALL)
	gui.StudsOffset = Vector3.new(0, 2.4, 0)
	gui.SizeOffset = Vector2.new(0, (TALL - ROW) / 2 / TALL) -- the row, not the whole plate, is centred on that point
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
	local role = LevelBadge.new(holder, ROLE_TALL)
	role.root.Name = "Role"
	role.root.AnchorPoint = Vector2.new(0.5, 1)
	local row = Instance.new("Frame")
	row.Name = "Row"
	row.BackgroundTransparency = 1
	row.AnchorPoint, row.Position = Vector2.new(0.5, 1), UDim2.fromScale(0.5, 1)
	row.Size = UDim2.new(1, 0, 0, ROW)
	row.Parent = holder
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 7)
	layout.Parent = row
	local badge = LevelBadge.new(row)
	badge.root.LayoutOrder = 1
	local label = Instance.new("TextLabel")
	label.Name = "PlayerName"
	label.LayoutOrder = 2
	label.BackgroundTransparency = 1
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromOffset(0, LevelBadge.HEIGHT)
	label.Font = Enum.Font.GothamBlack
	label.TextSize = 18
	label.Parent = row
	local stroke = Instance.new("UIStroke")
	stroke.Color = Palette.Gunmetal
	stroke.Thickness = 2
	stroke.Parent = label
	gui.Parent = head
	return { gui = gui, scale = scale, label = label, badge = badge, role = role, head = head, owner = nil, humanoid = nil, display = nil }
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
	local level = if owner then owner:GetAttribute("BR_Level") else model:GetAttribute("BR_Level")
	LevelBadge.set(plate.badge, if typeof(level) == "number" then level else 0, side ~= nil)
	-- Lobby only: not for someone in play, nor on your screen while you are.
	local role = if owner and side == nil and not inPlay then owner:GetAttribute("BR_Role") else nil
	local style = if role then (Config.RoleStyles :: any)[role] else nil
	LevelBadge.show(plate.role, style, if style then style.name else "", false)
	local crown = plate.badge.style ~= nil and plate.badge.style.crown -- the level badge's own: leave room for it
	plate.role.root.Position = UDim2.new(0.5, 0, 1, (if crown then -4 else 4) - ROW)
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
	-- New bodies, sides, colours and levels: a few looks a second is plenty, and one as you go in or out of play.
	local acc, wasIn = 0.25, false
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		local inPlay = State.inMatch() or State.inPractice()
		if acc < 0.25 and inPlay == wasIn then
			return
		end
		acc, wasIn = 0, inPlay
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
				LevelBadge.step(plate.role, now, still or distance > MOVE_WITHIN)
			end
		end
	end)
end

return Nameplates
