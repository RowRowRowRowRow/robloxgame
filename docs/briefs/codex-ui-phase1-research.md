# Codex: UI research for Bomb Rush (phase 1 of 2)

Rowan (the owner) has put you, Codex, in charge of creating Bomb Rush's UI. Claude only relays instructions. Rowan's request, verbatim in substance: research UIs that would be good for this game, matching its style and all; take time to research and come up with several references of UIs, including UIs found inside and outside of Roblox. After that (phase 2, a separate run) you will build 2 different UIs for the game, including the voting UI.

Work in this checkout only: C:/Users/row2r/robloxgame-codex-ui (a git worktree on branch ui/codex-concepts). Live web search is on.

Read first: CLAUDE.md, README.md, docs/art-direction.md (palette, materials, type), docs/systems/ui.md, docs/references/hud/ (the selected Concept C brief, target image and results/ screenshots of the current in-game HUD), src/client/Hud.luau, HudView.luau, HudClaude.luau (the current default HUD Rowan picked), VoteUi.luau, MenuUi.luau, ProgressUi.luau, RoundStats.luau. Understand every screen the player sees: lobby menu rail and Locker, mode vote, VS intro and round stats, match HUD (score, clock, fuse, abilities, possession, goal markers, kill feed, respawn), rewards.

Deliverable for this phase: docs/ui-research/CODEX_UI_RESEARCH.md containing
1. At least 12 references, at least 5 from Roblox games and at least 5 from outside Roblox (console/PC/mobile games, sports broadcasts, esports overlays). For each: name, platform, a link to a page showing the UI (no downloaded or copied artwork), what screen it is (HUD, vote/lobby, menu, results), and what to take from it for Bomb Rush specifically.
2. Voting/lobby-vote references in particular (map/mode vote screens in and outside Roblox).
3. Constraints that matter for us: phone readability, Roblox top bar and chat, touch buttons, ChatClear for top-centre UI, Config.Palette, licensed Roblox fonts only, UI built from Frames/UIGradient/UIStroke (no invented asset ids, no uploads).
4. Two clearly different UI directions for phase 2 (name, one-paragraph concept, palette/type/shape language, how the HUD and the vote panel look in each), both matching the game's existing style (art-direction.md).
Keep it concise and useful. Don't modify source code in this phase. End by summarising the two directions in a few lines.
