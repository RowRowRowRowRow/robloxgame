--!strict
-- Bomb Rush grey-box client entry point.

local ChatClear = require(script.ChatClear)
local Input = require(script.Input)
local KnockbackClient = require(script.KnockbackClient)
local Fx = require(script.Fx)
local AbilityFx = require(script.AbilityFx)
local Hud = require(script.Hud)
local Icons = require(script.Icons)
local SkidClient = require(script.SkidClient)
local SkidPose = require(script.SkidPose)
local KickPose = require(script.KickPose)
local WallKick = require(script.WallKick)
local SwingAnim = require(script.SwingAnim)
local CameraController = require(script.CameraController)
local IntermissionUi = require(script.IntermissionUi) -- in place of VoteUi (voting is off for now)
local StandingsUi = require(script.StandingsUi)
local RoundStats = require(script.RoundStats)
local Preferences = require(script.Preferences)
local CaseStands = require(script.CaseStands)
local LegendsBoard = require(script.LegendsBoard)
-- The featured Exclusive stand in the lobby: two builds to compare (Config.Progress.Featured.Version).
local Featured = require(if require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config")).Progress.Featured.Version == "codex" then script.FeaturedCodex else script.FeaturedClaude)
local CaseUi = require(script.CaseUi)
local MenuUi = require(script.MenuUi)
local AlertUi = require(script.AlertUi)
local ProgressUi = require(script.ProgressUi)
local Nameplates = require(script.Nameplates)
local ViewModel = require(script.ViewModel)
local CarryView = require(script.CarryView)
local BombVisuals = require(script.BombVisuals)
local Performance = require(script.Performance)
local ShieldFx = require(script.ShieldFx)
local ExposedFx = require(script.ExposedFx)
local Haptics = require(script.Haptics)
local Tutorial = require(script.Tutorial)
local TutorialOffer = require(script.TutorialOffer)

Icons.preload() -- fetch the icon images before the HUD and menus need them

-- No Roblox health bar: a hit is a knockout, so the bar only ever flashed empty as you died. No Roblox player list
-- either, and so no Tab key for it: StandingsUi is ours, for the intermission only.
for _, kind in { Enum.CoreGuiType.Health, Enum.CoreGuiType.PlayerList } do
	task.spawn(function()
		local StarterGui = game:GetService("StarterGui")
		for _ = 1, 10 do -- SetCoreGuiEnabled can fail until the core scripts have loaded
			if pcall(StarterGui.SetCoreGuiEnabled, StarterGui, kind, false) then
				break
			end
			task.wait(0.5)
		end
	end)
end

ChatClear.shrinkChat()
Performance.start()
KnockbackClient.start()
Fx.start()
Hud.start()
RoundStats.start()
ProgressUi.start() -- before MenuUi: the badge and Locker read its state
Preferences.start()
CaseUi.start()
MenuUi.start()
CaseStands.start()
LegendsBoard.start()
Featured.start()
Nameplates.start()
SwingAnim.start()
SkidClient.start()
SkidPose.start()
KickPose.start()
WallKick.start()
AbilityFx.start() -- after the skid and wall kick: it leaves a body they are driving alone
CameraController.start()
ViewModel.start()
CarryView.start()
BombVisuals.start()
ShieldFx.start(Fx.ui)
ExposedFx.start() -- follows the shield's clock
IntermissionUi.start()
StandingsUi.start() -- after MenuUi: it makes room for its notices
AlertUi.start()
Input.start()
Haptics.start()
Tutorial.start()
TutorialOffer.start() -- after MenuUi: it borrows its cursor mode
