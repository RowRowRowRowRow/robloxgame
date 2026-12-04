-- Set bot behaviour (and any Config values) for a playtest. Run through the Studio MCP's
-- execute_luau (Server) while a playtest is running. execute_luau gets its own copy of every
-- module, so this inserts a Script, which shares the live game's Config table.
-- Edit OVERRIDES before sending. Profiles used in docs/systems/combat.md:
--   naive:   ParryChance = 0,   DodgeChance = 0
--   skilled: ParryChance = 0.9, DodgeChance = 0.8, ReactionTime = {0.15, 0.25} (before the
--            2026-12-03 human-like bots; the equivalent now: Skill = {1, 1}, ReactionFast = 0.2,
--            ReactionSpread = 0.03, LapseChance = {0, 0}, PanicParryRate = {0, 0})
--   spammer: ParrySpamChance = 0.5 (parries whenever an enemy is near and parry is ready)
--   human-like (default): see Config.Bots (Skill, Reaction*, LapseChance, AimError, ...)

local OVERRIDES = [[
Config.Bots.ParryChance = 0.9
Config.Bots.DodgeChance = 0.8
Config.Bots.Skill = { 1, 1 }
Config.Bots.ReactionFast = 0.2
Config.Bots.ReactionSpread = 0.03
Config.Bots.LapseChance = { 0, 0 }
Config.Bots.PanicParryRate = { 0, 0 }
]]

local s = Instance.new("Script")
s.Name = "PT_Profile_" .. math.floor(os.clock() * 1000)
s.Source = 'local Config = require(game:GetService("ReplicatedStorage").Shared.Config)\n'
	.. OVERRIDES
	.. '\nprint("[PT] profile applied: ' .. OVERRIDES:gsub("\n", "; "):gsub('"', "'") .. '")\n'
s.Parent = game:GetService("ServerScriptService")
task.wait(0.3)
return "profile script inserted"
