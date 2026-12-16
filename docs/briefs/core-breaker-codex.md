# Brief: Core Breaker, the day-7 hammer (Codex, gpt-6.3-astra, Blender)

Read `docs/art-direction.md`, `docs/ART_DIRECTION.md`, `docs/ASSET_SPECIFICATIONS.md`, `docs/systems/hammer-skins.md`, `art/scripts/hammer.py`, `art/scripts/brlib.py`, `art/scripts/bomb.py`, and (read only) `src/server/ArtAssets.luau`, `src/shared/HammerModel.luau`, `src/client/ViewModel.luau`. Look at existing renders of the standard hammer and the bomb in `art/renders`.

Rowan wants an exclusive hammer skin, given only on day 7 of the daily rewards and never sold. It is what players come back all week for. Name: **Core Breaker**.

## Design
A cracked bomb core held captive in a heavy metal cage is the hammer head, with gold energy leaking through the cracks. It must be a new silhouette, not a recolour: recognisable as a black shape at 60 px, and clearly not the standard hammer. It should look heavy, dangerous and expensive, and belong in the same family as the bomb and the standard hammer (industrial sport equipment, dark metal, warm white, core gold). You own the design inside that idea. Think about:
- the core: broken shell pieces slightly apart, a bright core behind, cracks that widen toward the striking side
- the cage: thick asymmetrical claws or ribs gripping it, bolts and collars that explain how it is held
- a clear, flat or blunt striking face on one side, so the swing direction reads, and something different at the back
- the join to the shaft, and one small detail that rewards a close look

## Hard limits
- Same frame, shaft length, grip thickness and hand positions as the standard hammer (`BR_Hammer_orange`): shaft along +Y after import, head up, striking face toward -Z, the same origin and export settings. The hands, gauntlets, swing animation and slam all depend on it.
- The head stays within about 115 % of the standard head's extents in every direction. Skins must not look longer reaching, and it is seen in first person at the side of the screen, where it must not cover the centre.
- Team colour must still show: keep one or two clear team-glow parts on it, as on the standard hammer, in places seen from the front, the side and first person.
- Separate mesh objects per material role, named `BR_HammerCB_<Part>`, with the roles the server can paint: dark metal, steel, brushed, warm white, rubber, core gold glow, team paint, team glow. No textures. List every object with its role in the report.
- No more triangles than 1.5x the standard hammer, at most 14 mesh objects, each under 10,000 triangles. Applied transforms, clean normals, no loose or zero-area geometry.
- No fine glowing slivers: the arena has strong bloom, so glow needs dark mass beside it.

## Deliver
- `art/scripts/hammer_core_breaker.py`: builds everything from nothing, like `hammer.py`.
- `art/blender/hammer_core_breaker.blend` and `art/exports/hammer/BR_Hammer_CoreBreaker.fbx`.
- Renders in `art/renders/core_breaker/`, each at least 1600 px wide, lit so the dark metal reads, looked at and improved by you before you finish:
  1. `hero.png`: three-quarter beauty shot on a dark arena-like background, the one Rowan sees first
  2. `views.png`: front, side, back and top
  3. `compare.png`: beside the standard hammer at the same scale
  4. `first_person.png`: roughly where `ViewModel` holds it
  5. `silhouette.png`: both hammers as flat black shapes, large and at 60 px
- `art/reports/core-breaker.md`: the idea in two sentences, the object and role table, triangle counts, bounds against the standard hammer, and anything unresolved.

Look at your own renders critically and iterate at least twice: is it the most desirable object in the shop, or a grey lump? Fix what is weak before finishing.

## Rules
- Blender is `C:/Program Files/Blender Foundation/Blender 5.3/blender.exe`. Run it headless (`--background --python`). Don't use or disturb an open Blender window.
- Write only under `art/`. Claude is editing `src/`, `tests/` and `docs/` at the same time: don't touch or run anything there. Don't change `hammer.py`, `brlib.py` or existing exports. No commits, no uploads, no Studio. If Blender can't run in the sandbox, stop and say so.
- Finish with a short report.
