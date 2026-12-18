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
	test("signature effects reserve finishers for Exclusives and fit their particle budgets", function()
		local f = c.Fx
		for _, id in { "binary", "kiln", "prism", "tempest", "skipper", "victorylap" } do
			eq(f[id].Exclusive == true, c.Catalogue[id].item.rarity == "Exclusive")
			eq(f[id].Accent ~= nil and f[id].Accent ~= cfg.Palette.DangerRed, true)
		end
		local rink, lap = f.skipper, f.victorylap
		local wave = rink.Wave
		local rinkStart = f.Impact.Count + 2 * rink.Puff.Count + 6 * rink.Cannon.Count
		local lapStart = f.Impact.Count + 6 * lap.Cannon.Count
		eq(rinkStart + wave.Fans * (wave.Count + wave.Stars) <= f.ContactCap, true)
		eq(lapStart + lap.Firework.Count <= f.ContactCap, true)
		local function low(n)
			return math.floor(n * cfg.Performance.ParticleScale + 0.5)
		end
		eq(low(f.Impact.Count) + 2 * low(rink.Puff.Count) + 6 * low(rink.Cannon.Count) <= f.LowContactCap, true)
		eq(low(f.Impact.Count) + 6 * low(lap.Cannon.Count) <= f.LowContactCap, true)
		eq(f.Finale.Delay + f.Finale.Rise < f.Finale.Fade and f.Finale.Fade < f.Finale.Time, true)
	end)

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
	-- SkinFx has its own frame hook, and this stub RunService keeps only one: stub it here (Studio covers it).
	local skinFx = { dress = function() end, stroke = function() end, contact = function() return false end }
	env.script = { Parent = { Performance = performance, SkinFx = skinFx } }
	local pending = {}
	env.task = { delay = function(_, callback) table.insert(pending, callback) end }
	local clears, particles = 0, 0
	r.implementMethod("Trail", "Clear", function() clears += 1 end)
	r.implementMethod("ParticleEmitter", "Emit", function(_, n) particles += n end)
	local fx = loadModule("client/HammerFx")
	local locker = require("../src/shared/Rules/LockerRules")
	local progress = cfg.Progress
	env.script.Parent.ArtTemplates = loadModule("client/ArtTemplates")
	local preview = loadModule("client/HammerPreview")

	test("rarity order, contrast cues and complete skin catalogue", function()
		local ranks, colors, seen = {}, {}, {}
		local p = cfg.Palette
		eq(#c.Rarities, 5)
		for rank, title in { "Common", "Rare", "Epic", "Legendary", "Exclusive" } do
			local tier = c.Rarities[rank]
			eq(tier.title, title)
			ranks[title] = rank
			eq(typeof(tier.color), "Color3")
			eq(table.find(colors, tier.color), nil, title)
			table.insert(colors, tier.color)
			for _, reserved in { p.DangerRed, p.Orange, p.Blue, p.Green, p.Violet } do
				eq(tier.color == reserved, false, title)
			end
		end
		local last = 0
		for _, id in progress.SkinOrder do
			eq(seen[id], nil, id)
			seen[id] = true
			local item = progress.Items[id]
			eq(item.kind, "skin", id)
			eq(ranks[item.rarity] ~= nil, true, id)
			eq(ranks[item.rarity] >= last, true, id)
			last = ranks[item.rarity]
			local style = c.Styles[id]
			for _, key in { "Head", "Seam", "Tail" } do
				eq(typeof(style[key]), "Color3", id .. key)
			end
			eq(typeof(style.Speed), "NumberRange", id)
			eq(style.Width > 0 and style.Size > 0, true, id)
		end
		for id, item in progress.Items do
			eq(seen[id] == true, item.kind == "skin", id)
		end
		eq(progress.Items.corebreaker.rarity, "Exclusive")
		eq(progress.Items.corebreaker.price, nil)
		eq(progress.Items.corebreaker.source, "DAY 7")
		for day, reward in progress.Calendar do
			eq(reward.item == "corebreaker", day == 7)
		end
	end)

	test("catalogue publishes uploaded case skins and every Exclusive, none for direct sale", function()
		local rules = require("../src/shared/Rules/ProgressRules")
		local source = fs.readFile("src/shared/Config.luau")
		for _, mode in { "none", "hotdog", "all" } do
			-- Override just the input IDs so this still covers all stages after uploads.
			local fixture, changes = source:gsub("HammerIds = {.-}", function(block)
				return block:gsub("(%w+) = %d+", function(key)
					return key .. " = " .. (if mode == "all" or key == mode then "42" else "0")
				end)
			end)
			eq(changes, 1)
			local config = luau.load(fixture, { environment = env })()
			local skins, shop = config.HammerSkins, config.Progress
			local p = rules.new(shop)
			p.coins = 1000000
			local count, heads = 0, {}
			for id, spec in skins.Catalogue do
				count += 1
				local hidden = id == "skipper" or id == "victorylap"
				local live = hidden or mode == "all" or mode == id -- Exclusives are listed (never sold) before upload
				eq(skins.Models[id], "Hammer_" .. id)
				eq(typeof(spec.trim), "Color3")
				eq(typeof(skins.Styles[id].Head), "Color3")
				eq(table.find(heads, skins.Styles[id].Head), nil)
				table.insert(heads, skins.Styles[id].Head)
				eq(spec.item.price, nil, id)
				eq(spec.item.case, not hidden, id)
				eq(spec.item.rarity == "Exclusive", hidden, id)
				eq(shop.Items[id] ~= nil, live, id)
				eq(table.find(shop.SkinOrder, id) ~= nil, live, id)
				local before = p.coins
				eq(rules.buy(shop, p, id), false, id)
				eq(p.coins, before, id)
				p.owned[id] = live or nil
				eq(rules.equip(shop, p, id), live, id)
			end
			eq(count, 20)
			eq(#shop.SkinOrder, if mode == "all" then 25 elseif mode == "none" then 7 else 8)
			local rank = 0
			for _, id in shop.SkinOrder do
				local nextRank = locker.rank(skins.Rarities, shop.Items[id].rarity)
				eq(nextRank >= rank, true)
				rank = nextRank
			end
		end
	end)

	local function imported(skin, roles)
		-- Exercise the importer's private paint step without InsertService or a published model.
		local source = fs.readFile("src/server/ArtAssets.luau"):gsub("return ArtAssets%s*$", "return repair")
		local repair = luau.load(source, { environment = env })()
		local model = r.Instance.new("Model")
		for _, role in roles do
			local part = r.Instance.new("MeshPart")
			part.Name, part.Size, part.Parent = "BR_HammerCB_" .. role, r.Vector3.one, model
		end
		repair({
			GetScale = function() return 1 end,
			ScaleTo = function() end,
			GetDescendants = function() return model:GetDescendants() end,
		}, skin)
		return model
	end

	test("Stadium Frank keeps its bun and mustard when team glow changes in the locker", function()
		local model = imported("hotdog", { "Enamel", "Inlay", "Mustard", "HeadGlow", "FaceGlow" })
		local shown = preview.model("hotdog", model)
		eq(shown.BR_HammerCB_Enamel.Color, c.Styles.hotdog.Head)
		eq(shown.BR_HammerCB_Inlay.Color, c.Catalogue.hotdog.trim)
		eq(shown.BR_HammerCB_Mustard.Color, c.Styles.hotdog.Seam)
		eq(shown.BR_HammerCB_Mustard.Material, r.Enum.Material.SmoothPlastic)
		for _, name in { "BR_HammerCB_HeadGlow", "BR_HammerCB_FaceGlow" } do
			eq(model[name].Color, cfg.Palette.Orange)
			eq(shown[name].Color, cfg.Palette.WarmWhite)
			eq(shown[name].Material, r.Enum.Material.Neon)
		end
		model:Destroy()
		shown:Destroy()
	end)

	test("Core Breaker and Split Orbit retain gold while first-person team lights change", function()
		for _, skin in { "corebreaker", "binary" } do
			local roles = { "HeadShell", "HeadGlow", "FaceGlow", "Core" }
			if skin == "corebreaker" then table.insert(roles, "Livery") end
			local model = imported(skin, roles)
			model.BR_HammerCB_HeadShell.Name = "Head"
			local core = model.BR_HammerCB_Core
			eq(core.Material, r.Enum.Material.Neon)
			eq(core:GetAttribute("BR_Team"), nil)
			local team = {}
			fx.dress(model, skin, team)
			eq(#team, if skin == "corebreaker" then 3 else 2)
			for _, tint in { cfg.Palette.Green, cfg.Palette.Blue } do
				for _, part in team do part.Color = tint end
				eq(core.Color, cfg.Palette.CoreGold)
				eq(model.Head.Color, c.Styles[skin].Head)
				eq(model.BR_HammerCB_HeadGlow.Color, tint)
				eq(model.BR_HammerCB_FaceGlow.Color, tint)
				if skin == "corebreaker" then eq(model.BR_HammerCB_Livery.Color, tint) end
			end
			model:Destroy()
		end
	end)

	test("locker waits for ownership and sends case hammers to the cases", function()
		local state = { loaded = false }
		local function action(id)
			return locker.action(progress.Items[id], id, state)
		end
		eq(locker.action(progress.Items.classic, "classic", nil), "loading")
		eq(action("corebreaker"), "loading")
		state.loaded = true
		state.owned, state.equipped = { classic = true }, { skin = "classic" }
		eq(action("classic"), "equipped")
		eq(action("corebreaker"), "source")
		eq(action("ember"), "case")
		state.owned.corebreaker = true
		eq(action("corebreaker"), "equip")
		state.equipped.skin = "corebreaker"
		eq(action("corebreaker"), "equipped")
		eq(action("classic"), "equip")
	end)

	test("locker grid, preview, footer and selected card fit through phone and desktop breakpoints", function()
		local s = c.Showcase
		eq(locker.layout(s.Width, s.Height, 25).columns, 3)
		for _, w in { 280, 320, 390, 449, 450, 504, 614, s.Width } do
			for _, h in { s.MinHeight, 299, 307, 308, 339, 340, 390, s.Height } do
				local d = locker.layout(w, h, 25)
				eq(d.listH >= d.pitch and d.cellW >= 100, true)
				eq(d.listY + d.listH <= h - 82, true)
				eq(d.previewX + d.previewW <= w - 28 and d.previewH <= h - 82, true)
				eq(d.previewX >= d.listW or d.listY >= d.previewH, true)
				eq(d.infoW >= 120 and d.modelW >= 100 and d.modelH >= 50, true)
				eq(d.modelY == 0 or d.modelY + d.modelH <= d.previewH - (if d.blurb then 92 else 58), true)
				local offset = 0
				for _, i in { 1, 23, 25, 7, 2, 1 } do
					offset = locker.reveal(d, i, offset)
					local top = ((i - 1) // d.columns) * d.pitch
					eq(offset >= 0 and offset + d.listH <= d.canvasH, true)
					eq(offset <= top and offset + d.listH >= top + d.pitch, true)
				end
				eq(offset, 0)
			end
		end
	end)

	test("rarity title overshoots once and settles", function()
		local s = c.Showcase
		near(locker.pop(s, 0), s.PopFrom)
		near(locker.pop(s, s.PopTime * s.PopRise), s.PopPeak)
		near(locker.pop(s, s.PopTime), 1)
		near(locker.pop(s, 100), 1)
	end)

	test("thumbnail window covers partial rows, stays bounded and skips compact layouts", function()
		for _, size in { { 700, 444 }, { 544, 390 }, { 450, 364 }, { 390, 444 }, { 700, 300 } } do
			local d = locker.layout(size[1], size[2], 23)
			for y = -10, d.canvasH - d.listH + 10, 7 do
				local first, last = locker.thumbnailRange(d, y, 23)
				if d.pitch < 124 then
					eq(last < first, true)
				else
					eq(first >= 1 and last <= 23 and last - first + 1 <= 5 * d.columns, true)
					for i = 1, 23 do
						local top = ((i - 1) // d.columns) * d.pitch
						if top + d.pitch > y and top < y + d.listH then
							eq(i >= first and i <= last, true)
						end
					end
				end
			end
		end
	end)

	test("showcase paints the fallback and cloned art without touching the template", function()
		local template = r.Instance.new("Model")
		for _, name in { "Head", "BR_Hammer_FaceGlow", "BR_Hammer_HeadGlow" } do
			local part = r.Instance.new("Part")
			part.Name, part.Color, part.Parent = name, cfg.Palette.Blue, template
			part:SetAttribute("BR_Team", "glow")
		end
		for _, id in progress.SkinOrder do
			local built, art = preview.model(id, nil), preview.model(id, template)
			eq(built.Head.Color, c.Styles[id].Head)
			eq(built.FaceRim.Color, c.Styles[id].Seam)
			eq(built.Handle.Anchored, true)
			eq(art.Head.Color, c.Styles[id].Head)
			eq(art.BR_Hammer_FaceGlow.Color, c.Styles[id].Seam)
			eq(art.BR_Hammer_HeadGlow.Color, cfg.Palette.WarmWhite)
			eq(template.Head.Color, cfg.Palette.Blue)
			built:Destroy()
			art:Destroy()
		end
	end)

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
			eq(#team, 7)
			for _, part in { built.model.PanelL, built.model.PanelR, built.model.CollarGlow, built.ring } do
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
		-- Imported Neon stays fixed even if its name matches a fallback panel.
		local accent = r.Instance.new("MeshPart")
		accent.Name, accent.Material, accent.Parent = "PanelL", r.Enum.Material.Neon, model
		local team = {}
		fx.dress(model, "frost", team)
		eq(table.find(team, accent), nil)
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
		heartbeat(cfg.Performance.WarmupSeconds) -- loading time is not judged
		for _ = 1, cfg.Performance.SamplesToSwitch - 1 do heartbeat(cfg.Performance.SampleSeconds) end
		eq(performance.low(), false) -- the loading sample did not count toward the streak
		heartbeat(cfg.Performance.SampleSeconds)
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
