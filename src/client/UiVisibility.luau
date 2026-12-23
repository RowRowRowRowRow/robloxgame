--!strict
-- Only static ScreenGuis created by Bomb Rush belong here. The vote, top bar and
-- rail own their visibility predicates. Children continue updating underneath.
local State = require(script.Parent.State)

local screens = {
	BombRushHud = true, BombRushRoundStats = true, BombRushPops = true, BombRushRewards = true,
	BR_ViewModelGui = true, BR_CarryGlow = true, BR_Exposed = true, CombatCues = true, ParryFlash = true, BR_GoalSweep = true,
	BR_Tutorial = true,
} :: { [string]: boolean }

local UiVisibility = {}

function UiVisibility.start(playerGui: Instance)
	local muted: { [ScreenGui]: boolean } = {}

	local function gate(child: Instance)
		if State.overlayOpen and screens[child.Name] and child:IsA("ScreenGui") and child.Enabled then
			muted[child] = true
			child.Enabled = false
		end
	end
	playerGui.ChildAdded:Connect(gate) -- includes flashes and goal sweeps created under a panel
	playerGui.ChildRemoved:Connect(function(child)
		if child:IsA("ScreenGui") then
			muted[child] = nil
		end
	end)

	return function(overlay: boolean)
		if overlay == State.overlayOpen then
			return
		end
		State.overlayOpen = overlay
		if overlay then
			State.voteOpen = false
			for _, child in playerGui:GetChildren() do
				gate(child)
			end
		else
			for gui in muted do
				if gui.Parent then
					gui.Enabled = true
				end
			end
			table.clear(muted)
		end
		State.changed:Fire("visibility")
	end
end

return UiVisibility
