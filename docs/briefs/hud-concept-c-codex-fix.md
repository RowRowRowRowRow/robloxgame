# Fix pass for HudCodex.luau (Codex version of the Concept C HUD)

Your file is in the Studio playtest now. Edit ONLY C:/Users/row2r/AppData/Local/Temp/BombRush-ConceptC-137d7a/src/client/HudCodex.luau (a copy of the repo's current src/client/HudCodex.luau; Claude copies it back). The repo is C:/Users/row2r/robloxgame (read-only for you): HudView.luau, Hud.luau, ChatClear.luau, the brief docs/references/hud/Bomb-Rush-HUD-Claude.md and image C-Hybrid-Sports-Arcade.png.

Measured in Studio (Claude tested UIGradient on Frames):
- UIGradient.Rotation is in PIXEL space: edges are perpendicular to the rotated direction, the 0.5 keypoint passes through the frame centre.
- With a rotation, the 0..1 keypoint range spans the line through the centre clipped to the box: L = min(W/|cos r|, H/|sin r|). For a wide frame (e.g. 236x54, r ~ 26 deg) L ~ H/sin r ~ 120 px, so keypoints 0 and 1 land well INSIDE the frame: a single gradient cannot cut both ends of a long plate. Your plate() computes edge = cut/(width+cut) assuming the span is the width, so wide plates (score wings, clock, banner, chip, SCORE tag) are cut too short, and text ends up outside the coloured shape. Tiles (180x104) are nearly OK by luck.
- Fix suggestion (Claude's own approach, use it or not): build each slanted plate from a plain middle rectangle plus two end-cap frames, each exactly cut x height, whose gradient step at 0.5 is their own diagonal.

Screenshot findings at 914x479 (scale ~0.52): the fuse ring sits on the YOU HAVE THE BOMB banner, the banner text is barely legible and mostly uncovered by its plate; otherwise the tiles, shield icon and key hints read well. Fix the plate geometry, keep the banner legible at small scales, keep the module contract and draw-only rule, keep selene clean (run: export PATH="$HOME/.rokit/bin:$PATH" && selene <file>). Reply with a 3-line summary.
