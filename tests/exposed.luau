--!strict
-- The carrier's screen with the shield gone: the pure timeline, then the client module on Lune's instance tree.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local r = require("@lune/roblox")
local Rules = require("../src/shared/Rules/ExposedRules")

return function(suite, test, eq, near)
	local env = table.clone(r)
	local function load(path: string)
		return luau.load(fs.readFile("src/" .. path .. ".luau"), { environment = env, debugName = path })()
	end
	local config = load("shared/Config")
	local E = config.ExposedFx
	local WIDE = 16 / 9
	local OPENED = E.Slam + E.Shut

	-- Where a leaf's edge crosses the line from the centre at `angle` (nil: it doesn't face that way).
	local function reach(leafAngle: number, back: number, angle: number): number?
		local c = math.cos(math.rad(leafAngle - angle))
		return if c > 0.05 then back / c else nil
	end

	suite("ExposedRules")
	test("the leaves shut completely, then clear the middle of the screen", function()
		for angle = 0, 350, 10 do
			local shut = math.huge
			for i = 1, 8 do
				local a, back = Rules.leaf(E, i, OPENED - 1e-4, WIDE, 1, 0)
				shut = math.min(shut, reach(a, back, angle) or math.huge)
			end
			eq(shut < 0.6, true)
		end
		for _, aspect in { 4 / 3, WIDE, 19.5 / 9, 21 / 9 } do
			for _, pressure in { 0, 1 } do
				for i = 1, 8 do
					for t = OPENED + E.Open, 3, 0.05 do
						local a, back = Rules.leaf(E, i, t, aspect, 1, pressure)
						-- The middle 60% of the width and height (the play space), less the leaf's own bend.
						local box = 0.6 * Rules.support(a, aspect)
						eq(back - E.Clench - E.Breath > box, true)
					end
				end
			end
		end
	end)
	test("every leaf shows in its corner at rest, on any screen, and further in on a dying fuse", function()
		for _, aspect in { 4 / 3, WIDE, 21 / 9 } do
			for i = 1, 8 do
				local a, fresh = Rules.leaf(E, i, math.huge, aspect, 1, 0)
				local _, late = Rules.leaf(E, i, math.huge, aspect, 1, 1)
				eq(fresh < Rules.support(a, aspect), true)
				eq(late < fresh, true)
			end
		end
	end)
	test("no leaf jumps between one stage and the next", function()
		for i = 1, 8 do
			for _, at in { E.Slam, OPENED, OPENED + E.Open, Rules.breakTime(E) } do
				local a0, b0 = Rules.leaf(E, i, at - 1e-5, WIDE, 1, 0.3)
				local a1, b1 = Rules.leaf(E, i, at + 1e-5, WIDE, 1, 0.3)
				near(a0, a1, 0.05)
				near(b0, b1, 0.01)
			end
		end
	end)
	test("the leaves cover the view for no longer than a blink", function()
		eq(E.Shut + E.Slam <= 0.15, true)
		local _, back = Rules.leaf(E, 1, OPENED + E.Open * 0.5, WIDE, 1, 0)
		eq(back > 4.5, true)
	end)
	test("the flash is thin enough to see through a quarter of a second after the hit", function()
		local light = Rules.light(E, 0.25, 0, 0)
		eq(light.flash * E.FlashPeak < 0.25, true)
	end)
	test("one flash, then calm; brighter as the fuse goes; red only at the end", function()
		eq(Rules.light(E, 0, 0, 0).flash, 0)
		eq(Rules.light(E, OPENED, 0, 0).flash, 1)
		local last = 1
		for t = OPENED, 2, 0.02 do
			local flash = Rules.light(E, t, 0, 0).flash
			eq(flash <= last, true)
			last = flash
		end
		eq(last, 0)
		near(Rules.light(E, math.huge, 0, 0).spill, E.SpillRest)
		near(Rules.light(E, math.huge, 1, 0).spill, E.SpillLate)
		eq(Rules.heat(E, E.LowTime), 0)
		eq(Rules.heat(E, E.LowTime / 2), 1)
		eq(Rules.heat(E, math.huge), 0)
		eq(Rules.pressure(1), 0)
		eq(Rules.pressure(0), 1)
	end)
	test("scraps fly every way round", function()
		local quarters = {}
		for n = 1, E.Scraps do
			local angle = Rules.scrap(n, E.Scraps)
			quarters[math.floor(angle / (math.pi / 2)) % 4] = true
		end
		for q = 0, 3 do
			eq(quarters[q], true)
		end
	end)

	suite("ExposedFx")
	local now, shield, fuse, still, first = 0, nil :: any, nil :: any, false, false
	local world = r.Instance.new("Workspace")
	local cam = r.Instance.new("Camera")
	cam.ViewportSize = r.Vector2.new(1600, 900)
	world.CurrentCamera = cam
	local player, gui, lighting = r.Instance.new("Player"), r.Instance.new("PlayerGui"), r.Instance.new("Folder")
	gui.Parent = player
	local stepFx: (number) -> ()
	local shakes = 0
	local state = { overlayOpen = false }
	local input = { PreferredInput = r.Enum.PreferredInput.KeyboardAndMouse }
	local shared = { Config = config, Rules = { ExposedRules = Rules } }
	local services = {
		ReplicatedStorage = { WaitForChild = function() return shared end },
		Players = { LocalPlayer = player }, Workspace = world, Lighting = lighting, UserInputService = input,
		ContentProvider = { PreloadAsync = function() end },
		RunService = { BindToRenderStep = function(_, _, _, f) stepFx = f end },
	}
	env.game = { GetService = function(_, name) return services[name] end }
	env.os = { clock = function() return now end }
	env.task = { spawn = function(f) f() end }
	env.require = function(m) return m end
	env.script = { Parent = {
		BombVisuals = {
			myCarriedBomb = function() return fuse end,
			fuseShare = function(b) return if b then b:GetAttribute("BR_FuseLeft") / config.Bomb.FuseDuration else 1 end,
		},
		CameraController = {
			baseCFrame = function() return cam.CFrame end,
			isFirstPersonActive = function() return first end,
			shake = function() shakes += 1 end,
		},
		ShieldFx = { get = function() return shield end, reducedMotion = function() return still end },
		State = state,
	} }
	local real = table.clone(E.Art)
	test("without its art the effect stays off", function()
		E.Art.BodyL = ""
		local fx = load("client/ExposedFx")
		fx.start()
		eq(stepFx, nil)
		eq(fx.active(), false)
		E.Art.BodyL = real.BodyL
	end)
	for key, id in E.Art do
		E.Art[key] = if id == "" then "rbxassetid://1" else id
	end
	local fx = load("client/ExposedFx")
	fx.start()
	local function step(dt)
		now += dt
		stepFx(dt)
	end
	local me, root = r.Instance.new("Model"), r.Instance.new("Part")
	me.Parent, root.Name, root.Parent = world, "HumanoidRootPart", me
	player.Character = me
	local function breakShield()
		shield = { hits = 0, hitAt = now }
	end
	local function lose()
		shield = nil
		step(0.01)
		step(E.Leave + 0.05)
	end
	fuse = r.Instance.new("Part")
	fuse:SetAttribute("BR_FuseLeft", config.Bomb.FuseDuration)

	test("nothing on screen without the bomb or behind a whole shield", function()
		step(1)
		eq(gui:FindFirstChild("BR_Exposed"), nil)
		shield = { hits = 1 }
		step(1)
		eq(fx.active(), false)
		eq(gui:FindFirstChild("BR_Exposed"), nil)
	end)
	test("a break draws eight leaves under the HUD, shakes once and settles; losing the bomb clears it all", function()
		breakShield()
		step(OPENED - 0.01) -- shut: each leaf keeps its leading half, and the cap closes the ring
		local screen = gui.BR_Exposed
		eq(screen.Cap.Visible and screen.Last.Visible, true)
		near(screen.Leaf.BodyL.Size.X.Scale, 1.75)
		eq(screen.Enabled and fx.active(), true)
		eq(screen.DisplayOrder < 0, true)
		local n = 0
		for _, c in screen:GetChildren() do
			n += if c.Name == "Leaf" then 1 else 0
		end
		eq(n, 8)
		for _ = 1, 100 do
			step(0.02)
		end
		eq(shakes, 1)
		near(screen.Leaf.BodyL.Size.X.Scale, 10.24)
		eq(screen.Flash.Visible or screen.Star.Visible or screen.Cap.Visible or screen.Last.Visible, false)
		for _, c in screen:GetChildren() do
			if c.Name == "Scrap" then
				eq(c.Visible, false)
			end
		end
		eq(gui.BR_ExposedStar.Enabled, true)
		eq(gui.BR_ExposedStar.AlwaysOnTop, false)
		lose()
		eq(screen.Enabled or gui.BR_ExposedStar.Enabled or lighting.BR_ExposedGrade.Enabled or fx.active(), false)
	end)
	test("the fuse burns along the leaves and turns red only at the end", function()
		breakShield()
		step(3)
		local leaf = gui.BR_Exposed.Leaf
		local full = leaf.FuseL.UIGradient.Offset.X
		eq(leaf.FuseL.ImageColor3, E.Gold)
		fuse:SetAttribute("BR_FuseLeft", config.Bomb.FuseDuration / 2)
		step(0.02)
		eq(leaf.FuseL.UIGradient.Offset.X < full, true)
		eq(leaf.FuseL.ImageColor3, E.Gold)
		fuse:SetAttribute("BR_FuseLeft", E.LowTime / 4)
		step(0.02)
		eq(leaf.FuseL.ImageColor3, config.Palette.DangerRed)
		fuse:SetAttribute("BR_FuseLeft", config.Bomb.FuseDuration)
		lose()
	end)
	test("reduced motion: settled at once, no flash, scraps, shake or camera swing", function()
		still, shakes = true, 0
		breakShield()
		step(E.Slam + E.Shut + 0.02)
		local screen = gui.BR_Exposed
		eq(screen.Flash.Visible or screen.Star.Visible or screen.Cap.Visible or screen.Last.Visible, false)
		eq(lighting.BR_ExposedGrade.Brightness, 0)
		eq(shakes, 0)
		local at = screen.Leaf.Position
		step(0.4)
		eq(screen.Leaf.Position, at)
		still = false
		lose()
	end)
	test("a break missed while away starts settled; a new pickup starts over", function()
		shield, shakes = { hits = 0 }, 0
		step(0.02)
		eq(gui.BR_Exposed.Enabled, true)
		eq(gui.BR_Exposed.Flash.Visible, false)
		eq(shakes, 0)
		shield = { hits = 1 } -- a refill
		step(0.02)
		eq(fx.active(), false)
		breakShield() -- and gone again while the leaves are still leaving
		step(E.Slam + E.Shut + 0.01)
		eq(gui.BR_Exposed.Flash.Visible, true)
		eq(shakes, 1)
		lose()
	end)
	test("losing the bomb mid-slam cancels the burst; so does reduced motion turned on as it leaves", function()
		for _, reduced in { false, true } do
			shakes = 0
			breakShield()
			step(0.04)
			shield = nil
			step(0.01)
			still = reduced
			for _ = 1, 12 do
				step(0.015)
				eq(gui.BR_Exposed.Flash.Visible or gui.BR_Exposed.Star.Visible, false)
			end
			step(E.Leave)
			eq(gui.BR_Exposed.Enabled, false)
			eq(shakes, 0)
			still = false
		end
	end)
	test("losing the bomb at the peak of the flash puts it out as fast as a full break does", function()
		breakShield()
		step(E.Slam + E.Shut)
		eq(gui.BR_Exposed.Flash.Visible, true)
		shield = nil
		step(0.001)
		step(0.13)
		eq(1 - gui.BR_Exposed.Flash.ImageTransparency < 0.25, true)
		step(E.Leave)
	end)
	test("a body that streams out clears the screen, and comes back settled", function()
		breakShield()
		step(1)
		me.Parent = r.Instance.new("Folder")
		step(0.01)
		step(E.Leave + 0.05)
		eq(gui.BR_Exposed.Enabled, false)
		me.Parent = world
		shield = { hits = 0 }
		step(0.01)
		eq(gui.BR_Exposed.Enabled, true)
		eq(gui.BR_Exposed.Flash.Visible, false)
		lose()
	end)
	test("no shake for a break behind a menu", function()
		shakes, state.overlayOpen = 0, true
		breakShield()
		step(E.Slam + E.Shut + 0.01)
		eq(shakes, 0)
		state.overlayOpen = false
		step(0.02)
		eq(shakes, 0)
		lose()
	end)
	test("a menu hides the arena light and grade; an ending under it leaves nothing behind", function()
		breakShield()
		step(1)
		state.overlayOpen = true
		step(0.02)
		eq(gui.BR_ExposedStar.Enabled or lighting.BR_ExposedGrade.Enabled, false)
		lose()
		gui.BR_Exposed.Enabled = true -- what UiVisibility does as the menu closes
		state.overlayOpen = false
		step(0.02)
		eq(gui.BR_Exposed.Enabled, false)
	end)
	test("first person lights the ball in your hand; a phone shows less of the leaves", function()
		local held, ball, sphere = r.Instance.new("Folder"), r.Instance.new("Model"), r.Instance.new("Part")
		held.Name, held.Parent, ball.Name, ball.Parent, sphere.Parent = "BR_CarryView", world, "BR_CarryBall", held, ball
		ball.PrimaryPart, sphere.Name, fuse.Name = sphere, "Ball", "Bomb"
		first = true
		breakShield()
		step(3)
		eq(gui.BR_ExposedStar.Adornee.Name, "Ball")
		first = false
		step(0.02)
		eq(gui.BR_ExposedStar.Adornee.Name, "Bomb")
		cam.ViewportSize = r.Vector2.new(2560, 1080) -- ultrawide: the leaves carry on past their left images
		step(0.02)
		eq(gui.BR_Exposed.Leaf.Far.Visible, true)
		eq(gui.BR_Exposed.Leaf.FuseL.UIGradient.Offset.X > 0.5, true) -- a full fuse is lit to its end
		cam.ViewportSize = r.Vector2.new(1600, 900)
		step(0.02)
		eq(gui.BR_Exposed.Leaf.Far.Visible, false)
		local _, desk = Rules.leaf(E, 1, math.huge, WIDE, 1, 0)
		local _, phone = Rules.leaf(E, 1, math.huge, WIDE, E.TouchBite, 0)
		eq(phone > desk, true)
		lose()
	end)
end
