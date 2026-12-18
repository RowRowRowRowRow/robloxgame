# Brief (Codex): Split Orbit VFX vertical slice

18 December 2026 · Build · Based on your report `docs/research/hammer-skins-vfx-research-codex.md`

## Goal

Rowan approved the first four picks from your report, built on **Split Orbit** (style key `binary`). Make Split Orbit's swing identifiable in silhouette and its K.O. recognisable with the sound off.

1. **Shape the stroke.** Two rails converging on the downstroke, centre of the arc mostly transparent. Replaces Split Orbit's current plain ribbons/core strip.
2. **One clear instant at contact.** Replace the decorative expanding two-ring wave (`binaryContact` in `SkinFx.luau`) with one small directional mark from the striking face: the two tracks meet at one bright point, then two chips escape in opposite directions. Keep the shared combat K.O. signal untouched.
3. **Payoff in the owner's hand.** On a confirmed hammer K.O. by the local player wielding Split Orbit, run one white reflection from face to collar on the viewmodel (and world hammer in shoulder view) during recovery. Once per K.O., no replay of the swing.
4. **Sound tail.** A paired light ceramic/glass tick about 70 ms after the clang, quieter than the clang, start of the hit unchanged. Use a sound id **already in `Config.luau`** or a built-in `rbxasset://` sound (no new uploads). Through the pooled `Fx` sound path. Suppressed during parry or urgent fuse cues if that hook exists cheaply.

## Constraints

- **Files you may edit:** `src/client/SkinFx.luau`, `src/client/HammerFx.luau`, `src/client/ViewModel.luau`, `src/client/Fx.luau`, `src/client/Performance.luau` if needed, and `src/shared/Config.luau` **only** inside the `binary` skin entry and the Sounds/HitSounds tables. Tunables go in Config.
- **Do not touch** `src/client/Featured*.luau`, `src/server/**` (including `ArtAssets.luau`), docs, `build/`, or anything else. Those files have uncommitted work by someone else: don't revert or reformat them.
- **No new uploaded assets.** If a trail texture would need an upload, build the rail shape procedurally (Trail width/transparency sequences, two Trails, Beams) and leave a clearly named optional `Texture` field in Config defaulting to nil.
- **Performance:** follow the low/mobile budgets in your report (≤6 world burst particles per contact on low, 0 Beams on low for the stroke, ≤4 Trails). Route every `Emit` through the existing budget helpers. Respect reduced motion (no traveling flash; static fallback).
- Clean up everything on cancel, character replacement, skin swap and view switch. Never change `C0`; use `Transform` if posing.
- Other skins must look and behave exactly as before. Classic unchanged.
- Client-only cosmetics: no new remotes, no server changes. Use the attribution path the client already has for hammer K.O.s; note (don't fix) the bot/swap attribution issue you flagged.
- CRLF line endings, existing code style, `Config.Palette` colours only.

## Done when

- `lune run tests/run` passes and `selene src` is clean (toolchain in `~/.rokit/bin`; in Git Bash `export PATH="$HOME/.rokit/bin:$PATH"`). Don't run `rojo build`; don't drive Studio.
- Final report: changed files, what each of the four picks does and where, Config keys added, budget counts on normal and low, anything you couldn't do.
