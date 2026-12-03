# Brief: round 3A, match integrity fixes (from Codex audit 2)

Task: fix BR2-01, BR2-02, BR2-05, BR2-08, BR2-09 and the server half of BR2-06 from `.agent-logs/audit-2.log` (your own audit).

Branch / clone: `codex/round3-match` in `../br-codex-c`. Your sandbox can't commit: leave the changes and Claude commits them.

Files you may change: `src/server/Match.luau`, `src/shared/Rules/MatchRules.luau`, `src/server/init.server.luau`, `src/server/Telemetry.luau`, `src/shared/Rules/TelemetryRules.luau`, `src/server/Combatant.luau`, `src/server/Practice.luau` (the eliminate cue only), `src/shared/Rules/AntiCheatRules.luau`, `src/shared/Config.luau` (new keys only), `tests/run.luau`.
Do not touch: `src/client/**`, `src/server/Vote.luau`, `src/shared/Rules/VoteRules.luau` (a parallel vote task), `src/server/Bots.luau`, `src/shared/Rules/BotRules.luau` (a parallel bot task).

## Spec
- **BR2-01:** the carrier's goal safeguard stays active during movement exemptions. Teleports reset the baseline position. Knockback, dashes and explosions get a bounded allowance from their known velocity and duration, instead of skipping the check.
- **BR2-02:** in FFA, a player who leaves before Results is removed from the active standings (`MatchRules.removeSide`, with tests), so they can't win or force sudden death.
- **BR2-05:** a winning goal goes through `GoalPause` first, so the scorer banner shows. `MatchEnded` is emitted when that pause ends (tests in MatchRules). Ordinary goals are unchanged.
- **BR2-08:**
  - **Swing and dash:** if the client sent a direction argument and it fails validation, drop the request. A missing argument keeps today's fallback behaviour.
  - **Skid:** the `Move_Skid` phase check stays as is.
- **BR2-09:** telemetry counter-kill attribution tracks recent blocks per attacker, and expires them with `CounterKillWindow`.
- **BR2-06 (server half):** `Practice.eliminate`'s cue payload gets `practice = true`. Claude's client uses it to keep practice knockouts out of the match kill feed.

## Acceptance criteria
- New pure logic has tests. Tests, `selene src` and `rojo build` pass. CRLF kept. No player-vs-bot branching.

Checks: `lune run tests/run`, `selene src`, `rojo build -o build/BombRush.rbxl` (toolchain in `C:/Users/row2r/.rokit/bin`; if the shims fail, use the pinned binaries as before). Don't commit or keep a modified build file.

Report: append `## Codex report` here (under 20 lines).
