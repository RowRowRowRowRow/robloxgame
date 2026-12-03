# Brief: round 3B, vote fixes (from Codex audit 2)

Task: fix BR2-03, BR2-04 and BR2-07 from `.agent-logs/audit-2.log` (your own audit).

Branch / clone: `codex/round3-vote` in `../br-codex-d`. Your sandbox can't commit: leave the changes and Claude commits them.

Files you may change: `src/server/Vote.luau`, `src/shared/Rules/VoteRules.luau`, `src/client/VoteUi.luau`, `src/client/CameraController.luau` (only the `State.voteOpen` condition), `tests/run.luau`.
Do not touch: everything else (a parallel match task owns `Match.luau` and the other server files).

## Spec
- **BR2-03:** players in the practice room see the vote panel and can vote from it.
  - **Mouse:** while the panel is open in practice, the mouse is released, as in the lobby.
  - **Rest of the time:** practice controls are unchanged.
  - **Clicks:** make sure a vote click doesn't also trigger a swing in practice.
- **BR2-04:** once the vote locks, the ballot and the announced winner stay fixed through the lock delay. A departing voter doesn't change the launched mode. Seating uses the current eligible roster.
- **BR2-07:** `Vote.cast` refuses after the server deadline (`workspace:GetServerTimeNow() >= endsAt`, or however `Vote` tracks its end time). The client disables the buttons at the same deadline.
- **Tests:** add tests for any pure logic you put in `VoteRules`.

## Acceptance criteria
- Tests, `selene src` and `rojo build` pass. CRLF kept.

Checks: as in the other briefs (toolchain in `C:/Users/row2r/.rokit/bin`). Don't commit or keep a modified build file.

Report: append `## Codex report` here (under 20 lines), including what to check by eye in Studio.
