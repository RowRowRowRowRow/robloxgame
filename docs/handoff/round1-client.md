# Brief: round 1, client fixes (from Codex audit 1)

Task: fix the client-side bugs BR-01, BR-02, BR-04, BR-06, BR-11 and the client half of BR-10 from `.agent-logs/audit-1.log` (your own audit; the findings are summarised below).

Branch / clone: `codex/round1-client` in `../br-codex-client` (a full clone, so you can commit there).

Files you may change: `src/client/Input.luau`, `src/client/SkidClient.luau`, `src/client/KnockbackClient.luau`, `src/client/Hud.luau`, `src/client/State.luau` (only if needed).
Do not touch: everything else. In particular `src/server/**`, `src/shared/**` and `tests/run.luau` belong to the parallel server task.

Context to read: `CLAUDE.md`, `AGENTS.md`, `docs/AI_TEAM.md`, `docs/systems/movement.md`, `docs/systems/combat.md`, `docs/systems/ui.md`, then the files above, plus `src/shared/Config.luau`, `src/shared/Rules/MovementRules.luau`, `src/shared/Knockback.luau` and `src/server/Combat.luau` (read only).

## Spec
- **BR-01:** a pressed action that is refused never costs the skid. Before `SkidClient.stop(true)` in swing, dash and Burn, apply the locally known gates: `locked()`, live play, and the Swing or Dash cooldown from `State.cooldownReadyAt`. Also check for the carrier: swing (`Config.Combat.CarrierCanSwing`), and Burn's fuse (refused if fewer than `Burn.FuseCost + Burn.MinFuseAfter` seconds would remain; read the fuse from `State`) and its cooldown. If a gate fails, keep the skid and do nothing else.
- **BR-02:** a landing that opens the land window must not be ended by the old slide's duration or speed checks during that window. While `landedAt` is pending, skip `skidOver` and expire only by `LandWindow`. A re-press inside the window continues the chain as today.
- **BR-04:** when the client's own dash velocity (`KnockbackClient`) arrives while a predicted skid is running, don't let two velocity constraints fight. Pick the simplest correct rule. Suggested: if a skid is active when a knockback for our own character starts, stop the skid first (`SkidClient.stop(true)`), so only the dash drives the root.
- **BR-06:** predicted swings must mirror the server's known gates (not dashing: track our own dash end locally from `Config.Combat.DashDuration` after a dash press that looked accepted; not in our own unblocked parry window; not mid slide-jump). If the server refuses a swing we already animated (no `swing` Fx cue for us arrives within ~0.25 s of the press), release `committedUntil` so the next parry or dash isn't swallowed.
- **BR-10 (client half):** the server's `eliminate` cue will carry `respawnAt` (server time, the same clock as `workspace:GetServerTimeNow()`) when the victim is a player. If the cue is for our character and has `respawnAt`, drive the HUD respawn countdown from it. Keep the local `Humanoid.Died` path as the fallback.
- **BR-11:** while we carry the bomb and `Config.Combat.CarrierCanSwing` is false, the HUD swing row reads `SWING  CARRYING` in grey instead of `READY`. It goes back to normal on drop.

## Acceptance criteria
- Each bullet above implemented, with no behaviour change outside it.
- `selene src` clean, `rojo build -o build/BombRush.rbxl` succeeds, `lune run tests/run` still passes (you don't add tests in this task).
- CRLF line endings kept.

Checks: `lune run tests/run`, `selene src`, `rojo build -o build/BombRush.rbxl` (toolchain in `C:/Users/row2r/.rokit/bin`). Don't commit the build file.

Report: append `## Codex report` here (files changed, decisions, results, open issues, things to check in Studio; under 25 lines). Commit on `codex/round1-client`.

## Codex report

- `src/client/Input.luau` gates swing, dash, and Burn before ending a skid, tracks dash and parry windows for swing prediction, and releases unconfirmed swing commitment after 0.25 s.
- `src/client/SkidClient.luau` lets the pending landing window expire on its own timer.
- `src/client/KnockbackClient.luau` ends the active skid before applying server-ordered velocity.
- `src/client/Hud.luau` uses the local player's elimination deadline when supplied, falls back to Humanoid.Died, and shows the grey carrying swing row.
- Practice Burn checks its cooldown and skips the fuse check because practice has no fuse cost.
- Lune: 100 passed, 0 failed. Selene: 0 errors, warnings, or parse errors. Rojo: built successfully. Ran pinned executables directly after Rokit shims failed to resolve their paths.
- Studio follow-up: verify refused inputs preserve the skid, the landing re-press and dash overlap, parry counters and unconfirmed swings, the carrier HUD, and respawn timing after the server cue change lands.
- Disagreements: none.
- Commit blocked: this session has read-only access to .git. Git could not create .git/index.lock, so the changes remain unstaged on codex/round1-client.
