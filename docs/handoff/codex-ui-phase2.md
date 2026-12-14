# Bomb Rush UI concepts

The [phase 2 brief](../briefs/codex-ui-phase2-build.md) assigns client UI and docs on `ui/codex-concepts`. The [research](../ui-research/CODEX_UI_RESEARCH.md) covers both directions.

## Preview in a Studio client

Run this on the client during play. Change `style` to `"codexB"` for Core Workshop. The two attributes can also be set independently.

```luau
local p = game:GetService("Players").LocalPlayer
local style = "codexA"
p:SetAttribute("BR_Hud", style)
p:SetAttribute("BR_Vote", style)
p:SetAttribute("BR_HudPreview", true)
p:SetAttribute("BR_VotePreview", nil)
```

- The carrier fixture freezes a 2–1 match at 01:42 with 5.4 seconds of fuse, Bash cooling down and both unavailable slots locked. Touch hides desktop keys.
- For a lobby shot, clear `BR_HudPreview` and set `BR_VotePreview` to boolean `true` for the configured ballot or string `"multi"` for all three modes. The preview freezes at 8 seconds with 4 votes for your pick. It disables casting. The live match and vote timers continue.
- Clear both preview attributes to use live snapshots. Restore `BR_Hud = "claude"` and remove `BR_Vote` to return to the defaults. The older `"codex"` and `"legacy"` HUD values still work.

## Codex report

- `src/client/ConceptKit.luau` supplies palette-based shapes, fonts and chat-aware placement.
- `src/client/Hud.luau`, `HudView.luau` and `HudConcepts.luau` add switching, a carrier fixture, device-aware ability slots, score and possession displays, fuse gauges and goal tags.
- `src/client/VoteUi.luau` and `VoteConcepts.luau` reuse the existing vote rules, snapshot, controls and remote. Only the new ballots render above the menu.
- Circuit Broadcast pairs a continuous ribbon, italic scores and segmented ring with a Ready ticket. Core Workshop pairs bolted plates and a cell gauge with a raised Ready switch.
- 181 tests passed. Selene was clean and Rojo built the place using the pinned binaries directly after the Rokit launchers failed. The tracked build was left unchanged.
- A temporary Lune harness checked both skins with mock UI objects at 844×390, 1366×768, 1920×1080 and 390×844, including chat, ties, critical fuse, vote lock and instance reuse.
- Studio rendering, input and overlay fit still need a playtest. Other screens retain their existing styling.
