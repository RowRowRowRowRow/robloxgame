# UI

**Files:** `client/Hud.luau`, `client/VoteUi.luau`, `client/ChatClear.luau`, `client/State.luau`, `client/Fx.luau` (sounds/effects), `client/CameraController.luau`. All UI is built in code at start.

## Data flow

`State` caches `Match_State`, `Bomb_State` and `Vote_State` snapshots plus cooldowns, notifications and the AFK warning, and fires `State.changed(kind)`. UI modules read from `State` every `RenderStepped`; they never call the server except `VoteUi` sending `Lobby_Vote`.

## Layout

- **Top centre** (only one is visible at a time):
  - Vote panel (`BombRushVote`, DisplayOrder 5): shown while a vote is open and you're not in a match. Title, panel, three slanted mode buttons with count badges; your pick outlined white, losers dimmed once locked.
  - HUD top block (`BombRushHud.TopBlock`): score chips (colour stripe, name sized to fit, score; your side outlined), timer pill, objective hint. Width follows the content.
- **Top right:** kill feed (`KillFeed`): up to 4 lines, newest on top, `<attacker> KO <victim>` in side colours (or `<victim> blew up`), fading after 4 s; your own lines highlighted; cleared when the match goes idle. Fed by the reliable `Fx_Cue` "eliminate" (`by`, `byColor`, `victim`, `victimColor`). Practice-room K.O.s (`practice = true`) appear only for players who are in practice.
- **Centre:** big match messages ("GET READY", "GO!", results), toasts, AFK warning, respawn countdown (with "Knocked out by <name>" / "Blown up").
- **Bottom:** fuse bar (only while you carry), cooldown list (bottom left, in a match; the Dash row becomes `BASH [Q]` while carrying; Parry reads `[F/RMB]`).
- **Hammer** (`client/SwingAnim.luau`, `Config.Swing`, server grip `Config.Hammer.Grip`): every hammer holder (server tag `Hammer` on the hammer) stands with it in both hands, handle across the chest and head by the left shoulder. The right arm and waist are held at `Swing.Ready` (the walk cycle no longer swings the arms) and the left hand is kept on the handle by a client-side `IKControl` (Position type, target attachment `LeftGrip` on the handle), so it stays on through the swing. A swing interpolates each joint's pitch/yaw/roll: ready → raised overhead (`WindupTime` 0.23 s, ease out) → smash (`StrikeTime` 0.35 s, accelerating, trail on) → a beat on the ground (`ImpactHold`) → ready (`RecoverTime` 0.65 s, ease in-out). Poses were solved in Studio from target hand and hammer-head positions. The carrier's bomb pose blends the stance out (`HoldBlend`).
- **K.O. and goal juice** (`Config.Juice`, client-only, 2026-12-04): `CameraController.freeze` (an impact freeze: the camera holds a few frames) and `CameraController.shake` (decaying random wobble that starts once a freeze ends; a separate render step after the camera, so both work while dead). On a K.O. everyone sees a red/white shockwave and hears `Sounds.KOImpact` (Pro Sound Effects metal body bang, under the hammer clang); the killer gets a freeze, shake and white flash, the victim a longer freeze, harder shake and red flash, anyone within `NearbyRange` a small shake (practice K.O.s only for players in practice). A goal: a ring, confetti in the scorer's colour, a shake and a team-colour flash for everyone. A photo finish adds a freeze, a desaturated "freeze-frame" look (`BR_PhotoFinish` ColorCorrection) and an FOV punch. Real slow motion isn't possible with server physics, so the photo finish fakes the feel. Measured in Studio: flashes 0.55 / 0.35 / 0.70, victim shake ~0.7-1.8 deg/frame, photo-finish saturation -0.6.
- **Combat cues** (`client/CombatCues.luau`, own ScreenGui, DisplayOrder 40; world cues in `Fx`):
  - Enemy wind-up: solid red outline with a fill that darkens over the wind-up (no strobe); the charge sound is 1.6x louder when you're in the swing's cone.
  - Off-screen attacker: a red arrow at the screen edge, pointing at an enemy winding up at you (within reach + 3 studs, aimed within the cone + 15°) while it's off-screen or behind the camera.
  - Missed parry: white outline, no fill, for the slow; opponents also see an "OPEN" tag over the head. Your own screen edges darken during the lockout.
  - Kill confirmation: "KO <victim>" below centre for 1 s on your own hammer kill (matched by the `byUserId` in the eliminate cue).
- **Chat:** TextChatService (set in `default.project.json`). `ChatClear.shrinkChat` makes the window 80% x 85% of default; `ChatClear.place` keeps a top block centred and scales it down (to at least 50%) so it fits between the chat and an equal right margin. Legacy chat is still handled in case a place uses it.

## Conventions

- ScreenGuis: `ResetOnSpawn = false`, `IgnoreGuiInset = false` (ChatClear's maths assumes it).
- Camera (`CameraController`): over-the-shoulder, always on, no Shift toggle. `Config.Camera` sets the shoulder offset (2.25 right, 0.75 up), a fixed 10-stud zoom (scroll zoom off) and FOV 70. The character faces the camera direction. It steps aside while `State.voteOpen` is true, so the mouse is free to vote. Touch-only devices keep the default camera at the same zoom. Camera kicks use `CameraController.kick`, which adds to the shoulder offset.
- Check UI at Studio's narrow viewport (about 800-970 px wide) and at 1920 px; at narrow widths both top blocks scale to about 60%.

## Untested

Gamepad navigation of the vote buttons; phone-sized screens (chat and top UI together).

## Match screens (2026-12-06)

`client/RoundStats.luau`, from `snapshot.stats` (`Match._statsPayload`, rules in `Rules/StatsRules`, tested):
- **VS intro** during each countdown (once per countdown, 2.8 s): two sides get slanted neon bars in their colours, a gunmetal name plate each, their players listed under it and a gold VS; Free-for-all and 4 Teams get a title and a chip per side.
- **ROUND STATS** at Results: every combatant's line (GOALS, K.O.s, STEALS = carriers knocked out, PARRIES = blocks, SCORE), grouped by side in team colours (FFA: one list, best first), your row outlined, then up to four award cards: MVP (top score), FINISHER (the match-winning goal, set only when `MatchEnded` says Goals and the scorer's side won), BOMB THIEF, THE WALL (2+ parries), BALL HOG (8+ s carrying), KABOOM (blew up holding it). Score = goals x100 + steals x30 + K.O.s x20 + parries x15 + 2 per second carried - 10 per self-destruct.
- Both are hidden for players in practice; the panel scales to fit the screen.
- **Leaderstats:** the Roblox player list shows session Wins, Goals and K.O.s (created on join in `init.server`, bumped by `Match`).
- Checked in Studio with bot matches: the intro listed both teams; the results panel showed six rows and four awards.
- **K.O. streaks:** a K.O. while the attacker has knocked out others since their own last K.O. is announced to everyone in the match (`StatsRules.knockout`/`streakCall`, tested; reliable `streak` cue from `Match.eliminate`): DOUBLE K.O.! (2), TRIPLE K.O.! (3), RAMPAGE! (4), UNSTOPPABLE! (5+), as a callout in the attacker's colour with a ring and a thump. An attacker already down in a same-frame trade gets the K.O. but no streak. The best streak (3+) earns the ON FIRE award. Not shown in practice.
- **Score bug:** the top score chips are team-coloured plates with the side's name in capitals and the score in a dark box; the clock uses the display font.
- **How to play** (`client/HowToPlay.luau`): a card on first join with the goal and the controls (touch wording on touch-only devices). Closed by any key, tap or click after 1.5 s (the shoulder camera holds the mouse, so the button says PRESS ANY KEY), or when your match counts down.
- The HUD's centre text (GET READY, the winner) hides while the VS intro or ROUND STATS is up (`State.matchScreenUp`).
- **GOAL! sweep** (`Fx` `goalSweep`): on a goal within 200 studs of you, three slanted bars (scorer's colour and gold) race across the screen behind a big gold GOAL! that pops in and fades (1.8 s); the HUD centre text waits (`State.goalSweepUntil`). Practice goals stay in the practice room. Confetti is shared (`Fx.confetti`).
- **Winners celebrate:** at Results the winning side's bots hop three times (server), and if your side won you hop and get confetti (`RoundStats`, once per results phase, only on a living current body; `stats.winner` in the snapshot).
- **Lobby menu** (`client/MenuUi.luau`): a rail on the left edge outside matches (lobby and practice) with PRACTICE (join or LEAVE PRACTICE, through the `Lobby_Practice` remote, rate-limited 2/s; same rules as the portals), HOW TO PLAY (reopens the card), SETTINGS and STATS (session Wins, Goals, K.O.s). M toggles menu mode: an open panel frees the mouse (`State.menuOpen` in `CameraController`); touch players tap directly. The panel sits below the top-centre vote panel. Settings, for the session: sound volume (0-100% in 10% steps, applied in `Fx.playSound`), camera shake on/off (`CameraController.shake`/`kick`), control hints on/off (the HUD cooldown list). Checked in Studio by clicking: SETTINGS opened, PRACTICE joined and relabelled.
- **Name tags** (`client/Nameplates.luau`): every combatant's body is tagged `BR_Combatant` with `BR_Side`, `BR_Color` and `BR_Name` attributes (`Combatant.attach`); clients draw the name in the side's colour over the head (warm white in the lobby), teammates' through walls, and hide Roblox's own overhead names. Not your own.
- **Custom sounds** (2026-12-10): `HammerHit`, `KOImpact`, `ParryRaise`, `Parry` and the new `SwingWindup` are our own (made with ElevenLabs, sources in `assets/sfx/`): trimmed to start on the first sample, curved fade-outs, mono, peaks at -1 dBFS (HammerHit 0.75 s, KOImpact 1.3 s, ParryRaise 0.5 s, Parry 0.9 s, SwingWindup 0.55 s), uploaded through Open Cloud. The swing telegraph now plays `SwingWindup`, sped up to fit the wind-up (x1.29 for a 0.35 s swing, x0.8 deeper for a 0.6 s slam) instead of the pitched-up guard sound.
- **Custom sounds, second batch** (2026-12-10): `Dash` (0.6 s), `BashWhoosh` (0.4 s), `WallKick` (0.35 s), the new `SlamImpact` (1.6 s; the slam used to layer a slowed hammer clang and K.O. thud) and the new `SkidLoop` (a 0.92 s seamless loop cut from the steady part of the scrape, its tail crossfaded into its head; it plays on the skid sparks' attachment and stops with them, replacing a slowed dash whoosh at slide start). The two parry sounds were swapped at the user's request: the clash on pressing parry, the guard snap on a block.
