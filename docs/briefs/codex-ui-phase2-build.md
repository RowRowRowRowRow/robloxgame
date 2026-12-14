# Codex: build two UIs for Bomb Rush (phase 2 of 2)

Rowan put you, Codex, in charge of the UI; Claude only relays. You finished the research in docs/ui-research/CODEX_UI_RESEARCH.md. Now build the 2 different UIs described there, in this checkout: C:/Users/row2r/robloxgame-codex-ui (branch ui/codex-concepts). Each UI must include the match HUD AND the voting UI (the lobby mode vote). Restyling other screens (menu rail, Locker, round stats, rewards) is welcome if time allows, but HUD + vote come first.

Rules:
- Client only: edit/add files under src/client/ (and docs). Don't change src/shared or src/server, gameplay, remotes or balance.
- Both new UIs must be switchable at runtime without breaking the current default: the HUD already has variants selected by the player attribute BR_Hud (see Hud.luau, HudView.luau; "claude" is the default and stays the default). Add yours as new BR_Hud values (e.g. "codexA", "codexB"), drawing only from the HudView contract (extend HudView if you need more data, keeping HudClaude working). Give the vote UI the same treatment: keep VoteUi's current look as default and add your two styles behind an attribute (e.g. BR_Vote = "codexA" / "codexB"), driven by the same vote state VoteUi uses. One attribute that switches both (e.g. BR_Ui) is fine too; document it.
- Draw-only modules, no per-frame Instance creation, no invented asset ids or uploads, licensed Roblox fonts, Config.Palette colours. Slanted shapes: UIGradient rotates in pixel space through the frame centre and its 0..1 range spans the centre line clipped to the box (L = min(W/cos r, H/sin r)), so long panels need end caps (see HudClaude.panel / capCut).
- Respect ChatClear for top-centre UI, the Roblox top bar, touch controls and phone sizes.
- Must pass: `export PATH="$HOME/.rokit/bin:$PATH" && lune run tests/run && selene src && rojo build -o build/BombRush.rbxl`. Commit your work on the branch with clear messages (don't push, don't touch main).
- Add a preview fixture for each so a screenshot can show a busy state (carrier with fuse, scores, abilities on cooldown; vote panel mid-vote with counts and a countdown).
Finish with a short report: files changed, how to switch between the UIs (attribute names/values), what each looks like, and known gaps.
