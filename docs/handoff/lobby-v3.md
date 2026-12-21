# Lobby v3: "Follow the Fuse"

Status 2026-12-21: modelled, uploaded and wired into the code; tests, lint and build pass. Reviewed by Codex and
checked in Studio. See "Wired" at the end.
Where this doc's older sections differ from "The model" at the end, the model is right.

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

## Second read (2026-12-21, later): enough to model without rereading the code
Still nothing modelled. Skip rereading `World.luau`, `ArtAssets.luau`, `Hall.luau` and `brlib.py`; the facts are here.

**Axes and views (from halls.py's convention, after `loadDecor`'s half turn).** Blender X = Roblox X, Blender Y = Roblox -Z,
Blender Z = Roblox Y. Model about the lobby origin. Spawn is Blender (0, 18, 0) looking toward -Y. Spawn camera: about
(0, 28, 8) aimed at (0, -24, 7). Things that face the spawn face Blender +Y.

**brlib calls.** `br.reset()`, `m = br.lib()`, `br.mat(name, hex, coat=, emit=, estr=)`, `br.coll(name)`,
`br.box(size, loc, rot, bevel=)`, `br.cyl(r, depth, loc, rot, verts=, r2=)`, `br.sphere(r, loc, segs, rings)`,
`br.band(r_out, r_in, h, loc, rot, verts=, a0=, a1=)`, `br.merge(*bms)`, `br.finish(bm, name, material, coll, weld=False)`,
`br.stats(objs)` (tris), `br.export_fbx(path, objs)`, `br.world(top, bottom, strength)`, `br.area(loc, target, energy, size)`,
`br.camera(loc, target, fov)`, `br.render(path, cam, res, samples=12)`. `br.ROOT` is `art/`. `featured_codex.py` has a
`plate(points, y, depth, bevel)` polygon extruder and a `piece(name, look, *parts)` helper worth copying.

**Looks that already exist in `FOUNDRY_LOOK`:** paint_orange/blue/white/violet/mint/pink/gold, dark, steel, brushed,
brass, rubber, void, glow_gold/orange/blue/white/green/violet/pink/mint, concrete, panel, roof, ice, glass, chrome, vinyl.
New ones (cream floor, navy) go there. An unknown look silently becomes steel. `glow_*` parts cast no shadow, others do
(`loadDecor` sets CastShadow), so switch shadows off for the lobby set.

**Sizes that must fit.**
- Live board: 26.35 x 7.65 studs, centre 12.155 high, now facing -X at x=38.24. Podium tops 1/2/3 are 2.848, 2.355 and
  1.913 high, 5.2 apart; name plaques are 5 x 1.4 and sit 3.5 in front. `buildBoard` uses `CFrame.lookAt(Centre, Centre +
  Facing)`, so any facing works; `buildPodiums` was not read, check that it does too.
- Case: pedestal 6.4 x 4.6, about 3.8 high, hammer floating above it, sign 7.4 wide at 7.4 high.
- Captain stand: 15.9 x 14 x 8.1.
- Practice portal: opening 10 wide x 7.5 high at x=-39, facing +X, trigger 3 deep.

**Code that must change with the art.**
- `World.dressVenues` hangs a clone of the bomb (`LobbyCore`) in the Crown: remove it.
- `World.buildCases`: `CFrame.new(LOBBY_ORIGIN + offset)` is the only place the case is oriented. Its pedestal and base
  collide already, so cases need no extra boxes.
- `swapDressing` hides `HowTo` (30 x 10 x 1 at z=29) but leaves it colliding. With the leaderboard there, delete it or
  move it, or there will be an invisible wall.
- The Captain stand needs a collision box.
- Lights today: 4 PointLights (`fillLights`, brightness 1.6, range 45) plus a SpotLight per hall lamp (6). Cutting these
  for the lobby lowers glare without touching the arenas. `fillLights` is shared with practice.
- `init.server.luau` runs `World.toneDown(lobby.model)` over everything in the lobby, including cases and board art.
- `tests/run.luau` line 83 stubs `LobbyCollision = {}`; it only builds pitches, not the lobby. A lobby test is new work.
- `tools/studio_patch.py <base-rev> <out.luau> src/x.luau:game.Path` makes the `execute_luau` patch for Studio.

## The model (2026-12-21): what to upload and wire
Pictures: `art/renders/lobby_v3/spawn.png` and `plan.png`. The cases, avatars, Captain stand and board text in them are
stand-ins, not in the export. Fast drafts: `blender.exe -b -P art/scripts/lobby_v3.py -- draft spawn plan` (about 30 s);
full size takes minutes, so render only the views you need. Every run rewrites the exports and the collision file.

| Set | File | Meshes / tris | Size (Roblox) | Centre from the lobby origin |
|---|---|---|---|---|
| Lobby | `art/exports/lobby/BR_LobbyV3.fbx` | 17 / 8,196 | 85.000, 36.500, 66.290 | -1.500, 18.250, 2.145 |
| Hall | `art/exports/halls/BR_Hall_LobbyV3.fbx` | 5 / 1,252 | 112.000, 44.000, 92.000 | 0, 20, 0 |

- One model replaces all pieces in `Config.Art.Lobby`, and one replaces `Halls.Lobby`. Dimensions the hall code uses are unchanged.
- New looks for `FOUNDRY_LOOK` (SmoothPlastic): lobby_floor B9B4C6, lobby_wall 3D3F96, lobby_wave 6A70D8, lobby_roof 2B2C6B,
  lobby_cream E9DFC9, lobby_navy 1E2350.
- Collision: `art/exports/lobby/lobby_v3_collision.txt`, 28 rows in `LobbyCollision`'s format, to replace its whole `Lobby`
  table. It includes the Captain stand. Cases collide by themselves. The 6-high room walls and the hall collide in code.
- Lamps: two, `HallLobbyLamp1/2__glow_white`, so `Hall` makes two SpotLights instead of six.
- The art lies up to 0.15 above the floor (lines, discs), with no collision.

Positions in Roblox studs from the lobby origin (add 0,0,250 for world):
- Board: Centre (0, 12.155, 22.4), Facing (0,0,-1), Size unchanged.
- Podium tops 1/2/3: (0, 2.848, 17.5), (5.2, 2.355, 17.5), (-5.2, 1.913, 17.5), Facing (0,0,-1).
- Cases: (20.49, 0, 16.64) and (29.51, 0, 9.36), 11.6 apart: the bay centre (25, 0, 13) plus and minus 5.8 along the line
  square to the spawn direction. Front toward the spawn (0,0,-18).
- Captain: At (-24, 0, 15), Face toward the spawn (0,0,-18).
- Practice arch: opening about 10 x 7.6 at x=-39, unchanged.

Not checked: in-game brightness, the code's own floor and walls showing under or beside the art, how `World.toneDown` treats
these colours, and whether the invisible case prompts (range 11) overlap at this spacing.

## Wired (2026-12-21)
- Uploaded, both approved: lobby 77627877966352, hall 110257708168302 (creator 202186284). Do not upload again.
- Changed: Config (Art.Lobby, Halls.Lobby, Lifetime.Board/Podiums, Featured.At/Face, Cases.Stand.At plus a new `Face`
  direction; LobbyCore removed), World (HowTo board and hanging bomb removed, cases turned to the spawn, the four fill
  lights dropped once the art loads), ArtAssets (six `lobby_*` looks, no shadows on the lobby set), LobbyCollision.Lobby.
- The positions in "The model" are the right ones. (-20, 0, -12) and (-8/8, 0, 6) were the old in-game positions.
- Codex reviewed the wiring and the tuning. Both are in Studio.
- Checked in a Studio playtest: art loads, spawn faces the bays, board shows live rows, box sweeps stop at the cases,
  podiums, bay walls and room walls. No console errors. Colours: `World.toneDown` now skips `LobbyDecor`, and the
  `lobby_*` looks were retuned in game (the values under "The model" are the Blender ones).
- Checked in a second playtest: only the nearest case shows its sign and takes E/R (both ranges overlap between the
  cases); the practice portal and the return, which faces the bays; stand-in avatars on the podiums (height and facing
  right). The plaques now stand on the podium fronts, because lying nearly flat they could not be read.
- Render cost (SceneAnalysisService, desktop Studio, three stand-in avatars included): spawn view 64.5k triangles and
  126 draw calls, cases 41k / 71, Captain 49k / 92.
- Studio's `screen_capture` leaves out AlwaysOnTop billboards, so the case sign and the prompts are missing from captures.
- Checked in a third playtest with the saved values: the three plaques sit upright on the podium fronts.
- Phone layout, simulated Galaxy A06 (800 x 360): the art and all three bays load, no console errors. The HUD hides
  the lobby, though: from the spawn the intermission plate covers most of the board (on desktop, part of it), and the
  left menu rail (302 px of a 705 px wide view) covers the cases and overlaps the thumbstick. Nothing changed yet:
  moving the plate or the rail is Rowan's decision.
- Not checked: frame rate on a real low-end device, and real winners on the podiums (nobody has a win yet).
