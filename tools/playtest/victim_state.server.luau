-- Classify every hammer elimination of a bot by what the victim was doing when it was hit.
-- Run through the Studio MCP's execute_luau (Server) during a playtest (once per playtest: it
-- wraps Match.eliminate in the live game through an inserted Script). Results accumulate in
-- workspace attribute "PT_Victims" (JSON); read it from any datamodel.
-- Categories, first match wins: winding (own wind-up), recovering (whiff), stunned (parried),
-- parryLocked (missed-parry lockout), parrySlowed (missed parry), parryCooldown, carrying, exposed (free to act).

local s = Instance.new("Script")
s.Name = "PT_VictimState"
s.Source = [[
local HttpService = game:GetService("HttpService")
local Match = require(game:GetService("ServerScriptService").Server.Match)
local counts = { total = 0, winding = 0, recovering = 0, stunned = 0, parryLocked = 0, parrySlowed = 0, parryCooldown = 0, carrying = 0, exposed = 0 }
local orig = Match.eliminate
Match.eliminate = function(self, c, t, cause, distance)
	if cause == "hammer" and not c.player and c:isValid() then
		counts.total += 1
		if (c.swingResolveAt or 0) > 0 then counts.winding += 1
		elseif (c.recoveryUntil or 0) > t then counts.recovering += 1
		elseif (c.stunnedUntil or 0) > t then counts.stunned += 1
		elseif (c.parryLockUntil or 0) > t then counts.parryLocked += 1
		elseif (c.parrySlowUntil or 0) > t then counts.parrySlowed += 1
		elseif not c.cooldowns:ready("Parry", t) then counts.parryCooldown += 1
		elseif c.carrying then counts.carrying += 1
		else counts.exposed += 1 end
		workspace:SetAttribute("PT_Victims", HttpService:JSONEncode(counts))
	end
	return orig(self, c, t, cause, distance)
end
print("[PT] victim-state hook installed")
]]
s.Parent = game:GetService("ServerScriptService")
task.wait(0.3)
return "victim-state hook inserted"
