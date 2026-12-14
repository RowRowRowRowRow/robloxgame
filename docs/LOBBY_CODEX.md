# Bomb Rush | The Rush Terminal

**Rooftop oval · independent art prototype · December 12, 2026**

![The league plaza, arena gate and practice portal](../art/lobby/codex/renders/Hero.png)

My pick is the **rooftop oval**. The league has taken over the roof of a sports complex. A broadcast clock fills one end, the champions' podium sits trackside, and the match ball hangs in a four-point suspension above a painted lightning crest. Players can cross the crest directly. The place to meet is right under the ball.

[Eight-view overview](../art/lobby/codex/renders/Overview.jpg) · [Editable scene](../art/lobby/codex/RushTerminal.blend) · [Modular kit](../art/lobby/codex/TerminalKit.blend) · [FBX files](../art/lobby/codex/exports/) · [Reference contact sheet](../art/lobby/codex/refs/board.jpg)

## Layout choice

I evaluated three floor plans on the existing 80 by 60 slab, keeping the rear spawn, west practice trigger and separate training room. Scores are design judgments out of ten.

| Study | Readability | Originality | Function | Cohesion | Tradeoff |
|---|---:|---:|---:|---:|---|
| Straight concourse | 9 | 5 | 8 | 7 | A runway connects spawn and the shutter. Three voting islands in a line leave two unused strips along the walls and split up small groups. |
| Split-level bowl | 7 | 9 | 5 | 8 | A sunken court under the ball with trophy steps on the rim makes a good spectator view. Ramps and changes in floor height would need new collision and could hide players. |
| Rooftop oval | 9 | 8 | 9 | 9 | Keep the deck level. Put voting in a shallow fan, place the gallery opposite practice and wrap it all in a painted track. The side destinations need a glance left or right. |

![Lobby floor plan, spawn at bottom](../art/lobby/codex/renders/Layout.png)

The plan hides the core, suspension and preview contestants. Looking from spawn toward the scoreboard is Roblox +Z, so west (practice, -X) appears on the right. The first-person study uses a six-stud eye, approximately 70 degrees vertical at 16:9, pitched up about 15 degrees. This is a composed sightline. The script does not change spawn facing, camera pitch, UI or the viewmodel.

![First view facing the scoreboard](../art/lobby/codex/renders/Spawn.png)

## What I took from the references

I inspected all 27 images on the contact sheet in filename order, numbered left to right, top to bottom.

- **1–6, 22–24** informed the short path between warmup and matchmaking, the high truss datum and the use of paint to reserve space for drills. No ramps or equipment were added to the running lanes.
- **7–12** suggested places to linger around the edges, a bright open roof and thicker shells around recessed panels. Angular leaves and warm slatted benches soften the mechanical perimeter.
- **13–18** informed the bank of team seats, tilted sports lettering, lane markings and rooftop skyline. The broken circle and lightning bolt appear on the floor, flags, cup and portal. They let the venue have an identity without a sign on every wall.
- **19–21, 25–27** informed the overhead suspension, social gathering circle and tiered awards. The podium faces the room to frame future winner poses with the central cup behind them.

The core reuses the bomb's cube-sphere geometry with open apertures, brass collars, a dark equator and twin white arcs. Its lowest point is 12.18 studs up. The Foundry's octagonal towers become floodlights here. The violet goal and the regulation bomb are the project's own meshes shown in the practice preview. Shared materials come from brlib. Additional slate and ice paint lift the floor, with wood, foliage and polished trophy metal confined to the edges. The gold energy channels mark the core and spawn. All four team colours appear in the stands and mode indicators.

## Area walkthrough

| View | What to look for |
|---|---|
| [Arena and voting](../art/lobby/codex/renders/Match.png) | One, two and four segments repeat on the terminals, control surfaces and floor rings. A closed shutter indicates the arena threshold. The board shows a sample three-minute, first-to-three match. |
| [RUSH LEGENDS](../art/lobby/codex/renders/Legends.png) | Separate wins and goals boards with fictitious example data, three cups and a 2–1–3 podium. |
| [Reverse plaza view](../art/lobby/codex/renders/Terrace.png) | Trophy sightline from the practice side and gathering space beneath the core. |
| [Spawn terrace](../art/lobby/codex/renders/Home.png) | The existing raised spawn, seating and the objective on the club wall. |
| [Practice entrance](../art/lobby/codex/renders/PracticeGate.png) · [Return](../art/lobby/codex/renders/Return.png) | Paired violet gates at the existing touch volumes. |
| [Practice room](../art/lobby/codex/renders/Training.png) · [Plan](../art/lobby/codex/renders/RoomPlan.png) · [Sparring end](../art/lobby/codex/renders/Spar.png) | Open dash lane, distance ticks, dummy and sparring switch for combat and parries, scoring ring and center pickup. |

![Awards gallery](../art/lobby/codex/renders/Legends.png)

![Training room](../art/lobby/codex/renders/Training.png)

## Gameplay boundary

World.buildLobby and World.buildPractice remain authoritative. The **Ref** collection supplies preview floors, perimeter walls, spawn, goal, ball, switch and dummy. **Anchors** contains hidden wire references and marker empties. **Cast** supplies scale figures for the perspective studies. None of these collections exports. The Blender scene omits the invisible ceiling and barriers. Keep the existing code-built collision, spawn, prompts, triggers and scoring logic.

| Roblox coordinates in studs | Placement |
|---|---|
| Lobby origin (0, 0, 250) | 80 × 60. Spawn slab centered at (0, 0.5, 232), size 10 × 1 × 10. The entry is at (-39, 0, 250). |
| Practice origin (-250, 0, 250) | 120 × 70. Spawn (-202, 3, 250), exit base (-190.9, 0, 262), ball (-248, 1.5, 250). |
| Practice west end | Radius 4 goal at (-301, 0, 234), dummy (-298, 3, 250), switch (-298, 1.5, 255). |

The three visible vote pads are a proposed presentation. The World source I inspected uses screen voting and Config.ModeOrder contains only Team2. The other two modes, clock, rankings, shutter and podiums are static art. The practice sign, switch and dummy show the existing use case. No new challenges, interactions, matchmaking, persistence or teleports were implemented.


## Build and validation

All paths below are under `art/lobby/codex/`. Run from the repository root with Blender 5.3.1 in PowerShell. The generator needs the shared scripts, bomb and goal blends, and the Windows Impact font. Letters are converted into flat meshes, so the exported art and saved scenes need no external font. The generator supports the original bomb.panel function and the updated bomb.cube_patch helper.

```powershell
$blender = 'C:\Program Files\Blender Foundation\Blender 5.3\blender.exe'
& $blender -b --factory-startup --python-exit-code 1 -P art/lobby/codex/terminal.py -- final
& $blender -b --factory-startup --python-exit-code 1 -P art/lobby/codex/inspect_kit.py
& $blender -b --factory-startup --python-exit-code 1 -P art/lobby/codex/verify.py
```

- `terminal.py` builds the editable shell, core, plaza, gatehouse, stadium and cameras. Use `-- draft Spawn Hero` for quick previews. `districts.py` adds the upper deck, gallery, room and reference geometry.
- `publish.py` writes the scene, modular asset library, material batches, [palette](../art/lobby/codex/palette.csv) and [mesh audit](../art/lobby/codex/audit.json). `inspect_kit.py` reopens both files, checks anchors and cameras, and arranges the [18 collection assets](../art/lobby/codex/modules.txt) for browsing. Append individual RT_ collections from the kit at their local origins.
- `verify.py` reimports every FBX in a fresh Blender scene. It checks object names, per-mesh triangle counts and the six bounding planes against the export inputs. [Round-trip results](../art/lobby/codex/roundtrip.txt) passed for all 12 files. Largest absolute position error on a bounding plane was 0.000008 stud. No Studio import, playtest, upload or game code changes.

![Kit of parts](../art/lobby/codex/renders/Kit.png)

### FBX manifest

Dimensions are axis-aligned extents in **Roblox X × Y × Z**, in studs, rounded to two decimals. Each file is triangulated and split by material. Counts include repeated geometry as placed.

| FBX | Extents | Meshes | Triangles | Largest mesh |
|---|---:|---:|---:|---:|
| Core | 10.67 × 11.14 × 10.71 | 4 | 7,448 | 3,776 |
| Crown | 70.59 × 8.78 × 52.83 | 5 | 2,320 | 688 |
| Plaza | 80 × 1.02 × 60 | 6 | 6,661 | 2,144 |
| Arena | 40 × 20.27 × 11.55 | 8 | 2,474 | 1,036 |
| Vote | 34.93 × 6.27 × 10.50 | 9 | 2,470 | 504 |
| Portal | 7.97 × 11.90 × 16 | 6 | 932 | 240 |
| Legends | 15.43 × 17.50 × 36 | 9 | 8,572 | 2,079 |
| Club | 47.56 × 16 × 9.95 | 8 | 2,952 | 694 |
| Stadium | 94.14 × 31.15 × 74.14 | 12 | 18,000 | 3,392 |
| Gallery | 94 × 22.40 × 74 | 6 | 4,688 | 1,248 |
| Skyline | 216.52 × 72.95 × 220.12 | 6 | 5,784 | 2,172 |
| Training | 131.63 × 31.15 × 84 | 11 | 16,261 | 3,697 |
| **Total** | | **90** | **78,562** | **3,776** |

The occupied lobby uses 56,517 triangles before the optional 5,784-triangle skyline. The practice hall sits 250 studs away and can stream separately. The largest MeshPart is below the project's 20k ceiling. These numbers describe exported geometry, without the Cast, code or reference props. No texture maps. The stadium uses the most geometry, so seat rows and distant skyboxes are the first candidates for a mobile LOD pass. The kit preserves linked source pieces. The FBX batches bake their repetitions to reduce object count.

### Import notes

1. One scene unit is one stud. FBX is Y-up, -Z forward with space transforms baked. Blender (x,y,z) maps to Roblox (x,z,-y). I applied 0.01 global scale with FBX_SCALE_NONE to cancel the exporter’s 100-fold metric factor, following the earlier sprint’s Studio scale finding. The Blender round trip explicitly uses 100 to convert back from centimetres. Check Plaza against the 80 × 60 slab in Studio before any bulk placement.
2. Preserve file origins when assembling. Training uses the practice origin. All other files share the lobby origin. The core’s material pieces share that same origin for alignment. If Studio recenters meshes, use the midpoint of minXYZ and maxXYZ from audit.json, converted from Blender axes, as each file's bounding center offset.
3. Anchor decorations with CanCollide, CanQuery and CanTouch off. Map names by their material suffix using palette.csv if the importer drops colours. Inspect front-face visibility on flat lettering and keep each material batch separate.
4. Replace overlapping legacy artwork during a future integration. The old HowTo board, trim, floor lines, banners, center spot, portal dressing and practice signs cannot simply be drawn on top. Keep their functional counterparts, including the invisible touch parts and switch. Use the existing game goal and ball. Nothing here changes that scene automatically.


## Render critique and revisions

The first spawn study had a strong center silhouette at the cost of hiding the clock. I raised the sphere from 14 to 17.75 studs, rolled the shell off its vertical seam and lowered the three terminal faces by 1.18 studs. The 03:00 clock, arena name and all three mode labels now fit under the ball from spawn. The clearance is tighter for the small Bomb Rush wordmark.

The first gate view showed a horizontal stripe cutting across the lightning crest. Moving the film and crest ahead of the cladding fixed that overlap. The early perimeter also read as loose seats against a blank sky. I added press boxes, support columns, team flags, floodlights and more variation in the city silhouette. I split the console keys by colour and simplified repeated seat pans, dropping 3,840 placed triangles from Stadium. On the practice floor I added sprint calibration marks, a checkered end and a parry cue after reviewing the empty side lanes. The final kit review separated the projected silhouettes of all 18 modules.

### Remaining limits

- The gate and the trophy wall sit just outside the forward spawn view. A player needs to turn to read both. Camera framing, jump clearance, shadow quality, floor depth precision and the in-game dusk lighting still need a Studio check.
- The benches, kiosks and contestant steps are decorative. Players can pass through them. Standing on podiums or sitting would require separate, simple support parts or seat logic. The oval is a floor graphic with crossings at voting and spawn. It is not an obstacle course.
- The static board assumes two sides. Live rankings, localization, game mode changes and the clock should use dynamic UI in production. The demo names and numbers have no player data behind them.
- The separate skyline is the least distinctive layer and extends beyond the lobby footprint. Check for overlap with the game's generated skyline or omit it. The training room is intentionally spare between the two ends. The medal finish can read brown in shadow.
- Blender colour and exposure are for review. The renders use a daylight setup. Material transfer, package pivots, device performance and collision behaviour are unverified in Roblox. The export pass prioritizes compact material batches over individual prop pivots. Use the source kit for moving or repeating modules.

### Self-review

| Identity 20% | Cohesion 20% | Silhouette 20% | Gameplay 15% | Technical 15% | Originality 10% | Weighted |
|---:|---:|---:|---:|---:|---:|---:|
| 8 | 9 | 8 | 7 | 7 | 7 | **7.8 / 10** |

The ball, crest and scoreboard form the clearest composition. The kit carries the same sport equipment language across both spaces. I marked gameplay and technical readiness down for the side sightlines, decorative steps, manual integration and lack of a device test. The combination of a running track and ball suspension is specific to this proposal, while the stadium and office silhouettes are familiar.


