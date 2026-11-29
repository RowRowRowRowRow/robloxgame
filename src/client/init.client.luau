--!strict
-- Bomb Rush grey-box client entry point.

local Input = require(script.Input)
local KnockbackClient = require(script.KnockbackClient)
local Fx = require(script.Fx)
local Hud = require(script.Hud)
local SwingAnim = require(script.SwingAnim)
local CameraController = require(script.CameraController)

KnockbackClient.start()
Fx.start()
Hud.start()
SwingAnim.start()
CameraController.start()
Input.start()
