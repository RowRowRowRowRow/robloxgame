# Brief: round 2A, sparring switch and photo finish (server)

Task: (1) a sparring switch in the practice room that turns the dummy's existing swings on and off; (2) a "photo finish" cue when a goal is scored with very little fuse left. Server and Config only. Claude Code does the client side in parallel.

Branch / clone: `codex/round2-practice-goal` in `../br-codex-a` (commit there).

Files you may change: `src/server/Practice.luau`, `src/server/World.luau` (the practice room only), `src/server/Match.luau` (`_scoreGoal` only), `src/shared/Config.luau` (the `Practice` and `Match` tables only), `src/shared/Net.luau` (comments only, if you document a cue), `tests/run.luau` (only if you add pure logic).
Do not touch: everything else (`src/client/**` is Claude's; `src/server/Bots.luau` belongs to a parallel task).

Context to read: `CLAUDE.md`, `AGENTS.md`, `docs/AI_TEAM.md`, `docs/systems/movement.md` (Practice room section), `docs/systems/match-and-bomb.md`, then `src/server/Practice.luau` (the dummy already has swing code behind `Config.Practice.DummySwings`), `src/server/World.luau` (`buildPractice`), `src/server/Match.luau` (`_scoreGoal`), `src/shared/Rules/BombRules.luau`.

## Spec
1. **Sparring switch**
   - Build a small violet pedestal or lever next to the dummy in `World.buildPractice` with a `ProximityPrompt` ("Sparring", action text "Turn on" / "Turn off", `HoldDuration` 0, `MaxActivationDistance` 8). Expose it on the returned `PracticeRoom` table.
   - Practice keeps a runtime `sparring` flag, starting from `Config.Practice.DummySwings` (still false by default). Triggering the prompt toggles it for the whole room.
   - When on, the dummy uses its existing swing code (interval and jitter as configured). When off, it never swings and any wind-up in progress is cancelled the way the code already cancels swings.
   - Show the state above the dummy with a server-built BillboardGui: `SPARRING` in `Config.Palette.DangerRed` when on, nothing when off. Update the prompt's action text.
   - Fire the existing reliable `Fx_Cue` remote with kind `"sparring"` and payload `{ on = boolean }` to the players in practice on each toggle. Claude's client shows a toast.
   - Only players currently in practice can toggle it (check membership in the prompt handler).
2. **Photo finish**
   - In `Match._scoreGoal`, read the fuse left before the bomb resets (`BombRules` / `self.bomb:fuseEndsAt(t)` minus `t`).
   - If it is `<= Config.Match.PhotoFinishFuse` (new key, 1.5 seconds), fire `Fx_Cue` (the match's `CueRemote`) with kind `"photoFinish"` and payload `{ fuseLeft = number (rounded to 0.1), scorer = carrier.name, color = carrier's side colour (_sideColor) }` to all clients, right after the existing goal cue.

## Acceptance criteria
- The toggle works from the prompt, only for players in practice, and the dummy swings only while it's on. Practice behaviour is otherwise unchanged.
- `photoFinish` fires only on goals with fuse left at or under the threshold, and never on explosions.
- Tests, `selene src` and `rojo build` pass. CRLF kept. All numbers in Config.

Checks: `lune run tests/run`, `selene src`, `rojo build -o build/BombRush.rbxl` (toolchain in `C:/Users/row2r/.rokit/bin`). Don't commit the build file.

Report: append `## Codex report` here (under 20 lines). Commit on `codex/round2-practice-goal` if your sandbox allows it; otherwise leave the changes and say so.
