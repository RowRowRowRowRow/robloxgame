--!strict
-- The touch buttons on real phone and tablet sizes: the actual module on Lune's instance tree.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local r = require("@lune/roblox")

return function(suite, test, eq, near)
	local env = table.clone(r)
	local function load(path: string)
		return luau.load(fs.readFile("src/" .. path .. ".luau"), { environment = env, debugName = path })()
	end
	local shared = { Config = load("shared/Config") }
	local playerGui = r.Instance.new("Folder")
	local now = 0
	local services = {
		ReplicatedStorage = { WaitForChild = function() return shared end },
		Players = { LocalPlayer = { WaitForChild = function() return playerGui end, PlayerGui = playerGui } },
	}
	local signals = {} -- button face -> what InputBegan and InputEnded are connected to
	for _, name in { "InputBegan", "InputEnded" } do
		r.implementProperty("TextButton", name, function(face)
			return { Connect = function(_, fn)
				signals[face.Parent.Name .. name] = fn
			end }
		end)
	end
	env.game = { GetService = function(_, name) return services[name] end }
	env.require = function(module) return module end
	env.os = { clock = function() return now end }
	local client: any = {
		HudView = {}, Icons = {
			ids = { swing = "swing", bash = "bash", parry = "parry", dash = "dash", blink = "blink", lock = "lock" },
			image = function(parent)
				local image = r.Instance.new("ImageLabel")
				image.Parent = parent
				return image
			end,
		},
		Screen = {
			size = function(gui) return gui.AbsoluteSize end, tv = function() return false end,
			scale = function() return 1 end, edge = function() return 0 end,
		},
	}
	env.script = { Parent = client }
	client.CoreKit = load("client/CoreKit")

	local function ability(id: string, title: string, state: string, left: number?, total: number?, charges: number?)
		return { id = id, title = title, key = "", state = state, left = left or 0, total = total or 0, charges = charges }
	end
	local ready = { ability("Swing", "SWING", "ready"), ability("Parry", "PARRY", "ready"), ability("Dash", "DASH", "ready"), ability("Skid", "SKID", "ready") }

	-- { name, width and height inside the safe area, jump button size }; the jump button sits where Roblox puts it.
	local screens = {
		{ "Galaxy A06", 705, 280, 70 }, { "iPhone 7", 667, 317, 70 }, { "iPhone 13", 750, 311, 70 },
		{ "iPhone 16 Pro Max", 832, 361, 70 }, { "Fire HD 10", 960, 542, 120 }, { "iPad 6", 1024, 710, 120 },
		{ "iPad Pro 13", 1376, 974, 120 },
	}
	local function mount(s: any, withJump: boolean)
		for _, child in playerGui:GetChildren() do
			child:Destroy()
		end
		local touch = load("client/TouchControls")
		touch.mount()
		local gui = playerGui.BombRushTouch
		gui.AbsoluteSize, gui.AbsolutePosition = r.Vector2.new(s[2], s[3]), r.Vector2.zero
		local small = s[4] == 70
		local at = if small then r.Vector2.new(s[2] - 95, s[3] - 90) else r.Vector2.new(s[2] - 170, s[3] - 210)
		if withJump then
			local touchGui, jump = r.Instance.new("ScreenGui"), r.Instance.new("ImageButton")
			touchGui.Name, jump.Name = "TouchGui", "JumpButton"
			jump.AbsolutePosition, jump.AbsoluteSize = at, r.Vector2.new(s[4], s[4])
			jump.Parent, touchGui.Parent = touchGui, playerGui
		end
		return touch, gui, at + r.Vector2.new(s[4], s[4]) / 2
	end

	suite("Touch buttons")
	test("every button is on screen, big enough for a thumb and clear of the others and of JUMP", function()
		for _, s in screens do
			for _, withJump in { true, false } do
				local touch, gui, jump = mount(s, withJump)
				touch.update(true, ready, false)
				eq(gui.Enabled, true)
				local circles = { { name = "Jump", at = jump, radius = s[4] / 2 } }
				for _, id in { "Swing", "Parry", "Dash", "Skid" } do
					local holder = gui[id]
					local size = holder.Size.X.Offset
					local at = r.Vector2.new(holder.Position.X.Offset, holder.Position.Y.Offset)
					local what = s[1] .. " " .. id
					eq(size >= 44, true, what .. " size")
					eq(at.X - size / 2 >= 0 and at.X + size / 2 <= s[2], true, what .. " across")
					eq(at.Y - size / 2 >= 0 and at.Y + size / 2 <= s[3], true, what .. " down")
					eq(at.X - size / 2 > s[2] * 0.4, true, what .. " clear of the thumbstick's side")
					for _, other in circles do
						eq((at - other.at).Magnitude >= size / 2 + other.radius + 2, true, what .. " over " .. other.name)
					end
					table.insert(circles, { name = id, at = at, radius = size / 2 })
				end
			end
		end
	end)
	test("a press and its release reach the handler once, one finger at a time", function()
		local touch, gui = mount(screens[1], true)
		local seen = {}
		touch.onPress("Swing", function(state)
			table.insert(seen, state)
		end)
		touch.update(true, ready, false)
		local first, second = { UserInputType = r.Enum.UserInputType.Touch }, { UserInputType = r.Enum.UserInputType.Touch }
		signals.SwingInputBegan(first)
		signals.SwingInputBegan(second)
		signals.SwingInputEnded(second)
		eq(#seen, 1)
		signals.SwingInputEnded(first)
		eq(#seen, 2)
		eq(seen[1] == r.Enum.UserInputState.Begin and seen[2] == r.Enum.UserInputState.End, true)
		signals.SwingInputBegan({ UserInputType = r.Enum.UserInputType.MouseMovement })
		eq(#seen, 2)
		-- Knocked out with a finger down: the next life's first press still counts.
		signals.SwingInputBegan(first)
		touch.update(false, ready, false)
		eq(gui.Enabled, false)
		touch.update(true, ready, false)
		signals.SwingInputBegan(second)
		eq(#seen, 4)
	end)
	test("cooldowns, charges, the carrier's locks and BASH all show", function()
		local touch, gui = mount(screens[1], true)
		touch.update(true, {
			ability("Swing", "BASH", "ready"), ability("Parry", "PARRY", "locked"),
			ability("Dash", "BLINK", "cooldown", 3, 6, 0), ability("Skid", "SKID", "ready"),
		}, true)
		eq(gui.Swing.Face.Verb.Text, "BASH")
		eq(gui.Swing.Face.BackgroundColor3, client.CoreKit.GOLD)
		eq(gui.Parry.Face.BackgroundColor3, client.CoreKit.LOCKED)
		local dash = gui.Dash
		eq(dash.Face.Secs.Text, "3.0")
		eq(dash.Face.Cover.Visible and dash.Face.Secs.Visible, true)
		eq(dash.Charges.Visible and dash.Charges.Text.Text, "0")
		near(dash.Face.Cover.UIGradient.Transparency.Keypoints[2].Time, 0.5, 0.03)
		eq(gui.Skid.Face.BackgroundColor3, client.CoreKit.GOLD) -- sliding
		touch.update(true, ready, false)
		eq(gui.Swing.Face.Verb.Text, "SWING")
		eq(dash.Face.Cover.Visible or dash.Charges.Visible, false)
	end)
end
