# AI team: Claude Code (lead) and Codex

This file is the shared handoff for both agents. Claude Code and Codex each read it before starting work. `CLAUDE.md` still holds the project rules (commands, architecture, conventions); this file only covers how the two agents split work.

## Goal

Ship Bomb Rush milestones quickly, without the agents getting in each other's way, while spending each tool's usage limit on what it does best. Claude Code leads. Codex is a second engineer and an independent reviewer.

## Roles

### Claude Code: lead, architect, integrator
Strengths it's used for: planning across the whole repo, long context, design judgement, game feel, docs, driving Roblox Studio (the Studio MCP is Claude-only), and talking to the user.

Owns:
- **Planning:** splitting each feature into tasks and writing the task briefs (below).
- **Areas:** `src/client/**` (UI, effects, input, camera, animation), `docs/**`, `CLAUDE.md`, `AGENTS.md`, `tools/**`, `default.project.json`.
- **Integration:** merging Codex's branches, `build/BombRush.rbxl`, commits on the main working branch, PRs.
- **Testing:** all Studio syncing and playtests.
- **Final say:** on design and on whether a Codex finding gets fixed.

### Codex: implementer and reviewer
Strengths it's used for: carefully implementing a well-specified task, writing thorough tests, debugging a failing test or a hard bug, and close line-by-line code review.

Owns, only when a brief assigns it:
- **Pure rules and their tests:** `src/shared/Rules/**` and `tests/run.luau`.
- **Server code a brief names:** files in `src/server/**`.

Reviews: every Claude change to `src/shared/**` or `src/server/**` before Claude commits it (read-only).

Codex does not plan features, change design or tuning values on its own initiative, edit docs, drive Studio, or talk to the user about direction. It reports disagreements instead.

## How Claude assigns work

**Claude first by default.** Claude orchestrates every task: it plans, then decides for each piece whether Claude or Codex executes it, based on which is stronger at that piece. Codex gets a piece only when it plays to Codex's strengths and Claude says why in its plan (for example "well-specified server mechanic with tests: Codex"). Codex still reviews every Claude change to `src/shared/**` or `src/server/**`.

**Studio checks are numeric first.** Verify with `execute_luau` measurements (positions, distances, states, event logs). Take a screenshot or video only when the result has to be judged by eye (a pose, a look, an effect), one per thing being judged.

## What each agent is stronger at

| Send to Codex | Keep in Claude Code |
|---|---|
| Pure logic plus tests (`Rules/*`) from a precise brief | Breaking a feature into tasks and writing the briefs |
| Server mechanics with clear acceptance criteria | Anything that needs Studio (sync, playtests, measuring) |
| Writing or extending tests for existing code | Client UI, effects and feel (needs looking and judgement) |
| Hunting a failing test or a reproducible bug | Docs, `PROJECT_STATUS.md`, commit messages, PRs |
| Reviewing a diff | Merging, resolving conflicts, final checks |

Rule of thumb: Claude does the work unless a piece is self-contained, can be specified exactly without seeing the game, and is the kind Codex does well (left column). Anything needing the game running, the whole repo in mind, this conversation's context, or a taste call stays with Claude.

## Never undoing each other's work

1. **Separate worktrees and branches.** Codex works only in its own git worktree on its own branch, created by Claude:
   `git worktree add ../robloxgame-codex -b codex/<task>` from the current working branch.
   Codex never touches the main checkout (`robloxgame/`), and Claude never edits files inside `robloxgame-codex/`.
2. **One owner per file per task.** Each brief lists the files Codex may change. Claude doesn't edit those files until the branch is merged. Codex changes nothing else; if another file needs a change, it says so in its report.
3. **Only Claude merges.** Codex commits on its own branch but never merges, rebases, resets, force-pushes, pushes to the main working branch, or deletes branches. Claude merges `codex/<task>` into the working branch after reviewing the diff.
4. **No reverting.** Neither agent reverts, overwrites or "cleans up" the other's changes. If one disagrees with the other's code, it writes the disagreement in its report, and Claude decides (asking the user if it's a design question).
5. **Reviews are read-only.** When reviewing, the reviewer edits nothing and only reports.

## Watching both agents

`python tools/agent_dashboard.py` serves a read-only page at http://127.0.0.1:8770 that refreshes every 3 s. It shows Claude's checkout (branch, uncommitted changes with how recently each was written, recent commits, handoff briefs and whether Codex has reported), and Codex's side (any extra git worktree with its changes and commits, a running `codex exec` / `codex review` job, and the tail of the newest Codex logs).

So the logs show up there, Claude runs every Codex task with its output sent to `.agent-logs/<task>.log` (git-ignored), for example:
`codex exec --sandbox workspace-write -C ../robloxgame-codex "<prompt>" > .agent-logs/<task>.log 2>&1`

## Task brief (Claude → Codex)

Claude writes each brief to `docs/handoff/<task>.md` and commits it before Codex starts:

```
Task: <one sentence>
Branch / worktree: codex/<task> in ../robloxgame-codex
Files you may change: <exact paths>        Do not touch: everything else
Context to read: CLAUDE.md, <docs/systems/x.md>, <specific files>
Spec: <rules, Config keys and values, remote names, edge cases>
Acceptance criteria: <checkable bullets, including tests to add>
Checks: lune run tests/run, selene src, rojo build -o build/BombRush.rbxl (do not commit the build file)
Report: append to the brief under "## Codex report": files changed, decisions, test/lint results, open issues, anything you disagree with
```

## Report (Codex → Claude)

Codex appends a `## Codex report` section to the same brief file on its branch:
- **Files changed:** each file, with what changed.
- **Decisions:** any choices the brief didn't cover.
- **Results:** test, lint and build output.
- **Open issues:** anything unfinished or uncertain.
- **Disagreements:** anything in the brief Codex thinks is wrong.

Keep it under 25 lines. Commit it on `codex/<task>`.

## Review loop (Codex reviews Claude)

Before committing a change to `src/shared/**` or `src/server/**`, Claude sends Codex the diff and the acceptance criteria and asks for a read-only review covering:
- correctness bugs;
- exploits (the server is authoritative);
- behaviour that differs from the criteria;
- broken `CLAUDE.md` rules.

Codex reports findings ranked by severity, each with file:line, a failure scenario and a fix. Claude verifies each finding, fixes the real ones, and tells the user which it fixed and which it rejected, and why. Docs, copy and tuning-only changes skip review.

## Shared rules (both agents)

- **Project rules:** follow `CLAUDE.md`. All tunables go in `src/shared/Config.luau`. Pure logic goes in `Rules/` with tests. CRLF line endings. Never commit secrets.
- **Studio:** Roblox Studio is one shared instance and only Claude drives it.
- **Approvals:** ask the user (through Claude) before any architectural change, new dependency, or anything outside the brief.
- **When stuck:** stop and report rather than guess.
