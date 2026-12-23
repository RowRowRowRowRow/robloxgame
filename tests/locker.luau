-- Exercise the actual panel, CoreKit and turntable with Lune instances and manual UI events.
local r = require("@lune/roblox")
local fs = require("@lune/fs")
local luau = require("@lune/luau")

return function(suite, test, eq)
	suite("Locker UI")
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
	local resize, poses, calls = signal(), {}, {}
	r.implementMethod("Frame", "GetPropertyChangedSignal", function() return resize end)
	pcall(r.implementMethod, "Model", "GetPivot", function() return r.CFrame.identity end) -- tests/shield registers the same one first
	r.implementMethod("Model", "PivotTo", function(model, cf)
		local key = model:GetDebugId()
		poses[key] = cf
		calls[key] = (calls[key] or 0) + 1
	end)

	local function mount()
		local env = table.clone(r)
		local function load(path)
			local source = fs.readFile("src/" .. path .. ".luau")
			if path == "shared/Config" then
				source = source:gsub("HammerIds = {.-}", function(block)
					return block:gsub("= %d+", "= 42")
				end)
			end
			return luau.load(source, { environment = env, debugName = path })()
		end
		local render, progress = signal(), signal()
		env.Instance = { new = function(class)
			local instance = r.Instance.new(class)
			if class == "ViewportFrame" then
				instance.AbsoluteSize = r.Vector2.new(260, 200)
			end
			return instance
		end }
		local ui = { poses = poses, calls = calls, now = 0, cases = 0, reduced = false }
		local cfg = load("shared/Config")
		local shared = {
			Config = cfg, HammerModel = load("shared/HammerModel"), HammerRigs = load("shared/HammerRigs"),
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
		local client = {
			Icons = {}, Controls = { gamepad = function() return true end },
			ShieldFx = { reducedMotion = function() return ui.reduced end },
			RarityFx = { apply = function() end, animated = function(r) return r == "Legendary" or r == "Exclusive" end }, -- its own frame hook would take the stub's only slot
			ProgressUi = { changed = { Event = progress }, format = tostring },
		}
		env.game = { GetService = function(_, name) return services[name] end }
		env.script = { Parent = client }
		env.require = function(module) return module end
		env.os = { clock = function() return ui.now end }
		client.CoreKit = load("client/CoreKit")
		client.ArtTemplates = load("client/ArtTemplates")
		client.HammerMotion = load("client/HammerMotion")
		client.HammerPreview = load("client/HammerPreview")
		local locker = load("client/LockerUi")
		local panel, body = r.Instance.new("Frame"), r.Instance.new("Frame")
		panel.Size, panel.AbsoluteSize = r.UDim2.fromOffset(700, 444), r.Vector2.new(700, 444)
		local close, grid = r.Instance.new("TextButton"), r.Instance.new("ScrollingFrame")
		body.Parent, close.Parent, grid.Parent = panel, body, body
		grid.CanvasPosition = r.Vector2.zero
		local requests = {}
		local remote = { FireServer = function(_, op, id) table.insert(requests, op .. "/" .. id) end }
		locker.mount(body, panel, close, grid, remote, function() ui.cases += 1 end)
		ui.resize, ui.render, ui.progress = resize, render, progress
		ui.cfg, ui.shared, ui.client, ui.gui = cfg, shared, client, gui
		ui.panel, ui.body, ui.grid, ui.storage, ui.requests = panel, body, grid, storage, requests
		return ui
	end

	test("late profile, selection, pad confirmation, purchase, equip, reduced motion and cleanup", function()
		local ui = mount()
		local resize, render, progress = ui.resize, ui.render, ui.progress
		local cfg, shared, client, gui = ui.cfg, ui.shared, ui.client, ui.gui
		local panel, body, grid, storage, requests = ui.panel, ui.body, ui.grid, ui.storage, ui.requests
		local stage = body.Showcase
		local confirm, label = stage.Action.Face.Confirm, stage.Action.Face.Label
		eq(label.Text, "LOADING")
		eq(confirm.Selectable, false)
		local state = { loaded = true, owned = { classic = true, melon = true }, equipped = { skin = "melon" } }
		client.ProgressUi.state = state
		progress.fire()
		eq(stage:FindFirstChild("Name").Text, "Rind Rebound")
		eq(label.Text, "EQUIPPED")
		grid.hotdog.hotdog.SelectionGained.fire()
		grid.hotdog.SelectedSkin.Activated.fire()
		eq(gui.SelectedObject, confirm)
		eq(#requests, 0)
		confirm.Activated.fire()
		eq(ui.cases, 1)
		eq(label.Text, "OPEN CASES")
		eq(grid.hotdog.Status.Text, "FROM CASES")
		eq(#requests, 0)
		local view = stage.Turntable.Model
		eq(#stage.Turntable:GetChildren(), 1)
		eq(view.Hammer.Head.Color, cfg.HammerSkins.Styles.hotdog.Head)
		eq(view:FindFirstChildOfClass("Camera").CFrame.Position.Z > 0, true)
		progress.fire()
		eq(stage.Turntable.Model, view)
		eq(gui.SelectedObject, confirm)
		state.owned.hotdog = true
		progress.fire()
		eq(label.Text, "EQUIP")
		confirm.Activated.fire()
		eq(requests[1], "equip/hotdog")
		state.equipped.skin = "hotdog"
		progress.fire()
		eq(gui.SelectedObject, grid.hotdog.SelectedSkin)
		eq(label.Text, "EQUIPPED")
		grid.corebreaker.corebreaker.Activated.fire()
		eq(label.Text, "DAY 7")
		eq(confirm.Selectable, false)
		local art = shared.HammerModel.build(7, 1, cfg.Palette.WarmWhite).model
		art.Name, art.Parent = "HammerCoreBreaker", storage
		ui.now = 1
		render.fire()
		eq(stage.Turntable.Model.HammerCoreBreaker.Head.Color, cfg.HammerSkins.Styles.corebreaker.Head)
		ui.reduced = true
		render.fire()
		local key = stage.Turntable.Model.HammerCoreBreaker:GetDebugId()
		local still = ui.poses[key]
		ui.now = 2
		render.fire()
		eq(ui.poses[key], still)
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

	test("22 cards build static views near the scroll window, refresh late art and release distant rows", function()
		local ui = mount()
		local grid, panel, skins = ui.grid, ui.panel, ui.cfg.HammerSkins
		local ids = ui.cfg.Progress.SkinOrder
		eq(#ids, 22)
		local function count()
			local n = 0
			for _, obj in grid:GetDescendants() do
				if obj:IsA("ViewportFrame") then n += 1 end
			end
			return n
		end
		local function tickFrames(n)
			for _ = 1, n do
				ui.now += 1 / 30
				ui.render.fire()
			end
		end
		local function publish(name)
			local model = ui.shared.HammerModel.build(7, 1, ui.cfg.Palette.WarmWhite).model
			model.Name, model.Parent = name, ui.storage
			return model
		end
		tickFrames(1)
		eq(count(), 0)
		local standard = publish("Hammer")
		for _, id in ids do
			if skins.Models[id] and id ~= "hotdog" then publish(skins.Models[id]) end
		end
		ui.now += 1
		tickFrames(1)
		eq(count(), 1)
		tickFrames(16)
		eq(count(), 11)
		eq(grid.classic.Model.Hammer.Head.Color, skins.Styles.classic.Head)
		eq(standard.Head.Color == skins.Styles.classic.Head, false)
		eq(grid.corebreaker:FindFirstChild("Model"), nil)
		eq(grid.hotdog.Finish.Visible, true)
		eq(grid.hotdog:FindFirstChild("Model"), nil)
		local dog = publish("Hammer_hotdog")
		tickFrames(18)
		local view = grid.hotdog.Model
		local key = view.Hammer_hotdog:GetDebugId()
		local up = ui.poses[key].UpVector
		eq(up.X < 0 and up.Y > 0 and up.Z > 0, true)
		eq(view:FindFirstChildOfClass("Camera").CFrame.Position.Z > 0, true)
		eq(view.Position.Y.Offset + view.Size.Y.Offset / 2 <= grid.hotdog:FindFirstChild("Name").Position.Y.Offset, true)
		eq(grid.hotdog.Finish.Visible, false)
		tickFrames(32)
		eq(grid.hotdog.Model, view)
		eq(ui.calls[key], 1)
		local extra = r.Instance.new("MeshPart")
		extra.Name, extra.Parent = "BR_HammerCB_Mustard", dog
		dog.DescendantAdded.fire(extra)
		tickFrames(1)
		eq(grid.hotdog.Model.Hammer_hotdog.BR_HammerCB_Mustard.Anchored, true)
		eq(count(), 12)
		panel.AbsoluteSize = r.Vector2.new(350, 222)
		grid.CanvasPosition = r.Vector2.new(0, (grid.CanvasSize.Y.Offset - grid.Size.Y.Offset) / 2)
		tickFrames(16)
		eq(grid.corebreaker.Model.HammerCoreBreaker.Head.Color, skins.Styles.corebreaker.Head)
		eq(grid.hotdog:FindFirstChild("Model"), nil)
		eq(dog.DescendantAdded.fire, nil)
		eq(count(), 10) -- the middle scroll window over 25 cards
		panel.Size = r.UDim2.fromOffset(320, 410)
		ui.resize.fire()
		tickFrames(3)
		eq(count(), 0)
		eq(grid.corebreaker.Finish.Visible, false)
		panel.Size = r.UDim2.fromOffset(700, 444)
		ui.resize.fire()
		tickFrames(16)
		eq(count(), 12)
		ui.body.Destroying.fire()
		eq(count(), 0)
		eq(dog.DescendantAdded.fire, nil)
		panel:Destroy()
	end)
end
