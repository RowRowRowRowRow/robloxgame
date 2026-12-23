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

-- Text that fills its box, up to `px` tall. Wrapped, because TextScaled only shrinks unwrapped text to the box's
-- height: a long line ran out of its sides.
local function fit(parent: Instance, name: string, value: string, color: Color3, px: number, outline: number?): TextLabel
	local t = K.text(parent, name, K.HEAVY, px, color, outline)
	t.TextScaled, t.TextWrapped, t.Text = true, true, value
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = px
	cap.Parent = t
	return t
end

-- The scoreboard across the crossbar (Config.Progress.Featured.Codex.Banner): a navy panel with a glowing
-- pink edge, the item's name big on the left over an EXCLUSIVE tag, and the price (or OWNED) in a pill.
-- Returns the price label (the stand's check() sets its text and the pill's colour).
local function banner(part: Part): TextLabel
	local B = S.Banner
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.LightInfluence, gui.Brightness = Enum.NormalId.Front, 0, B.Brightness
	gui.SizingMode, gui.PixelsPerStud = Enum.SurfaceGuiSizingMode.PixelsPerStud, B.Pixels
	gui.MaxDistance = B.Range
	gui.Parent = part
	local w, h = part.Size.X * B.Pixels, part.Size.Y * B.Pixels
	local panel = K.box(gui, "Panel", K.NAVY, 0)
	panel.Size = UDim2.fromScale(1, 1)
	K.corner(panel, math.floor(h * 0.22))
	local edge = Instance.new("UIStroke")
	edge.ApplyStrokeMode, edge.Color, edge.Thickness = Enum.ApplyStrokeMode.Border, pink, math.floor(h * 0.05)
	edge.Parent = panel
	-- (No UIGradient: on a SurfaceGui it hid the panel's text.) A lighter top band instead.
	local band = K.box(panel, "Band", K.NAVY:Lerp(pink, 0.16), 0)
	band.Size = UDim2.fromScale(1, 0.5)
	K.corner(band, math.floor(h * 0.22))
	local name = fit(panel, "Name", string.upper(item.name), K.WHITE, math.floor(h * 0.5), 4)
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.Position, name.Size = UDim2.fromScale(0.045, 0.1), UDim2.fromScale(0.58, 0.56)
	local tag = fit(panel, "Tag", "EXCLUSIVE HAMMER", pink, math.floor(h * 0.2))
	tag.TextXAlignment = Enum.TextXAlignment.Left
	tag.Position, tag.Size = UDim2.fromScale(0.048, 0.66), UDim2.fromScale(0.4, 0.22)
	local pill = K.box(panel, "Pill", pink, 0)
	pill.AnchorPoint = Vector2.new(1, 0.5)
	pill.Position, pill.Size = UDim2.fromScale(0.965, 0.5), UDim2.fromOffset(math.floor(w * 0.3), math.floor(h * 0.62))
	K.corner(pill, math.floor(h * 0.31))
	local ring = Instance.new("UIStroke")
	ring.ApplyStrokeMode, ring.Color, ring.Thickness = Enum.ApplyStrokeMode.Border, K.WHITE, math.floor(h * 0.025)
	ring.Parent = pill
	local price = fit(pill, "Price", "", K.NAVY, math.floor(h * 0.4))
	price.Position, price.Size = UDim2.fromScale(0.08, 0.12), UDim2.fromScale(0.84, 0.76)
	return price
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
	local title = mount("Title", v(2.25, 8.95, -1.16), 0.1)
	local price = mount("Price", v(-3.4, 8.95, -1.16), 0.1)
	local B = S.Banner
	local face = part("Banner", v(B.Size.X, B.Size.Y, 0.04),
		CFrame.new((title.Position + price.Position) / 2) * base.Rotation * cf(0, B.Lift, -B.Out), K.NAVY)
	face.Transparency = 1
	local label = banner(face)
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
			local top = d
			while top.Parent and top.Parent ~= character do
				top = top.Parent
			end
			if top:IsA("Model") or top:IsA("Tool") or top:IsA("Folder") then
				return -- not copied (Avatar.build): don't restart the show for it
			end
			-- Joints and named attachments (HatAttachment, NeckRigAttachment...) can arrive after the limbs they hold.
			local holds = d:IsA("Motor6D") or d:IsA("AnimationConstraint")
				or (d:IsA("Attachment") and d.Name ~= "Attachment" and d.Name:match("Attachment$") ~= nil)
			if holds or d:IsA("Accessory") or d:IsA("BasePart") or d:IsA("Clothing") or d:IsA("BodyColors")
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
		local own = snap ~= nil and snap.owned[F.Item] == true
		label.Text = if own then "OWNED" else offer()
		local pill = label.Parent
		if pill and pill:IsA("Frame") then
			pill.BackgroundColor3 = if own then Config.Palette.Mint else pink
		end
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
