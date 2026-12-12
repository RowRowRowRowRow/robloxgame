# Afternoon art sprint, 2026-12-12 (Rowan's brief)

Rowan set this up as a scheduled task (12:25 pm, 2026-12-12) and is away. Do all four parts in order, without stopping to ask. Rowan said: if a session reaches its context limit, hand it off and continue; starting new sessions is allowed; do not stop until done.

## Part 1: The Foundry export and in-game decor
Rowan chose to bring the Foundry into the game. Read `docs/ART_SPRINT_REPORT.md` (§8, §10), `docs/ASSET_SPECIFICATIONS.md` (The Foundry) and `art/scripts/foundry.py`.
- Convert the "THE FOUNDRY" sign text objects to meshes. Export the decor by collection (`Decor_Floor`, `Decor_Walls`, `Decor_Machinery`, `Landmark_CrucibleCore`) to `art/exports/foundry/` as FBX, like the other assets (Y-up, -Z forward, 1 unit = 1 stud; Roblox imports them 100x big, which `ArtAssets` already handles).
- Upload each as a Model asset with `open_cloud_invoke` (POST /assets/v1/assets, as was done for the bomb, hammer and goals; see `docs/ART_SPRINT_REPORT.md` "Roblox import"), wait for moderation, add the IDs to `Config.Art`.
- Load them in game through `src/server/ArtAssets.luau` and place them around the code-built pitch in `src/server/World.luau`. **Gameplay geometry stays as it is**: decor is anchored, CanCollide/CanQuery/CanTouch off, and nothing on or above the play space below 20 studs except flush floor graphics. With art missing or failing to load, the game must work exactly as now.
- Codex review (step 6b, `docs/TEAM_WORKFLOW.md`), tests, selene, rojo build, patch Studio (see CLAUDE.md "Studio playtesting" and the memory notes: published place, patch scripts via `execute_luau`, hash-check), screenshot from the gameplay camera, commit and push.

## Part 2: Bomb v2
From `docs/ART_SPRINT_REPORT.md` §8/§9: the bomb is 8.0k tris (target under 6k); ring B can only rock, not spin; its shell panels should be raised plates with rivet bands instead of open windows. Fix those and its other weaknesses, re-render and inspect, review against the hammer and goal, export, upload as a new Model asset, switch `Config.Art.BombId`, check it in game (world bomb and the first-person carry ball in `CarryView`), commit.

## Part 3: Contestant gear weaknesses (from Rowan's screenshot of the v2 review)
Gear v2 is Codex's work: `art/scripts/characters/gear.py`, `docs/CHARACTER_ART.md` (read "Independent review of v2" and "Roblox test, v2"). Fix:
- **Hammer grip:** the segmented fingers (orange caps, white knuckles) look busy, like keyboard keys. Simplify to fewer, merged shapes (e.g. a mitten-style grip or one knuckle guard) in one main colour.
- **Bomb carry:** the white fingertips over the ball read like a row of teeth, and the bomb is mostly cut off by the screen corner. Remove the tooth-row read and frame the carry so most of the bomb shows (coordinate with `src/client/CarryView.luau`, `Config.Carry`).
- **The look in game:** in Roblox the armour looks blockier than the renders, because each player's own avatar body shows under it, while the renders used Codex's slim stand-in body. Make the in-game result match the renders: armour that covers more of the body, or a matching body; pick one, justify it in the doc, and test on the default blocky R15 body.
Re-render, inspect, test in Studio (`Workspace.BR_GearTest`), upload v3, record IDs and results in `docs/CHARACTER_ART.md`, commit.

## Part 4: Two competing lobby prototypes
Two independent versions so Rowan can pick one: one by Claude, one by OpenAI Codex using model `gpt-6.3-astra` (`codex exec -m gpt-6.3-astra ...` from Git Bash, with `< /dev/null`). They must not see or copy each other's work until both are done.
- Claude's: `art/lobby/claude/` (scripts, blend, renders, exports) and `docs/LOBBY_CLAUDE.md`.
- Codex's: `art/lobby/codex/` and `docs/LOBBY_CODEX.md`. Give Codex this whole Part 4 brief, the paths to read, and its own folder only; it may run Blender headless. Codex can start as soon as the sprint begins (run it in the background); it works only in its own folders.
- References: `C:\Users\row2r\Downloads\lobby refrence\` (27 images). Look at them before designing. Existing style: `docs/ART_DIRECTION.md`, `docs/ASSET_SPECIFICATIONS.md`, `art/scripts/brlib.py`, the Foundry, bomb, hammer and goal scripts, `Config.Palette`.
- Art only: no game code changes, no uploads for the lobbies (export FBX, ready to upload once Rowan picks). The current code-built lobby (`World.luau`) and its practice room / vote stays the source of truth for what exists functionally.
- At the end write `docs/LOBBY_COMPARISON.md`: side-by-side renders, Claude's honest scores for both (same rubric as the art sprint), strengths and weaknesses of each. Rowan picks.

Rowan's lobby brief, verbatim:

> BOMB RUSH — MAIN LOBBY PROTOTYPE
> Design and prototype the main physical multiplayer lobby for Bomb Rush using Blender.
>
> **Concept: The Rush Terminal.** The Rush Terminal is the official headquarters of the Bomb Rush competitive sports league. It is where contestants socialize, prepare their equipment, practice their skills, vote for game modes, and enter competitive arenas. The environment must share the established artistic identity of The Foundry, Bomb, Hammer, and Goal. However, the lobby should be brighter, cleaner, more welcoming, and more socially oriented than the competitive arenas.
>
> **Visual reference hierarchy.** Use the accompanying reference images to study:
> - Splatoon 3: functional multiplayer lobby design and integrated training areas.
> - Ratchet & Clank: Rift Apart, Zurkie's: futuristic entertainment architecture and personality.
> - Overwatch: stylized industrial architecture and material quality.
> - Roller Champions: futuristic sporting culture and competitive presentation.
> - Knockout City: compact, interactive social hub design.
>
> Extract artistic principles from these references rather than directly reproducing their designs.
>
> **Art direction:** hybrid colorful futuristic industrial aesthetic; energetic competitive sporting atmosphere; chunky, beveled architectural geometry; large, recognizable primary shapes; clean painted metal surfaces; restrained emissive energy accents; consistent mechanical motifs; strong environmental branding; bright, welcoming lighting; clear navigation and sightlines. The environment must feel like a sports headquarters, not a military facility, spaceship, nightclub, or generic simulator lobby.
>
> **Required areas**
> - **Central Plaza:** an open social area with a large suspended energy core as its centerpiece. Reuse the visual language of the existing Bomb Rush bomb model.
> - **Matchmaking Area:** visually distinct voting terminals for Free For All, 2 Teams, and 4 Teams. Include a large overhead scoreboard and a recognizable arena entrance.
> - **Training Area:** reserve space for future combat practice, parry practice, movement challenges, and bomb-scoring practice.
> - **Hall of Fame:** a competitive achievement area called RUSH LEGENDS, featuring leaderboard displays, trophies, and contestant podiums.
> - **Player Spawn:** players immediately see the central landmark and understand where to go upon entering the lobby.
>
> **Design constraints:** keep the lobby compact enough to feel populated with a small server; avoid long corridors and unnecessary walking distances; prioritize visual landmarks over excessive signage; make the space enjoyable to traverse; maintain compatibility with existing movement mechanics; separate decorative geometry from functional geometry; optimize for Roblox and lower-end devices; reuse existing materials and assets where appropriate; do not implement unnecessary new gameplay systems during the art prototype.
>
> **Production process:** 1. Inspect the existing Bomb Rush assets and art direction documentation. 2. Analyze the supplied visual references. 3. Develop three inexpensive lobby layout concepts. 4. Evaluate their readability, originality, functionality, and artistic cohesion. 5. Select the strongest concept. 6. Create a complete architectural blockout. 7. Establish the central reactor landmark. 8. Develop modular architectural components. 9. Apply shared materials and environmental branding. 10. Render the lobby from multiple gameplay-camera perspectives. 11. Independently critique the rendered results. 12. Refine the weakest areas. 13. Prepare Roblox-compatible exports.
>
> **Deliverables:** editable Blender lobby scene; modular architectural asset kit; procedural generation scripts where applicable; top-down layout render; player spawn perspective render; central plaza hero render; individual functional area renders; Roblox-compatible exports; technical validation report; artistic decisions and known limitations.
>
> Do not stop after producing a plan. Execute the prototype and evaluate the actual visual results. The final environment should feel unmistakably like the home of Bomb Rush.

Rowan also asked that the lobby include the practice room and the leaderboard area (the Training Area and RUSH LEGENDS above).
