-- Set bot behaviour (and any Config values) for a playtest. Run through the Studio MCP's
-- execute_luau (Server) while a playtest is running. execute_luau gets its own copy of every
-- module, so this inserts a Script, which shares the live game's Config table.
-- Edit OVERRIDES before sending. Profiles used in docs/systems/combat.md:
--   naive:   ParryChance = 0,   DodgeChance = 0
--   skilled: ParryChance = 0.9, DodgeChance = 0.8, ReactionTime = {0.15, 0.25}
--   spammer: ParrySpamChance = 0.5 (parries whenever an enemy is near and parry is ready)

local OVERRIDES = [[
Config.Bots.ParryChance = 0.9
Config.Bots.DodgeChance = 0.8
Config.Bots.ReactionTime = { 0.15, 0.25 }
]]

local s = Instance.new("Script")
s.Name = "PT_Profile_" .. math.floor(os.clock() * 1000)
s.Source = 'local Config = require(game:GetService("ReplicatedStorage").Shared.Config)\n'
	.. OVERRIDES
	.. '\nprint("[PT] profile applied: ' .. OVERRIDES:gsub("\n", "; "):gsub('"', "'") .. '")\n'
s.Parent = game:GetService("ServerScriptService")
task.wait(0.3)
return "profile script inserted"
