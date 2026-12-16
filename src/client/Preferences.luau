--!strict
-- Apply immediately, then coalesce slider motion into one validated profile update.
local Collection = game:GetService("CollectionService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Rules = require(Shared.Rules.SettingsRules)
local State = require(script.Parent.State)
local Controls = require(script.Parent.Controls)
local ProgressUi = require(script.Parent.ProgressUi)
local C = Config.Settings
local Preferences = {}
local loaded = false
local edited: { [string]: boolean } = {}
local pending: thread? = nil
local lastSent = -math.huge
local music = Instance.new("SoundGroup")
music.Name = "Music"
music.Parent = game:GetService("SoundService")

local function syncWorld(item: Instance)
	if item:IsA("ProximityPrompt") then
		item.KeyboardKeyCode = Controls.input("Prompt")
	elseif item:IsA("TextLabel") then
		item.Text = ("Grab the bomb. Stand on the enemy goal ring with it before the fuse runs out.\n"
			.. "Swing: %s   Parry: %s   Dash: %s\nVote for the next match at the top of the screen.")
			:format(Controls.label("Swing"), Controls.label("Parry"), Controls.label("Dash"))
	end
end

local tags = { "BR_ControlSign", "BR_SparringPrompt", "BR_CasePrompt" }
local function refreshWorld()
	for _, tag in tags do
		for _, item in Collection:GetTagged(tag) do
			syncWorld(item)
		end
	end
end

local function apply(binds: boolean)
	music.Volume = State.settings.music
	if binds then
		refreshWorld()
		State.changed:Fire("binds")
	end
	State.changed:Fire("settings")
end

local function send()
	pending = nil
	lastSent = os.clock()
	Net.event("Progress_Settings"):FireServer(State.settings)
end

function Preferences.flush()
	if pending and os.clock() - lastSent >= C.Debounce then
		task.cancel(pending)
		send()
	end
end

local function schedule()
	if loaded then
		if pending then
			task.cancel(pending)
		end
		pending = task.delay(C.Debounce, send)
	end
end

function Preferences.change(field: string, value: any)
	State.settings[field] = value
	edited[field] = true
	apply(field == "binds")
	schedule()
end

function Preferences.reset()
	State.settings = Rules.defaults(C)
	for field in State.settings do
		edited[field] = true
	end
	apply(true)
	schedule()
end

function Preferences.start()
	for _, tag in tags do
		Collection:GetInstanceAddedSignal(tag):Connect(syncWorld)
	end
	Controls.onChanged(refreshWorld)
	apply(false)
	refreshWorld()
	local function receive()
		local snap = ProgressUi.state
		if loaded or not snap or not snap.loaded then
			return
		end
		-- Ignore later snapshots, including echoes racing local changes. Edits
		-- during load win for the changed fields (the binds are one atomic set).
		loaded = true
		local values = Rules.validate(C, snap.settings) or Rules.defaults(C)
		for field in edited do
			values[field] = State.settings[field]
		end
		local changed = false
		for action, key in values.binds do
			if key ~= State.settings.binds[action] then
				changed = true
				break
			end
		end
		State.settings = values
		apply(changed)
		if next(edited) then
			schedule()
		end
	end
	ProgressUi.changed.Event:Connect(receive)
	receive()
end

return Preferences
