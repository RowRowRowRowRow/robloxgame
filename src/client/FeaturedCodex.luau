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
local replicated = game:GetService("ReplicatedStorage")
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
	t.TextSize = math.floor(part.Size.Y * face.PixelsPerStud * 0.5) -- if TextScaled is ever off, still readable
	return t
end

-- loadDecor clears PrimaryPart, which normally gates Art.get for handheld art.
local function template(): Model?
	local model = Art.get("FeaturedCodex")
	if not model then
		local folder = replicated:FindFirstChild("ArtAssets")
		local decor = folder and folder:FindFirstChild("FeaturedCodex")
		if not decor or not decor:IsA("Model") then
			return nil
		end
		model = decor
	end
	for _, name in { "Avatar", "Prompt", "Title", "Price" } do
		local anchor = model:FindFirstChild("Anchor" .. name .. "__void", true)
		if not anchor or not anchor:IsA("BasePart") then
			return nil
		end
	end
	return model
end

local function build(source: Model?)
	local stand = if source then source:Clone() else Instance.new("Model")
	stand.Name = "RinkShowcase"
	local v, cf = Vector3.new, CFrame.new
	local function part(name: string, size: Vector3, pose: CFrame, color: Color3): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame = name, size, pose
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Material, p.Color, p.Parent = Enum.Material.SmoothPlastic, color, stand
		return p
	end
	if source then
		-- Decor vertices are already relative to the floor origin.
		if not stand.PrimaryPart then
			stand.WorldPivot = CFrame.identity
		end
		stand:PivotTo(base * CFrame.Angles(0, Config.Art.Featured.Codex.turn, 0))
	else
		-- Code-built goal while the asset is missing or still replicating.
		part("Ice", v(13, S.Deck, 8), base * cf(0, S.Deck / 2, 0), K.STEEL)
		for _, side in { -1, 1 } do
			part("Post", v(0.7, 8, 0.7), base * cf(side * 5, 4, 0), pink)
			part("Tape", v(0.74, 0.4, 0.74), base * cf(side * 5, 3, 0), K.WHITE)
		end
		part("Score", v(12, 2, 2), base * cf(0, 8.95, 0), K.NAVY)
	end
	local function mount(name: string, fallback: Vector3, width: number): Part
		local anchor = stand:FindFirstChild("Anchor" .. name .. "__void", true)
		local position = base:PointToWorldSpace(fallback)
		if anchor and anchor:IsA("BasePart") then
			position = anchor.Position
			anchor.Transparency, anchor.CastShadow = 1, false
		end
		-- Mesh axes depend on import. Align the SurfaceGui face with spawn.
		local p = part(name, v(width, 1.36, 0.04), CFrame.new(position) * base.Rotation, K.NAVY)
		p.Transparency = 1
		return p
	end
	sign(mount("Title", v(2.25, 8.95, -1.16), 6.5), string.upper(item.name), K.WHITE)
	local label = sign(mount("Price", v(-3.4, 8.95, -1.16), 4.1), "", pink)
	local at = mount("Avatar", v(0, S.Deck, -1.45), 0.1).CFrame
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText, prompt.ObjectText = "View & try", item.name
	prompt.MaxActivationDistance, prompt.RequiresLineOfSight = F.Prompt, false
	prompt.KeyboardKeyCode, prompt.GamepadKeyCode = Enum.KeyCode.E, Enum.KeyCode.ButtonX
	prompt.Parent = mount("Prompt", v(0, 2.3, -3.65), 0.1)
	return stand, prompt, label, at
end

function Stand.start()
	local current = template()
	local stand, prompt, label, at = build(current)
	local open, offer = Page.start()
	local function bind()
		prompt.Triggered:Connect(function()
			if prompt.Enabled then
				prompt.Enabled = false
				open()
			end
		end)
	end
	bind()
	local copy: Model? = nil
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
		local model = template()
		if model ~= current then
			clear()
			stand:Destroy()
			current = model
			stand, prompt, label, at = build(model)
			bind()
		end
		if not stand.Parent then
			stand.Parent = workspace
		end
		prompt.Enabled = not State.menuOpen and not State.overlayOpen
		local snap = Progress.state
		label.Text = if snap and snap.owned[F.Item] then "OWNED" else offer()
		local source = Art.get(Art.hammer(F.Item))
		if source and not source:FindFirstChild("Head", true) then
			source = nil
		end
		if source ~= last or artDirty then
			if artWatch then
				artWatch:Disconnect()
				artWatch = nil
			end
			if source then
				artWatch = source.DescendantAdded:Connect(function()
					artDirty = true
				end)
			end
			last, artDirty, dirty = source, false, true
		end
		if dirty or not copy then
			clear()
			copy = Avatar.build(character, stand, at, source)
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
