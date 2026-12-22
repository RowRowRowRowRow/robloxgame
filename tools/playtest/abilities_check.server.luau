-- Checks the seven deployable/ranged dash-slot abilities in a live 2 Teams match (server/Abilities).
-- Parent a Script with this source to ServerScriptService before pressing Play, then vote for a match.
-- Bots stand still (their thinking is off); results print as "[AB] ok|FAIL name detail", then "[AB] done".
local Server = game:GetService("ServerScriptService"):WaitForChild("Server")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Combat = require(Server.Combat)
local Bots = require(Server.Bots)
local AB = Config.Abilities

Config.Afk.WarnAfter, Config.Afk.KickAfter = 1e9, 1e9
Config.Match.MatchDuration = 1e5
Bots.think = function() end

local forced = {}
local match
local step = Combat.step
Combat.step = function(m, t)
	if m.roster then
		match = m
	end
	step(m, t)
end
local function now()
	return workspace:GetServerTimeNow()
end
local function report(name, ok, detail)
	print(("[AB] %s %s %s"):format(if ok then "ok" else "FAIL", name, tostring(detail or "")))
end
repeat
	task.wait(0.5)
until match and match:isLive()
-- Now, not above: init.server sets its own on start.
Combat.abilityOf = function(c)
	return forced[c] or "dash"
end

local worst = 0
game:GetService("RunService").Heartbeat:Connect(function(dt)
	worst = math.max(worst, dt)
end)

local me, foe
for _, c in match.roster do
	if c.player then
		me = c
	end
end
for _, c in match.roster do
	if not c.player and c.side ~= me.side then
		foe = foe or c
	end
end
local O = match.pitch.centre + Vector3.new(0, 3, 30)
local X = Vector3.xAxis
-- Everyone else well away; me at O facing +X; foe `d` ahead.
local function setup(kind, d)
	for i, c in match.roster do
		if c ~= me and c ~= foe then
			c:teleport(now(), match.pitch.centre + Vector3.new(-50 + i * 3, 3, -50))
		end
		c:resetCombatState()
		c:unprotect()
		c.cooldowns:reset("Dash")
		c.cooldowns:reset("mine")
		c.cooldowns:reset("Swing")
		c.cooldowns:reset("Parry")
		forced[c] = nil
	end
	for _, p in match:arenaModel():GetChildren() do
		if p:HasTag("BR_Placed") then
			p:Destroy() -- the match forgets it on its next step (an old mine would catch the foe)
		end
	end
	me:teleport(now(), O, O + X)
	foe:teleport(now(), O + X * (d or 12), O)
	foe.humanoid:Move(Vector3.zero)
	forced[me] = kind
	task.wait(0.5)
end
local function find(name)
	return match:arenaModel():FindFirstChild(name)
end
local function flatDist(a, b)
	return (Vector3.new(a.X, 0, a.Z) - Vector3.new(b.X, 0, b.Z)).Magnitude
end
-- Put `c` on the bomb until it has held it a while: teleporting a carrier trips the anti-cheat's sampled
-- check, which drops the bomb.
local function giveBomb(c)
	local since = now()
	local untilT = since + 8
	while now() < untilT do
		if match:carrier() ~= c then
			since = now()
			c:teleport(now(), match.bombPart.Position + Vector3.new(0, 2, 0))
		elseif now() - since > 0.8 then
			return true
		end
		task.wait(0.1)
	end
	return false
end
local function check(name, fn)
	local ok, err = pcall(fn)
	if not ok then
		report(name, false, err)
	end
end

check("rewind", function()
	setup("rewind")
	task.wait(2.2)
	local from = me:position()
	me.root.CFrame += Vector3.new(0, 0, 18)
	task.wait(0.7)
	local out = flatDist(me:position(), from)
	local used = Combat.dash(match, me, X, now())
	task.wait(0.8)
	report("rewind", used and out > 15 and flatDist(me:position(), from) < 3, ("out %.1f back %.1f"):format(out, flatDist(me:position(), from)))
end)
check("barricade", function()
	setup("barricade", 14)
	local used = Combat.dash(match, me, X, now())
	task.wait(0.1)
	local wall = find("Barricade")
	report("barricade placed", used and wall ~= nil, wall and flatDist(wall.Position, me:position()))
	Combat.swing(match, me, X, now())
	task.wait(0.6)
	report("barricade blocks its owner's swing and stays", foe:isValid() and find("Barricade") ~= nil)
	for i = 1, AB.barricade.Hits do
		report("barricade stands before blow " .. i, find("Barricade") ~= nil)
		foe.cooldowns:reset("Swing")
		Combat.swing(match, foe, -X, now())
		task.wait(0.6)
	end
	report("enemy hammers break it and hit nobody behind", me:isValid() and find("Barricade") == nil, "recovering " .. tostring(foe:isRecovering(now())))
	local goal = match:goalPads()[1].center
	me:teleport(now(), goal + Vector3.new(0, 3, 0))
	me.cooldowns:reset("Dash")
	task.wait(0.4)
	report("no barricade on a goal, cooldown kept", not Combat.dash(match, me, X, now()) and me.cooldowns:ready("Dash", now()))
end)
check("pad", function()
	setup("pad", 12)
	local used = Combat.dash(match, me, X, now())
	foe:teleport(now(), find("LaunchPad").Position + Vector3.new(0, 3, 0))
	local top, floor = 0, find("LaunchPad").Position.Y
	for _ = 1, 25 do
		task.wait(0.03)
		top = math.max(top, foe:position().Y - floor - 3)
	end
	report("pad launches an enemy", used and top > 10, ("rose %.1f"):format(top))
	setup("pad", 40)
	Combat.dash(match, me, X, now())
	me.root.CFrame += X * 4
	top = 0
	local air = false
	for _ = 1, 40 do
		task.wait(0.03)
		top = math.max(top, me:position().Y - O.Y)
		air = air or me:isSlamAirborne(now())
	end
	report("pad launches its owner into slam range", top > 10 and air, ("rose %.1f, slam %s"):format(top, tostring(air)))
	setup("pad", 14)
	Combat.dash(match, me, X, now())
	Combat.swing(match, foe, -X, now())
	task.wait(0.5)
	report("an enemy swing breaks a pad", find("LaunchPad") == nil)
	-- The player carries the bomb over an enemy pad: thrown at the carrier's own speed cap.
	for i = 1, 5 do
		setup(nil, 40)
		local got = giveBomb(me)
		forced[foe] = "pad"
		foe:teleport(now(), me:position() - X * AB.pad.Ahead, me:position()) -- it lands under them
		task.wait(0.1)
		local from, high, kept, far = me:position() - Vector3.new(0, 3, 0), 0, got, 0
		Combat.dash(match, foe, X, now())
		foe:teleport(now(), O + X * 40)
		for _ = 1, 45 do
			task.wait(0.03)
			high, far = math.max(high, me:position().Y - from.Y - 3), flatDist(me:position(), from)
			kept = kept and match:carrier() == me
		end
		report("the carrier rides a pad and keeps the bomb, " .. i, kept and high > 10, ("had it %s, rose %.1f, went %.1f"):format(tostring(got), high, far))
		match:dropBomb(now())
	end
end)
check("tether", function()
	setup("tether", 10)
	local used = Combat.dash(match, me, X, now())
	task.wait(0.3)
	foe.humanoid:Move(X)
	foe.humanoid.WalkSpeed = 18
	local far = 0
	local untilT = now() + 1.2
	while now() < untilT do
		task.wait()
		far = math.max(far, flatDist(foe:position(), me:position()))
	end
	-- 12.0 at a steady frame rate; a 100 ms stall lets a server-run bot walk ~2 studs past it.
	report("tether holds a walker", used and foe.chainedUntil > now() and far > 10.5 and far < 15, ("furthest %.1f, owner speed %.1f"):format(far, me.humanoid.WalkSpeed))
	task.wait(1)
	report("tether ends and both are free", foe.chainedUntil == 0 and me:abilitySpeed(now()) == 1 and not foe.root:FindFirstChild("AbilityVelocity"), flatDist(foe:position(), me:position()))
	setup("tether", 28)
	Combat.dash(match, me, X, now())
	task.wait(0.5)
	report("tether reaches 28", foe.chainedUntil > now(), flatDist(foe:position(), me:position()))
	task.wait(2)
	setup("tether", 18)
	Combat.dash(match, me, X, now())
	task.wait(1.2)
	report("tether reels in from 18", flatDist(foe:position(), me:position()) < 14, flatDist(foe:position(), me:position()))
	Combat.dash(match, foe, X, now())
	report("a dash breaks it", foe.chainedUntil == 0)
	task.wait(0.5) -- let the dash finish before the next teleport
	setup("tether", 10)
	Combat.dash(match, me, X, now())
	task.wait()
	local up = Combat.parry(match, foe, now())
	local stunned = false
	local untilT = now() + 0.4
	while now() < untilT do
		task.wait()
		stunned = stunned or me:isStunned(now())
	end
	report("a parry blocks it and stuns", up and foe.chainedUntil == 0 and stunned, ("raised %s, chained %s, %.1f studs away"):format(tostring(up), tostring(foe.chainedUntil > 0), flatDist(foe:position(), me:position())))
	setup("tether", 10)
	Combat.dash(match, me, -X, now())
	task.wait(0.4)
	report("a miss costs less", foe.chainedUntil == 0 and me.cooldowns:remaining("Dash", now()) < 4)
end)
check("slick", function()
	setup("slick", 30)
	Combat.dash(match, me, X, now())
	local slick = find("OilSlick")
	-- Walk in at speed, then stop: on oil they coast.
	foe:teleport(now(), slick.Position + Vector3.new(-6, 3, 0))
	task.wait(0.1)
	foe:knockback(now(), X * 18, 0.1)
	task.wait(0.15)
	foe.humanoid:Move(Vector3.zero)
	local a = foe:position()
	task.wait(0.5)
	local slid = flatDist(foe:position(), a)
	me.humanoid:Move(Vector3.zero)
	-- 4.6-6.6 at a steady frame rate. A bot told to stop brakes until the constraint bites, so stalls cost it.
	report("slick: an enemy coasts", slid > 1.5, ("%.1f studs in 0.5 s"):format(slid))
	report("slick: its owner doesn't", not me.root:FindFirstChild("AbilityVelocity"))
	me:teleport(now(), O + Vector3.new(0, 0, 0.5))
	setup("slick", 40)
	Combat.dash(match, me, X, now())
	for i = 1, 8 do
		me.root.CFrame += X * 3.2
		task.wait(0.05)
	end
	local widest = 0
	for _, p in match:arenaModel():GetChildren() do
		if p.Name == "OilSlick" and p:GetAttribute("BR_Trail") then
			widest = math.max(widest, p.Size.Y / 2)
		end
	end
	report("slick: the trail is as wide as set", widest == AB.slick.TrailRadius, widest)
end)
check("throw", function()
	setup("throw", 25)
	local used = Combat.dash(match, me, X, now())
	task.wait(0.35)
	local hidden = me.model.Hammer:FindFirstChildWhichIsA("BasePart", true).Transparency
	local slowed, stunned = false, false
	for _ = 1, 15 do
		task.wait(0.03)
		slowed, stunned = slowed or foe:abilitySpeed(now()) < 1, stunned or foe:isStunned(now())
	end
	report("throw staggers and slows", used and slowed and stunned and foe:isValid(), "hammer hidden " .. hidden)
	report("no swing without a hammer", not Combat.swing(match, me, X, now()))
	task.wait(0.5)
	report("a hit halves the cooldown", math.abs(me.cooldowns:remaining("Dash", now()) - (AB.throw.HitCooldown - 1.3)) < 0.35, me.cooldowns:remaining("Dash", now()))
	report("a hit brings the hammer back early", me.hammerBackAt == 0 and me.model.Hammer:FindFirstChildWhichIsA("BasePart", true).Transparency == 0 and Combat.swing(match, me, X, now()))
	setup("throw", 25)
	Combat.dash(match, me, X, now())
	task.wait(0.4)
	Combat.parry(match, foe, now())
	task.wait(0.25)
	report("throw is parried", me:isStunned(now()) and foe:abilitySpeed(now()) == 1)
	setup("throw", 25)
	Combat.dash(match, me, -X, now())
	task.wait(1.4)
	report("a miss doesn't", me.hammerBackAt > 0 and not me.cooldowns:ready("Swing", now()) and me.cooldowns:remaining("Dash", now()) > AB.throw.Cooldown - 2, me.cooldowns:remaining("Dash", now()))
	setup(nil, 25)
	local got = giveBomb(foe)
	foe:teleport(now(), O + X * 40, O)
	forced[me] = "throw"
	task.wait(0.3)
	local shield = foe.shieldHits
	Combat.dash(match, me, X, now())
	local broke, dazed = false, false
	for _ = 1, 30 do
		task.wait(0.03)
		broke = broke or foe.shieldHits == 0
		dazed = dazed or foe:isStunned(now())
	end
	report("a throw from 40 breaks the carrier's shield and stuns", got and shield > 0 and broke and dazed and match:carrier() == foe,
		("shield %d, broke %s, stunned %s, still carrying %s"):format(shield, tostring(broke), tostring(dazed), tostring(match:carrier() == foe)))
	match:dropBomb(now())
	setup("barricade", 8)
	foe:teleport(now(), O + X * 16, O)
	Combat.dash(match, me, X, now())
	forced[foe] = "throw"
	Combat.dash(match, foe, -X, now())
	task.wait(0.6)
	report("an enemy throw breaks a barricade", find("Barricade") == nil and me:abilitySpeed(now()) == 1)
end)
check("mine", function()
	setup("mine", 20)
	Combat.dash(match, me, X, now())
	local mine = find("SnareMine")
	foe:teleport(now(), mine.Position + Vector3.new(0, 3, 0))
	task.wait(0.4)
	report("mine waits to arm", not foe:isRooted(now()) and find("SnareMine") ~= nil)
	task.wait(0.8)
	report("mine roots", foe.rootedUntil > 0 and find("SnareMine") == nil and not Combat.dash(match, foe, X, now()) , ("left %.2f"):format(foe.rootedUntil - now()))
	task.wait(math.max(0, foe.rootedUntil - now()) + 0.15)
	local limp = foe:abilitySpeed(now())
	task.wait(AB.mine.SlowTime)
	report("then slows for a moment", limp == AB.mine.Slow and foe:abilitySpeed(now()) == 1, limp)
	setup("mine", 40)
	local set = 0
	for i = 1, 4 do
		me:teleport(now(), O + Vector3.new(0, 0, i * 6))
		task.wait(0.1)
		set += if Combat.dash(match, me, X, now()) then 1 else 0
	end
	local standing = 0
	for _, p in match:arenaModel():GetChildren() do
		standing += if p.Name == "SnareMine" then 1 else 0
	end
	report("three mines in a row, not four", set == 3 and standing == 3 and me.cooldowns:remaining("Dash", now()) > 14, ("set %d, standing %d, next in %.1f"):format(set, standing, me.cooldowns:remaining("Dash", now())))
	setup("mine", 14)
	Combat.dash(match, me, X, now())
	me:teleport(now(), O - X * 12)
	Combat.swing(match, foe, -X, now())
	task.wait(0.5)
	report("an enemy swing destroys a mine", find("SnareMine") == nil)
end)
-- The player on the receiving end: their own client moves them.
check("player as victim", function()
	setup(nil, 10)
	forced[foe] = "tether"
	Combat.dash(match, foe, -X, now())
	task.wait(0.6)
	me:knockback(now(), -X * 40, 0.2) -- thrown outward: the chain takes over when the push ends
	task.wait(0.9)
	report("tethered player is held", me.chainedUntil > now() and flatDist(foe:position(), me:position()) < 14, flatDist(foe:position(), me:position()))
	setup(nil, 12)
	forced[foe] = "slick"
	foe:teleport(now(), O + Vector3.new(0, 0, 2))
	task.wait(0.2)
	Combat.dash(match, foe, X, now())
	foe:teleport(now(), O + X * 30)
	me:knockback(now(), X * 18, 0.1)
	task.wait(0.2)
	local at = me:position()
	task.wait(0.35)
	report("player coasts on oil", flatDist(me:position(), at) > 2.5, flatDist(me:position(), at))
	setup(nil, 12)
	forced[foe] = "mine"
	foe:teleport(now(), O + Vector3.new(0, 0, 1))
	task.wait(0.2)
	Combat.dash(match, foe, X, now())
	foe:teleport(now(), O + X * 30)
	task.wait(1.25)
	report("player is snared", me.rootedUntil > 0 and me.humanoid.WalkSpeed == 0, me.humanoid.WalkSpeed)
end)
check("cleanup", function()
	setup("mine", 40)
	Combat.dash(match, me, X, now())
	forced[me] = "slick"
	me.cooldowns:reset("Dash")
	Combat.dash(match, me, X, now())
	match:_scoreGoal(me, now())
	task.wait(0.3)
	report("a goal clears everything", find("SnareMine") == nil and find("OilSlick") == nil, match.rules.state)
end)
report("frame rate", true, ("worst frame %.0f ms"):format(worst * 1000))
print("[AB] done")
