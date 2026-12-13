# Split Wing | Bomb Rush league standings

[Editable Blender kit](../art/leaderboard/codex/SplitWing.blend) · [Seven FBXs](../art/leaderboard/codex/exports/) · [Builder and checks](../art/leaderboard/codex/scripts/)

![Assembled Split Wing](../art/leaderboard/codex/renders/ThreeQuarter.png)

## Choosing the shape

| [Mast](../art/leaderboard/codex/renders/01_Mast.png) | [Split Wing](../art/leaderboard/codex/renders/02_SplitWing.png) | [Gantry](../art/leaderboard/codex/renders/03_Gantry.png) |
|---|---|---|
| ![Mast](../art/leaderboard/codex/renders/01_Mast.png) | ![Split Wing](../art/leaderboard/codex/renders/02_SplitWing.png) | ![Gantry](../art/leaderboard/codex/renders/03_Gantry.png) |
| The central support competes with first place. | The splayed legs frame the winners. The raised tips survive removal of the legs. | The heavy uprights read like a gate from across the room. |

I chose Split Wing. Orange and blue forks climb from exposed hinge caps, with matching stripes on the sign. The legs carry that diagonal down into broad shoes. The podiums repeat the same flare at avatar scale. The existing lobby's lightning mark sits between the two words on the crown. Gold picks out the core and first place.

[Front](../art/leaderboard/codex/renders/Front.png) · [Side](../art/leaderboard/codex/renders/Side.png) · [Player camera](../art/leaderboard/codex/renders/Player.png) · [Earlier proof](../art/leaderboard/codex/renders/Proof.png)

![Exploded inventory](../art/leaderboard/codex/renders/Kit.png)

## Assembly and import

One Blender unit equals one stud. The table gives module origins in Blender XYZ for the assembled preview, with the floor at zero. The stand and wall are alternatives. The saved file hides Wall in both viewport and render. Hide Stand and enable Wall to swap, then raise all Wall objects by 1.8 studs from their saved position to match the stand. The four mounting pads reach 2.67 studs behind the wall module origin.

| FBX | Placement XYZ | Triangles | Detail |
|---|---|---:|---|
| Stand | 0, 0, 0 | 5,088 | 41.33 wide at tips, 7.8 deep at feet |
| Wall | 0, 0, 14.3 | 3,504 | Origin at display centre height |
| Header | 0, 0, 19.22 | 1,270 | Illuminated TOTAL WINS, separate Type mesh |
| Legends | 0, 0, 19.55 | 2,784 | Crown reaches 25.98 above floor |
| Podium1 | 0, -6.55, 0 | 964 | Podium1_Top__rubber at 3.35 |
| Podium2 | -6.14, -6.55, 0 | 1,084 | Podium2_Top__rubber at 2.77 |
| Podium3 | 6.14, -6.55, 0 | 1,256 | Podium3_Top__rubber at 2.25 |

FBX uses Y up and -Z forward. Keep individual meshes and restore brlib looks from the suffix after the double underscore. Map Blender (x, y, z) to Roblox (x, z, -y). Rotate the assembled group -90 degrees about Roblox Y for the +X lobby wall.

| SurfaceGui target | Usable width × height | Viewing normal |
|---|---|---|
| Stand_Screen__void | 31 × 9 studs | Blender -Y, Roblox +Z before placement, -X in lobby |
| Wall_Screen__void | 31 × 9 studs | Blender -Y, Roblox +Z before placement, -X in lobby |

Both panels are flat 0.12-stud slabs. The viewer-facing plane is 1.19 studs forward of the module origin. Use the outward face (Back for identity Roblox part axes). A 1550 × 450 canvas preserves aspect. The blank field reserves every row for live data. TOTAL WINS is my choice of physical category. Change the string in the builder to generate a different plaque.

## Camera and checks

![Shoulder view](../art/leaderboard/codex/renders/Player.png)

I raised the screen bottom from 8 to 9.8 studs after the proof and moved the braces behind the painted legs. At 5.5 studs high and 24 studs from the stand, the camera looks slightly upward with a 70-degree vertical field of view. The five-stud proxy sits 10 studs ahead and 2.25 left. Its shoulder hides part of second place while leaving the screen clear. Large avatar accessories could still cross the low rows. The proxy only appears in this render.

Blender 5.3.1 reimported all seven FBXs. The checks passed for names, material suffixes, screen count and dimensions, standing tops and triangle budgets. Studio placement, live UI and in-game lighting remain untested. No game code or Studio changes.

Run from the repository root with Windows Impact installed for rebuilding the mesh lettering. The saved meshes need no external font. The final pass rewrites the blend, FBXs and five presentation views.

~~~powershell
$blender = 'C:\Program Files\Blender Foundation\Blender 5.3\blender.exe'
$kit = 'art/leaderboard/codex'
& $blender -b --factory-startup --python-exit-code 1 -P "$kit/scripts/build.py" -- concepts
& $blender -b --factory-startup --python-exit-code 1 -P "$kit/scripts/build.py" -- final
& $blender -b --factory-startup --python-exit-code 1 -P "$kit/scripts/check.py"
~~~

## Self-scores

| Criterion | Score | Render evidence |
|---|---:|---|
| Readability | 9/10 | Both titles stay distinct at shoulder height. Second place can be obscured. |
| Originality | 8/10 | Twin forks and the open trophy-shaped base give the housing its identity. Racing stripes are familiar. |
| Material quality | 8/10 | Bevels separate paint, brushed caps and rubber. The player view shows broad reflections near the screen edges. |
| Art-direction consistency | 9/10 | The palette, slanted lettering and core mark connect to the rooftop lobby. The finish is cleaner than the salvaged hall machinery. |
