# Brief: slide-jump (Pass B, rules + server)

Task: add the slide-jump to the Skid. The pure movement rules and their tests, the Config values, and the server side: remote phases, gates, combat refusals while airborne in a slide-jump, telemetry. Claude Code does the client (`src/client/**`) in parallel against the interface below.

Branch / worktree: `codex/slide-jump` in `../robloxgame-codex`

Files you may change:
- `src/shared/Rules/MovementRules.luau`
- `tests/run.luau`
- `src/shared/Config.luau` (only `Config.Skid`, and `Config.RateLimit.Move_Skid` if you need to)
- `src/shared/Net.luau` (the `Move_Skid` comment only)
- `src/server/init.server.luau` (the `Move_Skid` handler only)
- `src/server/Match.luau`, `src/server/Practice.luau` (`playerSkid`, `endSkid` and skid expiry)
- `src/server/Combat.luau` (swing and parry gates)
- `src/server/Combatant.luau` (new skid fields and helpers)
- `src/server/Telemetry.luau`, `src/shared/Rules/TelemetryRules.luau`

Do not touch: everything else (in particular `src/client/**`, `docs/**`, `build/`).

Context to read: `CLAUDE.md`, `AGENTS.md`, `docs/AI_TEAM.md`, `docs/systems/movement.md` (the Skid), `docs/proposals/combat-movement-overhaul.md` sections 2 and 3 (the design and values), `docs/systems/telemetry.md`, then `src/shared/Rules/MovementRules.luau`, `src/client/SkidClient.luau` (read only: how the client drives the skid today), `src/server/Match.luau` (`playerSkid`, `endSkid`, skid expiry in `update`), `src/server/Practice.luau` (the same), `src/server/Combat.luau`.

## Spec

**The mechanic.**
- **Slide-jump:** pressing jump during a skid keeps 100% of the horizontal speed through the air. In the air there's no friction, and steering is slower.
- **Landing:** if the player lands into a slide (the client decides: the key is held at landing, or pressed within `LandWindow` after it), the slide continues. It gets `LandBoost` (which ignores the `BoostCooldown`), and its duration timer restarts, so the chain can continue.
- **Landing without a slide:** the skid ends and the player drops to walking pace. That's the "break the chain" rule.
- **Jumping too early:** a jump before `JumpCooldown` (measured from the slide's start or last landing) ends the skid, as today.

**`Config.Skid`:**
- **Changed values:** `MinEntrySpeed` 10 (was 12), `MaxSpeed` 40 (was 38), `Friction` 7 (was 12), `MaxDuration` 2.2 (was 1.5).
- **New keys** (comment each one):

| Key | Value |
|---|---|
| `CarrierBoost` | 4 (the carrier's entry boost, instead of `Boost`) |
| `CarrierMaxDuration` | 1.5 |
| `JumpRetention` | 1.0 (fraction of horizontal speed kept at takeoff) |
| `AirTurnRate` | `math.rad(40)` |
| `CarrierAirTurnRate` | `math.rad(30)` |
| `JumpCooldown` | 0.15 (seconds from the slide's start or last landing before a slide-jump is allowed) |
| `CarrierJumpCooldown` | 0.3 |
| `LandWindow` | 0.25 |
| `LandBoost` | 4 |
| `CarrierLandBoost` | 2 |
| `MaxAirTime` | 2.0 (on a jump, the server keeps the skid alive at least this long) |
| `AirborneHeight` | 1.5 (studs above standing height that the server counts as airborne) |

- **Unchanged:** `CarrierMaxSpeed` 26 and everything else.

**`MovementRules`** (pure, tested; keep the existing signatures working, adding optional params at the end):
- `skidEntry(horizSpeed, boostReady, isCarrier, cfg)`: the carrier uses `CarrierBoost`.
- `skidStep(speed, dir, wantDir, dt, isCarrier, cfg, airborne: boolean?)`: when airborne, no friction and `AirTurnRate`/`CarrierAirTurnRate`. The turn speed loss and the max-speed clamp still apply.
- `skidOver(speed, elapsed, cfg, isCarrier: boolean?, airborne: boolean?)`: never over while airborne. On the ground, over when `speed < EndSpeed` or `elapsed >= ` the max duration (`CarrierMaxDuration` for the carrier).
- `skidJump(speed, sinceStart, isCarrier, cfg): number?`: nil if `sinceStart` < the jump cooldown (carrier variant). Otherwise `min(speed * JumpRetention, max speed)`.
- `skidLand(speed, isCarrier, cfg): number`: `min(speed + land boost (carrier variant), max speed)`.
- `inLandWindow(sinceLand, cfg): boolean`: `0 <= sinceLand <= LandWindow`.
- `airborne(heightAboveStand: number?, cfg): boolean`: true when nil (no floor found) or `> AirborneHeight`.
- Update `SkidConfig` with the new fields.

**Remote.** `Move_Skid(active: boolean, phase: string?)`, where `phase` is nil, `"jump"` or `"land"`. In `init.server.luau`, drop the event if `phase` is anything else. Update the `Net.luau` comment. The client sends:
- `(true)` to start a skid, as today.
- `(false)` to release or end it (also on landing without a slide, or a too-early jump).
- `(true, "jump")` when a slide-jump takes off.
- `(true, "land")` when it lands into a continued slide.

**Server (`Match.playerSkid` and `Practice.playerSkid`, the same behaviour in both):**
- **`Combatant` fields:** add `skidStartedAt` (the start or last landing) and `skidAir` (a slide-jump in progress). Reset both in `resetCombatState` and when the skid ends.
- **Start** (`(true)`, no phase): as today. Also set `skidStartedAt = t`, `skidAir = false`, and the duration `MaxDuration` or `CarrierMaxDuration` (+ `ServerGrace`).
- **`"jump"`:** requires an active skid, not already airborne, and `t - skidStartedAt >= ` the jump cooldown minus 0.05 s of latency slack. Otherwise call `endSkid(c, t, true)`. On success:
  - `skidAir = true` and `skidUntil = max(skidUntil, t + MaxAirTime)`.
  - Call telemetry.
  - Fire the cue `"skid"` with `{ model, active = true, phase = "jump" }`.
- **`"land"`:** requires an active skid with `skidAir`. Otherwise send `Move_SkidEnd` to the client and `endSkid`. On success:
  - `skidAir = false` and `skidStartedAt = t`.
  - `skidUntil = t + ` the duration + `ServerGrace`.
  - Call telemetry.
  - Fire the cue `"skid"` with `{ model, active = true, phase = "land" }`. The `LandBoost` speed itself is the client's (it owns the physics), so no cooldown is spent.
- **Ending** (`(false)`): as today.
- **Gates:** keep the existing gates (stun, wind-up, recovery, lockout, parrying, cooldown, live).
- **Airborne check:** add `Combatant:isSlideAirborne(now)`. It's true when the combatant is skidding and either `skidAir` is set or a server raycast from the root (excluding the character) finds the root more than `AirborneHeight` above its standing height (HipHeight + root half-height). Put the comparison in `MovementRules.airborne`.

**Combat:**
- **Swing and parry while slide-airborne:** `Combat.swing` and `Combat.parry` are refused while `isSlideAirborne`. A fast player must land before fighting.
- **Unchanged otherwise:** a swing, parry or dash on the ground still ends the skid.

**Telemetry:**
- **Counts:** `slideJumps` and `slideLands`.
- **Chain length:** the number of lands in one skid, from start to end. Record it when the skid ends, and add `chainMedian` and `chainMax` to the summary, for everyone and for humans, like the other numbers.
- **Docs:** don't edit `docs/systems/telemetry.md`. List the new keys in your report.

**Anti-cheat:** no cap changes are expected (40 < 110; carrier 26 < 40). Confirm it in your report.

## Acceptance criteria
- All `MovementRules` functions above exist with tests covering: the carrier variants, airborne friction and turn rate, `skidJump` before and after the cooldown, the `skidLand` clamp, the land-window edges, `skidOver` while airborne, and `airborne` with nil and threshold values. Existing tests still pass, after updating any that relied on the old Config numbers (the tests carry their own config copy).
- `Move_Skid` with an invalid `phase` is ignored. `"jump"` too early, `"jump"` while not skidding, and `"land"` while not airborne all end the skid server-side and tell the client.
- While slide-airborne, swing and parry are refused. On the ground they behave as before.
- Practice and Match behave the same.
- `skidStartedAt` and `skidAir` are reset on death, respawn, round reset and skid end.
- No player-vs-bot branching. All numbers come from `Config.Skid`.

Checks: `export PATH="$HOME/.rokit/bin:$PATH" && lune run tests/run && selene src && rojo build -o build/BombRush.rbxl`. Don't commit the build file. Keep source files CRLF.

Report: append it below under "## Codex report" (files changed, decisions, test/lint/build results, open issues, disagreements; under 25 lines), and commit everything on `codex/slide-jump`. Don't merge, push, rebase or touch other branches.


## Codex report

- `src/shared/Rules/MovementRules.luau` and `src/shared/Config.luau` implement the slide-jump rules and tuning, including carrier variants.
- `src/shared/Net.luau` and `src/server/init.server.luau` document, validate, and route the optional skid phase.
- `src/server/Combatant.luau`, `src/server/Match.luau`, and `src/server/Practice.luau` track skid phases, expiry, and resets. Both contexts use the same phase transitions and notify clients on refusal.
- `src/server/Combat.luau` refuses swing and parry while slide-airborne, including the server floor raycast fallback.
- `src/server/Telemetry.luau` and `src/shared/Rules/TelemetryRules.luau` add `slideJumps` and `slideLands` under `counts` and `humanCounts`. Summary keys are `chainMedian`, `chainMax`, `humanChainMedian`, and `humanChainMax`. A skid with zero lands contributes a zero, and match end closes any open chains.
- `tests/run.luau` covers the movement rules and both populations' chain statistics.
- Decisions. Config holds the specified 0.05 s jump slack. The skid remote limit is 16 events/s to cover two phase messages per 0.15 s minimum jump interval.
- Anti-cheat caps still cover both skid speeds (40 < 110 and carrier 26 < 40).
- Checks. Lune passed 97 tests. Selene reported 0 errors, 0 warnings, and 0 parse errors. Rojo built `build/BombRush.rbxl`, excluded from the commit. The Rokit shims returned OS error 3, so the checks used the pinned executables directly.
- Open issues. Studio verification of client integration and live timing is pending.
- Disagreements. None.

- Commit blocked. Git could not create the linked worktree index.lock under robloxgame/.git/worktrees/robloxgame-codex (Permission denied). The implementation and report remain in the worktree.

## Codex report (follow-up 1)

- Files changed. Combatant.luau tracks and resets the post-skid airborne deadline. Match.luau and Practice.luau start tracking through endSkid and poll for ground contact in their update loops. This handoff records the results.
- Decisions. Reused the existing server raycast and airborne threshold. The first grounded check clears the deadline so a later jump does not reapply the combat restriction. The deadline expires at Config.Skid.MaxAirTime after skid end.
- Results. Pinned Lune passed 97 tests. Selene reported zero errors, warnings, or parse errors. Rojo built build/BombRush.rbxl, and the original artifact was restored after verification.
- Open issues. Live Roblox Studio verification of release and landing timing is pending.
