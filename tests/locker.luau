-- Exercise the actual panel, CoreKit and turntable with Lune instances and manual UI events.
local r = require("@lune/roblox")
local fs = require("@lune/fs")
local luau = require("@lune/luau")

return function(suite, test, eq)
	suite("Locker UI")
	test("late profile, selection, pad confirmation, purchase, equip, reduced motion and cleanup", function()
		local env = table.clone(r)
		local function load(path)
			return luau.load(fs.readFile("src/" .. path .. ".luau"), { environment = env, debugName = path })()
		end
		local function signal()
			local event = {}
			function event:Connect(fn)
				self.fire = fn
				return { Disconnect = function() self.fire = nil end }
			end
			event.Once = event.Connect
			return event
		end
		for _, pair in { { "TextButton", "Activated" }, { "TextButton", "SelectionGained" },
			{ "Frame", "Destroying" }, { "ViewportFrame", "Destroying" }, { "Model", "DescendantAdded" } } do
			local events = {}
			r.implementProperty(pair[1], pair[2], function(instance)
				local key = instance:GetDebugId()
				events[key] = events[key] or signal()
				return events[key]
			end)
		end
		local resize, render, progress = signal(), signal(), signal()
		r.implementMethod("Frame", "GetPropertyChangedSignal", function() return resize end)
		env.Instance = { new = function(class)
			local instance = r.Instance.new(class)
			if class == "ViewportFrame" then
				instance.AbsoluteSize = r.Vector2.new(260, 200)
			end
			return instance
		end }
		local pose
		r.implementMethod("Model", "GetPivot", function() return r.CFrame.identity end)
		r.implementMethod("Model", "PivotTo", function(_, cf) pose = cf end)
		local cfg = load("shared/Config")
		local shared = {
			Config = cfg, HammerModel = load("shared/HammerModel"),
			Rules = { LockerRules = require("../src/shared/Rules/LockerRules") },
		}
		local gui, storage = {}, r.Instance.new("Folder")
		local services = {
			ReplicatedStorage = {
				WaitForChild = function() return shared end,
				FindFirstChild = function() return storage end,
			},
			GuiService = gui, RunService = { RenderStepped = render },
		}
		local reduced, denied, now = false, 0, 0
		local client = {
			Icons = {}, Controls = { gamepad = function() return true end },
			ShieldFx = { reducedMotion = function() return reduced end },
			ProgressUi = { changed = { Event = progress }, format = tostring },
			Fx = { ui = function(cue) eq(cue, "Denied") denied += 1 end },
		}
		env.game = { GetService = function(_, name) return services[name] end }
		env.script = { Parent = client }
		env.require = function(module) return module end
		env.os = { clock = function() return now end }
		client.CoreKit = load("client/CoreKit")
		client.ArtTemplates = load("client/ArtTemplates")
		client.HammerPreview = load("client/HammerPreview")
		local locker = load("client/LockerUi")
		local panel, body = r.Instance.new("Frame"), r.Instance.new("Frame")
		panel.Size, panel.AbsoluteSize = r.UDim2.fromOffset(700, 444), r.Vector2.new(700, 444)
		local close, grid = r.Instance.new("TextButton"), r.Instance.new("ScrollingFrame")
		body.Parent, close.Parent, grid.Parent = panel, body, body
		grid.CanvasPosition = r.Vector2.zero
		local requests = {}
		local remote = { FireServer = function(_, op, id) table.insert(requests, op .. "/" .. id) end }
		locker.mount(body, panel, close, grid, remote)
		local stage = body.Showcase
		local confirm, label = stage.Action.Face.Confirm, stage.Action.Face.Label
		eq(label.Text, "LOADING")
		eq(confirm.Selectable, false)
		local state = { loaded = true, owned = { classic = true, frost = true }, equipped = { skin = "frost" }, coins = 200 }
		client.ProgressUi.state = state
		progress.fire()
		eq(stage:FindFirstChild("Name").Text, "Frost")
		eq(label.Text, "EQUIPPED")
		grid.ember.ember.SelectionGained.fire()
		grid.ember.SelectedSkin.Activated.fire()
		eq(gui.SelectedObject, confirm)
		eq(#requests, 0)
		confirm.Activated.fire()
		eq(denied, 1)
		eq(label.Text, "NEED 1000")
		eq(#requests, 0)
		local view = stage.Turntable.Model
		eq(#stage.Turntable:GetChildren(), 1)
		eq(view.Hammer.Head.Color, cfg.HammerSkins.Styles.ember.Head)
		eq(view:FindFirstChildOfClass("Camera").CFrame.Position.Z > 0, true)
		state.coins = 1200
		progress.fire()
		eq(stage.Turntable.Model, view)
		eq(gui.SelectedObject, confirm)
		confirm.Activated.fire()
		eq(requests[1], "buy/ember")
		state.owned.ember = true
		progress.fire()
		eq(label.Text, "EQUIP")
		confirm.Activated.fire()
		eq(requests[2], "equip/ember")
		state.equipped.skin = "ember"
		progress.fire()
		eq(gui.SelectedObject, grid.ember.SelectedSkin)
		eq(label.Text, "EQUIPPED")
		grid.corebreaker.corebreaker.Activated.fire()
		eq(label.Text, "DAY 7")
		eq(confirm.Selectable, false)
		local art = shared.HammerModel.build(7, 1, cfg.Palette.WarmWhite).model
		art.Name, art.Parent = "HammerCoreBreaker", storage
		now = 1
		render.fire()
		eq(stage.Turntable.Model.HammerCoreBreaker.Head.Color, cfg.HammerSkins.Styles.corebreaker.Head)
		reduced = true
		render.fire()
		local still = pose
		now = 2
		render.fire()
		eq(pose, still)
		panel.Size = r.UDim2.fromOffset(320, 410)
		resize.fire()
		eq(grid.Position.Y.Offset > stage.Position.Y.Offset, true)
		eq(stage.Rarity.Text, "EXCLUSIVE")
		body.Destroying.fire()
		eq(render.fire, nil)
		eq(resize.fire, nil)
		eq(progress.fire, nil)
		panel:Destroy()
	end)
end
