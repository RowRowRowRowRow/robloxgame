# The Rush Terminal: Claude's lobby prototype

Art prototype only (2026-12-12 afternoon sprint, Part 4). Nothing here changes game code; nothing is uploaded. The code-built lobby, practice room and vote in `World.luau` stay the source of truth for what works.

- Generator: `art/lobby/claude/scripts/lobby.py` (`blender -b -P lobby.py -- all`, or `render [draft] [shot…]`, `export`). Concepts: `art/lobby/claude/scripts/concepts.py`.
- Scene: `art/lobby/claude/rush_terminal_claude.blend` (collections `Functional`, `Decor_*`, `Kit`).
- Renders: `art/lobby/claude/renders/` (`top_layout`, `spawn_view`, `plaza_hero`, `matchmaking`, `training`, `legends`, `overview`). Drafts are kept as `draft_*.png`.
- Exports: `art/lobby/claude/exports/` (one FBX per collection, plus the kit).
- References: contact sheets of the 27 images in `art/lobby/claude/refs/`.

## What I took from the references
- **Battle-hub rings and esports trophy floors:** one round central space with an overhead landmark that every station faces; a lit ring on the floor marks the important object.
- **Splatoon lobby and training rooms:** bright painted surfaces, chunky truss beams overhead, open sky; practice props on a marked court.
- **Overwatch HQ:** a painted sports court floor with line markings; clean painted metal with dark structure.
- **Knockout City:** vote and mode choices as floor rings you walk onto, with light, instead of menus.
- **Zurkie's / Roller Champions:** strong branding signs and team-coloured banners make the space feel like a venue, not a spaceship.
I copied none of the layouts; the shape language is Bomb Rush's own (octagons, the bomb's shell and rings, warm white paint on dark structure, gold for energy).

## Three layout concepts (`art/lobby/claude/concepts/concepts.png`)
| Concept | Readability | Originality | Function | Cohesion | Verdict |
|---|---|---|---|---|---|
| A Hub and spokes: octagonal plaza under the core, four short wings | 9 | 6 | 9 | 8 | **Chosen.** Every wing mouth is visible from the plaza; longest walk ~11 s at 16 studs/s; feels full with 8 players. |
| B Main street: spawn → concourse → arena gate, side rooms | 7 | 6 | 6 | 7 | Strong axis, but long walks and the side rooms hide behind the street walls. |
| C Stacked ring: ring concourse round a sunken atrium | 8 | 8 | 5 | 7 | Striking, but stairs and drops fight the movement kit and split a small server across levels. |

## Layout (studs; Blender +Y = north = Roblox −Z)
- **Plaza:** octagon, apothem 30, flat floor (no steps anywhere on the walkable floor). The **core** (the game's own bomb v2 model at ×4.6, 12 studs across) hangs at 21 studs (bottom ~15) from four arms off an octagonal canopy ring at 27 studs. Floor: centre court disc, gold ring, white ticks, and colour-coded chevron lanes to each wing (gold Matchmaking, green Training, violet Legends, white Spawn).
- **Spawn (south, y −30…−54):** octagonal pad at (0, −42) facing north; from it the core, the MATCHMAKING mouth and the scoreboard are dead ahead and the TRAINING / RUSH LEGENDS mouths sit either side. Entrance arch and RUSH TERMINAL sign behind.
- **Matchmaking (north, 44 × 40):** three vote kiosks (FREE FOR ALL violet, 2 TEAMS orange/blue, 4 TEAMS four colours) each with a floor ring in its team colours to stand on; hanging NEXT MATCH scoreboard (30 × 9.5) over the wing; the **arena gate** is an octagonal ring in the north wall (the goal's language) with a gold lip and an ARENA sign.
- **Training (west, 52 × 44):** orange court with white lines; three combat dummies, two parry posts with a swinging arm, a ramp onto a 2.5-stud ledge and a pair of wall-kick walls, a small goal hoop and pad for bomb-scoring practice, and a violet PRACTICE portal to the existing practice room.
- **RUSH LEGENDS (east, 48 × 44):** violet floor; trophy (bomb-on-a-pedestal in brass and gold) on a lit ring; three-step podium; six tall leaderboard boards; big RUSH LEGENDS sign on the end wall.
- **Shell:** modular wall panels (10 × 14) with octagonal pillars, wing-coloured accent bands, truss roofs over the wings at 17.5 studs, team banners on the canopy columns, angled corner screens over benches between wings (social corners).

## Functional vs decorative geometry
`Functional` holds only what the game needs to collide with or detect: the five floor slabs, the wall collision boxes (simple, tall, invisible in game), the spawn pad, three vote pads, the arena-gate and practice-portal triggers, the training ramp / ledge / kick walls and the podium steps. Everything in `Decor_*` is dressing: anchored, CanCollide/CanQuery/CanTouch off when imported. Nothing decorative over the walkable floor sits below 12 studs except flush floor graphics and the props players walk round.

## Modular kit (`Kit`, exported as `BR_Lobby_Kit.fbx`)
Wall panel, wall bay, wall stripe, octagonal pillar + glow band, 10-stud truss segment, bench base + seat, banner bar, lamp pylon + lamp. Walls, pillars, trusses, benches and lamps are instances of these.

## Technical validation
Exports (`art/lobby/claude/exports/`, FBX Y-up, -Z forward, 1 unit = 1 stud; per-part names `<area>_<piece>`, one material each):

| FBX | Objects | Tris | Largest mesh |
|---|---|---|---|
| Functional | 35 | 656 | 44 |
| Decor_Shell | 364 | 23,520 | 132 |
| Decor_Matchmaking | 50 | 8,216 | 1,380 (sign text) |
| Decor_Legends | 42 | 8,968 | 2,460 (sign text) |
| Decor_Core | 11 | 4,504 | 1,056 |
| Decor_Training | 30 | 2,960 | 948 |
| Decor_Spawn | 7 | 2,156 | 1,828 (sign text) |
| Decor_Plaza | 49 | 2,108 | 512 |
| **Total** | 588 | **53,088** | far under the 20k MeshPart limit |
| Kit (source pieces) | 11 | 604 | |

- Footprint 144 × 124 studs (plaza octagon apothem 36, wings 44 wide, walls 14 high); floor flat at 0 (the plaza slab 0.02 proud of the wings it overlaps). Nothing decorative over walkable floor below 12 studs except floor graphics and props; the core's lowest point is about 15 studs.
- Not round-trip verified in a fresh Blender scene and not imported to Roblox. The Foundry import notes apply: the importer may shrink big models to fit 2048-stud parts and turn them 180°, so place pieces by their known bounds.
- Biggest saving available: the 3D sign lettering (~8k tris) should become SurfaceGui text in Roblox.

## Self-critique and refinements
- Draft 1: every sign read mirrored; the MATCHMAKING mouth sign hid the scoreboard from the spawn; the plaza floor was over-lit; the plan view was cropped and covered by the canopy. Fixed: text turned, mouth signs lowered to 12.6 and the scoreboard raised to 23, plaza fill light cut, plan view renders square with the roof lifted.
- Draft 2: a near-black band round the plaza. Ray casts showed it was the plaza slab and the wing slabs sharing the floor plane (z-fighting, which Roblox would show too), not shadow. The plaza slab now sits 0.02 proud, turned 22.5° so its flats sit inside the corner walls; sky fill also raised a little.

## Known limitations
- Prototype only: vote kiosks, scoreboard and leaderboards are static art (no SurfaceGui text); hooking them to the real vote and stats is a code task.
- Wall bays repeat; the walls would benefit from a second panel variant (vents, team posters).
- The core reuses the bomb model as is; at 12 studs its rivets and plates read, but a landmark-specific detail pass (cables, a containment field) would help.
- Not imported into Roblox: scale and the importer's 180° turn are handled the same way as the Foundry (see `docs/ART_SPRINT_REPORT.md`), but untested here.
- Training props are placeholders for future drills; they are not wired to anything.
