--!strict
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Art = require(script.Parent.ArtTemplates)
local Avatar = require(script.Parent.FeaturedCodexAvatar)
local Page = require(script.Parent.FeaturedCodexPage)
local K = require(script.Parent.CoreKit)
local State = require(script.Parent.State)
local Progress = require(script.Parent.ProgressUi)
local F = Config.Progress.Featured
local S = F.Codex
local item = (Config.Progress.Items :: any)[F.Item]
local pink = Config.HammerSkins.TileFx.Exclusive.Colors[1]
local mint = Config.Palette.Mint
local player = Players.LocalPlayer
local origin = Config.Halls.Lobby.origin
local base = CFrame.lookAt(origin + F.At, origin + F.Face)
local Stand = {}

local function words(parent: Instance, value: string, color: Color3, outline: number?): TextLabel
	local t = K.text(parent, "Caption", K.HEAVY, 20, color, outline)
	t.TextScaled, t.TextWrapped, t.Text = true, false, value
	return t
end

local function sign(part: Part, value: string, color: Color3): TextLabel
	local face = Instance.new("SurfaceGui")
	face.Face = Enum.NormalId.Front
	face.LightInfluence = 0
	face.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	face.PixelsPerStud = 70
	face.Parent = part
	local t = words(face, value, color)
	t.Position, t.Size = UDim2.fromScale(0.04, 0.06), UDim2.fromScale(0.92, 0.88)
	return t
end

local function build()
	local stand = Instance.new("Model")
	stand.Name = "RinkShowcase"
	local function part(name: string, size: Vector3, pose: CFrame, color: Color3, lit: boolean?): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame = name, size, base * pose
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
		p.Color, p.Parent = color, stand
		return p
	end
	local v, cf = Vector3.new, CFrame.new
	local function disc(diameter: number, y: number, h: number, color: Color3, lit: boolean?): Part
		local p = part("Puck", v(h, diameter, diameter), cf(0, y, 0) * CFrame.Angles(0, 0, math.pi / 2), color, lit)
		p.Shape = Enum.PartType.Cylinder
		return p
	end
	disc(6.4, 0.16, 0.32, K.NAVY)
	disc(6.1, 0.36, 0.08, mint, true)
	disc(6, 0.6, 0.4, K.GUN)
	disc(6.2, 0.85, 0.1, pink, true)
	local deck = disc(5.9, (S.Deck + 0.9) / 2, S.Deck - 0.9, K.STEEL)
	for i = 0, 11 do
		part("Index", v(0.32, 0.03, 0.45), CFrame.Angles(0, i * math.pi / 6, 0) * cf(0, S.Deck, 2.56), K.WHITE)
	end
	local title = Instance.new("BillboardGui")
	title.Size = UDim2.fromScale(8.4, 2.25)
	title.StudsOffsetWorldSpace = v(0, S.TitleHeight - deck.Size.X / 2 - 0.9, 0)
	title.LightInfluence, title.Parent = 0, deck
	local name = words(title, string.upper(item.name), K.WHITE, 3)
	name.Size = UDim2.fromScale(1, 0.58)
	local badge = K.box(title, "New", pink)
	badge.Position, badge.Size, badge.Rotation = UDim2.fromScale(0.34, 0.61), UDim2.fromScale(0.32, 0.35), -6
	K.corner(badge, 4)
	K.stroke(badge, K.NAVY, 2)
	words(badge, "NEW!", K.NAVY)

	-- A physical hammer sits proud of the backboard, inside a double illuminated bezel.
	local x = S.BoardX
	part("Foot", v(4, 0.28, 2), cf(x, 0.14, 0), K.NAVY)
	for _, side in { -1, 1 } do
		part("Post", v(0.32, 2, 0.36), cf(x + side, 1, 0), K.STEEL)
		part("Strip", v(0.09, 1.4, 0.04), cf(x + side, 1, -0.2), mint, true)
	end
	part("Frame", v(4.5, 5.4, 0.5), cf(x, 4.2, 0), K.NAVY)
	part("Edge", v(4.25, 5.15, 0.09), cf(x, 4.2, -0.28), pink, true)
	part("Ice", v(4.08, 5, 0.1), cf(x, 4.2, -0.36), K.CARD)
	sign(part("Header", v(3.8, 0.8, 0.25), cf(x, 6.52, -0.5), pink), "NEW ITEM", K.NAVY)
	sign(part("Tier", v(3.9, 0.66, 0.14), cf(x, 2.16, -0.48), K.NAVY), string.upper(item.rarity), pink)
	local angle = cf(0, 1.18, -3) * CFrame.Angles(math.rad(26), 0, 0)
	part("Console", v(3.68, 1.25, 1.35), cf(0, 0.63, -2.95), K.NAVY)
	part("Rim", v(3.86, 1.3, 0.33), angle, K.GUN)
	local buy = part("Buy", v(3.56, 1.02, 0.12), angle * cf(0, 0, -0.22), K.GREEN)
	local label = sign(buy, "BUY", K.NAVY)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText, prompt.ObjectText = "View & try", item.name
	prompt.MaxActivationDistance, prompt.RequiresLineOfSight = F.Prompt, false
	prompt.KeyboardKeyCode, prompt.GamepadKeyCode = Enum.KeyCode.E, Enum.KeyCode.ButtonX
	prompt.Parent = buy
	return stand, prompt, label
end

function Stand.start()
	local stand, prompt, label = build()
	local open = Page.start()
	prompt.Triggered:Connect(function()
		if prompt.Enabled then
			prompt.Enabled = false
			open()
		end
	end)
	local copy: Model? = nil
	local display: Model? = nil
	local last: Model? = nil
	local artWatch: RBXScriptConnection? = nil
	local artDirty = false
	local dirty = true
	local watchers: { RBXScriptConnection } = {}
	local function clear()
		for _, connection in watchers do
			connection:Disconnect()
		end
		table.clear(watchers)
		if copy then
			copy:Destroy()
			copy = nil
		end
	end
	local function watch(character: Model)
		local function changed(d: Instance)
			if d:IsA("Accessory") or d:IsA("BasePart") or d:IsA("Clothing") or d:IsA("BodyColors")
				or d:IsA("Decal") or d:IsA("SpecialMesh") then
				dirty = true
			end
		end
		table.insert(watchers, character.DescendantAdded:Connect(changed))
		table.insert(watchers, character.DescendantRemoving:Connect(changed))
		for _, child in character:GetChildren() do
			if child:IsA("Clothing") or child:IsA("BodyColors") or child:IsA("ShirtGraphic") then
				table.insert(watchers, child.Changed:Connect(function()
					dirty = true
				end))
			elseif child:IsA("BasePart") then
				table.insert(watchers, child:GetPropertyChangedSignal("Size"):Connect(function()
					dirty = true
				end))
			end
		end
	end
	local function check()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not character or not root or not root:IsA("BasePart") or State.inMatch() or State.inPractice()
			or (root.Position - base.Position).Magnitude > S.Range then
			if stand.Parent then
				clear()
				stand.Parent = nil
			end
			return
		end
		if not stand.Parent then
			stand.Parent = workspace
		end
		prompt.Enabled = not State.menuOpen and not State.overlayOpen
		local snap = Progress.state
		label.Text = if snap and snap.owned[F.Item] then "OWNED" else "BUY"
		local source = Art.get(Art.hammer(F.Item))
		if source and not source:FindFirstChild("Head", true) then
			source = nil
		end
		if not display or source ~= last or artDirty then
			if artWatch then
				artWatch:Disconnect()
				artWatch = nil
			end
			if source then
				artWatch = source.DescendantAdded:Connect(function()
					artDirty = true
				end)
			end
			if display then
				display:Destroy()
			end
			display = Avatar.hammer(source, 3.45)
			display:PivotTo(base * CFrame.new(S.BoardX, 4.25, -1.1) * CFrame.Angles(0, 0, -0.73) * CFrame.Angles(0, 1.15, 0))
			display.Parent = stand
			last, artDirty, dirty = source, false, true
		end
		if dirty or not copy then
			clear()
			copy = Avatar.build(character, stand, base * CFrame.new(0, S.Deck, 0), source)
			if copy then
				watch(character)
			end
			dirty = false
		end
	end
	player.CharacterAdded:Connect(function()
		dirty = true
	end)
	player.CharacterRemoving:Connect(clear)
	task.spawn(function()
		while true do
			check()
			task.wait(S.CheckSeconds)
		end
	end)
end

return Stand
