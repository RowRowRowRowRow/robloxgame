--!strict
-- Pure replication cases, then the client modules against Lune's Roblox instance tree.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local r = require("@lune/roblox")
local Rules = require("../src/shared/Rules/ShieldRules")

return function(suite, test, eq, near)
	local env = table.clone(r)
	local function load(path: string)
		return luau.load(fs.readFile("src/" .. path .. ".luau"), { environment = env, debugName = path })()
	end
	local config = load("shared/Config")
	local fx, bomb = config.ShieldFx, config.Bomb
	suite("ShieldRules")
	test("disabled, dropped and late-streamed carriers", function()
		eq(Rules.read(0, true, nil), nil)
		eq(Rules.read(0, true, 1), nil)
		eq(Rules.read(1, false, 1), nil)
		eq(Rules.read(1, true, nil), 0)
		eq(Rules.read(2, true, 1), 1)
		local s = Rules.new(0)
		eq(Rules.step(s, 0, 1, fx.DropWait), false)
		eq(s.hitAt, nil)
		eq(Rules.slowLeft(s.hitAt, 1, bomb.ShieldBreakSlow), 0)
	end)
	test("an early cue waits for replication and a late one cannot repeat the break", function()
		local s = Rules.new(1)
		Rules.cue(s, 0, true, 2)
		eq(Rules.step(s, 1, 1, fx.DropWait), false)
		eq(s.hits, 1)
		local hit, heard = Rules.step(s, 0, 2, fx.DropWait)
		eq(hit, true)
		eq(heard, true)
		Rules.cue(s, 0, true, 3)
		hit, heard = Rules.step(s, 0, 3, fx.DropWait)
		eq(hit, false)
		eq(heard, false)
		eq(s.hitAt, 2)
	end)
	test("a stale cue after a repickup cannot turn a later drop into a break", function()
		local s = Rules.new(1)
		Rules.cue(s, 0, true, fx.BreakTime)
		eq(Rules.step(s, 1, 0, fx.DropWait), false)
		local hit, sound = Rules.step(s, 0, fx.BreakTime + 1, fx.DropWait)
		eq(hit or sound, false)
		eq(s.hitAt, nil)
	end)
	test("missing cue keeps the slow on the original clock, late attacker hears it once", function()
		local s = Rules.new(1)
		eq(Rules.step(s, 0, 0, fx.DropWait), false)
		eq(Rules.step(s, 0, fx.DropWait, fx.DropWait), true)
		local duration = bomb.ShieldBreakSlow
		near(Rules.slowLeft(s.hitAt, duration / 2, duration), 0.5)
		Rules.cue(s, 0, true, duration + fx.BreakTime)
		local hit, heard = Rules.step(s, 0, duration, fx.DropWait)
		eq(hit, false)
		eq(heard, true)
		eq(Rules.slowLeft(s.hitAt, duration, duration), 0)
		eq(Rules.slowLeft(s.hitAt, duration, 0), 0)
	end)
	test("non-final hit, stale cue, final hit and refill are distinct", function()
		local s = Rules.new(3)
		eq(Rules.step(s, 2, 1, fx.DropWait), true)
		Rules.cue(s, 2, false, 1.5)
		eq(Rules.step(s, 2, 1.1, fx.DropWait), false)
		Rules.cue(s, 1, false, 2)
		eq(Rules.step(s, 1, 2, fx.DropWait), true)
		Rules.cue(s, 2, false, 2.5)
		eq(Rules.step(s, 1, 2.1, fx.DropWait), false)
		Rules.cue(s, 0, false, 3)
		eq(Rules.step(s, 0, 3, fx.DropWait), true)
		eq(Rules.step(s, 3, 3.1, fx.DropWait), false)
		eq(s.hits, 3)
		eq(s.hitAt, nil)
	end)

	suite("ShieldFx")
	local now = 0
	local world = r.Instance.new("Workspace")
	local cam = r.Instance.new("Camera")
	cam.CFrame = r.CFrame.new(0, 0, 60)
	cam.FieldOfView = config.Camera.FieldOfView
	cam.ViewportSize = r.Vector2.new(640, 360)
	world.CurrentCamera = cam
	local player = r.Instance.new("Player")
	local gui = r.Instance.new("PlayerGui")
	gui.Parent = player
	local motion = {
		ReducedMotionEnabled = false,
		GetGuiInset = function() return r.Vector2.zero end,
	}
	local events, steps = {}, {}
	local function signal(name)
		return {
			Connect = function(_, f) events[name] = f end,
		}
	end
	local net = {
		event = function() return { OnClientEvent = signal("cue") } end,
	}
	local shared = { Config = config, Net = net, Rules = { ShieldRules = Rules }, GuardRig = load("shared/GuardRig") }
	local services = {
		ReplicatedStorage = { WaitForChild = function() return shared end },
		Players = { LocalPlayer = player }, Workspace = world, GuiService = motion,
		UserInputService = { PreferredInput = r.Enum.PreferredInput.Touch },
		RunService = { BindToRenderStep = function(_, key, _, f) steps[key] = f end },
		CollectionService = {
			GetInstanceAddedSignal = function() return signal("pickup") end,
			GetInstanceRemovedSignal = function() return signal("drop") end,
			GetTagged = function() return {} end,
		},
	}
	local fp, kicks, sounds = false, 0, 0
	r.implementMethod("Model", "GetPivot", function() return r.CFrame.identity end)
	local client: any = {
		CameraController = {
			isFirstPersonActive = function() return fp end,
			kick = function() kicks += 1 end,
		},
		State = { settings = { shake = true } },
		BombVisuals = { setHideOwn = function() end },
	}
	-- The art plates come from the server; here the plain slabs stand in for them.
	client.ArtTemplates = { clone = function() return nil end, get = function() return nil end, tint = function() end }
	client.BombVisuals.myCarriedBomb = function() return nil end
	client.BombVisuals.fuseShare = function() return 1 end
	local wall: any = nil -- what a sight line runs into
	env.RaycastParams = { new = function() return {} end }
	r.implementMethod("Workspace", "Raycast", function()
		return if wall then { Instance = wall } else nil
	end)
	env.game = {
		GetService = function(_, name) return services[name] end,
	}
	env.os = {
		clock = function() return now end,
	}
	env.require = function(module)
		return module
	end
	env.script = { Parent = client }
	local shield = load("client/ShieldFx")
	client.ShieldFx = shield
	local exposed = false -- ExposedFx has the whole screen once the shield is gone
	client.ExposedFx = { active = function() return exposed end }
	shield.start(function()
		sounds += 1
	end)
	r.implementMethod("Humanoid", "GetState", function()
		return r.Enum.HumanoidStateType.Running
	end)
	load("client/CarryView").start()
	local function body(hits)
		local m = r.Instance.new("Model")
		m.Parent = world
		local h = r.Instance.new("Humanoid")
		h.Health, h.Parent = 100, m
		r.Instance.new("Highlight").Parent = m
		m.Highlight.Name = "SideHighlight"
		m:SetAttribute("BR_Shield", hits)
		m:AddTag("BombCarrier")
		events.pickup(m)
		return m
	end
	local function addRoot(m)
		local root = r.Instance.new("Part")
		root.Position = r.Vector3.zero
		root.Name, root.CFrame, root.Parent = "HumanoidRootPart", r.CFrame.identity, m
	end
	local function drop(m)
		m:RemoveTag("BombCarrier")
		events.drop(m)
	end
	local function step(dt)
		now += dt
		steps.BR_Shield(dt)
		steps.BR_CarryView(dt)
	end
	local NAME = "BR_BlastGuard"
	local function parts(rig): { any }
		local list = {}
		for _, p in rig:GetChildren() do
			if p.Name ~= "GuardSparks" then
				table.insert(list, p)
			end
		end
		return list
	end
	local function sparks(): number
		local n, rig = 0, world:FindFirstChild(NAME)
		for _, p in if rig then rig:GetChildren() else {} do
			n += if p.Name == "GuardSparks" then p.ParticleEmitter:GetAttribute("Emitted") else 0
		end
		return n
	end
	local function lit(rig): number
		local n = 0
		for _, p in parts(rig) do
			n += if p.Material == r.Enum.Material.Neon then 1 else 0
		end
		return n
	end
	local function out(p): number
		local at = p.CFrame.Position
		return math.sqrt(at.X * at.X + at.Z * at.Z)
	end
	local SETTLED = fx.LatchTime + 2 * fx.LatchGap + 0.25
	test("root arriving late, disabled collisions, dropped before tag replication", function()
		local m = body(1)
		player.Character = m
		step(0)
		eq(m:FindFirstChild(NAME), nil)
		addRoot(m)
		step(SETTLED)
		local rig = m[NAME]
		eq(#parts(rig), 6)
		eq(lit(rig), 3)
		for _, p in parts(rig) do
			eq(p.Anchored, true)
			eq(p.CanCollide or p.CanQuery or p.CanTouch or p.CastShadow, false)
			eq(p.Transparency, 0)
		end
		m:SetAttribute("BR_Shield", nil)
		step(0)
		drop(m)
		step(1)
		eq(shield.get(m), nil)
		eq(m:FindFirstChild(NAME), nil)
		eq(kicks + sounds, 0)
		local bot = body(nil)
		addRoot(bot)
		step(0)
		eq(bot:FindFirstChild(NAME), nil) -- already bare: nothing to wear, nothing to break
		eq(world:FindFirstChild(NAME), nil)
		near(bot.SideHighlight.OutlineTransparency, fx.RimOff)
		drop(bot)
		eq(bot.SideHighlight.OutlineTransparency, 0)
	end)
	test("plates stay close to the body, clear of the bomb, and lean with it", function()
		local bot = body(1)
		addRoot(bot)
		step(0)
		step(SETTLED)
		for _, p in parts(bot[NAME]) do
			local at = p.CFrame.Position
			eq(out(p) < 2.6, true)
			eq(at.Z > bomb.CarryOffset.Position.Z + 1.3, true)
		end
		local before = parts(bot[NAME])[1].CFrame.Position
		bot.HumanoidRootPart.CFrame = r.CFrame.Angles(0.3, 0, 0)
		step(0)
		eq((parts(bot[NAME])[1].CFrame.Position - before).Magnitude > 0.2, true)
		drop(bot)
	end)
	test("the art model replaces the slabs if it arrives mid-carry", function()
		local bot = body(1)
		addRoot(bot)
		step(0)
		eq(#parts(bot[NAME]), 6)
		local art = r.Instance.new("Model")
		for name, spec in shared.GuardRig.parts do
			local p = r.Instance.new("Part")
			p.Name, p.Size, p.CFrame, p.Parent = name, spec.size, r.CFrame.new(spec.at), art
			p:SetAttribute("BR_RigPart", name)
		end
		art.PrimaryPart = art.back_paint
		local old = client.ArtTemplates
		client.ArtTemplates.get = function() return art end
		client.ArtTemplates.clone = function() return art:Clone() end
		step(fx.ArtRetry + 0.01)
		step(SETTLED)
		eq(#parts(bot[NAME]), 9)
		eq(lit(bot[NAME]), 3)
		drop(bot)
		old.get, old.clone = function() return nil end, function() return nil end
	end)
	test("the body fill shows only through walls, and a drop restores the server's look", function()
		local bot = body(1)
		addRoot(bot)
		player.Character = r.Instance.new("Model")
		local rim, H = bot.SideHighlight, config.Highlight
		step(0)
		near(rim.FillTransparency, 1)
		near(rim.OutlineTransparency, fx.RimSeen)
		eq(rim.DepthMode, r.Enum.HighlightDepthMode.Occluded)
		wall = r.Instance.new("Part")
		wall.Name, wall.Transparency = "Barrier", 1 -- the arena's invisible bounds hide nothing
		step(1)
		near(rim.FillTransparency, 1)
		wall.Name = "PressBed" -- the invisible collision under visible art does
		step(1)
		step(1)
		near(rim.FillTransparency, H.CarrierFillTransparency, 0.01)
		eq(rim.DepthMode, r.Enum.HighlightDepthMode.AlwaysOnTop)
		wall = nil
		drop(bot)
		near(rim.FillTransparency, H.SideFillTransparency)
		eq(rim.DepthMode, r.Enum.HighlightDepthMode.Occluded)
	end)
	test("a break that beats the carrier tag still plays, a stale one doesn't", function()
		local k, n = kicks, sounds
		local function early(wait: number)
			local m = r.Instance.new("Model")
			events.cue("shieldHit", r.Vector3.zero, { model = m, left = 0 })
			now += wait
			m.Parent = world
			addRoot(m)
			m:AddTag("BombCarrier")
			player.Character = m
			events.pickup(m)
			step(0)
			drop(m)
		end
		early(0.05)
		eq(kicks - k, 1)
		eq(sounds - n, 1)
		early(fx.BreakTime + 1)
		eq(kicks - k, 1)
		eq(sounds - n, 1)
		kicks, sounds = k, n
	end)
	test("an attacker's very late cue is silent", function()
		local n = sounds
		local bot, me = body(1), r.Instance.new("Model")
		addRoot(bot)
		player.Character = me
		step(0)
		bot:SetAttribute("BR_Shield", nil)
		step(0)
		step(fx.DropWait + 0.01)
		step(fx.BreakTime + 1)
		events.cue("shieldHit", r.Vector3.zero, { model = bot, left = 0, attacker = me })
		step(0)
		eq(sounds, n)
		drop(bot)
	end)
	test("first person hides the worn plates, shows them knocked off, and a pickup starts afresh", function()
		local m = body(2)
		addRoot(m)
		player.Character, fp = m, true
		step(0)
		eq(m:FindFirstChild(NAME), nil)
		m:SetAttribute("BR_Shield", 1)
		events.cue("shieldHit", r.Vector3.zero, { model = m, left = 1 })
		step(0)
		eq(kicks + sounds, 0)
		events.cue("shieldHit", r.Vector3.zero, { model = m, left = 0 })
		m:SetAttribute("BR_Shield", nil)
		step(0)
		eq(kicks, 1)
		eq(sounds, 1)
		eq(m:FindFirstChild(NAME), nil)
		eq(world:FindFirstChild(NAME) ~= nil, true)
		local impact = shield.get(m).hitAt
		fp = false
		step(0.2)
		eq(shield.get(m).hitAt, impact)
		eq(lit(world[NAME]), 0)
		drop(m)
		eq(world:FindFirstChild(NAME), nil)
		m:SetAttribute("BR_Shield", 2)
		m:AddTag("BombCarrier")
		events.pickup(m)
		step(0)
		step(SETTLED)
		eq(lit(m[NAME]), 3)
		eq(shield.get(m).hitAt, nil)
		drop(m)
	end)
	test("streaming a root back in never replays a hit that happened while absent", function()
		local bot = body(1)
		addRoot(bot)
		step(0)
		bot.HumanoidRootPart:Destroy()
		bot:SetAttribute("BR_Shield", nil)
		step(0)
		eq(bot:FindFirstChild(NAME), nil)
		addRoot(bot)
		step(1)
		eq(shield.get(bot).hits, 0)
		eq(shield.get(bot).hitAt, nil)
		eq(world:FindFirstChild(NAME), nil)
		drop(bot)
	end)
	test("the break throws every plate clear, one sound, then leaves the body bare; a K.O. clears it", function()
		local bot = body(1)
		addRoot(bot)
		local before = sounds
		step(0)
		step(SETTLED)
		local cue = { model = bot, left = 0, attacker = player.Character }
		events.cue("shieldHit", r.Vector3.zero, cue)
		bot:SetAttribute("BR_Shield", nil)
		step(0)
		local rig = world[NAME]
		eq(lit(rig), 3) -- the white flash
		events.cue("shieldHit", r.Vector3.zero, cue)
		step(fx.BreakTime / 2)
		eq(lit(rig), 0)
		for _, p in parts(rig) do
			eq(out(p) > 4, true)
			eq(p.CFrame.Position.Y >= -fx.Floor - 1, true)
			eq(p.Transparency, 0)
		end
		eq(sounds - before, 1)
		eq(sparks(), 3 * fx.Sparks)
		step(fx.BreakTime)
		eq(world:FindFirstChild(NAME), nil)
		near(bot.SideHighlight.OutlineTransparency, fx.RimOff)
		bot.Humanoid.Health = 0
		step(0)
		eq(shield.get(bot), nil)
		drop(bot)
	end)
	test("low spec throws fewer sparks; reduced motion fades the plates where they sit", function()
		local m = body(1)
		addRoot(m)
		player.Character = m
		motion.ReducedMotionEnabled = true
		local k = kicks
		step(0)
		local pose = parts(m[NAME])[1].CFrame
		m:SetAttribute("BR_Shield", nil)
		step(0)
		step(fx.BreakTime / 2)
		eq(parts(world[NAME])[1].CFrame, pose)
		eq(parts(world[NAME])[1].Transparency > 0.3, true)
		eq(kicks, k)
		eq(sparks(), 0)
		step(fx.BreakTime)
		eq(world:FindFirstChild(NAME), nil)
		drop(m)
		motion.ReducedMotionEnabled = false
		player:SetAttribute("LowSpec", true)
		m = body(1)
		addRoot(m)
		step(0)
		m:SetAttribute("BR_Shield", nil)
		step(0)
		step(fx.DropWait + 0.01)
		eq(sparks() > 0 and sparks() < 3 * fx.Sparks, true)
		player:SetAttribute("LowSpec", false)
		drop(m)
	end)
	test("the carry glow is one band at the foot of the screen, under the HUD, gone on a drop", function()
		local m = body(1)
		addRoot(m)
		player.Character = m
		step(0)
		step(2)
		local glow = gui.BR_CarryGlow
		eq(glow.DisplayOrder < 0, true)
		eq(#glow:GetChildren(), 1)
		near(glow.Glow.BackgroundTransparency, config.Carry.GlowCarry, 0.01)
		eq(glow.Glow.Size.Y.Scale <= 0.2, true)
		exposed = true
		step(0)
		eq(glow.Glow.BackgroundTransparency, 1)
		exposed = false
		step(0)
		eq(glow.Glow.BackgroundTransparency < 1, true)
		drop(m)
		step(0)
		eq(glow.Glow.BackgroundTransparency, 1)
	end)

	suite("Shield HUD")
	client.ChatClear = { place = function() end }
	client.Icons = {
		image = function(parent)
			local image = r.Instance.new("ImageLabel")
			image.Parent = parent
			return image
		end,
	}
	client.Screen = { -- fixtures set AbsoluteSize by hand, with no change signal
		size = function(gui) return gui.AbsoluteSize end, tv = function() return false end,
		scale = function() return 1 end, edge = function() return 0 end,
	}
	client.CoreKit = load("client/CoreKit")
	client.HudView = load("client/HudView")
	client.ShieldHud = load("client/ShieldHud")
	for _, name in { "HudCore", "HudClaude" } do
		test(name .. " keeps the status below a critical fuse and in practice without a fuse", function()
			local hud = load("client/" .. name)
			local screen = r.Instance.new("ScreenGui")
			screen.AbsoluteSize = r.Vector2.new(568, 280)
			hud.mount(screen)
			local root = screen[name]
			root.AbsoluteSize = screen.AbsoluteSize
			local v = client.HudView.fixture(math.pi / 18, config.Palette) -- peak critical pulse
			v.touch, v.shieldHits, v.fuse.left = true, 1, 1
			hud.update(v)
			local plate = root.Shield
			eq(root.Fuse.Visible and not root.Fuse.Banner.Visible and plate.Visible, true)
			eq(plate.Face.Clamps.Visible, true)
			eq(plate.Face.Cuts.Visible, false)
			local scale = plate.UIScale.Scale
			local y = plate.Position.Y.Offset
			local ring = root.Fuse
			local disc = ring.Disc.Size.Y
			local height = disc.Offset + disc.Scale * ring.Size.Y.Offset
			local lip = ring:FindFirstChild("Lip")
			local bottom = ring.Position.Y.Offset + ((1 - ring.AnchorPoint.Y) * height
				+ (if lip then lip.Position.Y.Offset else 0)) * ring.UIScale.Scale
			eq(y >= bottom and y + plate.Size.Y.Offset * scale <= screen.AbsoluteSize.Y, true)
			v.now, v.shieldHits, v.shieldHitAt = 0, 0, 0
			hud.update(v)
			local bar = plate.Face.Slow
			local full = bar.Size.X.Offset
			eq(plate.Face.Cuts.Visible and bar.Visible, true)
			eq(plate.Face.Text.Text, "SHIELD BROKEN")
			v.now = fx.PinchTime
			hud.update(v)
			near(plate.UIScale.Scale, scale * fx.HudPunch)
			eq(plate.Position.Y.Offset >= bottom and plate.Position.Y.Offset + plate.Size.Y.Offset * plate.UIScale.Scale <= screen.AbsoluteSize.Y, true)
			v.now = 0.34
			hud.update(v)
			near(plate.UIScale.Scale, scale)
			v.now = bomb.ShieldBreakSlow / 2
			hud.update(v)
			near(bar.Size.X.Offset, full / 2)
			v.now = fx.BreakTime + 0.01
			hud.update(v)
			eq(plate.Face.Text.Text, "EXPOSED  /  1 HIT")
			eq(bar.Visible, true)
			v.now, v.fuse, v.active, v.carrying = bomb.ShieldBreakSlow, nil, false, false
			hud.update(v)
			eq(not bar.Visible and not root.Fuse.Visible and plate.Visible, true)
			eq(plate.Face.Text.Text:find("EXPOSED") ~= nil, true)
			v.shieldHits = nil
			hud.update(v)
			eq(plate.Visible, false)
		end)
		test(name .. " reserves the punch between the pulsing fuse and the ability keys", function()
			services.UserInputService.PreferredInput = r.Enum.PreferredInput.KeyboardAndMouse
			local hud = load("client/" .. name)
			local screen = r.Instance.new("ScreenGui")
			hud.mount(screen)
			local root = screen[name]
			local plate, ring, row = root.Shield, root.Fuse, root.Abilities
			local capacity = bomb.ShieldHits
			bomb.ShieldHits = 3
			for _, size in { r.Vector2.new(914, 479), r.Vector2.new(1641, 599), r.Vector2.new(1920, 1080) } do
				screen.AbsoluteSize, root.AbsoluteSize = size, size
				local v = client.HudView.fixture(math.pi / 18, config.Palette)
				v.shieldHits, v.fuse.left = 2, 1
				v.shieldHitAt = v.now - fx.PinchTime
				hud.update(v)
				local base, y = plate.UIScale.Scale, ring.Position.Y.Offset
				eq(plate.Face.Text.Text, "SHIELD  ×2")
				v.shieldHits = 0
				for _, reduced in { false, true } do
					v.reducedMotion = reduced
					hud.update(v)
					eq(plate.Face.Text.Text, "SHIELD BROKEN")
					near(plate.UIScale.Scale, base * fx.HudPunch)
					eq(ring.Visible and row.Visible, true)
					if not reduced then
						eq(ring.Position.Y.Offset, y)
					end
					local lip = ring:FindFirstChild("Lip")
					local bottom = ring.Position.Y.Offset + (if lip then ring.Disc.Size.Y.Offset + lip.Position.Y.Offset
						else ring.Size.Y.Offset / 2) * ring.UIScale.Scale
					local key = row.Swing:FindFirstChild("Key")
					local top = size.Y + row.Position.Y.Offset - (row.Size.Y.Offset
						+ (if key then -key.Position.Y.Offset + 2 else 0)) * row.UIScale.Scale
					eq(plate.Position.Y.Offset > bottom, true)
					eq(plate.Position.Y.Offset + plate.Size.Y.Offset * plate.UIScale.Scale < top, true)
				end
			end
			bomb.ShieldHits = capacity
			services.UserInputService.PreferredInput = r.Enum.PreferredInput.Touch
		end)
	end
end
