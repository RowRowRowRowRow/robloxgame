--!strict
-- The data a Concept C HUD variant draws (HudClaude, HudCodex). Hud.luau builds one View a frame
-- from the live game state (State, Config, Controls, ProgressUi) and hands it to the variant picked
-- by the player attribute BR_Hud ("claude", "codex", "codexA", "codexB" or "legacy"). Variants only draw: they never
-- read State or remotes, and never decide game rules. Setting the player attribute BR_HudPreview
-- to true feeds HudView.fixture() instead (mock data: the Concept C screenshot).

export type AbilityState =
	"ready" -- usable now
	| "cooldown" -- recovering: `left` of `total` seconds
	| "locked" -- not usable while carrying the bomb (padlock)
	| "missed" -- a missed parry's longer cooldown (`left` of `total`)
	| "recovering" -- you're in a whiff recovery: every action waits `left` seconds
	| "off" -- disabled by a playtest switch

export type Ability = {
	id: string, -- "Swing", "Parry" or "Dash": the tile's slot, fixed left to right
	title: string, -- upper-case verb: SWING or BASH, PARRY, DASH or the equipped ability (BLINK...)
	key: string, -- input hint on the current device ("Click", "R2", "Q"); on touch the touch button's name
	state: AbilityState,
	left: number, -- seconds until usable (0 when ready, locked or off)
	total: number, -- the cooldown's full length, for a recovering fill (>= left; 0 when not cooling)
	charges: number?, -- uses left, for an ability that has charges ("ready" while there is one)
	recharge: number?, -- 0..1: how far the next charge is along (nil when full)
}

export type Score = {
	side: string, -- team name, or a combatant id in FFA
	label: string, -- display name ("Blue", a player's name in FFA)
	score: number,
	color: Color3,
	mine: boolean, -- the local player's side
}

export type Fuse = {
	left: number, -- seconds of fuse remaining (authoritative, from the server's fuseEndsAt / fuseRemaining)
	duration: number, -- the full fuse (Config.Bomb.FuseDuration)
	paused: boolean, -- true while the bomb is loose (the persistent fuse doesn't run)
}

export type View = {
	now: number, -- os.clock(), for animation only
	active: boolean, -- the match HUD is up (you're in or watching a match, not in practice)
	ffa: boolean,
	scores: { Score }, -- in the server's order; 2 teams, 4 teams, or every FFA combatant
	clock: string, -- "01:42", "SUDDEN DEATH", the countdown digit, or ""
	suddenDeath: boolean,
	carrying: boolean, -- the local player holds the bomb
	shieldHits: number?, -- also in practice. Zero is exposed, nil hides the plate.
	shieldHitAt: number?, -- local clock of the last charge spent on this carry
	-- Who has the bomb: "you", "team" (a teammate), "enemy", "loose" (on the ground, fuse paused),
	-- "centre" (waiting at the centre spot), or "none".
	possession: string,
	carrierName: string?,
	fuse: Fuse?, -- while anyone carries it or it's loose with fuse used; nil at the centre spot
	goals: { Vector3 }, -- world positions of the goals the local carrier can score in (empty otherwise)
	hint: string, -- the old objective hint text (variants may show it small, or not at all)
	showAbilities: boolean, -- false outside a match/practice, or with hints turned off
	touch: boolean?, -- touch controls already show the actions
	abilities: { Ability }, -- always three, in slot order Swing, Parry, Dash
	reducedMotion: boolean, -- skip pulses and shakes
}

local HudView = {}

-- Mock data matching the Concept C reference image: Blue 2 - 1 Orange, 01:42 left, you (Blue)
-- carry with 5.4 s of a 12 s fuse, Swing and Dash locked, Parry ready.
function HudView.fixture(now: number, palette: { [string]: Color3 }): View
	return {
		now = now,
		active = true,
		ffa = false,
		scores = {
			{ side = "Blue", label = "Blue", score = 2, color = palette.Blue, mine = true },
			{ side = "Orange", label = "Orange", score = 1, color = palette.Orange, mine = false },
		},
		clock = "01:42",
		suddenDeath = false,
		carrying = true,
		possession = "you",
		carrierName = nil,
		fuse = { left = 5.4, duration = 12, paused = false },
		goals = {},
		hint = "",
		showAbilities = true,
		abilities = {
			{ id = "Swing", title = "SWING", key = "Click", state = "locked", left = 0, total = 0 },
			{ id = "Parry", title = "PARRY", key = "F/RMB", state = "ready", left = 0, total = 0 },
			{ id = "Dash", title = "DASH", key = "Q", state = "locked", left = 0, total = 0 },
		},
		reducedMotion = false,
	}
end

-- Frozen for matching screenshots. Live carriers can only cool down Bash.
function HudView.conceptFixture(now: number, palette: { [string]: Color3 }): View
	local v = HudView.fixture(now, palette)
	v.abilities[1] = { id = "Swing", title = "BASH", key = "Click", state = "cooldown", left = 0.7, total = 1.2 }
	v.abilities[2].state = "locked"
	return v
end

return HudView
