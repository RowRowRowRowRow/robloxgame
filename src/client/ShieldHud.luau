--!strict
-- Reuse the space under the fuse. Practice has no fuse, so the plate stands alone.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)
local Rules = require(ReplicatedStorage:WaitForChild("Shared").Rules.ShieldRules)
local K = require(script.Parent.CoreKit)
local HudView = require(script.Parent.HudView)
local Screen = require(script.Parent.Screen)

local ShieldHud = {}
local S = Config.ShieldFx
local WIDTH = 196
local HEIGHT = K.PAD + 26 + K.LIP
-- Reserve the peak for the whole carry. Neither the fuse nor the tiles move on impact.
ShieldHud.slot = HEIGHT * S.HudPunch + 5

-- Give the lettering a little more room when the touch controls replace the tile row.
function ShieldHud.scale(view: HudView.View, base: number): number
	return if view.touch then math.max(base, 0.75) else base
end

-- Four gold jaws round a square pin, or the two white cuts left on the body.
local function symbol(face: Frame, broken: boolean): Frame
	local group = K.box(face, if broken then "Cuts" else "Clamps")
	K.at(group, 17, 2, 26, 22)
	local function bar(x: number, y: number, angle: number)
		local f = K.box(group, "Jaw", if broken then K.WHITE else K.GOLD)
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromOffset(x, y)
		f.Size = UDim2.fromOffset(4, 10)
		f.Rotation = angle
	end
	for _, side in { -1, 1 } do
		if broken then
			bar(13 + side * 4, 7, side * 45)
			bar(13 + side * 4, 15, side * 45)
		else
			bar(13 + side * 9, 6, -side * 24)
			bar(13 + side * 9, 16, side * 24)
		end
	end
	if not broken then
		K.at(K.box(group, "Pin", K.WHITE), 10, 8, 6, 6).Rotation = 45
	end
	return group
end

export type Update = (view: HudView.View, y: number, scale: number) -> ()

function ShieldHud.mount(parent: Frame): Update
	local tag, text = K.tag(parent, "Shield", 0, K.PAD, WIDTH, "", K.GUN)
	tag.root.ZIndex = 3
	tag.root.AnchorPoint = Vector2.new(0.5, 0)
	local scale = Instance.new("UIScale")
	scale.Parent = tag.root
	local clamps, cuts = symbol(tag.face, false), symbol(tag.face, true)
	K.at(text, 44, 0, WIDTH - 58, 26)
	text.TextSize = 14
	local drain = K.box(tag.face, "Slow", K.GOLD)
	K.at(drain, 19, 21, WIDTH - 38, 3)

	local lastColor: Color3? = nil
	return function(view: HudView.View, y: number, factor: number)
		local hits = view.shieldHits
		tag.root.Visible = hits ~= nil
		if not hits then
			return
		end
		local broken = hits == 0
		local slow = if broken then Rules.slowLeft(view.shieldHitAt, view.now, Config.Bomb.ShieldBreakSlow) else 0
		local age = if view.shieldHitAt then view.now - view.shieldHitAt else math.huge
		local breaking = broken and age < S.BreakTime
		local punch = 0
		if breaking and age < S.HudSettle then
			-- Reduced motion holds the peak without zooming.
			punch = if view.reducedMotion then 1 else math.min(age / S.PinchTime, (S.HudSettle - age) / (S.HudSettle - S.PinchTime))
			punch = 1 - (1 - math.clamp(punch, 0, 1)) ^ 2
		end
		scale.Scale = math.min(factor * (1 + (S.HudPunch - 1) * punch), Screen.size(parent:FindFirstAncestorOfClass("ScreenGui") :: ScreenGui).X / WIDTH)
		local offset = HEIGHT * (factor * S.HudPunch - scale.Scale) / 2
		tag.root.Position = UDim2.new(0.5, 0, 0, y + offset)
		clamps.Visible, cuts.Visible = not broken, broken
		drain.Visible = slow > 0
		drain.Size = UDim2.fromOffset((WIDTH - 38) * slow, 3)
		local strike = math.clamp(1 - age / S.HitTime, 0, 1)
		local body = if breaking then K.GOLD elseif broken then K.GUN else K.NAVY:Lerp(K.GOLD, strike * 0.35)
		if lastColor ~= body then
			K.paint(tag, body)
			for _, cut in cuts:GetChildren() do
				if cut:IsA("Frame") then
					cut.BackgroundColor3 = if breaking then K.NAVY else K.WHITE
				end
			end
			lastColor = body
		end
		text.TextColor3 = if breaking then K.NAVY elseif broken then K.WHITE else K.GOLD
		drain.BackgroundColor3 = if breaking then K.NAVY else K.GOLD
		if breaking then
			text.Text = "SHIELD BROKEN"
		elseif broken then
			text.Text = "EXPOSED  /  1 HIT"
		elseif Config.Bomb.ShieldHits > 1 then
			text.Text = "SHIELD  ×" .. tostring(hits)
		else
			text.Text = "BOMB / SHIELDED"
		end
	end
end

return ShieldHud
