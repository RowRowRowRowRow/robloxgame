# Bomb Rush: grey-box prototype (M0)

This is a melee "carry the bomb into the enemy goal" sport for Roblox. Its gameplay idea comes from Halo's Grifball community gametype, rebuilt around Blade Ball's structure: one object everyone watches, a one-button parry, short rounds. All names, art and code here are original.

The research that led to this concept is in [`docs/research-report.md`](docs/research-report.md).

This is **milestone M0**. Its purpose is a kill test: find out cheaply whether the core loop is fun before building anything else. All visuals are grey-box placeholders.

## What's in M0

- **Lobby vote**
  - **For now only 2 Teams is offered** (`Config.ModeOrder`; Free-for-all and 4 Teams still work and can be added back). With one mode the panel is a ready button: the match starts 1.5 s after someone clicks it, or when the 15 s run out.
  - Whenever the pitch is free, everyone in the lobby gets 15 seconds to vote for a mode in a panel at the top of the screen ("Game Starting in N Seconds"). You can change your vote until it locks.
  - The mode with the most votes wins. On a tie, the mode played last game is left out and the rest are picked at random (all tied modes on the first game).
  - The vote locks early, and the match starts 1.5 s later, as soon as no remaining voter could change the result.
  - Everyone in the lobby or the practice room plays (up to the mode's cap); bots fill any empty slots, so one person can test alone.
  - After a match everyone returns to the lobby and the next vote opens.
- **Modes and arenas**
  - **Free-for-all** (up to 6): rectangular pitch; either goal counts.
  - **2 Teams** (Orange vs Blue, 4 each) alternates between **The Foundry** and **Four Presses** on each server. The vote card shows the next arena. Both courts are 160 × 130 studs. Score on the other team's ring. On Four Presses, take the straight middle lane, run up the ramps for height, or use the outside lanes for cover. You can kick off a bed's vertical side.
  - **4 Teams** (Orange, Blue, Green, Violet, 2 each): plus-shaped arena with a goal at the end of each arm; score in any goal but your own.
  - The bomb sits at the centre.
- **AFK**
  - If you don't move or act for 10 s of live play, a warning counts down; at 15 s you're sent back to the lobby and sit out matches until you move or vote. Countdowns, goal pauses, being dead or stunned, and being knocked around don't count.
- **Bomb**
  - Walk into it to pick it up. While you carry it you move at 115% speed and can't swing, dash or parry: Bomb Bash is your answer.
  - **Shield:** picking up the bomb gives you a glowing shield that takes one hammer hit. You keep the bomb, you're safe for 0.2 s but slowed to 70% of walking speed for 1.2 s (any slide ends and you can't start one, Bomb Bash still works), and the next hit knocks you out. It doesn't stop the fuse.
  - **Bomb Bash** (left click while carrying): a 0.15 s shoulder ram where you aim (faster than the hammer's 0.35 s wind-up, so it lands first and its stun cancels the swing): you lunge about 4 studs forward, shoulder first, and the bomb hits everyone in a wide 6-stud cone along the way (about 10 studs of reach). Enemies it reaches are knocked back about 14 studs and stunned for 0.6 s; it never eliminates. 2.5 s cooldown. A parry blocks it like a swing (in practice it's too fast to parry on reaction: read it early or keep your distance) (you're stunned and bounced, still holding the bomb), and a bash that reaches nobody leaves you recovering for 0.4 s.
  - The **fuse** (18 s) burns only while the bomb is carried. It does **not** reset when the bomb is stolen, so grabbing a nearly-burnt bomb is a gamble.
  - If the fuse hits 0, it explodes on the carrier: the carrier dies and respawns 3 seconds later, nearby players are blasted, and the bomb respawns.
  - **Score** by standing on an enemy goal with it: a small glowing ring on the floor near the far wall (8 studs across). Jumping over it doesn't count; your feet have to be on it. In free-for-all, any goal counts.
- **Combat**
  - **A hammer hit eliminates.** You respawn 3 s later with 1.5 s of spawn protection; a carrier who is hit drops the bomb.
  - **Swing:** a visible 0.35 s wind-up (enemies see you outlined in solid red, filling in; a red arrow at the screen edge warns them if you're behind them) while you move at half speed, then the hammer lands in a 50-degree, 16-stud cone in the direction you aimed when you pressed. Up and down count too: aim at the enemy (look down at someone below you, up at someone above); on level ground, anywhere near their body is fine. Being close doesn't guarantee a hit: anyone who steps out of the cone, parries or dashes in time is safe. 1.2 s cooldown.
  - **Momentum lunge:** swing while skidding, or within 0.3 s of a skid or dash ending, and you lunge about 5 studs forward during the wind-up (the swing's reach goes with you). Dash-then-swing and slide-then-swing are how you close distance.
  - **Slam:** swing while in the air from a slide-jump or after a wall kick. You're lifted, hang with the hammer high overhead, and drive down onto a spot fixed when you pressed (a little ahead), 0.6 s after the press. Enemies within the slam's radius and in clear sight of that spot can be knocked out: about 7 studs from walking speed, growing with your speed up to 12 out of a full slide or a fast wall kick. A red circle on the floor shows where it lands for the whole wind-up, so it's easy to parry or run from: a parried slam stuns you for 0.9 s, and a miss leaves you recovering for 1 s. 2.5 s cooldown.
  - **Missed swing:** if nobody is in the cone, you recover for 0.8 s: slowed, and no swing, parry or dash.
  - **Parry:** a 0.25 s window with a 3 s cooldown. A swing into your parry is cancelled entirely, the attacker is stunned for 0.5 s and bounced a little, and your parry cooldown refunds. The window keeps blocking until it ends, so a second attacker can't catch you right after a block. After a block you can counter-swing at once (a fast counter can catch the stunned attacker); starting the swing ends your parry.
  - **Missed parry:** if your window ends without blocking anything, you're locked out for 0.4 s (no swing, parry, dash, skid or Bomb Bash) and slowed to 60% until 1 s after the window. Opponents see you outlined in white with an "OPEN" tag; your screen edges darken during the lockout. The 3 s cooldown runs. Spamming parry leaves you open.
  - Only enemy wind-ups flash; teammates' don't.
  - **Dash:** a burst in your move direction with an 8 s cooldown that's refreshed whenever you knock someone out with the hammer or anyone scores, invulnerable for its first 0.12 s (so a dodge needs direction or timing). You can't swing until the dash ends.
  - **Skid (prototype):** hold Ctrl while moving to slide low across the floor, steering with the camera. It keeps your speed (with a small boost every 2 s), and turning hard costs speed. Skid out of a dash to carry the dash's speed. Parrying or dashing ends it; swinging ends it into a momentum lunge.
  - **Wall kick:** in the air next to any wall, press jump again to kick off it. The faster you hit the wall, the faster you leave it (16 studs/s plus 0.6x your speed, up to 40), and you keep that speed through the air until you land, steering a little; you keep most of your speed along the wall and get a small pop up. One kick per jump: land to get it back. Carrying the bomb, the kick is weaker. A swing after a kick is the slam, and the carrier can Bomb Bash right after a kick; parry and dash wait until you land. Everyone sees a ring on the wall, a puff, a streak and hears a metal thunk.
  - **Slide-jump:** jump during a slide to keep all your speed through the air. Land with Ctrl held (or press it just after landing) and the slide continues with a small boost: chain slide, jump, slide, jump. Land without it and you're back to walking pace. Swinging in the air is the slam (see Combat); you can't parry in the air.
- **Match**
  - 3-second countdown.
  - First to 5 goals or 3:00 of play wins. A tie goes to sudden death, where the next goal wins.
  - 3-second pause after each goal, then a results screen.
- **HUD**
  - Score, timer and centre messages.
  - Objective hint ("score in the BLUE goal").
  - Fuse bar while you carry.
  - Cooldown readouts.
  - A fuse countdown floats over the bomb, visible through walls.
- **Server-authoritative design**
  - The server owns the bomb, scoring, pickups, and hit and parry checks.
  - Swings resolve on the server after the wind-up, against where targets actually are; parries get a small latency allowance.
  - Every remote is rate-limited.
  - A light anti-cheat speed check makes the carrier drop the bomb on impossible movement.

### Controls

These are the defaults. Open the top-right cog to change keyboard and mouse controls, volumes, camera shake, hints and view. Select a bind and press a new key or mouse button. Escape cancels. Controller and touch controls stay fixed.

| Action | PC | Gamepad | Touch |
|---|---|---|---|
| Swing (Bomb Bash while carrying) | Left click (aims at camera direction) | R2 | SWING / BASH button |
| Free cursor or close menu | M | Y (B to close) | Tap a panel or its X |
| Practice vote cursor | Hold Left Alt | D-pad votes | Tap a mode |
| Sparring prompt | E | L1 | Tap |
| Camera | Mouse | Right stick | Drag |
| Parry | F or right click | L2 | PARRY button |
| Dash | Q | X | DASH button |
| Skid (hold; touch: tap to toggle) | Ctrl / C | B | SKID button |
| Slide-jump | Space while skidding | A while skidding | JUMP while skidding |
| Wall kick | Space again in the air, next to a wall | A again in the air | JUMP again in the air |

**Practice:** walk through the violet PRACTICE portal in the lobby to train with a bomb, a goal and a training dummy. When the next match starts you're taken into it, as from the lobby. To keep practising, turn AFK on.

**Joining mid-match:** arrive while a match is running and you take a bot's place in it after about 3 seconds, on the team with fewer players. In the last 20 seconds you wait for the next match instead.


### Not in M0 (by design)

These come later (proposals for several are in `docs/proposals/`):
- more maps beyond the current rotation,
- the tutorial;
- gamepasses;
- analytics.

See the milestones in the research report.

## Running it

### Option A: open the built place file

If `build/BombRush.rbxl` exists, open it in Roblox Studio.

### Option B: Rojo (for live code sync while developing)

1. Install the toolchain with [Rokit](https://github.com/rojo-rbx/rokit). Run this from this folder; it reads `rokit.toml`:

   ```bash
   rokit install
   ```

2. Install the Rojo Studio plugin. Run this once:

   ```bash
   rojo plugin install
   ```

3. Start the sync server:

   ```bash
   rojo serve
   ```

4. In Studio, open a new **Baseplate** place, delete the Baseplate part, then click **Connect** in the Rojo plugin.

5. To build a place file instead, run:

   ```bash
   rojo build -o build/BombRush.rbxl
   ```

### Playtesting in Studio

Everything (lobby, pitch, remotes) is built from code when the server starts. You don't need to place anything by hand.

- **Solo:** press **Play** and vote at the top of the screen (the match starts 1.5 s after your vote, or when the 15 s run out); bots fill the match.
- **Multiplayer:** Test tab → Clients and Servers → choose 2–4 players → Start.
- **Lag test:** File → Studio Settings → Network → **Incoming Replication Lag**, set to 0.1–0.25 s. Combat should still feel fair at 200 ms.
- **Mobile:** Test tab → Device emulator → pick a phone. The touch buttons appear bottom-right.

## Tests and lint

The pure game rules (bomb fuse, match flow, scoring, combat maths, swing resolution, cooldowns, rate limits, position history, lobby vote) live in `src/shared/Rules`. They don't use any Roblox APIs, so they run outside Studio.

Run the tests (42 tests, all passing):

```bash
lune run tests/run
```

Run the linter (`roblox_min.yml` is a minimal globals file; swap to `std = "roblox"` once `selene generate-roblox-std` works on your machine):

```bash
selene src
```

## Tuning

Every gameplay number lives in `src/shared/Config.luau`: fuse length, cooldowns, knockback, parry window, speeds and bot difficulty. Change values there; no other file hard-codes them.

## Project layout

```
src/shared/            -> ReplicatedStorage.Shared
  Config.luau          all tunables
  Net.luau             every RemoteEvent, created by the server
  Knockback.luau       forced-velocity helper (client for players, server for bots)
  Rules/               pure, tested logic
    BombRules.luau     bomb states + fuse
    MatchRules.luau    countdown / live / goal pause / sudden death / results
    CombatRules.luau   swing cone, swing/parry resolution, parry latency allowance, missed-parry penalty, knockback, Cooldowns, RateLimiter
    VoteRules.luau     vote tally, winning mode (tie-breaks), early lock
    MovementRules.luau skid entry, steering and friction
    SoundRules.luau    per-play sound variation that never repeats the last play
    TelemetryRules.luau victim classes, tallies and rates for match telemetry
src/server/            -> ServerScriptService.Server
  init.server.luau     boot, remote validation + rate limiting, player lifecycle
  World.luau           builds the lobby and three arenas (Rect, Presses, Plus) in code
  Vote.luau            lobby vote -> match start
  Match.luau           one match at a time: roster, bomb, goals, AFK, broadcasts
  Combat.luau          server-authoritative swing / parry / dash
  Combatant.luau       one interface over players and bots
  Bots.luau            simple bots to fill slots
  Practice.luau        practice room: one goal, a bomb with no fuse, a training dummy
  Admin.luau           admin commands and panel requests, bans, the admin list and log (docs/systems/admin.md)
  Telemetry.luau       per-match playtest numbers ([Telemetry] log line; docs/systems/telemetry.md)
src/client/            -> StarterPlayer.StarterPlayerScripts.Client
  init.client.luau     boot
  State.luau           latest server snapshots
  Input.luau           PC / gamepad / touch -> intents
  KnockbackClient.luau applies server-ordered knockback to your own character
  Fx.luau              grey-box effects + bomb fuse billboard
  Hud.luau             HUD
  CameraController.luau over-the-shoulder camera, always on (fixed zoom and FOV)
  SwingAnim.luau       two-handed hammer stance (left hand on the handle by IK), procedural swing, and the bomb carry pose (no animation assets)
  SkidClient.luau      predicted skid driver for your own character (lowers your body)
  SkidPose.luau        slide pose for skidding characters
  IntermissionUi.luau  lobby intermission plate and countdown (in place of the vote panel for now)
  AdminUi.luau         the admin panel (admins only)
  AlertUi.luau         announcements from admins, at the top middle
  VoteUi.luau          lobby vote panel (not started while voting is off)
tests/run.luau         Lune test runner
```

### Remotes

All are defined in `Net.luau`.

| Direction | Remote | Payload |
|---|---|---|
| Client → server | `Combat_Swing` | `(lookDir)` |
| Client → server | `Combat_Parry` | `()` |
| Client → server | `Combat_Dash` | `(moveDir)` |
| Client → server | `Move_Skid` | `(active: boolean)` |
| Server → client | `Move_SkidEnd` | `()` |
| Client → server | `Lobby_Vote` | `(mode)` |
| Server → client | `Match_State` | snapshot |
| Server → client | `Bomb_State` | bomb state |
| Server → client | `Knockback` | `(velocity, duration)` |
| Server → client | `Cooldown` | `(action, readyAt)` |
| Server → client | `Notify` | `(text)` |
| Server → client | `Vote_State` | vote snapshot |
| Server → client | `Afk_Warning` | `(kickAt?)` |
| Server → client (unreliable) | `Fx_Play` | `(kind, position, extra)` |

## The kill test: what to look for

Play at least 10 matches with 8 or more real people, ideally including the target age group. Watch them; don't coach. Then decide:

- **Requeue:** do people stay for another match instead of leaving at the vote?
- **Moments:** do people laugh, shout or replay something? The parry, the fumble, the last-second goal and the self-detonation are the moments to watch for.
- **Readability:** can a new player say what the goal is after one match?
- **Pacing:** is a match about 2–4 minutes? Does anyone stand around with nothing to do?
- **Mobile:** can a phone player score and parry?

**If the answers are mostly no:** try one round of tuning in `Config.luau`, for example fuse length, hits to fumble, or the parry window. If they're still no, stop and switch to the fallback concept in the report (Trap Rally).

**If they're mostly yes:** move on to M1 (feel and lag tuning) and M2 (lobby flow and multiple pitches).
