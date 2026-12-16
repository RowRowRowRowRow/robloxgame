--!strict
-- Presentation only. Ownership and coin checks still run in ProgressRules on the server.
local Locker = {}

function Locker.rank(tiers: { { title: string } }, title: string): number
	for i, tier in tiers do
		if tier.title == title then
			return i
		end
	end
	error("Unknown hammer rarity " .. title)
end

function Locker.action(item: any, id: string, state: any): (string, number)
	if not state or not state.loaded then
		return "loading", 0
	elseif state.owned[id] then
		return if state.equipped.skin == id then "equipped" else "equip", 0
	elseif item.source or not item.price then
		return "source", 0
	end
	return "buy", math.max(0, item.price - state.coins)
end

-- Sizes in menu design pixels, before the window's UIScale. Keep a fixed showcase
-- above the scroll on portrait phones and beside it on short screens.
function Locker.layout(w: number, h: number, count: number)
	local portrait = w < 450 and h >= 340
	local across = portrait or (h < 308 and w >= 450)
	local width, height = w - 28, h - 82
	local listW = if portrait then width else math.floor((width - 12) * (if across then 0.40 elseif w < 450 then 0.48 else 0.56))
	local previewW = if portrait then width else width - listW - 12
	local previewH = if portrait then math.floor(height * 0.54) else height
	local listY = if portrait then previewH + 12 else 0
	local columns = math.clamp(math.floor((listW - 6) / 116), 1, 3)
	-- Cards keep their picture down to laptop and landscape phone heights, while a row and a half still fits.
	local pitch = if height < 186 then 72 elseif height >= 282 and not portrait then 140 elseif height - listY >= 186 then 124 else 84
	if columns == 3 and count <= 6 and height >= 282 then
		pitch = math.floor(height / 2)
	end
	local cellW = math.floor((listW - 6) / columns)
	local infoW = if across then math.floor(previewW * 0.53) else previewW
	local blurb = previewH >= (if across then 148 else 218)
	local footer = if blurb then 92 else 58
	return {
		previewX = if portrait then 0 else listW + 12,
		previewW = previewW, previewH = previewH, infoW = infoW,
		listW = listW, listY = listY, listH = height - listY,
		columns = columns, pitch = pitch, cellW = cellW,
		thumbnailH = if pitch >= 124 then pitch - 78 else 0,
		canvasH = math.ceil(count / columns) * pitch,
		modelW = if across then previewW - infoW else previewW,
		modelY = if across then 0 else 52,
		modelH = if across then previewH else previewH - 52 - footer,
		blurb = blurb,
	}
end

type ReturnLayout = typeof(Locker.layout(0, 0, 0))

-- Half a row of overscan at each edge. The empty interval also covers short cards.
function Locker.thumbnailRange(layout: ReturnLayout, offset: number, count: number): (number, number)
	if layout.thumbnailH == 0 then
		return 1, 0
	end
	local y = math.clamp(offset, 0, math.max(0, layout.canvasH - layout.listH))
	local first = math.max(0, math.floor(y / layout.pitch - 0.5))
	local stop = math.ceil((y + layout.listH) / layout.pitch + 0.5)
	return first * layout.columns + 1, math.min(count, stop * layout.columns)
end

-- Scroll just far enough to reveal the selection, including a partial last row.
function Locker.reveal(layout: ReturnLayout, index: number, offset: number): number
	local top = math.floor((index - 1) / layout.columns) * layout.pitch
	return math.max(0, math.clamp(offset, top + layout.pitch - layout.listH, top))
end

function Locker.pop(config: any, elapsed: number): number
	local t = math.clamp(elapsed / config.PopTime, 0, 1)
	if t < config.PopRise then
		return config.PopPeak - (config.PopPeak - config.PopFrom) * (1 - t / config.PopRise) ^ 2
	end
	return 1 + (config.PopPeak - 1) * ((1 - t) / (1 - config.PopRise)) ^ 2
end

return Locker
