# Leaderboard kit brief, 2026-12-13 (Rowan)

Two competing versions: Claude (art/leaderboard/claude, docs/LEADERBOARD_CLAUDE.md) and Codex on
gpt-6.3-astra (art/leaderboard/codex, docs/LEADERBOARD_CODEX.md). Work only in your own folder and
doc; do not look at the other version until yours is finished. Rowan picks one; the winner replaces
the RUSH LEGENDS board in the lobby (the code side is src/server/PlayerStats.luau, not part of this task).

## Rowan's prompt (verbatim)

> Design and model a modular physical leaderboard system for the Bomb Rush lobby using Blender.
> Use the accompanying references, prioritizing the digital leaderboard displays from Roblox RIVALS, futuristic Roblox champion podiums, and stylized industrial computer terminals.
> The leaderboard should resemble an official digital standings display for a futuristic competitive sports league, rather than a generic Roblox simulator leaderboard.
> Design requirements:
> * Thick, beveled industrial screen housing.
> * Strong, recognizable silhouette.
> * Recessed digital display surface.
> * Gunmetal structural components.
> * Warm white painted metal panels.
> * Orange and blue accent lighting.
> * Angled mechanical supports.
> * Restrained emissive details.
> * Bold sports-inspired typography.
> * Consistent visual language with existing Bomb Rush assets.
>
> Create a modular system consisting of:
> * Freestanding leaderboard display.
> * Wall-mounted leaderboard variant.
> * Illuminated category header.
> * First, second, and third-place champion podiums.
> * RUSH LEGENDS architectural signage.
>
> Keep the actual display surface separate from the surrounding geometry so that a Roblox SurfaceGui can render dynamic leaderboard information.
> The leaderboard must look visually complete without requiring its UI to be baked into the model.
> Generate three distinct silhouette concepts before selecting the strongest design. Render the selected design from the front, side, three-quarter perspective, and actual player-camera height.
> Evaluate the rendered results for readability, originality, material quality, and consistency with the established Bomb Rush art direction.
> Avoid generic rectangular boards with neon outlines. The physical housing itself should have deliberate architectural and industrial design.
> Deliver editable Blender files, reusable modeling scripts, preview renders, and Roblox-compatible exports.

References: art/leaderboard/refs/ (not committed: other games' screenshots, for mood only; do not copy
any game's branding, logos or exact designs).

## Context
- Art direction: docs/art-direction.md (palette: orange #FF7138, blue #38C8FF, gunmetal #252C38, warm
  white #F2EBDD, core gold #FFD23F; scrap-tech arena sport). Shared Blender helpers and the material
  library: art/scripts/brlib.py (1 Blender unit = 1 stud; Blender X = Roblox X, Blender Y = Roblox -Z).
  Existing lobby art: art/lobby/codex (Codex's rooftop oval, in game), halls: art/scripts/halls.py.
- Scale: R15 player ~5 studs tall, camera ~5.5 studs high, 3rd-person camera ~10-12 studs back.
  The lobby is 80 x 60 studs inside a hall (eaves 40). The current board sits on the lobby's +X side,
  facing -X, about 31 x 9 studs of screen with a trophy podium in front.
- Display surfaces: separate mesh objects whose name contains "Screen" (one per display, flat,
  rectangular, facing the viewer) so the game can put a SurfaceGui on them. Note in your doc each
  screen's size in studs and its facing. Podiums: name the standing tops "Podium1/2/3_Top".
- Roblox import: export FBX per module (Y up, -Z forward). Name objects "<Module>_<part>__<look>"
  where look is a brlib material key (dark, steel, brushed, paint_white, paint_orange, paint_blue,
  glow_orange, glow_blue, glow_white, glow_gold, rubber, void) so the game can restore colours.
  Keep each module under ~10k triangles. Exports to <your folder>/exports/.
- Blender 5.3 headless: "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" -b -P script.py
  Always open and look at your renders before judging them.
- Deliverables: <your folder>/scripts (reusable), <folder>/*.blend, <folder>/renders (three concept
  silhouettes + the selected design: front, side, three-quarter, player-camera height, and the full
  kit together), <folder>/exports/*.fbx, and your doc with a self-evaluation scored 1-10 on
  readability, originality, material quality and art-direction consistency.
