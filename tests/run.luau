-- Runs the pure-logic test suites under Lune:  lune run tests/run
-- `lune run tests/run 1/3` runs every third suite: start 1/3, 2/3 and 3/3 side by side for the whole set sooner.
-- Pure rules plus offline hammer rendering checks using Lune Roblox datatypes.

local BotRules = require("../src/shared/Rules/BotRules")
local BombRules = require("../src/shared/Rules/BombRules")
local MatchRules = require("../src/shared/Rules/MatchRules")
local CombatRules = require("../src/shared/Rules/CombatRules")
local VoteRules = require("../src/shared/Rules/VoteRules")
local AntiCheatRules = require("../src/shared/Rules/AntiCheatRules")
local MovementRules = require("../src/shared/Rules/MovementRules")
local SoundRules = require("../src/shared/Rules/SoundRules")
local TelemetryRules = require("../src/shared/Rules/TelemetryRules")
local StatsRules = require("../src/shared/Rules/StatsRules")
local LifetimeRules = require("../src/shared/Rules/LifetimeRules")
local ProgressRules = require("../src/shared/Rules/ProgressRules")
local RelayRules = require("../src/shared/Rules/RelayRules")
local LateJoinRules = require("../src/shared/Rules/LateJoinRules")
local SpawnRules = require("../src/shared/Rules/SpawnRules")
local StandingsRules = require("../src/shared/Rules/StandingsRules")
local TutorialRules = require("../src/shared/Rules/TutorialRules")

local passed, failed = 0, 0
local currentSuite = ""
local part, parts = string.match(require("@lune/process").args[1] or "1/1", "^(%d+)/(%d+)$")
local suites = 0

local function suite(name: string)
	currentSuite = name
	suites += 1
end

local function test(name: string, fn: () -> ())
	if (suites - 1) % tonumber(parts) ~= tonumber(part) - 1 then
		return -- another part's suite
	end
	local ok, err = pcall(fn)
	if ok then
		passed += 1
	else
		failed += 1
		print(("FAIL  %s > %s\n      %s"):format(currentSuite, name, tostring(err)))
	end
end

local function eq(actual: any, expected: any, msg: string?)
	if actual ~= expected then
		error(("%sexpected %s, got %s"):format(if msg then msg .. ": " else "", tostring(expected), tostring(actual)), 2)
	end
end

local function near(actual: number, expected: number, eps: number?)
	if math.abs(actual - expected) > (eps or 1e-6) then
		error(("expected ~%s, got %s"):format(tostring(expected), tostring(actual)), 2)
	end
end

local function v(x: number, y: number, z: number)
	return { X = x, Y = y, Z = z }
end

----------------------------------------------------------------------------
do
	local Maps = require("../src/shared/Rules/MapRules")
	local Press = require("../src/shared/Rules/PressRules")
	local r = require("@lune/roblox")
	local fs = require("@lune/fs")
	local luau = require("@lune/luau")
	local env = table.clone(r)
	local function load(path)
		return luau.load(fs.readFile("src/" .. path .. ".luau"), { environment = env, debugName = path })()
	end
	local cfg = load("shared/Config")
	local p = cfg.Presses
	local maps, both = cfg.Modes.Team2.maps, { Rect = true, Presses = true }
	suite("World.buildPressesPitch")
	test("halls clear all other venues, including apron walls", function()
		local a, t = cfg.Halls.Presses, cfg.Halls.WallThickness
		eq(a.art, "Rect")
		for _, key in { "Rect", "Plus", "Practice", "Lobby" } do
			local b = cfg.Halls[key]
			local d = b.origin - a.origin
			assert(math.abs(d.X) > a.halfX + b.halfX + 2*t or math.abs(d.Z) > a.halfZ + b.halfZ + 2*t)
		end
	end)
	test("the lobby room fits its hall, and no prop box blocks the spawn, the cases, the line to each bay or the practice door", function()
		local hall, room, P = cfg.Halls.Lobby, cfg.LobbyRoom, cfg.Progress
		assert(room.HalfX + 2 < hall.halfX and room.HalfZ + 2 < hall.halfZ)
		eq(room.PracticeEntry.X, 1 - room.HalfX)
		local boxes = load("server/LobbyCollision").Lobby
		local function clear(what, x, z, radius)
			assert(math.abs(x) < room.HalfX and math.abs(z) < room.HalfZ, what .. " is outside the room")
			for _, b in boxes do
				if b[2] - b[11] / 2 < 5 then -- low enough to walk into
					local dx, dz = x - b[1], z - b[3]
					local ax, az = b[4], b[6] -- the box's X axis; Z = X cross Y
					local along, across = math.abs(dx * ax + dz * az), math.abs(-dx * az + dz * ax)
					assert(along > b[10] / 2 + radius or across > b[12] / 2 + radius, what .. " is blocked")
				end
			end
		end
		clear("spawn", room.Spawn.X, room.Spawn.Z, 6)
		clear("practice door", room.PracticeEntry.X + 1, room.PracticeEntry.Z, 3)
		for kind, at in P.Cases.Stand.At do
			clear(kind .. " case", at.X, at.Z, 3.2)
		end
		local ends = { board = cfg.Lifetime.Podiums.Spots[1] - hall.origin, captain = P.Featured.At, cases = (P.Cases.Stand.At.hammer + P.Cases.Stand.At.premium) / 2, practice = room.PracticeEntry }
		for name, goal in ends do
			for i = 0, 10 do -- stop short of the podiums and the Captain's own stand
				local t = i / 10 * (if name == "captain" or name == "board" then 0.75 else 1)
				local at = room.Spawn + (goal - room.Spawn) * t
				clear("the way to " .. name, at.X, at.Z, 1.5)
			end
		end
	end)
	test("rectangular shell, slots, goals and twelve solid colliders survive both art paths", function()
		local shared = { Config = cfg, Rules = { PressRules = Press, BombRules = BombRules } }
		local services = { Workspace = r.Instance.new("Folder"), ReplicatedStorage = { WaitForChild = function() return shared end } }
		local loaded = false
		local art = { clone = function() return nil end, decor = function(name)
			return if loaded and name == "Presses" then r.Instance.new("Model") else nil
		end }
		env.game = { GetService = function(_, k) return services[k] end }
		env.script = { Parent = { ArtAssets = art, LobbyCollision = {} } }
		env.require = function(module) return module end
		local World = load("server/World")
		local colours = { Orange = cfg.Palette.Orange, Blue = cfg.Palette.Blue }
		local rect = World.buildRectPitch(r.Vector3.zero, colours)
		eq(rect.graph, nil)
		local o = cfg.Halls.Presses.origin
		for _, enabled in { false, true } do
			loaded = enabled
			local pitch = World.buildPressesPitch(o, colours)
			eq(pitch.name, "Presses")
			assert(pitch.graph)
			for team, slots in pitch.teamSpawns do
				eq(#slots, 4)
				for i, slot in slots do
					eq(slot - o, rect.teamSpawns[team][i])
				end
				eq(pitch.goals[team].center - o, rect.goals[team].center)
			end
			local decks, ramps, walls = 0, 0, 0
			for _, part in pitch.model:GetChildren() do
				if part.Name == "PressBed" or part.Name == "PressRamp" or part.Name == "Wall" then
					assert(part.Anchored and part.CanCollide and part.CanQuery)
					eq(part.Transparency, if enabled then 1 else 0)
					if part.Name == "Wall" then
						walls += 1
					elseif part.Name == "PressBed" then
						decks += 1
						eq(part.Size, r.Vector3.new(12, 8, 16))
					else
						ramps += 1
						eq(part.Shape, r.Enum.PartType.Wedge)
						local toe = part.CFrame * r.Vector3.new(0, -part.Size.Y / 2, -part.Size.Z / 2) - o
						local crest = part.CFrame * r.Vector3.new(0, part.Size.Y / 2, part.Size.Z / 2) - o
						near(toe.Y, 0)
						near(crest.Y, 8)
						near(Press.height(p, toe.X, toe.Z), 0)
						near(Press.height(p, crest.X, crest.Z), 8)
						eq(part.MaterialVariant, cfg.Art.FloorMaterial)
					end
				end
			end
			eq(walls, 4)
			eq(decks, 4)
			eq(ramps, 8)
		end
	end)
	suite("MapRules")
	test("peeks, cancellations and server restarts do not consume the next pitch", function()
		local first, cursor = Maps.peek(maps, 1, both)
		eq(first, "Rect")
		eq(Maps.peek(maps, 1, both), first)
		local second, nextCursor = Maps.peek(maps, cursor, both)
		eq(second, "Presses")
		eq(Maps.peek(maps, cursor, both), second)
		eq(Maps.peek(maps, nextCursor, both), first)
	end)
	test("missing and unlisted maps, including pins, are skipped", function()
		eq(Maps.peek(maps, 2, { Rect = true }, "Presses"), "Rect")
		eq(Maps.peek(maps, 1, { Presses = true }), "Presses")
		eq(Maps.peek(maps, 1, { Rect = true, Plus = true }, "Plus"), "Rect")
		eq(Maps.peek({}, 1, both), nil)
		eq(Maps.peek(maps, 1, {}), nil)
		local pin, cursor = Maps.peek(maps, 1, both, "Presses")
		eq(pin, "Presses")
		eq(cursor, 1)
		local _, afterRect = Maps.peek(maps, 1, both, "Rect")
		eq(afterRect, 2)
	end)

	test("Match commits only after a successful start and snapshots the actual arena", function()
		local function noop() end
		local shared = {
			Config = cfg, Net = { event = noop, unreliable = noop },
			Rules = { MapRules = Maps, PressRules = Press, StatsRules = StatsRules },
		}
		local services = {
			ReplicatedStorage = { WaitForChild = function() return shared end },
			Teams = { FindFirstChild = function(_, name) return name end },
			Players = { GetPlayers = function() return {} end },
		}
		env.game = { GetService = function(_, k) return services[k] end }
		env.workspace = { GetServerTimeNow = function() return 100 end }
		env.script = { Parent = {
			Combat = {}, Telemetry = { begin = noop }, Progress = { matchStart = noop },
			Combatant = { new = function(id, name, player, side)
				return { id = id, name = name, player = player, side = side }
			end },
		} }
		env.require = function(module) return module end
		local Match = load("server/Match")
		local function add(self, c)
			table.insert(self.roster, c)
			self.byPlayer[c.player] = c
		end
		local m = setmetatable({
			mapCursor = 1, generation = 0,
			pitches = { Rect = { name = "Rect" }, Presses = { name = "Presses" }, Plus = { name = "Plus" } },
			_humanCount = function(self) return #self.roster end, _addCombatant = add,
			_respawnAll = noop, _placeBombAtCentre = noop, _broadcast = noop, _broadcastBomb = noop,
			_cleanup = noop, _statsPayload = noop, bomb = { reset = noop },
			rules = { start = noop, timeLeft = noop, sides = {}, state = "Countdown" },
		}, Match)
		local players = {}
		for i = 1, 8 do
			players[i] = { UserId = i, DisplayName = "Player" .. i }
		end
		eq(m:nextMap("Team2"), "Rect")
		m:start("Team2", players)
		eq(m:snapshot(100).pitch, "Rect")
		eq(m:nextMap("Team2"), "Presses")
		m:start("Team2", {}) -- the roster disappeared before Countdown
		m:start("Team4", players)
		eq(m:snapshot(100).pitch, "Plus")
		eq(m:nextMap("Team2"), "Presses")
		m:start("Team2", players)
		eq(m:snapshot(100).pitch, "Presses")
		eq(m:nextMap("Team2"), "Rect")
		m.pitches.Rect = nil
		eq(m:nextMap("Team2"), "Presses")
	end)

	test("nobody comes back inside a teammate: their own spawn between goals, a clear one in play", function()
		local function noop() end
		local shared = { Config = cfg, Net = { event = noop, unreliable = noop }, Rules = { SpawnRules = SpawnRules } }
		local services = { ReplicatedStorage = { WaitForChild = function() return shared end } }
		env.game = { GetService = function(_, k) return services[k] end }
		env.script = { Parent = { Combat = { refreshDash = noop, cancelWindup = noop }, Bots = { newRound = noop }, Combatant = {} } }
		env.require = function(module) return module end
		local Match = load("server/Match")
		local spawns = {}
		for i, z in cfg.Rectangle.SpawnZ do
			spawns[i] = r.Vector3.new(-54, 3, z)
		end
		local function body(side, up, at)
			return {
				side = side, at = at or r.Vector3.zero,
				isValid = function() return up end,
				position = function(self) return self.at end,
				resetCombatState = noop,
			}
		end
		local revived = {}
		local m = setmetatable({
			mode = "Team2", rules = { state = "GoalPause" }, resetSlot = {},
			pitch = { teamSpawns = { Orange = spawns, Blue = { r.Vector3.new(54, 3, 0) } }, centre = r.Vector3.zero },
			endSkid = noop,
			_teleport = function(_, c, _, pos) c.at = pos end,
			_reviveNow = function(_, c) table.insert(revived, c) end,
		}, Match)
		local me, late = body("Orange", false), body("Orange", false)
		m.roster = { body("Orange", true), me, body("Blue", true), late, body("Orange", true) }
		m:_respawnAll(0)
		eq(#revived, 2)
		eq(m.roster[1].at, spawns[1])
		eq(m.roster[5].at, spawns[4])
		eq((m:_spawnFor(me)), spawns[2])
		eq((m:_spawnFor(late)), spawns[3])
		-- Someone joins in the pause, in place of a teammate who isn't back yet: that spawn, and it's kept for them.
		local newcomer = body("Orange", true)
		m.roster[4] = newcomer
		for _ = 1, 20 do
			eq((m:_spawnFor(newcomer)), spawns[3])
		end
		-- In play the reset's spawn may be taken by now.
		m.rules.state = "Live"
		m.roster[1].at, m.roster[5].at = spawns[2] + r.Vector3.new(1, 0, 1), spawns[4]
		newcomer.at = spawns[1]
		for _ = 1, 20 do
			eq((m:_spawnFor(me)), spawns[3])
		end
	end)

	suite("PressRules")
	test("four mirrored profiles, flush toes and flat goals and spawns", function()
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				for x, y in { [4] = 0, [12] = 4, [20] = 8, [32] = 8, [40] = 4, [48] = 0 } do
					near(Press.height(p, x * sx, 26 * sz), y)
				end
				for _, z in { 15, 45 } do
					near(Press.height(p, 54 * sx, z * sz), 0)
				end
				near(Press.height(p, 71 * sx, 0), 0)
			end
		end
	end)
	test("drops stay on their side of the lip and above their support", function()
		for _, x in { -40, -26, 0, 12, 26, 48 } do
			for _, z in { -34.1, -34, -18, -17.8, 17.9, 18.2, 26, 34.3 } do
				local q = Press.drop(p, v(x, 25, z))
				near(q.Y, Press.height(p, q.X, q.Z) + 1.5)
				near(q.Y, Press.height(p, x, z) + 1.5)
				assert(math.abs(q.Z - z) <= 1.601)
			end
		end
		eq(Press.drop(p, v(26, 4, 24)).X, 0)
	end)
	test("LOS blocks shallow side entries, corner cuts and crossed crests", function()
		eq(Press.clear(p, v(26, 3, 17), v(26, 8.5, 19), 0), false)
		eq(Press.clear(p, v(26, 3, 19), v(26, 3, 15), 0), false)
		eq(Press.clear(p, v(10, 6, 28), v(42, 6, 28), 0), false)
		eq(Press.clear(p, v(10, 10, 28), v(42, 10, 28), 0), true)
		eq(Press.clear(p, v(-12, 3, -17), v(-12, 3, -20), 0), false)
	end)
	test("swept carrier travel accepts a ramp or a jump off, rejects tunnelling and instant rises", function()
		eq(Press.validTravel(p, v(4, 2, 26), v(20, 10, 26), 0.5, 2, cfg.Movement.Gravity), true)
		eq(Press.validTravel(p, v(26, 11, 20), v(26, 15, 12), 0.4, 2, cfg.Movement.Gravity), true)
		eq(Press.validTravel(p, v(26, 12, 17), v(26, 3, 10), 0.25, 2, cfg.Movement.Gravity), true)
		eq(Press.validTravel(p, v(26, 3, 17), v(26, 3, 35), 0.5, 2, cfg.Movement.Gravity), false)
		eq(Press.validTravel(p, v(26, 3, 17.9), v(26, 3, 18.1), 0.05, 2, cfg.Movement.Gravity), false)
		eq(Press.validTravel(p, v(26, 3, 17), v(26, 11, 17), 0.01, 2, cfg.Movement.Gravity), false)
	end)
	test("warning strips conform to ramps, crests and side drops", function()
		local area = 0
		for _, b in Press.bands(p, v(19, 10, 18), 12, 1) do
			near(Press.height(p, b.x, b.z), b.y)
			for _, sign in { -1, 1 } do
				local x = b.x + sign * math.cos(b.angle) * b.length * 0.49
				near(Press.height(p, x, b.z), b.y + sign * math.sin(b.angle) * b.length * 0.49)
			end
			area += b.length * math.cos(b.angle) * b.width
		end
		near(area, math.pi * 144, 3)
	end)
	test("slide tangent follows crests in both directions and releases at drops", function()
		near(Press.slideY(p, v(19, 0, 26), v(21, 0, 26), 0.1), 5)
		near(Press.slideY(p, v(-12, 0, 26), v(-10, 0, 26), 0.1), -10)
		eq(Press.slideY(p, v(26, 0, 19), v(26, 0, 17), 0.1), nil)
	end)
	local graph = Press.build(p, 71)
	test("every pair is connected and every edge follows a walkable surface", function()
		for i, a in graph.nodes do
			for j in graph.nodes do
				assert(graph.distances[i][j] < math.huge)
				near(graph.distances[i][j], graph.distances[j][i])
			end
			for _, j in graph.edges[i] do
				local b = graph.nodes[j]
				local lastY = a.Y
				for k = 1, 100 do
					local y = Press.height(p, a.X + (b.X - a.X) * k / 100, a.Z + (b.Z - a.Z) * k / 100)
					assert(math.abs(y - lastY) <= math.abs(b.X - a.X) / 200 + 1e-6)
					lastY = y
				end
			end
		end
		near(Press.cost(p, v(4, 0, 26), v(48, 0, 26), 1), 12 + 2 * math.sqrt(320))
	end)
	test("mirrored routes to a blocked pickup go round the same corner", function()
		local first = Press.waypoint(graph, v(31, 3, 14), v(28, 3, 41))
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local n = Press.waypoint(graph, v(31 * sx, 3, 14 * sz), v(28 * sx, 3, 41 * sz))
				near(n.X, first.X * sx)
				near(n.Z, first.Z * sz)
			end
		end
	end)
	test("openings, unsafe steering and pressure against a wall", function()
		eq(Press.opening(p, v(-54, 3, 45), "support", 2).Y, 8)
		eq(Press.opening(p, v(-54, 3, -45), "attack", 1).Z, -40)
		eq(Press.opening(p, v(-54, 3, 15), "attack", 1), nil)
		eq(Press.safe(p, v(24, 3, 17), v(25, 3, 20)), false)
		eq(Press.safe(p, v(24, 3, 17), v(25, 3, 16)), true)
	end)
	test("a jump or skid leaving a deck survives a replication gap", function()
		local a, b = v(26, 11, 21), v(26, 3, 13)
		eq(Press.clear(p, a, b, p.RootClearance), false)
		eq(Press.validTravel(p, a, b, 0.4, 2, cfg.Movement.Gravity), true)
		eq(Press.validTravel(p, a, v(26, 6, 19), 0.4, 2, cfg.Movement.Gravity), false)
	end)
	test("a contested carry can split wide or go high with enough fuse", function()
		local start, enemy, goal = v(0, 3, 0), v(12, 3, 4), v(71, 0, 0)
		local speed = cfg.Movement.WalkSpeed * cfg.Movement.CarrierSpeedMultiplier
		near(speed, 20.7)
		local flank = Press.diversion(p, start, enemy, goal, 0, 0, 18, speed)
		eq(#flank, 2)
		-- Walking it point by point stays in the outside lane past both beds.
		local at = start
		for _, via in flank do
			for _ = 1, 20 do
				local n = Press.waypoint(graph, at, via)
				assert(Press.cost(p, at, n, 0) < math.huge)
				at = n
				if math.abs(at.X - via.X) + math.abs(at.Z - via.Z) < 1e-3 then
					break
				end
				assert(math.abs(at.Z) > p.Z or math.abs(at.X) < p.X - p.Length / 2 - p.Run, "left the lane")
			end
			near(at.Z, -40)
		end
		eq(Press.diversion(p, start, enemy, goal, 0, 1, 18, speed)[1].Y, 8)
		-- Bots take the bomb from the near side, at the edge of the pickup reach.
		for _, x in { -5.5, 5.5 } do
			eq(#Press.diversion(p, v(x, 3, 0), enemy, goal, 0, 0, 18, speed), 2)
			eq(#Press.diversion(p, v(x, 3, 0), enemy, goal, 0, 1, 18, speed), 1)
		end
		eq(Press.diversion(p, start, enemy, goal, 0, 1, 4, speed), nil)
		eq(Press.diversion(p, start, enemy, goal, 1, 1, 18, speed), nil)
		eq(Press.diversion(p, start, v(-4, 3, 0), goal, 0, 0, 18, speed), nil)
	end)
	test("a blocked bot can retreat to a different reachable node", function()
		for _, z in { -35, -17, 17, 35, 19, 33 } do
			local a = v(26, 3, z)
			local b = Press.escape(graph, a, p.LookAhead)
			assert(b and Press.cost(p, a, b, 0) < math.huge)
			local nextStep = Press.waypoint(graph, a, v(-53, 3, -z))
			assert(Press.safe(p, a, nextStep), tostring(z))
		end
	end)
	test("walk at think intervals from all eight spawns without a blocked step", function()
		for _, sx in { -1, 1 } do
			for _, z in cfg.Rectangle.SpawnZ do
				for _, goal in { v(0,0,0), v(-71*sx,0,0), v(26*sx,8,26), v(42,3,-26), v(-51,0,40) } do
					local a = v(sx*54, 0, z)
					for _ = 1, 100 do
						local n = Press.waypoint(graph, a, goal)
						local dx, dz = n.X - a.X, n.Z - a.Z
						local step = math.min(1, 2.4 / math.sqrt(dx*dx + dz*dz))
						local b = v(a.X + step*dx, 0, a.Z + step*dz)
						assert(Press.safe(p, a, b), ("blocked near %.2f, %.2f"):format(a.X, a.Z))
						a = b
						if math.abs(goal.X-a.X) + math.abs(goal.Z-a.Z) < .5 then
							break
						end
					end
					near(a.X, goal.X, .5)
					near(a.Z, goal.Z, .5)
				end
			end
		end
	end)
	test("replanning reaches deck, pickup and goal from both sides", function()
		for _, start in graph.nodes do
			for _, goal in { v(-71, 0, 0), v(0, 0, 0), v(14, 5, -25), v(34, 0, 39) } do
				local a = start
				for _ = 1, 10 do
					local b = Press.waypoint(graph, a, goal)
					assert(Press.cost(p, a, b, 0) < math.huge)
					a = b
					if a.X == goal.X and a.Z == goal.Z then
						break
					end
				end
				near(a.X, goal.X)
				near(a.Z, goal.Z)
			end
		end
	end)
end

suite("BotRules")

local botSkidCfg = { SkidMinDistance = 18, SkidMaxTurn = math.rad(30), SkidChance = 0.35 }

test("skids at minimum speed and maximum turn when the roll succeeds", function()
	eq(BotRules.shouldSkid(false, true, 10, 19, math.cos(math.rad(30)), 0.34, 10, botSkidCfg), true)
end)

test("does not skid while carrying or on cooldown", function()
	eq(BotRules.shouldSkid(true, true, 15, 20, 1, 0, 10, botSkidCfg), false)
	eq(BotRules.shouldSkid(false, false, 15, 20, 1, 0, 10, botSkidCfg), false)
end)

test("rejects low speed, close targets, sharp turns and failed skid rolls", function()
	eq(BotRules.shouldSkid(false, true, 9, 20, 1, 0, 10, botSkidCfg), false)
	eq(BotRules.shouldSkid(false, true, 15, 18, 1, 0, 10, botSkidCfg), false)
	eq(BotRules.shouldSkid(false, true, 15, 20, math.cos(math.rad(31)), 0, 10, botSkidCfg), false)
	eq(BotRules.shouldSkid(false, true, 15, 20, 1, 0.35, 10, botSkidCfg), false)
end)

local plusCentre = v(400, 0, 0)

test("routes between perpendicular arms through the centre when a wall blocks the diagonal", function()
	local east, north = v(460, 0, 0), v(400, 0, -60)
	eq(BotRules.plusWaypoint(plusCentre, 20, 75, east, north), plusCentre)
	eq(BotRules.plusWaypoint(plusCentre, 20, 75, north, east), plusCentre)
end)

test("goes straight along an arm", function()
	local east = v(460, 0, 10)
	eq(BotRules.plusWaypoint(plusCentre, 20, 75, v(430, 0, -10), east), east)
end)

test("goes straight between arms when the diagonal clears the corner", function()
	local east, south = v(430, 0, 0), v(400, 0, 30)
	eq(BotRules.plusWaypoint(plusCentre, 20, 75, east, south), south)
	eq(BotRules.plusWaypoint(plusCentre, 20, 75, south, east), east)
end)

local function countRole(roles: { string }, role: string): number
	local n = 0
	for _, r in roles do
		n += if r == role then 1 else 0
	end
	return n
end

test("a full bot team has one defender, one support and two attackers, every round", function()
	for round = 0, 7 do
		local roles = BotRules.roles(4, 0, round)
		eq(#roles, 4)
		eq(countRole(roles, "defend"), 1)
		eq(countRole(roles, "support"), 1)
		eq(countRole(roles, "attack"), 2)
	end
end)

test("the defending bot rotates between rounds", function()
	eq(BotRules.roles(4, 0, 0)[1], "defend")
	eq(BotRules.roles(4, 0, 1)[2], "defend")
end)

test("humans count as attackers, and small teams drop support first", function()
	eq(countRole(BotRules.roles(1, 3, 5), "defend"), 1)
	eq(countRole(BotRules.roles(1, 0, 5), "attack"), 1)
	eq(countRole(BotRules.roles(2, 0, 0), "support"), 0)
	eq(countRole(BotRules.roles(2, 0, 0), "defend"), 1)
	eq(countRole(BotRules.roles(3, 1, 2), "support"), 1)
	eq(#BotRules.roles(0, 4, 1), 0)
end)

test("a guard leaves its post only for a bomb nobody wants", function()
	eq(BotRules.guardLeaves(0, 5), false)
	eq(BotRules.guardLeaves(4.9, 5), false)
	eq(BotRules.guardLeaves(5, 5), true)
end)

test("toward stops at the distance and never passes the target", function()
	local p = BotRules.toward(v(0, 3, 0), v(30, 9, 40), 10)
	near(p.X, 6)
	near(p.Z, 8)
	eq(p.Y, 3)
	local q = BotRules.toward(v(0, 3, 0), v(3, 0, 4), 10)
	eq(q.X, 3)
	eq(q.Z, 4)
end)

test("keeps choosing the nearest target while the carrier is out of range", function()
	eq(BotRules.attackTarget("carrier", 8, "nearest", 3, 7), "nearest")
	eq(BotRules.attackTarget("carrier", 9, "nearest", 3, 7), "nearest")
end)

test("prioritises the carrier at the range boundary", function()
	eq(BotRules.attackTarget("carrier", 7, "nearest", 3, 7), "carrier")
end)

test("returns no target when all enemies are out of range", function()
	eq(BotRules.attackTarget(nil, math.huge, "nearest", 8, 7), nil)
end)

----------------------------------------------------------------------------
test("bySkill interpolates and clamps", function()
	near(BotRules.bySkill({ 0.3, 0.1 }, 0), 0.3)
	near(BotRules.bySkill({ 0.3, 0.1 }, 1), 0.1)
	near(BotRules.bySkill({ 0.3, 0.1 }, 0.5), 0.2)
	near(BotRules.bySkill({ 0.3, 0.1 }, 2), 0.1)
end)

test("scaledChance: full at skill 1, lowFactor at skill 0", function()
	near(BotRules.scaledChance(0.8, 1, 0.5), 0.8)
	near(BotRules.scaledChance(0.8, 0, 0.5), 0.4)
end)

test("reactionDelay: mean by skill, spread by z, clamped", function()
	local cfg = { ReactionSlow = 0.36, ReactionFast = 0.24, ReactionSpread = 0.05, ReactionMin = 0.17, ReactionMax = 0.6 }
	near(BotRules.reactionDelay(0, 0, cfg), 0.36)
	near(BotRules.reactionDelay(1, 0, cfg), 0.24)
	near(BotRules.reactionDelay(1, 2, cfg), 0.34)
	near(BotRules.reactionDelay(1, -5, cfg), 0.17) -- never superhuman
	near(BotRules.reactionDelay(0, 10, cfg), 0.6)
end)

test("rotateFlat turns a direction about the vertical", function()
	local r = BotRules.rotateFlat(v(1, 0, 0), math.pi / 2)
	near(r.X, 0)
	near(r.Z, 1)
end)

test("sidestep pushes the target sideways from the path", function()
	local p = BotRules.sidestep(v(0, 0, 0), v(10, 0, 0), 3)
	near(p.X, 10)
	near(p.Z, 3)
	local same = BotRules.sidestep(v(0, 0, 0), v(0, 0, 0), 3)
	near(same.X, 0)
end)

----------------------------------------------------------------------------
test("steer turns toward the desired direction by at most maxTurn", function()
	local h = BotRules.steer({ X = 1, Y = 0, Z = 0 }, { X = 0, Y = 0, Z = 5 }, math.rad(30))
	near(math.atan2(h.Z, h.X), math.rad(30), 1e-6)
	near(h.X * h.X + h.Z * h.Z, 1, 1e-6)
	local h2 = BotRules.steer({ X = 1, Y = 0, Z = 0 }, { X = 0, Y = 0, Z = -5 }, math.rad(30))
	near(math.atan2(h2.Z, h2.X), math.rad(-30), 1e-6)
	local snap = BotRules.steer({ X = 1, Y = 0, Z = 0 }, { X = 3, Y = 0, Z = 0.1 }, math.rad(30))
	near(snap.Z, 0.1 / math.sqrt(9.01), 1e-6) -- within reach: takes the desired direction
	local fromZero = BotRules.steer({ X = 0, Y = 0, Z = 0 }, { X = 0, Y = 0, Z = 2 }, 0.1)
	eq(fromZero.Z, 1)
	local keep = BotRules.steer({ X = 0, Y = 0, Z = 1 }, { X = 0, Y = 0, Z = 0 }, 0.1)
	eq(keep.Z, 1)
end)

test("bot names go round the list, past ones already in the server", function()
	local names = { "milo", "Luxie", "Theo" }
	local name, at = BotRules.pickName(names, 0, {})
	eq(name, "milo") eq(at, 1)
	name, at = BotRules.pickName(names, at, { luxie = true }) -- a player has it, in any capitals
	eq(name, "Theo") eq(at, 3)
	name, at = BotRules.pickName(names, at, {})
	eq(name, "milo") eq(at, 1)
	name, at = BotRules.pickName(names, at, { milo = true, luxie = true, theo = true })
	eq(name, "Luxie") eq(at, 2)
end)

test("bot names and levels never say who is a bot", function()
	local Bots = require("@lune/luau").load(require("@lune/fs").readFile("src/shared/Config.luau"), { environment = table.clone(require("@lune/roblox")) })().Bots
	local seen = {}
	for _, name in Bots.Names do
		local key = string.lower(name)
		eq(key:find("bot"), nil, name)
		eq(seen[key], nil, name)
		eq(#name >= 3 and #name <= 20, true, name) -- Roblox's limits for a display name
		seen[key] = true
	end
	eq(#Bots.Names >= 30, true)
	eq(BotRules.level(Bots.Level, 0), Bots.Level[1])
	eq(BotRules.level(Bots.Level, 1), Bots.Level[2])
	eq(BotRules.level({ 1, 24 }, 0.5), 7)
end)

suite("StandingsRules")

test("standings: wins, then goals, then K.O.s, then the name", function()
	local function e(name, wins, goals, kos)
		return { name = name, wins = wins, goals = goals, kos = kos }
	end
	local list = { e("d", 0, 0, 0), e("c", 1, 0, 9), e("b", 1, 2, 0), e("a", 0, 0, 0), e("e", 2, 0, 0), e("f", 1, 0, 10) }
	table.sort(list, StandingsRules.before)
	local order = ""
	for _, x in list do
		order ..= x.name
	end
	eq(order, "ebfcad")
end)

test("standings: the last row is yours when you're further down", function()
	local function places(...)
		return table.concat(StandingsRules.places(...), ",")
	end
	eq(places(3, 2, 8), "1,2,3")
	eq(places(12, 2, 5), "1,2,3,4,5")
	eq(places(12, 5, 5), "1,2,3,4,5")
	eq(places(12, 9, 5), "1,2,3,4,9")
	eq(places(12, 0, 5), "1,2,3,4,5") -- not in the list yet
	eq(places(0, 0, 5), "")
end)

suite("BombRules")

local bombCfg = { FuseDuration = 12, FuseResetsOnPickup = false, RepickupCooldown = 1, RespawnDelay = 2 }

test("pick up from centre and fuse burns only while carried", function()
	local b = BombRules.new(bombCfg)
	eq(b.state, "AtCentre")
	local ev = b:pickUp("A", 0)
	eq(ev and ev.kind, "PickedUp")
	near(b:fuseAt(5), 7)
	b:drop(5)
	eq(b.state, "Loose")
	near(b:fuseAt(100), 7) -- loose bomb does not burn
end)

test("fuse persists across carriers when FuseResetsOnPickup=false", function()
	local b = BombRules.new(bombCfg)
	b:pickUp("A", 0)
	b:drop(4)
	b:pickUp("B", 10)
	near(b:fuseAt(12), 6)
	eq(b:fuseEndsAt(12), 18)
end)

test("fuse resets on pickup when configured", function()
	local cfg = table.clone(bombCfg)
	cfg.FuseResetsOnPickup = true
	local b = BombRules.new(cfg)
	b:pickUp("A", 0)
	b:drop(10)
	b:pickUp("B", 11)
	near(b:fuseAt(11), 12)
end)

test("the player who lost the bomb cannot instantly re-grab it", function()
	local b = BombRules.new(bombCfg)
	b:pickUp("A", 0)
	b:drop(3)
	eq(b:canPickUp("A", 3.5), false)
	eq(b:canPickUp("B", 3.5), true)
	eq(b:canPickUp("A", 4.01), true)
end)

test("cannot pick up a carried bomb", function()
	local b = BombRules.new(bombCfg)
	b:pickUp("A", 0)
	eq(b:pickUp("B", 1), nil)
	eq(b.carrier, "A")
end)

test("explodes when the fuse runs out, then respawns after the delay", function()
	local b = BombRules.new(bombCfg)
	b:pickUp("A", 0)
	eq(b:update(11.9), nil)
	local ev = b:update(12)
	eq(ev and ev.kind, "Exploded")
	eq(ev and (ev :: any).carrier, "A")
	eq(b.state, "Respawning")
	eq(b:canPickUp("B", 12.5), false)
	eq(b:update(13.9), nil)
	local ev2 = b:update(14)
	eq(ev2 and ev2.kind, "Respawned")
	eq(b.state, "AtCentre")
	near(b:fuseAt(14), 12) -- fresh fuse
end)

test("scoring resets the fuse and starts respawn", function()
	local b = BombRules.new(bombCfg)
	b:pickUp("A", 0)
	local ev = b:score(5)
	eq(ev and ev.kind, "Scored")
	eq(b.state, "Respawning")
	near(b.fuseRemaining, 12)
	eq(b:score(6), nil)
end)

test("drop when not carried is a no-op", function()
	local b = BombRules.new(bombCfg)
	eq(b:drop(1), nil)
	eq(b.state, "AtCentre")
end)

----------------------------------------------------------------------------
suite("MatchRules")

local matchCfg = { GoalsToWin = 3, MatchDuration = 180, CountdownDuration = 3, GoalPauseDuration = 3, ResultsDuration = 6 }

local function kinds(events: { any }): string
	local out = {}
	for _, e in events do
		table.insert(out, e.kind)
	end
	return table.concat(out, ",")
end

test("countdown then live", function()
	local m = MatchRules.new(matchCfg)
	m:start({ "Red", "Blue" }, 0)
	eq(m.state, "Countdown")
	eq(kinds(m:update(2.9)), "")
	eq(kinds(m:update(3)), "LiveStarted")
	eq(m.state, "Live")
end)

test("goal pauses the clock, then play resumes", function()
	local m = MatchRules.new(matchCfg)
	m:start({ "Red", "Blue" }, 0)
	m:update(3)
	eq(kinds(m:goal("Red", 13)), "Goal")
	eq(m.state, "GoalPause")
	near(m:timeLeft(15), 170) -- frozen during pause
	eq(kinds(m:update(16)), "PauseEnded")
	near(m:timeLeft(26), 160)
end)

test("goals are ignored outside Live", function()
	local m = MatchRules.new(matchCfg)
	m:start({ "Red", "Blue" }, 0)
	eq(#m:goal("Red", 1), 0)
	eq(m.scores.Red, 0)
end)

test("first to GoalsToWin wins", function()
	local m = MatchRules.new(matchCfg)
	m:start({ "Red", "Blue" }, 0)
	m:update(3)
	local t = 3
	for _ = 1, 2 do
		t += 5
		m:goal("Blue", t)
		t += 3
		m:update(t)
	end
	t += 5
	eq(kinds(m:goal("Blue", t)), "Goal")
	eq(m.state, "GoalPause")
	eq(m.winner, nil)
	eq(kinds(m:update(t + 2.9)), "")
	eq(kinds(m:update(t + 3)), "MatchEnded")
	eq(m.state, "Results")
	eq(m.winner, "Blue")
	eq(kinds(m:update(t + 9)), "ResultsEnded")
	eq(m.state, "Idle")
end)

test("time up with a leader ends the match", function()
	local m = MatchRules.new(matchCfg)
	m:start({ "Red", "Blue" }, 0)
	m:update(3)
	m:goal("Red", 10)
	m:update(13)
	local ev = m:update(3 + 180 + 3)
	eq(kinds(ev), "MatchEnded")
	eq(m.winner, "Red")
end)

test("time up while tied goes to sudden death; next goal wins", function()
	local m = MatchRules.new(matchCfg)
	m:start({ "Red", "Blue" }, 0)
	m:update(3)
	eq(kinds(m:update(183)), "SuddenDeath")
	eq(m.state, "Live")
	eq(kinds(m:update(300)), "") -- no repeat events
	eq(kinds(m:goal("Blue", 301)), "Goal")
	eq(m.state, "GoalPause")
	eq(kinds(m:update(303.9)), "")
	eq(kinds(m:update(304)), "MatchEnded")
	eq(m.winner, "Blue")
end)

test("FFA sides and leader detection", function()
	local m = MatchRules.new(matchCfg)
	m:start({ "P1", "B1", "B2" }, 0)
	m:update(3)
	m:goal("B2", 5)
	eq(m:leader(), "B2")
	m:update(8)
	m:goal("P1", 9)
	eq(m:leader(), nil) -- tie
end)

test("removed FFA sides cannot win or tie the remaining leader at time expiry", function()
	for _, departingGoals in { 1, 2 } do
		local m = MatchRules.new(matchCfg)
		m:start({ "departing", "remaining" }, 0)
		m:update(3)
		m:goal("remaining", 4)
		m:update(7)
		for i = 1, departingGoals do
			m:goal("departing", 8 + i * 4)
			m:update(11 + i * 4)
		end
		m:removeSide("departing")
		m:removeSide("departing")
		eq(#m.sides, 1)
		eq(m.scores.departing, nil)
		eq(kinds(m:goal("departing", 25)), "")
		eq(kinds(m:update(200)), "MatchEnded")
		eq(m.winner, "remaining")
	end
end)

test("an FFA scorer who leaves during the winning pause cannot win", function()
	local m = MatchRules.new(matchCfg)
	m:start({ "departing", "remaining" }, 0)
	m:update(3)
	m:update(183)
	m:goal("departing", 184)
	m:removeSide("departing")
	eq(kinds(m:update(187)), "PauseEnded")
	eq(m.winner, nil)
	m:goal("remaining", 188)
	eq(kinds(m:update(191)), "MatchEnded")
	eq(m.winner, "remaining")
end)

test("forfeit ends an active match", function()
	local m = MatchRules.new(matchCfg)
	m:start({ "Red", "Blue" }, 0)
	m:update(3)
	local ev = m:forfeit("Red", 10)
	eq(ev and ev.kind, "MatchEnded")
	eq(m.state, "Results")
	eq(m:forfeit("Blue", 11), nil)
end)

----------------------------------------------------------------------------
suite("CombatRules")

local range, half = 7, math.rad(45)

test("target straight ahead in range is hit", function()
	eq(CombatRules.inSwingCone(v(0, 3, 0), v(0, 0, -1), v(0, 3, -5), range, half), true)
end)

test("target behind is not hit", function()
	eq(CombatRules.inSwingCone(v(0, 3, 0), v(0, 0, -1), v(0, 3, 5), range, half), false)
end)

test("target out of range is not hit", function()
	eq(CombatRules.inSwingCone(v(0, 3, 0), v(0, 0, -1), v(0, 3, -7.5), range, half), false)
end)

test("target at the cone edge", function()
	local inside = v(math.sin(math.rad(40)) * 5, 3, -math.cos(math.rad(40)) * 5)
	local outside = v(math.sin(math.rad(50)) * 5, 3, -math.cos(math.rad(50)) * 5)
	eq(CombatRules.inSwingCone(v(0, 3, 0), v(0, 0, -1), inside, range, half), true)
	eq(CombatRules.inSwingCone(v(0, 3, 0), v(0, 0, -1), outside, range, half), false)
end)

test("point-blank is not a free hit: close but outside the cone misses", function()
	eq(CombatRules.inSwingCone(v(0, 3, 0), v(0, 0, -1), v(1, 3, 0), range, half), false) -- 1 stud to the side
	eq(CombatRules.inSwingCone(v(0, 3, 0), v(0, 0, -1), v(0.5, 3, 0.5), range, half), false) -- just behind
	eq(CombatRules.inSwingCone(v(0, 3, 0), v(0, 0, -1), v(0.2, 3, -1), range, half), true) -- close and in front
end)

test("a big height gap never hits", function()
	eq(CombatRules.inSwingCone(v(0, 3, 0), v(0, 0, -1), v(0, 20, -3), range, half), false)
end)

test("reach counts height: a target above is out of reach sooner", function()
	-- 6 studs ahead (inside range 7) but 5 up: 7.8 studs away, out of reach.
	eq(CombatRules.inSwingCone(v(0, 3, 0), v(0, 0, -1), v(0, 8, -6), range, half), false)
	-- The same spot with a body 2.5 studs tall each way: its lower body is 2.5 up, 6.5 studs away.
	eq(CombatRules.inSwingCone(v(0, 3, 0), v(0, 0, -1), v(0, 8, -6), range, half, 0.4, math.rad(25), 2.5), true)
end)

test("exactly on top of the attacker is not a hit", function()
	eq(CombatRules.inSwingCone(v(0, 3, 0), v(0, 0, -1), v(0, 3, 0), range, half), false)
end)

test("parry allowance is clamped", function()
	near(CombatRules.parryAllowance(0.1, 0.1), 0.05)
	near(CombatRules.parryAllowance(1, 0.1), 0.1)
end)

test("knockback pushes away from source", function()
	local x, y, z = CombatRules.knockbackVector(v(0, 0, 0), v(3, 0, 4), 50, 20)
	near(x, 30)
	near(y, 20)
	near(z, 40)
	local x2, _, z2 = CombatRules.knockbackVector(v(1, 0, 1), v(1, 5, 1), 50, 20) -- same spot
	near(math.sqrt(x2 * x2 + z2 * z2), 50)
end)

test("cooldowns gate and reset", function()
	local cd = CombatRules.Cooldowns.new()
	eq(cd:use("Parry", 0, 3), true)
	eq(cd:use("Parry", 1, 3), false)
	near(cd:remaining("Parry", 1), 2)
	cd:reset("Parry")
	eq(cd:use("Parry", 1.1, 3), true)
	eq(cd:ready("Swing", 0), true)
end)

test("rate limiter allows bursts up to the limit then refills", function()
	local rl = CombatRules.RateLimiter.new()
	local allowedCount = 0
	for _ = 1, 10 do
		if rl:allow("k", 4, 0) then
			allowedCount += 1
		end
	end
	eq(allowedCount, 4)
	eq(rl:allow("k", 4, 0.1), false)
	eq(rl:allow("k", 4, 0.3), true) -- 0.3s * 4/s = 1.2 tokens
end)

test("lunge cone: a target right in front at the press is still hit", function()
	-- Lunge 4 studs along -X from the origin; range 6, 65 degrees.
	local o = CombatRules.lungeConeOrigin(v(0, 0, 0), v(-4, 0, 0), v(-1, 0, 0), v(-2, 0, 0), 6, math.rad(65))
	eq(o ~= nil, true)
	near((o :: any).X, 0) -- found from the start (the end and middle have it behind or on top)
end)

test("lunge cone: reach extends to the end point plus range, not beyond", function()
	local half = math.rad(65)
	eq(CombatRules.lungeConeOrigin(v(0, 0, 0), v(-4, 0, 0), v(-1, 0, 0), v(-9.5, 0, 0), 6, half) ~= nil, true)
	eq(CombatRules.lungeConeOrigin(v(0, 0, 0), v(-4, 0, 0), v(-1, 0, 0), v(-10.5, 0, 0), 6, half), nil)
	eq(CombatRules.lungeConeOrigin(v(0, 0, 0), v(-4, 0, 0), v(-1, 0, 0), v(3, 0, 0), 6, half), nil) -- behind
end)

test("momentum: mid-skid, or just after a skid or dash ends", function()
	eq(CombatRules.hasMomentum(true, 10, 0, 0, 0.3), true)
	eq(CombatRules.hasMomentum(false, 10, 9.8, 0, 0.3), true) -- skid ended 0.2 s ago
	eq(CombatRules.hasMomentum(false, 10, 9.6, 0, 0.3), false) -- too long ago
	eq(CombatRules.hasMomentum(false, 10, 0, 9.9, 0.3), true) -- dash ended 0.1 s ago
	eq(CombatRules.hasMomentum(false, 10, 0, 10.2, 0.3), false) -- dash still running
	eq(CombatRules.hasMomentum(false, 10, 0, 0, 0.3), false) -- standing
end)

test("slam radius: all round the landing point, limited in height", function()
	eq(CombatRules.inSlamRadius(v(0, 0, 0), v(-9, 0, 0), 10, 8), true) -- behind counts too
	eq(CombatRules.inSlamRadius(v(0, 0, 0), v(7, 0, 7), 10, 8), true)
	eq(CombatRules.inSlamRadius(v(0, 0, 0), v(8, 0, 7), 10, 8), false)
	eq(CombatRules.inSlamRadius(v(0, 0, 0), v(2, 9, 0), 10, 8), false) -- too high
end)

----------------------------------------------------------------------------
suite("CombatRules.resolveSwing")

test("no parrier: everyone in the cone is eliminated", function()
	local outcome, idx, hit = CombatRules.resolveSwing({
		{ parrying = false, distance = 3, invulnerable = false },
		{ parrying = false, distance = 5, invulnerable = false },
	})
	eq(outcome, "eliminated")
	eq(idx, nil)
	eq(#hit, 2)
	eq(hit[1], 1)
	eq(hit[2], 2)
end)

test("one parrier blocks the whole swing, even for targets beside it", function()
	local outcome, idx, hit = CombatRules.resolveSwing({
		{ parrying = false, distance = 2, invulnerable = false }, -- the carrier standing next to the parrier
		{ parrying = true, distance = 4, invulnerable = false },
	})
	eq(outcome, "parried")
	eq(idx, 2)
	eq(#hit, 0)
end)

test("two parriers: only the nearest one is credited", function()
	local outcome, idx = CombatRules.resolveSwing({
		{ parrying = true, distance = 6, invulnerable = false },
		{ parrying = true, distance = 3, invulnerable = false },
	})
	eq(outcome, "parried")
	eq(idx, 2)
end)

test("empty swing is a whiff", function()
	local outcome, idx, hit = CombatRules.resolveSwing({})
	eq(outcome, "whiff")
	eq(idx, nil)
	eq(#hit, 0)
end)

test("invulnerable targets are ignored; others are still eliminated", function()
	local outcome, _, hit = CombatRules.resolveSwing({
		{ parrying = false, distance = 2, invulnerable = true }, -- dashing / spawn-protected / dead
		{ parrying = false, distance = 5, invulnerable = false },
	})
	eq(outcome, "eliminated")
	eq(#hit, 1)
	eq(hit[1], 2)
end)

test("only invulnerable targets in the cone: whiff", function()
	local outcome, _, hit = CombatRules.resolveSwing({
		{ parrying = false, distance = 2, invulnerable = true },
		{ parrying = false, distance = 4, invulnerable = true },
	})
	eq(outcome, "whiff")
	eq(#hit, 0)
end)

test("an invulnerable parrier does not block; the nearest vulnerable parrier does", function()
	local outcome, idx = CombatRules.resolveSwing({
		{ parrying = true, distance = 1, invulnerable = true },
		{ parrying = false, distance = 3, invulnerable = false },
		{ parrying = true, distance = 6, invulnerable = false },
	})
	eq(outcome, "parried")
	eq(idx, 3)
end)

test("an invulnerable parrier alone does not block: whiff", function()
	local outcome = CombatRules.resolveSwing({
		{ parrying = true, distance = 1, invulnerable = true },
	})
	eq(outcome, "whiff")
end)

----------------------------------------------------------------------------
suite("CombatRules.resolveSimultaneous")

local function tgt(id: string, parrying: boolean, distance: number, invulnerable: boolean?)
	return { id = id, parrying = parrying, distance = distance, invulnerable = invulnerable }
end

test("two attackers in each other's cones trade: both are eliminated", function()
	local outcomes, gone = CombatRules.resolveSimultaneous({
		{ attacker = "A", targets = { tgt("B", false, 4) } },
		{ attacker = "B", targets = { tgt("A", false, 4) } },
	})
	eq(outcomes[1].outcome, "eliminated")
	eq(outcomes[2].outcome, "eliminated")
	eq(#gone, 2)
	eq(gone[1], "B")
	eq(gone[2], "A")
end)

test("a shielded carrier is hit but not knocked out; others in the swing are", function()
	local shielded = { id = "C", parrying = false, distance = 3, shielded = true }
	local outcomes, gone = CombatRules.resolveSimultaneous({
		{ attacker = "A", targets = { shielded, tgt("D", false, 4) } },
		{ attacker = "B", targets = { shielded } },
	})
	eq(#gone, 1)
	eq(gone[1], "D")
	eq(#outcomes[1].hit, 2)
	eq(#outcomes[1].eliminated, 1)
	eq(outcomes[2].outcome, "eliminated") -- it connected: no whiff recovery
	eq(#outcomes[2].hit, 1)
	eq(#outcomes[2].eliminated, 0)
end)

test("order does not matter: same result with the swings reversed", function()
	local _, gone = CombatRules.resolveSimultaneous({
		{ attacker = "B", targets = { tgt("A", false, 4) } },
		{ attacker = "A", targets = { tgt("B", false, 4) } },
	})
	eq(#gone, 2)
end)

test("a target hit by two swings is eliminated once", function()
	local outcomes, gone = CombatRules.resolveSimultaneous({
		{ attacker = "A", targets = { tgt("C", false, 3) } },
		{ attacker = "B", targets = { tgt("C", false, 5) } },
	})
	eq(#gone, 1)
	eq(gone[1], "C")
	eq(outcomes[2].eliminated[1], "C")
end)

test("a parry blocks every same-frame swing it is inside", function()
	local outcomes, gone = CombatRules.resolveSimultaneous({
		{ attacker = "A", targets = { tgt("C", true, 3) } },
		{ attacker = "B", targets = { tgt("C", true, 5) } },
	})
	eq(outcomes[1].outcome, "parried")
	eq(outcomes[1].parrier, "C")
	eq(outcomes[2].outcome, "parried")
	eq(#gone, 0)
end)

test("a parried attacker can still be eliminated by another swing that frame", function()
	local outcomes, gone = CombatRules.resolveSimultaneous({
		{ attacker = "A", targets = { tgt("C", true, 3) } },
		{ attacker = "D", targets = { tgt("A", false, 4) } },
		{ attacker = "E", targets = { tgt("X", false, 2, true) } },
	})
	eq(outcomes[1].outcome, "parried")
	eq(outcomes[2].outcome, "eliminated")
	eq(outcomes[3].outcome, "whiff")
	eq(#gone, 1)
	eq(gone[1], "A")
end)

test("a non-lethal bash hits its targets without eliminating them", function()
	local outcomes, gone = CombatRules.resolveSimultaneous({
		{ attacker = "K", lethal = false, targets = { tgt("A", false, 3), tgt("B", false, 5), tgt("C", false, 2, true) } },
	})
	eq(outcomes[1].outcome, "hit")
	eq(#outcomes[1].hit, 2)
	eq(outcomes[1].hit[1], "A")
	eq(outcomes[1].hit[2], "B")
	eq(#outcomes[1].eliminated, 0)
	eq(#gone, 0)
end)

test("a bash is parried and whiffs like a swing", function()
	local outcomes, gone = CombatRules.resolveSimultaneous({
		{ attacker = "K", lethal = false, targets = { tgt("A", false, 3), tgt("B", true, 5) } },
		{ attacker = "L", lethal = false, targets = { tgt("D", false, 2, true) } },
	})
	eq(outcomes[1].outcome, "parried")
	eq(outcomes[1].parrier, "B")
	eq(#outcomes[1].hit, 0)
	eq(outcomes[2].outcome, "whiff")
	eq(#gone, 0)
end)

test("a bash and a hammer in the same frame: only the hammer eliminates", function()
	local outcomes, gone = CombatRules.resolveSimultaneous({
		{ attacker = "K", lethal = false, targets = { tgt("A", false, 3) } },
		{ attacker = "A", targets = { tgt("K", false, 3) } },
	})
	eq(outcomes[1].outcome, "hit")
	eq(outcomes[1].hit[1], "A")
	eq(outcomes[2].outcome, "eliminated")
	eq(#gone, 1)
	eq(gone[1], "K")
end)

----------------------------------------------------------------------------
suite("CombatRules parry miss and speed penalty")

test("a pending parry is missed only once its window has ended", function()
	eq(CombatRules.parryMissed(true, 10.25, 10.2), false) -- window still open
	eq(CombatRules.parryMissed(true, 10.25, 10.25), false) -- last instant still parries
	eq(CombatRules.parryMissed(true, 10.25, 10.26), true)
	eq(CombatRules.parryMissed(false, 10.25, 11), false) -- blocked (or never parried): no miss
end)

test("parryMissPenalty: lockout and slow both count from the window end", function()
	local lockEnd, slowEnd = CombatRules.parryMissPenalty(10.25, 0.4, 1.0)
	near(lockEnd, 10.65)
	near(slowEnd, 11.25)
end)

test("dashEnd: the later of invulnerability and dash duration", function()
	near(CombatRules.dashEnd(5, 0.12, 0.18), 5.18) -- i-frames shorter than the dash
	near(CombatRules.dashEnd(5, 0.23, 0.18), 5.23)
end)

local penaltyCfg = { WindupSpeedMultiplier = 0.5, RecoverySpeedMultiplier = 0.4, ParryMissSpeedMultiplier = 0.7 }

test("no penalty: full speed", function()
	near(CombatRules.speedPenalty(false, false, false, penaltyCfg), 1)
end)

test("each penalty alone applies its own multiplier", function()
	near(CombatRules.speedPenalty(true, false, false, penaltyCfg), 0.5)
	near(CombatRules.speedPenalty(false, true, false, penaltyCfg), 0.4)
	near(CombatRules.speedPenalty(false, false, true, penaltyCfg), 0.7)
end)

test("penalties don't stack: the lowest single multiplier wins", function()
	near(CombatRules.speedPenalty(true, false, true, penaltyCfg), 0.5)
	near(CombatRules.speedPenalty(false, true, true, penaltyCfg), 0.4)
	near(CombatRules.speedPenalty(true, true, true, penaltyCfg), 0.4)
end)

test("a broken shield caps the carrier's speed, without stacking on other slows", function()
	near(CombatRules.carrierSpeed(1.15, 1, false, 0.7), 1.15)
	near(CombatRules.carrierSpeed(1.15, 1, true, 0.7), 0.7)
	near(CombatRules.carrierSpeed(1.15, 0.5, true, 0.7), 0.575)
end)

----------------------------------------------------------------------------
suite("AntiCheatRules.impulseAllowance")

test("forced movement adds only bounded horizontal displacement", function()
	local impulses = { { startedAt = 1, endsAt = 1.5, speed = 80 } }
	near(AntiCheatRules.impulseAllowance(impulses, 0, 3, 40), 20)
	local extra = AntiCheatRules.impulseAllowance(impulses, 1, 1.25, 40)
	near(extra, 10)
	local origin = { X = 0, Y = 0, Z = 0 }
	eq(AntiCheatRules.tooFar(origin, { X = 20, Y = 0, Z = 0 }, 0.25, 40, 0.5, 2 + extra), false)
	eq(AntiCheatRules.tooFar(origin, { X = 23, Y = 0, Z = 0 }, 0.25, 40, 0.5, 2 + extra), true)
	near(AntiCheatRules.impulseAllowance(impulses, 1.5, 2, 40), 0)
end)

test("replacement impulses do not stack", function()
	local impulses = {
		{ startedAt = 1, endsAt = 2, speed = 80 },
		{ startedAt = 1.25, endsAt = 2.25, speed = 20 },
	}
	near(AntiCheatRules.impulseAllowance(impulses, 1, 2, 40), 10)
	AntiCheatRules.pruneImpulses(impulses, 2)
	eq(#impulses, 1)
	near(AntiCheatRules.impulseAllowance(impulses, 2, 3, 40), 0)
end)

suite("AntiCheatRules.tooFar")

-- Carrier cap 40 studs/s, 2 studs of tolerance, at most 0.25 s of banked time.
local function far(prev, cur, elapsed: number): boolean
	return AntiCheatRules.tooFar(prev, cur, elapsed, 40, 0.25, 2)
end

test("a normal frame of carrier movement passes", function()
	eq(far(v(0, 3, 0), v(0.45, 3, 0), 1 / 60), false) -- 26 studs/s (the carrier skid cap)
end)

test("a replication burst after a short stall passes", function()
	eq(far(v(0, 3, 0), v(2.6, 3, 0), 0.1), false) -- 0.1 s of carrier sprint arriving at once
end)

test("a teleport in one frame is caught", function()
	eq(far(v(0, 3, 0), v(30, 3, 0), 1 / 60), true)
end)

test("standing still can't bank time for a big jump", function()
	eq(far(v(0, 3, 0), v(20, 3, 0), 5), true) -- allowed caps at 40 * 0.25 + 2 = 12 studs
	eq(far(v(0, 3, 0), v(11, 3, 0), 5), false)
end)

test("vertical movement is ignored (falling, jumping)", function()
	eq(far(v(0, 30, 0), v(0, 3, 0), 1 / 60), false)
end)

----------------------------------------------------------------------------
suite("VoteRules")

local MODES = { "FFA", "Team2", "Team4" }
local function pickFirst(_n: number): number
	return 1
end
local function pickLast(n: number): number
	return n
end

test("tally counts votes per mode and ignores unknown modes", function()
	local counts = VoteRules.tally({ a = "Team2", b = "FFA", c = "FFA", d = "Bogus" }, MODES)
	eq(counts.Team2, 1)
	eq(counts.FFA, 2)
	eq(counts.Team4, 0)
	eq(counts.Bogus, nil)
end)

test("the mode with the most votes wins, whatever played last", function()
	eq(VoteRules.winner({ FFA = 1, Team2 = 3, Team4 = 0 }, MODES, "Team2", pickFirst), "Team2")
	eq(VoteRules.winner({ FFA = 0, Team2 = 0, Team4 = 1 }, MODES, "Team4", pickFirst), "Team4")
end)

test("a two-way tie goes to the mode that was not played last", function()
	eq(VoteRules.winner({ FFA = 1, Team2 = 1, Team4 = 0 }, MODES, "FFA", pickFirst), "Team2")
	eq(VoteRules.winner({ FFA = 1, Team2 = 1, Team4 = 0 }, MODES, "Team2", pickLast), "FFA")
end)

test("a tie not involving last game's mode is random between the tied modes", function()
	eq(VoteRules.winner({ FFA = 2, Team2 = 2, Team4 = 0 }, MODES, "Team4", pickFirst), "FFA")
	eq(VoteRules.winner({ FFA = 2, Team2 = 2, Team4 = 0 }, MODES, "Team4", pickLast), "Team2")
end)

test("nobody voting: last game's mode is out, random between the other two", function()
	local none = { FFA = 0, Team2 = 0, Team4 = 0 }
	eq(VoteRules.winner(none, MODES, "FFA", pickFirst), "Team2")
	eq(VoteRules.winner(none, MODES, "FFA", pickLast), "Team4")
end)

test("first game tie is random between all tied modes", function()
	local none = { FFA = 0, Team2 = 0, Team4 = 0 }
	eq(VoteRules.winner(none, MODES, nil, pickFirst), "FFA")
	eq(VoteRules.winner(none, MODES, nil, pickLast), "Team4")
	eq(VoteRules.winner({ FFA = 0, Team2 = 1, Team4 = 1 }, MODES, nil, pickFirst), "Team2")
end)

test("decided: a single mode is not decided until someone votes", function()
	eq(VoteRules.decided({}, { "Team2" }, 3, nil), false)
	eq(VoteRules.decided({ Team2 = 1 }, { "Team2" }, 2, nil), true)
end)

test("decided: everyone has voted", function()
	eq(VoteRules.decided({ FFA = 1, Team2 = 1, Team4 = 0 }, MODES, 0, nil), true)
end)

test("decided: a lead no rival can reach even with every remaining vote", function()
	-- 5 players: 3 for Team2, 0 elsewhere, 2 left -> a rival could get at most 2
	eq(VoteRules.decided({ FFA = 0, Team2 = 3, Team4 = 0 }, MODES, 2, nil), true)
	-- 4 players: 2 for Team2, 2 left -> a rival could tie
	eq(VoteRules.decided({ FFA = 0, Team2 = 2, Team4 = 0 }, MODES, 2, nil), false)
	-- 3 players: 1 vote, 2 left -> wide open
	eq(VoteRules.decided({ FFA = 0, Team2 = 1, Team4 = 0 }, MODES, 2, nil), false)
end)

test("decided: a rival that can only tie loses the tie only if it was played last", function()
	-- Team2 leads 2-0; 2 voters left could make FFA 2 or Team4 2 (a tie).
	-- Team4 could also reach 2 and wasn't played last, so it could still win that tie.
	eq(VoteRules.decided({ FFA = 0, Team2 = 2, Team4 = 0 }, MODES, 2, "FFA"), false)
	-- FFA can at best tie at 3, but it was played last so the tie goes to Team2; Team4 tops out at 2.
	eq(VoteRules.decided({ FFA = 1, Team2 = 3, Team4 = 0 }, MODES, 2, "FFA"), true)
end)

test("decided: an open tie with voters left is never certain", function()
	eq(VoteRules.decided({ FFA = 1, Team2 = 1, Team4 = 0 }, MODES, 1, "Team4"), false)
end)

test("decided: solo player voting ends it at once", function()
	eq(VoteRules.decided({ FFA = 0, Team2 = 0, Team4 = 1 }, MODES, 0, nil), true)
end)

----------------------------------------------------------------------------
suite("VoteRules.canCast")

test("accepts votes only while active, unlocked and before the deadline", function()
	eq(VoteRules.canCast(true, false, 9.99, 10), true)
	eq(VoteRules.canCast(true, false, 10, 10), false)
	eq(VoteRules.canCast(true, false, 10.01, 10), false)
	eq(VoteRules.canCast(true, true, 9.99, 10), false)
	eq(VoteRules.canCast(false, false, 9.99, 10), false)
end)

suite("MovementRules")

-- Mirrors Config.Skid (Config needs Roblox APIs, so the tests carry their own copy).
local SKID = {
	MinEntrySpeed = 10,
	Boost = 8,
	CarrierBoost = 4,
	MaxSpeed = 40,
	CarrierMaxSpeed = 26,
	Friction = 7,
	EndSpeed = 13,
	MaxDuration = 2.2,
	CarrierMaxDuration = 1.5,
	JumpRetention = 1.0,
	AirTurnRate = math.rad(40),
	CarrierAirTurnRate = math.rad(30),
	JumpCooldown = 0.15,
	CarrierJumpCooldown = 0.3,
	LandWindow = 0.25,
	LandBoost = 4,
	CarrierLandBoost = 2,
	MaxAirTime = 2.0,
	AirborneHeight = 1.5,
	TurnRate = math.rad(110),
	CarrierTurnRate = math.rad(70),
	TurnSpeedLoss = 0.3,
}
local WALK = 18
local FWD = { X = 0, Z = -1 }

local function angleOf(d: { X: number, Z: number }): number
	return math.atan2(d.X, -d.Z)
end

test("entry is refused below the minimum speed", function()
	local speed, boosted = MovementRules.skidEntry(9.9, true, false, SKID)
	eq(speed, nil)
	eq(boosted, false)
	eq(MovementRules.skidEntry(10, false, false, SKID), 10)
end)

test("the boost is applied only when ready", function()
	local withBoost, used = MovementRules.skidEntry(WALK, true, false, SKID)
	eq(withBoost, 26)
	eq(used, true)
	local without, usedNo = MovementRules.skidEntry(WALK, false, false, SKID)
	eq(without, WALK)
	eq(usedNo, false)
	eq(MovementRules.skidEntry(WALK, true, true, SKID), 22)
	eq(MovementRules.skidEntry(WALK, false, true, SKID), WALK)
end)

test("entry speed is capped, lower for the carrier", function()
	eq(MovementRules.skidEntry(70, true, false, SKID), 40) -- out of a dash
	eq(MovementRules.skidEntry(70, true, true, SKID), 26)
	eq(MovementRules.skidEntry(24, true, true, SKID), 26)
end)

test("step clamps speed to the cap", function()
	eq((MovementRules.skidStep(90, FWD, nil, 0.001, false, SKID)), 40)
	eq((MovementRules.skidStep(90, FWD, nil, 0.001, true, SKID)), 26)
end)

test("friction bleeds speed and a straight skid keeps its direction", function()
	local speed, dir = MovementRules.skidStep(30, FWD, nil, 0.5, false, SKID)
	near(speed, 26.5)
	near(dir.X, 0)
	near(dir.Z, -1)
	eq((MovementRules.skidStep(1, FWD, nil, 1, false, SKID)), 0) -- never negative
end)

test("the turn is limited by the turn rate", function()
	local _, dir = MovementRules.skidStep(30, FWD, { X = 1, Z = 0 }, 0.1, false, SKID)
	near(angleOf(dir), math.rad(11), 1e-6)
	local _, small = MovementRules.skidStep(30, FWD, { X = math.sin(0.05), Z = -math.cos(0.05) }, 0.1, false, SKID)
	near(angleOf(small), 0.05, 1e-6) -- a small turn reaches the target exactly
	local _, left = MovementRules.skidStep(30, FWD, { X = -1, Z = 0 }, 0.1, false, SKID)
	near(angleOf(left), -math.rad(11), 1e-6)
end)

test("the carrier turns slower", function()
	local want = { X = 1, Z = 0 }
	local _, normal = MovementRules.skidStep(20, FWD, want, 0.1, false, SKID)
	local _, carrier = MovementRules.skidStep(20, FWD, want, 0.1, true, SKID)
	near(angleOf(carrier), math.rad(7), 1e-6)
	eq(angleOf(carrier) < angleOf(normal), true)
end)

test("turning costs speed", function()
	local straight = MovementRules.skidStep(30, FWD, nil, 0.1, false, SKID)
	local turning = MovementRules.skidStep(30, FWD, { X = 1, Z = 0 }, 0.1, false, SKID)
	eq(turning < straight, true)
	near(turning, 29.3 * (1 - 0.3 * math.rad(11) / (math.pi / 2)), 1e-6)
end)

test("skidOver by speed and by duration", function()
	eq(MovementRules.skidOver(12.9, 0.1, SKID), true)
	eq(MovementRules.skidOver(13, 0.1, SKID), false)
	eq(MovementRules.skidOver(30, 2.19, SKID), false)
	eq(MovementRules.skidOver(30, 2.2, SKID), true)
	eq(MovementRules.skidOver(30, 1.49, SKID, true), false)
	eq(MovementRules.skidOver(30, 1.5, SKID, true), true)
	eq(MovementRules.skidOver(0, 3, SKID, false, true), false)
	eq(MovementRules.skidOver(0, 3, SKID, true, true), false)
end)

test("airborne skid retains straight-line speed and steers at the air turn rates", function()
	eq(MovementRules.skidStep(30, FWD, nil, 0.5, false, SKID, true), 30)
	eq(MovementRules.skidStep(30, FWD, nil, 0.5, true, SKID, true), 26)
	local want = { X = 1, Z = 0 }
	local speed, dir = MovementRules.skidStep(30, FWD, want, 0.1, false, SKID, true)
	near(angleOf(dir), math.rad(4), 1e-6)
	near(speed, 30 * (1 - 0.3 * 4 / 90), 1e-6)
	local _, carrierDir = MovementRules.skidStep(24, FWD, want, 0.1, true, SKID, true)
	near(angleOf(carrierDir), math.rad(3), 1e-6)
end)

test("slide-jump respects both cooldowns and retains speed up to the cap", function()
	eq(MovementRules.skidJump(30, 0.149, false, SKID), nil)
	eq(MovementRules.skidJump(30, 0.15, false, SKID), 30)
	eq(MovementRules.skidJump(50, 0.2, false, SKID), 40)
	eq(MovementRules.skidJump(24, 0.299, true, SKID), nil)
	eq(MovementRules.skidJump(24, 0.3, true, SKID), 24)
	eq(MovementRules.skidJump(30, 0.4, true, SKID), 26)
end)

test("continuing on landing boosts and clamps speed for both carrier states", function()
	eq(MovementRules.skidLand(30, false, SKID), 34)
	eq(MovementRules.skidLand(38, false, SKID), 40)
	eq(MovementRules.skidLand(20, true, SKID), 22)
	eq(MovementRules.skidLand(25, true, SKID), 26)
end)

test("the land window includes both endpoints", function()
	eq(MovementRules.inLandWindow(-0.001, SKID), false)
	eq(MovementRules.inLandWindow(0, SKID), true)
	eq(MovementRules.inLandWindow(0.25, SKID), true)
	eq(MovementRules.inLandWindow(0.251, SKID), false)
end)

test("airborne requires missing ground or height above the threshold", function()
	eq(MovementRules.airborne(nil, SKID), true)
	eq(MovementRules.airborne(1.49, SKID), false)
	eq(MovementRules.airborne(1.5, SKID), false)
	eq(MovementRules.airborne(1.51, SKID), true)
end)

-- Runs a straight skid at 60 fps; returns distance covered and time taken.
local function simulate(entry: number): (number, number)
	local dt = 1 / 60
	local speed, dir, elapsed, dist = entry, FWD, 0, 0
	while not MovementRules.skidOver(speed, elapsed, SKID) do
		speed, dir = MovementRules.skidStep(speed, dir, nil, dt, false, SKID)
		dist += speed * dt
		elapsed += dt
	end
	return dist, elapsed
end

test("a boosted skid from walk speed goes only slightly further than walking", function()
	local entry = MovementRules.skidEntry(WALK, true, false, SKID) :: number
	local dist, elapsed = simulate(entry)
	local walked = WALK * elapsed
	eq(dist > walked, true)
	eq(dist < walked * 1.2, true)
end)

test("spam-skidding without the boost can't beat walking", function()
	-- Skid whenever the cooldown allows; walk in between.
	local entry = MovementRules.skidEntry(WALK, false, false, SKID) :: number
	local dist, elapsed = simulate(entry)
	local cooldown = 0.35
	local average = (dist + WALK * cooldown) / (elapsed + cooldown)
	eq(average <= WALK, true)
end)

----------------------------------------------------------------------------
suite("CombatRules.inSwingCone vertical aim")

local V25 = math.rad(25)
local BODY = 2.5
local FWD = v(0, 0, -1)

test("no pitch given: a 3D reach check on the root", function()
	eq(CombatRules.inSwingCone(v(0, 10, 0), FWD, v(0, 3, -5), 9, math.rad(50)), true) -- 8.6 studs away
	eq(CombatRules.inSwingCone(v(0, 10, 0), FWD, v(0, 3, -5), 8, math.rad(50)), false)
end)

test("aiming up at a target's out-of-reach upper body misses", function()
	-- 15 ahead, 7 up, reach 16: only up to ~5.6 studs of height is reachable, so the feet (4.5 up)
	-- count but the head doesn't. Aimed at the head (49 degrees): miss; at the feet: hit.
	eq(CombatRules.inSwingCone(v(0, 0, 0), FWD, v(0, 7, -15), 16, math.rad(50), math.rad(49), V25, BODY), false)
	eq(CombatRules.inSwingCone(v(0, 0, 0), FWD, v(0, 7, -15), 16, math.rad(50), math.rad(17), V25, BODY), true)
end)

test("mid-air, looking down at an enemy below: hit; looking level or up: miss", function()
	local down = CombatRules.pitchOf(v(0, -5, -5)) -- -45 degrees
	local up = CombatRules.pitchOf(v(0, 5, -5))
	eq(CombatRules.inSwingCone(v(0, 8, 0), FWD, v(0, 3, -5), 8, math.rad(50), down, V25, BODY), true)
	eq(CombatRules.inSwingCone(v(0, 8, 0), FWD, v(0, 3, -5), 8, math.rad(50), 0, V25, BODY), false)
	eq(CombatRules.inSwingCone(v(0, 8, 0), FWD, v(0, 3, -5), 8, math.rad(50), up, V25, BODY), false)
end)

test("on the ground, a low or high aim still hits a target level with you; at the sky it doesn't", function()
	eq(CombatRules.inSwingCone(v(0, 3, 0), FWD, v(0, 3, -6), 8, math.rad(50), math.rad(-30), V25, BODY), true)
	eq(CombatRules.inSwingCone(v(0, 3, 0), FWD, v(0, 3, -6), 8, math.rad(50), math.rad(30), V25, BODY), true)
	eq(CombatRules.inSwingCone(v(0, 3, 0), FWD, v(0, 3, -6), 8, math.rad(50), math.rad(60), V25, BODY), false)
end)

test("aiming at a close target's head counts (the whole body, not just its centre)", function()
	local atHead = CombatRules.pitchOf(v(0, 1.5, -2)) -- 37 degrees up, 2 studs away
	eq(CombatRules.inSwingCone(v(0, 3, 0), FWD, v(0, 3, -2), 8, math.rad(50), atHead, V25, BODY), true)
end)

test("a lunge's cone checks the pitch too", function()
	local level = CombatRules.lungeConeOrigin(v(0, 3, 0), v(0, 3, -6), FWD, v(0, 3, -10), 8, math.rad(50), 0, V25, BODY)
	local skyward = CombatRules.lungeConeOrigin(v(0, 3, 0), v(0, 3, -6), FWD, v(0, 3, -10), 8, math.rad(50), math.rad(65), V25, BODY)
	assert(level ~= nil, "level aim should hit")
	eq(skyward, nil)
end)

suite("StatsRules")

local function sampleStats()
	local s = StatsRules.new()
	StatsRules.ensure(s, "a", "Ana", "Orange", false)
	StatsRules.ensure(s, "b", "Bo", "Blue", true)
	StatsRules.ensure(s, "c", "Cy", "Blue", false)
	StatsRules.add(s, "a", "goals", 2)
	StatsRules.add(s, "a", "kos", 1)
	StatsRules.add(s, "b", "kos", 3)
	StatsRules.add(s, "b", "steals", 2)
	StatsRules.add(s, "c", "blocks", 3)
	StatsRules.add(s, "c", "booms", 1)
	StatsRules.add(s, "c", "carry", 9.5)
	return s
end

test("adding to someone not in the match is ignored; ensure is idempotent", function()
	local s = sampleStats()
	StatsRules.add(s, "practice", "kos", 1)
	StatsRules.ensure(s, "a", "Ana", "Orange", false)
	eq(#s.order, 3)
	eq(s.rows.a.goals, 2)
end)

test("sorted puts the highest score first", function()
	local list = StatsRules.sorted(sampleStats())
	eq(list[1].id, "a") -- 2 goals, 1 K.O.: 220
	eq(list[2].id, "b") -- 3 K.O.s, 2 steals: 120
end)

test("an assist is worth 10 points", function()
	local s = sampleStats()
	local before = StatsRules.score(s.rows.c)
	StatsRules.add(s, "c", "assists", 2)
	eq(StatsRules.score(s.rows.c), before + 20)
end)

test("a bash assists a teammate's K.O. only, inside the window", function()
	eq(CombatRules.bashAssist("a", "Blue", "b", "Blue", 10, 12, 2), true)
	eq(CombatRules.bashAssist("a", "Blue", "b", "Blue", 10, 12.1, 2), false)
	eq(CombatRules.bashAssist("a", "Blue", "a", "Blue", 10, 11, 2), false) -- your own K.O.
	eq(CombatRules.bashAssist("a", "Orange", "b", "Blue", 10, 11, 2), false) -- another team's
	eq(CombatRules.bashAssist("a", "a", "b", "b", 10, 11, 2), false) -- FFA
end)

test("awards: MVP, finisher, then standout stats, each once and capped", function()
	local awards = StatsRules.awards(sampleStats(), "a")
	eq(#awards, 4)
	eq(awards[1].title, "MVP")
	eq(awards[1].id, "a")
	eq(awards[2].title, "FINISHER")
	eq(awards[3].title, "BOMB THIEF")
	eq(awards[3].id, "b")
	eq(awards[4].title, "THE WALL")
	local all = StatsRules.awards(sampleStats(), nil, 10)
	eq(all[#all].title, "KABOOM")
end)

test("streaks: count K.O.s since the last death; calls from 2 up", function()
	local s = sampleStats()
	eq(StatsRules.knockout(s, "a", "b"), 1)
	eq(StatsRules.knockout(s, "a", "c"), 2)
	eq(StatsRules.streakCall(2), "DOUBLE K.O.!")
	eq(StatsRules.knockout(s, "b", "a"), 1) -- a's streak ends
	eq(s.rows.a.streak, 0)
	eq(s.rows.a.bestStreak, 2)
	eq(StatsRules.knockout(s, nil, "b"), 0) -- an explosion ends b's streak, credits nobody
	eq(s.rows.b.streak, 0)
	eq(StatsRules.streakCall(1), nil)
	eq(StatsRules.streakCall(7), "UNSTOPPABLE!")
end)

test("an empty match gives no awards", function()
	local s = StatsRules.new()
	StatsRules.ensure(s, "a", "Ana", "Orange", false)
	eq(#StatsRules.awards(s, nil), 0)
end)

suite("BombRules.onGoalPad")

local PAD = v(0, 0, 0)

test("standing on the ring scores; just outside it doesn't", function()
	eq(BombRules.onGoalPad(PAD, 4, v(3, 3, 2), 3, 1.5), true)
	eq(BombRules.onGoalPad(PAD, 4, v(3.5, 3, 2.5), 3, 1.5), false)
end)

test("jumping over the ring doesn't score", function()
	eq(BombRules.onGoalPad(PAD, 4, v(0, 6, 0), 3, 1.5), false)
	eq(BombRules.onGoalPad(PAD, 4, v(0, 4.4, 0), 3, 1.5), true) -- just landing
end)

test("sliding low over it still counts", function()
	eq(BombRules.onGoalPad(PAD, 4, v(1, 2.2, 0), 3, 1.5), true)
end)

suite("CombatRules.slamRadius")

local SLAM_R = { SlamRadius = 12, SlamRadiusPerSpeed = 0.36, SlamRadiusMinSpeed = 18, SlamMaxRadius = 20 }

test("standing or walking: the base radius", function()
	near(CombatRules.slamRadius(0, SLAM_R), 12)
	near(CombatRules.slamRadius(18, SLAM_R), 12)
end)

test("faster is bigger, up to the cap", function()
	near(CombatRules.slamRadius(28, SLAM_R), 15.6)
	assert(CombatRules.slamRadius(35, SLAM_R) > CombatRules.slamRadius(28, SLAM_R))
	near(CombatRules.slamRadius(200, SLAM_R), 20)
end)

suite("MovementRules.kickAirStep")

local AIR = { AirDrag = 4, AirSteerAngle = math.rad(110) }

test("no input: keeps going straight, bleeding a little speed", function()
	local speed, dir = MovementRules.kickAirStep(36, { X = 1, Z = 0 }, nil, 0.5, math.rad(150), 18, AIR)
	near(speed, 34)
	near(dir.X, 1)
	near(dir.Z, 0)
end)

test("steers toward the stick at the turn rate, keeping speed", function()
	local speed, dir = MovementRules.kickAirStep(30, { X = 1, Z = 0 }, { X = 0, Z = 1 }, 0.1, math.rad(150), 18, AIR)
	near(speed, 29.6)
	near(math.atan2(dir.Z, dir.X), math.rad(15))
end)

test("still holding into the wall behind you: no brake, no turn back", function()
	local speed, dir = MovementRules.kickAirStep(30, { X = 1, Z = 0 }, { X = -1, Z = 0.05 }, 0.1, math.rad(150), 18, AIR)
	near(speed, 29.6)
	near(dir.X, 1)
	near(dir.Z, 0)
end)

test("never dragged under walking speed, never sped up to it", function()
	near((MovementRules.kickAirStep(18.5, { X = 1, Z = 0 }, nil, 0.5, math.rad(150), 18, AIR)), 18)
	near((MovementRules.kickAirStep(10, { X = 1, Z = 0 }, nil, 0.5, math.rad(150), 18, AIR)), 10)
end)

suite("MovementRules.wallKick")

local KICK = {
	BaseSpeed = 16,
	SpeedScale = 0.45,
	MaxSpeed = 32,
	CarrierBaseSpeed = 12,
	CarrierSpeedScale = 0.35,
	CarrierMaxSpeed = 22,
	UpSpeed = 30,
	UpScale = 0.15,
	MaxUp = 36,
	CarrierUpSpeed = 26,
	CarrierMaxUp = 28,
	AlongKeep = 0.7,
	MinPushFraction = 0.55,
	MaxAwayFraction = 0.3,
}
local WALL = { X = 1, Z = 0 } -- a wall facing +X: you hit it moving -X

local function len(d: { X: number, Z: number }): number
	return math.sqrt(d.X * d.X + d.Z * d.Z)
end

test("straight into a wall bounces straight back, scaled by speed", function()
	local out, up = MovementRules.wallKick({ X = -18, Z = 0 }, WALL, false, KICK)
	assert(out, "kick refused")
	near(out.X, 16 + 0.45 * 18)
	near(out.Z, 0)
	near(up, 30 + 0.15 * 18)
end)

test("faster in is faster out, up to the cap", function()
	local slow = MovementRules.wallKick({ X = -10, Z = 0 }, WALL, false, KICK)
	local fast = MovementRules.wallKick({ X = -30, Z = 0 }, WALL, false, KICK)
	local capped, up = MovementRules.wallKick({ X = -80, Z = 0 }, WALL, false, KICK)
	assert(slow and fast and capped)
	assert(len(fast) > len(slow), "speed should scale the kick")
	near(len(capped), 32)
	near(up, 36)
end)

test("the carrier's kick is weaker", function()
	local runner = MovementRules.wallKick({ X = -26, Z = 0 }, WALL, false, KICK)
	local carrier, up = MovementRules.wallKick({ X = -26, Z = 0 }, WALL, true, KICK)
	assert(runner and carrier)
	assert(len(carrier) < len(runner))
	near(len(carrier), 21.1)
	near(up, 28)
end)

test("a glancing kick keeps speed along the wall and still pushes off", function()
	local out = MovementRules.wallKick({ X = -6, Z = -30 }, WALL, false, KICK)
	assert(out, "kick refused")
	near(len(out), 16 + 0.45 * math.sqrt(36 + 900))
	assert(out.Z < -5, "keeps going along the wall")
	assert(out.X >= 0.55 * len(out) - 1e-6, "pushed away at least MinPushFraction")
end)

test("moving away from the wall: no kick", function()
	local out = MovementRules.wallKick({ X = 10, Z = -5 }, WALL, false, KICK)
	eq(out, nil)
end)

test("standing next to a wall still hops off it", function()
	local out, up = MovementRules.wallKick({ X = 0, Z = 0 }, WALL, false, KICK)
	assert(out)
	near(out.X, 16)
	near(up, 30)
end)

suite("CombatRules.deathFling")

local RAGDOLL = { HitFling = 40, HitLift = 20, ExplosionFling = 10, ExplosionLift = 60 }

test("a hammer K.O. throws the body away from the attacker and up", function()
	local x, y, z = CombatRules.deathFling(v(10, 0, 0), v(0, 0, 0), "hammer", RAGDOLL)
	near(x, 40)
	near(y, 20)
	near(z, 0)
end)

test("an explosion throws mostly up", function()
	local x, y, z = CombatRules.deathFling(v(0, 0, 5), v(0, 0, 0), "explosion", RAGDOLL)
	near(x, 0)
	near(y, 60)
	near(z, 10)
end)

test("no source still gives a finite fling", function()
	local x, y, z = CombatRules.deathFling(v(3, 0, 3), nil, "hammer", RAGDOLL)
	near(math.sqrt(x * x + z * z), 40)
	near(y, 20)
end)

test("the carrier's own explosion throws it out along the given angle", function()
	local x, y, z = CombatRules.deathFling(v(3, 0, 3), nil, "explosion", RAGDOLL, math.pi / 2)
	near(x, 0)
	near(y, 60)
	near(z, 10)
	-- Source at the body (the blast centre is the carrier): same as no source.
	local x2, _, z2 = CombatRules.deathFling(v(3, 0, 3), v(3, 0, 3), "explosion", RAGDOLL, math.pi)
	near(x2, -10)
	near(z2, 0)
end)

----------------------------------------------------------------------------
suite("SoundRules.pickOffset")

test("no previous play: any offset in [-1, 1]", function()
	near(SoundRules.pickOffset(0, nil, 0.4), -1)
	near(SoundRules.pickOffset(0.5, nil, 0.4), 0)
	near(SoundRules.pickOffset(1, nil, 0.4), 1)
end)

test("always stays at least gap away from the last offset", function()
	for _, last in { -1, -0.7, -0.2, 0, 0.3, 0.9, 1 } do
		for i = 0, 100 do
			local r = SoundRules.pickOffset(i / 100, last, 0.4)
			assert(r >= -1 - 1e-9 and r <= 1 + 1e-9, "out of range")
			assert(math.abs(r - last) >= 0.4 - 1e-9, ("too close: last %s got %s"):format(last, r))
		end
	end
end)

test("spreads evenly over both sides of the gap", function()
	-- last 0, gap 0.4: allowed [-1, -0.4] and [0.4, 1], 0.6 each
	near(SoundRules.pickOffset(0, 0, 0.4), -1)
	near(SoundRules.pickOffset(0.25, 0, 0.4), -0.7)
	near(SoundRules.pickOffset(0.75, 0, 0.4), 0.7)
	near(SoundRules.pickOffset(1, 0, 0.4), 1)
end)

---------------------------------------------------------------------------------------------------------------------------------------------------
suite("TelemetryRules")

test("recent blocks can be claimed once per attacker and expire independently", function()
	local blocks = { first = 10, second = 11, expired = 8, stale = 9 }
	TelemetryRules.expireBlocks(blocks, 12, 2)
	eq(blocks.expired, nil)
	eq(TelemetryRules.takeBlock(blocks, "first", 12, 2), true)
	eq(TelemetryRules.takeBlock(blocks, "first", 12, 2), false)
	eq(TelemetryRules.takeBlock(blocks, "second", 12, 2), true)
	eq(TelemetryRules.takeBlock({ stale = 9 }, "stale", 12, 2), false)
end)

local function vstate(over: any)
	local s = { windingUp = false, recoveryUntil = 0, stunnedUntil = 0, parryLockUntil = 0, parrySlowUntil = 0, parryReady = true, carrying = false }
	for k, val in over do
		s[k] = val
	end
	return s
end

test("classifyVictim: free victim is exposed", function()
	eq(TelemetryRules.classifyVictim(vstate({}), 10), "exposed")
end)

test("classifyVictim: each state maps to its class", function()
	eq(TelemetryRules.classifyVictim(vstate({ windingUp = true }), 10), "winding")
	eq(TelemetryRules.classifyVictim(vstate({ recoveryUntil = 11 }), 10), "recovering")
	eq(TelemetryRules.classifyVictim(vstate({ stunnedUntil = 11 }), 10), "stunned")
	eq(TelemetryRules.classifyVictim(vstate({ parryLockUntil = 11 }), 10), "parryLocked")
	eq(TelemetryRules.classifyVictim(vstate({ parrySlowUntil = 11 }), 10), "parrySlowed")
	eq(TelemetryRules.classifyVictim(vstate({ parryLockUntil = 11, parrySlowUntil = 12 }), 10), "parryLocked") -- committed first
	eq(TelemetryRules.classifyVictim(vstate({ parryReady = false }), 10), "parryCooldown")
	eq(TelemetryRules.classifyVictim(vstate({ carrying = true }), 10), "carrying")
end)

test("classifyVictim: expired timers don't count", function()
	eq(TelemetryRules.classifyVictim(vstate({ recoveryUntil = 10, stunnedUntil = 9, parrySlowUntil = 1 }), 10), "exposed")
end)

test("classifyVictim: priority follows victim_state order", function()
	eq(TelemetryRules.classifyVictim(vstate({ windingUp = true, stunnedUntil = 20, carrying = true }), 10), "winding")
	eq(TelemetryRules.classifyVictim(vstate({ stunnedUntil = 20, parryReady = false, carrying = true }), 10), "stunned")
	eq(TelemetryRules.classifyVictim(vstate({ parryReady = false, carrying = true }), 10), "parryCooldown")
end)

test("withinWindow: inclusive, never-happened and future are false", function()
	eq(TelemetryRules.withinWindow(10, 12, 2), true)
	eq(TelemetryRules.withinWindow(10, 12.1, 2), false)
	eq(TelemetryRules.withinWindow(nil, 12, 2), false)
	eq(TelemetryRules.withinWindow(13, 12, 2), false)
end)

test("median: odd, even, empty", function()
	eq(TelemetryRules.median({ 5, 1, 3 }), 3)
	eq(TelemetryRules.median({ 4, 1, 3, 2 }), 2.5)
	eq(TelemetryRules.median({}), nil)
end)

test("add: humans only count human subjects", function()
	local t = TelemetryRules.new()
	TelemetryRules.add(t, false, "swings", 2)
	TelemetryRules.add(t, true, "swings", 3)
	eq(t.all.swings, 5)
	eq(t.humans.swings, 2)
end)

test("summarize: derived rates", function()
	local t = TelemetryRules.new()
	TelemetryRules.add(t, false, "swings", 10)
	TelemetryRules.add(t, false, "swingsHit", 4)
	TelemetryRules.add(t, false, "kills", 4)
	TelemetryRules.add(t, false, "parries", 5)
	TelemetryRules.add(t, false, "parryBlocks", 2)
	TelemetryRules.add(t, false, "parryMisses", 3)
	TelemetryRules.add(t, false, "missesPunished", 1)
	TelemetryRules.add(t, false, "counterKills", 1)
	TelemetryRules.add(t, true, "victim_exposed", 3)
	TelemetryRules.add(t, true, "victim_winding", 1)
	TelemetryRules.add(t, false, "fastTime", 5)
	TelemetryRules.add(t, false, "aliveTime", 20)
	TelemetryRules.addHold(t, false, 4, "goal")
	TelemetryRules.addHold(t, true, 8, "drop")
	TelemetryRules.addHold(t, true, 6, "drop")
	local s = TelemetryRules.summarize(t)
	near(s.rates.hitRate, 0.4)
	near(s.rates.killsPerSwing, 0.4)
	near(s.rates.parryBlockRate, 0.4)
	near(s.rates.missPunishRate, 1 / 3)
	near(s.rates.counterKillRate, 0.5)
	near(s.rates.exposedKillShare, 0.75)
	near(s.rates.fastTimeShare, 0.25)
	eq(s.holds.median, 6)
	eq(s.holds.humanMedian, 4)
	eq(s.counts.holdEnd_drop, 2)
	eq(s.humanCounts.victim_exposed, nil)
end)

test("summarize: skid chain statistics include zero-land skids and track humans", function()
	local t = TelemetryRules.new()
	TelemetryRules.addChain(t, false, 0)
	TelemetryRules.addChain(t, false, 2)
	TelemetryRules.addChain(t, true, 5)
	local s = TelemetryRules.summarize(t)
	eq(s.chainMedian, 2)
	eq(s.chainMax, 5)
	eq(s.humanChainMedian, 1)
	eq(s.humanChainMax, 2)
end)

test("summarize: nothing to divide by leaves the rate out", function()
	local s = TelemetryRules.summarize(TelemetryRules.new())
	eq(s.rates.hitRate, nil)
	eq(s.holds.median, nil)
	eq(s.chainMedian, nil)
	eq(s.chainMax, nil)
end)

suite("LifetimeRules")

test("normalize: nil, junk and negatives become zero; numbers are floored", function()
	local z = LifetimeRules.normalize(nil)
	eq(z.kos, 0)
	eq(z.wins, 0)
	eq(z.goals, 0)
	local t = LifetimeRules.normalize({ kos = 12.7, wins = -3, goals = "5", extra = 9 })
	eq(t.kos, 12)
	eq(t.wins, 0)
	eq(t.goals, 0)
	eq(LifetimeRules.normalize({ kos = 0 / 0 }).kos, 0)
	eq(LifetimeRules.normalize("broken").wins, 0)
end)

test("merge adds pending to saved without changing either", function()
	local saved = { kos = 10, wins = 2, goals = 4 }
	local pending = { kos = 3, wins = 1, goals = 0 }
	local m = LifetimeRules.merge(saved, pending)
	eq(m.kos, 13)
	eq(m.wins, 3)
	eq(m.goals, 4)
	eq(saved.kos, 10)
	eq(pending.kos, 3)
end)

test("subtract keeps increments made while a save was in flight", function()
	local pending = { kos = 5, wins = 1, goals = 2 }
	local snapshot = LifetimeRules.copy(pending)
	pending.kos += 2 -- a K.O. during the save
	LifetimeRules.subtract(pending, snapshot)
	eq(pending.kos, 2)
	eq(pending.wins, 0)
	eq(pending.goals, 0)
	eq(LifetimeRules.isEmpty(pending), false)
	LifetimeRules.subtract(pending, { kos = 9, wins = 0, goals = 0 })
	eq(pending.kos, 0) -- never negative
	eq(LifetimeRules.isEmpty(pending), true)
end)

test("apply merges once per operation id and keeps the last few ids", function()
	local snap = { kos = 2, wins = 1, goals = 0 }
	local r1 = LifetimeRules.apply({ kos = 5, wins = 0, goals = 1 }, snap, "a", 3)
	eq(r1.kos, 7)
	eq(r1.wins, 1)
	local again = LifetimeRules.apply(r1, snap, "a", 3) -- the retry of a save that did commit
	eq(again.kos, 7)
	local r = LifetimeRules.apply(nil, snap, "b", 3)
	r = LifetimeRules.apply(r, snap, "c", 3)
	r = LifetimeRules.apply(r, snap, "d", 3)
	r = LifetimeRules.apply(r, snap, "e", 3)
	eq(#r.ops, 3)
	eq(r.ops[1], "c")
	eq(r.kos, 8)
end)

test("blocks: counted, saved, and zero for records from before they were tracked", function()
	eq(LifetimeRules.normalize({ kos = 4 }).blocks, 0)
	local pending = LifetimeRules.zero()
	pending.blocks = 2
	eq(LifetimeRules.isEmpty(pending), false)
	local r = LifetimeRules.apply({ kos = 4, blocks = 5 }, LifetimeRules.copy(pending), "a", 3)
	eq(r.blocks, 7)
	eq(r.kos, 4)
	LifetimeRules.subtract(pending, { kos = 0, wins = 0, goals = 0, blocks = 2 })
	eq(LifetimeRules.isEmpty(pending), true)
end)

test("matches, steals, assists and slam K.O.s are saved like the rest", function()
	eq(LifetimeRules.normalize({ kos = 4 }).matches, 0)
	local pending = LifetimeRules.zero()
	pending.matches, pending.steals, pending.assists, pending.slamKos = 1, 2, 3, 4
	local r = LifetimeRules.apply({ matches = 10, kos = 1 }, LifetimeRules.copy(pending), "a", 3)
	eq(r.matches, 11)
	eq(r.steals, 2)
	eq(r.assists, 3)
	eq(r.slamKos, 4)
	eq(r.kos, 1)
	eq(LifetimeRules.normalize(r).slamKos, 4)
end)

test("apply keeps counters a newer server wrote", function()
	local r = LifetimeRules.apply({ kos = 1, futureStat = 7 }, LifetimeRules.zero(), "a", 3)
	eq(r.futureStat, 7)
	eq(r.kos, 1)
end)

test("board lays live totals over the global page", function()
	local global = { { id = 1, name = "A", value = 9 }, { id = 2, name = "B", value = 5 }, { id = 3, name = "C", value = 4 } }
	local live = { { id = 3, name = "C", value = 7 }, { id = 1, name = "A", value = 2 }, { id = 4, name = "D", value = 0 } }
	local rows = LifetimeRules.board(global, live, 3)
	eq(#rows, 3)
	eq(rows[1].id, 1)
	eq(rows[1].value, 9) -- a live total that hasn't loaded yet never lowers the saved one
	eq(rows[2].id, 3)
	eq(rows[2].value, 7)
	eq(rows[3].id, 2)
	eq(#LifetimeRules.board({}, live, 3), 2) -- no zeros
	eq(LifetimeRules.board(global, { { id = 5, name = "E", value = 6 } }, 2)[2].id, 5)
	eq(#LifetimeRules.board(global, live, 1), 1)
	eq(global[3].value, 4)
end)

test("retryDelay doubles and caps", function()
	eq(LifetimeRules.retryDelay(1, 1, 8), 1)
	eq(LifetimeRules.retryDelay(2, 1, 8), 2)
	eq(LifetimeRules.retryDelay(3, 1, 8), 4)
	eq(LifetimeRules.retryDelay(5, 1, 8), 8)
end)

suite("ProgressRules")

local PCFG = {
	FriendPercent = 10, FriendPercentCap = 30,
	RewardRowTime = 0.22, RewardLevelTime = 0.4, RewardFillTime = 0.45,
	CodeMaxBytes = 32,
	Calendar = {
		{ coins = 10, xp = 10 }, { coins = 10, xp = 15 }, { coins = 15, xp = 15 },
		{ coins = 15, xp = 20 }, { coins = 20, xp = 20 }, { coins = 20, xp = 25 },
		{ coins = 25, xp = 30 },
	},
	Playtime = { { seconds = 300, coins = 5, xp = 10 }, { seconds = 900, coins = 10, xp = 15 }, { seconds = 1800, coins = 15, xp = 20 } },
	FirstLevelXp = 100, LevelBase = 150, LevelStep = 35, LevelCap = 1200,
	LevelCoinsBase = 50, LevelCoinsStep = 10, LevelCoinsCap = 500,
	Pay = {
		finish = { coins = 20, xp = 60 }, win = { coins = 30, xp = 40 },
		ko = { coins = 5, xp = 10, cap = 6 }, steal = { coins = 5, xp = 10, cap = 3 },
		block = { coins = 3, xp = 5, cap = 4 }, goal = { coins = 15, xp = 25, cap = 3 },
		relay = { coins = 8, xp = 15, cap = 3 }, assist = { coins = 3, xp = 5, cap = 4 },
	},
	ActionCoinCap = 60, ActionXpCap = 120, BotKoFactor = 0.5,
	QuestTiers = { "easy", "medium", "hard" },
	Quests = {
		play2 = { tier = "easy", stat = "play", target = 2, coins = 60, xp = 100 },
		kos3 = { tier = "easy", stat = "kos", target = 3, coins = 60, xp = 100 },
		goal1 = { tier = "medium", stat = "goals", target = 1, coins = 90, xp = 150 },
		win1 = { tier = "medium", stat = "win", target = 1, coins = 90, xp = 150 },
		relay1 = { tier = "hard", stat = "relays", target = 1, coins = 120, xp = 200 },
		kos10 = { tier = "hard", stat = "kos", target = 10, coins = 120, xp = 200 },
	},
	Items = {
		dash = { kind = "ability" },
		blink = { kind = "ability", price = 1500 },
		grapple = { kind = "ability", price = 1500 },
		classic = { kind = "skin" },
		ember = { kind = "skin", price = 1200 },
	},
	StarterItems = { "dash", "classic" },
	DefaultAbility = "dash",
	DefaultSkin = "classic",
}

local function summary(over: { [string]: any }): any
	local s = ProgressRules.emptySummary()
	s.finished = true
	for k, v in over do
		(s :: any)[k] = v
	end
	return s
end

do
	-- A small synthetic catalog exercises disabled and conflicting ids.
	local cfg = table.clone(PCFG)
	cfg.CoinPacks = {
		{ id = "off", coins = 600, productId = 0, label = "Off" },
		{ id = "one", coins = 1500, productId = 1, label = "One" },
		{ id = "two", coins = 3300, productId = 2, label = "Two" },
	}
	cfg.ReceiptLimit = 3

	test("pack lookup rejects disabled, unknown, ambiguous and malformed products", function()
		eq(ProgressRules.coinPack(cfg, 1).coins, 1500)
		eq(ProgressRules.coinPack(cfg, 2).id, "two")
		for _, bad in { 0, -1, 0.5, 3, "1", {}, true, math.huge, 0/0 } do
			eq(ProgressRules.coinPack(cfg, bad), nil)
		end
		local other = table.clone(cfg)
		other.CoinPacks = { cfg.CoinPacks[2], cfg.CoinPacks[2] }
		eq(ProgressRules.coinPack(other, 1), nil)
		for _, bad in { 0, -1, 0.5, "100", 0/0, math.huge } do
			other.CoinPacks = { { productId = 1, coins = bad } }
			eq(ProgressRules.coinPack(other, 1), nil)
		end
	end)

	test("invalid purchases never change coins or reserve ids", function()
		local p = ProgressRules.new(cfg)
		for _, bad in { "", " ", "a\0b", string.rep("x", 129), 12, false, {} } do
			eq(ProgressRules.depositPurchase(cfg, p, 1, bad), false)
		end
		eq(ProgressRules.depositPurchase(cfg, p, 1, nil), false)
		eq(ProgressRules.depositPurchase(cfg, p, 0, "ok"), false)
		eq(ProgressRules.depositPurchase(cfg, p, 99, "ok"), false)
		eq(#p.receipts, 0)
		eq(p.coins, 0)
		p.coins = 1e12 - 1
		eq(ProgressRules.depositPurchase(cfg, p, 1, "ok"), false)
		eq(#p.receipts, 0)
		eq(p.coins, 1e12 - 1)
	end)

	test("purchases pay once per id across saves without match, quest or boost credit", function()
		local p = ProgressRules.new(cfg)
		ProgressRules.rollDay(cfg, p, 10, 1)
		p.coins = 32
		eq(ProgressRules.depositPurchase(cfg, p, 1, "a"), true)
		eq(ProgressRules.depositPurchase(cfg, p, 1, "a"), false)
		eq(p.coins, 1532)
		eq(p.xp, 0)
		eq(p.daily.firstWin, false)
		for _, quest in p.daily.quests do
			eq(quest.progress, 0)
		end
		local saved = ProgressRules.normalize(cfg, p)
		eq(ProgressRules.depositPurchase(cfg, saved, 2, "a"), false)
		eq(ProgressRules.depositPurchase(cfg, saved, 1, "b"), true)
		eq(saved.coins, 3032)
		eq(#p.receipts, 1)
		local report = ProgressRules.applyMatch(cfg, saved, summary({ won = true, friends = 3 }), 10, 1)
		eq(saved.coins, 3032 + report.coins + report.rewards[1].coins)
		eq(report.lines[4].coins, 30)
	end)

	test("normalize keeps only newest unique purchase ids even after retirement", function()
		local p = ProgressRules.normalize(cfg, { receipts = { "old", "a", 7, "b", "c", "a", {}, "", false } })
		eq(table.concat(p.receipts, ","), "b,c,a")
		ProgressRules.depositPurchase(cfg, p, 2, "d")
		eq(table.concat(p.receipts, ","), "c,a,d")
		local retired = table.clone(cfg)
		retired.CoinPacks = {}
		eq(table.concat(ProgressRules.normalize(retired, p).receipts, ","), "c,a,d")
		eq(#ProgressRules.normalize(cfg, {}).receipts, 0)
		eq(#ProgressRules.normalize(cfg, { receipts = "bad" }).receipts, 0)
	end)

	test("retry from an unpaid balance preserves a pending claim and concurrent income", function()
		local live = ProgressRules.new(cfg)
		ProgressRules.rollDay(cfg, live, 10, 1)
		local claim = ProgressRules.reward(cfg, live, {}, 10 * 86400, "calendar", 1, 10)
		local function stage()
			local copy = ProgressRules.normalize(cfg, live)
			ProgressRules.deposit(cfg, copy, claim)
			ProgressRules.depositPurchase(cfg, copy, 1, "paid")
			return copy
		end
		local timeout = stage()
		eq(live.coins, 0)
		eq(#live.receipts, 0)
		ProgressRules.applyMatch(cfg, live, summary({}), 10, 1)
		local retry = stage()
		eq(retry.coins, timeout.coins + live.coins)
		eq(retry.calendarStep, 1)
		eq(ProgressRules.depositPurchase(cfg, ProgressRules.normalize(cfg, retry), 1, "paid"), false)
	end)
end

test("level curve: one match to level 2, then rising steps, capped", function()
	eq(ProgressRules.xpToNext(PCFG, 1), 100)
	eq(ProgressRules.xpToNext(PCFG, 2), 150)
	eq(ProgressRules.xpToNext(PCFG, 3), 185)
	eq(ProgressRules.xpToNext(PCFG, 100), 1200)
	local lv, into, need = ProgressRules.level(PCFG, 0)
	eq(lv, 1); eq(into, 0); eq(need, 100)
	lv, into = ProgressRules.level(PCFG, 99)
	eq(lv, 1); eq(into, 99)
	lv, into, need = ProgressRules.level(PCFG, 100 + 150 + 10)
	eq(lv, 3); eq(into, 10); eq(need, 185)
end)

test("level rewards grow and cap", function()
	eq(ProgressRules.levelReward(PCFG, 2), 70)
	eq(ProgressRules.levelReward(PCFG, 5), 100)
	eq(ProgressRules.levelReward(PCFG, 80), 500)
end)

test("an unfinished match pays nothing", function()
	local s = summary({ finished = false, kos = 5, won = true })
	eq(#ProgressRules.payout(PCFG, s), 0)
end)

test("payout: finish, actions and win", function()
	local lines = ProgressRules.payout(PCFG, summary({ kos = 2, goals = 1, won = true }))
	local c, x = 0, 0
	for _, l in lines do
		c += l.coins
		x += l.xp
	end
	eq(c, 20 + 10 + 15 + 30)
	eq(x, 60 + 20 + 25 + 40)
end)

test("payout: per-row caps and the action pool cap", function()
	local lines = ProgressRules.payout(PCFG, summary({ kos = 20, goals = 3, steals = 3, relays = 3 }))
	local action = 0
	for _, l in lines do
		if l.label ~= "Match played" and l.label ~= "Win" then
			action += l.coins
		end
	end
	eq(action, 60, "action coins capped at ActionCoinCap")
end)

test("payout: assists pay, up to their cap", function()
	eq((ProgressRules.actionTotals(PCFG, summary({ assists = 2 }))), 6)
	eq((ProgressRules.actionTotals(PCFG, summary({ assists = 9 }))), 12)
end)

test("payout: bot K.O.s pay half", function()
	local lines = ProgressRules.payout(PCFG, summary({ kos = 4, botKos = 4 }))
	local c = 0
	for _, l in lines do
		c += l.coins
	end
	eq(c, 20 + 10)
end)

test("payout: one K.O. line, which doesn't say who was a bot", function()
	local lines = ProgressRules.payout(PCFG, summary({ kos = 3, botKos = 2 }))
	eq(#lines, 2)
	eq(lines[2].label, "K.O.s x3") eq(lines[2].coins, 5 + 5) eq(lines[2].xp, 10 + 10)
	eq(#ProgressRules.payout(PCFG, summary({ kos = 0 })), 1)
	eq(ProgressRules.payout(PCFG, summary({ kos = 12, botKos = 12 }))[2].label, "K.O.s x6") -- the cap
end)

test("first win of the day doubles that match once", function()
	local p = ProgressRules.new(PCFG)
	local r = ProgressRules.applyMatch(PCFG, p, summary({ won = true }), 100, 1)
	eq(r.firstWin, true)
	local doubled = false
	for _, l in r.lines do
		if l.label:find("FIRST WIN") then
			doubled = l.coins == 50 and l.xp == 100
		end
	end
	eq(doubled, true)
	local r2 = ProgressRules.applyMatch(PCFG, p, summary({ won = true }), 100, 1)
	eq(r2.firstWin, false)
	local r3 = ProgressRules.applyMatch(PCFG, p, summary({ won = true }), 101, 1)
	eq(r3.firstWin, true, "new day")
end)

test("friend boost uses capped match coins only, rounds once and requires eligibility", function()
	for n, percent in { [0] = 0, 10, 20, 30, 30, 30 } do
		local s = summary({ friends = n, kos = 1 })
		local p = ProgressRules.new(PCFG)
		local report = ProgressRules.applyMatch(PCFG, p, s, 1, 1)
		eq(report.coins, 25 + math.floor(25 * percent / 100 + 0.5))
		eq(report.xp, 70)
		eq(#report.lines, if n == 0 then 2 else 3)
		if n > 0 then
			eq(report.lines[3].label, ("Friend boost +%d%%"):format(percent))
			eq(report.lines[3].xp, 0)
		end
	end
	local p = ProgressRules.new(PCFG)
	local missed = ProgressRules.applyMatch(PCFG, p, summary({ finished = false, friends = 3, won = true }), 1, 1)
	eq(#missed.lines, 0)
	eq(p.coins, 0)
	local full = ProgressRules.applyMatch(PCFG, p, summary({ friends = 4, kos = 12, goals = 4 }), 1, 1)
	-- 20 finish plus 60 capped actions, excluding all quest and level coins.
	eq(full.lines[4].coins, 24)
	eq(full.lines[4].label, "Friend boost +30%")
end)

test("queued summaries keep their friend counts and only double the first win", function()
	local pending = { summary({ won = true, friends = 2 }), summary({ won = true, friends = 1 }) }
	local p = ProgressRules.new(PCFG)
	local base = ProgressRules.new(PCFG)
	for i, s in pending do
		local before = p.coins
		local r = ProgressRules.applyMatch(PCFG, p, s, 7, 4)
		local plain = ProgressRules.applyMatch(PCFG, base, summary({ won = true }), 7, 4)
		local bonus = if i == 1 then 20 else 5
		eq(r.firstWin, i == 1)
		eq(r.coins, plain.coins + bonus)
		eq(r.xp, plain.xp)
		eq(p.coins - before >= r.coins, true)
		eq(p.coins - base.coins, if i == 1 then 20 else 25)
	end
end)

do
	local function profile()
		local p = ProgressRules.new(PCFG)
		p.daily.day = 12 -- keep random quests out of the amounts under test
		return p
	end

	test("2x coins doubles only eligible base coins and leaves action pops at base", function()
		for _, owned in { false, true } do
			local p = profile()
			local s = summary({ coinPass = owned, kos = 1, botKos = 1 })
			local popCoins, popXp = ProgressRules.actionTotals(PCFG, s)
			eq(popCoins, 3) -- 5 * 0.5, rounded once
			eq(popXp, 5)
			local r = ProgressRules.applyMatch(PCFG, p, s, 12, 1)
			eq(r.baseCoins, 23)
			eq(r.coins, if owned then 46 else 23)
			eq(p.coins, r.coins)
			eq(p.xp, 65)
			eq(#r.lines, if owned then 3 else 2)
			if owned then
				eq(r.lines[3].label, "2x coins")
				eq(r.lines[3].coins, 23)
				eq(r.lines[3].xp, 0)
			end
		end
	end)

	test("2x coins keeps first win and friend boost on their original bases", function()
		local p = profile()
		local s = summary({ coinPass = true, won = true, friends = 2 })
		local first = ProgressRules.applyMatch(PCFG, p, s, 12, 1)
		eq(first.lines[3].coins, 50) -- first win
		eq(first.lines[4].coins, 20) -- friends, 20% of 100
		eq(first.lines[5].coins, 50) -- pass, one base win
		eq(first.coins, 170)
		eq(first.xp, 200)
		eq(p.coins, 170 + 70) -- level 2
		local again = ProgressRules.applyMatch(PCFG, p, s, 12, 1)
		eq(again.coins, 50 + 10 + 50)
		eq(again.xp, 100)
	end)

	test("2x coins uses capped actions, excluding quests, levels, gifts and codes", function()
		local p = profile()
		p.daily.quests = { { kind = "kos10", target = 10, progress = 0, coins = 120, xp = 200, done = false } }
		local s = summary({ won = true, friends = 4, coinPass = true, kos = 15, goals = 5, steals = 6 })
		local r = ProgressRules.applyMatch(PCFG, p, s, 12, 1)
		eq(r.baseCoins, 20 + 60 + 30)
		eq(r.lines[#r.lines].coins, 110)
		eq(r.coins, 110 + 110 + 66 + 110) -- the finished quest waits to be claimed
		eq(r.xp, 220 * 2)
		local levelCoins = 0
		for _, reward in r.rewards do
			levelCoins += reward.coins
		end
		eq(p.coins, r.coins + levelCoins)
		local claimed = p.coins
		eq((ProgressRules.claimQuest(PCFG, p, 1)), true)
		eq(p.coins >= claimed + 120, true) -- no 2x on the quest itself
		local before = p.coins
		ProgressRules.deposit(PCFG, p, { kind = "calendar", key = "1", day = 12, coins = 10, xp = 0 })
		ProgressRules.deposit(PCFG, p, { kind = "code", key = "A", day = 12, coins = 25, xp = 0 })
		eq(p.coins - before, 35)
	end)

	test("an unfinished match never gives a pass bonus", function()
		local p = profile()
		local s = summary({ finished = false, coinPass = true, won = true, kos = 10, friends = 3 })
		local r = ProgressRules.applyMatch(PCFG, p, s, 12, 1)
		eq(r.baseCoins, 0)
		eq(#r.lines, 0)
		eq(p.coins, 0)
		eq(p.xp, 0)
		eq(p.daily.firstWin, false)
	end)

	test("queued matches retain the pass decisions made before profile load", function()
		local pending = {
			summary({ won = true, coinPass = false, friends = 2 }),
			summary({ won = true, coinPass = true, friends = 1 }),
		}
		local p = ProgressRules.normalize(PCFG, profile())
		local first = ProgressRules.applyMatch(PCFG, p, pending[1], 12, 1)
		local second = ProgressRules.applyMatch(PCFG, p, pending[2], 12, 1)
		eq(first.coins, 120)
		eq(second.coins, 105)
		eq(second.lines[#second.lines].label, "2x coins")
		eq(ProgressRules.resolveCoinPass(p, first, true), false)
		eq(ProgressRules.resolveCoinPass(p, second, true), false)
	end)

	test("unknown pass pays ordinary rewards immediately and can be resolved only once", function()
		for _, confirmed in { false, true } do
			local p = profile()
			local s = summary({ won = true, friends = 2 })
			s.coinPass = nil
			local r = ProgressRules.applyMatch(PCFG, p, s, 12, 1)
			eq(r.coins, 120)
			eq(p.coins, 190)
			eq(r.coinPass, nil)
			p.coins -= 15 -- concurrent wallet change
			eq(ProgressRules.resolveCoinPass(p, r, confirmed), confirmed)
			eq(ProgressRules.resolveCoinPass(p, r, true), false)
			eq(r.coins, if confirmed then 170 else 120)
			eq(#r.lines, if confirmed then 5 else 4)
			eq(p.coins, r.coins + 70 - 15)
			eq(p.xp, 200)
		end
	end)
end

test("reward display skips rows and level segments to the natural endpoint without paying again", function()
	local p = ProgressRules.new(PCFG)
	local r = ProgressRules.applyMatch(PCFG, p, summary({ won = true, goals = 3, friends = 2 }), 2, 1)
	local balance = p.coins
	local bar = #r.lines * PCFG.RewardRowTime
	local final = bar + (r.levelAfter - r.levelBefore) * PCFG.RewardLevelTime
	eq(r.levelAfter >= 3, true)
	local rows, lv, fraction, done = ProgressRules.rewardFrame(PCFG, r, bar + 0.2, false)
	eq(rows, #r.lines)
	eq(lv, r.levelBefore)
	near(fraction, 0.5)
	eq(done, false)
	for _, t in { 0, 0.25, bar + 0.2, final + 0.1, final + 1 } do
		rows, lv, fraction, done = ProgressRules.rewardFrame(PCFG, r, t, t < final + 1)
		eq(rows, #r.lines)
		eq(lv, r.levelAfter)
		eq(fraction, 1)
		eq(done, true)
	end
	eq(p.coins, balance)
end)

test("level-ups during a match pay their rewards", function()
	local p = ProgressRules.new(PCFG)
	local r = ProgressRules.applyMatch(PCFG, p, summary({ won = true, kos = 2 }), 5, 7)
	eq(r.levelBefore, 1)
	eq(r.levelAfter >= 2, true)
	eq(#r.rewards, r.levelAfter - r.levelBefore)
	local rewardCoins = 0
	for _, w in r.rewards do
		rewardCoins += w.coins
	end
	eq(p.coins, r.coins + rewardCoins)
end)

test("daily quests: one per tier, same for a player all day, different days differ", function()
	local a = ProgressRules.rollQuests(PCFG, 500, 42)
	local b = ProgressRules.rollQuests(PCFG, 500, 42)
	eq(#a, 3)
	for i = 1, 3 do
		eq(a[i].kind, b[i].kind)
	end
	eq(PCFG.Quests[a[1].kind].tier, "easy")
	eq(PCFG.Quests[a[3].kind].tier, "hard")
	local differs = false
	for d = 501, 520 do
		local c = ProgressRules.rollQuests(PCFG, d, 42)
		for i = 1, 3 do
			if c[i].kind ~= a[i].kind then
				differs = true
			end
		end
	end
	eq(differs, true)
end)

test("quests progress across matches and pay once", function()
	local p = ProgressRules.new(PCFG)
	ProgressRules.rollDay(PCFG, p, 9, 3)
	p.daily.quests = { { kind = "kos3", target = 3, progress = 0, coins = 60, xp = 100, done = false } }
	local r1 = ProgressRules.applyMatch(PCFG, p, summary({ kos = 2 }), 9, 3)
	eq(#r1.quests, 0)
	local r2 = ProgressRules.applyMatch(PCFG, p, summary({ kos = 2 }), 9, 3)
	eq(#r2.quests, 1)
	eq(p.daily.quests[1].done, true)
	local r3 = ProgressRules.applyMatch(PCFG, p, summary({ kos = 5 }), 9, 3)
	eq(#r3.quests, 0)
end)

test("finished quests pay only when claimed, once", function()
	local p = ProgressRules.new(PCFG)
	ProgressRules.rollDay(PCFG, p, 9, 3)
	p.daily.quests = { { kind = "kos3", target = 3, progress = 0, coins = 60, xp = 1, done = false, claimed = false } }
	eq((ProgressRules.claimQuest(PCFG, p, 1)), false)
	ProgressRules.applyMatch(PCFG, p, summary({ kos = 3 }), 9, 3)
	eq(p.daily.quests[1].done, true)
	eq(p.daily.quests[1].claimed, false)
	local coins, xp = p.coins, p.xp
	eq((ProgressRules.claimQuest(PCFG, p, 1)), true)
	eq(p.coins, coins + 60)
	eq(p.xp, xp + 1)
	eq((ProgressRules.claimQuest(PCFG, p, 1)), false)
	eq((ProgressRules.claimQuest(PCFG, p, 2)), false)
	eq(p.coins, coins + 60)
end)

test("old saves count done quests as already claimed", function()
	local p = ProgressRules.new(PCFG)
	ProgressRules.rollDay(PCFG, p, 9, 3)
	local old = ProgressRules.normalize(PCFG, p)
	old.daily.quests[1].done, old.daily.quests[1].claimed = true, nil
	old.daily.quests[2].done, old.daily.quests[2].claimed = true, false
	local n = ProgressRules.normalize(PCFG, old)
	eq(n.daily.quests[1].claimed, true)
	eq(n.daily.quests[2].claimed, false)
	eq(n.daily.quests[3].claimed, false)
end)

test("reroll replaces unfinished quests once a day", function()
	local p = ProgressRules.new(PCFG)
	ProgressRules.rollDay(PCFG, p, 9, 3)
	p.daily.quests[1].done = true
	local kept = p.daily.quests[1].kind
	eq(ProgressRules.reroll(PCFG, p, 3), true)
	eq(p.daily.quests[1].kind, kept)
	eq(ProgressRules.reroll(PCFG, p, 3), false)
end)

test("shop: buy needs coins, can't buy twice", function()
	local p = ProgressRules.new(PCFG)
	local ok, why = ProgressRules.buy(PCFG, p, "blink")
	eq(ok, false); eq(why, "coins")
	p.coins = 2000
	ok = ProgressRules.buy(PCFG, p, "blink")
	eq(ok, true); eq(p.coins, 500)
	ok, why = ProgressRules.buy(PCFG, p, "blink")
	eq(ok, false); eq(why, "owned")
	ok, why = ProgressRules.buy(PCFG, p, "dash")
	eq(ok, false); eq(why, "unknown")
end)

test("an old profile with a used free pick keeps the ability and drops the field", function()
	local p = ProgressRules.normalize(PCFG, { picked = true, owned = { grapple = true }, equipped = { ability = "grapple" } })
	eq(p.owned.grapple, true)
	eq(p.equipped.ability, "grapple")
	eq((p :: any).picked, nil)
end)

test("equip: owned items only", function()
	local p = ProgressRules.new(PCFG)
	ProgressRules.rollDay(PCFG, p, 0, 1)
	eq(ProgressRules.equip(PCFG, p, "blink"), false, "no free trials")
	eq(ProgressRules.activeAbility(PCFG, p), "dash")
	p.owned.blink = true
	eq(ProgressRules.equip(PCFG, p, "blink"), true)
	eq(ProgressRules.activeAbility(PCFG, p), "blink")
	eq(ProgressRules.equip(PCFG, p, "ember"), false)
end)

test("unlock-all accounts own every item; others don't", function()
	local cfg = table.clone(PCFG) :: any
	cfg.UnlockAll = { [7] = true }
	local mine, other = ProgressRules.new(cfg), ProgressRules.new(cfg)
	ProgressRules.grantAll(cfg, mine, 7)
	ProgressRules.grantAll(cfg, other, 8)
	for id in cfg.Items do
		eq(mine.owned[id], true)
		eq(ProgressRules.equip(cfg, mine, id), true)
	end
	eq(other.owned.blink, nil)
end)

test("normalize cleans a bad record", function()
	local p = ProgressRules.normalize(PCFG, {
		xp = -5, coins = 1e15, owned = { ember = true, nope = true }, equipped = { ability = "blink", skin = "ember" },
		daily = { day = 3, quests = { { kind = "kos3", target = 3, progress = 1 }, { kind = "bogus" } } },
	})
	eq(p.xp, 0); eq(p.coins, 0)
	eq(p.owned.ember, true); eq(p.owned.nope, nil); eq(p.owned.dash, true)
	eq(p.equipped.ability, "dash", "an unowned ability isn't kept equipped")
	eq(ProgressRules.activeAbility(PCFG, p), "dash")
	eq(p.equipped.skin, "ember")
	eq(#p.daily.quests, 1)
	eq(ProgressRules.normalize(PCFG, nil).equipped.skin, "classic")
end)

test("human and bot K.O.s share one cap", function()
	local lines = ProgressRules.payout(PCFG, summary({ kos = 12, botKos = 6 }))
	local kos = 0
	for _, l in lines do
		if l.label:find("K.O.s") then
			kos += l.coins
		end
	end
	eq(kos, 6 * 5, "six human K.O.s use the whole cap")
end)

test("actionTotals match the payout's action rows", function()
	local s = summary({ kos = 2, botKos = 1, goals = 1 })
	local c, x = ProgressRules.actionTotals(PCFG, s)
	eq(c, 5 + 3 + 15) -- one human K.O., one bot K.O. (2.5 rounds to 3), one goal
	eq(x, 10 + 5 + 25)
end)

test("reroll never hands back the same unfinished quest when there's another", function()
	for user = 1, 40 do
		local p = ProgressRules.new(PCFG)
		ProgressRules.rollDay(PCFG, p, 777, user)
		local before = {}
		for i, q in p.daily.quests do
			before[i] = q.kind
		end
		ProgressRules.reroll(PCFG, p, user)
		for i, q in p.daily.quests do
			if q.kind == before[i] then
				error("user " .. user .. " got " .. q.kind .. " again")
			end
		end
	end
end)

suite("Calendar, playtime and codes")

local midnight = 100 * 86400
local codes = { ALPHA = { coins = 15, xp = 20 }, END = { coins = 1, xp = 1, expiresAt = midnight + 10 } }
local function profile()
	local p = ProgressRules.new(PCFG)
	ProgressRules.rollDay(PCFG, p, 100, 1)
	return p
end

local function request(p, kind, value, day, now)
	return ProgressRules.reward(PCFG, p, codes, now or midnight, kind, value, day or 100)
end

test("existing v1 save keeps daily progress, ownership and balances", function()
	local old = profile()
	old.daily.firstWin, old.daily.rerolled = true, true
	old.daily.quests[1].progress = 1
	old.coins, old.xp, old.owned.ember = 77, 18, true
	old.calendarDay, old.calendarStep, old.redeemed, old.daily.played, old.daily.paid = nil, nil, nil, nil, nil
	local p = ProgressRules.normalize(PCFG, old)
	eq(p.coins, 77)
	eq(p.xp, 18)
	eq(p.owned.ember, true)
	eq(p.daily.firstWin and p.daily.rerolled, true)
	eq(p.daily.quests[1].progress, 1)
	eq(p.daily.played, 0)
	eq(next(p.redeemed), nil)
	eq(request(p, "calendar", 1).coins, 10)
end)

test("seven paid days, no streak loss on gaps, then loop", function()
	local p = profile()
	for i = 1, 8 do
		local day = 100 + 3 * (i - 1)
		ProgressRules.rollDay(PCFG, p, day, 1)
		local step = (i - 1) % 7 + 1
		local r = request(p, "calendar", step, day, day * 86400)
		eq(r.coins, PCFG.Calendar[step].coins)
		ProgressRules.deposit(PCFG, p, r)
		p = ProgressRules.normalize(PCFG, p)
		local shown, ready = ProgressRules.calendar(PCFG, p.calendarStep, p.calendarDay, day)
		eq(shown, step)
		eq(ready, false)
		eq(request(p, "calendar", step, day, day * 86400 + 86399), nil)
	end
end)

test("refuse wrong step, bogus milestones, client date and stale midnight click", function()
	local p = profile()
	eq(request(p, "calendar", 7), nil)
	eq(request(p, "calendar", 1, 101), nil)
	eq(request(p, "bonus", 1), nil)
	for _, i in { 0, -1, 99, 0/0, math.huge, 1.5, {}, "1" } do
		eq(request(p, "playtime", i), nil)
	end
	ProgressRules.rollDay(PCFG, p, 101, 1)
	eq(request(p, "calendar", 1, 100, midnight + 86400), nil)
	eq(p.coins, 0)
end)

test("time is cumulative across saves, never counts offline or backward intervals", function()
	local p = profile()
	local cursor = ProgressRules.advance(PCFG, p, 1, midnight, midnight + 120)
	eq(ProgressRules.advance(PCFG, p, 1, cursor, midnight), cursor)
	p = ProgressRules.normalize(PCFG, p)
	cursor = ProgressRules.advance(PCFG, p, 1, midnight + 3000, midnight + 3179.9)
	eq(request(p, "playtime", 1), nil)
	ProgressRules.advance(PCFG, p, 1, cursor, midnight + 3180)
	near(p.daily.played, 300)
	local r = request(p, "playtime", 1)
	ProgressRules.deposit(PCFG, p, r)
	eq(request(ProgressRules.normalize(PCFG, p), "playtime", 1), nil)
	eq(request(p, "playtime", 2), nil)
end)

test("milestones claim independently and reset at UTC midnight", function()
	local p = profile()
	ProgressRules.advance(PCFG, p, 1, midnight, midnight + 1800)
	for _, i in { 3, 1, 2 } do
		ProgressRules.deposit(PCFG, p, request(p, "playtime", i))
		eq(request(p, "playtime", i), nil)
	end
	eq(p.coins, 30)
	eq(p.xp, 45)
	local _, rolled = ProgressRules.advance(PCFG, p, 1, midnight + 1800, midnight + 86401)
	eq(rolled, true)
	eq(p.daily.played, 1)
	eq(next(p.daily.paid), nil)
	eq(request(p, "playtime", 1, 101, midnight + 86401), nil)
end)

test("an in-flight payment crossing midnight does not take tomorrow's slot", function()
	local p = profile()
	p.daily.played = 900
	local r = request(p, "playtime", 2)
	ProgressRules.rollDay(PCFG, p, 101, 1)
	ProgressRules.advance(PCFG, p, 1, midnight + 86399, midnight + 87300)
	ProgressRules.deposit(PCFG, p, r)
	eq(p.daily.played, 900)
	eq(request(p, "playtime", 2, 101, midnight + 87300).coins, 10)
end)

test("playtime stops at the end of the active window and idle time is never back-paid", function()
	local p = profile()
	local cursor = ProgressRules.advance(PCFG, p, 1, midnight, midnight + 100, midnight + 60)
	near(p.daily.played, 60)
	cursor = ProgressRules.advance(PCFG, p, 1, cursor, midnight + 1000, midnight + 60)
	near(p.daily.played, 60)
	ProgressRules.advance(PCFG, p, 1, cursor, midnight + 1030, midnight + 1060)
	near(p.daily.played, 90)
	ProgressRules.advance(PCFG, p, 1, midnight + 86390, midnight + 86500, midnight + 86420)
	near(p.daily.played, 20) -- a new day: only the part after midnight, up to the window
end)

test("an item reward is kept, and pays coins to a player who already owns it", function()
	local cfg = table.clone(PCFG)
	cfg.Calendar = { { coins = 5, xp = 10, item = "blink", ifOwned = 300 } }
	local p = profile()
	local r = ProgressRules.reward(cfg, p, {}, midnight, "calendar", 1, 100)
	local coins, item = ProgressRules.deposit(cfg, p, r)
	eq(coins, 5)
	eq(item, "blink")
	eq(p.owned.blink, true)
	eq(p.coins, 5)
	coins, item = ProgressRules.deposit(cfg, p, r)
	eq(coins, 0)
	eq(item, nil)
	eq(p.coins, 5)
	ProgressRules.rollDay(cfg, p, 101, 1)
	coins, item = ProgressRules.deposit(cfg, p, ProgressRules.reward(cfg, p, {}, midnight + 86400, "calendar", 1, 101))
	eq(coins, 305)
	eq(item, nil)
	eq(p.coins, 310)
	eq(ProgressRules.normalize(cfg, p).owned.blink, true)
end)

test("a case reward adds one Premium Case, once per claim", function()
	local cfg = table.clone(PCFG)
	cfg.Calendar = { { coins = 0, xp = 10, case = "premium" } }
	local p = profile()
	local before = p.cases.premium
	local r = ProgressRules.reward(cfg, p, {}, midnight, "calendar", 1, 100)
	eq(r and r.case, "premium")
	local coins, item, case = ProgressRules.deposit(cfg, p, r)
	eq(coins, 0)
	eq(item, nil)
	eq(case, "premium")
	eq(p.cases.premium, before + 1)
	coins, item, case = ProgressRules.deposit(cfg, p, r) -- a repeat gives nothing
	eq(case, nil)
	eq(p.cases.premium, before + 1)
	eq(ProgressRules.normalize(cfg, p).cases.premium, before + 1)
end)

test("the live calendar and playtime rows are sound", function()
	local live = require("@lune/luau").load(require("@lune/fs").readFile("src/shared/Config.luau"), { environment = table.clone(require("@lune/roblox")) })().Progress
	eq(#live.Calendar, 7)
	eq(live.Calendar[2].item, "blink")
	eq(live.Calendar[7].item, "corebreaker")
	eq(live.Calendar[5].case, "premium")
	local week = 0
	for _, row in live.Calendar do
		week += row.coins
		if row.item then
			eq(live.Items[row.item] ~= nil and row.ifOwned > 0, true)
		end
	end
	eq(week, 1250)
	eq(ProgressRules.buy(live, ProgressRules.new(live), "corebreaker"), false) -- never for sale
	local day, last = 0, 0
	for _, row in live.Playtime do
		eq(row.seconds > last, true)
		last = row.seconds
		day += row.coins
	end
	eq(day, 265)
end)

test("codes trim and fold, receipts survive rollover and rejoin", function()
	local p = profile()
	local r = request(p, "code", "  aLpHa\t")
	ProgressRules.deposit(PCFG, p, r)
	ProgressRules.rollDay(PCFG, p, 102, 1)
	p = ProgressRules.normalize(PCFG, p)
	local again, reason = request(p, "code", "ALPHA", 102, midnight + 172800)
	eq(again, nil)
	eq(reason, "used")
	eq(p.coins, 15)
	eq(p.xp, 20)
end)

test("expired at the exact second, malformed and oversized codes never grant", function()
	local p = profile()
	eq(request(p, "code", "end", 100, midnight + 9.9).coins, 1)
	local r, status = request(p, "code", "END", 100, midnight + 10)
	eq(r, nil)
	eq(status, "expired")
	for _, value in { " ", "AL PHA", "bad", string.rep(" ", 28) .. "ALPHA", 123, {} } do
		local invalid, why = request(p, "code", value)
		eq(invalid, nil)
		eq(why, "invalid")
	end
	eq(p.xp, 0)
end)

test("repeating an accepted deposit on the same day cannot pay twice", function()
	local p = profile()
	p.daily.played = 301.5
	for _, r in { request(p, "calendar", 1), request(p, "playtime", 1), (request(p, "code", "alpha")) } do
		ProgressRules.deposit(PCFG, p, r)
		p = ProgressRules.normalize(PCFG, p)
		ProgressRules.deposit(PCFG, p, r)
	end
	eq(p.coins, 30)
	eq(p.xp, 40)
	near(p.daily.played, 301.5)
end)

test("a timed-out save stages the same grant again, including just one level bonus", function()
	local p = profile()
	p.xp = 95
	local r = request(p, "code", "ALPHA")
	for _ = 1, 3 do
		local image = ProgressRules.normalize(PCFG, p)
		ProgressRules.deposit(PCFG, image, r)
		eq(image.coins, 85)
		eq(image.xp, 115)
		eq(request(ProgressRules.normalize(PCFG, image), "code", "alpha"), nil)
	end
	eq(p.coins, 0)
	eq(p.redeemed.ALPHA, nil)
	-- A match paid while UpdateAsync yielded. Reconcile on top of its level reward.
	ProgressRules.applyMatch(PCFG, p, summary({}), 100, 1)
	ProgressRules.deposit(PCFG, p, r)
	eq(p.coins, 20 + 70 + 15)
	eq(p.xp, 175)
	eq(request(p, "code", "alpha"), nil)
end)

suite("RelayRules")

local RCFG = { Radius = 18, Window = 4, StealWindow = 3 }

test("steal -> score credits the stealer", function()
	local s = RelayRules.new()
	RelayRules.pickup(RCFG, s, "o1", "Orange", 0)
	RelayRules.knockout(RCFG, s, "b1", "Blue", "o1", nil, 5)
	RelayRules.pickup(RCFG, s, "b2", "Blue", 6)
	local h = RelayRules.goal(RCFG, s, "b2", 15)
	eq(#h, 1); eq(h[1].id, "b1"); eq(h[1].kind, "steal")
end)

test("a steal picked up too late, or by the stealer, or by the enemy, doesn't count", function()
	local s = RelayRules.new()
	RelayRules.pickup(RCFG, s, "o1", "Orange", 0)
	RelayRules.knockout(RCFG, s, "b1", "Blue", "o1", nil, 5)
	RelayRules.pickup(RCFG, s, "b2", "Blue", 9)
	eq(#RelayRules.goal(RCFG, s, "b2", 12), 0)
	RelayRules.pickup(RCFG, s, "o1", "Orange", 20)
	RelayRules.knockout(RCFG, s, "b1", "Blue", "o1", nil, 21)
	RelayRules.pickup(RCFG, s, "b1", "Blue", 22)
	eq(#RelayRules.goal(RCFG, s, "b1", 25), 0, "the stealer scored it himself")
	RelayRules.pickup(RCFG, s, "o1", "Orange", 30)
	RelayRules.knockout(RCFG, s, "b1", "Blue", "o1", nil, 31)
	RelayRules.pickup(RCFG, s, "o2", "Orange", 32)
	RelayRules.pickup(RCFG, s, "b2", "Blue", 33)
	eq(#RelayRules.goal(RCFG, s, "b2", 36), 0, "the enemy got it first")
end)

test("clear and shield near the carrier just before the goal count; far or early don't", function()
	local s = RelayRules.new()
	RelayRules.pickup(RCFG, s, "b1", "Blue", 0)
	RelayRules.knockout(RCFG, s, "b2", "Blue", "o1", 10, 5) -- clear, near
	RelayRules.block(RCFG, s, "b3", "Blue", 30, 6) -- too far
	RelayRules.knockout(RCFG, s, "o2", "Orange", "b9", 5, 6) -- enemy K.O.: nothing
	local h = RelayRules.goal(RCFG, s, "b1", 8)
	eq(#h, 1); eq(h[1].id, "b2"); eq(h[1].kind, "clear")
	RelayRules.pickup(RCFG, s, "b1", "Blue", 10)
	RelayRules.block(RCFG, s, "b3", "Blue", 12, 11)
	eq(#RelayRules.goal(RCFG, s, "b1", 20), 0, "the block was more than 4 s before the goal")
end)

test("a later play near the carrier replaces an expired one's kind", function()
	local s = RelayRules.new()
	RelayRules.pickup(RCFG, s, "b1", "Blue", 0)
	RelayRules.block(RCFG, s, "b2", "Blue", 5, 1)
	RelayRules.knockout(RCFG, s, "b2", "Blue", "o1", 5, 8)
	local h = RelayRules.goal(RCFG, s, "b1", 10)
	eq(#h, 1); eq(h[1].kind, "clear")
end)

test("a drop without a K.O. keeps a pending steal", function()
	local s = RelayRules.new()
	RelayRules.pickup(RCFG, s, "o1", "Orange", 0)
	RelayRules.knockout(RCFG, s, "b1", "Blue", "o1", nil, 5)
	RelayRules.drop(s)
	RelayRules.pickup(RCFG, s, "b2", "Blue", 6)
	eq(#RelayRules.goal(RCFG, s, "b2", 9), 1)
end)

test("a drop clears the carry's helpers", function()
	local s = RelayRules.new()
	RelayRules.pickup(RCFG, s, "b1", "Blue", 0)
	RelayRules.block(RCFG, s, "b3", "Blue", 5, 1)
	RelayRules.reset(s)
	RelayRules.pickup(RCFG, s, "b1", "Blue", 2)
	eq(#RelayRules.goal(RCFG, s, "b1", 3), 0)
end)

suite("SpawnRules")
test("a spawn with someone on it is never picked while another is clear", function()
	local spawns = { v(0, 3, -45), v(0, 3, -15), v(0, 3, 15), v(0, 3, 45) }
	local bodies = { v(0.5, 3, -45), v(0, 3, -15), v(-1, 3, 46) }
	for k = 0, 10 do
		eq(SpawnRules.pick(spawns, bodies, 8, k / 10), 3)
	end
end)

test("any clear spawn can come up, whatever the roll", function()
	local spawns = { v(0, 3, -45), v(0, 3, -15), v(0, 3, 15), v(0, 3, 45) }
	eq(SpawnRules.pick(spawns, { v(0, 3, -15) }, 8, 0), 1)
	eq(SpawnRules.pick(spawns, { v(0, 3, -15) }, 8, 0.5), 3)
	eq(SpawnRules.pick(spawns, { v(0, 3, -15) }, 8, 0.999), 4)
	eq(SpawnRules.pick(spawns, {}, 8, 1), 4)
end)

test("all taken: the one with the most room; height doesn't count as room", function()
	local spawns = { v(0, 3, 0), v(0, 3, 30) }
	eq(SpawnRules.pick(spawns, { v(1, 3, 0), v(5, 3, 30) }, 8, 0), 2)
	eq(SpawnRules.pick(spawns, { v(0, 40, 0) }, 8, 0), 2, "someone about to land there")
end)

suite("LateJoinRules")
test("a running match can be joined until its closing seconds", function()
	for _, state in { "Countdown", "Live", "GoalPause" } do
		eq(LateJoinRules.open(state, 180, false, false, 20), true, state)
	end
	for _, state in { "Idle", "Results" } do
		eq(LateJoinRules.open(state, 180, false, false, 20), false, state)
	end
	eq(LateJoinRules.open("Live", 20, false, false, 20), true)
	eq(LateJoinRules.open("Live", 19.9, false, false, 20), false)
end)

test("nobody joins sudden death or the pause after the winning goal", function()
	eq(LateJoinRules.open("Live", 0, true, false, 0), false)
	eq(LateJoinRules.open("GoalPause", 100, false, true, 20), false)
end)

test("a newcomer goes to the side with fewer players, then the one behind", function()
	local function side(orange, blue, orangeScore, blueScore, previous)
		return LateJoinRules.side({
			{ side = "Orange", humans = orange, score = orangeScore or 0 },
			{ side = "Blue", humans = blue, score = blueScore or 0 },
		}, 4, previous)
	end
	eq(side(2, 1), "Blue")
	eq(side(1, 2), "Orange")
	eq(side(1, 2, 4, 0), "Orange", "even teams come before the score")
	eq(side(1, 1, 3, 1), "Blue")
	eq(side(1, 1, 2, 2), "Orange")
	eq(side(4, 3), "Blue")
	eq(side(4, 4), nil)
end)

test("someone who left and came back stays on their side while it has room", function()
	local sides = { { side = "Orange", humans = 1, score = 0 }, { side = "Blue", humans = 3, score = 4 } }
	eq(LateJoinRules.side(sides, 4, "Blue"), "Blue")
	sides[2].humans = 4
	eq(LateJoinRules.side(sides, 4, "Blue"), "Orange")
end)

test("the bot that makes way is down, or else furthest from the bomb, and never the carrier", function()
	local function bot(carrying, down, distance)
		return { carrying = carrying, down = down, distance = distance }
	end
	eq(LateJoinRules.bot({ bot(false, false, 10), bot(false, false, 60), bot(false, false, 30) }), 2)
	eq(LateJoinRules.bot({ bot(false, false, 90), bot(false, true, 0) }), 2)
	eq(LateJoinRules.bot({ bot(false, true, 5), bot(false, false, 90) }), 1)
	eq(LateJoinRules.bot({ bot(true, false, 90), bot(false, false, 10) }), 2)
	eq(LateJoinRules.bot({ bot(true, false, 0) }), nil)
	eq(LateJoinRules.bot({}), nil)
end)

suite("New players who quit their first match")
test("how long they lasted picks the step", function()
	for _, case in { { 0, 1 }, { 19.9, 1 }, { 20, 2 }, { 59, 2 }, { 60, 3 }, { 120, 4 }, { 179, 4 }, { 180, 5 }, { 900, 5 } } do
		eq(TelemetryRules.quitStep(case[1]), case[2])
	end
	for i = 2, #TelemetryRules.QUIT_STEPS do
		assert(TelemetryRules.QUIT_STEPS[i].at > TelemetryRules.QUIT_STEPS[i - 1].at)
	end
end)

test("the lead is over the best other side, scored or not", function()
	eq(TelemetryRules.lead({}, "Orange"), 0)
	eq(TelemetryRules.lead({ Orange = 2 }, "Orange"), 2)
	eq(TelemetryRules.lead({ Orange = 2 }, "Blue"), -2)
	eq(TelemetryRules.lead({ Orange = 1, Blue = 3, Green = 4 }, "Orange"), -3)
end)

test("the fields say how it was going", function()
	local function fields(kos, deaths, lead)
		return table.concat({ TelemetryRules.quitFields(kos, deaths, lead) }, ", ")
	end
	eq(fields(0, 0, nil), "K.O.s - 0, Deaths - 0, Score - not in the match")
	eq(fields(1, 2, 0), "K.O.s - 1 or 2, Deaths - 1 or 2, Score - level")
	eq(fields(2, 3, 1), "K.O.s - 1 or 2, Deaths - 3 to 5, Score - winning")
	eq(fields(3, 5, -2), "K.O.s - 3 or more, Deaths - 3 to 5, Score - losing by 1 or 2")
	eq(fields(9, 6, -3), "K.O.s - 3 or more, Deaths - 6 or more, Score - losing by 3 or more")
end)

suite("Real players in a match")
test("the average weighs each count by how long it lasted", function()
	local level = TelemetryRules.newLevel(1, 100)
	near(TelemetryRules.averageLevel(level, 100), 1)
	TelemetryRules.setLevel(level, 3, 150)
	near(TelemetryRules.averageLevel(level, 200), 2)
	TelemetryRules.setLevel(level, 0, 200) -- the last one left as the match closed
	near(TelemetryRules.averageLevel(level, 200), 2)
end)

test("counts set before any time passes don't weigh in", function()
	local level = TelemetryRules.newLevel(0, 10)
	TelemetryRules.setLevel(level, 5, 10)
	near(TelemetryRules.averageLevel(level, 20), 5)
end)

suite("Manual AFK")
test("manual AFK overrides both movement and the idle vote-back route", function()
	for _, idle in { false, true } do
		local audience, plays = VoteRules.participation(false, true, idle)
		eq(audience, false)
		eq(plays, false)
	end
end)

test("idle returnees can still vote and active contestants stay out of the ballot", function()
	local audience, plays = VoteRules.participation(false, false, true)
	eq(audience, true)
	eq(plays, false)
	audience, plays = VoteRules.participation(true, false, false)
	eq(audience or plays, false)
	audience, plays = VoteRules.participation(false, false, false)
	eq(audience and plays, true)
end)

suite("GiftRules")
local Gifts = require("../src/shared/Rules/GiftRules")
test("loaded and rollover snapshots set silent baselines", function()
	local box = Gifts.new()
	local quests = { { label = "Goal", done = true, coins = 90 } }
	Gifts.update(box, 1, quests, { 300 })
	eq(box.ready, 1)
	eq(box.unread, 0)
	eq(#box.queue, 0)
	Gifts.update(box, 1, quests, { 300, 900 })
	eq(#box.queue, 1)
	Gifts.update(box, 2, quests, {})
	eq(box.ready + box.unread + #box.queue, 0)
end)

test("simultaneous completions queue once and opening quests only clears those", function()
	local box = Gifts.new()
	Gifts.update(box, 1, {}, {})
	local quests = { { label = "Goal", done = true, coins = 90 }, { label = "Play", done = true, coins = 60 } }
	for _ = 1, 2 do
		Gifts.update(box, 1, quests, { 300, 900 })
	end
	eq(box.unread, 2)
	eq(box.ready, 2)
	eq(#box.queue, 4)
	Gifts.read(box)
	eq(#box.queue, 2)
	eq(box.queue[1].key, "playtime")
	Gifts.update(box, 1, quests, { 900 })
	eq(box.ready, 1)
	eq(box.unread, 0)
end)

suite("Gift counts")
test("daily appears in two places and counts once in the total", function()
	local box = Gifts.new()
	eq(Gifts.counts(box, false).gift, 0)
	Gifts.update(box, 3, {}, {})
	Gifts.update(box, 3, { { done = true, label = "Goal", coins = 5 } }, { 300, 900 })
	local badges = Gifts.counts(box, true)
	eq(badges.calendar, 1)
	eq(badges.quests, 1)
	eq(badges.playtime, 2)
	eq(badges.gift, 4)
	Gifts.read(box)
	eq(Gifts.counts(box, true).gift, 3)
	eq(Gifts.counts(box, false).gift, 2)
	Gifts.update(box, 4, {}, {})
	eq(Gifts.counts(box, true).gift, 1)
end)

test("finished quests stay badged until claimed, even after a rejoin", function()
	local box = Gifts.new()
	local quests = { { done = true, claimed = false, label = "Goal", coins = 5 }, { done = false, claimed = false, label = "Play", coins = 5 } }
	Gifts.update(box, 3, quests, {}) -- the first snapshot after joining
	eq(box.unread, 0)
	eq(Gifts.counts(box, false).quests, 1)
	Gifts.read(box)
	eq(Gifts.counts(box, false).quests, 1)
	quests[1].claimed = true
	Gifts.update(box, 3, quests, {})
	eq(Gifts.counts(box, false).quests, 0)
	Gifts.update(box, 4, { { done = true, claimed = false, label = "Win", coins = 5 } }, {})
	eq(Gifts.counts(box, false).gift, 1)
end)

suite("SettingsRules")
local Settings = require("../src/shared/Rules/SettingsRules")
local prefs = {
	Defaults = { music = 1, volume = 1, firstPerson = true, shake = true, hints = true },
	Binds = { Swing = "MouseButton1", Parry = "F", ParryAlt = "MouseButton2", Skid = "LeftControl",
		SkidAlt = "C", Dash = "Q", Menu = "M", Prompt = "E", VoteCursor = "LeftAlt" },
	Keys = { "B", "C", "E", "F", "M", "Q", "LeftControl", "LeftAlt", "MouseButton1", "MouseButton2", "MouseButton3" },
	KeyboardOnly = { Prompt = true, VoteCursor = true },
	KeyLength = 12,
}
test("swap, secondary inputs and per-row undo", function()
	local v = Settings.defaults(prefs)
	local b = v.binds
	eq(Settings.bind(prefs, b, "Menu", "Q"), true)
	eq(b.Dash, "M")
	eq(Settings.bind(prefs, b, "Dash", prefs.Binds.Dash), true)
	eq(b.Menu, "M")
	eq(Settings.bind(prefs, b, "SkidAlt", "MouseButton2"), true)
	eq(b.ParryAlt, "C")
	eq(b.Parry, "F")
	eq(b.Skid, "LeftControl")
	eq(Settings.bind(prefs, b, "Swing", "MouseButton3"), true)
	eq(Settings.validate(prefs, v).binds.Swing, "MouseButton3")
	eq(Settings.defaults(prefs).binds.Swing, "MouseButton1")
end)
test("native keyboard prompts always keep usable keys", function()
	local v = Settings.defaults(prefs)
	eq(Settings.bind(prefs, v.binds, "Prompt", "MouseButton2"), false)
	eq(Settings.bind(prefs, v.binds, "Swing", "E"), true)
	eq(v.binds.Prompt, "B")
	eq(Settings.bind(prefs, v.binds, "Prompt", "E"), true)
	eq(v.binds.Swing, "B")
	eq(Settings.validate(prefs, v).binds.Prompt, "E")
end)
test("reserved inputs rejected without changing the original", function()
	local v = Settings.defaults(prefs)
	for _, key in { "W", "A", "S", "D", "Space", "One", "Escape", "Slash", "Tab", "ButtonB", "Unknown", "F9" } do
		eq(Settings.bind(prefs, v.binds, "Swing", key), false)
		eq(v.binds.Swing, "MouseButton1")
	end
	eq(Settings.bind(prefs, v.binds, "Vote", "Q"), false)
end)
test("old or invalid data cannot overwrite valid settings", function()
	eq(Settings.validate(prefs, nil), nil)
	eq(Settings.validate(prefs, {}), nil)
	local v = Settings.defaults(prefs)
	for _, value in { false, -0.01, 1.01, 0/0, math.huge, "1", {} } do
		v.music = value
		eq(Settings.validate(prefs, v), nil)
	end
	v.music = 0
	v.shake = 1
	eq(Settings.validate(prefs, v), nil)
	v.shake = false
	v.coins = 999
	v.binds.cheat = "B"
	local clean = Settings.validate(prefs, v)
	eq(clean.coins, nil)
	eq(clean.binds.cheat, nil)
	eq(clean.shake, false)
	eq(clean.music, 0)
	for _, key in { "ButtonX", "W", "Q", 1, {}, "MouseButton22" } do
		v.binds.Menu = key
		eq(Settings.validate(prefs, v), nil)
	end
	v.binds.Menu = nil
	eq(Settings.validate(prefs, v), nil)
	eq(clean.binds.Menu, "M")
end)

local function recovered(config, stored)
	local result = Settings.load(config, stored)
	assert(Settings.validate(config, result), "recovered settings must be complete and unique")
	return result
end

test("load distinguishes absent settings and missing actions", function()
	eq(Settings.load(prefs, nil), nil)
	eq(recovered(prefs, {}).music, 1)
	local stored = Settings.defaults(prefs)
	stored.binds.Menu = nil
	stored.binds.Dash = "B"
	local b = recovered(prefs, stored).binds
	eq(b.Menu, "M")
	eq(b.Dash, "B")
end)
test("load adds missing settings and drops unknown fields", function()
	local v = recovered(prefs, { volume = 0.3, shake = false, old = true, binds = { old = "B", Menu = "B" } })
	eq(v.music, 1)
	eq(v.volume, 0.3)
	eq(v.shake, false)
	eq(v.old, nil)
	eq(v.binds.old, nil)
	eq(v.binds.Menu, "B")
end)
test("load repairs only the invalid value", function()
	local stored = Settings.defaults(prefs)
	stored.music, stored.volume, stored.binds.Menu = 0/0, 0, "B"
	eq(Settings.validate(prefs, stored), nil)
	local v = recovered(prefs, stored)
	eq(v.music, 1)
	eq(v.volume, 0)
	eq(v.binds.Menu, "B")
end)
test("load replaces a removed key without resetting other binds", function()
	local config = table.clone(prefs)
	config.Keys = table.clone(prefs.Keys)
	table.remove(config.Keys, 1) -- B retired
	local b = recovered(config, { binds = { Dash = "B", Swing = "MouseButton3" } }).binds
	eq(b.Dash, "Q")
	eq(b.Swing, "MouseButton3")
end)
test("saved bind outranks a new action's default", function()
	local config = table.clone(prefs)
	config.Binds = table.clone(prefs.Binds)
	config.Binds.Ability = "B"
	local stored = Settings.defaults(prefs)
	stored.binds.Menu = "B"
	local b = recovered(config, stored).binds
	eq(b.Menu, "B")
	eq(b.Ability, "M")
end)
test("duplicate saved keys break ties alphabetically regardless of insertion order", function()
	for _, saved in { { Menu = "B", Dash = "B" }, { Dash = "B", Menu = "B" } } do
		local b = recovered(prefs, { binds = saved }).binds
		eq(b.Dash, "B")
		eq(b.Menu, "M")
	end
end)

require("./hammer-skins")(suite, test, eq, near)
require("./shield")(suite, test, eq, near)
require("./exposed")(suite, test, eq, near)
require("./touch")(suite, test, eq, near)

suite("RewardCues")
do
	local Cues = require("../src/shared/Rules/RewardCues")
	local function snap(coins: number, bought: number, owned: any?): any
		return { loaded = true, coins = coins, bought = bought, owned = owned or { dash = true } }
	end
	test("the first load is silent", function()
		eq(Cues.next(nil, snap(5000, 1)), nil)
		eq(Cues.next({ loaded = false, coins = 0, bought = 0, owned = {} }, snap(5000, 1)), nil)
	end)
	test("only a confirmed purchase sounds, not a big payout", function()
		eq(Cues.next(snap(0, 0), snap(1100, 0)), nil)
		eq(Cues.next(snap(0, 0), snap(1000, 1)), "Purchase")
		eq(Cues.next(snap(1000, 1), snap(1000, 1)), nil)
		eq(Cues.next(snap(1000, 1), snap(2000, 2)), "Purchase")
	end)
	test("a new shop item sounds, spending without one does not", function()
		eq(Cues.next(snap(1500, 0), snap(0, 0, { dash = true, blink = true })), "CoinBuy")
		eq(Cues.next(snap(1500, 0), snap(0, 0)), nil)
	end)
	test("a daily reward's item leaves the sound to the claim", function()
		local old, new = snap(0, 0), snap(0, 0, { dash = true, blink = true })
		old.calendarDay, new.calendarDay = 4, 5
		eq(Cues.next(old, new), nil)
	end)
	test("big rewards are the marked calendar and playtime rows", function()
		local cfg = { Calendar = { { coins = 1 }, { coins = 2, big = true } }, Playtime = { { seconds = 300 }, { seconds = 1800, big = true } } }
		local function big(kind: string, key: string): boolean
			return ProgressRules.bigReward(cfg, { kind = kind, key = key, day = 0, coins = 1, xp = 1 })
		end
		eq(big("calendar", "1"), false)
		eq(big("calendar", "2"), true)
		eq(big("playtime", ProgressRules.milestoneKey(300)), false)
		eq(big("playtime", ProgressRules.milestoneKey(1800)), true)
		eq(big("code", "2"), false)
	end)
end

require("./locker")(suite, test, eq)
require("./respawn-dress")(suite, test, eq)
require("./cases")(suite, test, eq, near)
require("./case-server")(suite, test, eq)
require("./admin")(suite, test, eq)
do
	suite("AbilityRules")
	local A = require("../src/shared/Rules/AbilityRules")
	local function walk(seconds: number)
		local trail = {}
		for i = 0, seconds * 10 do
			A.record(trail, i / 10, v(i, 0, 0), 0.1 - 1e-9, 2)
		end
		return trail
	end
	test("rewind: back to where you were 2 s ago, trail stays short", function()
		local trail = walk(5)
		assert(#trail <= 22, #trail)
		near(A.rewindTo(trail, 5, 2, 0.5).X, 30)
	end)
	test("rewind: the oldest spot soon after a spawn, nothing right after it", function()
		near(A.rewindTo(walk(1), 1, 2, 0.5).X, 0)
		eq(A.rewindTo(walk(0.3), 0.3, 2, 0.5), nil)
		eq(A.rewindTo({}, 5, 2, 0.5), nil)
	end)
	test("rewind: skips spots something now stands on, never to the last moment", function()
		near(A.rewindTo(walk(5), 5, 2, 0.5, function(p) return p.X < 35 end).X, 35)
		eq(A.rewindTo(walk(5), 5, 2, 0.5, function() return true end), nil)
	end)
	test("inWall: width across the facing, depth along it, and the side", function()
		local f = { X = 0, Z = 1 }
		local hit, side = A.inWall(v(4, 9, 1), v(0, 0, 0), f, 10, 1, 1)
		eq(hit, true); eq(side, 1)
		hit, side = A.inWall(v(4, 0, -1), v(0, 0, 0), f, 10, 1, 1)
		eq(hit, true); eq(side, -1)
		eq((A.inWall(v(7, 0, 0), v(0, 0, 0), f, 10, 1, 1)), false)
		eq((A.inWall(v(0, 0, 2), v(0, 0, 0), f, 10, 1, 1)), false)
	end)
	test("onDisc: only feet on it, not a jump over it", function()
		eq(A.onDisc(v(2, 3, 0), 0.2, v(0, 0, 0), 3, 1.5), true)
		eq(A.onDisc(v(2, 8, 0), 5, v(0, 0, 0), 3, 1.5), false)
		eq(A.onDisc(v(4, 3, 0), 0.2, v(0, 0, 0), 3, 1.5), false)
	end)
	test("sweep: hits between steps, not behind or beyond", function()
		near(A.sweep(v(0, 3, 0), v(10, 3, 0), v(5, 3, 1), 2, 2) :: number, 0.5)
		eq(A.sweep(v(0, 3, 0), v(10, 3, 0), v(13, 3, 0), 2, 2), nil)
		eq(A.sweep(v(0, 3, 0), v(10, 3, 0), v(-3, 3, 0), 2, 2), nil)
		assert(A.sweep(v(0, 6, 0), v(10, 6, 0), v(5, 3, 0), 2, 2), "the head")
		eq(A.sweep(v(0, 9, 0), v(10, 9, 0), v(5, 3, 0), 2, 2), nil)
		eq(A.sweep(v(0, 3, 0), v(0, 3, 0), v(0, 3, 1), 2, 2), 0, "standing still")
	end)
	test("angleTo", function()
		near(A.angleTo(v(1, 0, 0), v(0, 0, 5)), math.pi / 2)
		near(A.angleTo(v(2, 0, 0), v(9, 0, 0)), 0)
	end)
	test("glide: turns slowly, settles on the stick, respects the cap", function()
		local g = A.glide({ X = 18, Z = 0 }, { X = -18, Z = 0 }, 16, 40, 0.5)
		near(g.X, 10)
		near(A.glide({ X = 17, Z = 0 }, { X = 18, Z = 0 }, 16, 40, 1).X, 18)
		near(A.glide({ X = 60, Z = 0 }, { X = 60, Z = 0 }, 16, 29, 0.1).X, 29)
	end)
	test("a skid on oil turns by the grip and gains no speed", function()
		local ahead, side = { X = 0, Z = -1 }, { X = 1, Z = 0 }
		local speed, dir = MovementRules.skidStep(30, ahead, side, 0.1, false, SKID, false, 10)
		near(math.asin(dir.X), 10 / 30 * 0.1, 1e-6)
		assert(speed < 30, speed)
		local _, dry = MovementRules.skidStep(30, ahead, side, 0.1, false, SKID, false)
		assert(dry.X > dir.X * 4)
	end)
	test("leash: slack is free, then it eases to a stop; past it they are drawn in; keeps the way round and back", function()
		near((A.leash({ X = 8, Z = 0 }, { X = 18, Z = 0 }, 12, 6, 26) :: any).X, 18)
		near((A.leash({ X = 11, Z = 0 }, { X = 18, Z = 0 }, 12, 6, 26) :: any).X, 6, 1e-6)
		near((A.leash({ X = 12, Z = 0 }, { X = 18, Z = 0 }, 12, 6, 26) :: any).X, 0, 1e-6)
		local out = A.leash({ X = 13, Z = 0 }, { X = 18, Z = 5 }, 12, 6, 26) :: any
		near(out.X, -6); near(out.Z, 5)
		near((A.leash({ X = 13, Z = 0 }, { X = -18, Z = 0 }, 12, 6, 26) :: any).X, -18, 1e-6)
		near((A.leash({ X = 30, Z = 0 }, { X = 0, Z = 0 }, 12, 6, 26) :: any).X, -26)
	end)
	test("every dash-slot item is listed and tunable", function()
		local luau, fs = require("@lune/luau"), require("@lune/fs")
		local cfg = luau.load(fs.readFile("src/shared/Config.luau"), { environment = table.clone(require("@lune/roblox")) :: any })()
		local C = cfg.Progress
		for id, item in C.Items do
			if item.kind == "ability" then
				assert(table.find(C.AbilityOrder, id), id .. " not in the shop")
				if id ~= "dash" then
					assert(cfg.Abilities[id] and cfg.Abilities[id].Cooldown > 0, id .. " has no tunables")
				end
			end
		end
		eq(#C.AbilityOrder, 11)
		assert(cfg.Abilities.tether.PullMax < cfg.AntiCheat.CarrierMaxSpeed and cfg.Abilities.pad.Up < cfg.Presses.RiseSpeed, "a forced carrier trips the anti-cheat")
	end)
	test("every ability has a detail page", function()
		local luau, fs = require("@lune/luau"), require("@lune/fs")
		local cfg = luau.load(fs.readFile("src/shared/Config.luau"), { environment = table.clone(require("@lune/roblox")) :: any })()
		for _, id in cfg.Progress.AbilityOrder do
			local item = cfg.Progress.Items[id]
			assert(item.detail and item.detail ~= "" and item.role and item.role ~= "", id .. " has no copy")
			local facts = A.facts(cfg.Combat, cfg.Abilities, id)
			eq(#facts, 4)
			eq(facts[1].label, "COOLDOWN")
			eq(facts[4].label, "K.O. RESET")
			for _, f in facts do
				assert(f.label ~= "" and f.value ~= "", id .. " has an empty fact")
			end
		end
	end)
	test("facts read the tunables", function()
		local combat = { DashCooldown = 8.0, DashResetOnKO = true, DashInvulnerability = 0.12, DashDuration = 0.18 }
		local abilities = {
			blink = { Cooldown = 9, Distance = 19, Windup = 0 },
			shockwave = { Cooldown = 12, Radius = 22, Windup = 0.25, ResetOnKO = false },
			barricade = { Cooldown = 18, Duration = 12, Hits = 3, ResetOnKO = false },
		}
		local function line(id: string, c: any): string
			local out = {}
			for _, f in A.facts(c, abilities, id) do
				table.insert(out, f.label .. "=" .. f.value)
			end
			return table.concat(out, ", ")
		end
		eq(line("dash", combat), "COOLDOWN=8 s, DODGE=0.12 s, BURST=0.18 s, K.O. RESET=YES")
		eq(line("blink", combat), "COOLDOWN=9 s, RANGE=19 studs, WIND-UP=NONE, K.O. RESET=YES")
		eq(line("shockwave", combat), "COOLDOWN=12 s, RADIUS=22 studs, WIND-UP=0.25 s, K.O. RESET=NO")
		eq(line("barricade", combat), "COOLDOWN=18 s, LASTS=12 s, BREAKS IN=3 HITS, K.O. RESET=NO")
		local off = table.clone(combat)
		off.DashResetOnKO = false
		eq(line("blink", off), "COOLDOWN=9 s, RANGE=19 studs, WIND-UP=NONE, K.O. RESET=NO")
		eq(#A.facts(combat, abilities, "nope"), 0)
		eq(#A.facts(combat, abilities, "mine"), 0) -- known, but no tunables here
	end)
	test("charges: three uses in a row, then one back per cooldown", function()
		local cd = CombatRules.Cooldowns.new()
		local function left(now: number): (number, number)
			return CombatRules.chargesLeft(cd.readyAt.Dash or 0, now, 16, 3)
		end
		eq((left(1000)), 3)
		eq(select(2, left(1000)), 0)
		for i = 1, 3 do
			eq(cd:useCharge("Dash", 1000 + i, 16, 3), true)
			eq((left(1000 + i)), 3 - i)
		end
		eq(cd:useCharge("Dash", 1004, 16, 3), false)
		near(select(2, left(1004)), 13) -- the first one's, set at 1001
		eq((left(1016.9)), 0)
		eq((left(1017)), 1)
		eq((left(1033)), 2)
		eq((left(1049)), 3)
		eq(cd:useCharge("Dash", 1017, 16, 3), true)
		eq(cd:ready("Dash", 1032), false)
		eq(cd:ready("Dash", 1033), true)
		cd:reset("Dash") -- a goal
		eq((left(1018)), 3)
	end)
	test("a throw that hits halves its cooldown, unless it was refreshed meanwhile", function()
		local cd = CombatRules.Cooldowns.new()
		cd:use("Dash", 100, 12)
		cd:release("Dash", 112, 112 - 6)
		near(cd:remaining("Dash", 100.6), 5.4)
		cd:reset("Dash")
		cd:release("Dash", 112, 106)
		eq(cd:ready("Dash", 101), true)
	end)
	test("a throw that hits frees the swing early, but only its own hold", function()
		local cd = CombatRules.Cooldowns.new()
		cd:hold("Swing", 1.5)
		cd:release("Swing", 1.5, 0.75)
		near(cd:remaining("Swing", 0), 0.75)
		cd:hold("Swing", 2)
		cd:release("Swing", 1.5, 0.75)
		near(cd:remaining("Swing", 0), 2)
	end)
	test("ability tunables fit together", function()
		local luau, fs = require("@lune/luau"), require("@lune/fs")
		local cfg = luau.load(fs.readFile("src/shared/Config.luau"), { environment = table.clone(require("@lune/roblox")) :: any })()
		local AB = cfg.Abilities
		assert(AB.grapple.MaxTime >= AB.grapple.Range / AB.grapple.Speed, "a full-range hook drops you short")
		assert(AB.throw.HitReturn >= AB.throw.Range / AB.throw.Speed, "a hammer can hit after it is due back")
		assert(AB.throw.HitCooldown < AB.throw.Cooldown and AB.throw.HitCooldown > AB.throw.Windup + AB.throw.HitReturn, "a hit must pay, but not a second throw at once")
		assert(AB.tether.Snap > AB.tether.Range, "a full-range chain snaps at once")
		assert(AB.pad.Forward <= cfg.AntiCheat.CarrierMaxSpeed, "a launched carrier drops the bomb")
	end)
	test("a held cooldown never shortens", function()
		local cd = CombatRules.Cooldowns.new()
		cd:use("Swing", 0, 2)
		cd:hold("Swing", 1.5)
		near(cd:remaining("Swing", 0), 2)
		cd:hold("Swing", 3)
		near(cd:remaining("Swing", 0), 3)
	end)
end

test("skin effects and tile finishes point at real skins and rarities", function()
	local live = require("@lune/luau").load(require("@lune/fs").readFile("src/shared/Config.luau"), { environment = table.clone(require("@lune/roblox")) })()
	local skins = live.HammerSkins
	for _, id in { "kiln", "victorylap", "binary", "prism", "tempest", "skipper" } do
		eq(skins.Fx[id] ~= nil and skins.Styles[id] ~= nil, true)
	end
	eq(skins.Catalogue.kiln.item.rarity, "Legendary")
	eq(skins.Catalogue.victorylap.item.rarity, "Exclusive")
	local titles = {}
	for _, tier in skins.Rarities do
		titles[tier.title] = true
	end
	for rarity, spec in skins.TileFx do
		eq(titles[rarity], true)
		eq(#spec.Colors >= 2 and spec.Sweep < spec.Period, true)
	end
	eq(skins.TileFx.Common == nil and skins.TileFx.Rare == nil and skins.TileFx.Epic == nil, true) -- low tiers stay static
end)

suite("TutorialRules")
do
	local cfg = require("@lune/luau").load(require("@lune/fs").readFile("src/shared/Config.luau"), { environment = table.clone(require("@lune/roblox")) })()
	local T = cfg.Tutorial
	test("the steps run in order, then it is done", function()
		local p = TutorialRules.new(10)
		eq(TutorialRules.step(p), "walk")
		for i = 2, #TutorialRules.STEPS do
			eq(TutorialRules.advance(p, 10 + i), true)
			eq(TutorialRules.step(p), TutorialRules.STEPS[i])
			eq(p.stepAt, 10 + i)
		end
		eq(TutorialRules.advance(p, 30), true)
		eq(TutorialRules.step(p), TutorialRules.DONE)
		eq(TutorialRules.advance(p, 31), false)
		eq(TutorialRules.step(p), TutorialRules.DONE)
	end)
	test("it covers what a new player has to learn", function()
		for _, step in { "swing", "parry", "dash", "grab", "bash", "score" } do
			assert(table.find(TutorialRules.STEPS, step), step)
		end
	end)
	test("a new body starts at the step it was lost at, and fetches the bomb again", function()
		eq(TutorialRules.step(TutorialRules.new(0, "parry")), "parry")
		eq(TutorialRules.step(TutorialRules.new(0, "nonsense")), "walk")
		eq(TutorialRules.resume("dash"), "dash")
		eq(TutorialRules.resume("bash"), "grab")
		eq(TutorialRules.resume("score"), "grab")
		for _, step in TutorialRules.STEPS do
			assert(T.Starts[TutorialRules.resume(step)], step .. " has nowhere to start again")
		end
	end)
	test("only the step's own button works, and a parry, dash or bash only when it can't miss", function()
		eq(TutorialRules.allows("swing", "Swing", false), true)
		eq(TutorialRules.allows("slide", "Skid", false), true)
		eq(TutorialRules.allows("parry", "Parry", false), false)
		eq(TutorialRules.allows("parry", "Parry", true), true)
		eq(TutorialRules.allows("parry", "Swing", true), false)
		eq(TutorialRules.allows("dash", "Dash", true), true)
		eq(TutorialRules.allows("bash", "Swing", false), false)
		eq(TutorialRules.allows("bash", "Swing", true), true)
		for _, action in { "Swing", "Parry", "Dash", "Skid", "WallKick" } do
			for _, step in { "walk", "jump", "grab", "score", TutorialRules.DONE } do
				eq(TutorialRules.allows(step, action, true), false)
			end
		end
	end)
	test("time runs out only for someone who has stopped getting on", function()
		local p = TutorialRules.new(0)
		eq(TutorialRules.expired(p, 169, 170, 20), false)
		eq(TutorialRules.expired(p, 170, 170, 20), true)
		TutorialRules.advance(p, 165)
		eq(TutorialRules.expired(p, 170, 170, 20), false)
		eq(TutorialRules.expired(p, 185, 170, 20), true)
		assert(T.MaxTime < 180, "it is meant to take under three minutes")
	end)
	test("onboarding runs from joining to a second match, the tutorial has its own funnel, and no step can be skipped", function()
		local F, L = TutorialRules.FUNNEL, TutorialRules.LESSON_FUNNEL
		eq(table.concat(F, ", "), "Joined, First match started, First match finished, Second match started")
		eq(#L, #TutorialRules.STEPS + 2)
		eq(table.concat(L, ", ", 1, 3), "Popup shown, Said yes, walk")
		eq(L[#L], "score")
		for _, funnel in { F, L } do
			for i, name in funnel do
				eq(TutorialRules.funnelStep(funnel, i - 1, name), i)
				eq(TutorialRules.funnelStep(funnel, i, name), nil, "again")
				if i > 1 then
					eq(TutorialRules.funnelStep(funnel, i - 2, name), nil, "too soon")
				end
			end
			eq(TutorialRules.funnelStep(funnel, #funnel, funnel[1]), nil)
		end
	end)
	test("a new player's matches count in the onboarding funnel, tutorial or not, but only if they stay to the end", function()
		local function noop() end
		local logged: { [any]: { string } } = {}
		local lessons: { [any]: number } = {}
		local quit: { [any]: { string } } = {}
		local clock = 0
		local services = {
			AnalyticsService = {
				LogOnboardingFunnelStepEvent = function(_, player, number, name)
					eq(TutorialRules.FUNNEL[number], name)
					logged[player] = logged[player] or {}
					table.insert(logged[player], name)
				end,
				LogFunnelStepEvent = function(_, player, funnel, session, number, name, fields)
					eq(session, tostring(player.UserId))
					if funnel == TelemetryRules.QUIT_FUNNEL then
						eq(TelemetryRules.QUIT_STEPS[number].name, name)
						quit[player] = quit[player] or {}
						table.insert(quit[player], ("%d %s, %s, %s"):format(number, fields.CustomField01, fields.CustomField02, fields.CustomField03))
						return
					end
					eq(funnel, "Tutorial")
					eq(TutorialRules.LESSON_FUNNEL[number], name)
					lessons[player] = number
				end,
				LogCustomEvent = noop,
			},
			HttpService = { JSONEncode = function() return "" end, JSONDecode = noop },
			ReplicatedStorage = { WaitForChild = function()
				return { Config = cfg, Rules = { TelemetryRules = TelemetryRules, TutorialRules = TutorialRules } }
			end },
		}
		local function field(n: number)
			return { Name = "CustomField0" .. n }
		end
		local env = {
			game = { GetService = function(_, name) return services[name] end },
			workspace = { SetAttribute = noop, GetAttribute = noop },
			script = { Parent = {} },
			require = function(module) return module end,
			Enum = { AnalyticsCustomFieldKeys = { CustomField01 = field(1), CustomField02 = field(2), CustomField03 = field(3) } },
			os = { clock = function() return clock end },
			print = noop,
		}
		local Telemetry = require("@lune/luau").load(require("@lune/fs").readFile("src/server/Telemetry.luau"), { environment = env })()
		local function arrive(player, steps: number) -- steps: how far down the tutorial's funnel
			Telemetry.onboarding(player, TutorialRules.JOINED)
			for i = 1, steps do
				Telemetry.tutorial(player, TutorialRules.LESSON_FUNNEL[i])
			end
		end
		local function play(players, completed: boolean, leaver: any?)
			local roster = { { id = "bot" } :: any }
			for _, player in players do
				table.insert(roster, { id = player.name, player = player, side = "Orange" })
			end
			Telemetry.begin("Team2", "Rect", 0, roster)
			if leaver then
				for i, c in roster do
					if c.player == leaver then
						table.remove(roster, i)
						break
					end
				end
				Telemetry.roster(roster, 5)
			end
			Telemetry.finish(10, completed, nil)
		end
		local function last(player): string?
			local names = logged[player]
			return names and names[#names]
		end
		local function person(name: string, id: number): any
			return { name = name, Parent = 1, UserId = id }
		end
		local new, old, skips, quits = person("new", 1), person("old", 2), person("skips", 3), person("quits", 4)
		local taught = #TutorialRules.LESSON_FUNNEL
		arrive(new, taught)
		arrive(skips, 1) -- saw the popup and skipped it
		arrive(quits, taught)
		eq(lessons[new], taught)
		eq(lessons[skips], 1)

		play({ new, old, skips, quits }, false) -- cut short: started, not finished
		eq(last(new), TutorialRules.FIRST_MATCH)
		eq(last(skips), TutorialRules.FIRST_MATCH)
		play({ new, old, skips, quits }, true, quits) -- still their first to be finished
		eq(last(new), TutorialRules.MATCH_DONE)
		eq(last(quits), TutorialRules.FIRST_MATCH)
		play({ new, old, skips }, true)
		eq(last(new), TutorialRules.SECOND_MATCH)
		play({ new, old, skips }, true)
		eq(#logged[new], #TutorialRules.FUNNEL)
		eq(#logged[skips], #TutorialRules.FUNNEL)
		eq(logged[old], nil)
		eq(lessons[old], nil)

		local late = person("late", 5)
		Telemetry.begin("Team2", "Rect", 0, { { id = "late", player = late, side = "Orange" } })
		Telemetry.onboarding(late, TutorialRules.JOINED) -- their profile loaded with the match already on
		eq(last(late), TutorialRules.FIRST_MATCH)
		Telemetry.finish(10, true, nil)
		eq(last(late), TutorialRules.MATCH_DONE)

		-- Leaving: only someone whose first match isn't over is a quit, and once.
		clock = 30
		for _, player in { new, old, skips, late } do
			Telemetry.left(player)
			eq(quit[player], nil)
		end
		Telemetry.left(quits) -- was taken out of the match earlier, and leaves from the lobby
		eq(table.concat(quit[quits], "; "), "1 K.O.s - 0, Deaths - 0, Score - not in the match; 2 K.O.s - 0, Deaths - 0, Score - not in the match")
		play({ quits }, true) -- back in this server, nothing new to learn
		eq(last(quits), TutorialRules.FIRST_MATCH)
		Telemetry.left(quits)
		eq(#quit[quits], 2)

		-- Mid-match: what happened to them, not to anyone else, and the score from their side.
		local function fighter(id: string, side: string, player: any?): any
			local c: any = { id = id, side = side, player = player, recoveryUntil = 0, stunnedUntil = 0, parryLockUntil = 0,
				parrySlowUntil = 0, spawnProtectUntil = 0, cooldowns = { ready = function() return true end } }
			function c.isWindingUp()
				return false
			end
			return c
		end
		local rage = person("rage", 6)
		arrive(rage, 1)
		clock = 100
		local me, mate, foe = fighter("P6", "Orange", rage), fighter("B1", "Orange"), fighter("B2", "Blue")
		Telemetry.begin("Team2", "Rect", 0, { me, mate, foe })
		Telemetry.eliminate(foe, me, "hammer", 1)
		Telemetry.eliminate(foe, mate, "hammer", 2)
		for t = 3, 5 do
			Telemetry.eliminate(me, foe, "hammer", t)
		end
		Telemetry.eliminate(me, nil, "explosion", 6)
		Telemetry.goal(mate, 7)
		Telemetry.goal(foe, 8)
		Telemetry.goal(foe, 9)
		clock = 119.9
		Telemetry.left(rage)
		eq(table.concat(quit[rage], "; "), "1 K.O.s - 1 or 2, Deaths - 3 to 5, Score - losing by 1 or 2")
		Telemetry.roster({ mate, foe }, 10)
		Telemetry.finish(10, false, nil)

		-- A first match that was cut short counts on into the next one, but its score doesn't.
		local stays = person("stays", 7)
		arrive(stays, 1)
		me = fighter("P7", "Blue", stays)
		Telemetry.begin("Team2", "Rect", 0, { me, mate })
		Telemetry.eliminate(me, mate, "hammer", 1)
		Telemetry.goal(mate, 2)
		Telemetry.finish(3, false, nil)
		clock += 200
		Telemetry.begin("Team2", "Rect", 0, { me, mate })
		Telemetry.left(stays)
		eq(#quit[stays], #TelemetryRules.QUIT_STEPS)
		eq(quit[stays][5], "5 K.O.s - 0, Deaths - 1 or 2, Score - level")
		Telemetry.roster({ mate }, 4)
		Telemetry.finish(4, false, nil)

		-- A profile that loads mid-match: the time and the K.O.s before it count.
		local slow = person("slow", 8)
		me = fighter("P8", "Orange", slow)
		Telemetry.begin("Team2", "Rect", 0, { me, foe })
		Telemetry.eliminate(foe, me, "hammer", 1)
		Telemetry.eliminate(me, foe, "hammer", 2)
		clock += 10
		arrive(slow, 0)
		eq(last(slow), TutorialRules.FIRST_MATCH)
		clock += 15
		Telemetry.left(slow)
		eq(quit[slow][2], "2 K.O.s - 1 or 2, Deaths - 1 or 2, Score - level")
		Telemetry.finish(30, false, nil)

		-- Free-for-all: a scorer who left is out of the standings.
		local solo = person("solo", 9)
		arrive(solo, 0)
		me = fighter("P9", "P9", solo)
		local rival = fighter("B3", "B3")
		Telemetry.begin("FFA", "Rect", 0, { me, rival, mate })
		Telemetry.goal(rival, 1)
		Telemetry.roster({ me, mate }, 2)
		Telemetry.left(solo)
		eq(quit[solo][1], "1 K.O.s - 0, Deaths - 0, Score - level")
	end)
	test("the lane is laid out in order, and every button lights up only in real reach", function()
		local E, D = T.Enemies, T.Doors
		local order = { T.From, T.Starts.walk, T.Walk, D.walk, T.Starts.jump, T.Hurdle, T.Starts.slide, T.SlideFrom, T.SlideTo, D.slide,
			T.Starts.swing, E.swing, D.swing, T.Starts.parry, E.parry, D.parry, T.Starts.dash, E.dash, T.DashTo, T.Starts.grab,
			T.Bomb, D.grab, E.bash, D.bash, T.Goal, T.To }
		for i = 2, #order do
			assert(order[i] > order[i - 1], ("place %d (%s) comes before the one ahead of it"):format(i, tostring(order[i])))
		end
		assert(T.SwingReach < cfg.Combat.SwingRange)
		assert(T.AttackAt < cfg.Combat.SwingRange and T.DashAt < cfg.Combat.SwingRange)
		assert(T.BashReach < cfg.Bash.Range + cfg.Bash.LungeSpeed * cfg.Bash.LungeDuration)
		assert((T.DashTo - E.dash + T.DashAt) / cfg.Combat.DashSpeed < 1, "a push lasts a second at most (KnockbackClient)")
		assert(T.ParryMargin > 0 and T.To - T.Goal >= cfg.Goal.Radius)
		assert(T.Origin.Z - 9 > cfg.Halls.Lobby.origin.Z + cfg.Halls.Lobby.halfZ + 200, "goal horns carry 200 studs")
		assert(T.Spacing > 2 * T.HalfWidth + 4)
	end)
	test("only a profile that has never been saved is a new player", function()
		local C = cfg.Progress
		eq(ProgressRules.new(C).tutorial, false)
		eq(ProgressRules.normalize(C, nil).tutorial, false)
		eq(ProgressRules.normalize(C, { xp = 5 }).tutorial, true) -- saved before the tutorial
		eq(ProgressRules.normalize(C, ProgressRules.new(C)).tutorial, false) -- left half way through it
		eq(ProgressRules.normalize(C, { tutorial = true }).tutorial, true)
	end)
	test("the popup is for new players and comes once, whatever they answer", function()
		local C = cfg.Progress
		local p = ProgressRules.new(C)
		eq(ProgressRules.offerTutorial(p), true)
		eq(ProgressRules.offerTutorial(ProgressRules.normalize(C, p)), true) -- left before it came up
		p.tutorialOffered = true
		eq(ProgressRules.offerTutorial(ProgressRules.normalize(C, p)), false)
		eq(ProgressRules.offerTutorial(ProgressRules.normalize(C, { xp = 5 })), false) -- played before there was a tutorial
		eq(ProgressRules.offerTutorial(ProgressRules.normalize(C, { tutorial = true })), false)
	end)
	test("finishing the tutorial pays its coins once", function()
		local C = cfg.Progress
		eq(C.TutorialCoins, 250)
		local p = ProgressRules.new(C)
		p.coins = 40
		eq(ProgressRules.finishTutorial(C, p), 250)
		eq(p.coins, 290)
		p = ProgressRules.normalize(C, p) -- saved and loaded again
		eq(ProgressRules.finishTutorial(C, p), 0)
		eq(p.coins, 290)
	end)
end

-----
print(("\n%d passed, %d failed"):format(passed, failed))
-- Exit now: the suites that boot the real server/Progress leave its autosave loop (`while true`)
-- running, which would keep Lune alive after the last test.
require("@lune/process").exit(if failed > 0 then 1 else 0)
