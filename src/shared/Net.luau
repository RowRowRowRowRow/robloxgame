--!strict
-- Single source of truth for every remote. The server creates them; clients wait for them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = {}

-- Client -> Server
Net.ClientToServer = {
	"Combat_Swing", -- ()
	"Combat_Parry", -- ()
	"Combat_Dash", -- (moveDir: Vector3)
	"Move_Skid", -- (active: boolean, phase: string?) start/release, or continue with "jump" or "land"
	"Move_WallKick", -- (normal: Vector3) kicked off the wall facing `normal` (predicted; the server checks)
	"Lobby_Afk", -- (enabled: boolean) response via player attribute BR_Afk
	"Lobby_Vote", -- (mode: "FFA" | "Team2" | "Team4")
	"Lobby_Practice", -- (join: boolean) the menu's PRACTICE button: join (from the lobby) or leave practice
	"Tutorial_Answer", -- ("shown" | "yes" | "no") the popup is up, then its answer; counts only while the server has it open
	"Progress_Settings", -- (settings table, SettingsRules.validate)
	"Progress_Claim", -- ("calendar" | "playtime", index: number, snapshotDay: number) or ("code", text: string)
	"Case_Open", -- (kind: "hammer" | "premium", pay: "free" | "coins" | "credit", count: number) what the sign said it would use
	"Shop_Try", -- (item: string) try a Robux Exclusive in practice (Config.Progress.Featured); Progress.tryable
	"Progress_Request", -- (action: "buy" | "equip" | "reroll" | "claimquest" | "sync", id: string?) the locker and shop
	"Admin_Request", -- (action: string, request: table) the admin panel; server/Admin checks the sender's role every time
}

-- Server -> Client
Net.ServerToClient = {
	"Match_State", -- (snapshot table, see MatchService.snapshot)
	"Bomb_State", -- ({ state, carrierName, fuseEndsAt, fuseRemaining })
	"Knockback", -- (velocity: Vector3, duration: number) sent only to the affected player
	"Cooldown", -- (action: string, readyAt: number) server time when the action is usable again
	"Move_SkidEnd", -- () the server ended or refused your skid; stop the predicted one
	"Move_WallKickRefused", -- () the server refused your wall kick; undo the predicted one
	"Notify", -- (text: string)
	"Alert", -- (text: string, global: boolean) an admin's announcement, already filtered (client/AlertUi)
	"Vote_State", -- ({ active, endsAt, locked, winner, counts = { [mode]: n }, votes = { [userId]: mode } })
	"Afk_Warning", -- (kickAt: number?) server time you'll be sent to the lobby; nil clears the warning
	"Practice_State", -- ({ active: boolean, carrying: boolean }) sent to one player when they join or leave practice or their carry changes
	"Tutorial_Offer", -- (open: boolean) sent to one new player: show the "want the tutorial?" popup, or close it unanswered
	-- ({ step, index, ready, frozen, praise?, enemy?, target?, coins? }?) sent to one player in the tutorial; nil when it ends (server/Tutorial). coins: what finishing it paid
	"Tutorial_State",
	-- (kind, position, extra) like Fx_Play, for cues players act on (wind-up telegraph, parry
	-- guard/miss, eliminations), which must not be dropped. See Combat.fx / Match.fx.
	-- "sparring" extra = { on: boolean }; sent to players in practice.
	-- "photoFinish" extra = { fuseLeft: number, scorer: string, color: Color3 }.
	"Fx_Cue",
	"Progress_ClaimResult", -- (kind, status, coins, xp, big?, item?, case?) what was really given; no code, catalog or usage history
	"Case_Result", -- (kind, pay, results: { CaseRules.Result }?) nil: refused, nothing was spent
	"Progress_State", -- (snapshot) your level, coins, items, quests (server/Progress snapshot)
	"Progress_Pop", -- ({ label, coins, xp }) a reward as it happens (K.O., goal, block, steal, Relay)
	"Progress_Report", -- (ProgressRules.Report) the match payout, for the results screen
	"Admin_State", -- (server/Admin snapshot, or nil once you aren't an admin) sent to admins only
	"Admin_Result", -- (ok: boolean, text: string, chat: boolean, action: string) what an admin's request did; chat: it was a command
}

-- Server -> Client, cosmetic only: may be dropped.
Net.Unreliable = {
	"Fx_Play", -- (kind: string, position: Vector3, extra: any?); "swing" extra = { dir: Vector3, model: Model? }
}

local FOLDER_NAME = "Net"

local function getFolder(): Folder
	if RunService:IsServer() then
		local existing = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		if existing then
			return existing :: Folder
		end
		local folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		for _, name in Net.ClientToServer do
			local r = Instance.new("RemoteEvent")
			r.Name = name
			r.Parent = folder
		end
		for _, name in Net.ServerToClient do
			local r = Instance.new("RemoteEvent")
			r.Name = name
			r.Parent = folder
		end
		for _, name in Net.Unreliable do
			local r = Instance.new("UnreliableRemoteEvent")
			r.Name = name
			r.Parent = folder
		end
		folder.Parent = ReplicatedStorage
		return folder
	end
	return ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
end

function Net.event(name: string): RemoteEvent
	return getFolder():WaitForChild(name) :: RemoteEvent
end

function Net.unreliable(name: string): UnreliableRemoteEvent
	return getFolder():WaitForChild(name) :: UnreliableRemoteEvent
end

return Net
