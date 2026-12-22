# Bomb Rush HUD and UI icons (ForgeGUI)

Generated with ForgeGUI using the style identity **Bomb Rush HUD icons** (`fed243ef-d4ea-4405-a9a9-e61d741eea4f`).
That style's image reference is our own Concept C board (`docs/references/hud/C-Hybrid-Sports-Arcade.png`). The third-party game screenshots in `docs/references/` were used only as written guidance. They were never uploaded or used as image input.

Style rules (from `docs/art-direction.md` and the Concept C HUD brief):
- Bold, chunky, flat-shaded glyphs with a thick deep-navy outline (`#151B25`). They must read at 40 px. There is no text inside an icon.
- Palette only: warm white glyph body, blue and orange accents, core gold (core, coins, goals, parry), acid green (ready/positive), violet (cosmetics/FFA), red only for threat.
- Transparent PNGs. The originals are in `src/`, and 256 px copies are in `256/`.

## Set

| Group | File | Used for |
|---|---|---|
| Actions | swing | Swing tile (hammer) |
| | parry | Parry tile (shield) |
| | dash | Dash tile (double chevron) |
| | bash | Carrier's Bomb Bash (core shove) |
| | blink | Blink ability |
| | grapple | Grapple ability |
| | shockwave | Shockwave ability |
| | lock | Locked tile (padlock) |
| Match | core | The bomb, possession. Since 2026-12-21 rendered from the v3 model: `art/scripts/bomb_icon.py`, straight to `final/`. `bash`, `steal`, `relay`, `mode_4teams`, `finisher` and `codex` use it too: `replica/codex/render.ps1 -Bomb` |
| | goal | Goal ring / SCORE marker |
| | ko | K.O. (kill feed, stats) |
| | steal | Steal |
| | relay | Relay assist |
| Progression | coin | Coins |
| | level | Level / XP |
| | quest | Daily quests |
| | win | Wins (trophy) |
| | reward | Rewards |
| Menu | locker | Locker |
| | practice | Practice / sparring |
| | settings | Settings |
| | stats | Stats |
| | skins | Skins |
| Modes | mode_ffa | Free-for-all |
| | mode_2teams | 2 Teams |
| | mode_4teams | 4 Teams |
| Awards | mvp | MVP |
| | finisher | FINISHER |
| | kaboom | KABOOM |

## Status (2026-12-14)

Done: core, swing, parry, blink (`src/` originals 1254 px, `256/` trimmed squares, `preview.jpg` at 256/64/40 px on gunmetal).
Blink is the weakest: busy, on its own disc. Redo it with a simpler subject.

Not generated: the other 25 in the table, because the ForgeGUI account ran out of credits. One `generation_gui` icon costs about 1,600 to 2,300 credits. The free allowance is 10,000 a month and next refills on 2027-01-15. The rest of the set needs roughly 40-55k credits, or about 5 a month on the free allowance.

How each was made: `generation_gui`, type `gui_icon`, count 1, reference image = the Concept C board (ForgeGUI asset `d0c336b9-89ee-49df-b159-c406232bf290`). Prompt pattern:
`Game HUD icon "<Name>" for a Roblox arena sport: <subject, with palette hexes>. Bold chunky silhouette, thick deep navy (#151B25) outline, flat two-tone cel shading, one soft highlight, readable at 40 px, centred with even padding, transparent background, no text.`
A `generation_image` type `mixed` test gave a worse result (wide canvas, off-model cage), so don't use it.

## Full set by Codex (2026-12-14)

ForgeGUI ran out of credits, so Codex drew the rest of the set locally (WPF vector paths: `art/ui/icons/replica/codex/render.ps1`, `parts.ps1`, `icons.ps1`). Brief: `docs/briefs/icon-set-codex.md`. Rowan picked Codex's style over Claude's PIL replica (`replica/compare.png`).
- 26 icons, 512 px RGBA, in `art/ui/icons/replica/codex/`: everything in the table above, plus a simpler Blink to replace the busy ForgeGUI one. Overview: `replica/codex/sheet.png`.
- The ForgeGUI originals (core, swing, parry) stay in `src/` and `256/`. Together the two folders make up the complete set.
- Weakest at 40 px: finisher (the flag loses definition) and shockwave (busy). Both are usable.
- Not in the game yet: they need uploading as Roblox Image assets, then wiring into the HUD and menus.

## Ability icons (2026-12-16)

rewind, barricade, pad, tether, slick, throw, mine: `replica/codex/abilities.ps1`, rendered to `final/` with `render.ps1 -Abilities`. Uploaded 2026-12-16; ids in `client/Icons.luau`.
