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

## Codex report

- `src/server/Vote.luau` rejects casts after the deadline, freezes the locked ballot, and seats from the current eligible roster.
- `src/shared/Rules/VoteRules.luau` and `tests/run.luau` share and test the casting guard, including the exact deadline.
- `src/client/VoteUi.luau` shows the panel in practice, disables voting at lock or expiry, and gives mouse clicks over vote buttons priority over practice swings.
- `src/client/CameraController.luau` releases mouse capture whenever the vote panel is open.
- Decisions: Rejected casts leave AFK status intact. The locked panel stays up through the delay if every eligible player leaves. Rojo built to a temporary file, which was removed.
- Checks: Lune 107 passed, 0 failed. Selene 0 errors, warnings or parse errors. Rojo build passed. Git diff whitespace check passed.
- Studio pending: In practice, check cursor release, vote activation without a swing, swings away from the buttons, and camera recapture when the panel closes. Check button inactivity at zero and disconnect a voter during the lock delay to verify fixed counts and winner with the remaining roster.
- Disagreements: none.
