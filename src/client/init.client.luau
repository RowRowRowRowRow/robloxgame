--!strict
-- Bomb Rush grey-box client entry point.

local Input = require(script.Input)
local KnockbackClient = require(script.KnockbackClient)
local Fx = require(script.Fx)
local Hud = require(script.Hud)

KnockbackClient.start()
Fx.start()
Hud.start()
Input.start()
