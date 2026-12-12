-- Bot-only combat playtest logger. Run through the Studio MCP's execute_luau (Client) while a
-- playtest is running. It votes for each mode in PLAN, plays N whole matches, and keeps the local
-- player hopping in a corner (so the AFK kick doesn't end the match) and out of the stats.
-- Results: Players.LocalPlayer attributes "PT" (JSON) and "PTDone" (true when finished).
-- Edit PLAN before sending. Pair with tools/playtest/bot_profile.server.luau (Server) to set the
-- bots' behaviour and with victim_state.server.luau to classify why each hit landed.

local PLAN = { "Team2" }

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local net = RS:WaitForChild("Net")
local me = Players.LocalPlayer
local now = function()
	return workspace:GetServerTimeNow()
end

local s = {
	matches = {}, liveSeconds = 0,
	swings = 0, hits = 0, multiHits = 0, whiffs = 0, goals = 0, explosions = 0,
	parryPresses = 0, parries = 0, parryMisses = 0,
	counterKills = 0, -- a parried attacker eliminated by a hammer while still punishable
	missPunished = 0, -- a parrier eliminated by a hammer within 2 s of a missed parry
	hitDist = { near = 0, mid = 0, far = 0 },
}
local parried = {} -- attacker model -> { t, stun }
local missed = {} -- parrier model -> t
local started, done, sawCountdown = 0, 0, false
local matchRunning = false -- any match in progress, even one that began before this logger
local lastHit = 0
local conns = {}

local function mine(m)
	return m ~= nil and m == me.Character
end

local function onFx(kind, _, x)
	if started == 0 or typeof(x) ~= "table" and kind ~= "goal" and kind ~= "explode" then
		return
	end
	local t = now()
	if kind == "swing" and not mine(x.model) then
		s.swings += 1
	elseif kind == "whiff" and not mine(x.model) then
		s.whiffs += 1
	elseif kind == "parryStart" and not mine(x.model) then
		s.parryPresses += 1
	elseif kind == "parry" and not mine(x.parrier) then
		s.parries += 1
		if x.attacker then
			parried[x.attacker] = { t = t, stun = x.stun or 0 }
		end
	elseif kind == "parryMiss" and not mine(x.model) then
		s.parryMisses += 1
		missed[x.model] = t
	elseif kind == "eliminate" and not mine(x.model) then
		if x.cause == "hammer" then
			s.hits += 1
			if t - lastHit < 0.05 then
				s.multiHits += 1
			end
			lastHit = t
			local d = x.distance
			if d then
				local key = if d < 3 then "near" elseif d < 5 then "mid" else "far"
				s.hitDist[key] += 1
			end
			local p = parried[x.model]
			if p and t - p.t <= p.stun + 0.6 then
				s.counterKills += 1
			end
			local m = missed[x.model]
			if m and t - m <= 2 then
				s.missPunished += 1
			end
		else
			s.explosions += 1
		end
		parried[x.model] = nil
		missed[x.model] = nil
	elseif kind == "goal" then
		s.goals += 1
	end
end
-- Gameplay cues (swing, parry, eliminate...) come over reliable Fx_Cue, cosmetic ones over Fx_Play.
table.insert(conns, net.Fx_Play.OnClientEvent:Connect(onFx))
table.insert(conns, net.Fx_Cue.OnClientEvent:Connect(onFx))
-- Vote whenever a vote is open and ours isn't counted yet (a vote sent before it opens is dropped).
table.insert(conns, net.Vote_State.OnClientEvent:Connect(function(v)
	local want = PLAN[done + 1]
	if v.active and not v.locked and want and (v.votes or {})[tostring(me.UserId)] ~= want then
		net.Lobby_Vote:FireServer(want)
	end
end))
table.insert(conns, net.Match_State.OnClientEvent:Connect(function(m)
	matchRunning = m.state ~= "Idle" and m.state ~= "Results"
	if m.state == "Countdown" then
		sawCountdown = true
	end
	if m.state == "Live" and started == 0 and sawCountdown then
		started = now()
	end
	if m.state == "Results" and started > 0 then
		local live = now() - started
		s.liveSeconds += live
		local scores = {}
		for _, e in m.scores do
			table.insert(scores, e.label .. "=" .. e.score)
		end
		table.insert(s.matches, { mode = m.mode, live = math.floor(live), scores = table.concat(scores, ",") })
		done += 1
		sawCountdown, started = false, 0
		me:SetAttribute("PT", HttpService:JSONEncode(s))
	end
end))
net.Lobby_Vote:FireServer(PLAN[1]) -- in case a vote is already open
task.spawn(function()
	local t0, k = os.clock(), 0
	while os.clock() - t0 < 1500 and done < #PLAN do
		local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
		if root and matchRunning then -- keep moving so the AFK kick never ends a match
			k += 1
			root.CFrame = CFrame.new(Vector3.new(-30, 3, -36) + Vector3.new((k % 2) * 3, 0, 0))
		end
		me:SetAttribute("PT", HttpService:JSONEncode(s))
		task.wait(0.5)
	end
	me:SetAttribute("PTDone", true)
	for _, c in conns do
		c:Disconnect()
	end
end)
me:SetAttribute("PTDone", false)
me:SetAttribute("PT", "{}")
return "combat logger started for " .. #PLAN .. " match(es)"
