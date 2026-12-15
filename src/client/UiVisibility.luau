--!strict
-- Only static ScreenGuis created by Bomb Rush belong here. The vote, top bar and
-- rail own their visibility predicates. Children continue updating underneath.
local StarterGui = game:GetService("StarterGui")
local State = require(script.Parent.State)

local screens = {
	BombRushHud = true, BombRushRoundStats = true, BombRushPops = true, BombRushRewards = true,
	BR_ViewModelGui = true, BR_CarryGlow = true, CombatCues = true, ParryFlash = true, BR_GoalSweep = true,
} :: { [string]: boolean }

local UiVisibility = {}

function UiVisibility.start(playerGui: Instance)
	local muted: { [ScreenGui]: boolean } = {}
	local listWasOn = false

	local function gate(child: Instance)
		if (State.uiHidden or State.overlayOpen) and screens[child.Name] and child:IsA("ScreenGui") and child.Enabled then
			muted[child] = true
			child.Enabled = false
		end
	end
	playerGui.ChildAdded:Connect(gate) -- includes flashes and goal sweeps created mid-hide
	playerGui.ChildRemoved:Connect(function(child)
		if child:IsA("ScreenGui") then
			muted[child] = nil
		end
	end)

	return function(hidden: boolean, overlay: boolean)
		if hidden == State.uiHidden and overlay == State.overlayOpen then
			return
		end
		-- The Roblox player list uses the same right edge as the dropdown. Restore
		-- its previous availability on exit, including on a match transition.
		if overlay ~= State.overlayOpen then
			pcall(function()
				local list = Enum.CoreGuiType.PlayerList
				if overlay then
					listWasOn = StarterGui:GetCoreGuiEnabled(list)
					if listWasOn then
						StarterGui:SetCoreGuiEnabled(list, false)
					end
				elseif listWasOn then
					StarterGui:SetCoreGuiEnabled(list, true)
				end
			end)
		end
		State.uiHidden, State.overlayOpen = hidden, overlay
		if hidden or overlay then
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
