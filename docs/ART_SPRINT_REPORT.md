# Bomb Rush art sprint: morning report (2026-12-12)

Status key: **Created** (built by a script), **Inspected** (I looked at the rendered PNG), **Exported** (FBX written), **Roblox** (imported and tested in Roblox). **Nothing was tested in Roblox.**

## 1. What was completed
- A shared Blender toolkit (`art/scripts/brlib.py`): the palette, a 25-material library, bmesh primitives, studio lighting, render and FBX export helpers. Contact-sheet tool: `art/scripts/sheet.py`.
- All four assets were created, rendered, visually inspected and revised at least once. The bomb, hammer and goal are exported to FBX.
- A combined showcase scene with hero, gameplay-camera, arena-overview, goal-from-field and lineup renders.
- Docs: `docs/ART_DIRECTION.md` (visual language and the reference manifest), `docs/ASSET_SPECIFICATIONS.md` (dimensions, pivots, attachments, budgets, export), and this report. Notes for resuming work: `art/reports/PROGRESS.md`.
- No gameplay code, `src/` file or Studio place was touched. Nothing was uploaded.

## 2. Where each asset is
| Asset | Created | Inspected | Exported | Roblox | Revisions |
|---|---|---|---|---|---|
| The Bomb | yes | yes | `art/exports/bomb/BR_Bomb.fbx` | not tested | v1 → v1b (fewer tris, smaller windows, flush collars) |
| The Hammer | yes | yes (alone + equipped stand-in) | `art/exports/hammer/BR_Hammer_{orange,blue}.fbx` | not tested | v1 → v2 (octagonal sledge, thicker shaft) |
| The Goal | yes | yes (idle, scored, orange, blue, in arena) | `art/exports/goal/BR_Goal_{orange,blue}.fbx` | not tested | v1 → v2 (team-glow hue, buttresses) + parenting fix |
| The Foundry | yes | yes (overview + gameplay camera) | not exported (see §8) | not tested | v1 → v2 (bigger, lower landmark; reframed) |

## 3. Final render locations
- `art/renders/final/`: `hero.png`, `gameplay_camera.png` (FOV 70, eye height 5.5), `arena_overview.png`, `goal_orange_from_field.png`, `lineup.png`.
- `art/renders/iterations/`: every version: `bomb_v1_{stable,warning,critical,off}.png`, `hammer_v1_*` / `hammer_v2_*` (with `_head` and `_equipped`), `goal_v1_*` / `goal_v2_*`, `foundry_v1_*` / `foundry_v2_*`, and the before/after sheets `*_sheet.jpg`.
- Not done: renders of each asset beside its reference board, and a wireframe overview.

## 4. Artistic decisions and rationale
- **A fictional manufacturer ("Crucible Works")** whose kit is built from octagons and rings: an octagonal shell, a painted band, a recessed glow channel. That one stack is repeated on the hammer, the goal hoop, the bomb's equator and the landmark, so the four assets read as one product line.
- **The bomb stays out of the team colours.** It is warm white and gunmetal with a gold core (the game's existing Core Gold), so it never reads as belonging to a team.
- **The goal is a reactor hoop against the end wall,** not a doorway. A flush floor pad keeps the existing radius-4 scoring exactly, and the hoop gives the goal a silhouette you can identify from the far end.
- **The landmark is the Crucible Core:** the bomb's shell-around-core design at arena scale, hanging 38 studs above the spawn. It dominates the gameplay-camera view without touching the play space.
- **Team glows run at low emission.** Bright orange turned yellow under tone mapping and clashed with core gold, so the renders use the Standard view transform, which is closer to Roblox Neon.

## 5. Asset quality scores
These come from my own critical review, not an independent reviewer. Weights: identity 20%, cohesion 20%, silhouette 20%, gameplay 15%, technical 15%, originality 10%.

| Asset | Id | Coh | Sil | Game | Tech | Orig | **Weighted** | Three biggest weaknesses |
|---|---|---|---|---|---|---|---|---|
| Bomb | 7 | 7 | 7 | 7 | 6 | 6 | **6.8** | Shell reads as an open cage at close range; 8k tris is heavy; ring B arcs can't spin fully |
| Hammer | 7 | 8 | 8 | 7 | 8 | 6 | **7.5** | Close to a generic sledge; the top fin is a plain slab; grip offset not checked on a real R15 rig |
| Goal | 8 | 8 | 7 | 8 | 8 | 7 | **7.7** | Flat against the wall, so it reads edge-on from the sidelines; buttresses look detached; no overhead marker |
| Foundry | 7 | 7 | 7 | 8 | 6 | 7 | **7.0** | Walls and floor are still blockout-flat; furnace towers are plain tubes; stands are bare steps |

Fixes already made: hammer v2 (the shape language was the biggest gain), goal glow hue and parenting, landmark scale and placement. Fixes proposed but not made: the bomb's shell panels as raised plates with rivet bands instead of open windows; panels with recessed bays on the Foundry walls; a light ring projected above the goal pad (above jump height) so the goal also reads from the side.

## 6. Geometry and performance
- Bomb 8.0k tris (budget 8k). Hammer 3.4k. Goal 3.3k per team. Foundry decor about 10.7k unique tris, largest part 1k, with instanced buttresses and towers. Every part is far below Roblox's 20k-per-MeshPart limit.
- No textures, so there is no texture memory. Materials are flat colours that map to Roblox materials (see the specifications).
- Emissive parts are separate objects, so in Roblox each can be a Neon part or a SurfaceAppearance-free MeshPart with its own colour.

## 7. Export and compatibility validation
- FBX files are written with Y-up / −Z forward and 1 unit = 1 stud. Transforms are baked and every origin is its pivot. Parenting uses plain local offsets (fixed after the goal's band shifted out of place once appended and rotated).
- Verified: dimensions against `Config` and `World.luau` (bomb 2.6, shaft 5.6, grip 1.6, goal radius 4, wall gap 9, arena 160×130×12), and that the assets look right when combined in one Blender scene.
- **Not verified:** any import into Roblox Studio. Roblox's FBX scale or orientation could differ from my assumption; check one asset first.

## 8. Known issues and limitations
- The Foundry is not exported. Its decor is ready to export by collection, but the right split into Roblox models (and whether to keep World.luau's code-built pitch) is a decision for you (§10).
- The bomb is over its 6k stretch target, and ring B can only rock, not spin.
- The equipped hammer was checked only on a box mannequin, not the real R15 rig with `Config.Hammer.Grip`.
- No renders beside the reference boards and no wireframe overview yet.
- "THE FOUNDRY" signs are Blender text objects; they need converting to mesh, or a SurfaceGui, before use.
- Self-review only; no independent reviewer pass ran.

## 9. Recommended next steps
1. Import `BR_Hammer_orange.fbx` and `BR_Bomb.fbx` into a scratch place and check scale and axes against today's parts.
2. Bomb v2: raised shell plates, fewer tris.
3. Foundry pass 3: wall bays, tower detail, stands with seat rows. Then export by collection.
4. Wire the goal and bomb state previews into client VFX (pulse the vortex on GOAL, warning and critical tint on the fuse), behind a Config flag.
5. Reference-board comparison renders and a wireframe sheet.

## 10. Decisions needing Rowan's approval
- Adopt the **Crucible Core** landmark and the octagon-and-ring language as the Foundry's identity?
- Replace the code-built goal ring visuals with the hoop and pad meshes (scoring code unchanged, housing non-colliding)?
- Replace `HammerModel`'s part-built warhammer with the mesh hammer? This changes the look in first person too.
- How to bring the Foundry decor into Roblox: as MeshParts loaded by `World.luau`, or a hand-placed model?

## Roblox import (2026-12-12, after the sprint)
Uploaded as Model assets on Rowan's account (all approved by moderation) and inserted into the open place as a showcase, `Workspace.BR_ArtShowcase`, on a 100 x 44 floor slab centred at (250, 0, 250), clear of the code-built venues:
| Asset | Asset ID |
|---|---|
| BR_Bomb | 112634774465131 |
| BR_Hammer_orange | 108258368970977 |
| BR_Hammer_blue | 93330959337834 |
| BR_Goal_orange | 119103228089827 |
| BR_Goal_blue | 102822182086942 |
What the import needed (fixed on the inserted copies):
- **Scale:** the FBX files arrive 100x too big (1 Blender unit read as 1 cm). Scaled by 0.01: bomb 2.7 studs across, hammer 7.0 long, goal about 13 x 13 x 17.
- **Colours and materials:** every part arrived default grey Plastic. Restored from the Blender materials by part name: emissive → Neon, metals → Metal, rubber → Rubber, painted → SmoothPlastic; collision proxies made invisible. The hammer's collision proxy was not in its FBX.
- **Anchored**, CanCollide/CanTouch/CanQuery off (display only).
- **Orientation:** correct as imported (hammers upright, goal hoops facing their pads); the orange goal was turned 180° to face the blue one.
- Bright orange Neon reads yellowish in Roblox, as in the renders' note.
- They are packages: these fixes live only on the copies in the place. Re-inserting the asset IDs brings back the grey, 100x versions. Re-export with a 0.01 FBX scale (or publish the repaired copies) before using them in game code.

## The Foundry in game (2026-12-12 afternoon)
- Exported by collection with `art/scripts/foundry_export.py` (sign text converted to mesh; the halfway line and centre ring are left to World.luau). Each part is named `<name>__<look>` so `ArtAssets` restores its colour and material.
- Uploaded as Model assets (approved): Decor_Floor 111287446483429, Decor_Walls 111843399877176, Decor_Machinery 79449470506005, Landmark_CrucibleCore 73215401562750 (an earlier landmark upload, 93257302764814, is unused: had the core at 38 studs; the core is now at 40 so its orbit ring stays above 20 studs). 13.2k tris in all.
- **Import quirk:** large models are not imported at a fixed 100x: the importer shrinks the whole model so its largest part fits Roblox's 2048-stud limit (floor 12.96x, machinery 34.1x), and turns it 180 degrees about Y. `ArtAssets` therefore turns each piece back and scales it to its known bounds (`Config.Art.Foundry` size/centre) instead of `ImportScale`.
- `World.buildRectPitch` adds the decor (anchored, no collision, query or touch) and then skips its own bleachers, pipes and hazard panels; floodlight pylons stay. If any piece fails to load, nothing changes from before.
- In-game screenshots: `art/renders/ingame/foundry_overview.jpg`, `foundry_gameplay_goal.jpg`, `foundry_gameplay_centre.jpg`.

## Bomb v2 (2026-12-12 afternoon)
- Closed shell: six dark panels with raised warm-white plates and rivet bands; the core glows through the seams instead of open windows. Ring B is a full ring inside ring A's bore, so it spins (client: `BombVisuals`, about X) instead of rocking. 4.1k tris (v1 8.0k; target under 6k).
- Uploaded as BR_Bomb_v2, asset 118199499826886 (approved); `Config.Art.BombId` switched (v1 112634774465131).
- Renders: `art/renders/iterations/bomb_v2_sheet.jpg` (stable, warning, critical, off, ring test, v1 for comparison), `art/renders/final/lineup.png` (beside the goal and hammer). In game: `art/renders/ingame/bomb_v2_world.jpg`, `bomb_v2_carried_thirdperson.jpg`; the first-person carry is checked with Part 3's carry framing.
- Self-score v2: identity 8, cohesion 8, silhouette 7.5, gameplay 7.5, technical 8, originality 6.5 → **7.7** (v1 6.8). Weaknesses left: ring B's glow inlay faces outward, so it reads weakly side-on; the raised plates are plain squares; the shell is dark, so at a distance the bomb leans on its glow lines.
