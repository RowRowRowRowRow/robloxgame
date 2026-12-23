# Architecture overview

How the code fits together. Rules of the game are in `README.md`; conventions and commands are in `CLAUDE.md`; per-system details are in `docs/systems/`.

## Layers

| Layer | Where | Runs | Tested by |
|---|---|---|---|
| Pure rules | `src/shared/Rules/*` | server (and Lune) | `tests/run.luau` (Lune) |
| Shared config/net | `src/shared/{Config,Net,Knockback,PressSurface}.luau` | both | - |
| Server wiring | `src/server/*` | server | Lune fixtures and Studio playtests |
| Client | `src/client/*` | client | Studio playtests only |

Lune covers the pure rules and selected wiring with Roblox datatypes and stubbed services, including pitch construction and rotation. Real physics, replication and rendering require Studio.

## Module dependencies

```
server/init.server ─► World, Match, Vote, Telemetry, Net, Config, CombatRules (RateLimiter)
Vote    ─► Match, VoteRules, Net, Config
Tutorial ─► Practice (inherits it), TutorialRoom, Combat, Combatant, Bots, Match, Progress, Telemetry, TutorialRules, Net, Config
Match   ─► World, Combatant, Combat, Bots, MatchRules, MapRules, PressRules, BombRules, CombatRules, Net, Config
Combat  ─► Combatant, Abilities, CombatRules, Net, Config
Abilities ─► Combatant, AbilityRules, AbilityMotion, CombatRules, Config
Bots    ─► Combatant, Combat, BotRules, PressRules, PressSurface, Config
Combatant ─► Knockback, CombatRules (Cooldowns), Net, Config

client/init.client ─► ChatClear, KnockbackClient, Fx, Hud, SwingAnim, CameraController, VoteUi, Input
State   ─► Net                      (snapshot cache; everything else reads it)
Hud, VoteUi ─► State, ChatClear, Config (VoteUi also Net)
Fx      ─► State, SwingAnim, Net, Config
Input   ─► State, SwingAnim, Net
CameraController ─► State, Config        SwingAnim ─► Config
KnockbackClient  ─► Knockback, Net
```

`Match.luau` is the hub: per-frame update, bomb pickup/scoring, AFK, anti-cheat and broadcasts all live there. Changes to it carry the most regression risk.

## Server frame (`Match:update`, on Heartbeat)

1. For each combatant: AFK tracking, walk speed (wind-up/recovery/parry-miss slows), speed and carrier travel checks, fall-out rescue.
2. AFK players go back to the lobby (`Match.onAfk` tells `Vote`).
3. `MatchRules:update` → state events (goal pause end, sudden death, match end).
4. In `Live`: `BombRules:update` (fuse/respawn), goal check for the carrier, server-side proximity pickup.
5. `Combat.step` resolves swings and abilities, then `Bots.think` runs. The server sends a `Match_State` broadcast at least once a second (and on every change).

`Vote.start` runs its own loop: when the match is idle and someone is in the lobby, it opens a vote and calls `Match:start(mode, players)`.

## Remotes (`src/shared/Net.luau`)

| Remote | Direction | Payload | Server validation |
|---|---|---|---|
| `Combat_Swing` | C→S | `lookDir: Vector3` | type + NaN/size check, rate limit 6/s |
| `Combat_Parry` | C→S | - | rate limit 4/s |
| `Combat_Dash` | C→S | `moveDir: Vector3` | type + NaN/size check, rate limit 3/s |
| `Move_Skid` | C→S | `active: boolean` | type check, rate limit 8/s; server gates state and cooldowns |
| `Move_SkidEnd` | S→C | none | server ended or refused your skid |
| `Practice_State` | S→C | `{ active, carrying }` | you joined or left the practice room, or your practice carry changed |
| `Tutorial_Offer` | S→one | `open: boolean` | shows a new player the tutorial popup, once ever, or closes it unanswered |
| `Tutorial_Answer` | C→S | `"shown" \| "yes" \| "no"` | the popup is on screen, then its answer; counts only while the server has it open |
| `Tutorial_State` | S→one | `{ step, index, ready, frozen, praise?, enemy?, target?, coins? }?` | the tutorial's current step; nil when it ends ([tutorial.md](../systems/tutorial.md)) |
| `Lobby_Vote` | C→S | `mode: string` | type check, rate limit 4/s, unknown modes ignored |
| `Match_State` | S→C | snapshot (below) | - |
| `Bomb_State` | S→C | `{ state, carrierName, fuseEndsAt, fuseRemaining }` | - |
| `Vote_State` | S→C | `{ active, endsAt, locked, winner, counts, votes, nextMap? }` | - |
| `Knockback` | S→one | `(velocity, duration)` | - |
| `Cooldown` | S→one | `(action, readyAt)` | - |
| `Notify` | S→C | `text` | - |
| `Afk_Warning` | S→one | `kickAt?` | - |
| `Fx_Cue` | S→C | `(kind, position, extra?)` | gameplay cues: swing (telegraph; `kind = "bash"` for Bomb Bash), swingCancel, parryStart, parry, parryMiss, whiff, bash, eliminate |
| `Fx_Play` | S→C, unreliable | `(kind, position, extra?)` | cosmetic only (pickup, drop, goal, explode, respawn, dash...) |

`Match_State` snapshot: `{ state, mode, pitch, scores = {{side, label, score, color}}, timeLeft, liveEndsAt?, phaseEndsAt, suddenDeath, message, sidesByPlayer = {[userId]=side}, serverTime }`. Times are server time (`Workspace:GetServerTimeNow()`).

## Authority

| Decision | Who | Notes |
|---|---|---|
| Hits, parries, dashes, eliminations | server | swings resolve after a 0.3 s wind-up against current positions; parries get a latency allowance |
| Bomb pickup, drop, goal, explosion | server | proximity and goal checks, plus Presses support height and pickup line of sight |
| Arena rotation | server | Vote previews the next Team2 map. Match commits the cursor after a successful start. Clients cannot select the pitch. |
| Movement | client (Roblox physics) | server samples speed (`AntiCheat.MaxSpeed`, carriers `CarrierMaxSpeed`) and checks a carrier's every frame before the goal check (`AntiCheatRules.tooFar`), so a teleport into a goal drops the bomb instead of scoring; Presses also checks the swept root against the beds and ramps. Strikes are logged (no kick) |
| Vote, AFK | server | |
| Swing animation, sounds, effects, UI | client | own swing animates on input; server echo skipped |

## Adding things

- New mechanic: rules in `src/shared/Rules` with tests, wiring in a server module, numbers in `Config`.
- New client→server remote: declare in `Net`, validate and rate-limit in `init.server.luau`, add a `Config.RateLimit` entry.
- New snapshot field: add it in `Match.snapshot` (or `Vote`'s snapshot) and read it through `State` on the client.
- New top-of-screen UI: centre it and call `ChatClear.place`.
