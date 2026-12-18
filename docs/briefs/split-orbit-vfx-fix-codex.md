# Brief (Codex): Split Orbit readability fix

18 December 2026 · Follow-up to `docs/briefs/split-orbit-vfx-slice-codex.md` (your commit, now `295c084` on `ui/claude-concepts`)

## What the playtest showed

Claude recorded a first-person swing and K.O. on the practice dummy in Studio. Everything fires (both rails enable, `BR_OrbitPoint` + two `BR_OrbitTrack` spawn, `BR_SkinFxReflection` runs, no errors). But it doesn't read:

1. **Hit mark is invisible on a K.O.** The shared K.O. feedback (white puff, white bloom dome, then the red shockwave ring, roughly the first 0.3–0.45 s; see `Config.Swing` Flash*/ImpactHold and the `eliminate` handler in `Fx.luau`) completely covers the 0.36-stud point and 0.13-stud tracks, which have finished by `Mark.Time = 0.21`.
2. **Rails barely show in first person.** The viewmodel hammer is above the top of the frame for most of the downstroke; you only see a short streak at the top right before impact.
3. **Recovery glint** plays during the red ring, so it's hard to notice.

## Fix

- **Hit mark:** make it read at gameplay distance. Scale it up meaningfully (point and tracks several times larger, tracks clearly visible as two lines converging), make it brighter/neon, and on a K.O. **delay or extend it so its key beat lands just after the shared flash peak fades** (tune from the actual Flash/shockwave timings, not guesses). On a non-K.O. contact (slam), keep it immediate. Keep the shared K.O. signal itself unchanged.
- **First-person rails:** make the converging rails visible on screen during the downstroke. Options: place the rail attachments lower on the head / nearer the grip side that stays in frame, lengthen the view trail lifetime slightly for Split Orbit only, or start the convergence later so it happens where the hammer is on screen. Pick what reads best; don't change the swing pose or timing.
- **Glint:** time it to play after the red ring has mostly faded, and make it bright enough to notice on the dark Gunmetal hammer.
- All new numbers in the `binary` entry of `Config.HammerSkins.Fx`. Stay within the low-spec budgets from your report.

## Constraints

Same as the first brief: edit only `src/client/SkinFx.luau`, `HammerFx.luau`, `ViewModel.luau`, `Fx.luau`, and the `binary` entry of `src/shared/Config.luau`. Other skins unchanged. No new assets, remotes or server changes. CRLF, existing style, `Config.Palette` colours.

**Work directly in this checkout (`C:\Users\row2r\robloxgame`), on the current branch. Do not clone, make worktrees, or commit.** Claude reviews, syncs to Studio and commits.

## Done when

`lune run tests/run` passes and `selene src` is clean (`export PATH="$HOME/.rokit/bin:$PATH"` in Git Bash). Report: changed values and why, the new timeline of a Split Orbit K.O. (ms from contact: shared flash, mark, chips, glint, ticks), and anything left uncertain.
