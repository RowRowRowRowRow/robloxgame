-- A player's new body: CharacterAdded comes with stand-in limbs, then Roblox swaps in the avatar's own and puts the
-- body in the world. The hammer and the armour have to end up on the limbs that stay (server/Combatant).
local r = require("@lune/roblox")
local fs = require("@lune/fs")
local luau = require("@lune/luau")

return function(suite, test, eq)
	suite("Respawn dress")
	local signals = {}
	local function signalOf(instance, name)
		local key = instance:GetDebugId() .. name
		local event = signals[key]
		if not event then
			event = { list = {} }
			function event:Connect(fn)
				local conn = { fn = fn }
				function conn.Disconnect()
					local at = table.find(event.list, conn)
					if at then
						table.remove(event.list, at)
					end
				end
				table.insert(event.list, conn)
				return conn
			end
			function event:Once(fn)
				local conn
				conn = event:Connect(function(...)
					conn.Disconnect()
					fn(...)
				end)
				return conn
			end
			signals[key] = event
		end
		return event
	end
	local function fire(instance, name, ...)
		for _, conn in table.clone(signalOf(instance, name).list) do
			conn.fn(...)
		end
	end
	for _, name in { "ChildAdded", "AncestryChanged", "DescendantAdded" } do
		pcall(r.implementProperty, "Model", name, function(instance) -- tests/locker registers DescendantAdded first
			return signalOf(instance, name)
		end)
	end
	pcall(r.implementMethod, "Model", "PivotTo", function() end)

	local env = table.clone(r)
	local function load(path)
		return luau.load(fs.readFile("src/" .. path .. ".luau"), { environment = env, debugName = path })()
	end
	local function noop() end
	local deferred = {}
	env.task = { defer = function(fn, ...) table.insert(deferred, { fn, ... }) end, spawn = noop, delay = noop, wait = noop }
	local function settle() -- the end of this step: everything deferred runs
		while #deferred > 0 do
			local job = table.remove(deferred, 1)
			job[1](table.unpack(job, 2))
		end
	end
	env.RaycastParams = { new = function() return {} end }
	local shared = {
		Config = load("shared/Config"),
		HammerModel = { build = function()
			local model, handle = r.Instance.new("Model"), r.Instance.new("Part")
			model.Name, handle.Name, handle.Parent = "Hammer", "Handle", model
			return { model = model, handle = handle }
		end },
		Net = { event = function() return { FireClient = noop } end },
		Knockback = {}, PressSurface = {},
		Rules = {
			AntiCheatRules = require("../src/shared/Rules/AntiCheatRules"),
			CombatRules = require("../src/shared/Rules/CombatRules"),
			MovementRules = require("../src/shared/Rules/MovementRules"),
		},
	}
	local services = {
		ReplicatedStorage = { WaitForChild = function() return shared end },
		CollectionService = { AddTag = function(_, m, tag) m:AddTag(tag) end, RemoveTag = function(_, m, tag) m:RemoveTag(tag) end },
		PhysicsService = { IsCollisionGroupRegistered = function() return true end, CollisionGroupSetCollidable = noop },
	}
	env.game = { GetService = function(_, name) return services[name] end }
	local worn = {} -- [body] = the hand its armour was fitted to
	env.script = { Parent = {
		ArtAssets = { hammer = function(id) return id end, clone = function() return nil end },
		Progress = { skin = function() return "classic" end },
		Gear = {
			dress = function(model) worn[model] = model:FindFirstChild("RightHand") end,
			strip = function(model) worn[model] = nil end,
		},
	} }
	env.require = function(module) return module end
	local Combatant = load("server/Combatant")

	local world = r.Instance.new("Folder")
	local function limb(name)
		local p = r.Instance.new("Part")
		p.Name = name
		return p
	end
	local function newBody()
		local m = r.Instance.new("Model")
		r.Instance.new("Humanoid").Parent = m
		limb("HumanoidRootPart").Parent = m
		limb("RightHand").Parent = m
		return m
	end
	local function swapHand(m)
		m.RightHand:Destroy()
		local hand = limb("RightHand")
		hand.Parent = m
		fire(m, "ChildAdded", hand)
		return hand
	end
	local function enter(m)
		m.Parent = world
		fire(m, "AncestryChanged", m, world)
	end
	local function hammers(m)
		local n, hand = 0, nil
		for _, d in m:GetChildren() do
			if d.Name == "Hammer" then
				n += 1
				hand = d.Handle.BR_GripWeld.Part0
			end
		end
		return n, hand
	end
	local function player()
		return Combatant.new("P1", "Row", { UserId = 1 }, "Orange", r.Color3.new(1, 0.5, 0))
	end

	test("a new body is dressed on the avatar's own limbs, not the stand-ins", function()
		local c, m = player(), newBody()
		c:attach(m)
		eq(m:HasTag("BR_Combatant"), true) -- in play at once, whatever it wears
		local hand = swapHand(m)
		enter(m)
		settle()
		local n, held = hammers(m)
		eq(n, 1)
		eq(held, hand)
		eq(worn[m], hand)
	end)

	test("a body with no swap is dressed once it is in the world, after its limbs are scaled", function()
		local c, m = player(), newBody()
		c:attach(m)
		settle()
		eq(hammers(m), 0)
		enter(m)
		settle()
		eq(hammers(m), 1)
		eq(worn[m], m.RightHand)
	end)

	test("a body already in the world is dressed at once, and again if a limb is swapped later", function()
		local c, m = player(), newBody()
		m.Parent = world
		c:attach(m)
		eq(hammers(m), 1)
		local hand = swapHand(m)
		settle()
		local n, held = hammers(m)
		eq(n, 1)
		eq(held, hand)
		eq(worn[m], hand)
	end)

	test("nothing goes back on after leaving play, on an old body, or on one knocked out", function()
		local c, m = player(), newBody()
		c:attach(m)
		enter(m)
		c:detachVisuals()
		settle()
		eq(hammers(m), 0)
		eq(worn[m], nil)

		local old, new = newBody(), newBody()
		c:attach(old)
		enter(old)
		c:attach(new)
		enter(new)
		settle()
		eq(hammers(old), 0)
		eq(hammers(new), 1)

		c.knockedOut = true
		local before = new.Hammer
		swapHand(new)
		settle()
		eq(new.Hammer, before)
	end)

	test("an avatar item named Hammer is kept, and the player still gets a hammer", function()
		local c, m = player(), newBody()
		local item = r.Instance.new("Accessory")
		item.Name, item.Parent = "Hammer", m
		c:attach(m)
		enter(m)
		settle()
		eq(item.Parent, m)
		eq(m.Hammer:HasTag("Hammer"), true)
		eq(m.Hammer.Handle.BR_GripWeld.Part0, m.RightHand)
	end)

	test("a hammer still out when you leave play is back in hand the next time, on the same body", function()
		local c, m = player(), newBody()
		m.Parent = world
		c:attach(m)
		c:throwHammer(10)
		eq(m:GetAttribute("BR_HammerThrown"), true)
		swapHand(m) -- dressed again meanwhile: still out
		settle()
		eq(m.Hammer.Handle.Transparency, 1)
		c:detachVisuals()
		player():attach(m)
		eq(m:GetAttribute("BR_HammerThrown"), nil)
		eq(m.Hammer.Handle.Transparency, 0)
	end)

	test("a bot is dressed before its body enters the world", function()
		local c, m = Combatant.new("B1", "Sage", nil, "Blue", r.Color3.new(0, 0.5, 1)), newBody()
		c:attach(m)
		eq(hammers(m), 1)
		eq(worn[m], m.RightHand)
	end)
end
