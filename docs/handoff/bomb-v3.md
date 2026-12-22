# Bomb v3 "Slowburn": design and handoff (2026-12-21)

Request (Rowan): improve the bomb model with Blender. Original, creative, AAA quality, instantly recognisable,
easy to look at, fits the game's style. State: **modelled, uploaded (asset 119743943739002) and in the game; checked in Studio.**

## Why the current one fails
Seen in `art/renders/ingame/bomb_v2_world.jpg` and `carry_v3_firstperson.jpg`: a sci-fi gimbal orb. It has no fuse,
so it doesn't say "bomb"; the panels are blown-out flat white; the two spinning rings clutter the silhouette; and the
pale disc behind it (`OutlineRing`, `Config.Highlight.BombOutlineThickness` 0.45, brightness 2.5) washes it out.

## Design
A round ink ball with one fat fuse that winds round it as a spiral. **The fuse on the ball is the real timer.**
- **Silhouette:** clean sphere, chunky gold collar cocked ~15 degrees off vertical, thick curled fuse tail with a spark
  star at the tip. Must read as a bomb at 40 px and from every side.
- **Body:** deep ink (`#151626` to `#2C3150`, the kit's INK), big soft bevels, a recessed channel spiralling pole to pole.
- **Fuse:** 12 fat glowing gold segments in the channel. They go dark from the bottom up as the fuse burns, with a
  spark at the burning end. Red only when the fuse is low (art-direction rule).
- **Sport cues:** two ivory rubber-edged grip pads left and right, where the carrier's hands sit; gold bolts; a small
  ivory base foot. No text, no face, no team colours.
- **Restraint:** three values only (ink, gold glow, ivory). No spinning rings; motion is the spark, a slow turn on the
  ground, and a small swell near zero.

## Technical facts
- Ball is 2.6 studs across (`makeBombPart`, server/Match.luau); first person draws it at 1.9. Keep the sphere 2.6 and
  centred on the pivot; the tail may rise above it. Check the tail against the carrier's face at
  `Config.Bomb.CarryOffset` (0, -0.2, -1.7) and against the FuseGui number and PICK UP label (4.4 studs up).
- Modelling kit: `art/scripts/hammer_v2_kit.py` (Rig, lathe, tube, torus, painter colours, baked AO in corner colours;
  `HV_GAME=1` for the Roblox build). It is Z-up, front +Y. `Rig.off` starts at (0,0,TOP): set it to zero for the bomb.
  `hammer_v2_game.py` shows the GLB + JSON export, `hammer_v2_look.py` the still renders. Blender 5.3 is at
  `C:/Program Files/Blender Foundation/Blender 5.3/blender.exe`; run it headless with `-b --factory-startup`.
- Loading: follow `loadRigged` in server/ArtAssets.luau (corner colours, parts near white, half-turned meshes, exact
  size and place from a generated table). The old path (`repair` + `normalizeBomb`, flat colours by part name) loses
  baked colours. The template must keep a PrimaryPart named "Core" and the name "Bomb".
- Drawing: `BombVisuals.newArtBomb` / `poseArtBomb` serve both the world bomb and `CarryView`. They spin parts named
  RingA/RingB and recolour the core and every Neon part from the server ball's colour, which `Fx.luau` (~line 1488)
  blinks gold/red while carried. The segments need the fuse fraction as well (`State` bomb fuse,
  `fuseDuration` = `Config.Bomb.FuseDuration`; practice bombs may differ, so check).
- Keep the code-built fallback for when the asset doesn't load. Old v2 source: `art/scripts/bomb.py`.
- Not checked yet: how the v2 hammer GLBs were uploaded, and whether the HUD `core` icon should match the new bomb.

## Order
1. `art/scripts/bomb_v3.py`, stills from four sides plus a 40 px thumbnail, critique, refine.
2. Export, upload, load in ArtAssets, animate in BombVisuals, thin the OutlineRing.
3. Check on the ground, carried in third person, first person and low fuse in Studio (place 101565483274008; it was in
   Play mode, and Rowan allows stopping playtests to patch).
4. Codex review for the src/server and src/shared changes, tests, selene, build, docs, commit (no need to ask).

## Model, as built (`art/scripts/bomb_v3.py`)
Stills: `art/renders/bomb_v3/sheet.png` (front, side, back / top, 7 of 12 burnt, full; 40 px thumb in the corner).
- **Changed from the design:** the fuse goes dark from the top down, the way a lit fuse burns into the ball. So `seg01` is
  the top segment and goes first, `seg12` the last. The winding is 2.5 turns, tilted 15 degrees with the collar and tail.
- Mesh names are `<pivot>_<material>`: `seg01_glow` to `seg12_glow`, `spark_glow`, and `fixed_*`. In the `HV_GAME=1`
  build they are `head_metal`, `head_paint`, `segNN_paint` and `spark_paint`: 15 meshes, 8,468 triangles. That build also
  writes `src/shared/BombRig.luau`, the part table `ArtAssets.loadRigged` places the parts from.
- In the game: `Fx` keeps the fuse seconds in the ball's client-side `BR_FuseLeft` attribute; `BombVisuals.poseArtBomb`
  darkens the segments by it, flickers the burning one and turns the star to the camera. Practice bombs stay full.
- Tried and dropped: segments standing proud of the ball (looked like a beehive) and a pad with a centre bolt (looked
  like an eye).
- Could be better: a sliver of `seg` shows beside each grip pad. The star is thin seen edge-on, so turn it to the camera.
- The tail tip is 3.08 studs above the ball's centre: check it against the FuseGui number and the first-person view.

## Studio check (2026-12-21, published place, scripts patched in Edit)
- On the ground, first-person carry, carried by a bot, low fuse: all correct, no errors. Dark segments followed
  `1 - left / 18`, plus the flickering one; under 4 s the lit ones blink red.
- `Config.Highlight.BombOutlineThickness` went from 0.45 to 0.14 and `BombOutlineBrightness` from 2.5 to 1.3.
- The HUD's bomb icon (`Icons.ids.core`) is rendered from this model by `art/scripts/bomb_icon.py`. The `bash`,
  `steal`, `relay`, `mode_4teams`, `finisher` and `codex` icons use the same render (`replica/codex/render.ps1 -Bomb`).
  `codex` is not used in the game, so it was not uploaded. Phones not tested.
