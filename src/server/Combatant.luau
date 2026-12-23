--!strict
-- One interface over human players and bots so match/combat code never branches on "who".

local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local HammerModel = require(Shared.HammerModel)
local ArtAssets = require(script.Parent.ArtAssets)
local Progress = require(script.Parent.Progress)
local Gear = require(script.Parent.Gear)
local AntiCheatRules = require(Shared.Rules.AntiCheatRules)
local Net = require(Shared.Net)
local Knockback = require(Shared.Knockback)
local CombatRules = require(Shared.Rules.CombatRules)
local PressSurface = require(Shared.PressSurface)
local MovementRules = require(Shared.Rules.MovementRules)

-- Collision groups: live characters are "Characters"; knocked-out bodies become "Ragdoll", which
-- still lands on the map but never touches a live character (a corpse can't shove the carrier).
local CHARACTERS, RAGDOLL = "Characters", "Ragdoll"
for _, group in { CHARACTERS, RAGDOLL } do
	if not PhysicsService:IsCollisionGroupRegistered(group) then
		PhysicsService:RegisterCollisionGroup(group)
	end
end
PhysicsService:CollisionGroupSetCollidable(RAGDOLL, CHARACTERS, false)

local skidRayParams = RaycastParams.new()
skidRayParams.FilterType = Enum.RaycastFilterType.Exclude
skidRayParams.RespectCanCollide = true
skidRayParams.CollisionGroup = CHARACTERS -- corpses on the floor don't count as ground

local KnockbackRemote = Net.event("Knockback")
local CooldownRemote = Net.event("Cooldown")

local Combatant = {}
Combatant.__index = Combatant

export type Combatant = typeof(setmetatable(
	{} :: {
		id: string,
		name: string,
		level: number?, -- a bot's, for its name tag (a player's is BR_Level on the Player)
		player: Player?,
		model: Model?,
		humanoid: Humanoid?,
		root: BasePart?,
		side: string,
		color: Color3,
		cooldowns: CombatRules.Cooldowns,
		parryUntil: number,
		parryPending: boolean, -- a parry window is open and hasn't blocked anything yet
		parryRefunded: boolean, -- this parry window already refunded the Parry cooldown
		parryLockUntil: number, -- missed-parry lockout: no swing, parry or dash
		parrySlowUntil: number, -- missed-parry slow
		stunnedUntil: number,
		movementExemptUntil: number, -- ignore forced movement for AFK tracking
		acImpulses: { AntiCheatRules.Impulse },
		acFramePos: Vector3?, -- per-frame anti-cheat: last position seen and when it last changed
		acFrameT: number,
		acShift: Vector3, -- server-made hops since the last sampled anti-cheat check
		swingResolveAt: number, -- a swing is winding up and resolves at this server time (0 = none)
		swingDir: Vector3, -- aim locked at the swing press (horizontal)
		swingPitch: number?, -- its pitch (a player's hammer swing only; nil: no vertical check)
		swingKind: string, -- "hammer" (lethal swing) or "bash" (the carrier's Bomb Bash)
		swingFrom: Vector3?, -- a bash's lunge, start and end (set at the press): it resolves along it
		swingOrigin: Vector3?,
		slamRadius: number, -- this slam's radius (set at the press, from speed)
		resetCountedFor: Model?, -- a body whose death outside Match.eliminate (Roblox Reset) was counted
		recoveryUntil: number, -- whiff recovery: slowed, no actions
		dashInvulnUntil: number,
		dashUntil: number, -- the dash is over (the later of its invulnerability and its movement)
		skidStartedAt: number, -- start or last continued landing
		skidJumpAt: number, -- when the current slide-jump was accepted
		skidEndedAt: number, -- when the last skid ended (momentum for a swing just after it)
		dashEndPos: Vector3?, -- where the last dash ends (a momentum lunge after it starts there)
		parryBufferedUntil: number, -- a parry pressed just too early is retried until this (Combat.step)
		pendingAbility: { kind: string, at: number, dir: Vector3, to: Vector3? }?, -- a dash-slot ability waiting out its wind-up (Combat)
		skidAir: boolean, -- waiting for a slide-jump landing
		endedSkidAirUntil: number, -- deadline for checking for ground after an airborne skid ends
		wallKickAt: number, -- when the last wall kick was accepted
		kickAirUntil: number, -- airborne from a wall kick until this (or until the server sees ground)
		motion: { { t: number, pos: Vector3 } }, -- recent server-seen positions (recentSpeed)
		skidUntil: number, -- a skid is active until this server time (0 = not skidding); Match enforces expiry
		spawnProtectUntil: number,
		knockedOut: boolean, -- since kill(); cleared when a new body is attached
		limbWatch: RBXScriptConnection?, -- a player's body: dresses it again if a limb is swapped (_dressPlayer)
		shieldHits: number, -- hammer hits the carrier's shield still takes (Config.Bomb.ShieldHits)
		shieldGraceUntil: number, -- safe for a moment after the shield breaks
		shieldSlowUntil: number, -- staggered (slower) after the shield breaks
		bashedBy: { by: any, at: number }?, -- the last Bomb Bash that landed on this life (assist credit)
		-- From other players' abilities (server/Abilities)
		trail: { { t: number, pos: any } }, -- where they were lately (Rewind)
		rootedUntil: number, -- caught in a snare: can't move or use the dash slot, can still swing and parry
		chainedUntil: number, -- on a tether: no skid
		slowUntil: number, -- slowed to slowTo of walking speed
		slowTo: number,
		holdingUntil: number, -- has someone on a tether: walks at its HolderSpeed, no skid
		hammerBackAt: number, -- thrown hammer: hidden until this (0 = in hand)
		carrying: boolean, -- drives the carrier highlight; Match keeps it in sync with the bomb
		afkIdle: number, -- seconds of live play without moving or acting (players only)
		afkLastPos: Vector3?,
		afkWarned: boolean,
		afkSentKickAt: number, -- last kick time sent with the warning (re-sent when pauses move it)
	},
	Combatant
))

function Combatant.new(id: string, name: string, player: Player?, side: string, color: Color3): Combatant
	return setmetatable({
		id = id,
		name = name,
		level = nil :: number?,
		player = player,
		model = nil :: Model?,
		humanoid = nil :: Humanoid?,
		root = nil :: BasePart?,
		side = side,
		color = color,
		cooldowns = CombatRules.Cooldowns.new(),
		parryUntil = 0,
		parryPending = false,
		parryRefunded = false,
		parryLockUntil = 0,
		parrySlowUntil = 0,
		stunnedUntil = 0,
		movementExemptUntil = 0,
		acImpulses = {},
		acFramePos = nil,
		acFrameT = 0,
		acShift = Vector3.zero,
		swingResolveAt = 0,
		swingDir = Vector3.new(0, 0, -1),
		swingPitch = nil,
		swingKind = "hammer",
		swingFrom = nil,
		swingOrigin = nil,
		slamRadius = 0,
		resetCountedFor = nil,
		recoveryUntil = 0,
		dashInvulnUntil = 0,
		dashUntil = 0,
		skidUntil = 0,
		skidStartedAt = 0,
		skidJumpAt = 0,
		skidEndedAt = 0,
		dashEndPos = nil,
		parryBufferedUntil = 0,
		pendingAbility = nil,
		skidAir = false,
		endedSkidAirUntil = 0,
		wallKickAt = 0,
		kickAirUntil = 0,
		motion = {},
		spawnProtectUntil = 0,
		knockedOut = false,
		limbWatch = nil :: RBXScriptConnection?,
		shieldHits = 0,
		shieldGraceUntil = 0,
		shieldSlowUntil = 0,
		bashedBy = nil,
		trail = {},
		rootedUntil = 0,
		chainedUntil = 0,
		slowUntil = 0,
		slowTo = 1,
		holdingUntil = 0,
		hammerBackAt = 0,
		carrying = false,
		afkIdle = 0,
		afkLastPos = nil,
		afkWarned = false,
		afkSentKickAt = 0,
	}, Combatant)
end

local function mountHammer(model: Model, sideColor: Color3, skin: string): Model?
	local hand = model:FindFirstChild("RightHand") or model:FindFirstChild("Right Arm")
	if not hand or not hand:IsA("BasePart") or model:FindFirstChild("Hammer") then
		return nil
	end
	-- The art-sprint hammer (ArtAssets) painted in the owner's side colour; without it, the code-built
	-- one (HammerModel) with matching accent strips. Both: "Handle" is the shaft along +Y,
	-- "Head" the head, striking face -Z.
	local hammer: Model, handle: BasePart
	local art = ArtAssets.clone(ArtAssets.hammer(skin))
	if art and art.PrimaryPart then
		ArtAssets.tint(art, sideColor)
		hammer, handle = art, art.PrimaryPart :: BasePart
		hammer.Name = "Hammer"
		for _, p in hammer:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored = false
			end
		end
	else
		local length = Config.Hammer.HandleLength * Config.Hammer.Scale
		local built = HammerModel.build(length, Config.Hammer.Thickness, sideColor)
		hammer, handle = built.model, built.handle
	end
	-- Held in both hands (SwingAnim), the right hand HoldFromEnd above the bottom of the shaft.
	hammer:PivotTo((hand :: BasePart).CFrame * Config.Hammer.Grip * CFrame.new(0, Config.hammerHandleShift(), 0))
	for _, part in hammer:GetDescendants() do
		if part:IsA("BasePart") and part ~= handle then
			local rigPart = part:GetAttribute("BR_RigPart")
			if type(rigPart) == "string" and not rigPart:match("^head_") and not rigPart:match("^shaft_") then
				-- A Legendary or Exclusive hammer's moving parts: clients move them through these welds (client/HammerMotion).
				local w = Instance.new("Weld")
				w.Name = "BR_RigWeld"
				w.C0 = handle.CFrame:ToObjectSpace(part.CFrame)
				w.Part0, w.Part1 = handle, part
				w.Parent = part
			else
				local w = Instance.new("WeldConstraint")
				w.Part0, w.Part1 = handle, part
				w.Parent = part
			end
		end
	end
	local w = Instance.new("Weld")
	w.Name = "BR_GripWeld" -- some hammers roll in the hand on a swing (client/HammerMotion)
	w.C0 = (hand :: BasePart).CFrame:ToObjectSpace(handle.CFrame)
	w.Part0, w.Part1 = hand :: BasePart, handle
	w.Parent = handle
	hammer:SetAttribute("BR_HammerSkin", skin)
	hammer:AddTag("Hammer") -- clients pose every hammer holder (SwingAnim)
	if model:HasTag("BombCarrier") or model:GetAttribute("BR_HammerThrown") then
		for _, p in hammer:GetDescendants() do
			if p:IsA("BasePart") then
				p.Transparency = 1 -- as _styleHammer: the carrier's is hidden, and one that's thrown
			end
		end
	end
	hammer.Parent = model
	return hammer
end

local function buildHammer(model: Model, sideColor: Color3, player: Player?)
	local skin = Progress.skin(player)
	local hammer = mountHammer(model, sideColor, skin)
	if not hammer then
		return
	end
	-- Progress has no equip signal. Read its in-memory value off the match loop.
	task.spawn(function()
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		while hammer.Parent == model do
			task.wait(Config.HammerSkins.RefreshSeconds)
			if hammer.Parent ~= model or not model.Parent or (humanoid and humanoid.Health <= 0) then
				break
			end
			local id = Progress.skin(player)
			if id ~= skin then
				local swap = ArtAssets.hammer(id) ~= ArtAssets.hammer(skin)
				skin = id
				if swap then -- a skin with its own model
					hammer:Destroy()
					local new = mountHammer(model, sideColor, id)
					if not new then
						break
					end
					hammer = new
				else
					hammer:SetAttribute("BR_HammerSkin", id)
				end
			end
		end
	end)
end

-- The hammer and the armour, fitted to and welded on the limbs `model` has right now, replacing any it wore.
local function dress(self: Combatant, model: Model)
	for _, child in model:GetChildren() do
		if child.Name == "Hammer" then
			if child:HasTag("Hammer") then
				child:Destroy()
			else
				child.Name = "HammerItem" -- an avatar item by that name: everything that looks for "Hammer" means ours
			end
		end
	end
	buildHammer(model, self.color, self.player)
	Gear.dress(model, self.color) -- the armour, in the side colour (players and bots alike)
end

function Combatant._unwatchLimbs(self: Combatant)
	if self.limbWatch then
		self.limbWatch:Disconnect()
		self.limbWatch = nil
	end
end

-- A player's new body arrives with stand-in limbs. Right after CharacterAdded, Roblox swaps in the avatar's own (all
-- of them for a bundle body, the head for a custom one), scales them and puts the body in the world. What was welded
-- to the stand-ins fell through the floor and was gone some 3 seconds later: no hammer, no armour. So a body that
-- isn't in the world yet is dressed once it is, and any body again if a limb is swapped later.
function Combatant._dressPlayer(self: Combatant, model: Model)
	local queued = false
	local watch: RBXScriptConnection
	local function queue()
		if queued then
			return
		end
		queued = true
		task.defer(function() -- all the limbs are swapped in one go: once, after the last
			queued = false
			if self.limbWatch == watch and model.Parent and not self.knockedOut then
				dress(self, model)
			end
		end)
	end
	watch = model.ChildAdded:Connect(function(child)
		if child:IsA("BasePart") then
			queue()
		end
	end)
	self.limbWatch = watch
	if model.Parent then
		dress(self, model)
	else
		model.AncestryChanged:Once(queue)
	end
end

-- Bind (or re-bind after respawn) the physical character.
function Combatant.attach(self: Combatant, model: Model)
	table.clear(self.motion) -- a new body or a teleport isn't movement (recentSpeed, the slam radius)
	table.clear(self.trail)
	self.model = model
	self.knockedOut = false
	self.humanoid = model:FindFirstChildOfClass("Humanoid")
	self.root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	self.acFramePos = nil -- new body: the per-frame anti-cheat starts fresh
	self.acShift = Vector3.zero
	table.clear(self.acImpulses)
	-- For the clients' team-coloured name tags (client/Nameplates).
	model:SetAttribute("BR_Side", self.side)
	model:SetAttribute("BR_Color", self.color)
	model:SetAttribute("BR_Name", self.name)
	model:SetAttribute("BR_Level", self.level)
	CollectionService:AddTag(model, "BR_Combatant")
	if self.humanoid then
		self.humanoid.BreakJointsOnDeath = false -- the K.O. ragdoll keeps the body in one piece
		self.humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff -- no overhead bars
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CollisionGroup = CHARACTERS
		end
	end
	model.DescendantAdded:Connect(function(part)
		if part:IsA("BasePart") and part.CollisionGroup ~= RAGDOLL then
			part.CollisionGroup = CHARACTERS
		end
	end)
	self:_unwatchLimbs()
	if self.player then
		self:_dressPlayer(model)
	else
		dress(self, model) -- a bot's body is finished, and dressed before it enters the world (Bots.giveBody)
	end

	if not model:FindFirstChild("SideHighlight") then
		local h = Instance.new("Highlight")
		h.Name = "SideHighlight"
		h.Parent = model
	end
	self:_styleHighlight()
end

-- Side colour normally; while carrying the bomb, a bright see-through-walls glow in the side's own
-- colour with an electric-gold rim (the client adds the crackling arcs, BombVisuals).
function Combatant._styleHighlight(self: Combatant)
	local model = self.model
	local highlight = model and model:FindFirstChild("SideHighlight") :: Highlight?
	if not highlight then
		return
	end
	if self.carrying then
		highlight.FillColor = self.color:Lerp(Color3.new(1, 1, 1), Config.Highlight.CarrierFillLighten)
		highlight.OutlineColor = Config.Highlight.CarrierOutline
		highlight.FillTransparency = Config.Highlight.CarrierFillTransparency
		highlight.OutlineTransparency = 0
		highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	else
		highlight.FillColor = self.color
		highlight.OutlineColor = self.color
		highlight.FillTransparency = Config.Highlight.SideFillTransparency
		highlight.OutlineTransparency = 0
		highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	end
end

-- The carrier holds the bomb in the hammer hand, so the hammer is hidden while they carry.
-- The `BombCarrier` tag tells clients to hold the arm up in a carry pose (SwingAnim).
function Combatant._styleHammer(self: Combatant)
	local model = self.model
	if not model then
		return
	end
	if self.carrying then
		model:AddTag("BombCarrier")
	else
		model:RemoveTag("BombCarrier")
	end
	model:SetAttribute("BR_HammerThrown", if self.hammerBackAt > 0 then true else nil) -- the owner's first-person hands (client/ViewModel)
	local hammer = model:FindFirstChild("Hammer")
	if not hammer then
		return
	end
	for _, part in hammer:GetDescendants() do
		if part:IsA("BasePart") then
			part.Transparency = if self.carrying or self.hammerBackAt > 0 then 1 else 0
		end
	end
end

function Combatant.setCarrying(self: Combatant, carrying: boolean)
	if self.carrying ~= carrying then
		self.carrying = carrying
		self:_setShield(if carrying then Config.Bomb.ShieldHits else 0)
		self.shieldGraceUntil = 0 -- the grace and the slow belong to the carry: losing the bomb ends them
		self.shieldSlowUntil = 0
		self:_styleHighlight()
		self:_styleHammer()
	end
end

-- The hammer left the hand (Hammer Throw) until `backAt`.
function Combatant.throwHammer(self: Combatant, backAt: number)
	self.hammerBackAt = backAt
	self:_styleHammer()
end

-- A throw that hit comes back at `backAt`, sooner than a miss: in the hand, and free to swing.
function Combatant.returnHammer(self: Combatant, now: number, backAt: number)
	if backAt >= self.hammerBackAt then
		return -- already back in the hand (a respawn), or due sooner
	end
	self.cooldowns:release("Swing", self.hammerBackAt, backAt)
	self.hammerBackAt = backAt
	self:sendCooldown("Swing", now)
end

function Combatant.updateHammer(self: Combatant, now: number)
	if self.hammerBackAt > 0 and now >= self.hammerBackAt then
		self.hammerBackAt = 0
		self:_styleHammer()
	end
end

-- Undo attach's marks on the character when it leaves play (match over, removed, left practice):
-- the highlight, hammer, armour, carry tag, and the BR_Combatant tag and BR_Side/BR_Color/BR_Name that
-- clients read for nameplates and targeting (left behind, a lobby player kept a stale side tag).
function Combatant.detachVisuals(self: Combatant)
	self:_unwatchLimbs()
	local model = self.model
	if model then
		local hl = model:FindFirstChild("SideHighlight")
		if hl then
			hl:Destroy()
		end
		local hammer = model:FindFirstChild("Hammer")
		if hammer then
			hammer:Destroy()
		end
		Gear.strip(model)
		model:RemoveTag("BombCarrier")
		model:SetAttribute("BR_HammerThrown", nil) -- still out: left on, it hid the hammer in the next match too
		CollectionService:RemoveTag(model, "BR_Combatant")
		model:SetAttribute("BR_Side", nil)
		model:SetAttribute("BR_Color", nil)
		model:SetAttribute("BR_Name", nil)
	end
end

-- Alive and in play. `knockedOut` matters: Roblox's default Health script keeps regenerating a dead
-- humanoid, so about a second after a K.O. its Health is above 0 again (the goal reset then took a
-- knocked-out player for alive and teleported the body instead of respawning them).
function Combatant.isValid(self: Combatant): boolean
	local root, humanoid = self.root, self.humanoid
	return not self.knockedOut and root ~= nil and root.Parent ~= nil and humanoid ~= nil and humanoid.Health > 0
		and humanoid:GetState() ~= Enum.HumanoidStateType.Dead -- a death outside kill() (same regen issue)
end

function Combatant.position(self: Combatant): Vector3?
	return if self.root then self.root.Position else nil
end

function Combatant.isStunned(self: Combatant, now: number): boolean
	return now < self.stunnedUntil
end

function Combatant.isParrying(self: Combatant, now: number): boolean
	return now <= self.parryUntil
end

function Combatant.isWindingUp(self: Combatant): boolean
	return self.swingResolveAt > 0
end

function Combatant.isSkidding(self: Combatant, now: number): boolean
	return now < self.skidUntil
end

function Combatant.startGroundSkid(self: Combatant, now: number, isCarrier: boolean)
	local cfg = Config.Skid
	local duration = if isCarrier then cfg.CarrierMaxDuration else cfg.MaxDuration
	self.skidUntil = now + duration + cfg.ServerGrace
	self.skidStartedAt = now
	self.skidAir = false
end

function Combatant.continueSkid(self: Combatant, now: number, isCarrier: boolean, phase: string): boolean
	if not self:isSkidding(now) then
		return false
	end
	if phase == "land" then
		if not self.skidAir then
			return false
		end
		self:startGroundSkid(now, isCarrier)
		return true
	end
	local cfg = Config.Skid
	local cooldown = if isCarrier then cfg.CarrierJumpCooldown else cfg.JumpCooldown
	if self.skidAir or now - self.skidStartedAt < cooldown - cfg.JumpLatencySlack then
		return false
	end
	self.skidAir = true
	self.skidJumpAt = now
	self.skidUntil = math.max(self.skidUntil, now + cfg.MaxAirTime)
	return true
end

local function isAboveSkidGround(self: Combatant): boolean
	local root, humanoid, model = self.root, self.humanoid, self.model
	if not root or not humanoid or not model then
		return false
	end
	local cfg = Config.Skid
	local standingHeight = humanoid.HipHeight + root.Size.Y / 2
	skidRayParams.FilterDescendantsInstances = { model }
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -(standingHeight + cfg.AirborneHeight), 0), PressSurface.params(root.Position) or skidRayParams)
	return MovementRules.airborne(if hit then hit.Distance - standingHeight else nil, cfg)
end

function Combatant.clearSkid(self: Combatant, now: number?)
	-- A skid can leave a deck without a jump message. Preserve the air
	-- restriction on release until the server sees the landing.
	local root = self.root
	if now and (self.skidAir or (self.skidUntil > 0 and root and PressSurface.params(root.Position) and isAboveSkidGround(self))) then
		self.endedSkidAirUntil = now + Config.Skid.MaxAirTime
	end
	if now and self.skidUntil > 0 then
		self.skidEndedAt = now
	end
	self.skidUntil = 0
	self.skidStartedAt = 0
	self.skidAir = false
end

-- Poll after release so touching down clears the deadline even without a combat input.
function Combatant.updateEndedSkidAir(self: Combatant, now: number): boolean
	if self.endedSkidAirUntil > now and isAboveSkidGround(self) then
		return true
	end
	self.endedSkidAirUntil = 0
	return false
end

function Combatant.isSlideAirborne(self: Combatant, now: number): boolean
	return self:updateEndedSkidAir(now)
		or (self:isSkidding(now) and (self.skidAir or isAboveSkidGround(self)))
end

-- Airborne enough for a slam: the server sees them off the ground, or the slide-jump was accepted
-- moments ago (Combat.SlamJumpGrace covers the lag before the jump shows on the server). Unlike
-- isSlideAirborne, a stale jump flag on a grounded skid doesn't count.
-- Polled every frame (Match and Practice updates): a wall kick's airtime ends when the server sees
-- them on the ground (after Config.WallKick.JumpGrace, so its lagging view of the takeoff doesn't
-- count) or after Config.WallKick.AirTime. Until then parry, dash and bash wait, and no second kick.
function Combatant.updateKickAir(self: Combatant, now: number)
	if self.kickAirUntil <= 0 then
		return
	end
	if now >= self.kickAirUntil
		or (now - self.wallKickAt > Config.WallKick.JumpGrace and not isAboveSkidGround(self))
	then
		self.kickAirUntil = 0
	end
end

-- Every frame: remember where the server sees us, for recentSpeed.
local MOTION_WINDOW = 0.3
function Combatant.recordMotion(self: Combatant, now: number)
	local root = self.root
	if not root then
		table.clear(self.motion)
		return
	end
	local m = self.motion
	local last = m[#m]
	if last and now - last.t < 0.05 then
		return -- 20 samples a second are plenty for a 0.3 s window
	end
	table.insert(m, { t = now, pos = root.Position })
	while #m > 2 and now - m[2].t > MOTION_WINDOW do
		table.remove(m, 1)
	end
end

-- Horizontal path length over the last MOTION_WINDOW seconds, per second: how fast the server saw
-- us actually move (a bounce off a wall still counts; a reported velocity alone doesn't).
function Combatant.recentSpeed(self: Combatant, now: number): number
	local m = self.motion
	if #m < 2 or now - m[#m].t > MOTION_WINDOW then
		return 0 -- no recent samples
	end
	local path = 0
	for i = 2, #m do
		local d = m[i].pos - m[i - 1].pos
		path += Vector3.new(d.X, 0, d.Z).Magnitude
	end
	local span = m[#m].t - m[1].t
	return if span > 0.05 then path / span else 0
end

function Combatant.isKickAirborne(self: Combatant, now: number): boolean
	return now < self.kickAirUntil
end

function Combatant.isSlamAirborne(self: Combatant, now: number): boolean
	if self:updateEndedSkidAir(now) then
		return true
	end
	-- After a wall kick, only once the server itself sees them off the ground (a kick accepted beside
	-- a wall while standing must not open the slam).
	if self:isKickAirborne(now) and isAboveSkidGround(self) then
		return true
	end
	if not self:isSkidding(now) then
		return false
	end
	return isAboveSkidGround(self)
		or (self.skidAir and now - self.skidJumpAt <= Config.Combat.SlamJumpGrace)
end

function Combatant.isParrySlowed(self: Combatant, now: number): boolean
	return now < self.parrySlowUntil
end

function Combatant.isParryLocked(self: Combatant, now: number): boolean
	return now < self.parryLockUntil
end

function Combatant.isDashing(self: Combatant, now: number): boolean
	return now < self.dashUntil
end

function Combatant.isRecovering(self: Combatant, now: number): boolean
	return now < self.recoveryUntil
end

-- Swings pass through the dead, the dashing and the spawn-protected.
function Combatant.isInvulnerable(self: Combatant, now: number): boolean
	return not self:isValid() or now < self.dashInvulnUntil or now < self.spawnProtectUntil
		or now < self.shieldGraceUntil or self:isGod()
end

-- An admin's god mode (server/Admin): nothing in the game knocks them out. Kept on the player, so it outlasts the body.
function Combatant.isGod(self: Combatant): boolean
	return self.player ~= nil and self.player:GetAttribute("BR_God") == true
end

-- The carrier's shield: the BR_Shield attribute on the body is what clients draw (client/ShieldFx).
function Combatant._setShield(self: Combatant, hits: number)
	self.shieldHits = hits
	if self.model then
		self.model:SetAttribute("BR_Shield", if hits > 0 then hits else nil)
	end
end

-- A hammer hit on the shield: it loses a hit (all of them with `breaks`: a thrown hammer) and the
-- carrier is safe for a moment. Breaking it (the last hit) also slows the carrier.
function Combatant.hitShield(self: Combatant, now: number, breaks: boolean?)
	self:_setShield(if breaks then 0 else math.max(0, self.shieldHits - 1))
	self.shieldGraceUntil = now + Config.Bomb.ShieldGrace
	if self.shieldHits <= 0 then
		self.shieldSlowUntil = now + Config.Bomb.ShieldBreakSlow
	end
end

function Combatant.isShieldSlowed(self: Combatant, now: number): boolean
	return now < self.shieldSlowUntil
end

-- Slows from abilities. The stronger one wins while both run; they don't stack with the others either
-- (abilitySpeed is one more multiplier the lowest of which applies).
function Combatant.applySlow(self: Combatant, now: number, duration: number, multiplier: number)
	if now < self.slowUntil
		and (self.slowTo < multiplier or (self.slowTo == multiplier and self.slowUntil >= now + duration))
	then
		return
	end
	self.slowUntil = now + duration
	self.slowTo = multiplier
	self:syncSkidBlock(now)
end

function Combatant.setHolding(self: Combatant, untilT: number)
	self.holdingUntil = untilT
end

function Combatant.abilitySpeed(self: Combatant, now: number): number
	return math.min(if now < self.slowUntil then self.slowTo else 1,
		if now < self.holdingUntil then Config.Abilities.tether.HolderSpeed else 1)
end

function Combatant.isRooted(self: Combatant, now: number): boolean
	return now < self.rootedUntil
end

function Combatant.setChained(self: Combatant, untilT: number)
	self.chainedUntil = untilT
end

-- A skid ignores walking speed, so it would skip a slow, a snare or a chain.
function Combatant.isSkidBlocked(self: Combatant, now: number): boolean
	return now < math.max(self.rootedUntil, self.chainedUntil, self.slowUntil, self.holdingUntil)
end

-- Tell the owning client until when it can't skid ("NoSkid", client/SkidClient).
function Combatant.syncSkidBlock(self: Combatant, _now: number)
	self:sendReadyAt("NoSkid", math.max(self.rootedUntil, self.chainedUntil, self.slowUntil, self.holdingUntil))
end

-- Held to the spot: stopped dead, with no momentum left to lunge out of it.
function Combatant.rootInPlace(self: Combatant, now: number, duration: number)
	self.rootedUntil = now + duration
	self.skidEndedAt = 0
	self.dashUntil = 0
	self.dashEndPos = nil
	self:knockback(now, Vector3.zero, 0, true)
	self:sendReadyAt("Rooted", self.rootedUntil)
	self:syncSkidBlock(now)
end

-- A teleport (fall rescue): no momentum carries over, and a swing in progress is dropped.
function Combatant.forgetMomentum(self: Combatant)
	self.skidEndedAt = 0
	self.dashUntil = 0
	self.dashEndPos = nil
	self.pendingAbility = nil
	self.parryBufferedUntil = 0
	self.swingResolveAt = 0
end

function Combatant.cancelSwing(self: Combatant)
	self.swingResolveAt = 0
end

-- Clear every per-life combat state (respawn, round reset).
function Combatant.resetCombatState(self: Combatant)
	self.stunnedUntil = 0
	self.parryUntil = 0
	self.parryPending = false
	self.parryRefunded = false
	self.parryLockUntil = 0
	self.parrySlowUntil = 0
	self.swingResolveAt = 0
	self.recoveryUntil = 0
	self.dashInvulnUntil = 0
	self.shieldGraceUntil = 0
	self.shieldSlowUntil = 0
	self.dashUntil = 0
	self.bashedBy = nil
	self.pendingAbility = nil
	self.parryBufferedUntil = 0
	if self:isSkidBlocked(0) then
		self.rootedUntil, self.chainedUntil, self.slowUntil, self.holdingUntil = 0, 0, 0, 0
		self:sendReadyAt("Rooted", 0)
		self:syncSkidBlock(0)
	end
	self:updateHammer(math.huge)
	table.clear(self.trail)
	self:clearSkid()
	self.skidEndedAt = 0
	self.endedSkidAirUntil = 0
	self.kickAirUntil = 0
end

-- Spawn protection: invulnerable for `duration`, shown by a ForceField on the body.
function Combatant.protect(self: Combatant, now: number, duration: number)
	self.spawnProtectUntil = now + duration
	local model = self.model
	if not model then
		return
	end
	local old = model:FindFirstChild("SpawnProtection")
	if old then
		old:Destroy()
	end
	local ff = Instance.new("ForceField")
	ff.Name = "SpawnProtection"
	ff.Parent = model
	task.delay(duration, function()
		if ff.Parent then
			ff:Destroy()
		end
	end)
end

-- End spawn protection early (the protected combatant attacked).
function Combatant.unprotect(self: Combatant)
	self.spawnProtectUntil = 0
	local model = self.model
	local ff = model and model:FindFirstChild("SpawnProtection")
	if ff then
		ff:Destroy()
	end
end

function Combatant.ping(self: Combatant): number
	local player = self.player
	if player then
		local ok, value = pcall(function()
			return player:GetNetworkPing()
		end)
		return if ok then value else 0.1
	end
	return 0
end

function Combatant.kill(self: Combatant, fling: Vector3?)
	local humanoid = self.humanoid
	if humanoid and humanoid.Health > 0 then
		self.knockedOut = true
		-- Stop the default Health script reviving the body's Health (see isValid).
		local regen = self.model and self.model:FindFirstChild("Health")
		if regen and regen:IsA("Script") then
			regen:Destroy()
		end
		humanoid.BreakJointsOnDeath = false
		humanoid.Health = 0
		if fling then
			self:ragdoll(fling)
		end
	end
end

-- Knocked out: the limbs go loose and the body is thrown with `fling` plus a tumble, then lies where
-- it lands until the respawn replaces it. Cosmetic only. Upgraded rigs already pair each
-- AnimationConstraint joint with a limited "<Joint>BallSocket" that the kinematic joint overrides;
-- switching the joint off hands the limb to its socket. Classic Motor6D joints get a new socket.
-- The root joint stays, so the root rides the pelvis. The server takes over the physics (players
-- own their characters while alive), and the dead humanoid's state machine is switched off so it
-- stops managing the limbs' collisions.
function Combatant.ragdoll(self: Combatant, fling: Vector3)
	local model, humanoid = self.model, self.humanoid
	if not model then
		return
	end
	local R = Config.Ragdoll
	-- Forced velocities (knockback, a bot's skid driver) would fight the fling; drop them.
	local root = self.root
	if root then
		for _, name in { "KnockbackVelocity", "SkidVelocity", "AbilityVelocity" } do
			local lv = root:FindFirstChild(name)
			if lv then
				lv:Destroy()
			end
		end
	end
	local function isRoot(part: Instance?): boolean
		return part ~= nil and part.Name == "HumanoidRootPart"
	end
	-- The root joint (R15 "Root", R6 "RootJoint", found by the parts it connects) becomes a rigid
	-- weld: the AnimationConstraint is too weak to hold a flung body, so the non-colliding root came
	-- apart from it, sank through the floor and dragged the torso in after it.
	local function weldRoot(joint: Instance, other: Instance?)
		if root and other and other:IsA("BasePart") then
			(joint :: any).Enabled = false
			local weld = Instance.new("WeldConstraint")
			weld.Name = "RagdollRootWeld"
			weld.Part0 = root
			weld.Part1 = other
			weld.Parent = root
			root.Massless = true
		end
	end
	for _, joint in model:GetDescendants() do
		if joint:IsA("Motor6D") and (isRoot(joint.Part0) or isRoot(joint.Part1)) then
			weldRoot(joint, if isRoot(joint.Part0) then joint.Part1 else joint.Part0)
			continue
		end
		if joint:IsA("AnimationConstraint") then
			local c = joint :: any
			local a0, a1 = c.Attachment0, c.Attachment1
			if (a0 and isRoot(a0.Parent)) or (a1 and isRoot(a1.Parent)) then
				weldRoot(joint, if a0 and isRoot(a0.Parent) then (a1 and a1.Parent) else (a0 and a0.Parent))
				continue
			end
		end
		if joint:IsA("AnimationConstraint") then
			local own = joint.Parent and joint.Parent:FindFirstChild(joint.Name .. "BallSocket")
			local c = joint :: any
			c.Enabled = false
			if own and own:IsA("BallSocketConstraint") then
				own.Enabled = true
				continue
			end
			local socket = Instance.new("BallSocketConstraint")
			socket.Name = "RagdollSocket"
			socket.Attachment0, socket.Attachment1 = c.Attachment0, c.Attachment1
			socket.LimitsEnabled = true
			socket.UpperAngle = R.JointAngle
			socket.TwistLimitsEnabled = true
			socket.TwistLowerAngle = -R.TwistAngle
			socket.TwistUpperAngle = R.TwistAngle
			socket.Parent = joint.Parent
		elseif joint:IsA("Motor6D") then
			local p0, p1 = joint.Part0, joint.Part1
			if not p0 or not p1 then
				continue
			end
			local x0 = Instance.new("Attachment")
			x0.Name = "RagdollA0"
			x0.CFrame = joint.C0
			x0.Parent = p0
			local x1 = Instance.new("Attachment")
			x1.Name = "RagdollA1"
			x1.CFrame = joint.C1
			x1.Parent = p1
			joint.Enabled = false
			local socket = Instance.new("BallSocketConstraint")
			socket.Name = "RagdollSocket"
			socket.Attachment0, socket.Attachment1 = x0, x1
			socket.LimitsEnabled = true
			socket.UpperAngle = R.JointAngle
			socket.TwistLimitsEnabled = true
			socket.TwistLowerAngle = -R.TwistAngle
			socket.TwistUpperAngle = R.TwistAngle
			socket.Parent = p1
		end
	end
	local hammer = model:FindFirstChild("Hammer")
	local gear = model:FindFirstChild("BR_Gear")
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") or part.Anchored then
			continue
		end
		-- Limbs land on the floor instead of sinking through it. The hammer and the armour stay
		-- welded and non-colliding; the root rides the pelvis (colliding, it would prop the body up).
		local inHammer = hammer ~= nil and part:IsDescendantOf(hammer)
		local inGear = gear ~= nil and part:IsDescendantOf(gear)
		part.CanCollide = not inHammer and not inGear and part.Name ~= "HumanoidRootPart"
		part.CollisionGroup = RAGDOLL
		pcall(function()
			part:SetNetworkOwner(nil)
		end)
		part.AssemblyLinearVelocity = fling
	end
	local torso = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso")
	if torso and torso:IsA("BasePart") and not torso.Anchored then
		local axis = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
		if axis.Magnitude > 1e-3 then
			torso.AssemblyAngularVelocity = axis.Unit * R.Spin
		end
	end
	-- Once the death has registered (players respawn from it), stop the humanoid fighting the ragdoll.
	if humanoid then
		local function freeze()
			if humanoid.Parent then
				humanoid.EvaluateStateMachine = false
			end
		end
		if humanoid:GetState() == Enum.HumanoidStateType.Dead then
			task.defer(freeze)
		else
			humanoid.Died:Once(function()
				task.defer(freeze)
			end)
		end
	end
end

function Combatant.stun(self: Combatant, now: number, duration: number)
	self.stunnedUntil = math.max(self.stunnedUntil, now + duration)
end

-- stop: a lunge, which ends without carrying its velocity on (Knockback.apply). slack: studs/s of extra
-- room in the anti-cheat, for a push at the carrier's own cap.
function Combatant.knockback(self: Combatant, now: number, velocity: Vector3, duration: number, stop: boolean?, slack: number?)
	local root = self.root
	if not root then
		return
	end
	self.movementExemptUntil = math.max(self.movementExemptUntil, now + duration + 1.0)
	local AC = Config.AntiCheat
	AntiCheatRules.pruneImpulses(self.acImpulses, now - math.max(AC.CarrierFrameMaxGap, AC.SampleInterval))
	table.insert(self.acImpulses, {
		startedAt = now,
		endsAt = now + duration + AC.ImpulseGrace,
		speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude + (slack or 0),
	})
	local player = self.player
	if player then
		-- Players own their character physics; the owning client applies it.
		KnockbackRemote:FireClient(player, velocity, duration, stop == true)
	else
		Knockback.apply(root, velocity, duration, stop)
	end
end

function Combatant.teleport(self: Combatant, now: number, position: Vector3, lookAt: Vector3?)
	table.clear(self.motion) -- a new body or a teleport isn't movement (recentSpeed, the slam radius)
	table.clear(self.trail)
	local model = self.model
	if not model then
		return
	end
	local target = lookAt or (position + Vector3.new(0, 0, -1))
	model:PivotTo(CFrame.lookAt(position, Vector3.new(target.X, position.Y, target.Z)))
	if self.root then
		self.root.AssemblyLinearVelocity = Vector3.zero
	end
	self.movementExemptUntil = now + 1.5
	-- A server teleport must never look like a cheat: restart the per-frame check from here.
	table.clear(self.acImpulses)
	self.acShift = Vector3.zero
	self.acFramePos = self:position()
	self.acFrameT = now
end

-- An instant move mid-play (Blink): keeps facing. The anti-cheat's baselines move along with it (the
-- sampled one through acShift, in Match._antiCheat), so the hop itself never counts as travel and
-- earns no extra allowance.
function Combatant.hop(self: Combatant, now: number, offset: Vector3)
	local root = self.root
	if not root then
		return
	end
	table.clear(self.motion) -- not speed: it must not grow a slam's radius
	root.CFrame += offset
	self:knockback(now, Vector3.zero, 0, true) -- end any push or slide still driving the body
	self.acShift += Vector3.new(offset.X, 0, offset.Z)
	self.acFramePos = self:position()
	self.acFrameT = now
end

function Combatant.setWalkSpeed(self: Combatant, speed: number)
	local humanoid = self.humanoid
	if humanoid and humanoid.WalkSpeed ~= speed then
		humanoid.WalkSpeed = speed
	end
end

-- Tell the owning client when an action is usable again (for HUD cooldown display).
function Combatant.sendCooldown(self: Combatant, action: string, now: number)
	local player = self.player
	if player then
		CooldownRemote:FireClient(player, action, now + self.cooldowns:remaining(action, now))
	end
end

-- An ability's charges, under its own id: its ready time as it is, even when it has passed, because how
-- long ago says how many are left (CombatRules.chargesLeft).
function Combatant.sendCharges(self: Combatant, ability: string)
	self:sendReadyAt(ability, self.cooldowns.readyAt[ability] or 0)
end

-- Same remote with an explicit time, for states that aren't cooldowns ("Recovery": whiff or parried stun).
function Combatant.sendReadyAt(self: Combatant, action: string, readyAt: number)
	local player = self.player
	if player then
		CooldownRemote:FireClient(player, action, readyAt)
	end
end

return Combatant
