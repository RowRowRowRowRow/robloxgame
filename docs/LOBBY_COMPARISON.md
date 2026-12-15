# The Rush Terminal: two lobby prototypes, side by side

Two independent prototypes from the same brief (Part 4 of `docs/briefs/afternoon-sprint-2026-12-12.md`), built without seeing each other: **Claude's** (`docs/LOBBY_CLAUDE.md`, `art/lobby/claude/`) and **Codex's** (gpt-6.3-astra; `docs/LOBBY_CODEX.md`, `art/lobby/codex/`). Neither is uploaded or wired into the game. Rowan picks one (or a mix).

Side-by-side sheets (Claude left, Codex right): `art/lobby/comparison/spawn.jpg`, `plan.jpg`, `matchmaking.jpg`, `legends.jpg`, `hero.jpg`, `training.jpg`.

## In one line each
- **Claude: "hub and spokes".** A new, bigger building (144 × 124 studs): an octagonal plaza under the game's own bomb v2 hung at 21 studs, with four colour-coded wings (Matchmaking north, Training west, RUSH LEGENDS east, Spawn south), the training drills inside the lobby, and the functional geometry exported separately.
- **Codex: "rooftop oval".** A dressing of the existing 80 × 60 lobby slab: a stadium rooftop with a painted track round a lightning crest, a broadcast scoreboard over the arena shutter, three vote terminals in a fan, a podium and trophy wall, plus a re-dressed separate practice room.

## Scores (Claude's judgement, same rubric as the art sprint)
Weights: identity 20%, cohesion 20%, silhouette 20%, gameplay 15%, technical 15%, originality 10%.

| | Identity | Cohesion | Silhouette | Gameplay | Technical | Originality | **Weighted** |
|---|---|---|---|---|---|---|---|
| Claude | 7.5 | 7 | 7.5 | 8.5 | 7.5 | 6.5 | **7.4** |
| Codex | 8.5 | 8 | 8 | 7.5 | 7 | 7 | **7.8** |

I scored my own work lower: Codex's renders look clearly more finished (mine are also over-bright: the white walls and floor blow out in daylight). My higher marks are for layout and handover, not looks.

## Claude's: strengths and weaknesses
**Strengths**
- From the spawn, the core, the MATCHMAKING mouth, the NEXT MATCH board and both side wings (TRAINING, RUSH LEGENDS) are all in one view. Colour-coded floor lanes (gold, green, violet) lead to each wing; no turning needed to understand the space.
- Uses the actual bomb v2 model as the landmark, so the lobby and the match share one object.
- The training area is in the lobby itself: dummies, parry posts, ramp and ledge, wall-kick walls, a mini goal, plus a portal to the existing practice room.
- A clean `Functional` collection (floors, collision walls, spawn, vote pads, triggers, podium and training blocks) is exported apart from the `Decor_*` FBXs, and the modular kit is real instancing. 53.1k tris for the whole lobby including the training area (Decor_Shell 23.5k; the 3D sign lettering alone is ~8k and is the first thing to cut, e.g. to SurfaceGui text).
- Flat floor everywhere; everything over the walkable floor is above 12 studs, and the core above 15.

**Weaknesses**
- Looks plainer and over-bright: walls repeat one panel with a black bay, the white walls and floor blow out in daylight, signage is plain text on boards (default Blender font), and there are no plants, seating variety or crowd.
- Much bigger than today's lobby, so it means rebuilding `World.buildLobby`'s footprint (spawn, vote and practice positions) rather than dressing it.
- The training area is a placeholder: props with nothing wired.
- The canopy ring throws a dark band round the plaza in sunlight, and the scoreboard has no real content.

## Codex's: strengths and weaknesses
**Strengths**
- The most finished look: strong graphic design (lightning crest, team flags, bold condensed lettering), a broadcast-style scoreboard, plants and benches, stands and skyline. It feels like a sports venue straight away.
- Fits the existing 80 × 60 slab and the current spawn, practice-trigger and practice-room coordinates, so integration is a re-dress, not a rebuild.
- A good composition from the spawn: core, scoreboard, ARENA and all three modes in one frame.
- Thorough technical notes: per-file extents, Blender round-trip verification and a material palette CSV.

**Weaknesses**
- Heavy overall: 78.6k tris exported, though 56.5k is the occupied lobby (comparable to Claude's 53.1k); the rest is the practice room (16k) and skyline (5.8k). The stadium (18k) is the first trimming candidate for low-end devices.
- No functional/decor split in the exports. It relies on the existing code-built collision, and its podium steps and benches are walk-through decor.
- Its core is built from the **v1** bomb language (open apertures, twin arcs), not today's bomb v2, so the landmark and the match ball no longer match.
- Adds a new emblem (the lightning bolt) that isn't in the established identity, uses the Windows Impact font for its lettering, and the skyline is generic.
- RUSH LEGENDS and the arena gate sit outside the spawn view (its own note); the training lives only in the separate room.

## My recommendation
Take **Codex's** look and dressing (its graphics, scoreboard, legends wall and props) if the lobby stays at today's size; it's the better-looking prototype and the cheaper integration. Budget a trimming pass (stadium and skyline first) and swap its core for the bomb v2 model. Choose **Claude's** layout if you want a bigger hub that shows all four areas and the training drills from the spawn. A mix is also possible: Claude's hub-and-spokes plan and functional split, dressed with Codex's signage and props.

## Decision (Rowan, 2026-12-12)
**Codex's rooftop oval** goes forward. Before integration: trim the stadium (18k tris) and skyline, swap its v1-style core for the bomb v2 model, and keep `World.buildLobby`'s collision, spawn, vote and practice trigger as the functional layer (load the art like the Foundry: by known bounds, non-colliding). Claude's prototype stays in `art/lobby/claude/` for reference only.

## Integration (2026-12-12 evening)
- `art/lobby/integration/export_lobby.py` re-exports Codex's pieces from `art/lobby/codex/RushTerminal.blend` to `art/exports/lobby/`, with the trims: the stadium's four inner planters removed (18.0k → 16.5k tris), Codex's core (7.4k) and skyline (5.8k) not exported. The lobby now has ~45k tris of art plus the 4.1k bomb core; the practice room 16.3k.
- Uploaded (all approved): Plaza 72962027931146, Crown 133953290230779, Arena 137034819637149, Vote 107109109070675, Portal 113431217077089, Legends 103603410891737, Club 73015034898771, Stadium 88349714176074, Gallery 104406776842215, practice Training 126926607674311. They're listed in `Config.Art.Lobby` / `Config.Art.Practice` with their bounds.
- `ArtAssets` now loads decor *sets* (Foundry, Lobby, Practice; all or nothing per set) and colours lobby parts from Codex's palette by their `<Piece>_<Material>` names. These imports also arrive turned 180°, handled as for the Foundry.
- `World.dressVenues` (run after the art loads) lays the art over the code-built lobby and practice room and hangs the bomb v2 template in the Crown as the core. It removes the code-built dressing the art replaces (floor lines, wall trim, banners, practice signs and centre marks, pipes, portal arches); the how-to board is only hidden, because it collides. Floors, walls, spawn, portal triggers, the goal, prompts and floodlight pylons are untouched; if a set fails to load, its room keeps the old look. Reviewed by Codex (its one finding, the colliding how-to board, is fixed).
- Studio check: every piece lands at its bounds and the lettering reads correctly. Screenshots: `art/renders/ingame/lobby_spawn.jpg`, `lobby_overview.jpg`, `practice_room.jpg`.
- Portals tested with the art in place (Studio playtest, during the pre-match vote): walking into the lobby's practice gate moves the player to the practice spawn within 0.6 s, and walking (keyboard input) into the exit returns them to the lobby spawn.
- Seen while testing, unrelated to the art, and fixed: leaving practice (or a match) left the `BR_Combatant` tag and `BR_Side`/`BR_Color`/`BR_Name` on the character, so lobby players kept a stale nameplate. `Combatant.detachVisuals` now clears them, and `Nameplates` restores Roblox's overhead name when it removes a plate.
- Props are solid (2026-12-12): the art never collides, so `art/lobby/integration/collision.py` writes one oriented box per standing prop in the source scene (benches, planters, podium steps, vote kiosks, trophies, flood towers, gate posts, the club and legends walls) to `src/server/LobbyCollision.luau`: 79 in the lobby, 4 in the practice room. `World.dressVenues` adds them as invisible, anchored, colliding parts only when that room's art loaded. Leaves, floor paint, overhead dressing and thin details (under 0.35 studs, including the gate films) are left out, so the portal openings and the spawn stay clear. Tested in Studio: planter, kiosk and flood tower stop the player; the podium and the low benches can be stepped onto. To refresh after art changes: rerun the script and patch the module.
- Not verified: performance on a low-end device, and the vote pads and scoreboard are still static art (the real vote stays on screen).
- 2026-12-15 (Rowan): the vote stands are no longer used and the gate was re-exported without its scoreboard (Arena v2, 119609679560643).
