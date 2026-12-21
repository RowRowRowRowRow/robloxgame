# Lobby v3: "Follow the Fuse"

Status 2026-12-21: code read and design written. Nothing modelled, uploaded or changed in code yet.

## What Rowan asked for
- A new lobby made in Blender. The old layout is optional.
- Less clutter: players may not know what to look at. Simple but original, "poppy", "triple AAA quality".
- Keep the leaderboard, the cases and the Rink Captain stand. The leaderboard area may be redesigned.
- Less bloom and glare, correct collision, and optimised for low-end devices.

Everything below is Claude's design, not yet seen by Rowan.

## Design
One colour = one place. A thick fuse line painted on a plain floor leaves the spawn and splits into one
branch per destination. Each branch ends in a chunky colour-blocked bay. Walls between bays stay empty.

| Place | Colour | Position (studs from lobby origin 0,0,250) |
|---|---|---|
| Spawn | cream ring | (0, 0, -18), unchanged |
| Leaderboard (hero, straight ahead) | blue | about (0, 0, 24), facing -Z |
| Cases (ahead left) | gold | pair around (24, 0, 14), facing the spawn |
| Rink Captain (ahead right) | pink | about (-24, 0, 14), facing the spawn |
| Practice (right wall) | violet | trigger stays at (-39, 0, 0) |

From the spawn looking +Z, +X is on the LEFT. The three bays ahead are within about 37 degrees of centre.
- Leaderboard idea: a giant cartoon bomb split open, the live board as its face and the podiums in front.
- Drop: ARENA gate (it looks like a door but does nothing), Crown and hanging core, Stadium, Gallery,
  flags, planters, benches, crest.
- Colours: cream and flat saturated paint, navy only as an accent. No white Neon; thin coloured Neon at most.
- Targets (Claude's): under 20k tris for lobby plus its hall, under 25 mesh parts, no textures, no shadows,
  few lights. For scale, the old art was about 45k tris plus a 4.1k core, before the hall.

## Facts from the code
- `World.buildLobby`: 80 x 60 floor with its top at y=0, 6-high walls, the invisible SpawnLocation, `fillLights`.
  `World.dressVenues` lays the art over it, hides `LOBBY_LEGACY` parts and adds `LobbyCollision.Lobby` boxes
  (position, X axis, Y axis, size), only if the art loaded. If it fails to load, the code-built look stays.
- `Hall.build("Lobby")`: the shell, 104 x 84 and 40 high, with its own art (`Config.Art.Halls.Lobby`), solid
  walls, roof and apron, and a SpotLight per lamp part (`lampLights`). Keep `Config.Halls.Lobby.origin`:
  FeaturedClaude and FeaturedCodex read it.
- Art loading (`ArtAssets.loadDecor`): name parts `<Piece>__<look>` with `FOUNDRY_LOOK` keys (add any new look
  there). Imports arrive turned 180 degrees and are turned back; pieces are scaled by X to `size`, and X/Z
  proportions must match within 3%. A set is all or nothing. All decor is non-colliding.
- `World.toneDown` darkens Neon and bright paint in the lobby, its hall and practice. It would mute the new
  paint: choose colours with it in mind, or skip it for the new lobby art.
- `Config.Lighting` (bloom 0.15 / size 16 / threshold 2, Atmosphere, exposure) is global, so changes also hit
  the arenas. Low spec already turns off bloom, haze and dynamic lights (client/Performance.luau).
- Leaderboard: `Config.Lifetime.Board` (Centre, Size, Facing) and `.Podiums` (Spots, Facing, plaques) are WORLD
  positions. PlayerStats builds the live screen and the podium avatars from them.
- Cases: `Config.Progress.Cases.Stand.At`. `World.buildCases` never rotates them (front is -Z), so facing the
  spawn from the side needs a small code change. Prompt range is 11, so keep the two apart.
- Rink Captain: `Config.Progress.Featured.At` / `Face`. It is drawn by the client with no collision, and no
  stand box was seen in the part of `LobbyCollision` read (first 30 lines). Its model is 15.9 x 14 x 8.1.
- Practice entry: `portal(...)` in `World.buildPractice` at x=-39; the lobby art supplies the visible arch.
- `tests/run.luau` around lines 69-83 builds the world with a stubbed `LobbyCollision`.

## Build steps
1. `art/scripts/lobby_v3.py` with `brlib.py` helpers (`featured_codex.py` is the closest pattern). Have the same
   script write the collision boxes. Blender 5.3: `blender.exe -b -P <script>`. Render the spawn view and a plan.
2. Export to `art/exports/lobby/`, upload as Model assets through Open Cloud (creator 202186284; `art\exports`
   is an approved folder), then put the ids and bounds in `Config.Art.Lobby` and `Halls.Lobby`.
3. Wire World, Config and LobbyCollision. Make sure the no-art fallback still works at the new positions.
4. Tests, selene, rojo build, then the Codex review (docs/TEAM_WORKFLOW.md step 6b, `-m gpt-6.3-astra`).
5. Studio: published place 101565483274008. It was in Play mode on 2026-12-21; Rowan allows stopping a playtest
   to patch. HTTP sync is blocked there, so patch scripts with `execute_luau`. Check spawn facing, walk every
   bay and wall for collision, both prompts, the practice portal, the board and podiums, and low spec.
6. Update docs (PROJECT_STATUS, art-direction) and the `lobby-choice-codex-oval` memory, then commit and push.
