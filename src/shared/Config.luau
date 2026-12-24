--!strict
-- All gameplay tunables in one place. Grey-box values: expect heavy tuning in playtests.

local Config = {}

Config.Match = {
	GoalsToWin = 5, -- 3 until 2026-12-15
	MatchDuration = 180, -- seconds of live play before time runs out
	CountdownDuration = 3,
	GoalPauseDuration = 3,
	PhotoFinishFuse = 1.5, -- seconds left at a goal to trigger the photo finish cue
	ResultsDuration = 6,
	-- Seconds a combatant stays down after being eliminated (hammer hit or holding the bomb when
	-- it explodes). Also Players.RespawnTime; bots use the same delay.
	RespawnDelay = 3, -- a kill should cost real tempo (5 until 2026-12-11)
	PlayerRespawnGrace = 0.25,
	SpawnClearance = 8, -- studs: a spawn with someone nearer than this counts as taken
	-- Seconds between one bot body arriving or leaving and the next: at the start, a goal reset (well inside
	-- GoalPauseDuration) and the end. A body is about 370 instances.
	BodyStagger = 0.08,
}

-- Game modes, in vote-button order. pitch: which arena it's played in ("Rect": two goals,
-- "Presses": raised beds and two goals, "Plus": four goals). Team modes: each team defends its own goal and scores in any other.
-- Only 2 Teams for now (2026-12-03: prove one loop first). The other modes still work; add them back
-- here to offer them. With one mode the vote is a ready button: it starts when someone clicks it or
-- when the timer runs out.
Config.ForceMap = nil :: string? -- pin a listed, available 2 Teams arena for playtesting
Config.MapNames = { Rect = "THE FOUNDRY", Presses = "FOUR PRESSES" }
Config.Rectangle = {
	Length = 160, Width = 130, Ceiling = 92,
	SpawnInset = 26, SpawnY = 3, SpawnZ = { -45, -15, 15, 45 },
}
Config.Presses = {
	X = 26, Z = 26, Length = 12, Width = 16, Height = 8, Run = 16,
	DropInset = 1.6, BallY = 1.5, EdgeWidth = 0.24,
	Clearance = 1.8, Corner = 3.5, LookAhead = 3, WaypointRadius = 0.5, Flank = 40,
	StallTime = 0.8, StallTravel = 1, RecoveryTime = 0.45,
	-- A carrier with a visible enemy ahead, within DetourThreat studs, may leave the centre: picked up within DetourReach of halfway (the
	-- bomb is taken from up to ~6 studs away), by chance, down the outside lane or over a deck.
	DetourThreat = 35, DetourReach = 8, DetourChance = 0.5, FlankChance = 0.5, FuseReserve = 2,
	CameraRadius = 0.72, ShoulderEase = 7, SurfacePadding = 0.12,
	CameraClose = 3, CameraLift = 4.5,
	BodyRadius = 1, RootClearance = 0.65, RiseSpeed = 65, FallSpeed = 105,
	WarningStep = 1, -- width of warning bands on a stepped surface
	CrestSnap = 0.65,
}
Config.ModeOrder = { "Team2" }
Config.Modes = {
	FFA = { label = "Free-for-all", pitch = "Rect", minCombatants = 4, maxPlayers = 6 },
	Team2 = { label = "2 Teams", pitch = "Rect", maps = { "Rect", "Presses" }, teams = { "Orange", "Blue" }, teamSize = 4, maxPlayers = 8 },
	Team4 = { label = "4 Teams", pitch = "Plus", teams = { "Orange", "Blue", "Green", "Violet" }, teamSize = 2, maxPlayers = 8 },
}

Config.Vote = {
	-- Off for now: the lobby shows an intermission countdown (client IntermissionUi) and the server
	-- ignores Lobby_Vote, so the countdown always runs its full Duration and VoteRules.winner picks.
	Enabled = false,
	Duration = 15, -- seconds everyone in the lobby gets to vote for the next match's mode
	-- Once no remaining voter can change the result, the vote locks and the match starts this soon.
	LockedDelay = 1.5,
	PollInterval = 0.25,
}

-- Joining a running team match from the lobby, in place of a bot (2026-12-22; before that a newcomer waited for
-- the next match, over 3 minutes at worst). MinTimeLeft: with less of the match left than this, they wait for
-- the next one. Delay: seconds in the lobby first, to see where they are.
Config.LateJoin = {
	Enabled = true,
	MinTimeLeft = 20,
	Delay = 3,
}

-- Idle players in a live match: warned after WarnAfter seconds without moving or acting, sent back
-- to the lobby at KickAfter. Only live play counts (not countdowns, goal pauses, being dead or
-- stunned), and being knocked around doesn't count as moving. MoveSpeed: studs/s that counts as moving.
Config.Afk = {
	WarnAfter = 10,
	KickAfter = 15,
	MoveSpeed = 2,
}

-- Goals (2026-12-06): a small ring on the floor, not a box. It scores only while the carrier stands
-- on it: root within Radius horizontally of its centre, feet within StandTolerance of the floor
-- (BombRules.onGoalPad), so jumping over it doesn't count. WallGap: the ring's centre from its end
-- wall, so it can be reached from every side. ColumnHeight: the translucent highlight above it.
Config.Goal = {
	Radius = 4,
	WallGap = 9,
	StandTolerance = 0.6, -- studs above standing height (1.5 let a carrier score at the end of a jump)
	ColumnHeight = 9,
}

Config.Bomb = {
	FuseDuration = 18, -- seconds of carry time before the bomb detonates (12 until 2026-12-15)
	-- false: the fuse keeps burning across carriers (steal a nearly-burnt bomb at your peril).
	-- It only resets after a goal or an explosion.
	FuseResetsOnPickup = false,
	PickupRadius = 4,
	-- Where the carried bomb sits relative to the carrier's UpperTorso: in front, at belly height,
	-- held in both arms (Config.CarryPose). The hammer is hidden while carrying.
	CarryOffset = CFrame.new(0, -0.2, -1.7),
	RepickupCooldown = 1.0, -- the player who just lost the bomb can't instantly re-grab it
	RespawnDelay = 2,
	ExplosionRadius = 12, -- holding the bomb when it explodes eliminates you (Match.RespawnDelay)
	ExplosionKnockback = 90,
	-- The carrier's shield (2026-12-15): picking up the bomb gives a fresh one, and it takes ShieldHits
	-- hammer hits before a hit knocks the carrier out (0 turns it off). A hit on it doesn't drop the bomb.
	-- Breaking it makes the carrier safe for ShieldGrace seconds, so two hunters swinging together
	-- can't beat it at once. The fuse ignores it.
	ShieldHits = 1,
	ShieldGrace = 0.2, -- 0.6 until 2026-12-15
	-- A broken shield staggers the carrier: any slide ends, and for ShieldBreakSlow seconds it moves at
	-- no more than ShieldBreakSpeedMultiplier x Movement.WalkSpeed (12.6 studs/s), so the hunter who
	-- landed the hit can catch up for a second. Bomb Bash still works.
	ShieldBreakSlow = 1.2,
	ShieldBreakSpeedMultiplier = 0.7,
}

-- Bomb Bash: the carrier's Q. A short, telegraphed shove with the bomb that knocks enemies in front
-- back and stuns them. It never eliminates, so the carrier can fight back without a free kill.
-- It goes through the swing pipeline: a parry blocks it (the carrier is stunned and bounced, like
-- any parried attacker) and a miss leaves a short recovery.
Config.Bash = {
	-- press -> resolve. Well under the hammer's 0.35 s: a bash started up to ~0.2 s after a hunter's
	-- swing still lands first, and its stun cancels the swing.
	Windup = 0.15,
	-- The carrier lunges forward through the wind-up, shoulder first (~4 studs), so the cone checks
	-- from where the ram lands: about Range + 4 studs of reach from the press.
	LungeSpeed = 28, -- studs/s along the aim (under AntiCheat.CarrierMaxSpeed)
	LungeDuration = 0.14,
	Range = 6,
	HalfAngle = math.rad(65), -- wider than the hammer's cone: a shove, not a precise strike
	Cooldown = 2.5, -- seconds from the press; short enough to answer a second chaser
	Knockback = 55, -- studs/s, horizontal, away from the carrier (~14 studs over KnockbackDuration)
	Lift = 14, -- studs/s up
	KnockbackDuration = 0.25,
	Stun = 0.6, -- seconds the target can't act or move: time to run, or for a teammate to punish
	WhiffRecovery = 0.4, -- a bash that reaches nobody leaves the carrier open this long
	AssistWindow = 2, -- seconds after a bash in which a teammate's K.O. of the bashed enemy credits the basher
}

Config.Movement = {
	WalkSpeed = 18,
	CarrierSpeedMultiplier = 1.15, -- 20.7 studs/s: still faster than walking, but catchable now it has a shield (1.3 until 2026-12-15)
	-- Workspace.Gravity, set at server start (Roblox default 196.2). 0.7x for floatier, longer air
	-- time (feel tests 2026-12-05/06: 0.85, 0.75, 0.7): jumps go ~9.1 studs instead of ~6.4.
	Gravity = 196.2 * 0.7,
}

-- A hammer hit eliminates. Swings are committed: a telegraphed wind-up the defender can read and
-- answer (parry, dash, step out of the cone), then a punishable recovery on a miss.
Config.Combat = {
	SwingCooldown = 1.2, -- counted from the press (no swing spam)
	SwingWindup = 0.35, -- press -> resolve; aim is locked at the press. Readable at real ping
	WindupSpeedMultiplier = 0.5, -- of Movement.WalkSpeed during the wind-up
	WhiffRecovery = 0.8, -- a swing that hits nobody leaves the attacker open this long (a miss is punishable)
	RecoverySpeedMultiplier = 0.35, -- of Movement.WalkSpeed during whiff recovery
	SwingRange = 18, -- studs (8, then 16 until 2026-12-11)
	SwingHalfAngle = math.rad(50), -- cone half-angle in front of the attacker (no point-blank auto-hit); 50 limits multi-kills
	-- Vertical aim (2026-12-06): a player's swing hits only targets with some part of the body (root
	-- +- SwingBodyHalfHeight studs) within SwingVerticalHalfAngle of the aim's pitch (where the
	-- camera points; CombatRules.inSwingCone). A swing sent without an aim counts as level. Bots and
	-- the bash aim flat and skip it. The aim pitch is clamped to SwingMaxPitch.
	SwingVerticalHalfAngle = math.rad(25),
	SwingBodyHalfHeight = 2.5,
	SwingMaxPitch = math.rad(75),
	SpawnProtection = 1.5, -- seconds of invulnerability (with a ForceField) after respawning

	-- A block covers the whole window: it stays open to its normal end and blocks every swing that
	-- resolves inside it. The refund below is once per window.
	ParryWindow = 0.25,
	ParryLatencyAllowanceMax = 0.1, -- extra window granted from half the player's ping, capped
	ParryCooldown = 3.0, -- counted from the press, so parry can't be held as a stance
	-- A parry pressed a moment too early (in the air, recovering, the end of the cooldown) is kept this
	-- long and raised as soon as it's allowed. The server's covers its lagging view of a landing.
	ParryBuffer = 0.25,
	ParryServerBuffer = 0.15,
	ParryRefundOnSuccess = true, -- successful parry resets the parry cooldown (Blade Ball feel)
	-- Stun on the parried attacker. Kept under reaction (~0.2 s) + SwingWindup so a counter-swing
	-- only lands if it's fast: an advantage, not a guaranteed kill (0.65 let any alert counter land).
	ParryStun = 0.5,
	-- A parry window that ends without blocking anything costs the parrier, from the window end:
	-- first a lockout (no swing, parry or dash; server state, so it can't be skipped), then a slow
	-- until ParryMissSlow after the window end (the slow also covers the lockout). The slow doesn't
	-- stack with wind-up/recovery slows: the lowest multiplier applies.
	ParryMissLockout = 0.4,
	ParryMissSlow = 1.0,
	ParryMissSpeedMultiplier = 0.6,
	-- Small bounce for feedback. At 35 the attacker flew ~7 studs, out of reach, so a parry never
	-- led to a counter (0 of 6 in bot tests); at 10 (~2 studs) about 30% of parries were countered.
	ParryKnockback = 10,

	DashCooldown = 8.0, -- long, but a K.O. refreshes it (DashResetOnKO)
	DashResetOnKO = true, -- knocking someone out with the hammer makes your dash ready again
	DashResetOnGoal = true, -- a goal makes everyone's dash ready again (the goal reset)
	DashSpeed = 70,
	DashDuration = 0.18,
	DashInvulnerability = 0.12, -- seconds from the dash start that swings pass through you (shorter than DashDuration: a dodge needs direction or timing). No swing may start until the dash ends
	CarrierCanDash = false,
	CarrierCanSwing = false,
	-- Playtest switches. ParryEnabled = false removes parry for everyone. CarrierCanParry = false
	-- leaves the carrier Bomb Bash as its only answer (2026-12-03 choice: hunters parry, the carrier
	-- bashes). A window already open when you pick up the bomb stops blocking, without a miss penalty.
	ParryEnabled = true,
	CarrierCanParry = false,

	KnockbackDuration = 0.2,

	-- Momentum lunge: a swing started while skidding, or within MomentumGrace of a skid or dash
	-- ending, lunges the attacker along the aim (~5 studs) during the wind-up, so movement feeds the
	-- attack. Resolved from the lunge path like Bomb Bash; the wind-up stays as readable as ever.
	MomentumGrace = 0.3,
	MomentumLungeSpeed = 26,
	MomentumLungeDuration = 0.2,
	-- The attacker's own client moves it, so the server sees it behind where it really is (in Studio
	-- 13 studs behind right after a dash). A lunge after a dash starts from where the dash ends
	-- (known to the server); out of a skid, from the server's view pushed ahead along the replicated
	-- velocity by MomentumLagComp seconds, at most MomentumLagMax studs.
	MomentumLagComp = 0.2,
	MomentumLagMax = 6,

	-- Slam: swing while airborne in a slide-jump. A big, slow, readable hammer slam: the attacker
	-- is lifted (SlamLift up, SlamForward along the aim, for SlamLiftTime), hangs, and comes down
	-- SlamWindup after the press, killing everyone within the slam radius (any direction, SlamHeight up
	-- or down) of where it lands. Easy to parry (long wind-up and a ground warning circle); a parried
	-- slam stuns for SlamParryStun and a miss costs SlamWhiffRecovery. SlamCooldown replaces the
	-- swing cooldown for it. The landing point is fixed at the press, projected ahead for lag.
	SlamWindup = 0.6,
	-- Radius grows with the attacker's horizontal speed (server-seen) at the press:
	-- SlamRadius + SlamRadiusPerSpeed x (speed - SlamRadiusMinSpeed), up to SlamMaxRadius.
	-- Walking speed (18) or slower gives 7.2; a full slide (40) or a fast wall kick gives 12.
	SlamRadius = 7.2,
	SlamRadiusPerSpeed = 0.216,
	SlamRadiusMinSpeed = 18,
	SlamMaxRadius = 12,
	SlamHeight = 10, -- above a plain jump's apex (~9.1 studs at 0.7x gravity): jumping doesn't dodge it
	SlamLift = 28,
	SlamForward = 14,
	SlamLiftTime = 0.3,
	SlamParryStun = 0.9,
	SlamWhiffRecovery = 1.0,
	SlamCooldown = 2.5,
	-- The descent: SlamDropTime before impact the attacker is driven straight down, fast enough to
	-- reach the floor (plus SlamDropMargin studs) within SlamDropTime - SlamDropLatency, so a player
	-- whose client gets the order late still lands by impact. SlamJumpGrace: how soon after the server
	-- accepts a slide-jump a swing counts as airborne before the server sees the height (lag).
	SlamDropTime = 0.25,
	SlamDropLatency = 0.1,
	SlamDropMargin = 3,
	SlamJumpGrace = 0.3,
}

-- Knocked-out bodies go limp (joints become ball sockets) and are flung, then lie where they land
-- until the respawn removes them. Cosmetic: elimination itself is decided before this.
Config.Ragdoll = {
	HitFling = 42, -- studs/s away from the attacker on a hammer K.O.
	HitLift = 26, -- studs/s up on a hammer K.O.
	ExplosionFling = 38, -- studs/s outward (random direction) when the bomb goes off in your hands
	ExplosionLift = 62, -- studs/s up
	Spin = 9, -- radians/s of tumble on the torso
	JointAngle = 70, -- degrees each limb can swing from its rest pose
	TwistAngle = 35, -- degrees each limb can twist
}

-- The Skid: hold a key while moving to slide, keeping (and with a boost, raising) speed while friction
-- bleeds it off. Simulated by the owning client with Rules/MovementRules; the server gates start and end.
-- A parry (or swing or dash) ends the skid.
Config.Skid = {
	MinEntrySpeed = 10, -- studs/s of horizontal speed needed to start
	Boost = 8, -- studs/s added at the start, if SkidBoost is ready
	CarrierBoost = 4, -- entry speed added while carrying, if SkidBoost is ready
	BoostCooldown = 2.0, -- so spamming skid can't beat walking speed
	MaxSpeed = 40,
	CarrierMaxSpeed = 29, -- above the carrier's 20.7 walk, well under AntiCheat.CarrierMaxSpeed (26 until 2026-12-11)
	Friction = 7, -- studs/s per second
	EndSpeed = 13,
	MaxDuration = 2.2,
	CarrierMaxDuration = 1.5, -- seconds per ground slide while carrying
	TurnRate = math.rad(110), -- radians/s
	CarrierTurnRate = math.rad(70),
	JumpRetention = 1.0, -- fraction of horizontal speed kept at takeoff
	AirTurnRate = math.rad(40), -- radians/s while slide-airborne
	CarrierAirTurnRate = math.rad(30), -- radians/s in the air while carrying
	JumpCooldown = 0.15, -- seconds from slide start or last landing
	CarrierJumpCooldown = 0.3, -- same cooldown while carrying
	JumpLatencySlack = 0.05, -- seconds of tolerance for the server jump gate
	LandWindow = 0.25, -- seconds after touchdown to resume the slide
	JumpWhooshVolume = 0.06, -- times the Dash volume (0.35): about 0.02, just above the slide scrape
	ChainPitchStep = 0.06, -- the chain ding plays this much higher per chained landing...
	ChainPitchMaxLinks = 6, -- ...up to this many links
	JumpWhooshStart = 0.1, -- seconds into the Dash whoosh where the slide-jump sound starts (near its peak; it swells for 0.14 s)
	LandBoost = 4, -- speed added on a continued landing, independent of BoostCooldown
	CarrierLandBoost = 2, -- landing speed bonus while carrying
	MaxAirTime = 2.0, -- minimum remaining server skid lifetime at takeoff
	AirborneHeight = 1.5, -- height above standing before the server counts the skid as airborne
	TurnSpeedLoss = 0.3, -- fraction of speed lost per 90 degrees turned
	Cooldown = 0.35, -- after a skid ends
	CarrierCanSkid = true,
	ServerGrace = 0.25, -- the server's own expiry runs this long past MaxDuration, to absorb latency
}

-- Wall kick (2026-12-04): press jump again in the air next to any wall and you kick off it. No new
-- input. The kick comes from your speed (MovementRules.wallKick): BaseSpeed + SpeedScale x incoming
-- horizontal speed, capped at MaxSpeed (carrier: its own, weaker numbers), plus an upward pop. You
-- keep AlongKeep of your speed along the wall and are pushed off at least MinPushFraction of it.
-- One kick per airtime (landing rearms it). It ends a skid. A swing in the air after a kick is the
-- slam; parry and dash wait for the landing.
Config.WallKick = {
	BaseSpeed = 16,
	SpeedScale = 0.6,
	MaxSpeed = 40, -- studs/s horizontal out: a full slide comes back out at full speed (anti-cheat cap 110)
	CarrierBaseSpeed = 12,
	CarrierSpeedScale = 0.35,
	CarrierMaxSpeed = 29, -- above the carrier's 20.7 walk, under AntiCheat.CarrierMaxSpeed 40 (22 until 2026-12-11)
	UpSpeed = 30, -- studs/s upward pop (+ UpScale x incoming speed)
	UpScale = 0.15,
	MaxUp = 36,
	CarrierUpSpeed = 26,
	CarrierMaxUp = 28,
	AlongKeep = 0.85,
	MinPushFraction = 0.55,
	MaxAwayFraction = 0.3, -- moving away from the wall faster than this fraction of your speed: no kick
	-- Client
	Reach = 2.6, -- studs from the root's centre to the wall
	MinAirTime = 0.1, -- seconds after leaving the ground before a jump press can kick (the takeoff press doesn't)
	Buffer = 0.12, -- a press up to this long before reaching a wall still kicks
	HoldTime = 0.3, -- seconds the push off the wall is held straight, before any steering
	-- After HoldTime the kick's speed is carried until you land (the Humanoid's own air control would
	-- snap you to walking speed): MovementRules.kickAirStep bleeds AirDrag studs/s per second (never
	-- under WalkSpeed) and steers toward the stick at AirTurnRate, but only within AirSteerAngle of
	-- the motion (still holding into the wall doesn't brake you or turn you back).
	AirTurnRate = math.rad(120),
	CarrierAirTurnRate = math.rad(90),
	AirDrag = 4,
	AirSteerAngle = math.rad(110),
	-- On landing the carried speed eases down to walking speed over LandBlend seconds instead of stopping.
	LandBlend = 0.18,
	PoseTime = 0.45, -- the kick-off pose
	-- Server
	Cooldown = 0.35,
	ServerReach = 4, -- studs of wall distance accepted, plus the lag allowance below
	LagComp = 0.3, -- seconds of server-seen horizontal speed added to ServerReach (the server's view lags)
	AirTime = 1.5, -- seconds after a kick it counts as airborne (slam allowed, parry and dash not) until it lands
	JumpGrace = 0.3, -- like Combat.SlamJumpGrace: right after a kick, airborne even before the server sees height
}

-- Cosmetic slide pose while skidding (client-only, every skidding character). Angles pitch the
-- joint about its X axis; positive swings a leg forward. HipDrop lowers our own Humanoid.HipHeight,
-- which really drops the body (and the carried bomb); the legs fold to keep the feet on the floor.
Config.SkidPose = {
	HipDrop = 0.8, -- studs
	LeanBack = math.rad(18), -- hips and upper body lean back into the slide
	LeadHip = math.rad(58), -- right leg straight out in front
	LeadKnee = 0,
	TrailHip = math.rad(75), -- left leg folded under
	TrailKnee = math.rad(-145), -- shin folded back under the thigh, foot just off the floor
	BlendTime = 0.12, -- seconds to drop into or rise out of the slide
	-- The legs fold with the body's real drop, reaching the full fold at this fraction of HipDrop,
	-- so while the body is still dropping or rising they are folded a little early (feet up, not in the floor).
	LegLead = 0.6,
}

Config.AntiCheat = {
	MaxSpeed = 110, -- studs/s; above dash+knockback speeds with margin
	-- The carrier can't dash, so its cap is far lower (legit max ~29, its slide and wall-kick caps); above it the bomb drops.
	CarrierMaxSpeed = 40,
	-- Per-frame carrier check (stops a teleport into a goal between samples): a move may not exceed
	-- CarrierMaxSpeed over the time since the last move, capped at CarrierFrameMaxGap, plus this tolerance.
	CarrierFrameTolerance = 2, -- studs
	-- Seconds. 0.5 (max single jump ~22 studs) so a ~0.5 s network hitch on a skidding carrier
	-- (29 studs/s) doesn't drop the bomb; a teleport into a goal from midfield still does.
	CarrierFrameMaxGap = 0.5,
	ImpulseGrace = 0.5, -- bounded time for replication and momentum after forced velocity
	ImpulseSlack = 8, -- studs/s of room for a launch pad's throw: positions arrive in bursts, and it throws the carrier at exactly its cap
	SampleInterval = 0.25,
	StrikesToFlag = 3,
}

Config.RateLimit = {
	-- remote name -> max calls per second
	Combat_Swing = 6,
	Combat_Parry = 4,
	Combat_Dash = 3,
	Move_Skid = 16, -- start, release, jump and land share this limit
	Move_WallKick = 6,
	Lobby_Vote = 4,
	Lobby_Afk = 2,
	Lobby_Practice = 2,
	Tutorial_Answer = 4,
	Shop_Try = 2,
	Progress_Request = 4,
	Case_Open = 3,
	Progress_Claim = 2,
	Progress_Settings = 5,
	Admin_Request = 4, -- the panel and the chat commands together
	Default = 10,
}

-- Admin commands and the admin panel (server/Admin, Rules/AdminRules, client/AdminUi; docs/systems/admin.md).
-- Clients can read this file but not change the server's copy.
Config.Admin = {
	Owners = { [202186284] = true }, -- user ids with every right. Admins are added in the game with /admin <player id>.
	Store = "BR_Admin_v1", -- data store: keys "admins" and "log"
	Topic = "BR_Admin", -- MessagingService: tells running servers to read the list again
	AlertTopic = "BR_Alert", -- MessagingService: the owner's announcements to every server
	Refresh = 60, -- seconds between checks of the list, in case a message is missed
	StaleAfter = 600, -- seconds without a good read until only the owner counts as an admin
	MaxAdmins = 50,
	MaxBanDays = 3650,
	MaxCoins = 100000, -- in one gift
	-- What one admin (not the owner) can do in one server. Remove: kicks and bans together.
	Budgets = {
		Remove = { Most = 10, Seconds = 600 },
		Coins = { Most = 250000, Seconds = 3600 },
		Items = { Most = 40, Seconds = 3600 },
	},
	-- The last one is used when none is picked. text completes "You're banned for ...".
	Reasons = {
		{ id = "cheating", label = "Cheating", text = "cheating" },
		{ id = "harassment", label = "Harassment", text = "harassing other players" },
		{ id = "chat", label = "Bad chat", text = "breaking the chat rules" },
		{ id = "other", label = "Other", text = "breaking the game's rules" },
	},
	BanDays = { 1, 7, 30 }, -- the panel's choices, next to "for good"
	CoinGifts = { 100, 500, 1000, 5000, 10000 }, -- the panel's quick amounts
	AnnounceMax = 100, -- characters
	AnnounceEvery = 60, -- seconds between one admin's announcements (Roblox's rule for player-written text)
	AnnounceHold = 8, -- seconds on screen (client/AlertUi)
	LogKeep = 100, -- actions kept
	LogFlush = 10, -- seconds between saves of the log
}

Config.Bots = {
	SkidMinDistance = 18,
	SkidMaxTurn = math.rad(30),
	SkidChance = 0.35,
	-- Human-like bots (2026-12-03). Each bot rolls a skill at spawn (0 clumsy .. 1 sharp); a pair
	-- { skill 0, skill 1 } below is interpolated by it (BotRules.bySkill).
	Skill = { 0.2, 0.85 },
	ThinkInterval = { 0.15, 0.3 }, -- seconds between decisions, random each time (no robotic rhythm)
	-- Reaction time to something seen (a wind-up, a target in reach, a parried attacker): around a
	-- mean that slides from ReactionSlow (skill 0) to ReactionFast (skill 1), +/- ReactionSpread (a
	-- standard deviation), clamped. Human visual reactions are ~0.2-0.3 s, so slow bots are often too
	-- late for a 0.35 s hammer wind-up, and nobody reacts to a 0.15 s Bomb Bash.
	ReactionSlow = 0.36,
	ReactionFast = 0.24,
	ReactionSpread = 0.05,
	ReactionMin = 0.17,
	ReactionMax = 0.6,
	-- Defence: when an enemy within Combat.SwingRange + DefendRangeMargin starts a wind-up aimed at
	-- the bot, it may miss it entirely (LapseChance); otherwise after its reaction it parries with
	-- ParryChance, else dodges sideways with DodgeChance (the wrong way with WrongDodgeChance), else
	-- does nothing. ParryChance, DodgeChance and CounterChance are for a skill-1 bot; a skill-0 bot
	-- uses LowSkillFactor of them.
	LapseChance = { 0.3, 0.08 },
	ParryChance = 0.75,
	DodgeChance = 0.6,
	WrongDodgeChance = { 0.3, 0.08 },
	LowSkillFactor = 0.5,
	DefendRangeMargin = 2,
	-- Guessing: with an enemy close and facing it, a bot sometimes parries before any wind-up (and
	-- eats the missed-parry penalty), at this rate per second.
	PanicParryRate = { 0.35, 0.06 },
	-- Testing knob: each think tick with an enemy within Combat.SwingRange + DefendRangeMargin and
	-- parry ready, parry blindly with this chance (0 = never).
	ParrySpamChance = 0,
	-- After its parry blocks a swing, a bot counter-swings at the attacker (after a reaction) with this chance.
	CounterChance = 0.8,
	-- Attacking mistakes: swing aim off by a normal error with this standard deviation (radians), and
	-- reach misjudged by this standard deviation (studs; too long means a whiff).
	AimError = { math.rad(16), math.rad(4) },
	RangeError = { 1.6, 0.4 },
	-- Movement: paths wander sideways (WanderRadius, re-picked every WanderInterval, only when the
	-- target is further than WanderMinDistance); near an enemy that isn't the target, bots weave
	-- sideways (StrafeAmplitude, switching direction every StrafeSwitch); they hop now and then while
	-- moving (JumpChance per decision); hunters dash at an enemy carrier ChaseDash studs away
	-- (ChaseDashChance per decision, skill-scaled).
	WanderRadius = 5,
	WanderInterval = { 0.8, 2 },
	WanderMinDistance = 12,
	StrafeRange = 12,
	StrafeAmplitude = 4,
	StrafeSwitch = { 0.35, 1.1 },
	JumpChance = 0.04,
	-- Steering (2026-12-12, Bots.steer): bots turn toward where they're going at a limited rate
	-- (rad/s, skill 0..1, +/-15% per bot) like a mouse or stick turn, so paths curve and overshoot
	-- instead of snapping straight. A new goal more than HesitateTurn away from the last one costs a
	-- beat (with HesitateChance, for reaction time x HesitateScale); DoubtChance per decision, a
	-- short stop (Doubt seconds). They stop within ArriveDistance of the spot.
	TurnRate = { math.rad(200), math.rad(420) },
	HesitateTurn = math.rad(100),
	HesitateChance = { 0.7, 0.35 },
	HesitateScale = 1,
	DoubtChance = 0.008,
	Doubt = { 0.15, 0.4 },
	ArriveDistance = 1.5,
	SnapDistance = 7, -- closer than this, steer straight at the spot (no circling a goal ring)
	SwayAngle = math.rad(9), -- the heading sways this far either side of the way to go...
	SwayPeriod = { 1.1, 2.3 }, -- ...over this many seconds (per bot)...
	SwayMinDistance = 8, -- ...except this close to the spot (a goal ring is small)
	ChaseDash = { 15.5, 24 }, -- just past Bots.SwingRange: inside it they swing instead ({ 9, 15 } at 8-stud reach, { 14, 22 } at 16)
	ChaseDashChance = 0.2,
	SwingRange = 14.5, -- attack: swing at an enemy this close (about 0.8x Combat.SwingRange; 6.5 at 8, 13 at 16)...
	AttackAngle = math.rad(60), -- ...and within this angle of the bot's facing
	BashRange = 6, -- a carrying bot bashes an enemy this close...
	BashAngle = math.rad(55), -- ...and within this angle of its facing
	-- Roles in team modes (2026-12-15; BotRules.roles): each team's bots split into one defender, one
	-- support and attackers, dealt again at every kick-off. The defender waits GuardDistance studs in
	-- front of its own goal, toward the bomb, and leaves that post only for an enemy or a free bomb
	-- within EngageRadius of the goal. Support follows SupportDistance behind the play, takes a free
	-- bomb within SupportGrab studs, and cuts an enemy carrier off InterceptLead studs ahead of it.
	Roles = true,
	GuardDistance = 20,
	EngageRadius = 48,
	GuardPatience = 5, -- seconds the bomb lies free before the guard goes for it too
	GuardChase = 1.5, -- times SwingRange: how close an intruder must be for the guard to step up
	SupportDistance = 16,
	SupportGrab = 14,
	SupportArrive = 3, -- studs from its spot: there, and the bomb still free, it goes for the bomb
	InterceptLead = 18,
	-- Nothing a player sees says who is a bot: names like players', and a level on the name tag. Shuffled per server;
	-- one that a player or another bot there has is skipped (BotRules.pickName).
	Names = {
		"milo", "Zephyrr", "Luxie", "kairo", "notjonah", "Rvnn", "hazelnutt", "Theo", "itsmaya", "Blinkk", "coco", "Devonte",
		"skyler_", "Nico", "Juniper", "xander", "Ellie", "tofuu", "Marcus", "ivyy", "Finn", "pixiedust", "Omar", "lunaa",
		"Jaxon", "waffle", "Priya", "Dante", "mossy", "Leo", "Amara", "sushii", "Quinn", "Rhys", "Zuri", "peachyy",
		"Axel", "Noor", "Toby", "vexx", "Camila", "oreo", "Kenji", "Sage", "bubbles", "Elio", "Nova", "Reece",
	},
	Level = { 1, 24 }, -- low ones are likelier (BotRules.level); a name keeps its level for as long as the server runs
}

-- Practice room (lobby portal): one goal, a bomb and a training dummy. No fuse, no match rules.
Config.Practice = {
	RoomLength = 120, -- studs along X (goal at the -X end, exit portal at +X)
	RoomWidth = 70, -- studs along Z
	DummyRespawn = 2, -- seconds the dummy stays down after a K.O.
	DummySwings = false, -- initial sparring state
	SparringSwitchSize = Vector3.new(2, 3, 2),
	SparringSwitchOffset = Vector3.new(0, -1.5, 5), -- from the dummy's spawn
	SparringPromptHoldDuration = 0,
	SparringPromptDistance = 8,
	SparringLabelSize = UDim2.fromOffset(120, 24),
	SparringLabelOffset = Vector3.new(0, 4, 0),
	DummySwingInterval = 2.5, -- seconds between its swings, +/- DummySwingJitter
	DummySwingJitter = 0.5,
	ScoreResetDelay = 1.5, -- seconds after a goal before the bomb is back at its spot
	PlayerResetDelay = 1, -- seconds after the dummy K.O.s you before you're back at the spawn
	JoinCooldown = 1, -- seconds a player can't re-enter right after joining or leaving
}

-- The optional tutorial (server/Tutorial, Rules/TutorialRules, client/Tutorial, client/TutorialOffer;
-- docs/systems/tutorial.md). A new player is asked once, in the lobby. Yes: a private lane, one thing to do at a time,
-- with a locked door until it's done, and Progress.TutorialCoins at the end. Distances along the lane are studs from
-- the spawn.
Config.Tutorial = {
	Enabled = true,
	Force = false, -- playtest switch: everyone is asked (and can be paid), every time they join
	OfferTime = 30, -- seconds the popup waits for an answer (and before that, to be shown), out of matches; then it closes, as if skipped
	DecideWithin = 5, -- seconds a joining player is kept out of matches while their profile loads
	BodyDelay = 0.5, -- seconds a new body needs before it can be moved to the lane
	MaxTime = 170, -- seconds: then it's off to the lobby anyway, unpaid...
	StuckTime = 20, -- ...unless they finished a step this recently
	HelpAfter = 15, -- seconds at the hurdle or the slide before the lane lets them by
	ClearAfter = 1, -- seconds before a blocked or bashed enemy vanishes
	NoShow = 8, -- seconds to wait for an enemy whose body failed to build
	DoneTime = 4, -- the celebration before the lobby
	Origin = Vector3.new(0, 0, 1000), -- the first lane's spawn; the next ones stand Spacing further along X
	Spacing = 60,
	HalfWidth = 12,
	Height = 18,
	Lamps = 7,
	DoorTime = 0.5, -- seconds a door takes to sink
	From = -9, -- the end walls
	To = 269,
	Walk = 22, -- where the first arrow stands
	Hurdle = 42,
	HurdleHeight = 3, -- a plain jump clears about 9
	HurdleDepth = 1.5,
	SlideFrom = 50, -- the painted strip
	SlideTo = 70,
	DashTo = 186, -- where the dash ends
	Bomb = 200,
	Goal = 260,
	Enemies = { swing = 98, parry = 136, dash = 172, bash = 225 }, -- by the step each is for
	Doors = { walk = 30, slide = 76, swing = 106, parry = 144, grab = 212, bash = 234 }, -- by the step that opens each
	Starts = { walk = 0, jump = 33, slide = 46, swing = 80, parry = 110, dash = 148, grab = 189 }, -- where a new body starts again
	-- How near an enemy gets before its step's button lights up. All are inside what the real swing and bash reach.
	SwingReach = 15,
	BashReach = 9,
	AttackAt = 8, -- the parry enemy walks up to here and swings
	DashAt = 11, -- studs short of the dash enemy where it swings
	EnemySpeed = 13,
	ParryMargin = 0.3, -- seconds a block or a dodge outlasts the swing it answers
}

-- How the tutorial points and cheers (client/Tutorial, client/TutorialGuide). Studs, seconds and pixels.
Config.TutorialGuide = {
	Color = Color3.fromRGB(80, 200, 40), -- "go": as Neon it burns up to the palette's green (that one burns out to yellow)
	ArrowWidth = 3,
	ArrowNear = 13, -- studs from an enemy at which its arrow goes: the glow and the button say the rest
	OverEnemy = 7, -- the arrow's tip above the floor
	OverSpot = 4.5,
	Bounce = 1.4,
	PulseRate = 6, -- radians/s
	DropTime = 0.35, -- a new arrow falls into place from DropHeight up
	DropHeight = 10,
	SpotSize = 7,
	ColumnHeight = 9,
	Chevrons = 9,
	ChevronGap = 4,
	ChevronSpeed = 9, -- studs/s toward the target
	ChevronStart = 4, -- studs ahead of you...
	ChevronStop = 2.5, -- ...to this short of the target
	CheerTime = 1.1,
	OfferPop = 0.3, -- the popup's way in
	DoneAfter = 1.3, -- seconds after the goal, once the GOAL! sweep is by, for the last words
	Confetti = 14,
	FreezeIn = 0.25,
	FreezeOut = 0.2,
	TurnOver = 20, -- degrees off the enemy before the camera is turned to it
	TurnTime = 0.25,
	TapRate = 1.6, -- presses a second the drawn key makes
	HoldRate = 0.5,
}

Config.Camera = {
	-- Over-the-shoulder camera, always on (no toggle): the character faces where the camera looks
	-- and the mouse is locked to the screen centre. Touch-only devices keep the default camera.
	ShoulderOffset = Vector3.new(2.25, 0.75, 0), -- right and up from the character, so it sits left of the crosshair
	Distance = 10, -- fixed zoom in studs (Roblox's default is 12.5); scroll zoom is disabled
	FieldOfView = 70, -- vertical degrees
	SkidZoomOut = 3, -- studs the camera pulls back while skidding (eased; plus a small FOV push)
	-- First person (2026-12-11 trial): the camera sits in the head, your body is hidden and a
	-- viewmodel hammer is drawn instead (client/ViewModel). The default; Settings > View switches.
	FirstPerson = true,
	FirstPersonDistance = 0.5, -- studs (Roblox treats under ~1 as first person and hides your body)
	-- When the server puts you on a spawn, the camera turns the way your body was placed: towards the middle.
	FaceWindow = 2, -- seconds after a kick-off, goal reset or new body in which that can happen
	FaceJump = 6, -- studs moved in one frame that only a server placement explains
	FaceGap = 0.4, -- seconds allowed between being placed and the news of it arriving
	FaceFrames = 2, -- frames the turn is held before Roblox's camera takes over again
	FacePitch = -8, -- degrees: a little down, so the floor and the goal are both in view
}

-- The first-person hammer (client/ViewModel): purely visual, gameplay is unchanged.
-- Poses are the butt and top of the shaft in camera space (x right, y up, -z forward), in studs.
Config.ViewModel = {
	ShaftLength = 7,
	AccentColor = Color3.fromRGB(255, 210, 63), -- glowing strips, panels and rings (warm yellow)
	Poses = {
		Idle = { b = Vector3.new(-3.55, -1.7, -2.1), t = Vector3.new(3.0, 0.6, -2.0) }, -- bottom-left corner to top right, below the crosshair, head peeking top right
		Dip = { b = Vector3.new(-3.6, -2.6, -2.0), t = Vector3.new(3.0, -0.4, -2.2) }, -- dips toward the bottom before the lift
		Raised = { b = Vector3.new(1.85, 0.55, -2.6), t = Vector3.new(3.3, 4.8, 2.9) }, -- wound up over the right shoulder: fist and forearm top right
		Strike = { b = Vector3.new(0.35, -2.6, 0.6), t = Vector3.new(0.05, -0.8, -6.2) }, -- shaft upright from the bottom, head slammed onto the crosshair
	},
	-- The art-sprint hammer (Config.Art) in first person, with its own poses (same meaning as Poses):
	-- held two-handed on the diagonal, the head pushed out past the top-right corner.
	ArtScale = 1,
	-- The art gauntlets on the shaft (Config.Art.Gauntlets): the right hand at the upper grip, the
	-- left at the lower, each turned about the shaft by GauntletRoll (radians, from the gear doc's
	-- first-person registration) and a half turn (the import faces the forearm away from the camera).
	GauntletRoll = { GripR = 1.07, GripL = 0.59 },
	-- Where the shaft runs through each fist, in the gauntlet's import frame (studs from its pivot;
	-- the shaft is parallel to its Y axis). Fitted by eye in first person, 2026-12-13.
	GauntletGrip = { GripR = Vector3.new(0.13, 0, -0.254), GripL = Vector3.new(-0.171, 0, -0.204) },
	ArtPoses = {
		Idle = { b = Vector3.new(-2.4, -1.76, -2.09), t = Vector3.new(3.6, 0.35, -2.0) }, -- two-handed diagonal, the head mostly off the top-right corner
		Dip = { b = Vector3.new(-2.4, -2.56, -2.0), t = Vector3.new(3.6, -0.45, -1.9) },
		Raised = { b = Vector3.new(2.4, 0.9, -2.4), t = Vector3.new(3.85, 5.15, 3.1) }, -- over the right shoulder
		Strike = { b = Vector3.new(0.25, -2.35, -1.15), t = Vector3.new(-0.1, 1.15, -7.2) }, -- head onto the crosshair, far enough off that the fists stay small
	},
	-- Swing timing. The downstroke always ends on the server's resolve (Swing.StrikeTime 0.35, or
	-- SlamStrikeTime for a slam); these shape the rest.
	DipTime = 0.05, -- the shaft dips before the lift
	RaisedHold = 0.04, -- a beat overhead before the chop (a slam holds longer: its strike is later)
	StrikeTime = 0.07, -- the downstroke itself
	ImpactHold = 0.25, -- planted upright after the hit
	RecoveryTime = 0.5, -- sweeps back to the idle diagonal
	-- Impact effects (your own screen).
	-- Toned down 2026-12-13: indoors the floors are bright, and a low threshold bloomed the whole
	-- screen white on every hit (worst swinging at the practice dummy). Now only neon and the
	-- shockwave bloom.
	FlashBloom = 0.45, -- Lighting bloom intensity at the peak
	FlashThreshold = 1.3, -- only things brighter than this bloom (neon, the shockwave)
	FlashSize = 24,
	FlashBrightness = 0.06, -- colour-correction brightness at the peak (white-blue tint)
	FlashHold = 0.1,
	FlashFade = 0.2,
	TintStrength = 0.45, -- red-orange glow at the bottom of the screen (0 opaque, 1 clear)
	TintFade = 0.3,
	BlastDistance = 6, -- studs ahead when the crosshair points at nothing in reach
	BlastRadius = 7, -- shockwave size, studs
	Sparks = 40,
	Streaks = 24,
	ShakeDegrees = 1.6,
	ShakeTime = 0.25,
	-- Sway.
	IdleRate = 1.3, -- radians/s of the slow idle bob
	IdleAmount = 0.03, -- studs
	WalkBob = 0.09, -- studs at walking speed
	WalkBobRate = 9, -- radians/s at walking speed
	TurnLagReturn = 10, -- how fast turn lag settles (per second)
	TurnLagMax = math.rad(6),
	LookDownLift = 0.9, -- studs the hammer rises when you look straight down (more shaft and fists in view)
	LookDownCloser = 0.6,
	FlairTilt = 0.9, -- how much of a hammer's own swing tilt (HammerSkins.Flair) shows in first person
	ArtLookDownLift = 0.3, -- the art hammer rises less: its idle shaft crosses the crosshair above ~0.6
}

-- Carrying the bomb: purely visual (client), on top of the bomb rules above (pickup by touch,
-- Bomb Bash, drops, goals). The bomb's look in the world, the carrier's colour and head marker, and
-- the first-person carry view (client/CarryView, client/BombVisuals). Sizes in studs, times in s.
Config.Carry = {
	CarrierColor = Color3.fromRGB(255, 140, 0), -- drop sparks, and the first-person arms without a side
	DrawWithin = 320, -- studs from the camera: a bomb in your match or practice room further off isn't drawn
	DrawWithinIdle = 110, -- the same for a bomb you aren't playing with (seen from the lobby)
	EmblemImage = "", -- your emblem ("rbxassetid://..."); "" draws the built-in one (EmblemText in a ring)
	EmblemText = "B",
	EmblemColor = Color3.fromRGB(255, 221, 0), -- bright yellow
	BandColor = Color3.fromRGB(196, 156, 72), -- brass rim round the bomb
	Reflectance = 0, -- the shell is near-black Metal: glossy highlights (reflectance shows the sky, pale blue)
	-- On the ground: a glowing gold ring (spinning, pulsing) and a beam of light, and a label.
	RingDiameter = 6,
	RingSpin = 0.8, -- radians/s
	RingPulseRate = 3, -- radians/s
	BeamHeight = 40,
	BeamWidth = 2.2,
	-- The drop: the bomb pops out of the carrier's hands and bounces to where it lands.
	DropPopTime = 0.45,
	DropPopHeight = 3,
	-- First person: the ball low and to the right, all of it on screen. Positions are in screen heights
	-- from the screen centre, so wide screens don't push it far off-axis where perspective swells it
	-- (2026-12-12; until then 0.22 / 0.18 from the bottom-right corner at depth 2.6, which cut most of
	-- the art bomb off).
	BallDiameter = 1.9,
	BallDepth = 3.2, -- studs in front of the camera
	BallFromCentre = 0.56, -- right of centre (clear of the fuse bar; fits 16:9 and wider)
	BallBelowCentre = 0.17,
	-- The art cradle gauntlet under the ball (Config.Art.Gauntlets.Cradle): the ball's centre from the
	-- wrist, for a 1.9-stud ball (scaled to BallDiameter), with the wrist turned by CradleTurn
	-- (radians about X then Y, camera axes), from the gear doc's first-person registration.
	CradleTarget = Vector3.new(0.398, 0.924, -0.485),
	CradleTurn = Vector2.new(-0.39, 0.73),
	-- Pickup: the hammer drops out of the bottom, a beat of empty view, the ball rises in (and the
	-- reverse when you lose it).
	WeaponOutTime = 0.15,
	EmptyTime = 0.1,
	BallInTime = 0.15,
	BallInOvershoot = 1.8, -- ease-out-back strength (0 = no overshoot)
	-- Sway (heavier and bouncier than the hammer's).
	CarryBobAmount = 0.13, -- studs up/down per step at walking speed
	CarrySwayAmount = 0.05, -- studs sideways
	CarryBobRate = 8, -- radians/s at walking speed
	CarryRoll = 0.05, -- radians the ball rolls in the hand with each step
	TurnLag = 1.2, -- times the hammer's turn lag
	-- The Bomb Bash in first person (the rules are Config.Bash): the ball pulls back, then rams forward
	-- at the crosshair landing on the server's resolve (Bash.Windup), holds, and drops back.
	ShoveRaise = 0.06,
	ShoveHold = 0.2,
	ShoveRecover = 0.25,
	LockOnTime = 0.3, -- the ring that tightens round the target in reach
	ImpactRings = 3,
	ImpactSparks = 30,
	ImpactShake = 1.2, -- degrees
	-- The bomb's own light on the foot of the screen: a flash on pickup, then a low warm glow that grows
	-- as the fuse burns down (2026-12-21; it was an orange haze round all four edges).
	GlowPeak = 0.45, -- transparency at the very edge: at the pickup flash (0 opaque, 1 none)
	GlowCarry = 0.86, -- on a full fuse
	GlowLow = 0.6, -- on the last of it
	GlowSettle = 0.6, -- seconds from the flash to the carry glow
	GlowHeight = 0.16, -- of the screen height
}

-- The art-sprint models (art/, docs/ART_SPRINT_REPORT.md), uploaded as Model assets and loaded at
-- server start (server/ArtAssets): the hammer every character holds and the first-person hammer,
-- the bomb's look, and the goals. Purely visual; false (or a failed load) keeps the code-built looks.
Config.Art = {
	Enabled = true,
	FloorMaterial = "ArenaDeck", -- the floors' MaterialVariant in MaterialService (default.project.json; art/scripts/arena_floor.py)
	ImportScale = 0.01, -- the FBX files import 100x too big (1 Blender unit read as 1 cm)
	BombId = 119743943739002, -- v3 "Slowburn" (2026-12-21, art/scripts/bomb_v3.py); v2 was 118199499826886
	GuardId = 125733937982616, -- the carrier's shield (2026-12-21, art/scripts/blast_guard.py); 0 uses plain slabs
	HammerId = 108258368970977, -- the orange one; team colours are painted on at use
	GoalId = 119103228089827, -- the orange one
	BarricadeId = 84182550719866, -- art/scripts/barricade.py, built for Abilities.barricade Width 22, Height 8, Sunk 2 (14x6 was 90320826105258); 0 keeps the plain block
	HammerCoreBreakerId = 120759471832012, -- v2, art/scripts/hammer_v2_more.py (v1 was 113749389467344); 0 uses the standard hammer
	HammerExtrasId = 82760580918609, -- Sky Fold's paper bird (art/scripts/hammer_v2_game.py)
	-- BR_Hammer_<key>.fbx, or art/exports/hammer/v2/<key>.glb for the last six (moving parts: shared/HammerRigs).
	HammerIds = {
		rivet = 135907370187745,
		dogbone = 71090018317846,
		ladle = 88551802492561,
		stopper = 99466682276658,
		hotdog = 88858461891333,
		melon = 120214737128110,
		sucker = 88575227729430,
		topiary = 128245819983477,
		floodlight = 85302998316250,
		piepress = 140070250736354,
		coil = 130782298789788,
		sundial = 128191061965518,
		sprout = 125027787517992,
		sonar = 136019247268254,
		binary = 122826696499317,
		kiln = 117282365549528,
		prism = 77092308338833,
		tempest = 88417554197647,
		skipper = 76889319229041,
		victorylap = 140123706486019,
	},
	-- Arena decor (art/scripts/presses.py and foundry_export.py), one Model per Blender
	-- collection. Size and Centre are each model's bounds in studs, relative to the pitch origin (from the
	-- export log): the importer shrinks big models to fit its 2048-stud part limit, so the loader scales
	-- by Size instead of ImportScale. Display only; if any piece fails, the code-built dressing stays.
	Presses = { -- bounds from art/scripts/presses.py. Populate all four IDs together.
		{ name = "Beds", id = 101558485047204, size = Vector3.new(96.024, 8.061, 68.226), centre = Vector3.new(0, 4.0305, 0) }, -- 2026-12-23: every map model with its flush faces separated (art/scripts/unfight.py)
		{ name = "Gantry", id = 76386091322106, size = Vector3.new(72, 62.56, 157), centre = Vector3.new(0, 31.28, 0) },
		{ name = "Floor", id = 89186180284734, size = Vector3.new(141.468, 0.087, 119.4), centre = Vector3.new(0, 0.0065, 0) },
		{ name = "Surround", id = 131554484982219, size = Vector3.new(186, 42.5, 162), centre = Vector3.new(0, 21.25, 0) },
	},
	Foundry = {
		-- `drop`: parts left out once placed (the deck material has its own panel joints).
		{ name = "Floor", id = 111287446483429, size = Vector3.new(170, 0.06, 128), centre = Vector3.new(0, 0.03, 0), drop = "DF_PanelSeams" },
		{ name = "Walls", id = 111843399877176, size = Vector3.new(166, 17, 184), centre = Vector3.new(0, 8.5, 0) },
		{ name = "Machinery", id = 79449470506005, size = Vector3.new(206.967, 57.5, 184.967), centre = Vector3.new(0, 28.75, 0) },
		{ name = "CrucibleCore", id = 73215401562750, size = Vector3.new(193.27, 37.093, 171.439), centre = Vector3.new(0, 40, 0) },
	},
	-- The lobby ("Follow the Fuse", the bomb workshop: art/scripts/lobby_v4.py, 2026-12-21) and the practice-room dressing (Codex's
	-- "rooftop oval"). Same fields as Foundry; size/centre relative to the lobby origin (0, 0, 250) or the
	-- practice origin (-250, 0, 250). Display only: World.dressVenues lays it over the code-built rooms, whose
	-- floors, walls, spawn, triggers and prompts stay as they are.
	Lobby = {
		{ name = "LobbyV4", id = 86282664994286, size = Vector3.new(114.45, 36.6, 74.1), centre = Vector3.new(-0.175, 18.3, 0) }, -- before its flush faces were separated: 132484964669925
	},
	Practice = {
		{ name = "Training", id = 126498190456291, -- v2 (2026-12-13, without the DASH/SPAR/SCORE words) was 85620996612092
			size = Vector3.new(131.625, 31.15, 84), centre = Vector3.new(0, 15.575, 0) },
	},
	-- The indoor halls (art/scripts/halls.py; server/Hall.luau), one model each, relative to the venue
	-- origin (Config.Halls). Lamp lenses are parts named "Hall<Name>Lamp<i>__glow_white": Hall lights them.
	Halls = {
		Rect = { name = "Rect", id = 82808742781838, size = Vector3.new(236, 124, 209.067), centre = Vector3.new(0, 60, 0) },
		Plus = { name = "Plus", id = 73738944335304, size = Vector3.new(204, 122, 204.986), centre = Vector3.new(0, 59, 0) },
		Lobby = { name = "Lobby", id = 101611849645707, size = Vector3.new(144, 44, 104), centre = Vector3.new(0, 20, 0) }, -- v3 was 110257708168302
		Practice = { name = "Practice", id = 99952268944453, size = Vector3.new(152, 56, 104.499), centre = Vector3.new(0, 26, 0) },
	},
	-- The first-person gauntlets (gear v3, orange; team colour painted on): hammer grip, left and
	-- right hands, and the right hand under the carried bomb (client ViewModel and CarryView).
	Gauntlets = { GripL = 98617470004537, GripR = 117468054866387, Cradle = 110601518391824 },
	-- The lobby's featured stand, one Blender model per build (Config.Progress.Featured.Version): Claude's
	-- art/scripts/featured_claude.py, Codex's art/scripts/featured_codex.py. Parts are named "<Piece>__<look>"
	-- (ArtAssets FOUNDRY_LOOK keys). size/centre: the model's bounds about the stand's base (the floor under
	-- it, front toward Featured.Face), as for the decor sets. turn: radians about Y (math.pi for a model whose
	-- front faced Blender -Y: the import turns it away).
	-- id 0: the build draws its code-built stand. Loaded into ReplicatedStorage.ArtAssets as `name`.
	Featured = {
		Claude = { name = "FeaturedClaude", id = 127928061958812, size = Vector3.new(21.625, 14.481, 15.5), centre = Vector3.new(0.0625, 7.2219, 0.5), turn = math.pi }, -- 1.25x the Blender size
		Codex = { name = "FeaturedCodex", id = 76636998320477, size = Vector3.new(15.85072, 13.98387, 8.105), centre = Vector3.new(0, 6.991935, -0.0525), turn = math.pi },
	},
}

-- The indoor halls (2026-12-12 evening sprint, server/Hall.luau): every venue is enclosed by walls and a
-- roof built from code, outside and above the play space. Sizes in studs from the venue origin
-- (World.build*): halfX/halfZ to the walls' inner faces, height to the eaves (the arched roof rises above
-- it; the pitches' invisible ceiling is at 92, Foundry towers ~57, lobby/practice stands ~31).
-- The look is Blender art (art/scripts/halls.py, Config.Art.Halls); the code adds the collision.
-- accents = the neon band colour on the -X, +X, -Z and +Z walls (Palette names).
Config.Halls = {
	Presses = { origin = Vector3.new(-400, 0, 0), halfX = 114, halfZ = 100, height = 96, art = "Rect", accents = { "Orange", "Blue", "CoreGold", "CoreGold" } },
	Rect = { origin = Vector3.new(0, 0, 0), halfX = 114, halfZ = 100, height = 96, accents = { "Orange", "Blue", "CoreGold", "CoreGold" } },
	Plus = { origin = Vector3.new(400, 0, 0), halfX = 98, halfZ = 98, height = 96, accents = { "Orange", "Blue", "Green", "Violet" } },
	Lobby = { origin = Vector3.new(0, 0, 250), halfX = 68, halfZ = 48, height = 40, accents = { "Violet", "CoreGold", "Orange", "Blue" }, lampLights = true },
	Practice = { origin = Vector3.new(-250, 0, 250), halfX = 72, halfZ = 48, height = 40, accents = { "Violet", "Violet", "Violet", "Violet" }, lampLights = true },
	WallThickness = 4,
	PilasterSpacing = 24, -- studs between wall columns and between roof trusses
	BandHeight = 0.32, -- the neon band, as a fraction of the hall height
}

-- The lobby's walkable room inside its hall (World.buildLobby): half sizes to the 6-high walls, and spots in
-- studs from the lobby origin. art/scripts/lobby_v4.py is drawn to these numbers: change both together.
Config.LobbyRoom = {
	HalfX = 56,
	HalfZ = 36,
	Spawn = Vector3.new(0, 0, -22),
	PracticeEntry = Vector3.new(-55, 0, -10), -- on the -X wall
}

-- Indoor lighting (World.setupLighting; the venues are inside halls, see Config.Halls). Each table's
-- keys are set as properties on Lighting and on its effects.
Config.Lighting = {
	Lighting = {
		ClockTime = 14, -- a high sun: a neutral overhead key, like the lamp rigs (no sky is visible indoors)
		GeographicLatitude = 20,
		Brightness = 1.7,
		Ambient = Color3.fromRGB(118, 122, 140),
		OutdoorAmbient = Color3.fromRGB(128, 130, 150),
		ColorShift_Top = Color3.fromRGB(255, 238, 215),
		ColorShift_Bottom = Color3.fromRGB(0, 0, 0),
		EnvironmentDiffuseScale = 0.35,
		EnvironmentSpecularScale = 0.5,
		ExposureCompensation = 0,
	},
	Atmosphere = { Density = 0.26, Offset = 0, Color = Color3.fromRGB(150, 152, 172), Decay = Color3.fromRGB(70, 74, 96), Glare = 0, Haze = 0.6 },
	Bloom = { Intensity = 0.15, Size = 16, Threshold = 2 }, -- above the lit floors: only neon blooms, faintly (2026-12-18: 0.5/24/1.2 washed the lobby out white)
	ColorCorrection = { Saturation = 0.12, Contrast = 0.12, Brightness = 0, TintColor = Color3.fromRGB(255, 250, 244) },
	-- The hall lamp rigs (Hall.luau): a SpotLight under each lamp lens where the rig is low enough
	-- to reach the floor (lobby and practice; the pitch rigs hang ~68 up, beyond a light's 60-stud
	-- range, and the floodlight pylons light those floors). No shadows.
	Lamp = { Color = Color3.fromRGB(255, 240, 220), Brightness = 1.4, Range = 50, Angle = 100 },
	-- The lobby, the practice room and their halls are toned down at server start (World.toneDown): Neon
	-- is darkened toward black, near-white Neon (saturation under NeutralSaturation) by Neutral, coloured
	-- Neon by Colour; other parts brighter than PaintAbove (HSV value) are darkened by up to Paint, more
	-- the whiter they are. The rooftop-oval art has ~12,000 square studs of white Neon and ~14,000 of
	-- warm-white paint under the lamps, which washed the lobby out white.
	ToneDown = { Neutral = 0.7, Colour = 0.4, NeutralSaturation = 0.2, PaintAbove = 0.5, Paint = 0.3 },
}

-- Low-end devices (client/Performance.luau): "low spec" turns off bloom, haze and dynamic lights and
-- thins particles, when the player's graphics quality is at or below LowQualityLevel, or for the rest
-- of the session once the frame rate stays under LowFps for SamplesToSwitch samples in a row.
Config.Performance = {
	SampleSeconds = 3,
	WarmupSeconds = 20, -- frame rate is not judged this long after joining: the world and art are still loading
	LowFps = 40,
	SamplesToSwitch = 3,
	LowQualityLevel = 3, -- of 1-10 (0 = Automatic, judged by frame rate)
	ParticleScale = 0.4,
}

-- Controls (client/Controls.luau): the on-screen key names per input device (UserInputService.
-- PreferredInput), and the gamepad buttons for the menus. Gameplay bindings are in client/Input.luau
-- (swing R2, parry L2, dash X, skid B, jump A; slam = swing in the air, bash = swing while carrying).
Config.Settings = {
	Defaults = { music = 1, volume = 1, shake = true, hints = true, firstPerson = Config.Camera.FirstPerson },
	Binds = {
		Swing = "MouseButton1", Parry = "F", ParryAlt = "MouseButton2", Dash = "Q",
		Skid = "LeftControl", SkidAlt = "C", Menu = "M", Prompt = "E", VoteCursor = "LeftAlt",
	},
	KeyLength = 12,
	KeyboardOnly = { Prompt = true, VoteCursor = true },
	-- Explicitly exclude movement, zoom, chat, capture, backpack and system keys.
	Keys = {
		"B", "C", "E", "F", "G", "H", "J", "K", "L", "M", "N", "P", "Q", "R", "T", "U", "V", "X", "Y", "Z",
		"LeftControl", "LeftAlt", "MouseButton1", "MouseButton2", "MouseButton3",
	},
	Debounce = 0.35,
	PadStep = 0.05,
	PadPress = 0.65,
	PadRelease = 0.3,
	ConfirmSeconds = 4,
}

-- UI on a TV (consoles: GuiService.ViewportDisplaySize Large), seen from across the room.
Config.Screens = {
	TvScale = 1.3, -- menus, panels, HUD and top bar, over their size at a desk
	TvTopBar = 1.5, -- the top bar's icons: as much as Roblox enlarges its own there
	TvEdge = 0.035, -- share of the width kept clear at each side: many TVs crop it
}

-- The action buttons on touch screens (client/TouchControls). Sizes and places are for a phone, whose jump button is
-- 70 px: x and y run from the jump button's centre (left and up are negative). Tablets scale them up.
Config.Touch = {
	Buttons = {
		Swing = { size = 86, x = -94, y = -8 },
		Dash = { size = 62, x = 3, y = -78 },
		Parry = { size = 62, x = -64, y = -92 },
		Skid = { size = 62, x = -180, y = 6 },
	} :: { [string]: { size: number, x: number, y: number } },
	MaxScale = 1.35, -- on tablets
	Margin = 4, -- pixels kept from the screen's edge
	SeeThrough = 0.12,
	PressDip = 0.1, -- how far a pressed button shrinks
	PressTime = 0.12,
}

-- Vibration on phones and gamepads (client/Haptics): { milliseconds, strength 0-1 } points of each wave.
Config.Haptics = {
	Gap = 0.08, -- seconds between two effects at least
	BlastRange = 45, -- studs from an explosion that you still feel
	Kinds = {
		Hit = { { 0, 0.9 }, { 60, 0.7 }, { 130, 0 } },
		KnockedOut = { { 0, 1 }, { 180, 0.8 }, { 420, 0 } },
		Parry = { { 0, 0.7 }, { 40, 0.2 }, { 70, 0.8 }, { 140, 0 } },
		Shield = { { 0, 1 }, { 90, 0.4 }, { 200, 0 } },
		Goal = { { 0, 0.5 }, { 120, 0.2 }, { 200, 0.8 }, { 450, 0 } },
		Blast = { { 0, 1 }, { 150, 0.6 }, { 500, 0 } },
	} :: { [string]: { { number } } },
}

Config.Controls = {
	Labels = {
		Swing = { Gamepad = "R2", Touch = "SWING" },
		Parry = { Gamepad = "L2", Touch = "PARRY" },
		Dash = { Gamepad = "X", Touch = "DASH" },
		Skid = { Gamepad = "B", Touch = "SKID" },
		Jump = { KeyboardAndMouse = "Space", Gamepad = "A", Touch = "JUMP" },
		Menu = { Gamepad = "Y", Touch = "MENU" },
		Prompt = { Gamepad = "L1", Touch = "TAP" },
	},
	MenuGamepad = Enum.KeyCode.ButtonY, -- opens/closes the menu; B also closes it
	PromptGamepad = Enum.KeyCode.ButtonL1, -- ProximityPrompts (X is dash)
	-- The vote: the D-pad picks a mode, in Config.ModeOrder order.
	VoteGamepad = { Enum.KeyCode.DPadLeft, Enum.KeyCode.DPadUp, Enum.KeyCode.DPadRight, Enum.KeyCode.DPadDown },
	VoteGamepadNames = { "D-pad Left", "D-pad Up", "D-pad Right", "D-pad Down" },
}

-- The contestant armour on every combatant (server/Gear.luau; docs/CHARACTER_ART.md "Gear v3").
-- Rest: each R15 part's rest position and size relative to the armour model's pivot, measured on the
-- default blocky R15 rig the armour was fitted to (Workspace.BR_GearTest, 2026-12-12); a piece is
-- scaled by its host part's size over this rest size.
Config.Gear = {
	Enabled = true,
	ArmorId = 113703994957734, -- BR_Armor_orange_v3; the _Team parts are recoloured per side
	HideHeadAccessories = true, -- hats, hair and face accessories would poke through the helmet
	Rest = {
		Head = { Vector3.new(0, 4.6, 0.085), Vector3.new(1.159, 1.182, 1.161) },
		UpperTorso = { Vector3.new(0, 3.214, 0.085), Vector3.new(1.943, 1.698, 1.004) },
		LowerTorso = { Vector3.new(0, 2.214, 0.085), Vector3.new(1.991, 0.401, 1.004) },
		LeftUpperArm = { Vector3.new(-1.5, 3.383, 0.085), Vector3.new(1.001, 1.242, 1.002) },
		RightUpperArm = { Vector3.new(1.5, 3.383, 0.085), Vector3.new(1.001, 1.242, 1.002) },
		LeftLowerArm = { Vector3.new(-1.5, 2.79, 0.085), Vector3.new(1.001, 1.118, 1.002) },
		RightLowerArm = { Vector3.new(1.5, 2.79, 0.085), Vector3.new(1.001, 1.118, 1.002) },
		LeftHand = { Vector3.new(-1.5, 2.164, 0.085), Vector3.new(0.984, 0.316, 1.028) },
		RightHand = { Vector3.new(1.5, 2.164, 0.085), Vector3.new(0.984, 0.316, 1.028) },
		LeftUpperLeg = { Vector3.new(-0.5, 1.593, 0.085), Vector3.new(0.993, 1.363, 0.973) },
		RightUpperLeg = { Vector3.new(0.5, 1.593, 0.085), Vector3.new(0.993, 1.363, 0.973) },
		LeftLowerLeg = { Vector3.new(-0.5, 0.813, 0.085), Vector3.new(0.993, 1.301, 0.973) },
		RightLowerLeg = { Vector3.new(0.5, 0.813, 0.085), Vector3.new(0.993, 1.301, 0.973) },
		LeftFoot = { Vector3.new(-0.5, 0.164, 0.085), Vector3.new(1.009, 0.312, 1.001) },
		RightFoot = { Vector3.new(0.5, 0.164, 0.085), Vector3.new(1.009, 0.312, 1.001) },
	},
}

-- Lifetime stats and the RUSH LEGENDS board (server/PlayerStats.luau): real players' K.O.s, wins, goals,
-- blocks, matches, steals, assists and slam K.O.s in a DataStore keyed by user ID; one OrderedDataStore
-- per board column (level comes from the progress profile, 2026-12-20: it replaced goals). Bump the _v
-- suffixes to start the stats over.
Config.Lifetime = {
	Enabled = true,
	Store = "BR_Lifetime_v1",
	Boards = { kos = "BR_TopKOs_v1", wins = "BR_TopWins_v1", level = "BR_TopLevel_v1" },
	Retries = 4,
	RetryBase = 1, -- seconds, doubling per retry
	RetryCap = 8,
	KeepOps = 10, -- recent save IDs kept in each record, so a retried save never counts twice
	SaveInterval = 60, -- seconds between autosaves (also on leave and at shutdown)
	RefreshInterval = 300, -- seconds between reads of the global top lists (this server's own stats show live)
	NameLimit = 200, -- display names per request (Roblox refuses more, and 250 a minute); the rest wait NameRetry
	NameRetry = 60, -- seconds until the next read when some names are still missing
	DrawDelay = 2, -- seconds; stat changes this close together share one redraw (each sends the lists that changed)
	BoardTop = 100, -- players listed per column (100 is the most one ordered data store read returns)
	BoardRows = 5, -- of those, rows on the screen at once: each column scrolls (client/LegendsBoard)
	-- On the leaderboard's screen (Config.Art.Lobby; world positions: lobby origin 0,0,250; it faces the spawn):
	-- three columns, the note across the bottom (Zones: x, y, width, height as fractions of the board). Title: the
	-- column title's share of its zone. ScrollRange: how near (studs) the camera must be for a swipe or the D-pad.
	Board = {
		Centre = Vector3.new(34, 12.155, 265),
		Size = Vector2.new(26.35, 7.65),
		Facing = Vector3.new(-34, 0, -37).Unit,
		Zones = {
			kos = { 0.03, 0.03, 0.3, 0.84 },
			wins = { 0.35, 0.03, 0.3, 0.84 },
			level = { 0.67, 0.03, 0.3, 0.84 },
			note = { 0.03, 0.885, 0.94, 0.085 },
		},
		Title = 0.19,
		ScrollRange = 60,
		PageTime = 0.18, -- seconds a D-pad press takes to move one screen of rows
		FlickTime = 0.9, -- seconds a list runs on after a swipe...
		FlickRest = 0.1, -- ...unless the finger was still for this long before it lifted
	},
	-- The top three by Field stand on the leaderboard's podiums as their own avatars (server/PlayerStats),
	-- facing the lobby. Spots: the tops of podiums 1, 2 and 3 (world positions: lobby origin 0,0,250 added).
	-- The name and count are on a plaque (PlaqueSize studs) in front of each podium: its centre PlaqueOffset
	-- out along Facing and PlaqueHeight up, leaning back PlaqueTilt degrees.
	Podiums = {
		Field = "wins",
		Unit = "WINS",
		Spots = { Vector3.new(30.617, 2.848, 261.318), Vector3.new(34.446, 2.355, 257.8), Vector3.new(26.788, 1.913, 264.837) },
		Facing = Vector3.new(-34, 0, -37).Unit,
		PlaqueSize = Vector2.new(4.7, 1.4),
		PlaqueOffset = 2.65, -- just proud of the podium's front face
		PlaqueHeight = 0.98,
		PlaqueTilt = 0,
	},
}

Config.Swing = {
	-- Cosmetic two-handed hammer (client-only). Everyone holds the hammer in both hands in a ready
	-- stance (the left hand is kept on the handle by IK); a swing raises it overhead, smashes it down
	-- and settles back. Times are seconds from the swing start.
	WindupTime = 0.23, -- ready -> raised overhead
	StrikeTime = 0.35, -- the smash lands here; must equal Combat.SwingWindup so it lands on the server resolve
	ImpactHold = 0.08, -- a beat on the ground after the smash
	RecoverTime = 0.65, -- back to the ready stance
	HoldBlend = 0.2, -- seconds to blend the ready stance in or out (picking up or dropping the bomb)
	LeftGrip = 0.1, -- studs along the handle from the right hand where the left hand holds
	-- Poses: degrees { pitch, yaw, roll } for each joint's Transform. Solved in Studio for the hand
	-- and hammer-head positions (ready: hands at the chest, head by the left shoulder; raised: head
	-- above and behind the head; smash: leaning in, head near the ground ahead).
	Ready = { Shoulder = { 25, 80, 0 }, Elbow = { 30, 0, 0 }, Wrist = { 0, 0, 0 }, Waist = { 0, 0, 0 } },
	Raised = { Shoulder = { 160, 30, 0 }, Elbow = { 45, 0, 0 }, Wrist = { -60, 0, 0 }, Waist = { -12, 0, 0 } },
	Smash = { Shoulder = { 15, 70, 0 }, Elbow = { 0, 0, 0 }, Wrist = { -95, 0, 0 }, Waist = { 30, 0, 0 } },
	-- The lobby stand's avatar between swings: the right hand alone, hammer tipped out to the side and a little
	-- forward, its head clear of the banner. Solved in Studio like the others; the waist stays with the Animator.
	Rest = { Shoulder = { 31, -28, 6 }, Elbow = { 15, 0, 0 }, Wrist = { -19, -8, -24 }, Waist = { 0, 0, 0 } },
	-- The slam (Combat.SlamWindup): hammer raised high over the head with the back arched, held,
	-- then driven down deeper. Times from the press; SlamStrikeTime must equal Combat.SlamWindup.
	SlamRaiseTime = 0.25,
	SlamHoldUntil = 0.48,
	SlamStrikeTime = 0.6,
	SlamImpactHold = 0.15,
	SlamRecoverTime = 1.05,
	SlamRaised = { Shoulder = { 175, 25, 0 }, Elbow = { 35, 0, 0 }, Wrist = { -70, 0, 0 }, Waist = { -28, 0, 0 } },
	SlamSmash = { Shoulder = { 5, 70, 0 }, Elbow = { 0, 0, 0 }, Wrist = { -100, 0, 0 }, Waist = { 48, 0, 0 } },
}

-- The hammer as built on the server: welded to the right hand at this offset (hand space, to the
-- handle's centre), so in the ready stance the handle runs up across the chest to the left shoulder.
Config.Hammer = {
	Grip = CFrame.new(0.114, 0.344, -0.932) * CFrame.fromEulerAnglesXYZ(math.rad(-84.6), math.rad(-65.9), math.rad(-16.3)),
	-- The model is the first-person viewmodel's sci-fi warhammer (shared/HammerModel), its shaft
	-- HandleLength * Scale long (5.6 studs). The shaft's bottom end stays HoldFromEnd below the Grip point.
	Scale = 1.75, -- 2.5 until 2026-12-11 (0.7x: it looked too big next to a character)
	Thickness = 1.54, -- shaft thickness and head size, times the viewmodel's (seen up close it looks chunkier)
	HandleLength = 3.2, -- at Scale 1
	OwnFade = 0.6, -- your own hammer is drawn this see-through (0-1) so it doesn't block your view (3rd person)
	HoldFromEnd = 1.6, -- studs from the handle's bottom end to the Grip point (its centre at Scale 1; the hand is ~0.6 above the end)
}

-- How far the handle's centre sits above the right hand along the handle (0 at Scale 1).
function Config.hammerHandleShift(): number
	local H = Config.Hammer
	return H.HandleLength * H.Scale / 2 - H.HoldFromEnd
end

-- Cosmetic carry pose (client-only): the carrier hugs the heavy bomb in both arms.
Config.CarryPose = {
	-- Elbows bent, a hand flat on each of the bomb's ivory grips.
	ShoulderAngle = math.rad(50), -- upper arms pitched forward
	ArmsIn = math.rad(-4), -- negative opens the elbows out round the ball
	ElbowAngle = math.rad(37),
	WaistLean = math.rad(7), -- upper body leans back against the weight
	-- Its weight: the upper body, bomb and all, rolls and dips with each step at walking speed.
	StepRate = 8, -- radians/s
	StepRoll = math.rad(2.6),
	StepDip = math.rad(2.2),
	BlendTime = 0.2, -- seconds to raise or lower the arms
	-- Bomb Bash shoulder ram (client-only, on the waist, over the carry pose): load (twist away and
	-- rock back), ram (twist the shoulder in and drive forward), hold, recover. Seconds from the press.
	BashLoadTime = 0.05,
	BashRamTime = 0.15, -- lands with the server's Bash.Windup
	BashHold = 0.12,
	BashRecoverTime = 0.5,
	BashLoadPitch = math.rad(12), -- positive rocks back
	BashLoadYaw = math.rad(30),
	BashRamPitch = math.rad(-32), -- negative drives forward
	BashRamYaw = math.rad(-50), -- the lead shoulder turns into the hit
}

-- K.O. and goal "juice" (client-only feel, no gameplay effect). Freeze: the camera holds still for a
-- few frames (an impact freeze). Shake: degrees of random camera wobble, decaying over its time.
-- Flash: a full-screen tint fading from this transparency.
Config.Juice = {
	KillerFreeze = 0.06,
	KillerShake = { 1.2, 0.25 }, -- { degrees, seconds }
	KillerFlash = 0.55,
	VictimFreeze = 0.1,
	VictimShake = { 2.2, 0.35 },
	VictimFlash = 0.35,
	NearbyRange = 35, -- studs: others this close to a K.O. feel a small shake
	NearbyShake = { 0.5, 0.2 },
	GoalShake = { 0.9, 0.35 },
	GoalFlash = 0.7,
	PhotoFinishFov = 7, -- degrees of FOV punch
	PhotoFinishTime = 0.7, -- seconds of the desaturated "freeze-frame" look
	PhotoFinishSaturation = -0.6,
}

-- Sound effects: all our own now (sources in assets/sfx, trimmed and uploaded as audio assets). New
-- ones may also use Roblox's licensed Pro Sound Effects library or built-in rbxasset sounds.
-- id: asset; volume; speed: playback rate (also shifts pitch); pitchJitter: +/- random rate so
-- repeats don't sound identical; volumeJitter (optional): +/- random fraction of the volume;
-- maxDuration: fade out and stop after this many seconds;
-- hearDistance (optional): studs until silent, default 120; everywhere (optional): play at the same
-- volume for everyone instead of from a spot.
Config.Sounds = {
	Goal = { id = "rbxassetid://104820104211142", volume = 1, speed = 1, pitchJitter = 0, maxDuration = 2.4, everywhere = true }, -- arcade synth-brass goal fanfare (custom, assets/sfx)
	MatchEnd = { id = "rbxassetid://107199936039050", volume = 0.85, speed = 1, pitchJitter = 0, maxDuration = 1.5, everywhere = true }, -- final arena buzzer (custom, assets/sfx)
	MatchStart = { id = "rbxassetid://72216949666444", volume = 0.6, speed = 1, pitchJitter = 0, maxDuration = 0.4, everywhere = true }, -- short sharp kick-off whistle at "GO!" (custom, assets/sfx)
	CountdownClick = { id = "rbxassetid://108709713181658", volume = 0.3, speed = 1, pitchJitter = 0, maxDuration = 0.15, everywhere = true }, -- soft, subtle tick on each countdown second (3, 2, 1) before the whistle (custom, assets/sfx)
	Streak = { id = "rbxassetid://81013295673004", volume = 0.3, speed = 1, pitchJitter = 0, maxDuration = 1.6, everywhere = true }, -- triumphant kill-streak sting (impact, rising synth-brass stab, shimmer) under the streak callout (custom, assets/sfx)
	SkidChain = { id = "rbxassetid://79730156205581", volume = 0.15, speed = 1, pitchJitter = 0, maxDuration = 0.7 }, -- bright arcade combo "ding" when you land into a chained slide, higher each link (custom, assets/sfx)
	UIClick = { id = "rbxassetid://106845285940004", volume = 0.45, speed = 1, pitchJitter = 0.04, volumeJitter = 0.05, maxDuration = 0.2, everywhere = true }, -- short tactile menu click (custom, assets/sfx; retaken 2026-12-15)
	Explosion = { id = "rbxassetid://132541937054293", volume = 0.9, speed = 1, pitchJitter = 0.05, maxDuration = 2.2, hearDistance = 400 }, -- energy-core bomb blast: bass boom, electric crackle, debris (custom, assets/sfx)
	KOImpact = { id = "rbxassetid://76237609175114", volume = 0.8, speed = 1, pitchJitter = 0.05, volumeJitter = 0.08, maxDuration = 1.3, hearDistance = 160 }, -- K.O.: armored body slamming a steel floor (custom, assets/sfx), layered under the hammer hit
	HammerHit = { id = "rbxassetid://93326864474779", volume = 0.75, speed = 1, pitchJitter = 0.06, volumeJitter = 0.08, maxDuration = 0.75 }, -- cartoon metal hammer smash: clang + bass thump + short ring (custom, assets/sfx)
	ParryRaise = { id = "rbxassetid://126409374448809", volume = 0.6, speed = 1, pitchJitter = 0, volumeJitter = 0.08, maxDuration = 0.65 }, -- energy shield popping up: when you raise your parry (custom, assets/sfx)
	Parry = { id = "rbxassetid://100500472651774", volume = 0.7, speed = 1, pitchJitter = 0.05, volumeJitter = 0.08, maxDuration = 0.9 }, -- two hammers clashing, bright ding: a successful block (custom, assets/sfx)
	SwingWindup = { id = "rbxassetid://116801032992415", volume = 0.55, speed = 1, pitchJitter = 0, volumeJitter = 0.08, maxDuration = 0.6 }, -- fast, sharp hammer whoosh on a swing: the wind-up telegraph (custom, assets/sfx)
	Dash = { id = "rbxassetid://113246108737774", volume = 0.35, speed = 1, pitchJitter = 0.06, volumeJitter = 0.08, maxDuration = 0.6 }, -- fast sharp air whoosh: dash, whiff, slide-jump, wall-kick whoosh (custom, assets/sfx)
	BashWhoosh = { id = "rbxassetid://93410176754989", volume = 0.7, speed = 1, pitchJitter = 0.06, volumeJitter = 0.08, maxDuration = 0.4 }, -- Bomb Bash lunge: heavy body charge whoosh (custom, assets/sfx)
	WallKick = { id = "rbxassetid://140011216649886", volume = 0.7, speed = 1, pitchJitter = 0.07, volumeJitter = 0.08, maxDuration = 0.35 }, -- wall kick: boot thunk off a hollow metal wall (custom, assets/sfx)
	SkidLoop = { id = "rbxassetid://81292376903831", volume = 0.015, speed = 1, pitchJitter = 0, maxDuration = 3 }, -- slide: sneakers scraping diamond plate, a seamless loop for as long as the slide lasts (custom, assets/sfx)
	SlamImpact = { id = "rbxassetid://85569025794228", volume = 0.9, speed = 1, pitchJitter = 0.04, volumeJitter = 0.06, maxDuration = 1.6, hearDistance = 180 }, -- slam: giant hammer into a metal floor, bass shockwave and rumble (custom, assets/sfx)
	Bash = { id = "rbxassetid://128542777696901", volume = 0.85, speed = 1, pitchJitter = 0.06, volumeJitter = 0.08, maxDuration = 0.22 }, -- Bomb Bash hit: shoulder ramming an armored player (custom, assets/sfx)
	Pickup = { id = "rbxassetid://106028392008233", volume = 1.4, speed = 1, pitchJitter = 0.04, volumeJitter = 0.06, maxDuration = 0.4 }, -- grabbing the energy core: bright zap and hum (custom, assets/sfx)
	FuseTick = { id = "rbxassetid://97427153774113", volume = 0.5, speed = 1, pitchJitter = 0, maxDuration = 0.12 }, -- the carried bomb's fuse: one tick a second, faster and higher under 4 s (custom, assets/sfx)
	-- 2026-12-15 batch (ElevenLabs takes by Rowan).
	ShieldBreak = { id = "rbxassetid://133777388935531", volume = 0.9, speed = 1, pitchJitter = 0.03, volumeJitter = 0, maxDuration = 0.55 }, -- your carrier shield is knocked off, or you knocked one off
	Blink = { id = "rbxassetid://129572147308688", volume = 0.6, speed = 1, pitchJitter = 0.04, volumeJitter = 0.06, maxDuration = 0.45 }, -- Blink lands
	GrappleHit = { id = "rbxassetid://124067848181645", volume = 0.7, speed = 1, pitchJitter = 0.05, volumeJitter = 0.06, maxDuration = 0.35 }, -- the hook bites
	GrappleMiss = { id = "rbxassetid://130351958237819", volume = 0.45, speed = 1, pitchJitter = 0.05, volumeJitter = 0, maxDuration = 0.35 }, -- the hook comes back empty
	ShockwaveCharge = { id = "rbxassetid://108445243564873", volume = 0.6, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 0.3 }, -- the stamp's wind-up, cut to Config.Abilities.shockwave.Windup
	Shockwave = { id = "rbxassetid://77386306336057", volume = 0.95, speed = 1, pitchJitter = 0.03, volumeJitter = 0, maxDuration = 1.15 }, -- the stamp lands: bass drop
	HammerMiss = { id = "rbxassetid://93180928809637", volume = 0.4, speed = 1, pitchJitter = 0.06, volumeJitter = 0.08, maxDuration = 0.38 }, -- your swing hit nothing
	ParryMiss = { id = "rbxassetid://129449256628476", volume = 0.45, speed = 1, pitchJitter = 0.04, volumeJitter = 0, maxDuration = 0.5 }, -- your parry caught nothing
	-- 2026-12-17: the seven newer abilities (ElevenLabs takes by Rowan, trimmed to each ability's timing;
	-- sources and IDs in assets/sfx/ability-ids.md). Played from client/AbilityFx.
	RewindCharge = { id = "rbxassetid://98583737907619", volume = 0.45, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 0.35, length = 0.3 }, -- reversed swell, length s to its peak: only its end plays, to peak as the wind-up does
	Rewind = { id = "rbxassetid://128975481216781", volume = 0.6, speed = 1, pitchJitter = 0.04, volumeJitter = 0.06, maxDuration = 0.22 }, -- tape snaps back: you arrive
	BarricadeUp = { id = "rbxassetid://106563807758040", volume = 0.7, speed = 1, pitchJitter = 0.03, volumeJitter = 0.06, maxDuration = 0.8 }, -- scrap wall grinds up out of the floor
	BarricadeHit = { id = "rbxassetid://93472422703690", volume = 0.6, speed = 1, pitchJitter = 0.06, volumeJitter = 0.08, maxDuration = 0.22 }, -- a blow it survived
	BarricadeBreak = { id = "rbxassetid://94815267757130", volume = 0.75, speed = 1, pitchJitter = 0.04, volumeJitter = 0.06, maxDuration = 0.65 }, -- broken by blows (Hits)
	PadPlace = { id = "rbxassetid://135325496112183", volume = 0.45, speed = 1, pitchJitter = 0.04, volumeJitter = 0.06, maxDuration = 0.3 }, -- launch pad clanks down
	PadLaunch = { id = "rbxassetid://76588569873073", volume = 0.7, speed = 1, pitchJitter = 0.05, volumeJitter = 0.06, maxDuration = 0.42 }, -- spring and air blast: someone thrown
	TetherFire = { id = "rbxassetid://103589828990190", volume = 0.5, speed = 1, pitchJitter = 0.04, volumeJitter = 0.06, maxDuration = 0.3 }, -- chain shoots out over the wind-up
	TetherLatch = { id = "rbxassetid://80655135140545", volume = 0.65, speed = 1, pitchJitter = 0.04, volumeJitter = 0.06, maxDuration = 0.34 }, -- clamp locks on
	TetherLoop = { id = "rbxassetid://102178390399877", volume = 0.2, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 2.5 }, -- taut chain hum, looped while it holds (Abilities.tether.Duration + 0.5)
	TetherSnap = { id = "rbxassetid://76212911443582", volume = 0.6, speed = 1, pitchJitter = 0.04, volumeJitter = 0.06, maxDuration = 0.42 }, -- broken early
	SlickSplat = { id = "rbxassetid://127962914799267", volume = 0.7, speed = 1, pitchJitter = 0.05, volumeJitter = 0.06, maxDuration = 0.45 }, -- the first puddle
	SlickTrail = { id = "rbxassetid://92323391358760", volume = 0.35, speed = 1, pitchJitter = 0.06, volumeJitter = 0.1, maxDuration = 0.45, length = 1.58 }, -- length s of drips: each trail puddle plays a random maxDuration slice
	Throw = { id = "rbxassetid://85595074321636", volume = 0.55, speed = 1, pitchJitter = 0.05, volumeJitter = 0.06, maxDuration = 0.5 }, -- hammer spins away
	ThrowHit = { id = "rbxassetid://75894240114731", volume = 0.75, speed = 1, pitchJitter = 0.05, volumeJitter = 0.06, maxDuration = 0.5 }, -- thrown hammer hits a body
	ThrowWall = { id = "rbxassetid://112292495390456", volume = 0.5, speed = 1, pitchJitter = 0.06, volumeJitter = 0.06, maxDuration = 0.5 }, -- thrown hammer hits a wall
	HammerReturn = { id = "rbxassetid://136023418127504", volume = 0.4, speed = 1, pitchJitter = 0.04, volumeJitter = 0.06, maxDuration = 0.12 }, -- back in your hand (only you hear it)
	MinePlace = { id = "rbxassetid://80985784827405", volume = 0.45, speed = 1, pitchJitter = 0.05, volumeJitter = 0.06, maxDuration = 0.25 }, -- mine set down
	MineTrigger = { id = "rbxassetid://101568918466921", volume = 0.75, speed = 1, pitchJitter = 0.04, volumeJitter = 0.06, maxDuration = 0.62 }, -- jaws snap shut on someone
	MineBreak = { id = "rbxassetid://128767478738759", volume = 0.6, speed = 1, pitchJitter = 0.05, volumeJitter = 0.06, maxDuration = 0.45 }, -- smashed by a swing
	-- 2026-12-21: Exclusive hammer cues (ElevenLabs, tools/elevenlabs_sfx.py; trimmed sources in assets/sfx).
	-- Played through Config.HammerSkins.ExclusiveSounds; no idle loops by choice.
	CoreBreakerEquip = { id = "rbxassetid://132235270034905", volume = 0.55, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 1.15 }, -- Core Breaker: equipped (only you hear it)
	CoreBreakerSwing = { id = "rbxassetid://84145554865491", volume = 0.55, speed = 1, pitchJitter = 0.04, volumeJitter = 0.06, maxDuration = 0.45 }, -- Core Breaker: your swing, in place of SwingWindup
	CoreBreakerSlam = { id = "rbxassetid://107378183938883", volume = 0.6, speed = 1, pitchJitter = 0.04, volumeJitter = 0.06, maxDuration = 1.06 }, -- Core Breaker: layered over SlamImpact
	CoreBreakerKoBuild = { id = "rbxassetid://111002816790172", volume = 0.7, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 0.75, hearDistance = 160 }, -- Core Breaker K.O.: the plates lock on
	CoreBreakerKoBreach = { id = "rbxassetid://123224386405515", volume = 0.85, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 0.76, hearDistance = 160 }, -- Core Breaker K.O.: the core breaches
	RinkCaptainEquip = { id = "rbxassetid://97322852454975", volume = 0.55, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 0.94 }, -- Rink Captain: equipped (only you hear it)
	RinkCaptainSwing = { id = "rbxassetid://107974295135657", volume = 0.55, speed = 1, pitchJitter = 0.04, volumeJitter = 0.06, maxDuration = 0.56 }, -- Rink Captain: your swing, in place of SwingWindup
	RinkCaptainSlam = { id = "rbxassetid://84923804429225", volume = 0.6, speed = 1, pitchJitter = 0.04, volumeJitter = 0.06, maxDuration = 1.04 }, -- Rink Captain: layered over SlamImpact
	RinkCaptainKoFreeze = { id = "rbxassetid://90545374143409", volume = 0.7, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 0.8, hearDistance = 160 }, -- Rink Captain K.O.: the hit freezes into an ice block
	RinkCaptainKoShatter = { id = "rbxassetid://106880167231086", volume = 0.85, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 0.7, hearDistance = 160 }, -- Rink Captain K.O.: the block shatters, confetti, the crowd erupts
	VictoryLapEquip = { id = "rbxassetid://74122011100365", volume = 0.55, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 1.07 }, -- Victory Lap: equipped (only you hear it)
	VictoryLapSwing = { id = "rbxassetid://115714003982222", volume = 0.55, speed = 1, pitchJitter = 0.04, volumeJitter = 0.06, maxDuration = 0.52 }, -- Victory Lap: your swing, in place of SwingWindup
	VictoryLapSlam = { id = "rbxassetid://94336742485034", volume = 0.6, speed = 1, pitchJitter = 0.04, volumeJitter = 0.06, maxDuration = 0.77 }, -- Victory Lap: layered over SlamImpact
	VictoryLapKoPodium = { id = "rbxassetid://108114302035825", volume = 0.7, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 0.85, hearDistance = 160 }, -- Victory Lap K.O.: the podium rises, a drum roll
	VictoryLapKoTrophy = { id = "rbxassetid://107532505520454", volume = 0.85, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 0.68, hearDistance = 160 }, -- Victory Lap K.O.: trophy fanfare and fireworks
	CoinClaim = { id = "rbxassetid://102859676896899", volume = 0.6, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 0.75 }, -- daily, playtime or code reward
	BigClaim = { id = "rbxassetid://76428439975989", volume = 0.75, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 1.4 }, -- the rewards marked `big` (Progress.Calendar, Playtime)
	QuestComplete = { id = "rbxassetid://74549411402536", volume = 0.6, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 0.65 }, -- its line in the match rewards
	Purchase = { id = "rbxassetid://88368944154985", volume = 0.75, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 0.7 }, -- Robux purchase, once the coins or pass arrive
	CoinBuy = { id = "rbxassetid://108607315628552", volume = 0.6, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 0.65 }, -- a shop item is yours
	LevelUp = { id = "rbxassetid://87128132363815", volume = 0.6, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 1.1 }, -- in the match rewards
	FirstWin = { id = "rbxassetid://126608838248604", volume = 0.65, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 0.9 }, -- first win of the day, in the match rewards
	Win = { id = "rbxassetid://86304716297549", volume = 0.75, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 2.1 }, -- your side won, after the buzzer
	Loss = { id = "rbxassetid://113102890572375", volume = 0.6, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 1.7 }, -- your side lost, after the buzzer
	Denied = { id = "rbxassetid://115749402050006", volume = 0.4, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 0.35 }, -- refused claim, or not enough coins
	OrbitTick = { id = "rbxassetid://116363605903502", volume = 0.16, speed = 1.8, pitchJitter = 0, maxDuration = 0.075 }, -- a clipped ice chime (HammerSkins.HitSounds)
	QuestNotice = { id = "rbxassetid://128911049869855", volume = 0.55, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 0.6 }, -- top-right pop-up: a quest is done
	PlaytimeNotice = { id = "rbxassetid://87187257122669", volume = 0.55, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 0.8 }, -- top-right pop-up: a playtime reward is ready
	-- Case opening (ElevenLabs takes by Rowan; Config.Cases.Sounds picks them)
	CaseOpen = { id = "rbxassetid://117630205078232", volume = 0.7, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 1.15 }, -- crate unlatching: either case starts its reel
	CaseTick = { id = "rbxassetid://118241514435291", volume = 0.35, speed = 1, pitchJitter = 0.04, volumeJitter = 0, maxDuration = 0.1 }, -- each card passing the marker
	CaseSkip = { id = "rbxassetid://123955491551194", volume = 0.5, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 0.35 }, -- tapping through the reel
	RevealCommon = { id = "rbxassetid://73653257314461", volume = 0.5, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 0.45 },
	RevealRare = { id = "rbxassetid://79456052976293", volume = 0.6, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 0.85 },
	RevealEpic = { id = "rbxassetid://114779846841640", volume = 0.65, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 1.15 },
	RevealLegendary = { id = "rbxassetid://134916477115660", volume = 0.75, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 2.2 }, -- Legendary and Exclusive
}

-- Each play's random pitch and volume offset (-1..1 of the jitter) stays at least MinGap away from
-- the previous play's, so back-to-back repeats never sound the same.
-- Seconds from the final buzzer to the Win or Loss sound.
Config.ResultSoundDelay = 1.35

Config.SoundVariation = {
	MinGap = 0.4,
}

Config.Highlight = {
	BombOutline = Color3.fromRGB(255, 226, 120), -- core gold, lightened so the rim glows
	BombOutlineThickness = 0.14, -- studs of glowing rim drawn around the bomb
	BombOutlineBrightness = 1.3, -- >1 makes the unlit rim glow
	-- The current carrier: drawn through walls so everyone can find the bomb holder, in their own
	-- side's colour (lightened) with an electric-gold rim (the head marker was removed 2026-12-12).
	CarrierFillLighten = 0.3, -- side colour toward white
	CarrierFillTransparency = 0.3, -- only through walls (client/ShieldFx clears it while you can see them)
	SideFillTransparency = 0.75, -- everyone else
	CarrierOutline = Color3.fromRGB(255, 226, 120), -- electric gold
	-- Electric arcs crackling around the carrier (client BombVisuals): a few thin glowing beams
	-- between random points on the body, re-rolled every ArcInterval. Cheap: no lights, no particles.
	ArcCount = 4,
	ArcInterval = 0.06,
	ArcWidth = 0.36,
	ArcRadius = NumberRange.new(1.7, 2.4), -- endpoints on a shell this far out from the root (outside the body)
	ArcHeight = 2.8, -- and up to this far above or below it
	ArcCurve = 1.6, -- max sideways bend
	ArcColor = Color3.fromRGB(255, 244, 190), -- white-hot gold: stands out on any side colour
	PulseSpeed = 7, -- rim flicker (radians/s)
}

-- The display font: big words and numbers (GOAL!, titles, scores, timers, coins, prices). Every one of them reads
-- it from here. Bangers is tall and narrow, with thin strokes: keep it at about 14 px or more.
Config.DisplayFont = Enum.Font.Bangers

-- Art direction palette (docs/art-direction.md).
Config.Palette = {
	Orange = Color3.fromRGB(255, 113, 56), -- #FF7138
	Blue = Color3.fromRGB(56, 200, 255), -- #38C8FF
	Green = Color3.fromRGB(183, 255, 67), -- #B7FF43
	Violet = Color3.fromRGB(167, 123, 255), -- #A77BFF
	Gunmetal = Color3.fromRGB(37, 44, 56), -- #252C38
	WarmWhite = Color3.fromRGB(242, 235, 221), -- #F2EBDD
	DangerRed = Color3.fromRGB(255, 59, 48), -- #FF3B30, threat only
	CoreGold = Color3.fromRGB(255, 210, 63), -- #FFD23F, the energy core
	-- Menu plate brightness and AFK lettering on gunmetal.
	PlateLight = Color3.new(1, 1, 1),
	PlateShade = Color3.new(0.82, 0.82, 0.82),
	AfkOn = Color3.fromRGB(114, 255, 158),
	AfkOff = Color3.fromRGB(255, 133, 137),
	-- Locker accents only. Keep team paint and warning red out of rarity labels.
	Mint = Color3.fromRGB(79, 236, 203),
	Periwinkle = Color3.fromRGB(161, 161, 255),
	Orchid = Color3.fromRGB(255, 120, 205),
	-- The locker's tiles: a deep version of each rarity's accent, so its name and a white-outlined picture read.
	TileCommon = Color3.fromRGB(124, 132, 150),
	TileRare = Color3.fromRGB(14, 130, 114),
	TileEpic = Color3.fromRGB(70, 68, 196),
	TileLegendary = Color3.fromRGB(184, 115, 10),
	TileExclusive = Color3.fromRGB(176, 44, 134),
	IvoryPaint = Color3.fromRGB(168, 162, 150), -- hammer ivory: WarmWhite washes out under the arena lights and bloom
}

-- The carrier's shield, the Blast Guard (client/ShieldFx, art/scripts/blast_guard.py): three pieces of the
-- bomb's casing worn on the back and shoulders, knocked off by the last hit.
Config.ShieldFx = {
	DropWait = 0.06, -- attribute cleared without a cue: allow the carrier tag to follow
	-- Pickup: each plate slides in from outside and latches.
	LatchTime = 0.2,
	LatchGap = 0.06, -- between plates
	LatchReach = 1.3, -- studs out from the body
	LatchFlash = 0.2, -- seconds its fuse stays white-hot after latching
	ArtRetry = 0.5, -- seconds between looks for the art model while it is still replicating
	-- The gold fuse on each plate: alive while the shield holds.
	CellLit = Color3.fromRGB(255, 205, 150), -- the bomb's own lit fuse (over the gold baked into the mesh)
	CellLow = Color3.fromRGB(226, 160, 104),
	CellDead = Color3.fromRGB(70, 62, 90),
	BreathRate = 2.4, -- radians/s
	-- The carrier's highlight. In sight: a thin rim and no fill, so the suit and bomb keep their colours.
	-- Behind a wall: Highlight.CarrierFillTransparency.
	RimSeen = 0.35,
	RimOff = 0.84, -- outline transparency once the shield is gone
	FillRate = 9, -- how fast the fill follows, per second
	LookEvery = 0.12, -- seconds between line-of-sight checks
	HitTime = 0.18, -- a charge spent with at least one left
	HitRecoil = 0.14, -- studs the plates jolt inward
	-- The break.
	BreakTime = 0.95,
	FlashTime = 0.07, -- the fuses flash white, then go dead
	PinchTime = 0.07, -- the HUD plate's punch
	ThrowSpeed = 15, -- studs/s out from the body
	ThrowAhead = 7, -- and forward, for the shoulder plates (they tumble past the carrier's own view)
	Lift = 13, -- studs/s up
	Gravity = 86,
	Bounce = 0.32,
	Floor = 2.6, -- a fallen plate's middle, below the root
	Spin = math.rad(420), -- radians/s
	Drag = 1.6, -- per second
	FadeStart = 0.7, -- fraction of BreakTime
	Sparks = 9, -- per plate
	SparkLife = NumberRange.new(0.18, 0.42),
	HudPunch = 1.42, -- peak scale of the SHIELD BROKEN plate
	HudSettle = 0.31,
	NearFade = 2, -- hide the plates when the camera is this close
	Kick = Vector3.new(0.12, -0.48, 0.32),
	KickTime = 0.19,
}

-- The carrier's own screen once the shield is broken (client/ExposedFx, Rules/ExposedRules): the bomb's casing slams
-- shut across the view like a camera iris, its light bursts through, and the leaves jam half open in the corners,
-- one length of fuse burning down along each. Lengths are in ninths of the screen height. Art: art/scripts/iris.py.
Config.ExposedFx = {
	Enabled = true,
	Art = { -- "" anywhere keeps the whole effect off
		BodyL = "rbxassetid://103688731222299", BodyR = "rbxassetid://114921127218295",
		SpillL = "rbxassetid://95259487814094", SpillR = "rbxassetid://96082535443958",
		FuseL = "rbxassetid://123160590795534", FuseR = "rbxassetid://130232771351828",
		Star = "rbxassetid://131312913503010", Glow = "rbxassetid://70403195697390", Ember = "rbxassetid://134447196867599", Debris = "rbxassetid://108198117831992",
	},
	Shell = Color3.fromRGB(23, 25, 48), -- the leaf images' flat outer colour, carried on past them
	-- The break, in seconds: in, shut, blown open, then swinging back to jam.
	Slam = 0.07,
	Shut = 0.05, -- all the time the view is covered
	Open = 0.2,
	Settle = 0.55,
	Stagger = 0.08, -- between the first leaf to jam and the last
	Leave = 0.2, -- backing off the screen when you lose the bomb
	Pinhole = 0.24,
	TightBack = 1.3, -- closer in than this they overlap all the way round
	Strain = 0.12, -- how far the light forces them before they give
	OffScreen = 2.6, -- beyond the corner they face
	SlamTwist = 40, -- degrees they turn through on the way in
	ShutTwist = -10,
	WideTwist = 15, -- past their resting place, when blown open
	WideBack = 0.75,
	CentreUp = 0.4, -- the iris shuts this far above the middle, on the bomb, clear of the fuse ring
	-- At rest: two leaves to a corner, each reaching its bite past the corner it faces, jammed a few degrees out of line.
	RestAngles = { 48, 75, 113, 140, 228, 255, 293, 320 },
	Jam = { 0, 3, -2, 2, 0, 3, -3, 0 },
	Bites = { 0.95, 0.35, 1.05, 1.1, 1, 0.35, 1.05, 1.15 },
	Close = 0.9, -- how much further in they are when the fuse runs out
	TouchBite = 0.72, -- on a phone, clear of the thumbs
	Breath = 0.035, -- the slow drift of a jammed leaf
	BreathRate = 1.9, -- radians/s
	Clench = 0.16, -- how far they bite in on each beat of a low fuse
	Lag = 0.35, -- how far they trail a turn of the camera: units per radian/s
	LagMax = 0.3,
	LagReturn = 9, -- per second
	-- Light. The fuse on each leaf burns from one end to the other with the bomb's.
	Gold = Color3.fromRGB(255, 204, 71), -- the lit fuse
	SpillGold = Color3.fromRGB(255, 230, 148), -- its light on the casing: any deeper hides the ivory lip
	BurnSpan = 7.5, -- its lit end runs this far either side of the leaf's middle, on a 16:9 screen
	SpillRest = 0.5,
	SpillLate = 0.95,
	Afterglow = 0.8, -- seconds from the burst down to the resting light
	FlashTime = 0.24, -- short: you have to see who hit you
	Leak = 0.55, -- how much of the flash shows through before they give
	FlashPeak = 0.8,
	FlashSize = 13,
	StarSize = 15,
	LowTime = 4, -- seconds of fuse left when the gold starts to turn red
	-- The bomb's bare light in the arena, behind your own body.
	StarStuds = 18,
	HeldStarStuds = 7, -- behind the ball in your hand, in first person
	StarRest = 0.55,
	StarLate = 0.95,
	StarLevels = { 0.9, 0.7, 0.5 }, -- the star, its counter-star and the halo
	HaloSize = 0.62,
	StarSpin = 9, -- degrees/s
	StarBrightness = 1.6,
	-- What the camera does: over-exposed at the burst, stopped down, then level.
	Exposure = 0.16,
	StopDown = -0.07,
	StopTime = 0.7,
	Contrast = 0.07,
	LateContrast = 0.16,
	LateSaturation = -0.14,
	Shake = 1.3, -- degrees, as they blow open
	ShakeTime = 0.35,
	-- Bolts and torn casing thrown at you.
	Scraps = 14,
	LowScraps = 6, -- on a weak device
	ScrapSpeed = 17, -- units/s
	ScrapGravity = 16,
	ScrapSpin = 760, -- degrees/s
	ScrapSize = 0.95,
	ScrapGrow = 1.5, -- times larger by the end: they fly past you
	ScrapTime = 0.62,
}

-- Client cosmetics only. Keep DangerRed exclusive to threats.
local paint = Config.Palette
Config.HammerSkins = {
	-- Item.rarity indexes these titles. Array order also sets the number of rank marks.
	Rarities = {
		{ title = "Common", color = paint.WarmWhite },
		{ title = "Rare", color = paint.Mint },
		{ title = "Epic", color = paint.Periwinkle },
		{ title = "Legendary", color = paint.CoreGold },
		{ title = "Exclusive", color = paint.Orchid },
	},
	Showcase = {
		Width = 700, Height = 444, MinHeight = 244,
		PopTime = 0.30, PopFrom = 0.66, PopPeak = 1.10, PopRise = 0.43,
		Ambient = Color3.fromRGB(150, 155, 175), Light = paint.PlateLight,
		LightDirection = Vector3.new(-1, -1.2, -1.5),
		FieldOfView = 16, TurnRate = 0.9, StartYaw = -2.1, Padding = 1.06,
		Tilt = math.rad(32), NarrowTilt = math.rad(14),
		CalendarTilt = math.rad(-24), CalendarYaw = -0.9,
		CalendarCamera = CFrame.lookAt(Vector3.new(0.85, 2.6, 13.5), Vector3.new(0.85, 2.1, 0)),
	},
	RefreshSeconds = 0.5, -- live equips and profiles that finish loading after spawn
	TrailLife = 0.12,
	ViewTrailLife = 0.09,
	TrailTail = 0.04,
	LowTrailScale = 0.6,
	TrailAlpha = 0.35,
	TrailEmission = 0.7,
	TrailCap = 8,
	LowTrailCap = 4,
	MaxDistance = 120,
	ViewBurstCap = 40,
	ViewFrameCap = 64,
	BurstCap = 15,
	LowBurstCap = 6,
	FrameCap = 60,
	LowFrameCap = 24,
	SecondCap = 240,
	LowSecondCap = 96,
	MaxBursts = 8,
	LowMaxBursts = 4,
	ImpactCount = 10,
	KOCount = 15,
	Lifetime = NumberRange.new(0.15, 0.32),
	ImpactSpread = 75,
	KOSpread = 180,
	-- Hammer tiles (client/RarityFx: locker, case reel and results). Common to Epic stay static; these two
	-- get a sheen sweeping across (Sheen: its strongest opacity; one pass of Sweep seconds every Period)
	-- and a light travelling round the border (Spin: degrees a second, Breathe: brightness pulses a second).
	-- Shared card face. Strength mixes the centre towards its paint, with dark caption bands.
	TileFill = {
		Base = paint.Gunmetal, Selected = paint.PlateLight,
		Header = 0.13, Foot = 0.18, EdgeShade = 0.42, Outline = 1.5, StillGlow = 0.3,
		Tiers = {
			Common = { Color = paint.WarmWhite, Strength = 0.38 },
			Rare = { Color = paint.Mint, Strength = 0.66 },
			Epic = { Color = paint.Periwinkle, Strength = 0.81 },
			Legendary = { Color = paint.CoreGold, Strength = 0.91 },
			Exclusive = { Color = paint.Orchid, Strength = 1 },
		},
		-- The locker's flat tiles.
		Flat = {
			Common = paint.TileCommon, Rare = paint.TileRare, Epic = paint.TileEpic,
			Legendary = paint.TileLegendary, Exclusive = paint.TileExclusive,
		},
	},
	-- Only these tiers animate. GlowRate is cycles per second, GlowPeak is the overlay opacity.
	TileFx = {
		Legendary = {
			Glow = paint.WarmWhite, GlowPeak = 0.36, GlowRate = 0.34,
			Sheen = 0.5, Period = 3.2, Sweep = 0.9, Bands = 1, Spin = 80, Breathe = 0.7, Dim = 0.45,
			Colors = { paint.CoreGold, paint.WarmWhite, paint.CoreGold, paint.CoreGold },
		},
		Exclusive = {
			Glow = paint.CoreGold, GlowPeak = 0.76, GlowRate = 0.23,
			Sheen = 0.36, Period = 2.2, Sweep = 0.8, Bands = 2, Spin = 140, Breathe = 1.1, Dim = 0.3,
			Colors = { paint.Orchid, paint.WarmWhite, paint.CoreGold, paint.Orchid },
		},
	},
	Equipped = { Ring = paint.WarmWhite, RingThickness = 2, RingGap = 3, Pill = paint.WarmWhite, Text = "EQUIPPED" },
	-- Legendary and Exclusive hammers (docs/systems/exclusive-hammers.md): client/SkinFx (trails, particles, the
	-- Exclusives' floor mark), client/HammerKo (slams and K.O.s) and client/HammerMotion (moving parts, swing styles).
	Fx = {
		Textures = {
			Square = "rbxasset://textures/particles/SquareParticle.png",
			Smoke = "rbxasset://textures/particles/smoke_main.dds",
			-- White shapes, tinted by their emitters (art/scripts/hammer_v2_bake.py)
			Star = "rbxassetid://98417682118532", Ring = "rbxassetid://136124564376424", Puff = "rbxassetid://91302825547944",
			Flake = "rbxassetid://113952552714183", Shard = "rbxassetid://130280567008146", Feather = "rbxassetid://121409716499145",
		},
		WorldScale = 0.8, -- the world hammer (5.6 studs) next to the 7-stud prototype
		ViewScale = 0.4, -- the first-person viewmodel sits right at the camera
		ViewRate = 0.35, -- idle and swing particles in first person
		IdleDistance = 90, -- idle effects switch off past this (studs from the camera)
		MaxActive = 4, -- contact effects alive at once
		LowMaxActive = 2,
		ContactCap = 170, -- particles one contact may emit
		LowContactCap = 48,
		TrailStretch = 1.35, -- these ribbons last this many times the normal trail
		FeetMark = 5.5, -- studs, the mark under an Exclusive's holder
		Floor = 2.9, -- studs from a K.O.'d body to the floor when no floor is found
		SlamTime = 1,
		BodyHidden = 3, -- seconds a K.O.'d body stays hidden behind its finisher (it respawns by then)
		-- Per hammer. Trail: a 1024x256 strip, newest end on the left. Atlas: 512px cells, 0 floor mark, 1 flash, 2 and 3 particles.
		-- Bands: each ribbon's two ends in the hammer's frame (shaft centre at 0, face on -Z), with an optional tint.
		-- Idle and Shed: particles at rest and on the swing. Ko.Time: a whole K.O., floor mark and all (1 to 1.5 s, Rowan's
		-- rule); Ko.Burst: its big moment. The Exclusives' sounds follow these (ExclusiveSounds).
		binary = {
			Accent = paint.Violet, Light = Color3.fromRGB(199, 155, 255), Hot = Color3.fromRGB(255, 222, 150), Brightness = 1.6,
			Trail = "rbxassetid://130047965193146", Atlas = "rbxassetid://92712540600135",
			Bands = { { Vector3.new(0, 4.6, -1), Vector3.new(0, 3.75, -0.5), Color3.fromRGB(255, 232, 190) }, { Vector3.new(0, 2.6, 1), Vector3.new(0, 3.45, 0.5) } },
			Idle = { Tex = "Star", Color = Color3.fromRGB(255, 222, 150), Size = 0.5, Rate = 5, Life = 0.9, Speed = 1.6, Rise = 0 },
			Shed = { Tex = "Star", Color = Color3.fromRGB(199, 155, 255), Size = 0.8, Rate = 60, Life = 0.4, Speed = 6, Rise = 0 },
			Ko = { Name = "ECLIPSE", Time = 1.4, Burst = 0.72 },
			ViewBurst = { Sparks = 6, Streaks = 6 }, -- scaled once by Performance
			Ticks = { Delay = 0.07, Gap = 0.041, Pitch = 1.22, Duck = 0.3 },
		},
		kiln = {
			Accent = paint.Orange, Light = Color3.fromRGB(255, 176, 58), Hot = Color3.fromRGB(255, 228, 150), Brightness = 1.6,
			Trail = "rbxassetid://131418431231665", Atlas = "rbxassetid://99603690509196",
			Bands = { { Vector3.new(0, 4.75, -0.4), Vector3.new(0, 2.75, -0.4) } },
			Idle = { Tex = "Star", Color = Color3.fromRGB(255, 150, 50), Size = 0.35, Rate = 12, Life = 0.9, Speed = 1.5, Rise = 5 },
			Shed = { Tex = "Star", Color = Color3.fromRGB(255, 176, 58), Size = 0.6, Rate = 80, Life = 0.4, Speed = 7, Rise = -14 },
			Ko = { Name = "FIRED", Time = 1.45, Burst = 0.66 },
		},
		prism = {
			Accent = paint.Blue, Light = Color3.fromRGB(183, 208, 255), Hot = Color3.fromRGB(255, 255, 255), Brightness = 1.5,
			Trail = "rbxassetid://84087943538676", Atlas = "rbxassetid://88654153800075",
			Bands = { { Vector3.new(0, 4.85, 0.1), Vector3.new(0, 2.7, 0.1) } },
			Idle = { Tex = "Star", Color = Color3.fromRGB(200, 240, 255), Size = 0.55, Rate = 6, Life = 0.7, Speed = 1.4, Rise = 0 },
			Shed = { Tex = "Shard", Color = Color3.fromRGB(190, 165, 255), Size = 0.55, Rate = 55, Life = 0.45, Speed = 6, Rise = -8 },
			Ko = { Name = "ORIGAMI", Time = 1.45, Open = 0.34, Burst = 1.18 },
		},
		tempest = {
			Accent = paint.CoreGold, Light = Color3.fromRGB(255, 214, 80), Hot = Color3.fromRGB(255, 248, 214), Brightness = 1.5,
			Trail = "rbxassetid://131719933681177", Atlas = "rbxassetid://100701044102721",
			Bands = { { Vector3.new(0, 4.75, -0.1), Vector3.new(0, 2.8, -0.1) } },
			Idle = { Tex = "Star", Color = Color3.fromRGB(255, 226, 120), Size = 0.45, Rate = 5, Life = 0.6, Speed = 2, Rise = 0 },
			Shed = { Tex = "Puff", Color = Color3.fromRGB(240, 249, 255), Size = 1.1, Rate = 45, Life = 0.4, Speed = 3, Rise = 1, Emission = 0.1 },
			Ko = { Name = "SUNSTRIKE", Time = 1.45, Burst = 0.42 },
		},
		corebreaker = {
			Accent = paint.CoreGold, Exclusive = true, Light = Color3.fromRGB(255, 190, 70), Hot = Color3.fromRGB(255, 244, 214), Brightness = 1.7,
			Trail = "rbxassetid://74271345196076", Atlas = "rbxassetid://74302096703666",
			Bands = { { Vector3.new(0, 4.7, 0.5), Vector3.new(0, 2.75, 0.5) } },
			Idle = { Tex = "Star", Color = Color3.fromRGB(255, 200, 80), Size = 0.4, Rate = 9, Life = 0.6, Speed = 3, Rise = -3 },
			Shed = { Tex = "Ring", Color = Color3.fromRGB(255, 200, 80), Size = 0.8, Rate = 60, Life = 0.35, Speed = 7, Rise = 0 },
			Ko = { Name = "CORE BREACH", Time = 1.45, Seal = 0.36, Burst = 0.68 },
		},
		skipper = {
			Accent = paint.Mint, Exclusive = true, Light = Color3.fromRGB(150, 235, 255), Hot = Color3.fromRGB(255, 255, 255), Brightness = 1.4,
			Trail = "rbxassetid://132127328125375", Atlas = "rbxassetid://85939235915414",
			Bands = { { Vector3.new(0, 4.7, -1.2), Vector3.new(0, 2.8, -1.2) } },
			Idle = { Tex = "Flake", Color = Color3.fromRGB(225, 248, 255), Size = 0.4, Rate = 7, Life = 1.2, Speed = 1.2, Rise = -2 },
			Shed = { Tex = "Flake", Color = Color3.fromRGB(225, 248, 255), Size = 0.7, Rate = 70, Life = 0.45, Speed = 6, Rise = -8 },
			-- Mist and Glints dress the featured stand page.
			Mist = { Spec = { 2.25, 0.74, 0.42, 85, -1.6 }, Alpha = 0.79 },
			Glints = { Count = 7, Turn = 3.8, Spec = { 0.6 }, Radius = 1.9, Bob = 0.5 },
			Ko = { Name = "FREEZE FRAME", Time = 1.45, Slap = 0.3, Burst = 0.74, Slide = 6 },
		},
		victorylap = {
			Accent = paint.CoreGold, Exclusive = true, Light = Color3.fromRGB(255, 200, 90), Hot = Color3.fromRGB(255, 240, 190), Brightness = 1.6,
			Trail = "rbxassetid://115065791988214", Atlas = "rbxassetid://134978382112485",
			Bands = { { Vector3.new(0, 5, 0.2), Vector3.new(0, 2.7, 0.2) } },
			Idle = { Tex = "Star", Color = Color3.fromRGB(255, 214, 110), Size = 0.55, Rate = 8, Life = 0.8, Speed = 2, Rise = -1 },
			Shed = { Tex = "Feather", Color = Color3.fromRGB(255, 244, 220), Size = 0.8, Rate = 45, Life = 0.6, Speed = 5, Rise = -3, Emission = 0.2 },
			Ko = { Name = "PODIUM FINISH", Time = 1.5, Burst = 0.76 },
		},
	},
	-- Moving parts (client/HammerMotion): how far from the camera they run, at rest and on a swing.
	Motion = { Distance = 60, LowDistance = 18, SwingDistance = 110, IdleRate = 24 }, -- IdleRate: updates a second at rest
	-- Each hammer's own swing, on top of the shared poses. Keys: seconds, roll on the shaft, body turn, swing-plane tilt
	-- and lean (degrees), hop (studs), then 1 to accelerate into this key. Turns end on whole circles. Strike times never change.
	Flair = {
		binary = { -- the head rolls, so the two moons draw a double spiral
			Swing = { { 0.23, -140, 0, 12, 0, 0 }, { 0.35, 540, 0, 0, 0, 0, 1 }, { 0.65, 720, 0, 0, 0, 0 } },
			Slam = { { 0.25, 180, 0, 0, 0, 0.5 }, { 0.48, 540, 0, 0, 0, 0.6 }, { 0.6, 1080, 0, 0, 0, 0, 1 }, { 1.05, 1080, 0, 0, 0, 0 } },
		},
		kiln = { -- heavy: rocks back, slams, rebounds
			Swing = { { 0.25, 0, 0, 0, -12, 0 }, { 0.35, 0, 0, 0, 8, 0, 1 }, { 0.48, 0, 0, 0, -8, 0 }, { 0.65, 0, 0, 0, 0, 0 } },
			Slam = { { 0.25, 0, 0, 0, -10, 0.2 }, { 0.48, 0, 0, 0, -16, 0.3 }, { 0.6, 0, 0, 0, 6, 0, 1 }, { 0.72, 0, 0, 0, -8, 0 }, { 1.05, 0, 0, 0, 0, 0 } },
		},
		prism = { -- a diagonal cut with a follow-through
			Swing = { { 0.23, 0, -32, 26, 0, 0 }, { 0.35, 0, 6, 6, 0, 0, 1 }, { 0.46, 0, 26, -6, 0, 0 }, { 0.65, 0, 0, 0, 0, 0 } },
			Slam = { { 0.25, 0, -180, 0, 0, 0.7 }, { 0.48, 0, -330, 0, 0, 0.8 }, { 0.6, 0, -360, 0, 0, 0, 1 }, { 1.05, 0, -360, 0, 0, 0 } },
		},
		tempest = { -- hops up, cracks down
			Swing = { { 0.1, 0, 0, 0, 4, -0.15 }, { 0.25, 0, 0, 0, -8, 0.9 }, { 0.35, 0, 0, 0, 6, 0.35, 1 }, { 0.45, 0, 0, 0, 2, 0 }, { 0.65, 0, 0, 0, 0, 0 } },
			Slam = { { 0.25, 0, 0, 0, -8, 1.1 }, { 0.48, 0, 0, 0, -10, 1.3 }, { 0.6, 0, 0, 0, 0, 0, 1 }, { 1.05, 0, 0, 0, 0, 0 } },
		},
		corebreaker = { -- hangs back, then the thrusters fire
			Swing = { { 0.2, 0, -16, 0, -12, 0 }, { 0.28, 0, -20, 0, -14, 0 }, { 0.35, 0, 12, 0, 10, 0, 1 }, { 0.5, 0, 0, 0, -4, 0 }, { 0.65, 0, 0, 0, 0, 0 } },
			Slam = { { 0.25, 0, 0, 0, -8, 0.9 }, { 0.48, 0, 0, 0, -12, 1 }, { 0.6, 0, 0, 0, 4, 0, 1 }, { 1.05, 0, 0, 0, 0, 0 } },
		},
		skipper = { -- a low, sweeping slapshot
			Swing = { { 0.23, 0, -52, 38, 4, -0.1 }, { 0.35, 0, 14, 24, 4, -0.1, 1 }, { 0.46, 0, 46, 10, 0, 0 }, { 0.65, 0, 0, 0, 0, 0 } },
			Slam = { { 0.25, 180, 0, 0, 0, 0.8 }, { 0.48, 360, 0, 0, 0, 0.9 }, { 0.6, 360, 0, 0, 0, 0, 1 }, { 1.05, 360, 0, 0, 0, 0 } },
		},
		victorylap = { -- a full turn into the hit
			Swing = { { 0.2, 0, 170, 10, 0, 0.2 }, { 0.35, 0, 360, 0, 0, 0, 1 }, { 0.65, 0, 360, 0, 0, 0 } },
			Slam = { { 0.25, 0, 200, 0, 0, 0.9 }, { 0.48, 0, 360, 0, 0, 1.1 }, { 0.6, 0, 360, 0, 0, 0, 1 }, { 1.05, 0, 360, 0, 0, 0 } },
		},
	},
	Models = { corebreaker = "HammerCoreBreaker" }, -- skins with their own ArtAssets template; the rest repaint "Hammer"
	HitSounds = { binary = "OrbitTick" }, -- over the hit on a K.O.
	-- Exclusive hammers' own cues (Config.Sounds names). Ko: { seconds after the hit, sound }, timed to
	-- Fx.<id>.Ko.Burst. Heard by everyone near the K.O.
	ExclusiveSounds = {
		corebreaker = { Equip = "CoreBreakerEquip", Swing = "CoreBreakerSwing", Slam = "CoreBreakerSlam",
			Ko = { { 0, "CoreBreakerKoBuild" }, { 0.68, "CoreBreakerKoBreach" } } },
		skipper = { Equip = "RinkCaptainEquip", Swing = "RinkCaptainSwing", Slam = "RinkCaptainSlam",
			Ko = { { 0, "RinkCaptainKoFreeze" }, { 0.74, "RinkCaptainKoShatter" } } },
		victorylap = { Equip = "VictoryLapEquip", Swing = "VictoryLapSwing", Slam = "VictoryLapSlam",
			Ko = { { 0, "VictoryLapKoPodium" }, { 0.76, "VictoryLapKoTrophy" } } },
	},
	Styles = {
		classic = {
			Head = paint.Gunmetal, Seam = paint.WarmWhite, Tail = paint.Gunmetal:Lerp(paint.WarmWhite, 0.55),
			Speed = NumberRange.new(10, 18), Lift = -24, Size = 0.18, Squash = -1, Width = 0.65,
		},
		corebreaker = {
			Head = paint.Gunmetal:Lerp(paint.CoreGold, 0.12), Seam = paint.CoreGold, Tail = paint.CoreGold:Lerp(paint.WarmWhite, 0.4),
			Speed = NumberRange.new(14, 24), Lift = -10, Size = 0.28, Squash = -1.2, Width = 0.95,
		},
	},
}

-- brick: explicit BrickColor name, so Roblox Teams stay distinct (nearest-colour matching could merge them).
Config.Teams = {
	Orange = { name = "Orange", color = Config.Palette.Orange, brick = "Neon orange" },
	Blue = { name = "Blue", color = Config.Palette.Blue, brick = "Electric blue" },
	Green = { name = "Green", color = Config.Palette.Green, brick = "Lime green" },
	Violet = { name = "Violet", color = Config.Palette.Violet, brick = "Lavender" },
}

-- Per-match telemetry (server/Telemetry.luau): one JSON summary per match for comparing playtests.
Config.Telemetry = {
	Enabled = true,
	FastSpeed = 22, -- horizontal studs/s above which a combatant counts as moving fast
	MaxSampleSpeed = 120, -- samples above this are server teleports, not movement
	HistorySize = 10, -- matches kept in workspace attribute Telemetry_History
	MissPunishWindow = 2, -- seconds after a missed parry in which a death counts as punishing it
	CounterKillWindow = 1, -- seconds after a block in which killing the parried attacker is a counter-kill
	SpawnCampWindow = 3, -- seconds after spawn protection ends in which a death counts as a spawn-camp death
	PingInterval = 1, -- seconds between ping samples
}

-- Progression (docs/PROGRESSION_COMPARISON.md; Rules/ProgressRules, Rules/RelayRules, server/Progress):
-- How a level looks beside a name (client/LevelBadge), by milestone: the last entry whose `at` is reached. Each
-- one is meant to look clearly cooler than the one before. from/to: the lettering, edge and fins, top to bottom;
-- back: the plate. sheen: a light sweeps the plate; pulse: the edge glows; fins: bars on each side; sparks: how
-- many float up; crown; rainbow: cycling colours; loop: cycling through these colours instead; heavy, italic: the
-- font's boldest weight and its slant; plain: no plate. In a match only the lettering, plate and sheen show.
local function badgeStyle(at: number, name: string, font: Enum.Font, size: number, from: string, to: string, back: string, extra: { [string]: any }?)
	local e = extra or {}
	return {
		at = at, name = name, font = font, size = size,
		from = Color3.fromHex(from), to = Color3.fromHex(to), back = Color3.fromHex(back),
		plate = e.plain ~= true, sheen = e.sheen == true, pulse = e.pulse == true, rainbow = e.rainbow == true, crown = e.crown == true, heavy = e.heavy == true,
		italic = e.italic == true, loop = e.loop :: { Color3 }?,
		fins = (e.fins or 0) :: number, sparks = (e.sparks or 0) :: number,
	}
end
Config.LevelStyles = {
	badgeStyle(1, "ROOKIE", Enum.Font.GothamBold, 15, "F2EBDD", "C9C2B4", "252C38", { plain = true }),
	badgeStyle(10, "LIT FUSE", Enum.Font.DenkOne, 19, "D8FFF4", "4FECCB", "17443F"),
	badgeStyle(25, "SPARK", Enum.Font.Bangers, 20, "FFF3B0", "FFC21F", "4A3208", { sheen = true }),
	badgeStyle(50, "LIVE WIRE", Enum.Font.Michroma, 15, "E6FBFF", "4DB8FF", "10305C", { sheen = true, pulse = true }),
	badgeStyle(100, "BLAST", Enum.Font.LuckiestGuy, 18, "FFE25A", "FF6A1F", "5A1808", { sheen = true, pulse = true, fins = 1 }),
	badgeStyle(250, "DETONATOR", Enum.Font.PermanentMarker, 19, "FFC2F0", "B06BFF", "35105E", { sheen = true, pulse = true, fins = 2, sparks = 3 }),
	badgeStyle(500, "MELTDOWN", Enum.Font.GrenzeGotisch, 24, "F4FFC2", "7CFF3D", "123D12", { heavy = true, sheen = true, pulse = true, fins = 2, sparks = 5, crown = true }),
	badgeStyle(1000, "BIG BANG", Enum.Font.Sarpanch, 20, "FFFFFF", "FFD23F", "14101F", { heavy = true, sheen = true, pulse = true, fins = 3, sparks = 8, crown = true, rainbow = true }),
}
-- The tag above the owner's and the admins' names, in the lobby only (client/Nameplates; BR_Role on the Player,
-- set by server/Admin). Same pieces as the level badges; `name` is what it says.
Config.RoleStyles = {
	owner = badgeStyle(0, "[OWNER]", Enum.Font.GothamBlack, 20, "FFE27A", "FF8A1F", "1C1005", { heavy = true, italic = true, sheen = true, pulse = true, fins = 3, sparks = 7, crown = true,
		loop = { Color3.fromHex("FFF6CF"), Color3.fromHex("FFC21F"), Color3.fromHex("FF7A1F"), Color3.fromHex("FFC21F") } }),
	admin = badgeStyle(0, "[ADMIN]", Enum.Font.GothamBlack, 18, "8DF3FF", "8A6BFF", "0C1238", { heavy = true, italic = true, sheen = true, pulse = true, fins = 2, sparks = 4,
		loop = { Color3.fromHex("D2FBFF"), Color3.fromHex("45C4FF"), Color3.fromHex("9A7BFF"), Color3.fromHex("45C4FF") } }),
}

-- XP and levels, coins, the match payout, first win of the day (x2), daily quests, the shop. Real players only, saved in their own DataStore record (Store, keyed u_<userId>).
Config.Progress = {
	Enabled = true,
	Store = "BR_Progress_v1",
	LockSeconds = 300, -- a server's claim on a profile lasts this long unless renewed (by every save)
	SaveInterval = 60,
	-- Levels: level 1 -> 2 costs FirstLevelXp (one match), then LevelBase + LevelStep per level, capped.
	FirstLevelXp = 100,
	LevelBase = 150,
	LevelStep = 35,
	LevelCap = 1200,
	-- Each level pays min(LevelCoinsBase + LevelCoinsStep x level, LevelCoinsCap) coins.
	LevelCoinsBase = 50,
	LevelCoinsStep = 10,
	LevelCoinsCap = 500,
	-- The match payout (finished matches only). Action rows are capped per match (cap) and together at
	-- ActionCoinCap / ActionXpCap, so a lopsided match can't be farmed; bot K.O.s pay BotKoFactor.
	Pay = {
		finish = { coins = 20, xp = 60 },
		win = { coins = 30, xp = 40 },
		ko = { coins = 5, xp = 10, cap = 6 },
		steal = { coins = 5, xp = 10, cap = 3 },
		block = { coins = 3, xp = 5, cap = 4 },
		goal = { coins = 15, xp = 25, cap = 3 },
		relay = { coins = 8, xp = 15, cap = 3 },
		assist = { coins = 3, xp = 5, cap = 4 }, -- your bash set up a teammate's K.O. (Config.Bash.AssistWindow)
	},
	FriendPercent = 10, -- per confirmed friend in this server at match end
	FriendPercentCap = 30,
	FriendCheckTries = 4, -- a failed friend lookup is asked again...
	FriendCheckRetry = 5, -- ...after this many seconds
	RewardsButton = Enum.KeyCode.ButtonR1,
	RewardsButtonLabel = "R1 / RB",
	RewardsHold = 7,
	RewardRowTime = 0.22,
	RewardLevelTime = 0.4,
	RewardFillTime = 0.45,
	ActionCoinCap = 60,
	ActionXpCap = 120,
	BotKoFactor = 0.5,
	-- A match pays only if the server accepted at least MinActions things from the player in it (swings,
	-- parries, dashes, pickups), on top of the AFK system's removal of idle players.
	MinActions = 3,
	-- Seven successful claim days, then repeat. Missing days never loses a step. big: the louder claim sound.
	Calendar = {
		-- item: given for good. A player who already owns it gets ifOwned coins on top instead.
		{ coins = 100, xp = 25 },
		{ coins = 0, xp = 50, item = "blink", ifOwned = 300, big = true },
		{ coins = 150, xp = 50 }, { coins = 200, xp = 75 },
		{ coins = 0, xp = 75, case = "premium", big = true }, -- one free Premium Case (opened from the case stand)
		{ coins = 300, xp = 100 },
		{ coins = 500, xp = 200, item = "corebreaker", ifOwned = 500, big = true },
	},
	Playtime = {
		{ seconds = 5 * 60, coins = 15, xp = 10 },
		{ seconds = 15 * 60, coins = 25, xp = 20 },
		{ seconds = 30 * 60, coins = 75, xp = 40, big = true },
		{ seconds = 60 * 60, coins = 150, xp = 80, big = true },
	},
	-- Playtime only counts this long after an accepted swing, parry, dash or pickup, in a match or in
	-- practice, so leaving the game open earns nothing.
	ActiveWindow = 60,
	GiftNoticeSeconds = 3,
	GiftFadeSeconds = 0.4,
	GiftNoticeSounds = { quests = "QuestNotice", playtime = "PlaytimeNotice" }, -- Config.Sounds, as each notice appears
	CodeMaxBytes = 32,
	ClaimTimeout = 12, -- UI may retry after this long. The server still serializes requests.
	-- All product and pass ids are the live game's (the group's Bomb Rush, universe 3990521596): Roblox only sells a
	-- game's own, so buying fails in the working place. Keep product ids tied to their grants. Zero disables a listing.
	-- Roblox supplies the current price and sale status separately for each player.
	CoinPacks = {
		{ id = "pouch", coins = 1000, productId = 3750461000, label = "Coin Pouch" },
		{ id = "case", coins = 2750, productId = 3750461150, label = "Coin Chest" },
		{ id = "crate", coins = 7000, productId = 3750461262, label = "Coin Crate" },
		{ id = "vault", coins = 16000, productId = 3750461420, label = "Coin Vault" },
	},
	CoinPass = {
		passId = 2131447683,
		retrySeconds = 1, -- ownership lookup backoff starts here
		maxRetrySeconds = 60,
		resultWait = 3, -- shorter than round stats. Only the pass decision waits.
	},
	-- Exclusive hammers sold for Robux, one developer product each (owned for good once bought).
	-- productId 0: not on sale yet; the lobby stand says COMING SOON.
	ItemProducts = {
		{ item = "skipper", productId = 3750461554 }, -- "Rink Captain", 499 Robux
	},
	-- The featured Exclusive in the lobby: the player's own avatar holding it, a BUY pedestal, and an E prompt
	-- that opens its page (a closer look, buy, or TRY IT in practice). Two builds to compare:
	-- Version "claude" (client/FeaturedClaude) or "codex" (client/FeaturedCodex). Each keeps its own extra
	-- tunables under its own key below. At/Face: studs from the lobby origin; the stand faces Face.
	Featured = {
		Version = "codex", -- Rowan picked Codex's stand (2026-12-18)
		Item = "skipper",
		At = Vector3.new(-36, 0, 13), -- solid boxes for it are in server/LobbyCollision
		Face = Vector3.new(0, 0, -22),
		Prompt = 10, -- E prompt distance (studs)
		-- Claude's build, "The Resurfacer" (Config.Art.Featured.Claude): your avatar rides a toy ice-resurfacing
		-- machine holding the hammer up like a trophy, under a scoreboard visor with the name and price. Its page
		-- flies the camera to the stand (the skin's particles show; a ViewportFrame can't draw them).
		Claude = {
			Pose = { Shoulder = 150, Elbow = 15, Out = 12, Hold = 0.25 }, -- degrees; Hold: grip from the shaft's bottom (fraction)
			Board = { Size = Vector2.new(5.75, 2.25), Out = 0.06 }, -- the scoreboard text face, at the model's AnchorBoard
			PromptAt = Vector3.new(0, 2.5, -4), -- the E prompt, from the stand's base (front: -Z)
			Beacon = { Hz = 0.8 },
			Range = 110, -- studs: beyond this the beacons stop
			Light = { Range = 12, Brightness = 2 },
			Camera = { Distance = 16, Height = 8, Aim = 6.5, Side = 3, Fov = 46, Ease = 0.5, Orbit = 0.18, Drag = 0.008 },
			Panel = { Width = 380, Height = 470 },
			ModelWait = 30, -- seconds to wait for the stand model before the plain deck
			TemplateWait = 6, -- seconds to wait for the hammer model before the code-built one
		},
		-- Codex's build (client/FeaturedCodex, FeaturedCodexAvatar, FeaturedCodexPage).
		Codex = {
			Range = 74, CheckSeconds = 0.35,
			Deck = 1.05, BoardX = -5, TitleHeight = 8.35,
			-- The avatar's show (client/FeaturedCodexAvatar), in turn: the hammer's own swing and slam, and emotes made
			-- by creators on the avatar Marketplace, which any game may play. Emote: the emote's animation id (not its
			-- Marketplace id, which is in the comment). One that doesn't load is skipped.
			-- Offset: studs from the deck's avatar mark, -Z toward the viewer. Rest: seconds between acts. Turn: degrees
			-- he turns for an act (negative: to his right), and Choke: studs his hand slides up the shaft for it; both
			-- measured so the hammer clears the goal behind him and the ice. Time: seconds, whole loops.
			Show = {
				Offset = Vector3.new(0, 0, -1.9),
				Rest = 1, TurnTime = 0.3, Fade = 0.25,
				StillGrip = CFrame.Angles(0, 0, math.rad(-50)) * CFrame.Angles(0, math.rad(62), 0), -- an R6 body only stands there
				Idle = "rbxassetid://507766388",
				Acts = {
					{ Swings = 2, Turn = -70 },
					{ Emote = "rbxassetid://82601534427729", Time = 4.7, Turn = 20, Choke = 2.2 }, -- Ice Skating, by Hawk's UGCs (113586833944303)
					{ Slam = true, Turn = -90 },
					{ Emote = "rbxassetid://106474571689299", Time = 6.1, Turn = 40, Choke = 3 }, -- Spin Item! [IDLE], by Prime Time UGC (83009955303961)
					{ Swings = 1, Turn = -70 },
					{ Emote = "rbxassetid://120500147347751", Time = 5.3, Turn = 15, Choke = 1.8 }, -- Air Guitar, by Metal Attire Emporium (120500675462989)
					{ Slam = true, Turn = -90 },
					{ Emote = "rbxassetid://81906153130028", Time = 5, Turn = 30, Choke = 2.4 }, -- Hype the Crowd, by MocapAnimations (81724470803146)
					{ Swings = 2, Turn = -70 },
					{ Emote = "rbxassetid://95192414913040", Time = 3.9, Turn = 30, Choke = 3 }, -- Dramatic Bow, by AnimDawgs (124663831035973)
				} :: { { Swings: number?, Slam: boolean?, Turn: number?, Emote: string?, Time: number?, Choke: number? } },
			},
			-- The scoreboard banner on the crossbar's face (studs; Pixels per stud; Out: in front of the face).
			Banner = { Size = Vector2.new(11.2, 2.05), Lift = 0, Out = 0.06, Pixels = 80, Brightness = 1.4, Range = 140 },
			DragTurns = 1, BannerTop = 8, LowFps = 20,
		},
	},
	ShopPriceTries = 3,
	ShopPriceRetry = 2, -- seconds before the first retry
	ReceiptLimit = 512, -- most recent developer product purchases per profile
	AbilityOrder = { "dash", "blink", "grapple", "shockwave", "rewind", "barricade", "pad", "tether", "slick", "throw", "mine" },
	SkinOrder = { "classic", "corebreaker" },
	-- Daily quests: one per tier, picked per player per day; stat = what counts (ProgressRules.QUEST_COUNTS).
	QuestTiers = { "easy", "medium", "hard" },
	Quests = {
		play2 = { tier = "easy", stat = "play", target = 2, coins = 60, xp = 100, label = "Play 2 matches" },
		kos3 = { tier = "easy", stat = "kos", target = 3, coins = 60, xp = 100, label = "Get 3 K.O.s" },
		blocks2 = { tier = "medium", stat = "blocks", target = 2, coins = 90, xp = 150, label = "Block 2 swings" },
		goal1 = { tier = "medium", stat = "goals", target = 1, coins = 90, xp = 150, label = "Score a goal" },
		steals2 = { tier = "medium", stat = "steals", target = 2, coins = 90, xp = 150, label = "K.O. the carrier twice" },
		win1 = { tier = "medium", stat = "win", target = 1, coins = 90, xp = 150, label = "Win a match" },
		relay1 = { tier = "hard", stat = "relays", target = 1, coins = 120, xp = 200, label = "Set up a teammate's goal (Relay)" },
		slam1 = { tier = "hard", stat = "slamKos", target = 1, coins = 120, xp = 200, label = "K.O. someone with a slam" },
		kos10 = { tier = "hard", stat = "kos", target = 10, coins = 120, xp = 200, label = "Get 10 K.O.s" },
		win3 = { tier = "hard", stat = "win", target = 3, coins = 120, xp = 200, label = "Win 3 matches" },
	},
	-- The Relay (Rules/RelayRules): helpers within Radius studs of the carrier, Window seconds before the
	-- goal; a steal counts if the stealer's team picks the bomb up within StealWindow seconds.
	Relay = { Radius = 18, Window = 4, StealWindow = 3 },
	-- Hammer cases (Rules/CaseRules; docs/systems/cases.md): the only way to get a `case = true` hammer.
	-- odds: % per rarity, split evenly between its hammers, the same for every player. refund: coins for a
	-- duplicate. Coins are sold for Robux, so Roblox counts both as paid random items: the odds must be on
	-- show before paying, and players PolicyService restricts can only open earned cases.
	Cases = {
		FreeStart = 3, -- once per profile
		FreePerLevel = 1, FreeLevelMax = 5, -- reaching levels 2 to 5 also gives a case; later levels pay coins only
		FreePerQuests = 1, -- all three daily quests done, once a day
		PolicyTries = 5,
		PolicyRetry = 3, -- seconds, times the attempt
		hammer = {
			name = "Hammer Case", price = 250,
			odds = { Common = 50, Rare = 32, Epic = 14, Legendary = 4 },
			refund = { Common = 50, Rare = 75, Epic = 125, Legendary = 200 },
		},
		premium = {
			name = "Premium Case", productId = 3750461499, -- 89 Robux. 0: coming soon
			odds = { Rare = 50, Epic = 35, Legendary = 15 },
			refund = { Rare = 200, Epic = 400, Legendary = 800 },
		},
		-- The reel: Cards long, stopping on card Stop. Seconds.
		Reel = { Cards = 44, Stop = 40, Time = 7, CardW = 118, Hold = 0.6 },
		-- Game pass "Instant Spin" (109 Robux): the reel stops at once (cosmetic only: the server has already rolled).
		InstantPass = { passId = 2129669218 },
		-- Config.Sounds names. Reveal: by the best rarity rolled; both cases share Open.
		Sounds = {
			Open = "CaseOpen", Tick = "CaseTick", Skip = "CaseSkip",
			Reveal = { Common = "RevealCommon", Rare = "RevealRare", Epic = "RevealEpic", Legendary = "RevealLegendary", Exclusive = "RevealLegendary" },
		},
		Stand = { -- studs from the lobby origin; the cases face the spawn
			Prompt = 11, Sign = 12, PopTime = 0.22, Hover = 0.25, Turn = 0.7, HammerHeight = 3.6, HammerScale = 0.42,
			SignSize = Vector2.new(7.4, 4.6), SignHeight = 7.4, -- studs
			-- Far off (up to Title studs) only the name shows; the odds sign takes over within Sign.
			Title = 90, TitleSize = Vector2.new(10.5, 1.8), CountHeight = 1.3, -- how many you have to open, under the name
			At = { hammer = Vector3.new(-5.8, 0, 16), premium = Vector3.new(5.8, 0, 16) },
			Face = Vector3.new(0, 0, -1), -- a direction, from the middle of the pair to the spawn
			Show = { hammer = "hotdog", premium = "binary" }, -- the hammer floating over each
			DetailsKey = Enum.KeyCode.R, DetailsPad = Enum.KeyCode.ButtonR3,
		},
	},
	-- The shop. kind "ability" (takes the dash slot) or "skin" (hammer look); no price = not for sale;
	-- role, detail: an ability's page in the shop (its numbers come from AbilityRules.facts);
	-- case = true: comes from cases.
	Items = {
		dash = { kind = "ability", name = "Dash", blurb = "A quick burst. Brief invulnerability.",
			role = "MOVE", detail = "Burst the way you're moving. Hammers pass straight through you for the first instant, so a well-timed dash dodges a swing." },
		blink = { kind = "ability", name = "Blink", price = 1500, blurb = "Teleport a short way, instantly.",
			role = "MOVE", detail = "Vanish and reappear further along the way you're moving. It's instant, but walls stop you and nothing protects you when you land." },
		grapple = { kind = "ability", name = "Grapple", price = 3500, blurb = "Hook a wall or floor and reel in.",
			role = "MOVE", detail = "Fire a hook at the wall or floor you're aiming at and get reeled in fast. If you miss, it's ready again almost at once." },
		shockwave = { kind = "ability", name = "Shockwave", price = 2000, blurb = "Stamp: push everyone near you back.",
			role = "CONTROL", detail = "Stamp the ground and shove the enemies around you away. Nobody is knocked out and a carrier keeps the bomb, but it clears a path." },
		-- tile: a shorter name for the HUD tile and the touch button.
		rewind = { kind = "ability", name = "Rewind", price = 2500, blurb = "Snap back to where you were 2 s ago.",
			role = "ESCAPE", detail = "Snap back to where you stood a moment ago. Swing in, then be gone. A ghost marks the spot first, so enemies can see it coming." },
		barricade = { kind = "ability", name = "Barricade", price = 1500, blurb = "Raise a big steel wall: 12 s or 3 hammer hits.",
			role = "DEFEND", detail = "Raise a steel wall in front of you that blocks everyone. Enemies can jump it or break it with their hammers. It can't go up beside a goal." },
		pad = { kind = "ability", name = "Launch Pad", tile = "Pad", price = 1500, blurb = "Drop a pad that throws anyone into the air.",
			role = "MOVE", detail = "Drop a pad that throws anyone who steps on it high into the air, perfect for setting up a slam. Anyone can ride it, even the bomb carrier. An enemy hammer hit breaks it." },
		tether = { kind = "ability", name = "Tether", price = 3500, blurb = "Chain an enemy to you for 2 s.",
			role = "CONTROL", detail = "Chain the enemy in your sights so they can't get away from you. You walk slower while it holds. A parry or a dash breaks it, but a bomb carrier can do neither." },
		slick = { kind = "ability", name = "Oil Slick", tile = "Slick", price = 1000, blurb = "Spill a trail of oil: enemies slide and can't turn.",
			role = "CONTROL", detail = "Spill a trail of oil behind you as you run. Enemies on it can barely steer, running or skidding." },
		throw = { kind = "ability", name = "Hammer Throw", tile = "Throw", price = 7500, blurb = "Stagger and slow an enemy from range.",
			role = "CONTROL", detail = "Hurl your hammer: it stuns and slows the first enemy it hits and breaks a carrier's shield. You can't swing until it's back, sooner on a hit. It can be parried." },
		mine = { kind = "ability", name = "Snare Mine", tile = "Mine", price = 1000, blurb = "Plant hidden mines that root enemies. 3 charges.",
			role = "TRAP", detail = "Plant up to three mines that enemies can barely see. Each roots the first enemy to come close, then slows them. An enemy hammer hit destroys a mine." },
		classic = { kind = "skin", name = "Classic", rarity = "Common", blurb = "The standard hammer." },
		-- source: how to get an item that is never sold.
		corebreaker = { kind = "skin", name = "Core Breaker", rarity = "Exclusive", source = "DAY 7", blurb = "Daily reward. A captive bomb core." },
	},
	StarterItems = { "dash", "classic" },
	TutorialCoins = 250, -- for finishing the tutorial, once per player
	UnlockAll = { [202186284] = true }, -- user ids that own every item (the developer)
	DefaultAbility = "dash",
	DefaultSkin = "classic",
}

-- Unreleased case art stays out of Items, including the developer unlock and the server buy/equip paths.
do
	local skins, shop = Config.HammerSkins, Config.Progress
	local catalogue: { [string]: any } = {}
	local ids: { [string]: number } = Config.Art.HammerIds
	local models: { [string]: string } = skins.Models
	local styles: { [string]: typeof(skins.Styles.classic) } = skins.Styles
	local items: { [string]: any } = shop.Items
	local released = {}
	local function register(id: string, name: string, rarity: string, blurb: string,
		head: string, trim: string, seam: string, tail: string)
		local item = {
			kind = "skin", name = name, rarity = rarity, case = rarity ~= "Exclusive", blurb = blurb,
			source = if rarity == "Exclusive" then "UNAVAILABLE" else nil,
		}
		catalogue[id] = { item = item, trim = Color3.fromHex(trim) }
		models[id] = "Hammer_" .. id
		local style = table.clone(skins.Styles.classic)
		style.Head, style.Seam, style.Tail = Color3.fromHex(head), Color3.fromHex(seam), Color3.fromHex(tail)
		styles[id] = style
		-- Exclusives are never sold or rolled, so they join Items (and the developer unlock) even before
		-- their model is uploaded; until then they repaint the standard hammer.
		if (ids[id] > 0 and item.case) or rarity == "Exclusive" then
			items[id] = item
			table.insert(released, id)
		end
	end

	register("rivet", "Rivet Roller", "Common", "Packs the pitch flat.",
		"576675", "A2ACBB", "8794A8", "F2EBDD")
	register("dogbone", "Fetch", "Common", "Good luck getting it back.",
		"A39A88", "957C65", "FFF0D4", "ACB4C6")
	register("ladle", "Soup Service", "Common", "One serving per swing.",
		"6A798A", "C09A3A", "92A2B7", "FFF1BA")
	register("stopper", "Drain Crew", "Common", "Clears stubborn blockages.",
		"B68B61", "883665", "A262A4", "FF9FCB")
	register("hotdog", "Stadium Frank", "Rare", "Mustard comes standard.",
		"B63F23", "B8702A", "E0A400", "FFE3AD")
	register("melon", "Rind Rebound", "Rare", "Mind the seeds.",
		"EE5471", "459961", "FF8FA5", "A7FFCA")
	register("sucker", "Sugar Spin", "Rare", "Dentist on standby.",
		"C23E8E", "B98CAB", "FF88D5", "FFF6E8")
	register("topiary", "Park Patrol", "Rare", "Trimmed for match day.",
		"895033", "46B47B", "40CD99", "BCFFDC")
	register("floodlight", "Night Shift", "Rare", "Last one out gets the lights.",
		"C07E1C", "C98F2A", "FFE78B", "FFFDF2")
	register("piepress", "Crust Crusher", "Epic", "Who took a slice?",
		"D4752F", "823153", "F6A76A", "FFE4AF")
	register("coil", "Coil Skip", "Epic", "Static with a kick.",
		"4431A3", "AC99FF", "9286FF", "EEF2FF")
	register("sundial", "Overtime", "Epic", "Stopped at sudden death.",
		"25405B", "5E9DB0", "98DAFE", "C9CFDA")
	register("sprout", "Full Bloom", "Epic", "Grown under floodlights.",
		"D44491", "EBA4CF", "C495FF", "FF84C1")
	register("sonar", "Echo Array", "Epic", "Hear it twice.",
		"126C7D", "45B894", "41DEDE", "BCEFFF")
	register("binary", "Split Orbit", "Legendary", "Two moons, one swing.",
		"392963", "C490FF", "BF95FF", "FFF4CF")
	register("kiln", "Kiln Crown", "Legendary", "Fresh off the line.",
		"9A4926", "E89A57", "FFA339", "FFF8EE")
	register("prism", "Sky Fold", "Legendary", "Catches the last light.",
		"545BBA", "3FB4C6", "60E3FF", "D4B9FF")
	register("tempest", "Cloud Nine", "Legendary", "Forecast calls for overtime.",
		"6688B7", "FFBF29", "C9E6FF", "FFEA66")
	register("skipper", "Rink Captain", "Exclusive", "The crowd taught it to clap.",
		"81CACA", "F782AB", "76E9CC", "FFA0C9")
	register("victorylap", "Victory Lap", "Exclusive", "Take the stands with you.",
		"352972", "F6B946", "FFD996", "FFFBEA")
	skins.Catalogue = catalogue

	-- Preserve the existing order within each tier, then append its released designs.
	local ordered = {}
	for _, tier in skins.Rarities do
		for _, group in { shop.SkinOrder, released } do
			for _, id in group do
				if items[id].rarity == tier.title then
					table.insert(ordered, id)
				end
			end
		end
	end
	shop.SkinOrder = ordered
end

-- Abilities that replace Dash (server/Combat useAbility; Config.Progress.Items; client Input, Fx). They
-- share the dash's cooldown slot and its refresh on a goal, and on a K.O. unless ResetOnKO is false.
-- Sidegrades: each trades something for what it adds.
Config.Abilities = {
	-- Blink: an instant teleport of Distance studs (stops at walls). No invulnerability. Until 2026-12-15
	-- it was a 0.15 s shimmer and a fast push (16 nominal, ~19 studs measured; Dash lands ~16).
	-- Its path is walked in StepLength pieces, climbing at most StepHeight in each; HeadHeight is above the root.
	blink = { Cooldown = 9, Breaks = true, Windup = 0, Distance = 22, StepLength = 1, StepHeight = 1.5, HeadHeight = 1.7 },
	-- Grapple: hook the first wall or floor within Range along your aim (at most MaxPitch up or down, and
	-- at most MaxRise studs above you: playtest 2026-12-13, aimed straight up it hooked the dressing and
	-- flew 42 studs high) and reel in at Speed with a little Lift. A miss costs MissCooldown. MaxTime
	-- must cover Range / Speed, or a long hook drops you short.
	grapple = { Cooldown = 10, Aim = "look", Breaks = true, Range = 45, Speed = 70, Lift = 6, MaxTime = 0.65, MissCooldown = 1, MaxPitch = 40, MaxPitchDown = 60, MaxRise = 10 },
	-- Shockwave: a floor-ring wind-up, then enemies within Radius (and Height) are pushed back: no K.O.,
	-- no stun, and a carrier keeps the bomb. A K.O. doesn't refresh it (Radius was 8 until 2026-12-15).
	shockwave = { Cooldown = 12, ResetOnKO = false, Windup = 0.25, Radius = 22, Height = 8, PushSpeed = 60, PushTime = 0.3, Lift = 18 }, -- ~18 studs of push. 2026-12-16: 42/0.2/5 (~8 studs) -> 48/0.25/7 (Codex) -> this (still too weak)
	-- 2026-12-16: seven more (server/Abilities, Rules/AbilityRules). First numbers, not balanced yet.
	-- Aim: what the client sends (client/Input): "look" the camera's look, "target" what the crosshair
	-- points at, "flat" the camera's heading; none: the move direction. Breaks: using it slips a tether.
	-- What stays in the world goes with a goal, the end of play or its owner leaving, one per owner.

	-- Rewind: after Windup (a ghost shows where), back to where you were Age seconds ago. MinAge: too
	-- soon after a spawn there is nowhere to go.
	rewind = { Cooldown = 10, Windup = 0.15, Age = 2, MinAge = 0.5, SampleEvery = 0.1, Breaks = true },
	-- Barricade: a solid wall Ahead studs in front. Blocks everyone; jumpable (a jump clears ~9 studs).
	-- Hits enemy hammer blows (a swing or a thrown hammer that reaches it) break it. Bodies within
	-- PushPad of it are nudged off as it rises. The model (Config.Art.BarricadeId) is built at this
	-- Width and Height. 2026-12-16: 10x4 for 3 s, one hit -> 14x6 for 4 s (Codex) -> this.
	barricade = { Cooldown = 16, ResetOnKO = false, Aim = "flat", Duration = 12, Hits = 3, Ahead = 7, Width = 22, Height = 8, Depth = 1, PushPad = 1.2, PushSpeed = 26, PushTime = 0.12, GoalGap = 12, -- GoalGap > Width / 2, so even side-on it misses the ring
		Sunk = 2, -- studs of it below the floor, so there is no gap on a ramp
		BotHop = 3, -- a bot walking at it jumps from this close
	},
	-- Launch pad: anyone who steps on it, enemies and the carrier too, is thrown up and the way it
	-- points, and may slam. An enemy swing that reaches it breaks it. Up stays under Presses.RiseSpeed
	-- and Forward within AntiCheat.CarrierMaxSpeed, or a launched carrier drops the bomb.
	pad = { Cooldown = 14, Aim = "flat", Duration = 6, Ahead = 4, Radius = 3, Height = 1.5, Up = 55, Forward = 40, Time = 0.16, Again = 1, GoalGap = 3 },
	-- Tether: the enemy nearest the crosshair within HalfAngle and Range can't get further than Leash
	-- from you. You walk at HolderSpeed. Their parry or dash ability breaks it; so do a stun, a K.O. or
	-- you taking the bomb. PullMax stays under the carrier's anti-cheat cap. Snap: so far out (studs) it breaks.
	tether = { Cooldown = 13, ResetOnKO = false, Aim = "target", Windup = 0.2, Range = 30, HalfAngle = math.rad(14), Duration = 2, Leash = 12, PullGain = 6, PullMax = 26, HolderSpeed = 0.6, MissCooldown = 4, Snap = 40 },
	-- Oil slick: enemies on it steer at Grip studs/s per second (walking normally turns at once), and so
	-- does an enemy skid across it, which gains no speed from the oil.
	slick = { Cooldown = 12, ResetOnKO = false, Duration = 6, Radius = 7, Height = 2,
		-- then a trail: for TrailTime s a TrailRadius puddle every TrailSpacing studs you move (each lasts Duration)
		TrailTime = 4, TrailRadius = 8, TrailSpacing = 3, TrailMax = 30,
		TrailReach = 1.5, -- feet at most this far above the floor (no oil from the air)
		TrailJump = 12, -- moved further than this in a frame: a teleport, the trail restarts there
		Grip = 10, MaxSpeed = 40, CarrierMaxSpeed = 29, Color = Color3.fromRGB(16, 14, 22) },
	-- Hammer throw: straight, stopped by walls. Staggers (Stun) and slows the first enemy, and breaks a
	-- carrier's shield. Parryable. You have no hammer for Disarm seconds, or HitReturn if it hits someone
	-- (both from the release; HitReturn must cover Range / Speed). A throw that hits someone costs
	-- HitCooldown instead of Cooldown (both from the press); a miss, a wall or a parry costs all of it.
	throw = { Cooldown = 12, HitCooldown = 6, ResetOnKO = false, Aim = "target", Windup = 0.25, Range = 45, Speed = 120, Radius = 2.2, BodyHalf = 2, MaxPitch = math.rad(40), Stun = 0.5, Slow = 0.6, SlowTime = 1.5, Disarm = 1.5, HitReturn = 0.75 },
	-- Snare mine: armed after Arm seconds, roots the first enemy on it (they can still swing and parry),
	-- then slows them to Slow for SlowTime. Any enemy swing that reaches it destroys it. Charges: how many
	-- you can set in a row (and have standing); they come back one at a time, one per Cooldown.
	-- EnemyFade: its transparency on enemy screens, where it doesn't blink or tick either.
	mine = { Cooldown = 9, Charges = 3, ResetOnKO = false, Arm = 1, Duration = 30, Radius = 5, Height = 2, Root = 0.8, Slow = 0.5, SlowTime = 0.5, EnemyFade = 0.93 },
}

return Config
