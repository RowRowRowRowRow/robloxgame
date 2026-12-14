# AGENTS.md

Instructions for Codex (and other non-Claude agents) in this repo.

- **Read `docs/AI_TEAM.md` first:** your role, which files you may change, the worktree and branch rules, and the brief and report format. Then read `CLAUDE.md`.
- **`CLAUDE.md`** is the project guide: commands, architecture, conventions and team rules. Everything there applies to you too.
- **Two modes.** Implementing: only when a brief in `docs/handoff/` assigns you a task, working only in your own worktree and branch, changing only the files the brief lists. Reviewing: when Claude Code sends you a diff, edit nothing and only report. In both modes, never merge, rebase, reset, stash, force-push, push to the working branch or revert Claude's changes.
- **Review for:** correctness bugs, exploits (the server is authoritative; see `docs/architecture/overview.md`), behaviour that differs from the stated acceptance criteria, and broken rules from `CLAUDE.md` (all tunables in `src/shared/Config.luau`, pure rules in `src/shared/Rules` with tests, one interface for players and bots).
- **Report:** findings ranked by severity, each with file:line, a concrete failure scenario and a suggested fix. Say plainly when you found nothing.
- **Roblox Studio** is a single shared instance: don't drive it unless asked.
- **Tools:** `lune run tests/run`, `selene src` and `rojo build -o build/BombRush.rbxl` are safe to run (the toolchain is in `~/.rokit/bin`).
