---
name: hammer-modeling
description: Model Bomb Rush hammers in Blender from Python, the way the seven rigged Legendary and Exclusive hammers were made, from idea and moving parts through renders to the Roblox export. Use when asked for a new hammer or hammer skin, to improve or rebuild a hammer's model, or to model another prop (bomb, shield, trophy) in the hammers' style.
---

# Hammer modelling

A hammer is one Python function that headless Blender runs. It builds small solids, paints each one with baked corner colours, and files it under a material and, if it moves, a pivot. You judge it by reading renders and editing numbers. Leave any open Blender window alone.

| File in `art/scripts/` | What it is |
| --- | --- |
| `hammer_v2_kit.py` | Solids, colour, `Rig`, shared `collar`, `strike`, `grip` |
| `hammer_v2_more.py` | Six hammers, the extra helpers `mix facet crown spiral core ring`, and the `HAMMERS` list. **New hammers go here** |
| `hammer_v2.py` | Split Orbit, and the build command |
| `hammer_v2_look.py`, `../hammer_v2/build.sh` | Stills, and build + stills + contact sheet |
| `hammer_v2_game.py` | The slimmer Roblox export |

This is the path for Legendary and Exclusive. Common to Epic hammers have no moving parts and tighter limits (5,000 triangles, 14 meshes): use `hammer_catalogue.py` and the "Hard limits" in `docs/briefs/core-breaker-codex.md`. For other props, copy how `bomb_v3.py` and `blast_guard.py` use the same kit.

## Steps

### 1. Load the bar
Read `hammer_v2_kit.py` in full, look at `art/hammer_v2/stills/lineup.png`, and read the function of the hammer nearest to yours. [references/recipes.md](references/recipes.md) says which hammer already solves which shape. Done when you can name the helpers you'll use.

### 2. Design it in words
**Each head is a small machine that reacts.** Write down:
- the idea in one sentence, and a silhouette none of the existing hammers has
- three colour families: main, dark, trim
- 1 to 5 moving parts, each with an idle, a wind-up and a hit motion
- how the shaft and pommel carry the same theme

Keep it original: rework a reference, don't copy it. An Exclusive must clearly beat every Legendary. Done when every line is filled in.

### 3. Model it
Add a function to `hammer_v2_more.py` and its id to `HAMMERS` on the last line. Go from big to small: the main shape, then supports and bands, then rivets, inlays and carvings. Start from this, which builds as is (much plainer than the bar):

```python
def lantern(r):
    r.head(); cz = .84; BODY = ("#1F4A5E", "#4FB3C9")                                  # head frame: z = 0 at the shaft top
    collar(r, INK)                                                                     # neck; its lower edge places the hands
    r.add(None, "glow", "#FFD98A", drum(.5, 1.5, .04, 24, "y", (0, 0, cz)))            # light showing through the gaps
    for k in range(6): r.add(None, "paint", BODY, sector(.52, .72, 1.5, k*60+6, k*60+54, "y", (0, 0, cz), .05, 6))
    for y in (-.8, .8): r.add(None, "metal", GOLD, drum(.78, .14, .04, 32, "y", (0, y, cz), inner=.45))
    r.add(None, "metal", INK, lathe(fillet([(0, .8), (.7, .8), (.55, 1.4), (0, 1.4)], .04), 28, "y", (0, 0, cz)))
    r.pivot("flame", (0, 0, cz+.72))                                                   # moving part: pivot first, then add to it
    r.add("flame", "crystal", ("#FF8A3C", "#FFF0B0"), facet(lathe([(0, 0), (.3, .25), (.2, .6), (0, .95)], 7, "z", (0, 0, cz+.72))))
    strike(r, 1.72, .72, cz, INK)                                                      # striking face with its team ring
    r.add(None, "metal", GOLD, star(6, .4, .2, .14, (0, 1.72, cz)))
    r.add(None, "metal", INK, drum(.5, .5, .06, 28, "y", (0, -1.05, cz))); r.add(None, "team", "#FFFFFF", torus(.36, .035, (0, -1.31, cz), AX["y"]))
    r.shaft(); core(r, INK, .13)                                                       # shaft frame: z = 0 at the pommel
    r.add(None, "paint", BODY, helix(.15, 2.8, 5.2, 2, .05, 0, 6, 18, 1.6)); r.add(None, "metal", GOLD, ring(2.95, .24, .1), ring(5.05, .24, .1))
    grip(r, ("#3A2230", "#8A4A55"))
    r.add(None, "paint", BODY, ball((.29, .29, .25), (0, 0, .14))); r.add(None, "team", "#FFFFFF", torus(.27, .032, (0, 0, .34)))
```

Done when it builds without an error.

### 4. Look, fix, repeat
From Git Bash, in the background, only the ids that changed (it runs up to 3 Blenders at once, the most this PC's memory takes):

```bash
bash art/hammer_v2/build.sh <id> [<id>...]
```

Read `art/hammer_v2/stills/sheet.png` (three-quarter, side and front per hammer) and answer each question in **The bar** below. Fix the weakest answer first and rebuild. Done after at least two rounds, when every answer is yes. When making several hammers, finish one to the bar before starting the rest.

### 5. Show Rowan
Send the sheet with `SendUserFile` and say that these are Blender renders, not Roblox lighting. Wait for a yes before step 6's upload or any change to `src/`, unless Rowan already asked for it in the game. For an animated preview, add the hammer to `art/hammer_v2/preview/` (see "Preview page" in `docs/handoff/hammer-upgrade-v2.md`).

### 6. Export for Roblox
```bash
HV_GAME=1 "/c/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup -P art/scripts/hammer_v2_game.py -- <id>
python .claude/skills/hammer-modeling/scripts/check.py <id>
```
Done when the check says OK. Too many triangles: lower `HV_DETAIL` (default `.62`), or cut segments on hidden and tiny pieces.

Then follow "Adding one" in `docs/systems/exclusive-hammers.md`. The check also lists every file that doesn't mention the id yet, including the id lists in `hammer_v2_rigs.py` and `skin_icons.py` that the doc leaves out. Upload the `.glb` as a Model with Roblox's `rbx-import-asset` skill. Uploads are permanent, so when a hammer already has an asset, update it (`PATCH /assets/v1/assets/<asset id>`): the id stays and Config needs no change.

## The frame
1 unit is 1 stud. The shaft runs along +Z, the face strikes toward +Y, x is left and right.

- `r.head()`: z = 0 is the shaft top. Centre the head near z = .84. Keep x within ±.96, y from -1.75 to 1.82, the top under 2.65. Reach never changes, so a longer head would lie to players.
- `r.shaft()`: z = 0 is the pommel, 5.6 the top. The hands sit on the grip, .5 to 2.68: keep it slim and smooth. Decorate 2.7 to 5.2.
- Team colour must read from the front, the side and first person: `strike`'s ring, something at the back, and a ring at the pommel.

## The bar
- **Silhouette:** would you know it as a flat black shape at 60 px? Does the theme lead, not the bracket holding it?
- **Three sizes of detail:** is every large surface broken up by medium shapes, and those by small ones?
- **Smooth where round, sharp where cut:** no visible facets on curves, no ragged rims?
- **Colour:** saturated main, dark mass, bright trim, a gradient on every big piece? Nothing grey, stormy or washed out?
- **Glow:** a few solid shapes with dark mass beside them? The arena's bloom swallows thin bright lines.
- **Motion:** do the moving parts look like they move, with room to do it?
- **Shaft and pommel:** as designed as the head?

## Rules the kit won't tell you
- **Pieces are spent.** `add` moves a piece into place and `build` frees it. Shape it fully first, and make a new one for each use. To drop something on the surface of a piece already added, use `r.hit(piece, origin, direction, lift)`, not `hit`.
- **Colour** is `"#hex"`, `(low, high[, "x"|"y"|"z"])` across that one piece, or `f(co)` returning `rgb(...)`. Use `f(co)` when a gradient must run on across several pieces.
- **Overlap, don't touch.** Sink pieces into each other, and make inlays solids that stand proud. Two colours on one plane flicker.
- **Dents go on the sides,** never on the outline, or the rim looks chewed.
- **Your own bmesh shapes** must be closed and end with `recalc_face_normals`; `build` won't fix them. Call `facet` last. Faces that point inward look fine in Blender and vanish in Roblox.
- **Roblox has fewer looks.** `soft`, `leather`, `rubber`, `paper` and `planet` all become `paint` in the export, so tell them apart by colour. `flame` has no look in the game: use `lava`, `plasma` or `glow`.
- **Moving `metal` and `glow` also become `paint`,** to save meshes, unless the pivot is `crown` (metal) or starts with `bolt` or `star` (glow). If a new part must shine, add its name to those two lines in `Rig.add`.
- **Each pivot costs up to one mesh per material.** Give a part one or two materials.
- **`lids` is taken:** parts with that name are eyelids, hidden in stills and opened by the game.
