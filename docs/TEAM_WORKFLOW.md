# Team workflow (for the main session)

The main Claude Code session is the **project manager**: it plans, delegates, integrates, commits and reports. Workers are the subagents in `.claude/agents/`. Workers never spawn agents, commit, or expand their assignment.

## Roster

| Agent | Model | Owns (single writer) | Use for |
|---|---|---|---|
| `gameplay-engineer` | sonnet | `src/shared/**`, `src/server/**`, `tests/run.luau` | mechanics, rules + tests, remotes, server bugs, balance |
| `ui-engineer` | sonnet | `src/client/**` | HUD, vote panel, camera, input, effects, sounds |
| `qa-engineer` | sonnet (opus for high-impact reviews) | nothing (read-only; drives Studio) | independent review, static checks, Studio playtests, bug repro |
| built-in `Explore` | haiku | nothing | wide searches when the answer, not the files, is needed |

The manager owns `CLAUDE.md`, `docs/**`, `default.project.json`, `tools/**`, `build/`, git and PRs, and is the architect: architecture calls and cross-system design stay in the main session (strongest model, full context) rather than a separate architect agent.

Not created yet, add only when a recurring need appears:
- **performance-engineer**: when frame time, memory or network traffic becomes a real problem (more players, bigger arenas). It would use the Studio `rbx-perf-profiling` / `rbx-scene-analysis` skills.
- Splitting `gameplay-engineer` into gameplay and Roblox/networking roles: only if server work regularly runs in parallel on separate files.

## When to delegate (and when not)

Do it in the main session when the change is small (a few files, one subsystem), when it needs the conversation's context, or when explaining it would cost more than doing it. Most single requests fall here.

Delegate when:
- The work splits into pieces with **disjoint files** (e.g. server rule + client UI): one engineer each, in parallel.
- A large implementation would flood the main context with file reads.
- An **independent review** is worth it: new remotes, anything touching `Match.luau`'s update loop, combat resolution, anti-cheat, or data that crosses client/server. Skip QA review for copy, tuning numbers and isolated UI tweaks; the manager's own checks are enough.

Never run two agents on the same files or the same problem. Studio is one shared instance: only one agent (or the manager) drives it at a time.

## Assignment template

```
Objective: <one sentence>
Files: <paths to read/edit>          Don't touch: <paths>
Constraints: <conventions, Config keys, remotes to use>
Acceptance criteria: <checkable bullets>
Report: changed files, decisions, test/lint results, open issues (under 20 lines)
```

Give only the context the worker needs: paths and facts, not the conversation. Point to `docs/systems/<x>.md` instead of pasting it.

## Flow for a substantial task

1. Read only the relevant files and docs; plan; spot file overlaps.
2. Assign implementation to the owner(s); parallel only for disjoint files.
3. Read the reports and the diff (`git diff --stat`, then the changed hunks).
4. Run `lune run tests/run`, `selene src`, `rojo build -o build/BombRush.rbxl` (cheap, deterministic) before any LLM review.
5. Studio check: sync with `tools/studio_sync.*`, then the manager or `qa-engineer` playtests. Prefer numeric `execute_luau` assertions to screenshots.
6. QA review for high-impact changes only.
6b. **Codex review** (OpenAI Codex, through the Codex plugin or `codex review` / `codex exec --sandbox read-only` from Git Bash): before committing any change to `src/shared/**` or `src/server/**`, send Codex the diff (`git diff`) with the acceptance criteria and ask for a read-only review: correctness bugs, exploits, broken rules from `CLAUDE.md`. Tell it not to edit files. Treat its findings like a QA report: verify each one, fix what holds up, and in the final report list what was fixed and what you disagreed with (and why). Skip it for docs, copy and pure tuning numbers. If Codex isn't available, say so and carry on. Note: the Codex sandbox can't commit in a linked worktree on this machine, so Claude commits Codex's finished work unchanged on its branch (author "Codex (via Claude Code)").
7. Update `docs/PROJECT_STATUS.md` (and a `docs/systems/` page if behaviour changed), commit with the rebuilt place, push, update the PR body if scope grew.
8. Report: what changed, what was tested and how, what's unverified.

## Cost discipline

- Default to no agent. One agent per independent piece; no second opinions unless the change is high-risk.
- Workers run on sonnet; use opus (`model: "opus"` on the Agent call) only for hard reasoning or high-impact reviews; haiku for searches and mechanical edits.
- Don't re-read unchanged files or re-run repo-wide searches; reuse earlier results.
- Prefer scripts and tests over LLM checks. Screenshots cost about 1.5k tokens each: take one per screen you need to judge visually.
- Note roughly how many agents a task used in the final report. If a request would need several agents and long playtests for a small gain, say so before starting.
- Ask the user before big architectural changes (e.g. splitting `Match.luau`, changing the networking model) or anything beyond the request.
