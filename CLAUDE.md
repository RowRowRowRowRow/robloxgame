# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

Bomb Rush: a Roblox grey-box prototype (milestone M0) of a melee "carry the bomb into an enemy goal" sport, written in Luau and synced with Rojo. `README.md` has the game rules, controls and the playtest "kill test" criteria; `docs/research-report.md` has the design research.

## Commands

The toolchain (rojo 7.4.4, lune 0.11.1, selene 0.31.0) is pinned in `rokit.toml`. `rokit install` puts it in `~/.rokit/bin`, which may not be on PATH. In Git Bash, prefix commands with `export PATH="$HOME/.rokit/bin:$PATH" &&`.

```bash
lune run tests/run                  # all unit tests (Lune, outside Studio); `1/3`, `2/3`, `3/3` run a third each
selene src                          # lint
rojo build -o build/BombRush.rbxl   # rebuild the committed place file
rojo serve                          # live sync to Studio via the Rojo plugin
python tools/agent_dashboard.py     # read-only Claude + Codex dashboard on http://127.0.0.1:8770
```

- **Tests:** `tests/run.luau` is one file of `suite(...)` / `test(name, fn)` blocks using the `eq`/`near` helpers. There's no filter flag. To focus on one test while iterating, temporarily comment out the others or run its body in a scratch Lune script.
- **Lint globals:** selene uses the minimal `roblox_min.yml`, not the full Roblox std. If selene flags a real Roblox/Luau global (as with `ColorSequence`, `NumberSequence` and `math.sign` before), add it there rather than working around it.
- **Before committing:** run tests, lint and build, and commit the rebuilt `build/BombRush.rbxl` with the change.
- **Line endings:** source files are CRLF in the working tree. Keep new files CRLF; Git normalizes them.

## Architecture

Rojo maps `src/shared` → `ReplicatedStorage.Shared`, `src/server` → `ServerScriptService.Server` (`init.server.luau` is the Script), and `src/client` → `StarterPlayer.StarterPlayerScripts.Client` (`init.client.luau` is the LocalScript). **Everything in the world is built from code at server start** (`World.luau`), with the ArenaDeck material variant supplied by `default.project.json`.

- **Pure rules vs. Roblox wiring.** `src/shared/Rules/*` are pure state machines and maths: time passed in, no Roblox APIs, vectors as plain `{X,Y,Z}`. Keep pure logic there with tests. Lune fixtures also cover selected wiring, including rectangular court construction and map rotation. Server modules wire them to instances.
- **Server-authoritative.** Every remote is declared in `src/shared/Net.luau`; client→server remotes are type-checked and rate-limited in `init.server.luau` (`Config.RateLimit`). Clients render from snapshots cached in `State.luau`.
- **One interface for players and bots** (`Combatant.luau`): combat and match code never branch on player vs. bot.
- **Modes are config-driven** (`Config.ModeOrder` / `Config.Modes`). Team2 alternates Rect and Presses on successful starts. Set `Config.ForceMap` to one of those IDs to pin a playtest. A combatant's `side` is its team name, or its own id in FFA.
- **Tunables:** all gameplay numbers, sounds, timings and colours live in `src/shared/Config.luau`. Sounds are Roblox-licensed Pro Sound Effects, built-in `rbxasset://` sounds, or our own (sources in `assets/sfx/`, trimmed and uploaded as audio assets), played through `Fx`.

Details: `docs/architecture/overview.md` (dependencies, server frame, remotes and snapshots, authority) and `docs/systems/*.md` (match and bomb, combat, movement, vote and AFK, UI, performance). Status and known issues: `docs/PROJECT_STATUS.md`. Visual style (palette, materials, lighting, type): `docs/art-direction.md`; all colours come from `Config.Palette`.

**Client gotchas:**
- Per-frame UI code asks `Screen.size(gui)`, never `gui.AbsoluteSize` (it forces a layout). Touch buttons are `TouchControls`, not ContextActionService's. TVs get `Screen.scale()` and `Screen.edge()`. See `docs/systems/ui.md` ("Phones, tablets and TVs") and `docs/systems/performance.md`.
- Characters use the avatar joint upgrade: joints are `AnimationConstraint`s, and `C0` is read-only. `SwingAnim` poses joints by writing `Transform` in `PreSimulation`, layered over the Animator's pose.
- Your own swing animates on input (prediction); the server echo is skipped.
- `ChatClear` shrinks the chat window a little at start and, through `ChatClear.place`, keeps top-centre UI (the HUD's score/timer/hint block; the intermission plate places itself, level with the top bar) centred but scaled down to clear the chat. Use it for any new top-of-screen UI.
- The camera is a custom over-the-shoulder `CameraController`, always on with fixed zoom and FOV (`Config.Camera`; Roblox's own shift lock is disabled in `default.project.json`). It steps aside while `State.voteOpen` is true. Camera shakes go through `CameraController.kick`, not `Humanoid.CameraOffset`.

## Studio playtesting (Roblox Studio MCP)

`.mcp.json` configures the `Roblox_Studio` MCP server. Notes from using it:
- **The open place isn't synced automatically.** It's the untracked `BombRush.rbxl` at the repo root, not `build/`, and Studio has no Rojo plugin. To sync, in Edit mode: run `python tools/studio_sync.py` in the background, then send the whole of `tools/studio_sync.luau` through `execute_luau` (Edit). It updates changed scripts, creates new modules, never deletes, and reports size mismatches and scripts missing from `src/`. The server exits after 2 idle minutes.
- **Some properties can't be set from `execute_luau`** (e.g. `TextChatService.ChatVersion`): set them in `default.project.json` and, for the open place, by hand in Studio's Properties panel. Only the user saves the place file.
- **Script edits need Edit mode.** Stop any running playtest first.
- **`execute_luau` gets its own copy of modules.** Changing `Config` from the command bar doesn't affect the running game. To change tunables during a playtest, parent a new `Script` to `ServerScriptService` that requires `Config` and sets the values.
- **Tool calls add several seconds of latency.** Time-sensitive checks (voting before a countdown ends, catching a swing) must run inside a single `execute_luau` call. Long blocking calls can time out and drop the client session.
- **Balance playtests:** `tools/playtest/` has reusable scripts: `bot_profile.server.luau` (set bot behaviour/Config live), `victim_state.server.luau` (why each hit landed) `combat_log.client.luau` (plays N bot-only matches and logs swings, parries, misses, counter-kills) and `client_profile.client.luau` (script time per frame by function). Send each file's text through `execute_luau`; results come back as attributes. Results and chosen values are recorded in `docs/systems/combat.md`.
- **Quick, controlled tests:** anchor bots and pivot them aside (they still swing), and watch client remotes from `execute_luau` (Client) to verify behavior.

## Team workflow

The main session is the project manager; specialist subagents are in `.claude/agents/` (`gameplay-engineer`, `ui-engineer`, `qa-engineer`). **Main session: read `docs/TEAM_WORKFLOW.md` before delegating.** Rules every agent follows:
- **Single writer per area.** `gameplay-engineer` owns `src/shared/**`, `src/server/**` and `tests/run.luau`; `ui-engineer` owns `src/client/**`; the manager owns docs, tooling, `build/`, git and PRs. QA is read-only.
- **Stay inside the assignment.** Report anything out of scope instead of doing it.
- **Studio is one shared instance.** Only one agent drives it at a time; stop playtests when done.
- **Reports are short:** changed files, decisions, test/lint results, unresolved issues.
- **Codex reviews gameplay changes.** OpenAI Codex (the Codex plugin, or the `codex` CLI from Git Bash; there is no `codex` MCP server) reviews (read-only) every change to `src/shared/**` or `src/server/**` before it is committed; see step 6b in `docs/TEAM_WORKFLOW.md`.
