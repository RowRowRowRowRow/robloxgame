--!strict
-- All gameplay tunables in one place. Grey-box values: expect heavy tuning in playtests.

local Config = {}

Config.Match = {
	GoalsToWin = 3,
	MatchDuration = 180, -- seconds of live play before time runs out
	CountdownDuration = 3,
	GoalPauseDuration = 3,
	ResultsDuration = 6,
}

-- Game modes, in vote-button order. pitch: which arena it's played in ("Rect": two goals,
-- "Plus": four goals). Team modes: each team defends its own goal and scores in any other.
Config.ModeOrder = { "FFA", "Team2", "Team4" }
Config.Modes = {
	FFA = { label = "Free-for-all", pitch = "Rect", minCombatants = 4, maxPlayers = 6 },
	Team2 = { label = "2 Teams", pitch = "Rect", teams = { "Red", "Blue" }, teamSize = 3, maxPlayers = 6 },
	Team4 = { label = "4 Teams", pitch = "Plus", teams = { "Red", "Blue", "Green", "Yellow" }, teamSize = 2, maxPlayers = 8 },
}

Config.Vote = {
	Duration = 15, -- seconds everyone in the lobby gets to vote for the next match's mode
	-- Once no remaining voter can change the result, the vote locks and the match starts this soon.
	LockedDelay = 1.5,
	PollInterval = 0.25,
}

-- Idle players in a live match: warned after WarnAfter seconds without moving or acting, sent back
-- to the lobby at KickAfter. Only live play counts (not countdowns, goal pauses, being dead or
-- stunned), and being knocked around doesn't count as moving. MoveSpeed: studs/s that counts as moving.
Config.Afk = {
	WarnAfter = 10,
	KickAfter = 15,
	MoveSpeed = 2,
}

Config.Bomb = {
	FuseDuration = 12, -- seconds of carry time before the bomb detonates
	-- false: the fuse keeps burning across carriers (steal a nearly-burnt bomb at your peril).
	-- It only resets after a goal or an explosion.
	FuseResetsOnPickup = false,
	PickupRadius = 4,
	RepickupCooldown = 1.0, -- the player who just lost the bomb can't instantly re-grab it
	RespawnDelay = 2,
	ExplosionRadius = 12,
	CarrierRespawnDelay = 3, -- holding the bomb when it explodes kills you; you're back after this many seconds
	ExplosionKnockback = 90,
}

-- Fuse Burn: the carrier's Q. Trades fuse time for a short sprint.
Config.Burn = {
	FuseCost = 3, -- seconds of fuse spent per burn
	Duration = 1.0, -- seconds the sprint lasts
	-- Of Movement.WalkSpeed (not of the slower carrier speed). 1.45 x 1.0 s gains ~8 studs on a walking
	-- chaser, a bit less than one dash wins back, so a saved dash always answers a burn. Playtested
	-- with bots: 1.6 x 1.2 s and 1.6 x 1.0 s both let carriers score ~1.7x as often as without burn.
	SpeedMultiplier = 1.45,
	Cooldown = 4, -- seconds before the carrier can burn again
	MinFuseAfter = 1, -- a burn is refused if less than this much fuse would remain
}

Config.Movement = {
	WalkSpeed = 18,
	CarrierSpeedMultiplier = 0.9,
}

Config.Combat = {
	SwingCooldown = 0.6,
	SwingRange = 7.5,
	SwingHalfAngle = math.rad(65), -- cone half-angle in front of the attacker
	SwingKnockback = 55,
	SwingKnockbackUp = 22,
	CarrierHitsToDrop = 2,
	CarrierHitMemory = 3.0, -- seconds before accumulated hits on a carrier reset

	ParryWindow = 0.25,
	ParryLatencyAllowanceMax = 0.1, -- extra window granted from half the player's ping, capped
	ParryCooldown = 3.0,
	ParryRefundOnSuccess = true, -- successful parry resets the parry cooldown (Blade Ball feel)
	ParryStun = 1.0, -- stun applied to the attacker who got parried
	ParryKnockback = 35,

	DashCooldown = 4.0,
	DashSpeed = 70,
	DashDuration = 0.18,
	CarrierCanDash = false,
	CarrierCanSwing = false,

	KnockbackDuration = 0.2,
}

Config.LagComp = {
	HistorySeconds = 1.0,
	InterpolationDelay = 0.1, -- approximate client render delay for remote characters
	MaxRewind = 0.3,
}

Config.AntiCheat = {
	MaxSpeed = 110, -- studs/s; above dash+knockback speeds with margin
	SampleInterval = 0.25,
	StrikesToFlag = 3,
}

Config.RateLimit = {
	-- remote name -> max calls per second
	Combat_Swing = 6,
	Combat_Parry = 4,
	Combat_Dash = 3,
	Lobby_Vote = 4,
	Default = 10,
}

Config.Bots = {
	ThinkInterval = 0.2,
	ReactionTime = { 0.15, 0.35 },
	ParryChance = 0.35, -- chance to parry when an enemy is about to swing nearby
	SwingRange = 6.5,
	BurnRange = 10, -- a carrying bot burns when an enemy is this close
	BurnMinFuseLeft = 3, -- ...and only if at least this much fuse would remain (don't blow itself up)
	Names = { "Bonk", "Fuse", "Kaboom", "Mallet", "Sparky", "Thud", "Boomer", "Wick" },
}

Config.Camera = {
	ShiftLockByDefault = true, -- Shift toggles it; touch-only devices never use it
	ShoulderOffset = Vector3.new(1.75, 0, 0), -- same over-the-shoulder offset as Roblox's own shift lock
}

Config.Swing = {
	-- Cosmetic hammer swing (client-only). Times are seconds from the start of the swing.
	WindupTime = 0.08, -- arm up and back
	StrikeTime = 0.17, -- fast overhead smash lands here
	RecoverTime = 0.45, -- back to rest
	WindupAngle = math.rad(200), -- shoulder pitch at the top of the wind-up
	StrikeAngle = math.rad(50), -- follow-through, hammer head below horizontal
	WaistTwist = math.rad(18), -- torso coils back on the wind-up and unwinds into the strike
}

-- Sound effects: Roblox's licensed Pro Sound Effects library or Roblox's built-in rbxasset sounds,
-- both usable in any experience.
-- id: asset; volume; speed: playback rate (also shifts pitch); pitchJitter: +/- random rate so
-- repeats don't sound identical; maxDuration: fade out and stop after this many seconds;
-- hearDistance (optional): studs until silent, default 120; everywhere (optional): play at the same
-- volume for everyone instead of from a spot.
Config.Sounds = {
	Goal = { id = "rbxassetid://9120974507", volume = 0.8, speed = 1, pitchJitter = 0, maxDuration = 3, everywhere = true }, -- crowd cheer surge
	MatchEnd = { id = "rbxassetid://9118114321", volume = 0.7, speed = 1, pitchJitter = 0, maxDuration = 1.8, everywhere = true }, -- referee's final whistle
	MatchStart = { id = "rbxassetid://9118114321", volume = 0.7, speed = 1.1, pitchJitter = 0, maxDuration = 0.45, everywhere = true }, -- same whistle, a short kick-off blast at "GO!"
	Explosion = { id = "rbxasset://sounds/impact_explosion_03.mp3", volume = 1, speed = 1, pitchJitter = 0.06, maxDuration = 2.5, hearDistance = 400 }, -- Roblox built-in explosion
	HammerHit = { id = "rbxassetid://9125819216", volume = 0.8, speed = 1.0, pitchJitter = 0.08, maxDuration = 0.8 }, -- comic metal clang/clunk
	ParryRaise = { id = "rbxassetid://9116913515", volume = 0.25, speed = 1.15, pitchJitter = 0.04, maxDuration = 0.5 }, -- blade "shing" when you raise your guard
	Parry = { id = "rbxassetid://9116616884", volume = 0.5, speed = 1.1, pitchJitter = 0.04, maxDuration = 0.9 }, -- sharp metal hit with a ding
	Dash = { id = "rbxassetid://9114374049", volume = 0.55, speed = 1.5, pitchJitter = 0.05, maxDuration = 0.55 }, -- fast airy whoosh
	Burn = { id = "rbxassetid://9114374049", volume = 0.6, speed = 0.75, pitchJitter = 0.05, maxDuration = 1.2 }, -- the Dash whoosh, lower and longer
}

Config.Highlight = {
	BombOutline = Color3.fromRGB(255, 245, 120),
	BombOutlineThickness = 0.45, -- studs of glowing rim drawn around the bomb
	BombOutlineBrightness = 2.5, -- >1 makes the unlit rim glow
	-- The current carrier: drawn through walls so everyone can find the bomb holder.
	CarrierFill = Color3.fromRGB(255, 150, 40),
	CarrierFillTransparency = 0.45,
	CarrierOutline = Color3.fromRGB(255, 240, 120),
}

Config.Teams = {
	Red = { name = "Red", color = Color3.fromRGB(230, 70, 70) },
	Blue = { name = "Blue", color = Color3.fromRGB(70, 130, 240) },
	Green = { name = "Green", color = Color3.fromRGB(80, 200, 90) },
	Yellow = { name = "Yellow", color = Color3.fromRGB(240, 200, 40) },
}

return Config
