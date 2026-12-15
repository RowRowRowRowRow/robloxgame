--!strict
-- The bomb carrier's shield (Config.Bomb.ShieldHits; server Combatant._setShield): a shimmering shell
-- round a shielded carrier while its body has the BR_Shield attribute, and a burst of shards with a
-- clang when a hammer breaks it. Your own shell is drawn only in third person (it would fill a
-- first-person view); your toast says when it's gone.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local State = require(script.Parent.State)
local Fx = require(script.Parent.Fx)
local CameraController = require(script.Parent.CameraController)

local S = Config.ShieldFx
local player = Players.LocalPlayer
local ShieldFx = {}

local shells: { [Model]: Part } = {}

local function shellPart(color: Color3): Part
	local p = Instance.new("Part")
	p.Name = "CarrierShield"
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.one * S.Size
	p.Material = Enum.Material.ForceField
	p.Color = color
	p.Transparency = S.Transparency
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.CastShadow = false
	p.Parent = Workspace
	return p
end

local function drop(model: Model)
	local p = shells[model]
	if p then
		p:Destroy()
		shells[model] = nil
	end
end

-- The shell swells and fades as it breaks, with a few shards.
local function shatter(position: Vector3)
	local p = shellPart(S.BreakColor)
	p.Material = Enum.Material.Neon
	p.Transparency = 0.6
	p.CFrame = CFrame.new(position)
	local shards = Instance.new("ParticleEmitter")
	shards.Enabled = false
	shards.Color = ColorSequence.new(S.BreakColor, S.Color)
	shards.LightEmission = 1
	shards.Size = NumberSequence.new(S.ShardSize, 0)
	shards.Lifetime = S.ShardLife
	shards.Speed = S.ShardSpeed
	shards.SpreadAngle = Vector2.new(180, 180)
	shards.Parent = p
	shards:Emit(if player:GetAttribute("LowSpec") then S.ShardsLow else S.Shards)
	TweenService:Create(p, TweenInfo.new(S.BreakTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.one * S.Size * S.BreakGrow,
		Transparency = 1,
	}):Play()
	task.delay(math.max(S.BreakTime, S.ShardLife.Max), function()
		p:Destroy()
	end)
end

function ShieldFx.start()
	Net.event("Fx_Cue").OnClientEvent:Connect(function(kind: string, position: Vector3, extra: any)
		if kind ~= "shieldHit" or typeof(position) ~= "Vector3" or type(extra) ~= "table" then
			return
		end
		local mine = player.Character ~= nil and extra.model == player.Character
		if not (mine and CameraController.isFirstPersonActive()) then
			shatter(position)
		end
		if mine or (player.Character ~= nil and extra.attacker == player.Character) then
			Fx.ui("Parry", S.BreakPitch)
		end
		if mine then
			table.insert(State.notifications, { text = "SHIELD BROKEN! The next hit knocks you out", at = os.clock() })
			State.changed:Fire("notify")
		end
	end)
	RunService.RenderStepped:Connect(function()
		for _, model in CollectionService:GetTagged("BombCarrier") do
			if model:IsA("Model") and model:GetAttribute("BR_Shield") and not shells[model] then
				shells[model] = shellPart(S.Color)
			end
		end
		for model, p in shells do
			local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root or not model:IsDescendantOf(Workspace) or not model:GetAttribute("BR_Shield") then
				drop(model)
			else
				local hidden = model == player.Character and CameraController.isFirstPersonActive()
				p.Transparency = if hidden then 1 else S.Transparency
				p.CFrame = root.CFrame
			end
		end
	end)
end

return ShieldFx
