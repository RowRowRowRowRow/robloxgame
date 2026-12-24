-- Exercise the actual panel and CoreKit with Lune instances and manual UI events.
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
	for _, pair in { { "TextButton", "Activated" }, { "TextButton", "SelectionGained" }, { "Frame", "Destroying" } } do
		local events = {}
		r.implementProperty(pair[1], pair[2], function(instance)
			local key = instance:GetDebugId()
			events[key] = events[key] or signal()
			return events[key]
		end)
	end
	local resize = signal()
	r.implementMethod("Frame", "GetPropertyChangedSignal", function() return resize end)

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
		local ui = { now = 0, cases = 0, reduced = false }
		local cfg = load("shared/Config")
		local shared = { Config = cfg, Rules = { LockerRules = require("../src/shared/Rules/LockerRules") } }
		local gui = {}
		local services = {
			ReplicatedStorage = { WaitForChild = function() return shared end },
			GuiService = gui, RunService = { RenderStepped = render },
		}
		local client = {
			Icons = load("client/Icons"), Controls = { gamepad = function() return true end },
			ShieldFx = { reducedMotion = function() return ui.reduced end },
			RarityFx = { flat = function() end, animated = function(r) return r == "Legendary" or r == "Exclusive" end }, -- its own frame hook would take the stub's only slot
			ProgressUi = { changed = { Event = progress }, format = tostring },
		}
		env.game = { GetService = function(_, name) return services[name] end }
		env.script = { Parent = client }
		env.require = function(module) return module end
		env.os = { clock = function() return ui.now end }
		client.CoreKit = load("client/CoreKit")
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
		ui.cfg, ui.client, ui.gui = cfg, client, gui
		ui.panel, ui.body, ui.grid, ui.requests = panel, body, grid, requests
		return ui
	end

	test("late profile, selection, pad confirmation, purchase, equip, reduced motion and cleanup", function()
		local ui = mount()
		local resize, render, progress = ui.resize, ui.render, ui.progress
		local client, gui = ui.client, ui.gui
		local panel, body, grid, requests = ui.panel, ui.body, ui.grid, ui.requests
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
		eq(grid.hotdog.Lock.Visible, true)
		eq(grid.melon.Lock.Visible, false)
		eq(#requests, 0)
		eq(stage.Picture.Image, client.Icons.skins.hotdog)
		progress.fire()
		eq(gui.SelectedObject, confirm)
		state.owned.hotdog = true
		progress.fire()
		eq(label.Text, "EQUIP")
		eq(grid.hotdog.Lock.Visible, false)
		confirm.Activated.fire()
		eq(requests[1], "equip/hotdog")
		state.equipped.skin = "hotdog"
		progress.fire()
		eq(gui.SelectedObject, grid.hotdog.SelectedSkin)
		eq(label.Text, "EQUIPPED")
		grid.corebreaker.corebreaker.Activated.fire()
		eq(label.Text, "DAY 7")
		eq(confirm.Selectable, false)
		eq(stage.Picture.Image, client.Icons.skins.corebreaker)
		local grow = stage.Picture:FindFirstChildOfClass("UIScale")
		eq(grow.Scale < 1, true)
		ui.now = 1
		render.fire()
		eq(grow.Scale, 1)
		ui.reduced = true
		grid.melon.melon.Activated.fire()
		eq(grow.Scale, 1)
		grid.corebreaker.corebreaker.Activated.fire()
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

	test("every hammer has its own uploaded flat picture, and nothing on the page is live 3D", function()
		local ui = mount()
		local seen = {}
		for _, id in ui.cfg.Progress.SkinOrder do
			local image = ui.client.Icons.skins[id]
			eq(image ~= nil and image:match("^rbxassetid://%d+$") ~= nil, true, id)
			eq(seen[image], nil, id)
			seen[image] = true
			eq(ui.grid[id].Icon.Image, image)
		end
		for _, obj in ui.body:GetDescendants() do
			eq(obj:IsA("ViewportFrame"), false)
		end
		ui.panel:Destroy()
	end)

	test("the name and picture stay on the tile at every window size", function()
		local ui = mount()
		for _, size in { { 700, 444 }, { 544, 390 }, { 390, 444 }, { 320, 410 }, { 700, 300 }, { 600, 244 } } do
			ui.panel.Size = r.UDim2.fromOffset(size[1], size[2])
			ui.resize.fire()
			local tile = ui.grid.hotdog
			local w, h = tile.Size.X.Offset, tile.Size.Y.Offset
			local icon, name = tile.Icon, tile:FindFirstChild("Name")
			eq(icon.Size.X.Offset <= w and icon.Size.Y.Offset >= 40, true)
			eq(name.Position.Y.Offset > 0 and name.Position.Y.Offset + name.Size.Y.Offset <= h + 4, true)
			local picture, stage = ui.body.Showcase.Picture, ui.body.Showcase
			eq(picture.Position.X.Offset + picture.Size.X.Offset / 2 <= stage.Size.X.Offset, true)
			eq(tile.EquippedPill.Word.Visible, h >= 100)
			eq(w / h < 2, true) -- never one wide strip per row
		end
		ui.panel:Destroy()
	end)
end
