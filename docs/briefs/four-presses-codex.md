# Build Four Presses (2026-12-15; Codex gpt-6.3-astra, xhigh)

Rowan picked **Four Presses** from `docs/proposals/map-2-and-rotation.md` (your own proposal, drawing `art/proposals/four-presses.png`) and wants
**you to build it, with Blender**. It becomes the second 2 Teams map and rotates with Foundry. His original wish: "actual structures and objects in the
map, not just a flat map (make a NEW map and rotate between the two)".

## Rules
- Read `CLAUDE.md`, `docs/AI_TEAM.md`, the proposal, `docs/art-direction.md`, `docs/systems/*.md` first. This brief wins over the proposal where they differ.
- Work only in this worktree. No git commands that write, no Studio, no uploads, no purchases, no new dependencies. Don't edit `build/`.
- Nobody can answer questions: decide, and write the decision down. CRLF, `--!strict`, tunables in Config, pure logic in `src/shared/Rules` with tests, colours from `Config.Palette`.
- Checks: `export PATH="$HOME/.rokit/bin:$PATH"`; `lune run tests/run`, `selene src`, `rojo build -o <a temp path>`. All must pass.
- Blender: `"/c/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup -P <script>`.
- Never claim something was seen in Studio. Claude does the uploads, the Studio tests and the commits.

## What changed since the proposal
4v4, first to 5, 18 s fuse, a one-hit carrier shield, bot roles (guard/support/attack; `Bots.rolePost`), four spawns a side. The carrier walks at
1.15x = 20.7 studs/s (not 23.4). Floors use World's `deck` helper with the `ArenaDeck` MaterialVariant. Redo any timing from these numbers.

## Part 1: the playable map (must be fully playable with no art loaded)
1. **Geometry**, `World.buildPressesPitch` at (-400, 0, 0), name "Presses", reusing Rect's shell, goals, spawns and edge glow through shared helpers, not a copy.
   Four 12 x 16 decks, 8 high, at X ±26, Z ±26, with 16-stud ramps on both X ends. Solid down to the floor, seams and toes flush so slides, walking and bots don't catch.
   All dimensions in Config. Its own hall (`Config.Halls`, reuse the Rect hall art). Check it clears Practice, the lobby and the other halls.
   Rect and Plus must play exactly as today.
2. **Rotation:** `Config.Modes.Team2` gets a map list { "Rect", "Presses" }. Alternate per server: advance once per successful Team2 start, never on a cancelled vote or a respawn.
   Skip a missing pitch. Rules function plus tests. Show the next map's name on the vote panel ("THE FOUNDRY" / "FOUR PRESSES") in the smallest tidy way. Late joiners get the right arena.
   Add `Config.ForceMap` (nil) so a tester can pin one map.
3. **Everything that assumes a flat floor:** bomb drops (land on the real surface below, never inside a solid or out of reach), slam landing and its warning disc, swing / bash / blink / grapple /
   dash line of sight, wall kicks (bed sides yes, ramps no), skids up, over and down ramps including airborne detection, knockback, ragdolls, the carrier's floor effects,
   spawn and goal height checks, anti-cheat (no false drops on ramps or jumps off a deck; no carrying the bomb through a solid), pickup through a solid.
   HUD markers and the carrier highlight must work from behind a press. The shoulder camera must not clip or hide the player against a bed.
4. **Bots must be good here.** A pure node graph in Rules (tested: mirrored routes, every pair connected, nothing crosses a solid), used only on maps that have one. They go round or over presses,
   never push into a side, take centre, flank and high routes in a sensible mix, chase and defend round corners, and only act on enemies they can see. Keep the human-like steering, roles, weaving
   and reaction times. Add stall recovery. Keep the cost low: 8 bots, no per-frame searches that aren't needed.
5. Tests for all pure parts. Update `docs/systems/match-and-bomb.md`, `combat.md` (bots), `docs/architecture/overview.md`, README, CLAUDE.md only if something there is now wrong.

## Part 2: the art, in Blender
Make it look like a finished, professional arena, not a recoloured box map. Theme: the hall's press floor: four huge hydraulic stamping presses sunk so their beds are the play decks.
1. `art/scripts/presses.py` (use `brlib.py` and the conventions in `foundry.py` / `foundry_export.py`) builds it all, saves `art/blender/presses.blend`, exports FBX to
   `art/exports/presses/BR_Presses_<Piece>.fbx`, and prints each piece's bounds for Config, as foundry_export does. Parts named `<name>__<look>`, looks known to `ArtAssets`.
2. **Pieces:** `Beds` (cladding for decks and ramps: bevelled frames, recessed side panels, grip ribs, hydraulic rams, safety edging); `Gantry` (the press heads, columns and pistons overhead,
   high enough to stay out of play and camera, at least 30 studs above the decks, with columns only where nothing can walk or fly); `Floor` (flush markings that fit this layout); `Surround` (walls,
   machinery and a FOUR PRESSES sign outside the play space). It must be recognisably a different place from Foundry at a glance, with the same palette and style.
3. **Readability wins:** walkable tops calm and clearly lit, edges of every drop outlined, team halves readable, red only for danger, no art that looks solid but isn't or solid but looks open.
   Cladding follows the collision within 0.1 stud, and never above a walkable surface by more than 0.05. No z-fighting with the collision parts (say how you avoid it: hide or inset them).
4. **Budget:** at most 15k triangles and 40 parts for the whole set, no textures or new materials, one mesh per look per piece, unique object names, nothing over 2048 studs at import.
5. **Render and look at your own work** (`art/renders/presses/`): overview, player height at spawn, centre lane, on a deck, in a flank, goal approach. Include collision boxes and a 5-stud figure for scale.
   Iterate at least twice on what you see. Round-trip the FBX files and check names, bounds and triangle counts.
6. Wire it: `Config.Art.Presses` in the same shape as `Config.Art.Foundry`, ids 0 until Claude uploads; a 0 id or a failed load keeps the code-built look. Claude then fills in ids only.

## Finish with
A short report in `docs/reports/four-presses-codex.md`: what you built, decisions, changes from the proposal and why, check output, anything unverified, and a Studio test list in order of risk.
