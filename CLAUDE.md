# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

Bomb Rush: a Roblox grey-box prototype (milestone M0) of a melee "carry the bomb into an enemy goal" sport, written in Luau and synced with Rojo. `README.md` has the game rules, controls and the playtest "kill test" criteria; `docs/research-report.md` has the design research.

## Commands

The toolchain (rojo 7.4.4, lune 0.11.1, selene 0.31.0) is pinned in `rokit.toml`. `rokit install` puts it in `~/.rokit/bin`, which may not be on PATH. In Git Bash, prefix commands with `export PATH="$HOME/.rokit/bin:$PATH" &&`.

```bash
lune run tests/run                  # all unit tests (Lune, outside Studio)
selene src                          # lint
rojo build -o build/BombRush.rbxl   # rebuild the committed place file
rojo serve                          # live sync to Studio via the Rojo plugin
```

- **Tests:** `tests/run.luau` is one file of `suite(...)` / `test(name, fn)` blocks using the `eq`/`near` helpers. There's no filter flag. To focus on one test while iterating, temporarily comment out the others or run its body in a scratch Lune script.
- **Lint globals:** selene uses the minimal `roblox_min.yml`, not the full Roblox std. If selene flags a real Roblox/Luau global (as with `ColorSequence`, `NumberSequence` and `math.sign` before), add it there rather than working around it.
- **Before committing:** run tests, lint and build, and commit the rebuilt `build/BombRush.rbxl` with the change.
- **Line endings:** source files are CRLF in the working tree. Keep new files CRLF; Git normalizes them.

## Architecture

Rojo maps `src/shared` → `ReplicatedStorage.Shared`, `src/server` → `ServerScriptService.Server` (`init.server.luau` is the Script), and `src/client` → `StarterPlayer.StarterPlayerScripts.Client` (`init.client.luau` is the LocalScript). **Everything in the world is built from code at server start:** `World.luau` builds the lobby and both arenas (rectangle at the origin, plus-shaped at x=400), so the place file contains only scripts.

**Pure rules vs. Roblox wiring.** `src/shared/Rules/*` (BombRules, MatchRules, CombatRules, PositionHistory, VoteRules) are pure state machines and maths. They take time as an argument, use no Roblox APIs, and treat vectors as plain `{X,Y,Z}` tables. They're the only tested code, so new game logic that can be pure belongs here, with tests. Server modules wire them to instances.

**Server flow:**
- `Vote.luau` runs the lobby loop. When the match is idle and someone is in the lobby, it runs a timed vote and calls `Match:start(mode, players)`. It owns the AFK sit-out list and is wired to `Match.onAfk`.
- `Match.luau` is the single match (one at a time). On each `Heartbeat` it advances MatchRules/BombRules, does server-side bomb pickup and goal checks, AFK tracking and anti-cheat, then broadcasts snapshots.
- `Combatant.luau` gives players and bots one interface (knockback, stun, cooldowns, highlights), so combat and match code never branch on player vs. bot.
- `Combat.luau` resolves swing, parry and dash authoritatively, with lag-compensated hits from position history. `Bots.luau` fills empty slots and thinks each frame.

**Modes are config-driven.** `Config.ModeOrder` / `Config.Modes` define FFA, Team2 and Team4: label, which arena (`pitch = "Rect" | "Plus"`), team list, team size and player cap.
- In team modes a combatant's `side` is a team name. In FFA, `side` is the combatant's own id.
- Arenas key goals and team spawns by team name. The "enemy goal" is any goal not keyed by your side (any goal in FFA), and each arena has its own `clamp` for dropped bombs.
- `Match.pitch` switches arena per match. The bomb part lives at `workspace.Bomb`, outside both arenas.

**Networking.**
- Every remote is declared once in `src/shared/Net.luau` and created by the server.
- Client→server remotes are type-checked and rate-limited in `init.server.luau`, with limits in `Config.RateLimit`.
- The server pushes `Match_State`, `Bomb_State` and `Vote_State` snapshots plus targeted events. Cosmetic FX go over the unreliable `Fx_Play`.
- On the client, `State.luau` caches the snapshots and fires `State.changed`. `Hud`, `Fx`, `VoteUi` and `CameraController` render from it.

**Tunables:** all gameplay numbers, sounds, vote timing, AFK timing and colors live in `src/shared/Config.luau`. Don't hard-code them elsewhere. Sounds are `Config.Sounds` entries played through `Fx`'s `playSound`, and are either Roblox-licensed Pro Sound Effects assets or built-in `rbxasset://` sounds.

**Client gotchas:**
- Characters use the avatar joint upgrade: joints are `AnimationConstraint`s, and `C0` is read-only. `SwingAnim` poses joints by writing `Transform` in `PreSimulation`, layered over the Animator's pose.
- Your own swing animates on input (prediction); the server echo is skipped.
- `ChatClear` shrinks the chat window a little at start and, through `ChatClear.place`, keeps top-centre UI (the vote panel, the HUD's score/timer/hint block) centred but scaled down to clear the chat. Use it for any new top-of-screen UI.
- Shift lock is a custom `CameraController` (Roblox's own option is disabled in `default.project.json`) that steps aside while `State.voteOpen` is true.

## Studio playtesting (Roblox Studio MCP)

`.mcp.json` configures the `Roblox_Studio` MCP server. Notes from using it:
- **The open place isn't synced automatically.** It's the untracked `BombRush.rbxl` at the repo root, not `build/`. After editing `src/`, push changes into Studio in Edit mode with `multi_edit`, or for many files: serve `src/` with `python -m http.server 8765 --bind 127.0.0.1 --directory src`, then from `execute_luau` (Edit) set each script's `Source` from `HttpService:GetAsync`, stripping `\r`. Stop the server afterwards.
- **Confirm sync** by comparing each script's `#Source` with the file's byte count with CR removed.
- **Script edits need Edit mode.** Stop any running playtest first.
- **`execute_luau` gets its own copy of modules.** Changing `Config` from the command bar doesn't affect the running game. To change tunables during a playtest, parent a new `Script` to `ServerScriptService` that requires `Config` and sets the values.
- **Tool calls add several seconds of latency.** Time-sensitive checks (voting before a countdown ends, catching a swing) must run inside a single `execute_luau` call. Long blocking calls can time out and drop the client session.
- **Quick, controlled tests:** anchor bots and pivot them aside (they still swing), and watch client remotes from `execute_luau` (Client) to verify behavior.
