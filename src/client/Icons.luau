--!strict
-- The Bomb Rush icon set: name -> Roblox Image asset, plus a helper that makes an ImageLabel.
-- Art: art/ui/icons/ (ICONS.md). Swing and parry are ForgeGUI renders, core is rendered from the bomb model; the rest were drawn by Codex
-- in the same style. Uploaded 2026-12-14 to the place owner's account from art/ui/icons/final/ (256 px).

local Icons = {}

Icons.ids = {
	-- Actions (HUD tiles)
	swing = "rbxassetid://75439990654140",
	parry = "rbxassetid://96916133175069",
	dash = "rbxassetid://140048387448669",
	bash = "rbxassetid://104915864317847",
	blink = "rbxassetid://83036281286009",
	grapple = "rbxassetid://110636457442299",
	shockwave = "rbxassetid://96805846421537",
	rewind = "rbxassetid://71963801644622",
	barricade = "rbxassetid://120165430162317",
	pad = "rbxassetid://138761736980018",
	tether = "rbxassetid://127667962040809",
	slick = "rbxassetid://110194844123707",
	throw = "rbxassetid://123489144626569",
	mine = "rbxassetid://128661192304744",
	lock = "rbxassetid://104400752087406",
	-- Match
	core = "rbxassetid://124177057520756", -- the v3 bomb (art/scripts/bomb_icon.py)
	goal = "rbxassetid://131835996170753",
	ko = "rbxassetid://93470635504621",
	steal = "rbxassetid://77594484129937",
	relay = "rbxassetid://109026078598186",
	-- Progression
	coin = "rbxassetid://94812900844653",
	level = "rbxassetid://84084173797523",
	quest = "rbxassetid://91521204447216",
	win = "rbxassetid://72485641202222",
	reward = "rbxassetid://127520862658425",
	-- Top bar
	calendar = "rbxassetid://118426918550957",
	gift = "rbxassetid://84139850485558",
	hide_ui = "rbxassetid://118803999646723",
	show_ui = "rbxassetid://109859740315550",
	undo = "rbxassetid://133158652501605",
	afk = "rbxassetid://115946372384792",
	codes = "rbxassetid://81136519043353",
	playtime = "rbxassetid://94382473787858",
	-- Menu
	locker = "rbxassetid://128287076818386",
	practice = "rbxassetid://93619318336116",
	settings = "rbxassetid://134556788221887",
	stats = "rbxassetid://106322386389675",
	admin = "rbxassetid://96916133175069", -- the parry shield
	skins = "rbxassetid://137893541687898",
	-- Modes (keys are Config.Modes ids)
	FFA = "rbxassetid://100092040320159",
	Team2 = "rbxassetid://95328328924785",
	Team4 = "rbxassetid://86091884931593",
	-- Awards
	mvp = "rbxassetid://91567256728608",
	finisher = "rbxassetid://115555508691976",
	kaboom = "rbxassetid://77115097062708",
} :: { [string]: string }

-- Award titles (StatsRules.awards) -> icon.
Icons.award = {
	MVP = "mvp",
	FINISHER = "finisher",
	["BOMB THIEF"] = "steal",
	["THE WALL"] = "parry",
	["BALL HOG"] = "core",
	["ON FIRE"] = "ko",
	KABOOM = "kaboom",
} :: { [string]: string }

-- An ImageLabel showing icon `name`, `size` px square (unscaled), transparent background.
function Icons.image(parent: Instance, name: string, size: number, pos: UDim2?, anchor: Vector2?): ImageLabel
	local im = Instance.new("ImageLabel")
	im.Name = "Icon"
	im.BackgroundTransparency = 1
	im.Image = Icons.ids[name] or ""
	im.ScaleType = Enum.ScaleType.Fit
	im.Size = UDim2.fromOffset(size, size)
	im.Position = pos or UDim2.new()
	im.AnchorPoint = anchor or Vector2.zero
	im.Parent = parent
	return im
end

-- Preload every icon so the HUD doesn't pop in mid-match.
function Icons.preload()
	local ContentProvider = game:GetService("ContentProvider")
	local list = {}
	for _, id in Icons.ids do
		if id == "" then
			continue
		end
		local im = Instance.new("ImageLabel")
		im.Image = id
		table.insert(list, im)
	end
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(list)
		end)
	end)
end

return Icons
