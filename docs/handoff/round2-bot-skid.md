# Brief: round 2B, bots that skid

Task: let bots use the Skid, so bot matches show the movement and bots chase and escape faster. Server only.

Branch / clone: `codex/round2-bot-skid` in `../br-codex-b` (commit there).

Files you may change: `src/server/Bots.luau`, `src/shared/Config.luau` (the `Bots` table only), `src/shared/Rules/BotRules.luau` and `tests/run.luau` (for pure decision logic).
Do not touch: everything else. If you need a Combatant or Match helper, report it instead of adding it. `src/server/Practice.luau`, `Match.luau` and `World.luau` belong to a parallel task.

Context to read: `CLAUDE.md`, `AGENTS.md`, `docs/AI_TEAM.md`, `docs/systems/movement.md` (the Skid and slide-jump: players simulate it on their client with `MovementRules`; the server gates it with `Match.playerSkid`, `endSkid`, `skidUntil`), `docs/systems/combat.md` (the Bots section), then `src/server/Bots.luau`, `src/shared/Rules/MovementRules.luau`, `src/server/Combatant.luau` (`knockback`, skid fields), `src/server/Match.luau` (`playerSkid`, `endSkid`; read only), `src/client/SkidClient.luau` (read only: how a player's skid drives the root with a Plane `LinearVelocity`).

## Spec
- **Simulation:** bots are server-simulated (`root:SetNetworkOwner(nil)`), so a bot skid is simulated on the server with the same `MovementRules` (`skidEntry`, `skidStep`, `skidOver`) and a Plane-mode `LinearVelocity` on the bot root, like `SkidClient`.
- **Server state:** set the same state the server uses for players: `skidUntil`, `skidStartedAt`, the Skid and SkidBoost cooldowns, and the `skid` cue so clients show sparks and the slide pose. The cleanest way is to start it through the match's existing skid gate. `Match.playerSkid` takes a Player, so either factor out what you need inside `Bots.luau`, or report the missing helper. Don't edit Match.
- **When a bot skids:** it's moving at `Skid.MinEntrySpeed` or more, the Skid cooldown is ready, it's not carrying the bomb (keep carrier bots simple), and its move target is more than `Config.Bots.SkidMinDistance` (new, 18 studs) away and roughly straight ahead (within `Config.Bots.SkidMaxTurn`, new, 30 degrees). Gate it with `Config.Bots.SkidChance` (new, 0.35 per think tick when eligible).
- **Steering:** the bot steers its skid toward its current move target with `skidStep`.
- **When it stops:** when `skidOver` says so, or when it's about to swing, parry or dash (the existing combat code already calls `endSkid`; make sure the bot's own velocity constraint is removed whenever the skid ends for any reason).
- **No slide-jump for bots in this task.**
- **Testing:** put the decision ("should this bot skid now?") in `BotRules` as a pure function with tests.

## Acceptance criteria
- In a bot-only match, bots visibly skid (the `skid` cue fires for bot models), and the server's skid state stays consistent: no constraint left on a root after the skid ends, and a skid always ends.
- No player-vs-bot branching outside `Bots.luau`. Numbers in Config.
- Tests, `selene src` and `rojo build` pass. CRLF kept.

Checks: `lune run tests/run`, `selene src`, `rojo build -o build/BombRush.rbxl` (toolchain in `C:/Users/row2r/.rokit/bin`). Don't commit the build file.

Report: append `## Codex report` here (under 20 lines), including anything you needed from files you couldn't touch. Commit on `codex/round2-bot-skid` if your sandbox allows it; otherwise leave the changes and say so.

## Codex report

- `src/server/Bots.luau` drives and steers the bot skid each frame using the routed movement target. It uses the shared skid state, cooldowns, telemetry and model cue, and removes the driver after interruption or body replacement.
- `src/shared/Config.luau` adds the three bot skid tunables. `src/shared/Rules/BotRules.luau` implements eligibility, with boundary cases covered in `tests/run.luau`.
- Decisions. Alignment uses actual planar velocity. Active knockback takes priority, and bomb pickup ends the bot skid. The player-only start gate is mirrored in Bots using `Combatant.startGroundSkid` and `Match.endSkid`. No additional helper needed.
- Results. Lune 109 passed, 0 failed. Selene 0 errors, warnings or parse errors. Rojo build passed to a temporary place file to preserve the tracked build. The Rokit shims returned OS error 3, so the checks used the pinned executables directly.
- Open issues. Studio bot-only cues and physics await live verification. Changes are ready for Claude to commit on `codex/round2-bot-skid`.
- Disagreements. None.
