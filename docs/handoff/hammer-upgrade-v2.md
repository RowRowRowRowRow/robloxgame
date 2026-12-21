# Hammer upgrade v2: Legendary and Exclusive

Status 2026-12-21 (later): modelling kit written and the first Split Orbit model exported. **No preview page, animation or effects yet; six hammers not started.** See the last "Progress" section at the end.

## The request (Rowan)

"Improve the current legendary + exclusive model hammers plus their animations and vfx. Be creative and innovative, make it look visually pop and triple A quality. Show me the results here, before you put them into the game."

- Show results in the chat first. Don't touch `src/`, `Config`, Studio, asset uploads or the existing `art/` outputs until Rowan approves.
- This request covers Legendary VFX too, so the older "leave Legendary VFX alone" rule doesn't block it.
- Still standing: Exclusives must clearly beat Legendaries, each effect is original to its hammer, no text on kills, colours baked into textures, no grey or stormy drift.

## What holds the current set back (judged from the renders)

- Low facet counts show on round forms (Split Orbit's moons, Rink Captain's face, Victory Lap's cup).
- Large flat single-colour surfaces, with little secondary or fine detail.
- Every head is one rigid piece: nothing on the model moves at idle, on the swing or on the hit.
- Shafts are bare and nearly the same on all seven.
- All seven share one swing (`Config.Swing`); only trails and particles differ.

## Direction (Claude's proposal, not yet seen by Rowan)

Main idea: **each head is a small machine that reacts**: idle loop, wind-up charge, strike, recovery.

| Hammer | Id | Model upgrade | Moving parts | Swing and K.O. |
| --- | --- | --- | --- | --- |
| Split Orbit | `binary` | Smooth crescents, cratered and inlaid, round a banded planet | Crescents counter-rotate in a gyroscope; they close on wind-up | Crescent trails; an eclipse closes, then a corona burst |
| Kiln Crown | `kiln` | Glazed brick drum, molten seams, chimney crown | Vents open, crown lifts with heat | Molten ribbon; a kiln stacks up and fires a glazed crown |
| Sky Fold | `prism` | Faceted crystal core in a folding origami frame | Wings fold shut on wind-up and snap open on impact | Spectrum ribbon; paper-glass bird unfolds and flies |
| Cloud Nine | `tempest` | Fuller sculpted cloud, layered gold bolts | Bolts slide out and charge; cloud puffs breathe | Bright sky-blue and gold, not grey; sunlit thunderhead and one gold strike |
| Core Breaker | `corebreaker` | Finer shell plates, deeper core, clamp pistons | Shell opens round the core as it charges, slams shut on impact | Keeps Core Breach, with the head itself breaching |
| Rink Captain | `skipper` | Smooth sculpted seal, stitched cap, ice-set drum | Seal claps flippers, blinks, cap bounces | Keeps Freeze Frame, bigger ice and crowd confetti |
| Victory Lap | `victorylap` | Smooth lathe-turned cup, feathered wings, laurel | Wings beat, star spins, wings spread on impact | Keeps Podium Finish, with the winged star taking a lap |

Rowan approved the three Exclusive finishers on 2026-12-20: build on those ideas, don't replace them.

## Suggested way to show it

An interactive 3D page (Three.js) in the chat: each hammer as a turntable with Idle, Swing and K.O. buttons and a before/after toggle, plus stills. Export GLBs from Blender for it. Label it as a preview: its lighting and particles are not Roblox's.

## Constraints found

- Geometry source: `art/scripts/hammer_catalogue.py` (six hammers), `hammer_core_breaker.py`, `hammer.py`, `brlib.py`. Write v2 as new scripts and output folders; the originals export over `art/exports/hammer/` and `art/blender/`.
- Frame: 1 unit = 1 stud, shaft along +Z, shaft top at z = 2.8, striking face on +Y. Shaft length 5.6.
- Names the game relies on: prefix `BR_HammerCB_`, with ShaftCore, HeadShell and FaceGlow. HeadShell's lower edge sets the hand position. HeadGlow and FaceGlow take the team colour.
- Current catalogue checks: head extents within 115% of standard, at most 5,000 triangles and 14 meshes, one material per mesh, all manifold, head stays right of the crosshair in first person. More detail and moving parts need higher triangle and mesh limits; that is a decision to raise with Rowan.
- Moving parts need separate meshes with their own pivots, plus client code to drive them. That doesn't exist yet.
- Swing timing is fixed by the server: raised at 0.23 s, strike at 0.35 s, ready at 0.65 s. Slam: raised 0.25, held to 0.48, strike 0.6, ready 1.05. Style may change inside those times, not the strike moments.
- Machine: Snapdragon X Plus, Adreno GPU, 8 cores, about 0.8 GB RAM free when checked. `brlib.render` uses Cycles on the CPU, so keep renders small and run one Blender at a time. Blender 5.3 is in `C:\Program Files\Blender Foundation`.

## Next steps

1. Build one hammer end to end first (model, moving parts, swing, K.O.), look at it, and fix the quality bar.
2. Build the other six to that bar.
3. Show Rowan all seven in the chat and wait for approval before any game work.

## Progress (second session, 2026-12-21)

Built (all new files, uncommitted, nothing in `src/` touched):
- `art/scripts/hammer_v2_kit.py`: modelling kit. `Rig(key)`, `.shaft()` (z from 0 at the pommel) or `.head()` (z from the shaft top), `.pivot(name, loc, parent)`, `.add(pivot or None, material, colour, *pieces)`, `.build(path)`. Solids: `lathe`, `drum`, `torus`, `ball`, `box`, `plate` ((y,z) outline across x), `tube`, `helix`, `blob` (melts ellipsoids together; meant for the cloud and seal, not yet run), `displace`. Colour is `'#hex'`, `(low, high[, axis])` or `f(co)`. Bevels are lightened and ambient occlusion is baked into corner colours.
- `art/scripts/hammer_v2.py`: `binary()` (Split Orbit), shared `collar()` and `strike()`, and `old(key)`, which exports the current model for the before/after toggle. Extra hammers go in `art/scripts/hammer_v2_more.py` as a `HAMMERS` dict that it imports automatically. If both files need `collar`/`strike`, move those into the kit first (avoids a circular import).
- Run: `"/c/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup -P art/scripts/hammer_v2.py -- binary old` (21 s with both). Each id is independent, but `stats.json` is read then rewritten, so parallel runs would lose entries; free RAM is also only about 0.9 GB.
- `art/scripts/hammer_v2_look.py -- <id>`: quick 560 px still into `art/hammer_v2/stills/` (about 6 s).
- Output: `art/hammer_v2/preview/models/binary.glb` (1.4 MB), `binary_old.glb`, `stats.json`.

Measured: Split Orbit v2 is 44,148 triangles and 14 meshes; the current one is 4,612 and 13. 44k is too many: aim for about 12k (Legendary) to 16k (Exclusive) by cutting the 15 grip tori, small balls, torus minor segments and the moon steps. These targets are Claude's, not agreed with Rowan.

Seen in the one still so far (`stills/binary_look.png`): smooth forms, porthole yoke, planet, twin-ribbon shaft and the face all read well. To fix:
- The ivory moon's rim looks ragged, like fur: crater dents are too deep on the silhouette. Make them shallower and keep them on the sides (large |x|).
- The moons are partly hidden by the yoke; make them bigger so the crescent silhouette leads.
- The gold constellation floats off the violet moon's surface.
- The still was overexposed, so judge ivory again under softer light.

Pivots in the GLB are empties named `P_<name>` (binary: `planet`, `ring`, `moonA`, `moonB`). Meshes are `<pivot or fixed>_<material>`. Material names are the contract with the page: `metal paint soft leather rubber` use the corner colours; `glow team planet` (and `lava plasma flame`) are unlit or special. In glTF axes the shaft is +Y and the striking face is -Z, so a smash is rotation.x = -90 degrees.

Preview page plan (guides already read; a plain page, not an artifact type): `art/hammer_v2/preview/index.html` published with `publish_files` with the GLBs beside it (check .glb is accepted; else embed as base64). Three.js as ES modules from cdn.jsdelivr.net, corner colours, bloom, a colourful backdrop per hammer (no grey). Controls: hammer picker, Idle, Swing, Slam, K.O., slow motion, before/after, blue/orange team colour. Needs a `claude:search` meta tag, a 400 px layout and reduced-motion handling. Say on it that lighting, shaders and particles are not Roblox's. Also send Rowan stills or a clip with SendUserFile, since they may be following from another device.

Model ideas settled for the other six:
- `kiln`: separate glazed bricks in courses over a lava core; courses twist like a lock on wind-up; lifting gold crown on a chimney; side shutters open.
- `prism`: spinning gem in a kite frame with a fan of 5 origami blades (cyan to pink) hinged on the X axis: folds on wind-up, snaps open on impact; twisted faceted shaft.
- `tempest`: `blob` cloud, white to sky blue, breathing puffs, layered gold bolts that slide out, a gold sun as the striking face.
- `corebreaker`: about 10 curved shell plates, each on a pivot, round a plasma core; clamp pistons; team-colour clamps; hydraulic shaft with hoses.
- `skipper`: `blob` seal with clapping flippers, blinking eyelids, bouncing stitched cap, team scarf; ice-drum face; tape-wrapped stick shaft.
- `victorylap`: fluted lathe cup, layered feather wings that beat, spinning star medallion, laurel, medal striking faces; fluted navy shaft.

## Progress (third session, 2026-12-21): read superseded where the fourth session differs

- **Split Orbit model fixed**: smooth crescents that lead the silhouette, inset crater dishes, constellation on the surface, slim porthole yoke. 19,652 triangles (was 44,148), 14 meshes. That is still over the 12k aim; cut further only if Rowan wants game-ready budgets, since the preview doesn't need it.
- Build and look in one go: `bash art/hammer_v2/build.sh <ids...> [old]`, then view `art/hammer_v2/stills/sheet.png` (three views per hammer: three-quarter, side, front). About 25 s per hammer.
- `collar`, `strike`, `grip` and the palettes `GOLD INK IVORY` now live in the kit, so `hammer_v2_more.py` can `from hammer_v2_kit import *` with no circular import. New kit helpers: `sector` (curved brick), `star`, `aim` (turn a +Z piece to a normal), `rig.hit(piece, origin, dir, lift)` (surface point on a piece already passed to `add`; plain `hit` only works before `add`, because `add` moves the piece). Default segment counts were lowered.
- Next: write `hammer_v2_more.py` with the six below, then the preview page. Nothing has been shown to Rowan beyond one test still.

Settled geometry (head frame, z from the shaft top, y forward, head centre z about .78; extents y -1.76 to 1.8, x about +-.9, z -.3 to about 2):
- `kiln`: lava drum r .62 along y; 4 brick courses (`sector` r .6 to .8, 10 bricks, staggered) on pivots `course0..3` at (0, y, z), twisting about y; mixed terracotta, cream glaze and plum bricks; brick chimney on top with gold 8-point crown on pivot `crown` (slides up); leather bellows with brass end cap at the back on pivot `bellows` (squashes along y); fixed iron hoops; lava centre in the strike face. No side shutters (they would hit the turning courses).
- `prism`: kite frame of four faceted beams in the yz plane; 8-sided brilliant gem on pivot `gem`; 5 origami blades per side on pivots `blade0..4` hinged at (0, -.55, .55), cyan to pink, x about +-.3, rotating about x: fan open at rest, fold shut on wind-up, snap open on impact; crystal counterweight.
- `tempest`: `blob` body plus 6 separate breathing balls `puff0..5`, coloured by world position so seams blend (white top, sky-blue base, never grey); three-layer gold bolts on `boltL`, `boltR` that slide out along x; turning sun-ray disc `sun` behind the strike ring; gold wind scroll at the back.
- `corebreaker`: plasma ball r .55; 12 dodecahedron shell plates `plate0..11`, each pivot at the plate centroid so the page can push it along (pivot - centre); dark armour with a few cream plates, yellow seam light; team-colour clamp arcs `clampA`, `clampB`; octagonal face on pivot `face` that recoils along y on pistons; rear thruster nozzles; hydraulic shaft with hoses.
- `skipper`: `blob` seal lying along y, face forward over a big ice disc that it hugs as the striking face; `flipL`, `flipR` clap, `lids` blink, `cap` bounces, `tail` flicks; stitched captain's cap, team scarf; tape-wrapped stick shaft.
- `victorylap`: upright fluted gold cup, ridged star medallion above on pivot `star`, layered feather wings `wingL`, `wingR` (outer feathers on `wingL2`, `wingR2`), medal strike faces front and back with laurel leaves; navy, gold and ivory; fluted navy shaft.
- New material names for the page: `ice`, `crystal` (iridescent), `lava`, `plasma`.


## Progress (fourth session, 2026-12-21): read this one first

- **All seven models are built** and look good in stills (`art/hammer_v2/stills/lineup.png`, sent to Rowan). GLBs and `_old` GLBs for all seven are in `art/hammer_v2/preview/models/`; triangle and mesh counts are in `art/hammer_v2/stats/<id>.json` and `<id>_old.json` (one file per hammer, so builds can run in parallel; the old `stats.json` there is obsolete).
- Don't rebuild unless a model changes. `build.sh` now runs up to 3 Blenders at once. Three hammers took 51 s; four took 118 s, so rebuild only what changed, in the background.
- **Next: the preview page** (`art/hammer_v2/preview/index.html`), then swings, slams and K.O.s. Neither is started.
- Pivots (`P_<name>` empties; for the page to animate):
  - `binary`: planet, ring, moonA, moonB
  - `kiln`: course0..3 (twist about the strike axis), crown (slides up), bellows (squash along the strike axis; its pivot is at the front end)
  - `prism`: gem (spin about the shaft axis), blade0..4 (hinge about x, rest angles 78+29i degrees; fold them all towards blade2)
  - `tempest`: puff0..5 (breathe by scale), boltL, boltR (slide out along x), sun (turn about the strike axis)
  - `corebreaker`: core, plate0..9 (push along plate minus core position), clampA (+x), clampB (-x), face (recoils along the strike axis)
  - `skipper`: flipL, flipR, tail, cap, and lids. **`lids` must be hidden except while blinking**, or the eyes look shut.
  - `victorylap`: star, wingL, wingR, with wingL2 and wingR2 as their children (outer feathers)
- Materials the page must shade: `metal paint soft leather rubber paper` use corner colours; `crystal ice` use corner colours, glossy or iridescent; `team` is glowing team colour; `teamcloth` is lit cloth in the team colour (its corner colour is white with baked shading); `glow` uses its corner colour, unlit; `lava plasma planet` are special (lava #FF6A1C, plasma #FFC93C, planet #FFB347 as fallbacks).

### Preview page (same day)

- Built and online as a private artifact: https://claude.ai/artifact/QL4gEL7CXXrDCtJsbDKwxX. Source: `art/hammer_v2/preview/` (`js/fx.js` effect building blocks, `js/stage.js` materials and players, `js/hammers.js` the seven hammers' parts, swings, slams and K.O.s, `js/main.js` loop and controls).
- Local check: launch entry `hammer-preview` (port 8791). In the console, `preview.sheet('kiln', [['swing', .36], ['ko', 2.1]], 3)` draws a contact sheet of moments; `preview.at(id, act, t)` freezes one.
- **Waiting for Rowan's approval.** No game work before that. Open decision for the game version: triangle and mesh budgets (Core Breaker has 49 meshes).
