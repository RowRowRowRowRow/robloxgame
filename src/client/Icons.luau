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

-- Flat hammer pictures for the locker and the cases, by skin id (384 px; art/scripts/skin_icons.py, art/exports/skins/;
-- uploaded 2026-12-24 to the place owner's account).
Icons.skins = {
	classic = "rbxassetid://134844462769887",
	rivet = "rbxassetid://80434875140490",
	dogbone = "rbxassetid://133389547992357",
	ladle = "rbxassetid://120651342179704",
	stopper = "rbxassetid://137046744050624",
	hotdog = "rbxassetid://125562700419099",
	melon = "rbxassetid://138142221945345",
	sucker = "rbxassetid://74658621988052",
	topiary = "rbxassetid://122162302814059",
	floodlight = "rbxassetid://85824851099852",
	piepress = "rbxassetid://93305983214767",
	coil = "rbxassetid://116969300942953",
	sundial = "rbxassetid://99839419450492",
	sprout = "rbxassetid://99253318451802",
	sonar = "rbxassetid://130296792832579",
	binary = "rbxassetid://131894541127779",
	kiln = "rbxassetid://140702125737375",
	prism = "rbxassetid://79008489536615",
	tempest = "rbxassetid://99041328764638",
	skipper = "rbxassetid://114834999258180",
	victorylap = "rbxassetid://128204880451186",
	corebreaker = "rbxassetid://115760635732047",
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

-- A hammer's flat picture (no live 3D), above its tile and below its name.
function Icons.skin(parent: Instance, id: string): ImageLabel
	local im = Icons.image(parent, id, 0)
	im.Image = Icons.skins[id] or ""
	im.ZIndex = 3
	return im
end

local function load(ids: { [string]: string })
	local list = {}
	for _, id in ids do
		if id == "" then
			continue
		end
		local im = Instance.new("ImageLabel")
		im.Image = id
		table.insert(list, im)
	end
	task.spawn(function()
		pcall(function()
			game:GetService("ContentProvider"):PreloadAsync(list)
		end)
	end)
end

-- Preload every icon so the HUD doesn't pop in mid-match.
function Icons.preload()
	load(Icons.ids)
end

-- The hammer pictures (2 MB) wait until you walk up to a case or open its odds: the reel passes too fast to load them.
local asked = false
function Icons.preloadSkins()
	if not asked then
		asked = true
		load(Icons.skins)
	end
end

return Icons
