--!strict
-- Bomb Rush grey-box client entry point.

local ChatClear = require(script.ChatClear)
local Input = require(script.Input)
local KnockbackClient = require(script.KnockbackClient)
local Fx = require(script.Fx)
local Hud = require(script.Hud)
local SkidClient = require(script.SkidClient)
local SkidPose = require(script.SkidPose)
local SwingAnim = require(script.SwingAnim)
local CameraController = require(script.CameraController)
local VoteUi = require(script.VoteUi)

ChatClear.shrinkChat()
KnockbackClient.start()
Fx.start()
Hud.start()
SwingAnim.start()
SkidClient.start()
SkidPose.start()
CameraController.start()
VoteUi.start()
Input.start()
