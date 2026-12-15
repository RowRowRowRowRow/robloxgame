# Keep the Rush Terminal, clear the approach

> **Done 15 December 2026:** the vote stands and the whole sample scoreboard (with its BOMB RUSH cap) are out of the lobby. The ARENA gate stays.

**Remove the static voting fan and replace the sample score with a permanent ARENA sign.** Keep the rooftop oval, suspended match ball, lightning crest, side destinations and seating. From spawn the first decision should be simple. Vote on screen or walk to Practice.

![Before and after the terminal removal, looking toward the shutter](../../art/proposals/lobby-plan.png)

The plan looks along +Z from spawn, so +X appears left. F, 2 and 4 indicate Free-for-all, two teams and four teams. Blue guide marks and CLEAR are annotations. Only Team2 is offered in Config.ModeOrder at 8849ea8. The [spawn render](../../art/renders/ingame/lobby_spawn.jpg) shows all three choices and a sample first-to-three scoreboard. Neither tracks Vote or Match. The [overview](../../art/renders/ingame/lobby_overview.jpg) and [original design](../LOBBY_CODEX.md) explain the silhouette. Use the [Split Wing render](../../art/leaderboard/codex/renders/Player.png) for the replacement board. The game now also has an enclosing hall.

## Asset decisions

All nine Config.Art.Lobby entries (Config.luau 605–617), in local studs relative to (0,0,250). Coordinates are X/Z centres, rounded. Treat the art as separate from collision.

| Piece | Centre | Decision and reason |
|---|---|---|
| Plaza | 0 / 0 | Keep the 80 × 60 oval, crest and track. Remove any kiosk-specific footprint paint left after the Vote export changes so no phantom buttons remain. |
| Crown | 0 / 0 | Keep the overhead suspension and silhouette. Preserve the separately cloned LobbyCore at (0,17.75,1), diameter 10.7, the meeting point visible across the room. |
| Arena | 0 / 27.23 | Keep shutter, frame and sport colours. Remove sample score, timer and win target. Move changing information to the existing match HUD. Keep one ARENA title without implying a walk-in queue. |
| Vote | 0 / 15.75 | Remove the whole 34.93 × 10.50 fan including plinths, rings, consoles and labels. Its three solid stations invite interaction and block the approach. Keep the real vote on screen. |
| Portal | −36.77 / 0 | Keep violet arch, Practice identification and open mouth. Preserve line of sight from the crest and the touch volume. |
| Leaderboard | 36.94 / 0 | Keep Split Wing, its 2–1–3 podium, header and live KOs, wins and goals. Leave the screen aligned. Detailed reading belongs at this side stop. |
| Club | 0.02 / −28.53 | Keep seating and the objective behind spawn. Move any extended control help to Settings so the wall stays readable across the spawn pad. |
| Stadium | 0 / 0 | Keep the perimeter stands and floodlight outline. Reduce repeated high-contrast trim behind the shutter if it competes with the title. |
| Gallery | 0 / 0 | Keep trackside social details. Move any freestanding props intruding on side approaches back against the perimeter, preserving their matching blockers. Avoid adding another board. |

## What the scripts supply

- World.buildLobby (472–545) provides the floor, four walls, five lines, luminous trim, four banners with stripes, neutral 10 × 10 spawn at local (0,0.5,−18) and HowTo board at (0,6,29). Keep this fallback. On successful dressing, World 677–741 removes non-solid legacy decorations including portal art, hides solid legacy pieces and clears their children. The hidden HowTo collider remains behind the approach. Avoid moving the playable threshold into it.
- World 549–581 and 643–659 supply a 10 × 7.5 × 3 PracticeEntry trigger at local X −39 and the separate room's exit, dummy and sparring prompt. Entry uses Touched (init.server 209–235). Preserve the menu route too. The Training model belongs to Practice. Hall.build adds a separate lobby enclosure (half extents 52/42, height 40), lighting and collision. Preserve those boundaries.
- PlayerStats.buildBoard (308 onward, init.server 52) mounts LegendsBoard independently. Keep Config.Lifetime.Board and the marked replacement collision boxes together. Never restore the old Legends sample names.
- VoteUi 328–395, MenuUi 663–679, TopBar and ProgressUi 377–390 add the real ballot, menu and AFK controls, progression and returning rewards. Keep the countdown, choice, vote count, input hints and AFK state. Move secondary help into Settings and purchases into the existing menu. Keep the badge away from the ballot. Test the reward return with the smaller vote and skip interaction from Job A. [Roblox's console guidelines](https://create.roblox.com/docs/production/publishing/console-guidelines) recommend keeping secondary tasks on secondary screens.

## Safe removal order

1. Compare the sightline with the fan hidden in a test copy. For production remove Vote from the configured set and export list together. Update Arena artwork in the same revision. A missing required piece can lose the entire dressing (ArtAssets.decor 444–457).
2. Remove only the corresponding LobbyCollision.Lobby rows 17–28, panels 580–582, 584, 586–588, 591, 594–596 and 601. Update the generation filter so they stay gone. Retain Panel.006 onward for the portal and preserve the hand-maintained Split Wing overrides. Check for residual painted marks in Plaza.
3. Walk the central 12-stud strip from spawn to local Z +20 and cross from the crest to each side. Require zero invisible terminal contacts, a working portal in both directions and readable live rows. Repeat with art unavailable, with eight avatars, with chat open and after returning from results. On phone and TV ask five newcomers to find the real vote and Practice unaided within ten seconds. Record wrong turns and any attempts to vote at the shutter before cutting anything else.
