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
	local shared = { Config = config, Net = net, Rules = { ShieldRules = Rules } }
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
	local client: any = {
		CameraController = {
			isFirstPersonActive = function() return fp end,
			kick = function() kicks += 1 end,
		},
		State = { settings = { shake = true } },
		BombVisuals = { setHideOwn = function() end },
	}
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
		steps.BR_Shield()
		steps.BR_CarryView(dt)
	end
	local function pixels(studs: number, depth: number)
		return studs * cam.ViewportSize.Y / (2 * depth * math.tan(math.rad(cam.FieldOfView) / 2))
	end
	test("root arriving late, disabled collisions, dropped before tag replication and reuse", function()
		local m = body(1)
		player.Character = m
		step(0)
		eq(world:FindFirstChild("BR_CoreClamps"), nil)
		addRoot(m)
		step(0)
		local rig = world.BR_CoreClamps
		for _, p in rig:GetChildren() do
			eq(p.Anchored, true)
			eq(p.CanCollide or p.CanQuery or p.CanTouch or p.CastShadow, false)
		end
		m:SetAttribute("BR_Shield", nil)
		step(0)
		drop(m)
		step(1)
		eq(shield.get(m), nil)
		eq(rig.Parent, nil)
		eq(kicks + sounds, 0)
		local bot = body(nil)
		addRoot(bot)
		step(0)
		eq(world.BR_CoreClamps, rig)
		eq(rig.Socket.Split.Enabled, false)
		eq(rig.Jaw.Transparency, 1)
		eq(rig.Cut.Transparency, 0)
		near(bot.SideHighlight.OutlineTransparency, fx.RimOff)
		drop(bot)
		eq(bot.SideHighlight.OutlineTransparency, 0)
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
	test("first-person break switches views mid-flight and a pickup cancels both views", function()
		local m = body(2)
		addRoot(m)
		player.Character, fp = m, true
		step(0)
		m:SetAttribute("BR_Shield", 1)
		events.cue("shieldHit", r.Vector3.zero, { model = m, left = 1 })
		step(0)
		eq(kicks + sounds, 0)
		eq(gui.BR_CarryGlow.Clamp.Visible, true)
		step(fx.HitTime + 0.01)
		eq(gui.BR_CarryGlow.Clamp.Visible, false)
		events.cue("shieldHit", r.Vector3.zero, { model = m, left = 0 })
		m:SetAttribute("BR_Shield", nil)
		step(0)
		eq(kicks, 1)
		eq(sounds, 1)
		eq(gui.BR_CarryGlow.Clamp.Visible, true)
		eq(world:FindFirstChild("BR_CoreClamps"), nil)
		fp = false
		step(fx.PinchTime + fx.CableTime / 2)
		local rig = world.BR_CoreClamps
		eq(rig.Lead.Transparency < 1 and math.abs(rig.Jaw.CFrame.Position.X) > fx.Radius, true)
		eq(rig.Socket.Split.Enabled, true)
		local shoulder = gui.BR_CarryGlow.Clamp.Size.X.Offset
		local impact = shield.get(m).hitAt
		fp = true
		step(0)
		eq(rig.Parent, nil)
		eq(gui.BR_CarryGlow.Clamp.Size.X.Offset > shoulder, true)
		eq(shield.get(m).hitAt, impact)
		fp = false
		step(0)
		eq(rig.Socket.Split.Enabled, true)
		drop(m)
		m:SetAttribute("BR_Shield", 2)
		m:AddTag("BombCarrier")
		events.pickup(m)
		step(0)
		eq(rig.Lead.Transparency, 1)
		eq(rig.Cut.Transparency, 1)
		eq(rig.Socket.Split.Enabled, false)
		eq(gui.BR_CarryGlow.Clamp.Visible, false)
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
		eq(world:FindFirstChild("BR_CoreClamps"), nil)
		addRoot(bot)
		step(1)
		eq(shield.get(bot).hits, 0)
		eq(shield.get(bot).hitAt, nil)
		eq(world.BR_CoreClamps.Cut.Transparency, 0)
		drop(bot)
	end)
	test("a locked jaw clears the bomb in profile, exposed hips keep two outlined chevrons at 40 studs", function()
		local bot = body(1)
		addRoot(bot)
		cam.ViewportSize = r.Vector2.new(1920, 1080)
		cam.CFrame = r.CFrame.new(0, 0, 14)
		step(0)
		local rig = world.BR_CoreClamps
		eq(rig.Socket.Split.Enabled, false)
		eq(rig.Jaw.Size.X >= 1 and rig.Jaw.Size.Y >= 2.5, true)
		eq(rig.Rail.Size.X >= 0.45 and rig.Rail.Material ~= r.Enum.Material.Neon, true)
		local extent = (fx.JawSize.X * math.cos(fx.Tilt) + fx.JawSize.Y * math.sin(fx.Tilt)) / 2
		eq(fx.Radius - fx.Hover - fx.HitRecoil - extent > math.abs(bomb.CarryOffset.Position.Z) + 1.3, true)
		cam.CFrame = r.CFrame.new(0, 0, 40)
		bot:SetAttribute("BR_Shield", nil)
		step(0)
		step(fx.DropWait + 0.01)
		local lowY = rig.Catch.CFrame.Position.Y
		step(bomb.ShieldBreakSlow)
		eq(rig.Socket.Split.Enabled, false)
		eq(rig.Jaw.Transparency, 1)
		eq(rig.Catch.CFrame.Position.Y > lowY, true)
		local cuts = 0
		for _, p in rig:GetChildren() do
			if p.Name == "Cut" then
				eq(p.Transparency, 0)
				eq(p.Color, config.Palette.CoreGold)
				eq(pixels(p.Size.X, 40) >= 7 and pixels(p.Size.Y, 40) >= 22, true)
				cuts += 1
			end
		end
		eq(cuts, 4)
		eq(rig.Catch.Color, config.Palette.Gunmetal)
		drop(bot)
	end)
	test("attacker sees four released plates at 60 studs and hears one break, then the K.O. clears it", function()
		local bot = body(1)
		addRoot(bot)
		cam.CFrame = r.CFrame.new(0, 0, 60)
		cam.ViewportSize = r.Vector2.new(1920, 1080)
		local before = sounds
		step(0)
		local cue = { model = bot, left = 0, attacker = player.Character }
		events.cue("shieldHit", r.Vector3.zero, cue)
		bot:SetAttribute("BR_Shield", nil)
		step(0)
		local rig = world.BR_CoreClamps
		local split = rig.Socket.Split
		eq(split.Enabled and not split.AlwaysOnTop and split.LightInfluence == 0, true)
		local start = split.Size.X.Scale
		events.cue("shieldHit", r.Vector3.zero, cue)
		step(fx.BreakTime / 2)
		eq(split.Size.X.Scale > start and split.Size.X.Scale >= 3 * 4, true)
		eq(pixels(split.Size.X.Scale, 60) >= 200 and pixels(split.Size.Y.Scale, 60) >= 75, true)
		eq(#split:GetChildren(), 16)
		for _, bar in split:GetChildren() do
			eq(bar.BackgroundTransparency, 0)
			eq(bar.BackgroundColor3, if bar.ZIndex == 2 then config.Palette.CoreGold else config.Palette.Gunmetal)
		end
		local released = 0
		for _, p in rig:GetChildren() do
			if p.Name == "Jaw" then
				local at = p.CFrame.Position
				eq(math.abs(at.X) > split.Size.X.Scale / 2 and at.Y >= fx.Floor, true)
				eq(p.Material ~= r.Enum.Material.Neon, true)
				eq(p.Color, config.Palette.Gunmetal)
				eq(p.Transparency, 0)
				released += 1
			end
		end
		eq(released, 4)
		eq(rig.Rail.Color, config.Palette.CoreGold)
		local width = pixels(split.Size.X.Scale, 60)
		cam.CFrame = r.CFrame.new(0, 0, 120)
		cam.FieldOfView = config.Camera.FieldOfView + 8
		step(0)
		near(pixels(split.Size.X.Scale, 120), width, 0.01)
		cam.CFrame = r.CFrame.new(0, 0, 60)
		cam.FieldOfView = config.Camera.FieldOfView
		eq(sounds - before, 1)
		bot.Humanoid.Health = 0
		step(0)
		eq(world:FindFirstChild("BR_CoreClamps"), nil)
		eq(shield.get(bot), nil)
		drop(bot)
	end)
	test("LowSpec keeps the full span while dropping the leads and pins", function()
		local bot = body(1)
		addRoot(bot)
		player:SetAttribute("LowSpec", true)
		step(0)
		bot:SetAttribute("BR_Shield", nil)
		events.cue("shieldHit", r.Vector3.zero, { model = bot, left = 0 })
		step(0)
		step(fx.BracketSnap + 0.01)
		local rig = world.BR_CoreClamps
		eq(rig.Pin.Transparency == 1 and rig.Lead.Transparency == 1, true)
		eq(rig.Rail.Transparency == 0 and rig.Jaw.Transparency == 0, true)
		eq(rig.Socket.Split.Enabled and pixels(rig.Socket.Split.Size.X.Scale, 60) >= 200, true)
		eq(math.abs(rig.Jaw.CFrame.Position.X) > fx.Radius, true)
		player:SetAttribute("LowSpec", false)
		drop(bot)
	end)
	test("reduced motion keeps the split readable without throwing, low spec hides the pins", function()
		local m = body(1)
		addRoot(m)
		player.Character = m
		motion.ReducedMotionEnabled = true
		player:SetAttribute("LowSpec", true)
		local before = kicks
		step(0)
		local rig = world.BR_CoreClamps
		local pose = rig.Jaw.CFrame
		eq(rig.Pin.Transparency, 1)
		m:SetAttribute("BR_Shield", nil)
		step(0)
		step(fx.BreakTime / 2)
		eq(rig.Jaw.CFrame, pose)
		eq(rig.Socket.Split.Enabled, true)
		eq(pixels(rig.Socket.Split.Size.X.Scale, 60) >= 200, true)
		eq(rig.Lead.Transparency, 1)
		eq(kicks, before)
		eq(gui.BR_CarryGlow.Clamp.Visible, true)
		step(fx.BreakTime)
		eq(rig.Jaw.Transparency, 1)
		eq(rig.Socket.Split.Enabled, false)
		eq(rig.Cut.Transparency, 0)
		eq(gui.BR_CarryGlow.Clamp.Visible, false)
		drop(m)
		motion.ReducedMotionEnabled = false
		player:SetAttribute("LowSpec", false)
	end)

	test("first-person hooks reach past the menu at the top and bottom and leave the centre clear", function()
		local glow = gui.BR_CarryGlow
		eq(glow.DisplayOrder < 0, true)
		for _, size in { r.Vector2.new(1641, 659), r.Vector2.new(1920, 1080), r.Vector2.new(568, 280), r.Vector2.new(360, 640) } do
			cam.ViewportSize = size
			for _, mode in { "full", "low", "still" } do
				local m = body(1)
				addRoot(m)
				player.Character, fp = m, true
				player:SetAttribute("LowSpec", mode == "low")
				motion.ReducedMotionEnabled = mode == "still"
				step(0)
				m:SetAttribute("BR_Shield", nil)
				events.cue("shieldHit", r.Vector3.zero, { model = m, left = 0 })
				step(0)
				local last = 0
				for _, age in { 0, 0.1, 0.24, 0.4, 0.6 } do
					step(age - last)
					last = age
					local count = 0
					for _, plate in glow:GetChildren() do
						if plate.Name ~= "Clamp" then
							continue
						end
						count += 1
						local w, h = plate.Size.X.Offset, plate.Size.Y.Offset
						local angle = math.abs(math.rad(plate.Rotation))
						local edge = plate.Position.X
						local x = if edge.Scale == 0 then edge.Offset else -edge.Offset
						local reach = (x + (w * math.cos(angle) + h * math.sin(angle)) / 2) / size.X
						eq(plate.Visible and reach <= 0.25, true)
						if age == 0.1 or mode == "still" then
							near(reach, fx.EdgeReach, 0.005)
							eq(reach >= 0.2, true)
							eq(plate.BackgroundColor3, config.Palette.Gunmetal)
							eq(plate.Rail.BackgroundColor3, config.Palette.CoreGold)
							eq(plate.Rail.Size.X.Scale * w >= size.X * 0.03, true)
							eq(plate.Pin.Visible, mode == "full")
							if size.X == 1641 then
								-- The practice menu covers y=246..495 in the supplied wide view.
								local hook = plate.Hook
								local y = size.Y / 2 + plate.Position.Y.Offset
									+ (hook.Position.Y.Scale - 0.5) * h * math.cos(angle)
									+ (hook.Position.X.Scale - 0.5) * w * math.sin(math.rad(plate.Rotation))
								eq(y < 246 or y > 495, true)
							end
						elseif age >= 0.4 then
							eq(reach < 0.06, true)
						end
					end
					eq(count, 4)
				end
				step(fx.BreakTime - last + 0.01)
				eq(glow.Clamp.Visible, false)
				drop(m)
			end
		end
		fp, motion.ReducedMotionEnabled = false, false
		player:SetAttribute("LowSpec", false)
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
