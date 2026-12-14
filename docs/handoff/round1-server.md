# Brief: round 1, server fixes (from Codex audit 1)

Task: fix BR-03, BR-05, BR-08, BR-09 and the server half of BR-10 from `.agent-logs/audit-1.log` (your own audit; the findings are summarised below).

Branch / clone: `codex/round1-server` in `../br-codex-server` (a full clone, so you can commit there).

Files you may change: `src/server/Bots.luau`, `src/server/Combat.luau`, `src/server/Match.luau`, `src/server/Practice.luau`, `src/server/World.luau` (only to expose arena dimensions), `src/shared/Rules/*` (new pure modules allowed, e.g. `BotNavRules.luau`), `src/shared/Config.luau` (new keys only), `tests/run.luau`.
Do not touch: everything else. In particular `src/client/**` belongs to the parallel client task.

Context to read: `CLAUDE.md`, `AGENTS.md`, `docs/AI_TEAM.md`, `docs/systems/combat.md`, `docs/systems/match-and-bomb.md`, `docs/systems/movement.md`, then the files above.

## Spec
- **BR-03:** 4 Teams bots stop running into the plus arena's inside walls. Add a pure waypoint selector, with tests: given the plus arena's centre and arm half-widths/lengths, a start point and a target, return the target if the straight segment stays inside the playable plus, else the centre (or the nearest arm mouth). Cover perpendicular arms, the same arm, and a segment that already clears the corner. Bots use it for `MoveTo` on the Plus pitch only; Rect is unchanged.
- **BR-05:** a swing doesn't hit through solid arena geometry. After the cone test, raycast from the attacker's root to each target's root against the arena only (exclude every character, bomb, goal volume and anything non-collidable). Skip a target whose line is blocked. One blocked target must not stop others in the same swing.
- **BR-08:** Fuse Burn is refused while the carrier is slide-airborne (`Combatant:isSlideAirborne`), in Match and Practice. The fuse and the Burn cooldown are untouched by a refused burn.
- **BR-09:** each bot picks one attack target per think tick (carrier priority within `Bots.SwingRange`, else the nearest enemy in range) and calls `trySwingAt` once, so the reaction timer for a stationary fallback target isn't reset every tick. Add a test if you can make the choice pure.
- **BR-10 (server half):** the `eliminate` cue in `Match.eliminate` gets `respawnAt = t + Config.Match.RespawnDelay + 0.25` (the same moment the server's explicit `LoadCharacter` runs) when the victim is a player. `t` is the server clock (`workspace:GetServerTimeNow()` via `now()`).

## Acceptance criteria
- New pure logic has tests. All tests pass, `selene src` is clean and `rojo build` succeeds.
- No player-vs-bot branching in combat code (bots are only in `Bots.luau`). All numbers in `Config`.
- CRLF line endings kept.

Checks: `lune run tests/run`, `selene src`, `rojo build -o build/BombRush.rbxl` (toolchain in `C:/Users/row2r/.rokit/bin`). Don't commit the build file.

Report: append `## Codex report` here (files changed, decisions, results, open issues, things to check in Studio; under 25 lines). Commit on `codex/round1-server`.

## Codex report

- `src/server/Bots.luau` routes Plus movement through the centre when needed and selects one attack target per think tick. Punishable-target pursuit remains a movement priority.
- `src/server/World.luau` exposes the Plus navigation dimensions, using the existing two-stud clamp inset.
- `src/shared/Rules/BotRules.luau` and `tests/run.luau` add pure waypoint and attack-target selection with six regression tests.
- `src/server/Combat.luau` raycasts against solid pitch or practice-room parts after cone checks. Each blocked target is skipped individually.
- `src/server/Match.luau` and `src/server/Practice.luau` reject airborne slide Burn before fuse or cooldown changes. Match uses one server deadline for the player elimination cue and explicit respawn.
- `src/shared/Config.luau` adds the existing 0.25-second player respawn grace as a tunable.
- Checks passed using the pinned Rokit executables directly after the shims returned OS error 3. Lune 106 passed, Selene zero errors or warnings, and Rojo built successfully.
- Studio follow-up with Claude: check perpendicular Plus bot routes, a swing with both a blocked and a clear target, airborne Burn in both contexts, and the player respawn cue timing.
- Disagreements: none.
- Commit blocked: the workspace sandbox denied creation of .git/index.lock during git add. Source, tests, and this report remain in the working tree. The rebuilt place file was not staged.
