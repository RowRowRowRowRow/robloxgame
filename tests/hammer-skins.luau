-- Lune's Roblox datatypes and instance tree, with only the engine callbacks stubbed.
local r = require("@lune/roblox")
local fs = require("@lune/fs")
local luau = require("@lune/luau")

return function(suite, test, eq, near)
	suite("Hammer skins")
	local env = table.clone(r)
	local function loadModule(path)
		return luau.load(fs.readFile("src/" .. path .. ".luau"), { environment = env, debugName = path })()
	end
	local cfg = loadModule("shared/Config")
	local hammer = loadModule("shared/HammerModel")
	local c = cfg.HammerSkins
	local now = 0
	env.os = { clock = function() return now end }
	local frame = {}
	local heartbeat, nextFrame
	frame.RenderStepped = { Connect = function(_, fn) nextFrame = fn end }
	frame.Heartbeat = { Connect = function(_, fn) heartbeat = fn end }
	local world = {
		Terrain = r.Instance.new("Terrain"),
		CurrentCamera = { CFrame = r.CFrame.identity },
		GetDescendants = function() return {} end,
		DescendantAdded = { Connect = function() end },
	}
	local shared = { Config = cfg, HammerModel = hammer }
	local services = {
		ReplicatedStorage = { WaitForChild = function() return shared end },
		RunService = frame, Workspace = world, Lighting = { GetChildren = function() return {} end },
		Players = {},
	}
	env.game = { GetService = function(_, name) return services[name] end }
	env.require = function(module) return module end
	local performance = loadModule("client/Performance")
	env.script = { Parent = { Performance = performance } }
	local pending = {}
	env.task = { delay = function(_, callback) table.insert(pending, callback) end }
	local clears, particles = 0, 0
	r.implementMethod("Trail", "Clear", function() clears += 1 end)
	r.implementMethod("ParticleEmitter", "Emit", function(_, n) particles += n end)
	local fx = loadModule("client/HammerFx")

	test("every shop skin has a distinct head and avoids warning red", function()
		local heads = {}
		for id, item in cfg.Progress.Items do
			if item.kind == "skin" then
				local style = c.Styles[id]
				eq(style ~= nil, true, id)
				eq(table.find(heads, style.Head), nil)
				table.insert(heads, style.Head)
				for _, color in { style.Head, style.Seam, style.Tail } do
					eq(color == cfg.Palette.DangerRed, false)
				end
			end
		end
		eq(fx.skin(nil), "classic")
		local model = r.Instance.new("Model")
		model:SetAttribute("BR_HammerSkin", "dash")
		eq(fx.skin(model), "classic")
	end)

	test("skin swaps reuse one ribbon and leave fallback team accents intact", function()
		local built = hammer.build(7, 1, cfg.Palette.Green)
		local first
		for id, style in c.Styles do
			built.model:SetAttribute("BR_HammerSkin", id)
			local team = {}
			local trail = fx.dress(built.model, fx.skin(built.model), team)
			first = first or trail
			eq(trail, first)
			eq(trail.Enabled, false)
			eq(built.head.Color, style.Head)
			eq(built.model.FaceRim.Color, style.Seam)
			for _, part in { built.model.PanelL, built.model.CollarGlow, built.ring } do
				eq(part.Color, cfg.Palette.Green)
				eq(table.find(team, part) ~= nil, true)
			end
			fx.stroke(trail, true, true)
			near(trail.Lifetime, c.ViewTrailLife)
			local before = clears
			fx.clear(trail)
			eq(clears, before + 1)
			eq(trail.Enabled, false)
		end
	end)

	test("normalized art shell and face take the skin, glow strips take the team", function()
		local model = r.Instance.new("Model")
		for _, name in { "Head", "BR_Hammer_FaceGlow_01", "BR_Hammer_HeadGlow", "BR_Hammer_PommelGlow" } do
			local part = r.Instance.new("MeshPart")
			part.Name, part.Size, part.Parent = name, r.Vector3.one, model
			part:SetAttribute("BR_Team", if name == "Head" then "paint" else "glow")
		end
		local team = {}
		fx.dress(model, "frost", team)
		for _, part in team do part.Color = cfg.Palette.Orange end
		eq(model.Head.Color, c.Styles.frost.Head)
		eq(model.BR_Hammer_FaceGlow_01.Color, c.Styles.frost.Seam)
		eq(model.BR_Hammer_HeadGlow.Color, cfg.Palette.Orange)
		eq(model.BR_Hammer_PommelGlow.Color, cfg.Palette.Orange)
	end)

	test("hammer burst and frame limits reset on the next frame", function()
		local emitter = r.Instance.new("ParticleEmitter")
		particles = 0
		performance.emitHammer(emitter, 1000)
		eq(particles, c.BurstCap)
		for _ = 1, 20 do performance.emitHammer(emitter, 1000) end
		eq(particles, c.FrameCap)
		nextFrame()
		performance.emitHammer(emitter, 1)
		eq(particles, c.FrameCap + 1)
		for _ = 1, 30 do
			nextFrame()
			performance.emitHammer(emitter, 1000)
		end
		eq(particles, c.SecondCap)
		now += 1
	end)

	test("first-person impact keeps 40 sparks and 24 streaks even during a full contact frame", function()
		local emitter = r.Instance.new("ParticleEmitter")
		nextFrame()
		for _ = 1, 4 do performance.emitHammer(emitter, c.KOCount) end
		particles = 0
		performance.emitHammer(emitter, cfg.ViewModel.Sparks, true)
		eq(particles, 40)
		performance.emitHammer(emitter, cfg.ViewModel.Streaks, true)
		eq(particles, 64)
		eq(performance.emitHammer(emitter, 1, true), false)
		nextFrame()
		performance.emitHammer(emitter, 1000, true)
		eq(particles, 104)
	end)

	test("Thunderclap bolt only on K.O., distance cull and complete cleanup", function()
		local attacker = r.Instance.new("Model")
		local built = hammer.build(7, 1, cfg.Palette.Blue)
		built.model:SetAttribute("BR_HammerSkin", "thunder")
		built.model.Parent = attacker
		nextFrame()
		particles = 0
		fx.contact(r.Vector3.one * c.MaxDistance, attacker, true)
		eq(particles, 0)
		fx.contact(r.Vector3.zero, attacker, false)
		eq(#world.Terrain:GetChildren(), 1)
		fx.contact(r.Vector3.zero, attacker, true)
		eq(particles, c.ImpactCount + c.KOCount)
		eq(#world.Terrain:GetChildren(), 2 + #c.BoltPath)
		for _, callback in pending do callback() end
		table.clear(pending)
		eq(#world.Terrain:GetDescendants(), 0)
	end)

	test("low FPS shortens ribbons and reduces bursts", function()
		now += 1
		performance.start()
		for _ = 1, cfg.Performance.SamplesToSwitch do heartbeat(cfg.Performance.SampleSeconds) end
		eq(performance.low(), true)
		local trail = r.Instance.new("Trail")
		fx.stroke(trail, true, false)
		near(trail.Lifetime, c.TrailLife * c.LowTrailScale)
		fx.clear(trail)
		local folder = r.Instance.new("Folder")
		for i = 1, c.LowTrailCap do
			local remote = r.Instance.new("Trail")
			remote.Enabled = false
			remote.Parent = folder
			fx.stroke(remote, true, false)
			eq(remote.Enabled, i < c.LowTrailCap)
		end
		fx.stroke(trail, true, true)
		eq(trail.Enabled, true)
		nextFrame()
		particles = 0
		local emitter = r.Instance.new("ParticleEmitter")
		performance.emitHammer(emitter, c.ImpactCount)
		eq(particles, 4)
		for _ = 1, 20 do performance.emitHammer(emitter, 1000) end
		eq(particles, c.LowFrameCap)
		particles = 0
		performance.emitHammer(emitter, cfg.ViewModel.Sparks, true)
		eq(particles, 16)
		performance.emitHammer(emitter, cfg.ViewModel.Streaks, true)
		eq(particles, 26)
	end)
end
