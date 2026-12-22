-- Client performance profile: script time per frame by function, frame times and draw calls. Run it through
-- the Studio MCP's execute_luau (Client) while a playtest is running; the report comes back as text.
-- MODE "match": waits for a live match (up to 2 minutes) and keeps the player hopping so the AFK kick stays away.
-- MODE "lobby": switches AFK on so no match starts, then measures the lobby.
-- MODE "here": measures wherever the player is now.
-- ScriptProfilerService adds up every run since the playtest started, so the script takes a reading before and
-- after and reports the difference. A desktop is roughly 4 to 8 times faster than a budget phone: aim for a
-- script total under 2.5 ms per frame here.

local MODE = "match"
local SECONDS = 15
local ROWS = 30

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local HttpService = game:GetService("HttpService")
local Profiler = game:GetService("ScriptProfilerService")

local me = Players.LocalPlayer
local net = game:GetService("ReplicatedStorage"):WaitForChild("Net")
local out = {}
local function say(...)
	table.insert(out, string.format(...))
end

-- Milliseconds by "function @source:line" (each function once per call stack) and by event category.
local function reading()
	local json
	local conn = Profiler.OnNewData:Connect(function(_, data)
		json = data
	end)
	Profiler:ClientRequestData(me)
	local deadline = os.clock() + 5
	while not json and os.clock() < deadline do
		task.wait()
	end
	conn:Disconnect()
	local data = HttpService:JSONDecode(json)
	local functions, nodes = data.Functions, data.Nodes
	local by, categories, total = {}, {}, 0
	local function name(id)
		local f = functions[id]
		return (f.Name or "anon") .. " @" .. (f.Source or "?"):gsub("^.*PlayerScripts%.", "") .. ":" .. (f.Line or 0)
	end
	local function walk(id, fid, seen)
		local node = nodes[id]
		local key = fid and name(fid)
		local first = key ~= nil and not seen[key]
		if first then
			seen[key] = true
			by[key] = (by[key] or 0) + node.TotalDuration / 1000
		end
		for i, child in node.NodeIds or {} do
			walk(child, node.FunctionIds[i], seen)
		end
		if first then
			seen[key] = nil
		end
	end
	for _, c in data.Categories do
		local ms = nodes[c.NodeId].TotalDuration / 1000
		total += ms
		categories[c.Name] = ms
		walk(c.NodeId, nil, {})
	end
	return by, categories, total
end

local match
local conn = net.Match_State.OnClientEvent:Connect(function(s)
	match = s
end)
if MODE == "match" then
	if me:GetAttribute("BR_Afk") then
		net.Lobby_Afk:FireServer(false)
	end
	local t0 = os.clock()
	while os.clock() - t0 < 120 and not (match and match.state == "Live" and me.Character) do
		task.wait(0.2)
	end
	if not (match and match.state == "Live") then
		conn:Disconnect()
		return "no live match within 2 minutes"
	end
	task.wait(1)
elseif MODE == "lobby" then
	if not me:GetAttribute("BR_Afk") then
		net.Lobby_Afk:FireServer(true)
	end
	task.wait(8)
end

Profiler:ClientStart(me, 5000) -- the first reading needs a session to exist
task.wait(0.1)
Profiler:ClientStop(me)
local by0, cat0, total0 = reading()

local frames, scene, tris, ui, cpu = {}, {}, {}, {}, {}
Profiler:ClientStart(me, 5000)
local start = os.clock()
local last, hopAt, dir = start, 0, 1
while os.clock() - start < SECONDS do
	RunService.RenderStepped:Wait()
	local now = os.clock()
	table.insert(frames, (now - last) * 1000)
	last = now
	table.insert(scene, Stats.SceneDrawcallCount)
	table.insert(tris, Stats.SceneTriangleCount / 1000)
	table.insert(ui, Stats.UI2DDrawcallCount)
	table.insert(cpu, Stats.RenderCPUFrameTime * 1000)
	if MODE == "match" and now > hopAt then
		hopAt, dir = now + 1.5, -dir
		local humanoid = me.Character and me.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid:Move(Vector3.new(dir, 0, dir * 0.5))
			humanoid.Jump = true
		end
	end
end
Profiler:ClientStop(me)
local by1, cat1, total1 = reading()
conn:Disconnect()

local n = #frames
say("%s: %d frames, ended in match state %s", MODE, n, tostring(match and match.state))
for _, row in { { "frame ms", frames }, { "render CPU ms", cpu }, { "scene draw calls", scene }, { "scene k tris", tris }, { "UI draw calls", ui } } do
	local t = row[2]
	table.sort(t)
	say("%s: p50 %.1f  p95 %.1f  p99 %.1f  max %.1f", row[1], t[math.ceil(n * 0.5)], t[math.ceil(n * 0.95)], t[math.ceil(n * 0.99)], t[n])
end
say("SCRIPT TOTAL %.2f ms per frame", (total1 - total0) / n)
local function top(after, before, rows, least)
	local list = {}
	for key, ms in after do
		table.insert(list, { key, (ms - (before[key] or 0)) / n })
	end
	table.sort(list, function(a, b)
		return a[2] > b[2]
	end)
	for i = 1, math.min(rows, #list) do
		if list[i][2] >= least then
			say("  %.3f  %s", list[i][2], list[i][1])
		end
	end
end
top(cat1, cat0, 8, 0.02)
say("by function, children included")
top(by1, by0, ROWS, 0.03)
return table.concat(out, "\n")
