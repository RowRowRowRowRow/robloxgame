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
	Shop_Try = 2,
	Progress_Request = 4,
	Case_Open = 3,
	Progress_Claim = 2,
	Progress_Settings = 5,
	Default = 10,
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
	Names = { "Bonk", "Fuse", "Kaboom", "Mallet", "Sparky", "Thud", "Boomer", "Wick" },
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
	ArtLookDownLift = 0.3, -- the art hammer rises less: its idle shaft crosses the crosshair above ~0.6
}

-- Carrying the bomb: purely visual (client), on top of the bomb rules above (pickup by touch,
-- Bomb Bash, drops, goals). The bomb's look in the world, the carrier's colour and head marker, and
-- the first-person carry view (client/CarryView, client/BombVisuals). Sizes in studs, times in s.
Config.Carry = {
	CarrierColor = Color3.fromRGB(255, 140, 0), -- the carrier's first-person arms and drop sparks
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
	-- An electric glow round the screen edges while you carry: a bright flash on pickup that settles,
	-- flickering, with quick crackles and a thin hot inner edge.
	GlowPeak = 0.2, -- edge transparency at the pickup flash (0 opaque, 1 none)
	GlowCarry = 0.6, -- edge transparency while carrying (0.8 until 2026-12-11)
	GlowSettle = 0.6, -- seconds from the flash to the carry glow
	GlowWidth = 0.22, -- of the screen height, each edge
	GlowFlicker = 0.04, -- random transparency jitter each frame, per edge (0.12 felt too busy)
	CrackleRate = 1.5, -- crackles per second, per edge (on average)
	CrackleStrength = 0.4, -- how much brighter a crackle flashes
	CrackleTime = 0.07,
	GlowCoreColor = Color3.fromRGB(255, 236, 140), -- the hot inner edge and crackles (yellow-white)
	GlowCoreWidth = 0.3, -- of the glow band
}

-- The art-sprint models (art/, docs/ART_SPRINT_REPORT.md), uploaded as Model assets and loaded at
-- server start (server/ArtAssets): the hammer every character holds and the first-person hammer,
-- the bomb's look, and the goals. Purely visual; false (or a failed load) keeps the code-built looks.
Config.Art = {
	Enabled = true,
	FloorMaterial = "ArenaDeck", -- the floors' MaterialVariant in MaterialService (default.project.json; art/scripts/arena_floor.py)
	ImportScale = 0.01, -- the FBX files import 100x too big (1 Blender unit read as 1 cm)
	BombId = 118199499826886, -- v2 (2026-12-12 afternoon): closed riveted shell, ring B spins; v1 was 112634774465131
	HammerId = 108258368970977, -- the orange one; team colours are painted on at use
	GoalId = 119103228089827, -- the orange one
	BarricadeId = 84182550719866, -- art/scripts/barricade.py, built for Abilities.barricade Width 22, Height 8, Sunk 2 (14x6 was 90320826105258); 0 keeps the plain block
	HammerCoreBreakerId = 113749389467344, -- art/scripts/hammer_core_breaker.py; 0 uses the standard hammer
	-- BR_Hammer_<key>.fbx. Enter uploaded model IDs here. Both new Exclusives stay withheld.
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
		binary = 129409087451205,
		kiln = 135652543767702,
		prism = 95287320971611,
		tempest = 130721181866432,
		skipper = 124915017290434,
		victorylap = 78993198362988,
	},
	-- Arena decor (art/scripts/presses.py and foundry_export.py), one Model per Blender
	-- collection. Size and Centre are each model's bounds in studs, relative to the pitch origin (from the
	-- export log): the importer shrinks big models to fit its 2048-stud part limit, so the loader scales
	-- by Size instead of ImportScale. Display only; if any piece fails, the code-built dressing stays.
	Presses = { -- bounds from art/scripts/presses.py. Populate all four IDs together.
		{ name = "Beds", id = 101932585756868, size = Vector3.new(96, 8.042, 68.186), centre = Vector3.new(0, 4.021, 0) },
		{ name = "Gantry", id = 110379754884167, size = Vector3.new(72, 62.56, 157), centre = Vector3.new(0, 31.28, 0) },
		{ name = "Floor", id = 135460506695851, size = Vector3.new(141.468, 0.077, 119.4), centre = Vector3.new(0, 0.0015, 0) },
		{ name = "Surround", id = 101802202854559, size = Vector3.new(186, 42.5, 162), centre = Vector3.new(0, 21.25, 0) },
	},
	Foundry = {
		-- `drop`: parts left out once placed (the deck material has its own panel joints).
		{ name = "Floor", id = 111287446483429, size = Vector3.new(170, 0.06, 128), centre = Vector3.new(0, 0.03, 0), drop = "DF_PanelSeams" },
		{ name = "Walls", id = 111843399877176, size = Vector3.new(166, 17, 184), centre = Vector3.new(0, 8.5, 0) },
		{ name = "Machinery", id = 79449470506005, size = Vector3.new(206.967, 57.5, 184.967), centre = Vector3.new(0, 28.75, 0) },
		{ name = "CrucibleCore", id = 73215401562750, size = Vector3.new(193.27, 37.093, 171.439), centre = Vector3.new(0, 40, 0) },
	},
	-- The lobby and practice-room dressing (Codex's "rooftop oval", art/lobby/codex, exported by
	-- art/lobby/integration/export_lobby.py). Same fields as Foundry; size/centre relative to the lobby
	-- origin (0, 0, 250) or the practice origin (-250, 0, 250). Display only: World.dressVenues lays it
	-- over the code-built rooms, whose floors, walls, spawn, triggers and prompts stay as they are.
	Lobby = {
		{ name = "Plaza", id = 130625383106328, -- v2 (2026-12-17): without the RUSH word on the spawn pad
			size = Vector3.new(80, 0.155, 60), centre = Vector3.new(0, 0.078, 0) },
		{ name = "Crown", id = 133953290230779, size = Vector3.new(70.59, 8.777, 52.826), centre = Vector3.new(0, 24.331, 0.01) },
		{ name = "Arena", id = 119609679560643, -- v2 (2026-12-15): without the sample scoreboard; the vote stands are gone too
			size = Vector3.new(40, 20.27, 11.55), centre = Vector3.new(0, 9.865, 27.225) },
		{ name = "Portal", id = 113431217077089, size = Vector3.new(7.97, 11.9, 16), centre = Vector3.new(-36.765, 5.95, 0) },
		-- The leaderboard: Codex's "Split Wing" kit (art/leaderboard, docs/LEADERBOARD_CODEX.md; picked 2026-12-13)
		-- at 0.85 scale, in place of the old RUSH LEGENDS piece (103603410891737). Its screen is the live board.
		{ name = "Leaderboard", id = 94082818021619, size = Vector3.new(11.356, 22.083, 35.13), centre = Vector3.new(36.937, 11.042, 0) },
		-- The Club (RUSH TERMINAL sign, 73015034898771) was taken out on 2026-12-17.
		{ name = "Stadium", id = 88349714176074, size = Vector3.new(94.135, 31.15, 74.135), centre = Vector3.new(0, 15.575, 0) },
		{ name = "Gallery", id = 104406776842215, size = Vector3.new(94, 22.4, 74), centre = Vector3.new(0, 10.4, 0) },
	},
	Practice = {
		{ name = "Training", id = 85620996612092, -- v2 (2026-12-13): without the DASH/SPAR/SCORE words
			size = Vector3.new(131.625, 31.15, 84), centre = Vector3.new(0, 15.575, 0) },
	},
	-- The indoor halls (art/scripts/halls.py; server/Hall.luau), one model each, relative to the venue
	-- origin (Config.Halls). Lamp lenses are parts named "Hall<Name>Lamp<i>__glow_white": Hall lights them.
	Halls = {
		Rect = { name = "Rect", id = 95938108591434, size = Vector3.new(236, 124, 209.067), centre = Vector3.new(0, 60, 0) },
		Plus = { name = "Plus", id = 78132613651814, size = Vector3.new(204, 122, 204.986), centre = Vector3.new(0, 59, 0) },
		Lobby = { name = "Lobby", id = 96694179691231, size = Vector3.new(112, 56, 92.406), centre = Vector3.new(0, 26, 0) },
		Practice = { name = "Practice", id = 99952268944453, size = Vector3.new(152, 56, 104.499), centre = Vector3.new(0, 26, 0) },
	},
	-- The first-person gauntlets (gear v3, orange; team colour painted on): hammer grip, left and
	-- right hands, and the right hand under the carried bomb (client ViewModel and CarryView).
	Gauntlets = { GripL = 98617470004537, GripR = 117468054866387, Cradle = 110601518391824 },
	-- The lobby's landmark: the bomb template (BombId) hung in the Crown, relative to the lobby origin.
	LobbyCore = { centre = Vector3.new(0, 17.75, 1.0), diameter = 10.7 },
	-- The lobby's featured stand, one Blender model per build (Config.Progress.Featured.Version): Claude's
	-- art/scripts/featured_claude.py, Codex's art/scripts/featured_codex.py. Parts are named "<Piece>__<look>"
	-- (ArtAssets FOUNDRY_LOOK keys). size/centre: the model's bounds about the stand's base (the floor under
	-- it, front toward Featured.Face), as for the decor sets. turn: radians about Y (math.pi for a model whose
	-- front faced Blender -Y: the import turns it away).
	-- id 0: the build draws its code-built stand. Loaded into ReplicatedStorage.ArtAssets as `name`.
	Featured = {
		Claude = { name = "FeaturedClaude", id = 127928061958812, size = Vector3.new(21.625, 14.481, 15.5), centre = Vector3.new(0.0625, 7.2219, 0.5), turn = math.pi }, -- 1.25x the Blender size
		Codex = { name = "FeaturedCodex", id = 114832970692129, size = Vector3.new(15.85072, 13.98387, 8.105), centre = Vector3.new(0, 6.991935, -0.0525), turn = math.pi },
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
	Lobby = { origin = Vector3.new(0, 0, 250), halfX = 52, halfZ = 42, height = 40, accents = { "Violet", "CoreGold", "Orange", "Blue" }, lampLights = true },
	Practice = { origin = Vector3.new(-250, 0, 250), halfX = 72, halfZ = 48, height = 40, accents = { "Violet", "Violet", "Violet", "Violet" }, lampLights = true },
	WallThickness = 4,
	PilasterSpacing = 24, -- studs between wall columns and between roof trusses
	BandHeight = 0.32, -- the neon band, as a fraction of the hall height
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
	DrawDelay = 0.25, -- seconds; stat changes this close together share one redraw of the board
	BoardRows = 3,
	-- On the leaderboard's screen (Config.Art.Lobby "Leaderboard"; lobby origin 0,0,250; it faces -X):
	-- three columns, the note across the bottom (Zones: x, y, width, height as fractions of the board).
	Board = {
		Centre = Vector3.new(38.24, 12.155, 250),
		Size = Vector2.new(26.35, 7.65),
		Facing = Vector3.new(-1, 0, 0),
		Zones = {
			kos = { 0.03, 0.05, 0.3, 0.74 },
			wins = { 0.35, 0.05, 0.3, 0.74 },
			level = { 0.67, 0.05, 0.3, 0.74 },
			note = { 0.03, 0.83, 0.94, 0.13 },
		},
	},
	-- The top three by Field stand on the leaderboard's podiums as their own avatars (server/PlayerStats),
	-- facing the lobby. Spots: the tops of podiums 1, 2 and 3 (world positions: lobby origin 0,0,250 added).
	-- The name and count are on a plaque (PlaqueSize studs) in front of each podium: its centre PlaqueOffset
	-- out along Facing and PlaqueHeight up, leaning back PlaqueTilt degrees.
	Podiums = {
		Field = "wins",
		Unit = "WINS",
		Spots = { Vector3.new(33.733, 2.848, 250), Vector3.new(33.733, 2.355, 244.781), Vector3.new(33.733, 1.913, 255.219) },
		Facing = Vector3.new(-1, 0, 0),
		PlaqueSize = Vector2.new(5, 1.4),
		PlaqueOffset = 3.5,
		PlaqueHeight = 0.35,
		PlaqueTilt = 65,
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
	ShoulderAngle = math.rad(70), -- both arms pitched forward round the bomb
	ArmsIn = math.rad(15), -- arms turned in so the hands press the bomb's sides
	ElbowAngle = math.rad(10), -- forearms bent a little up under it
	WaistLean = math.rad(8), -- upper body leans back against the weight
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
	RewindCharge = { id = "rbxassetid://98583737907619", volume = 0.45, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 0.35 }, -- reversed swell over the 0.3 s wind-up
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
	CoreBreakerEquip = { id = "rbxassetid://ID_CoreBreakerEquip", volume = 0.55, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 1.15 }, -- Core Breaker: equipped (only you hear it)
	CoreBreakerSwing = { id = "rbxassetid://ID_CoreBreakerSwing", volume = 0.55, speed = 1, pitchJitter = 0.04, volumeJitter = 0.06, maxDuration = 0.45 }, -- Core Breaker: your swing, in place of SwingWindup
	CoreBreakerSlam = { id = "rbxassetid://ID_CoreBreakerSlam", volume = 0.6, speed = 1, pitchJitter = 0.04, volumeJitter = 0.06, maxDuration = 1.06 }, -- Core Breaker: layered over SlamImpact
	CoreBreakerKoBuild = { id = "rbxassetid://ID_CoreBreakerKoBuild", volume = 0.7, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 1.02, hearDistance = 160 }, -- Core Breaker K.O.: plates lock on, the core beats three times
	CoreBreakerKoBreach = { id = "rbxassetid://ID_CoreBreakerKoBreach", volume = 0.85, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 0.78, hearDistance = 160 }, -- Core Breaker K.O.: the core breaches
	CoreBreakerKoAfter = { id = "rbxassetid://ID_CoreBreakerKoAfter", volume = 0.5, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 1.1, hearDistance = 160 }, -- Core Breaker K.O.: smoke, embers, settling debris
	RinkCaptainEquip = { id = "rbxassetid://ID_RinkCaptainEquip", volume = 0.55, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 0.94 }, -- Rink Captain: equipped (only you hear it)
	RinkCaptainSwing = { id = "rbxassetid://ID_RinkCaptainSwing", volume = 0.55, speed = 1, pitchJitter = 0.04, volumeJitter = 0.06, maxDuration = 0.56 }, -- Rink Captain: your swing, in place of SwingWindup
	RinkCaptainSlam = { id = "rbxassetid://ID_RinkCaptainSlam", volume = 0.6, speed = 1, pitchJitter = 0.04, volumeJitter = 0.06, maxDuration = 1.04 }, -- Rink Captain: layered over SlamImpact
	RinkCaptainKoFreeze = { id = "rbxassetid://ID_RinkCaptainKoFreeze", volume = 0.7, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 1.07, hearDistance = 160 }, -- Rink Captain K.O.: the hit freezes into an ice block
	RinkCaptainKoShatter = { id = "rbxassetid://ID_RinkCaptainKoShatter", volume = 0.85, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 0.93, hearDistance = 160 }, -- Rink Captain K.O.: the block shatters, confetti, the crowd erupts
	RinkCaptainKoAfter = { id = "rbxassetid://ID_RinkCaptainKoAfter", volume = 0.5, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 1.6, hearDistance = 160 }, -- Rink Captain K.O.: ice chunks settle, the cheer fades
	VictoryLapEquip = { id = "rbxassetid://ID_VictoryLapEquip", volume = 0.55, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 1.07 }, -- Victory Lap: equipped (only you hear it)
	VictoryLapSwing = { id = "rbxassetid://ID_VictoryLapSwing", volume = 0.55, speed = 1, pitchJitter = 0.04, volumeJitter = 0.06, maxDuration = 0.52 }, -- Victory Lap: your swing, in place of SwingWindup
	VictoryLapSlam = { id = "rbxassetid://ID_VictoryLapSlam", volume = 0.6, speed = 1, pitchJitter = 0.04, volumeJitter = 0.06, maxDuration = 0.77 }, -- Victory Lap: layered over SlamImpact
	VictoryLapKoPodium = { id = "rbxassetid://ID_VictoryLapKoPodium", volume = 0.7, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 1.18, hearDistance = 160 }, -- Victory Lap K.O.: the podium rises, a drum roll
	VictoryLapKoTrophy = { id = "rbxassetid://ID_VictoryLapKoTrophy", volume = 0.85, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 0.73, hearDistance = 160 }, -- Victory Lap K.O.: trophy fanfare and fireworks
	VictoryLapKoAfter = { id = "rbxassetid://ID_VictoryLapKoAfter", volume = 0.5, speed = 1, pitchJitter = 0, volumeJitter = 0, maxDuration = 1.9, hearDistance = 160 }, -- Victory Lap K.O.: ticker tape and applause fade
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
	EmberHit = { id = "rbxassetid://98435406279787", volume = 0.35, speed = 1, pitchJitter = 0.05, volumeJitter = 0, maxDuration = 0.55 }, -- skin layers on a K.O. (HammerSkins.HitSounds)
	OrbitTick = { id = "rbxassetid://116363605903502", volume = 0.16, speed = 1.8, pitchJitter = 0, maxDuration = 0.075 }, -- clipped FrostHit
	FrostHit = { id = "rbxassetid://116363605903502", volume = 0.4, speed = 1, pitchJitter = 0.05, volumeJitter = 0, maxDuration = 0.45 },
	ThunderHit = { id = "rbxassetid://112398881100093", volume = 0.35, speed = 1, pitchJitter = 0.05, volumeJitter = 0, maxDuration = 0.55 },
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
	BombOutlineThickness = 0.45, -- studs of glowing rim drawn around the bomb
	BombOutlineBrightness = 2.5, -- >1 makes the unlit rim glow
	-- The current carrier: drawn through walls so everyone can find the bomb holder, in their own
	-- side's colour (lightened) with an electric-gold rim (the head marker was removed 2026-12-12).
	CarrierFillLighten = 0.3, -- side colour toward white
	CarrierFillTransparency = 0.3,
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
	IvoryPaint = Color3.fromRGB(168, 162, 150), -- hammer ivory: WarmWhite washes out under the arena lights and bloom
}

-- Four jaws lock round the core. Their gold rails tear away on the last hit.
Config.ShieldFx = {
	DropWait = 0.06, -- attribute cleared without a cue: allow the carrier tag to follow
	Radius = 4.5, -- leave room for the carried core even in profile
	JawSize = Vector3.new(1.28, 2.6, 0.76),
	Tilt = math.rad(17),
	Hover = 0.09,
	HoverRate = 3,
	RimOff = 0.84, -- outline transparency, leaving the team fill through walls
	HitTime = 0.18, -- a charge spent with at least one left
	HitRecoil = 0.24,
	BreakTime = 0.72,
	PinchTime = 0.07,
	ThrowSpeed = 26, -- studs/s sideways
	Lift = 17, -- studs/s for the upper jaws
	LowerLift = 4,
	Gravity = 86,
	Bounce = 0.36,
	Floor = -1.75, -- height of a plate's centre relative to the root at the hit
	Spin = math.rad(410), -- radians/s
	Drag = 0.45,
	CableTime = 0.23,
	CableWidth = 0.22,
	FadeStart = 0.65, -- fraction of flight
	-- The split clamp follows the body while the actual plates fly free.
	BracketSize = Vector2.new(15.2, 5.8), -- open span in studs
	BracketMin = 0.19, -- minimum width in screen heights
	BracketSnap = 0.18, -- seconds from impact to fully open
	BracketFade = 0.4, -- start of the fade, in seconds
	CatchSize = Vector3.new(0.74, 1.52, 0.4), -- each half of a bare catch
	CatchRadius = 3.35,
	CatchDrop = 0.55, -- how far the empty catches sag during the slow
	EdgeReach = 0.235, -- maximum inward reach on each side, in screen widths
	ShoulderReach = 0.07, -- keep the world split visible over the shoulder
	EdgeHeight = 0.32, -- each half, in screen heights
	EdgeTilt = 11, -- degrees
	EdgeTurn = 24,
	EdgeTravel = 0.12,
	EdgeRelease = 0.14, -- hold the split for a beat before throwing it out
	EdgeGlow = 0.55, -- fraction of the normal carry glow while locked
	HudPunch = 1.42, -- peak scale of the SHIELD BROKEN plate
	HudSettle = 0.31,
	NearFade = 2, -- hide flying parts close to the camera
	Kick = Vector3.new(0.12, -0.48, 0.32),
	KickTime = 0.19,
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
	PulseWidth = 0.04,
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
	BoltLife = 0.11,
	BoltWidth = 0.13,
	BoltPath = { Vector3.new(-1, 4, 0), Vector3.new(0.4, 2, 0), Vector3.new(-0.6, 2, 0), Vector3.zero },
	-- Hammer tiles (client/RarityFx: locker, case reel and results). Common to Epic stay static; these two
	-- get a sheen sweeping across (Sheen: its strongest opacity; one pass of Sweep seconds every Period)
	-- and a light travelling round the border (Spin: degrees a second, Breathe: brightness pulses a second).
	-- Shared card face. Strength mixes the centre towards its paint, with dark caption bands.
	TileFill = {
		Base = paint.Gunmetal, Normal = paint.PlateShade, Selected = paint.PlateLight,
		Header = 0.13, Foot = 0.18, EdgeShade = 0.42, Outline = 1.5, StillGlow = 0.3,
		Tiers = {
			Common = { Color = paint.WarmWhite, Strength = 0.38 },
			Rare = { Color = paint.Mint, Strength = 0.66 },
			Epic = { Color = paint.Periwinkle, Strength = 0.81 },
			Legendary = { Color = paint.CoreGold, Strength = 0.91 },
			Exclusive = { Color = paint.Orchid, Strength = 1 },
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
	-- Legendary and Exclusive skin effects (client/SkinFx, ported from prototypes/skin_fx). Legendaries:
	-- an idle aura, extras on the swing trail and a hit burst (a K.O. plays the hit). Exclusives also get
	-- a K.O. finisher. Particle specs: { size, lifetime, speed, spread angle, vertical acceleration }.
	Fx = {
		Textures = {
			Square = "rbxasset://textures/particles/SquareParticle.png",
			Star = "rbxasset://textures/particles/sparkles_main.dds",
			Fire = "rbxasset://textures/particles/fire_main.dds",
			Smoke = "rbxasset://textures/particles/smoke_main.dds",
		},
		Brightness = 3.5,
		WorldScale = 0.8, -- the world hammer (5.6 studs) next to the 7-stud prototype
		ViewScale = 0.4, -- the first-person viewmodel sits right at the camera
		ViewRate = 0.35, -- idle and swing emitters in first person
		IdleDistance = 90, -- idle auras switch off past this (studs from the camera)
		MaxActive = 4, -- contact effects alive at once
		ContactCap = 160, -- particles one contact may emit (Exclusive K.O.s are the biggest); low spec skips fireworks and the crowd wave
		LowContactCap = 48,
		Linger = 0.1, -- seconds a finished contact effect is kept before cleanup
		ExtraTrailLife = 1.6, -- a skin's own swing ribbons last this many times the normal trail
		LowMaxActive = 2,
		OrbitIdle = 3, LowOrbitIdle = 1, -- Split Orbit hammers that show their idle moons at once (nearest first)
		Glow = { Range = 6, Brightness = 1.8, Pulse = 0.42, Hz = 0.72, Swing = 2.1 },
		Arc = { Width = 1.18, ExclusiveWidth = 1.42, Alpha = 0.16, Shade = 0.38 },
		-- The shared K.O. flash plays first. A smaller echo follows the owner's returning grip.
		Impact = { Spec = { 0.26, 0.5, 9, 84, -25 }, Count = 4 },
		-- K.O. finishers (KoFinishers.luau), one per Legendary hammer except Cloud Nine (tempest.Eye).
		-- Atlas: a 2x2 sheet of 512px cells (art/scripts/finisher_textures.py). Times in seconds, sizes in studs.
		-- Still: the frame held under reduced motion.
		Ko = {
			Floor = 2.9, MinFloor = 1.6, MaxFloor = 4, Range = 12, Light = 1.6, Brightness = 1.6,
			-- crescent moon, eclipse corona, four-point star, ring
			binary = { Atlas = "rbxassetid://113297869991697", Time = 1.9, Still = 1.0,
				Meet = 0.8, Hold = 1.45, Radius = 3.6, Turns = 1.6, Tilt = 0.35, Moon = 2.9,
				Corona = 6.2, Ring = 12, Stars = 10, Chips = 14 },
			-- furnace grate (floor), flame tongue, glazed shard, ember
			kiln = { Atlas = "rbxassetid://98886560004378", Time = 2.0, Still = 0.85,
				Fire = 1.05, Grate = 7.5, Stack = 6.2, StackRadius = 1.9,
				Crown = 9, CrownRadius = 1.5, CrownHeight = 1.9, Shards = 10, Embers = 14 },
			-- kite facet, light beam, kite with tail, flare
			prism = { Atlas = "rbxassetid://136573946970316", Time = 2.1, Still = 0.8,
				Facets = 9, Fan = 3.3, Radius = 3.6, Size = 3.3, Release = 1.15, Fly = 2.4, Kite = 3.2 },
		},
		Signature = {
			Delay = 0.27, Time = 0.79, EchoDelay = 0.51, EchoTime = 0.55,
			Radius = 2.6, EchoRadius = 0.71, Grip = 0.88, Lift = 0.38,
			Open = 0.28, Fade = 0.57, Travel = 0.87, Scatter = 0.55,
			ViewDrop = 1.84, Face = -0.54, ViewLane = 0.44, Lane = 0.64,
			ViewPower = 2, TailAlpha = 0.18, Emission = 0.26, Shade = 0.4,
			Flare = 1.75, Haze = 2.6, EchoSpread = 0.66, LowCount = 3,
			FireJet = { Spec = { 2.85, 0.56, 6.8, 16, 1.3 }, Count = 5, Emission = 0.81, Brightness = 2.4 },
			Charge = { Spec = { 0.68, 0.46, 11.5, 35, -24 }, Count = 4, Emission = 0.69, Brightness = 2.15 },
		},
		kiln = {
			Stroke = { Shape = { 1, .97, .84, .65, .38, 0 }, Width = .81, Edge = .34 },
			Burst = { Count = 7, Rise = 1.47, Spread = 1.11, Drift = 0.21 },
			Accent = paint.Orange,
			Light = { Range = 7, Brightness = 3.8, Pulse = 0.45, Hz = 0.85 },
			Embers = { Spec = { 0.62, 1.15, 1.95, 65, 0.35 }, Rate = 26 },
			Sparks = { Spec = { 0.58, 0.47, 3.8, 120, -8 }, Rate = 40 },
			Hit = { Spec = { 0.78, 1.08, 12, 104, -23 }, Count = 30 },
		},
		-- Exclusive tier (client/ExclusiveFx): a textured swing trail, an idle aura with a mark under the
		-- holder's feet, a slam burst and a staged K.O. with 3D pieces, a floor mark that lingers and a
		-- flourish only the killer sees. Atlas: two 2x2 sheets, cells 0-7 (art/scripts/exclusive_textures.py).
		-- Times in seconds, sizes in studs. Ko.Name names the finisher (docs only; nothing shows text on a kill).
		-- Mist and Glints also dress the featured stand page. Standard for new Exclusives: docs/systems/exclusive-hammers.md.
		corebreaker = {
			Accent = paint.CoreGold, Exclusive = true, Paired = true,
			Atlas = { "rbxassetid://136143160518009", "rbxassetid://140552359932465" },
			Trail = "rbxassetid://88006458721594", TrailWidth = { 1.25, 1.1, 0.8, 0.45, 0 },
			Light = Color3.fromRGB(255, 190, 70), Hot = Color3.fromRGB(255, 244, 214),
			Floor = 5.5, Orbit = 2.6, Beat = 1.15, Shards = 3, Brightness = 1.6,
			-- shell plates converge into a cage, the core beats three times, then breaches
			Ko = { Name = "CORE BREACH", Time = 2.9, Linger = 4, Close = 0.55, Breach = 1.45, Shards = 14,
				Cage = 3, Core = 4.6, Flash = 16, Dome = 26, Blast = 22, Smoke = 10, Scorch = 11, Sparks = 70 },
		},
		skipper = {
			Accent = paint.Mint, Exclusive = true, Paired = true,
			Atlas = { "rbxassetid://75251693330469", "rbxassetid://121274222967226" },
			Trail = "rbxassetid://136888248434950", TrailWidth = { 1.1, 1.1, 0.95, 0.6, 0 },
			Light = Color3.fromRGB(150, 255, 225), Pink = Color3.fromRGB(255, 143, 200), Ice = Color3.fromRGB(120, 225, 215),
			Deep = Color3.fromRGB(30, 110, 120),
			Floor = 6, Orbit = 2.4, Brightness = 1.5,
			Mist = { Spec = { 2.25, 0.74, 0.42, 85, -1.6 }, Alpha = 0.79 },
			Glints = { Count = 7, Turn = 3.8 },
			-- an ice block freezes the hit under two spotlights, cracks and bursts into chunks and confetti
			Ko = { Name = "FREEZE FRAME", Time = 2.9, Linger = 3.8, Freeze = 0.55, Shatter = 1.25,
				Block = Vector3.new(4.6, 7, 4.6), Chunks = 14, Rink = 15, Confetti = 80, Snow = 18 },
		},
		victorylap = {
			Accent = paint.CoreGold, Exclusive = true, Paired = true,
			Atlas = { "rbxassetid://96229179075422", "rbxassetid://100519798037521" },
			Trail = "rbxassetid://78413636859021", TrailWidth = { 1.2, 1.15, 1, 0.65, 0 },
			Light = Color3.fromRGB(255, 215, 140), Navy = Color3.fromRGB(53, 41, 114), Brightness = 1.6,
			Floor = 5.5, Orbit = 2.6, Leaves = 7,
			-- a three-step podium rises under two spotlights, a trophy rises behind it, fireworks and ticker tape
			Ko = { Name = "PODIUM FINISH", Time = 3.1, Linger = 3.6, Rise = 0.6, Trophy = 11,
				Fireworks = 3, Tape = 30, Plaque = 12, Glitter = 60 },
		},
		-- Split Orbit: two moons circling the head in opposite directions; two tracks meet and split into chips.
		binary = {
			Accent = paint.Violet,
			Moons = { Size = 0.63, Radius = 2.1, Depth = 1.48, Lane = 0.76, Bob = 0.23, Period = 2.15, Halo = { 0.87, 0.38, 0, 0, 0 }, HaloRate = 8 },
			Wake = { Length = 1.28, Width = 0.38, Segments = 2 },
			ViewBurst = { Sparks = 6, Streaks = 6 }, -- scaled once by Performance
			Rails = { Width = 0.21, Lane = 0.78, Face = -0.55, Texture = nil,
				ViewDrop = 2.1, ViewLane = 0.58, ViewWidth = 0.16, ViewPower = 3 },
			-- Wait out the white ring, then reflect after the red K.O. ring.
			Mark = { KoDelay = 0.32, Lane = 2.25, Length = 3.5, Width = 0.44, Point = 1.35,
				Meet = 0.14, Time = 0.34, Travel = 2.8, Chip = 0.8, WhiteMix = 0.35 },
			Reflection = { Delay = 0.42, Time = 0.24, Face = -0.66, Collar = -0.72, Width = 1.6, Thickness = 0.22 },
			Ticks = { Delay = 0.07, Gap = 0.041, Pitch = 1.22, Duck = 0.3 },
		},
		-- Sky Fold: light shards turning round the head; a spectrum ribbon; paired glass feathers unfold on a hit.
		prism = {
			Stroke = { Shape = { .41, .89, 1, .76, .31, 0 }, Width = .82, Edge = .39 },
			Burst = { Count = 4, Reach = 1.52, Width = 0.4, Twist = 0.89 },
			Accent = paint.Blue,
			Facets = { Alpha = 0.14, Count = 6, Size = Vector3.new(0.23, 1.05, 0.47), Turn = 4.2, Radius = 1.95, Depth = 1.32, Lane = 0.57, Glint = { 0.87, 0.38, 0, 0, 0 }, GlintRate = 3 },
			Scatter = { Spec = { 0.31, 0.72, 8, 95, -14 }, Count = 14 },
		},
		-- Cloud Nine: little clouds and drizzle round the head; mist on the swing; a storm bank, forked discharge and falling sparks.
		tempest = {
			Eye = {
				Open = 0.22, Rise = 0.68, Hold = 0.91, Hit = 1.04, Time = 1.95,
				Floor = 2.9, MinFloor = 1.6, MaxFloor = 4,
				Height = 3.45, Width = 2.65, Size = 5.2, Speed = 5.5,
				Deep = paint.Gunmetal:Lerp(paint.Violet, 0.16), Water = paint.Blue:Lerp(paint.Gunmetal, 0.36),
				Steps = 22, LowSteps = 10, Twist = 7.4, Thickness = 3.25, Pop = 0.32,
				Clouds = 8, LowClouds = 4, Drops = 22, LowDrops = 8, Drop = 0.115,
				Splash = 5.45, Arc = 3.7, Range = 10, Light = 3.2, Flare = 10,
				Glow = "rbxasset://textures/particles/explosion01_implosion_main.dds",
				Spindrift = { 0.32, 0.49, 3.5, 110, 6 }, Foam = { 1.7, 0.53, 11, 78, -14 },
				Spray = { 0.55, 0.68, 15, 66, -31 }, Sparks = 38,
			},
			Stroke = { Shape = { .57, 1, .97, .73, .36, 0 }, Width = .89, Edge = .21 },
			Burst = {
				Count = 5, Lift = 0.78, Spread = 0.86, Rise = 0.29, Drift = 0.27,
				Strike = 0.19, Touch = 0.32, Return = 0.51, Decay = 0.79,
				Width = 0.057, Halo = 4.8, Gloom = 0.62, Ground = -0.63,
				Storm = paint.Violet:Lerp(paint.Gunmetal, 0.82), Rim = paint.Blue,
				Duration = 0.98, Spray = 0.29, Flare = 1.58,
			},
			Accent = paint.CoreGold,
			TrailWave = true,
			Clouds = { Count = 6, Spec = { 2.42, 0.62, 0, 0, 0 }, Rate = 7, Alpha = 0.43, Turn = 4.2, Radius = 1.58, Depth = 0.92, Bob = 0.23 },
			Rain = { Spec = { 0.135, 0.48, 0, 0, -18 }, Rate = 6 },
			Mist = { Spec = { 1.64, 0.32, 0.75, 90, 1 }, Rate = 39, Alpha = 0.49 },
			Puff = { Spec = { 1.28, 0.42, 5, 125, 0.6 }, Count = 8, Alpha = 0.74 },
		},
	},
	Models = { corebreaker = "HammerCoreBreaker" }, -- skins with their own ArtAssets template; the rest repaint "Hammer"
	HitSounds = { binary = "OrbitTick", ember = "EmberHit", frost = "FrostHit", thunder = "ThunderHit" }, -- over the hit on a K.O.
	-- Exclusive hammers' own cues (Config.Sounds names). Ko: { seconds after the hit, sound }, timed to
	-- Fx.<id>.Ko (Breach, Shatter, the fireworks at 1.0 s). Heard by everyone near the K.O.
	ExclusiveSounds = {
		corebreaker = { Equip = "CoreBreakerEquip", Swing = "CoreBreakerSwing", Slam = "CoreBreakerSlam",
			Ko = { { 0, "CoreBreakerKoBuild" }, { 1.45, "CoreBreakerKoBreach" }, { 2.15, "CoreBreakerKoAfter" } } },
		skipper = { Equip = "RinkCaptainEquip", Swing = "RinkCaptainSwing", Slam = "RinkCaptainSlam",
			Ko = { { 0, "RinkCaptainKoFreeze" }, { 1.25, "RinkCaptainKoShatter" }, { 2.1, "RinkCaptainKoAfter" } } },
		victorylap = { Equip = "VictoryLapEquip", Swing = "VictoryLapSwing", Slam = "VictoryLapSlam",
			Ko = { { 0, "VictoryLapKoPodium" }, { 1.0, "VictoryLapKoTrophy" }, { 1.75, "VictoryLapKoAfter" } } },
	},
	Styles = {
		classic = {
			Head = paint.Gunmetal, Seam = paint.WarmWhite, Tail = paint.Gunmetal:Lerp(paint.WarmWhite, 0.55),
			Speed = NumberRange.new(10, 18), Lift = -24, Size = 0.18, Squash = -1, Width = 0.65,
		},
		ember = {
			Head = paint.Gunmetal:Lerp(paint.Orange, 0.18), Seam = paint.Orange, Tail = paint.Orange:Lerp(paint.WarmWhite, 0.5),
			Speed = NumberRange.new(8, 16), Lift = 26, Size = 0.32, Squash = -0.6, Width = 0.9,
		},
		frost = {
			Head = paint.Blue:Lerp(paint.WarmWhite, 0.48), Seam = paint.WarmWhite, Tail = paint.Blue,
			Speed = NumberRange.new(12, 21), Lift = -42, Size = 0.24, Squash = -1.6, Width = 0.8,
		},
		thunder = {
			Head = paint.Gunmetal:Lerp(paint.Violet, 0.38), Seam = paint.Violet, Tail = paint.Blue:Lerp(paint.WarmWhite, 0.7),
			Speed = NumberRange.new(18, 28), Lift = 0, Size = 0.15, Squash = -2.5, Width = 0.55,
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
	-- Each level pays min(LevelCoinsBase + LevelCoinsStep x level, LevelCoinsCap) coins; some unlock more.
	LevelCoinsBase = 50,
	LevelCoinsStep = 10,
	LevelCoinsCap = 500,
	Unlocks = { [10] = "abilityPick" }, -- level 10: one ability free (5 until day 2 began giving Blink)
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
	-- Universe 10783721585. Keep product ids tied to their grants. Zero disables a listing.
	-- Roblox supplies the current price and sale status separately for each player.
	CoinPacks = {
		{ id = "pouch", coins = 1000, productId = 3746449822, label = "Coin Pouch" },
		{ id = "case", coins = 2750, productId = 3746449834, label = "Coin Chest" },
		{ id = "crate", coins = 7000, productId = 3746449840, label = "Coin Crate" },
		{ id = "vault", coins = 16000, productId = 3746449845, label = "Coin Vault" },
	},
	CoinPass = {
		passId = 2126142438,
		retrySeconds = 1, -- ownership lookup backoff starts here
		maxRetrySeconds = 60,
		resultWait = 3, -- shorter than round stats. Only the pass decision waits.
	},
	-- Exclusive hammers sold for Robux, one developer product each (owned for good once bought).
	-- productId 0: not on sale yet; the lobby stand says COMING SOON.
	ItemProducts = {
		{ item = "skipper", productId = 3747690414 }, -- "Rink Captain", 499 Robux, on sale since 2026-12-18
	},
	-- The featured Exclusive in the lobby: the player's own avatar holding it, a BUY pedestal, and an E prompt
	-- that opens its page (a closer look, buy, or TRY IT in practice). Two builds to compare:
	-- Version "claude" (client/FeaturedClaude) or "codex" (client/FeaturedCodex). Each keeps its own extra
	-- tunables under its own key below. At/Face: studs from the lobby origin; the stand faces Face.
	Featured = {
		Version = "codex", -- Rowan picked Codex's stand (2026-12-18)
		Item = "skipper",
		At = Vector3.new(-20, 0, -12),
		Face = Vector3.new(0, 0, -6),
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
			-- The arm hangs a little out and the hammer is held tipped well outward, its head beside the avatar
			-- and below the crossbar's banner.
			Shoulder = CFrame.Angles(math.rad(12), 0, math.rad(14)),
			Hold = CFrame.Angles(0, 0, math.rad(-50)) * CFrame.Angles(0, math.rad(62), 0),
			-- The scoreboard banner on the crossbar's face (studs; Pixels per stud; Out: in front of the face).
			Banner = { Size = Vector2.new(11.2, 2.05), Lift = 0, Out = 0.06, Pixels = 80, Brightness = 1.4, Range = 140 },
			DragTurns = 1, BannerTop = 100, LowFps = 20,
		},
	},
	ShopPriceTries = 3,
	ShopPriceRetry = 2, -- seconds before the first retry
	ReceiptLimit = 512, -- most recent developer product purchases per profile
	AbilityOrder = { "dash", "blink", "grapple", "shockwave", "rewind", "barricade", "pad", "tether", "slick", "throw", "mine" },
	SkinOrder = { "classic", "ember", "frost", "thunder", "corebreaker" },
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
		FreePerLevel = 1,
		FreePerQuests = 1, -- all three daily quests done, once a day
		PolicyTries = 5,
		PolicyRetry = 3, -- seconds, times the attempt
		hammer = {
			name = "Hammer Case", price = 250,
			odds = { Common = 50, Rare = 32, Epic = 14, Legendary = 4 },
			refund = { Common = 50, Rare = 75, Epic = 125, Legendary = 200 },
		},
		premium = {
			name = "Premium Case", productId = 3746871620, -- 0: coming soon. Off sale until published.
			odds = { Rare = 50, Epic = 35, Legendary = 15 },
			refund = { Rare = 200, Epic = 400, Legendary = 800 },
		},
		-- The reel: Cards long, stopping on card Stop. Seconds.
		Reel = { Cards = 44, Stop = 40, Time = 7, CardW = 118, Hold = 0.6 },
		-- Game pass "Instant Spin" (109 Robux): the reel stops at once (cosmetic only: the server has already rolled).
		InstantPass = { passId = 2123899609 },
		-- Config.Sounds names. Reveal: by the best rarity rolled; both cases share Open.
		Sounds = {
			Open = "CaseOpen", Tick = "CaseTick", Skip = "CaseSkip",
			Reveal = { Common = "RevealCommon", Rare = "RevealRare", Epic = "RevealEpic", Legendary = "RevealLegendary", Exclusive = "RevealLegendary" },
		},
		Stand = { -- studs from the lobby origin; the cases face the spawn
			Prompt = 11, Sign = 12, PopTime = 0.22, Hover = 0.25, Turn = 0.7, HammerHeight = 3.6, HammerScale = 0.42,
			SignSize = Vector2.new(7.4, 4.6), SignHeight = 7.4, -- studs
			-- Far off (up to Title studs) only the name shows; the odds sign takes over within Sign.
			Title = 90, TitleSize = Vector2.new(6.4, 1.3),
			At = { hammer = Vector3.new(-8, 0, 6), premium = Vector3.new(8, 0, 6) },
			Show = { hammer = "hotdog", premium = "binary" }, -- the hammer floating over each
			DetailsKey = Enum.KeyCode.R, DetailsPad = Enum.KeyCode.ButtonR3,
		},
	},
	-- The shop. kind "ability" (takes the dash slot) or "skin" (hammer look); no price = not for sale;
	-- case = true: comes from cases.
	Items = {
		dash = { kind = "ability", name = "Dash", blurb = "A quick burst. Brief invulnerability." },
		blink = { kind = "ability", name = "Blink", price = 1500, blurb = "Teleport a short way, instantly." },
		grapple = { kind = "ability", name = "Grapple", price = 1500, blurb = "Hook a wall or floor and reel in." },
		shockwave = { kind = "ability", name = "Shockwave", price = 1500, blurb = "Stamp: push everyone near you back." },
		-- tile: a shorter name for the HUD tile and the touch button.
		rewind = { kind = "ability", name = "Rewind", price = 1500, blurb = "Snap back to where you were 2 s ago." },
		barricade = { kind = "ability", name = "Barricade", price = 1500, blurb = "Raise a big steel wall: 12 s or 3 hammer hits." },
		pad = { kind = "ability", name = "Launch Pad", tile = "Pad", price = 1500, blurb = "Drop a pad that throws anyone into the air." },
		tether = { kind = "ability", name = "Tether", price = 1500, blurb = "Chain an enemy to you for 2 s." },
		slick = { kind = "ability", name = "Oil Slick", tile = "Slick", price = 1500, blurb = "Spill a trail of oil: enemies slide and can't turn." },
		throw = { kind = "ability", name = "Hammer Throw", tile = "Throw", price = 1500, blurb = "Stagger and slow an enemy from range." },
		mine = { kind = "ability", name = "Snare Mine", tile = "Mine", price = 1500, blurb = "Plant a mine that roots an enemy." },
		classic = { kind = "skin", name = "Classic", rarity = "Common", blurb = "The standard hammer." },
		ember = { kind = "skin", name = "Ember", rarity = "Rare", case = true, blurb = "Molten seams and a fire trail." },
		frost = { kind = "skin", name = "Frost", rarity = "Rare", case = true, blurb = "Ice-blue head and a frost trail." },
		thunder = { kind = "skin", name = "Thunderclap", rarity = "Epic", case = true, blurb = "Lightning trail and a thunder K.O." },
		-- source: how to get an item that is never sold.
		corebreaker = { kind = "skin", name = "Core Breaker", rarity = "Exclusive", source = "DAY 7", blurb = "Daily reward. A captive bomb core." },
	},
	StarterItems = { "dash", "classic" },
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
	blink = { Cooldown = 9, Breaks = true, Windup = 0, Distance = 19, StepLength = 1, StepHeight = 1.5, HeadHeight = 1.7 },
	-- Grapple: hook the first wall or floor within Range along your aim (at most MaxPitch up or down, and
	-- at most MaxRise studs above you: playtest 2026-12-13, aimed straight up it hooked the dressing and
	-- flew 42 studs high) and reel in at Speed with a little Lift. A miss costs MissCooldown.
	grapple = { Cooldown = 10, Aim = "look", Breaks = true, Range = 30, Speed = 70, Lift = 6, MaxTime = 0.5, MissCooldown = 1, MaxPitch = 40, MaxPitchDown = 60, MaxRise = 10 },
	-- Shockwave: a floor-ring wind-up, then enemies within Radius (and Height) are pushed back: no K.O.,
	-- no stun, and a carrier keeps the bomb. A K.O. doesn't refresh it (Radius was 8 until 2026-12-15).
	shockwave = { Cooldown = 12, ResetOnKO = false, Windup = 0.25, Radius = 22, Height = 8, PushSpeed = 60, PushTime = 0.3, Lift = 18 }, -- ~18 studs of push. 2026-12-16: 42/0.2/5 (~8 studs) -> 48/0.25/7 (Codex) -> this (still too weak)
	-- 2026-12-16: seven more (server/Abilities, Rules/AbilityRules). First numbers, not balanced yet.
	-- Aim: what the client sends (client/Input): "look" the camera's look, "target" what the crosshair
	-- points at, "flat" the camera's heading; none: the move direction. Breaks: using it slips a tether.
	-- What stays in the world goes with a goal, the end of play or its owner leaving, one per owner.

	-- Rewind: after Windup (a ghost shows where), back to where you were Age seconds ago. MinAge: too
	-- soon after a spawn there is nowhere to go.
	rewind = { Cooldown = 12, Windup = 0.3, Age = 2, MinAge = 0.5, SampleEvery = 0.1, Breaks = true },
	-- Barricade: a solid wall Ahead studs in front. Blocks everyone; jumpable (a jump clears ~9 studs).
	-- Hits enemy hammer blows (a swing or a thrown hammer that reaches it) break it. Bodies within
	-- PushPad of it are nudged off as it rises. The model (Config.Art.BarricadeId) is built at this
	-- Width and Height. 2026-12-16: 10x4 for 3 s, one hit -> 14x6 for 4 s (Codex) -> this.
	barricade = { Cooldown = 18, ResetOnKO = false, Aim = "flat", Duration = 12, Hits = 3, Ahead = 7, Width = 22, Height = 8, Depth = 1, PushPad = 1.2, PushSpeed = 26, PushTime = 0.12, GoalGap = 12, -- GoalGap > Width / 2, so even side-on it misses the ring
		Sunk = 2, -- studs of it below the floor, so there is no gap on a ramp
		BotHop = 3, -- a bot walking at it jumps from this close
	},
	-- Launch pad: anyone who steps on it, enemies too, is thrown up and the way it points, and may slam.
	pad = { Cooldown = 14, Aim = "flat", Duration = 6, Ahead = 4, Radius = 3, Height = 1.5, Up = 52, Forward = 28, Time = 0.16, Again = 1, GoalGap = 3 },
	-- Tether: the enemy nearest the crosshair within HalfAngle and Range can't get further than Leash
	-- from you. You walk at HolderSpeed. Their parry or dash ability breaks it; so do a stun, a K.O. or
	-- you taking the bomb. PullMax stays under the carrier's anti-cheat cap. Snap: so far out (studs) it breaks.
	tether = { Cooldown = 13, ResetOnKO = false, Aim = "target", Windup = 0.2, Range = 20, HalfAngle = math.rad(14), Duration = 2, Leash = 12, PullGain = 6, PullMax = 26, HolderSpeed = 0.6, MissCooldown = 4, Snap = 40 },
	-- Oil slick: enemies on it steer at Grip studs/s per second (walking normally turns at once). An
	-- enemy skid across it gains SkidGain studs/s per second, up to the skid's own cap.
	slick = { Cooldown = 12, ResetOnKO = false, Duration = 6, Radius = 7, Height = 2,
		-- then a trail: for TrailTime s a TrailRadius puddle every TrailSpacing studs you move (each lasts Duration)
		TrailTime = 4, TrailRadius = 4, TrailSpacing = 3, TrailMax = 30,
		TrailReach = 1.5, -- feet at most this far above the floor (no oil from the air)
		TrailJump = 12, -- moved further than this in a frame: a teleport, the trail restarts there
		Grip = 16, MaxSpeed = 40, CarrierMaxSpeed = 29, SkidGain = 22, Color = Color3.fromRGB(16, 14, 22) },
	-- Hammer throw: straight, stopped by walls. Staggers (Stun) and slows the first enemy; a shielded
	-- carrier is only slowed. Parryable. You have no hammer for Disarm seconds.
	throw = { Cooldown = 14, ResetOnKO = false, Aim = "target", Windup = 0.25, Range = 35, Speed = 85, Radius = 2.2, BodyHalf = 2, MaxPitch = math.rad(40), Stun = 0.3, Slow = 0.6, SlowTime = 1.5, Disarm = 1.5 },
	-- Snare mine: armed after Arm seconds, roots the first enemy on it (they can still swing and parry).
	-- Any enemy swing that reaches it destroys it.
	mine = { Cooldown = 16, ResetOnKO = false, Arm = 1, Duration = 30, Radius = 2.8, Height = 2, Root = 0.8 },
}

return Config
