# Art sprint progress (resume here)

Blender: 5.3.1 headless at `C:\Program Files\Blender Foundation\Blender 5.3\blender.exe` (run `blender.exe -b -P scripts/X.py -- args`). Cycles CPU renders ~20s each at 960x720/64spp. Blender MCP tools exist (deferred) but headless CLI is what I use.
Python 3.11 + PIL available for contact sheets. Refs viewed via art/refs/contact_0/1.jpg (23 jpgs in Downloads\bombrush refrences).

## Facts (source of truth)
Arena 160x130 studs, walls 12 high, goal ring r=4 at 9 from end wall (x=+-71), bomb d=2.6 (Core Gold #FFD23F, brass band), hammer shaft 5.6, head face -Z in Roblox (+Y in Blender), HoldFromEnd 1.6. Centre ring d=24. Team colours orange/blue, red = danger only. 1 Blender unit = 1 stud; FBX export Y-up -Z fwd.

## Status (2026-12-12, gen 1 resumed)
All four assets built, inspected, revised once; bomb/hammer/goal exported (art/exports). Showcase + final renders in art/renders/final. Docs written: docs/ART_DIRECTION.md, docs/ASSET_SPECIFICATIONS.md, docs/ART_SPRINT_REPORT.md (scores, issues, next steps).
Rebuild everything: run bomb.py, hammer.py, goal.py, foundry.py, showcase.py (and `showcase.py -- lineup`) in that order. Blender's Python has no PIL: build sheets with `python scripts/sheet.py out.jpg cols w h imgs...`.
Fixed: brlib.finish parenting now uses plain local offsets (parent-inverse broke appended/rotated goals).
## Remaining (see ART_SPRINT_REPORT sections 8-9)
Bomb v2 (raised plates, <6k tris), Foundry pass 3 + export by collection, reference-board comparison renders, wireframe sheet, Roblox import test (Rowan).

## Afternoon sprint 2026-12-12 (brief: docs/briefs/afternoon-sprint-2026-12-12.md)
- Part 4 Codex lobby started in background at sprint start (codex exec -m gpt-6.3-astra, writes art/lobby/codex + docs/LOBBY_CODEX.md).
- Part 1 DONE: Foundry exported (art/scripts/foundry_export.py), uploaded, loaded by ArtAssets (scaled by known bounds: importer shrinks big models to fit 2048-stud parts and turns them 180 deg), placed by World.buildRectPitch. See ART_SPRINT_REPORT "The Foundry in game".
- Studio patch helper: scratch mkpatch.py (git base -> working tree exact replacements + hash checks); recreate if scratch is gone.
- Part 2 DONE: bomb v2 (118199499826886), see ART_SPRINT_REPORT "Bomb v2".
- Part 3 DONE: gear v3 (mitten grip, paddle carry, full-cover armour on R15), carry framing from screen centre; see CHARACTER_ART "Gear v3". v2 test models in ServerStorage.BR_GearTest_v2.
- Part 4 next: Claude lobby in art/lobby/claude (Codex's is finished in art/lobby/codex; do not look before mine is done).
- Part 4: Claude lobby built (art/lobby/claude/scripts/lobby.py, doc docs/LOBBY_CLAUDE.md); final renders+export running; then read Codex's lobby and write docs/LOBBY_COMPARISON.md.
- Part 4 DONE: both lobbies, docs/LOBBY_COMPARISON.md with art/lobby/comparison/*.jpg. Sprint complete; Rowan picks a lobby.
- Lobby decision: Rowan picked Codex's rooftop oval (art/lobby/codex). Next: trim, bomb v2 core, upload, load in World.buildLobby like the Foundry.
- Lobby integrated (rooftop oval): see LOBBY_COMPARISON "Integration".

## Evening sprint 2026-12-12 (brief: docs/briefs/evening-sprint-2026-12-12.md)
- Part 1 DONE: indoor halls in Blender (art/scripts/halls.py: clad walls, columns, neon band per wall, arched roof on Warren trusses, roof LED strips, lamp rig with "Lamp<i>" lenses). Exports art/exports/halls/BR_Hall_<Name>.fbx; uploaded Rect 82520021475708, Plus 130406154620962, Lobby 137849461555168, Practice 85934927723733 (Config.Art.Halls). src/server/Hall.luau adds apron floor + invisible collision walls/roof (Config.Halls) and a code-built fallback shell. Skyline removed. Verified in Studio (all four loaded, screenshots).
- Part 2 DONE: Config.Lighting (high neutral sun as overhead key, cool ambient, light haze, bloom, mild grade; GlobalShadows stays off), SpotLights under the lobby/practice lamp lenses (pitch rigs hang beyond the 60-stud light range; pylons light the pitches). Hall art re-uploaded with unique lamp names (Hall<Name>Lamp<i>): Rect 95938108591434, Plus 78132613651814, Lobby 96694179691231, Practice 99952268944453.
- Part 3 DONE: measured (SceneAnalysisService): ~2.9k instances, worst view ~122k tris / 183 draw calls (budget ~800k / 600), 52 lights. Added src/client/Performance.luau: low spec (lights, bloom, haze off; particles x0.4) when graphics quality <= 3 or fps < 40 for 3 samples (sticky). Verified in Studio incl. Codex fixes (weak saved table, idempotent, holds against game writes).
- Part 4 DONE: gamepad. Gameplay was already bound (R2 swing/bash/slam, L2 parry, X dash, B skid, A jump/wall kick). Added client/Controls.luau (PreferredInput + Config.Controls labels): HUD, how-to card (gamepad lines), menu hint follow the device; Y opens the menu with GuiService selection nav, B backs out; D-pad votes (labels under the buttons); practice prompt on L1 (X is dash); TouchEnabled guesses replaced. Codex fixes: card vs menu buttons, stale selection, skid toggle by input type. NOT verified with a real controller (the tool cannot emulate one): Rowan to try with a gamepad or Studio controller emulator.
- Part 5 DONE: head marker removed; carrier highlight now side colour (lightened) with electric-gold rim that flickers (client), plus 4 white-gold electric arcs (Beams on the root, re-rolled every 0.06 s, endpoints on a shell outside the body). Codex fixes: rim reset on drop, retry when root arrives late. Verified in Studio.
- Part 6 DONE: server/Gear.luau loads BR_Armor_orange_v3 once, colours by suffix, fits each of 57 pieces to its R15 host (Config.Gear.Rest measured on BR_GearTest; per-axis scale by host size) and welds it; _Team parts in side colour; head accessories hidden (also late-loading ones). Players and bots verified in Studio. Codex fixes: no ragdoll collision for gear, R15 only, late accessories. NOT done: first-person gauntlets in the view model (CarryView/ViewModel keep the code-built hands).
- Part 9 DONE (before 7/8): server/PlayerStats.luau + shared Rules/LifetimeRules (tested): lifetime K.O.s/wins/goals for real players (Match bumpLeaderstat hook), DataStore BR_Lifetime_v1 key u_<UserId>, UpdateAsync with op-ID dedupe, retries, autosave 60 s, flush on leave and BindToClose; OrderedDataStores BR_Top{KOs,Wins,Goals}_v1 (monotonic); LegendsBoard SurfaceGui over the lobby art (K.O.s + goals left, wins right of the trophy), names not IDs, offline fallback labelled. Verified in Studio offline only (no API access): Rowan must enable Studio API access / test in a live server.
- Part 8 DONE: bots steer instead of MoveTo-snapping: per-frame Humanoid:Move along a heading turned at a skill-based rate (BotRules.steer, tested), slow sway, hesitation on big goal changes and rare doubts, snap within 7 studs (no goal orbit), heading reset on respawn. Measured over 40 s of live bot play (velocity heading change): before p50 0 / p90 127 / p99 1600 deg/s, 2.3% snap turns; after p50 20 / p90 116 / p99 401, 0.2%. No real-player movement data was available to fit against (Rowan away); values chosen as typical mouse/stick turning. Bots still score (2 goals, 5 K.O.s in a 24 s window).
- Next: part 7 playtest (use tools/playtest/combat_log.client.luau; a scripted Jump does not count as AFK activity).
