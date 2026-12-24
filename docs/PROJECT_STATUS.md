# Project status

_Last updated: 2026-12-24._ Update this when a feature lands, a priority changes or a known issue is found or fixed.

## Milestone

**M0 grey-box kill test** (see README): find out cheaply whether the core loop is fun. All of M0's planned features are in; it's waiting on playtests with real players.

Work in progress lives on branch `ui/claude-concepts`, which grew out of `fix/playtest-parry-and-queue` (PR #1 into `main`, not merged).

## Done in M0

Bomb carry/fuse/explode/score, lethal committed combat (wind-up swings that eliminate, parry stun with a costly missed parry, whiff recovery, dash i-frames, spawn protection, enemy-only telegraphs), bots, lobby vote with three modes (FFA, 2 Teams, 4 Teams on a plus arena), AFK kick and sit-out, always-on over-the-shoulder camera, procedural hammer swing, sounds, respawn countdown, centred top UI with score chips, TextChatService with a smaller chat window, Bomb Bash (carrier's Q: a telegraphed, parryable shove that knocks back and stuns; replaced Fuse Burn on 2026-12-03).

2026-12-03 autonomous polish session (Claude leading, Codex auditing and implementing; log in `.agent-logs/`): health bars hidden, three Codex audits' worth of fixes (bot routing on the plus arena, swings blocked by walls, skid/dash/landing input fixes, respawn countdown from the server, facing held through the swing, anti-cheat that allows knockback and dash impulses, winning goal pause, FFA leaver standings, vote locking and deadline, effect-tracking leaks), plus new polish: bots skid, practice sparring switch, slide-jump CHAIN counter, PHOTO FINISH banner, practice K.O.s kept out of the match kill feed.

2026-12-04 to 12-06 (Claude leading, Codex reviewing): wall kick with carried momentum, speed-scaled slam radius, vertical swing aim, goals as small floor rings, a wider 160 x 130 arena, gravity 0.7x, the dusk-circuit look (skyline, floodlights, neon edges), match screens (VS intro, ROUND STATS with awards, K.O. streak calls, GOAL! sweep, winner celebration), session leaderstats, and fixes from two Codex audits (AFK solo vote-back, wall-kick carry on teleport, airborne goals, cooldown resets, motion samples). See `docs/systems/ui.md` and `docs/systems/movement.md`.

## Overnight 2026-12-15 (Claude leading, Codex building; morning report: docs/reports/morning-2026-12-15.md)

- **Match:** 2 Teams is 4v4, first to 5, 18 s fuse. Bots get roles at every kick-off (guard, support, attackers). The bomb carrier has a shield (`docs/systems/match-and-bomb.md`).
- **UI:** smaller vote panel, REWARDS can be clicked away, ROUND STATS in letters (E, G, S, A, P, D, PTS; A = a Bomb Bash that set up a teammate's K.O.), only the red call while knocked out, one goal marker per real goal, PlayStation button names.
- **Progression:** friend boost (+10% match coins per Roblox friend in the server, up to +30%). Equipped hammer skins now show on the hammer, with their own trails and impacts (`docs/systems/hammer-skins.md`).
- **Proposals, nothing built** (`docs/proposals/`): PS5 and mobile, gamepasses, tutorial (built 2026-12-23, differently), abilities, sound list.

## Flat hammer pictures (2026-12-24)

- **The locker shows pictures, not live 3D** (Rowan's request, after Blade Ball's inventory): 22 flat, outlined hammer pictures (`art/scripts/skin_icons.py`, `art/exports/skins/`, ids in `Icons.skins`), near-square tiles in a solid rarity colour, a lock on skins you don't own, and a big picture in the right pane. See `docs/systems/ui.md`.
- **The case reel and results use the same pictures and tiles.** The calendar, the lobby's case stands and the featured stand keep live models.
- **Checked in Studio** on desktop and a simulated iPhone 7: the locker, the reel and the results show no `ViewportFrame` and no script errors. The case results were faked from the server, because a local copy can't save. **Not checked:** a gamepad and a real case opening.
- **Not live yet:** it needs a publish.

## Text font (2026-12-24)

The big display text is Bangers instead of FredokaOne, set once in `Config.DisplayFont`, with sizes raised about 15% to suit its thin strokes and a dark outline on the centre and knocked-out messages. The LIT FUSE badge moved to DenkOne, so it doesn't match SPARK's Bangers. Checked in Studio on desktop and an iPhone 17 Pro.

## Live game and working place

- **Live:** "[RELEASE] Bomb Rush", owned by the group "Bomb Rush!" (universe 3990521596, place 11159473474). Server size 8 since 2026-12-22 (it was 6).
- **Working place, usually open in Studio:** "Untitled Experience" on Rowan's account (universe 10783721585, place 101565483274008). Changes there reach players only when published to the live game.
- **Products and passes** (made in the live game on 2026-12-22, ids in `Config`): 1,000 Coins 99 Robux, 2,750 Coins 249, 7,000 Coins 599, 16,000 Coins 1299, Premium Hammer Case 89, Rink Captain 499; passes 2x Coins 249 and Instant Spin 109. Roblox only sells a game's own products, so buying doesn't work in the working place, where the old set still exists. **Not tested:** a real purchase in the live game. The six products have Roblox's default icon.

## Why new players quit their first match, 2026-12-23 (Claude; Codex reviewed)

- **Why:** the first funnel (9:18 to 11:00 AM, 34 new players) lost most at "First match finished": 14 started one, 4 finished. All 14 had done the tutorial, on the build where hammers could vanish after a respawn.
- **What:** a new funnel, "First match quit": how long they lasted, their K.O.s and deaths, and the score when they left. How to read it: `docs/systems/telemetry.md` ("Why they quit the first match").
- **Open:** `MatchRealPlayers` hasn't shown up in the Creator Hub yet (same file).
- Tested in Studio by kicking a player mid-match. **Not tested:** the Creator Hub itself. **Not published yet.**

## The Rink Captain stand comes alive, 2026-12-23 (Claude; Codex reviewed)

- **Price sign:** shows the Robux icon and 499, inside its pill. Every other message it can show (OWNED, COMING SOON, PRICE UNAVAILABLE...) fits too.
- **Your avatar on it:** hair and hats sit on the head again. Roblox now holds accessories on with a `RigidConstraint` instead of an `AccessoryWeld`, so the old frozen copy left them where the head was when it was copied.
- **It moves:** swings and slams (with the hammer's ice burst) in turn with five creator-made Marketplace emotes, hammer in hand: ice skating, spinning it, air guitar, hyping the crowd, a bow. About 45 s, then again; in between it holds the hammer out to the side so the sign stays readable. No sound. With reduced motion (or shakes off) it only stands there. How: `docs/systems/exclusive-hammers.md` ("The lobby stand").
- Tested in Studio on a PC with four bodies (blocky with layered clothing, two bundle ones, R6, which only stands there), copied while running, and through respawns and leaving its range mid-move. **Not tested:** a real phone; the emotes in the live game (Studio plays them and refuses a stranger's private animation; one that fails is skipped); the live price (the scratch place showed OWNED, so the text was put in by a script). **Not published yet.**

## Flickering corners, and cases to open, 2026-12-23 (Claude; Codex reviewed)

- **Flicker (z-fighting):** every surface of every map was measured in Studio for flush faces of different colours. The ones players can see are now about 0.03 studs apart: the counters round the cases and the Rink Captain, the case lids, crate straps, wall ribs, the Presses' beds and gantry, wall trims, hall corners, floor paint and more. Ten models were repaired and uploaded again (new ids in `Config.Art`); the rest is in `World.luau`. How: `docs/art-direction.md`.
- **Left as they are:** faces nobody can see (undersides, backs inside walls), and hairline ones on the contestants' armour, which have a small gap.
- **Cases:** each case in the lobby shows how many you have to open, in green under its name.
- Tested in Studio on a PC. **Not tested:** a real phone. **Not published yet.**

## Optional tutorial, and three hammers gone, 2026-12-23 (Claude; Codex reviewed)

- **What:** nobody is put in the tutorial any more: people left when they saw it. A new player gets one popup in the lobby, once ever: PLAY TUTORIAL (250 coins for finishing) or SKIP. Skipping, 30 s without an answer, or leaving half way all use it up. Details: `docs/systems/tutorial.md`.
- **Funnels:** the onboarding funnel is now joined, first match started, finished, second match started, for everyone new. The tutorial has its own ("Tutorial"). Start both charts at the publish time below (`docs/systems/telemetry.md`).
- **Ember, Frost and Thunderclap are out of the game.** Their case chances went to the other Rares and Epics. Owners lose them on their next join after this is published, without a refund.
- Tested in Studio: `docs/systems/tutorial.md` ("Checked").
- **Published to the live game on 2026-12-23 at 11:46 AM Pacific** (commit d46cb31, with everything committed since the 9:18 AM publish).

## Leaderboard: five at a time, scroll to 100, 2026-12-23 (Claude; Codex reviewed)

- **What:** each list on the lobby board (K.O.s, wins, level) shows five players and scrolls on its own to the top 100: mouse wheel, swipe, or look at a list and press D-pad up or down. Everyone scrolls their own copy. Details: `docs/systems/ui.md` ("Lobby leaderboard").
- Tested in Studio with made-up lists of 100: wheel on desktop, swipes on an emulated iPhone 17 Pro, D-pad with the Studio stand-in. **Not tested:** a real phone or pad, and a full 100 real players.

## Onboarding funnel, 2026-12-23 (Claude; Codex reviewed)

- **What:** the Creator Hub's onboarding funnel now runs from joining, through the tutorial, to the first match started, the first match finished and a second match started, 14 steps in all. Only new players are in it. Details: `docs/systems/telemetry.md`.
- Tested in Studio by stepping through the real tutorial and matches from a script: a full first session (with a reset mid-tutorial and a match stopped early) and one that ran out of tutorial time. **Not tested:** the Creator Hub itself (Studio's events aren't recorded).
- **Published to the live game on 2026-12-23 at 9:18 AM Pacific** (commit acd7bf7, with the tutorial and standings below). Its 14 steps ended with the 11:46 AM publish above.

## First-join tutorial, 2026-12-23 (Claude; Codex was out of usage, so not reviewed by it)

- **What:** a new player's first minute, in a private lane of locked doors: walk, jump, slide, K.O., parry, dash past, grab the bomb, bash, score. Big arrows, floor chevrons, a glow on the enemy, the real key or button drawn on screen, a star and a cheer per step. When an enemy swings, time stops until the right button is pressed, so the parry can't be missed. About a minute; 170 s at most. Details: `docs/systems/tutorial.md`.
- **Who:** at first every profile never saved before; now only those who say yes to the popup (above). `Config.Tutorial.Force = true` shows it to everyone, for testing. Keep it off when publishing.
- **Not tested:** two learners at once, a real phone, a real new account saving it.

## Standings, and bots that aren't announced, 2026-12-23 (Claude; Codex was out of usage, so not reviewed by it)

- **STANDINGS** replaces Roblox's player list: only during the intermission, no key opens it, Wins / Goals / K.O.s (Blocks is gone from it).
- **Nothing a player reads says who is a bot**: names, level badges, ROUND STATS, REWARDS and the late-join message. What still gives it away is listed in `docs/systems/ui.md` ("Match screens").

## Joining mid-match and real players per match, 2026-12-22 (Claude; Codex reviewed)

- **A player who arrives mid-match takes a bot's place** after about 3 seconds instead of waiting for the next match (`docs/systems/lobby-vote-and-afk.md`).
- **Each match reports its average number of real players** to the Creator Hub (`docs/systems/telemetry.md`), to decide when bots can go. Next step for that, not built: a minimum team size that can be lowered live, 4 to 3 to 2.
- Tested in Studio with one player and a match kept running: 40 joins in a row on Four Presses and both rules (closing seconds, sent out by an admin) on The Foundry, no script errors, never more than 4 a side. **Not tested:** two real accounts, a real phone, the ad before the game, and the Creator Hub event (Studio's aren't recorded).
- Codex ran out of usage before its final report. Its findings so far are fixed (match pay for practice parries, dodging an admin's send-out by rejoining, arriving on a teammate), except one kept on purpose: someone who comes back to a side now full of players joins the other.

## Admin tools, 2026-12-22 (Claude; Codex reviewed twice)

- **`/kick`, `/ban`, `/unban`, `/admin`, `/unadmin`** with a player ID, and an **ADMIN panel** (small button by the lobby menu, seen only by the owner and admins): players, gifts, mute, bots on/off, restart or end the match, announcements, and a log for the owner.
- **`/god`, `/ungod`, `/kill`, `/lock`, `/unlock`** (admins), and announcements to **every server** (owner only), shown on a plate at the top middle. Rules, limits and safety: `docs/systems/admin.md`.
- Tested in Studio as the owner and as an ordinary player, on desktop and an emulated iPhone 13. **Not tested:** two real accounts in a live server (kicking or muting someone, a new admin's panel appearing, removal or an announcement reaching another server, someone joining a locked one) and giving coins or items through the panel (the server code behind it has tests).

## Phones, tablets and consoles, 2026-12-22 (Claude; Codex reviewed)

Tested in Studio's device emulator: Galaxy A06, iPhone 16 Pro, iPad 10, Xbox One, PS5. **No real phone, console or controller has run this build.** Details: `docs/systems/ui.md` ("Phones, tablets and TVs"), `docs/systems/performance.md`.

- **Touch buttons are our own now** (`client/TouchControls`). Before, PARRY was off the bottom of every phone's screen, the ability button covered JUMP, and there were no cooldowns. Each button was pressed and answered by the server.
- **Rounds open facing the arena** on every device (`CameraController.faceAsPlaced`). On touch the camera used to face the wall behind the spawn.
  - Fixed 2026-12-23: that turn could leave the camera on your old body after a respawn, so you seemed to be stuck in the floor (5 of 42 goal resets in Studio, mostly at a low frame rate; 0 of 88 respawns since).
- **Respawns land on a free spawn** (2026-12-23; before, a player knocked out when a goal went in came back at a random one, inside a teammate in 21 of 30 resets). Studio, bots knocked out and swapped at random, with and without lag: 0 of 57. Not reviewed by Codex yet (usage limit).
- **Hammer and armour survive a respawn** (2026-12-23). A new body arrives with stand-in limbs that Roblox swaps for the avatar's own a moment later. We welded the gear to the stand-ins, so players with a bundle body lost all of it on every respawn (a custom head: the helmet), and the first-person hammer vanished about 3 s later, often right at "GO!". Studio, three avatars, K.O.s, goal resets and dashes: all 57 pieces and the hammer on in 12 of 12 checks. The default body never showed it: test respawns with a bundle avatar (`Player.CharacterAppearanceId`). Also fixed: a hammer still thrown when a match ended stayed hidden in first person in the next one. Codex reviewed. Known, minor: joining practice again and again on one body leaves an extra collision listener each time.
- **TVs:** menus, HUD and top bar are bigger and off the screen's edge. Prompts use the connected pad's own names (Triangle, RT). The gamepad highlight can no longer leave an open panel (it landed on AFK).
- **Vibration** on phones and controllers (`client/Haptics`). Not felt by anyone yet.
- **Performance:** script time per frame in a match is down by about 45%, UI instances from 2,815 to 1,286. Bot bodies arrive, come back and leave one at a time (`Config.Match.BodyStagger`): the worst frame at kick-off went from 170-220 ms to 73 ms, at match end from about 240 ms to 41 ms.
- `BR_GearTest` and `BR_ArtShowcase` moved from Workspace to ServerStorage in the published place: display models that every player was downloading.
- **Known:** the log fills with "Several joints ... move a part named 'Head'" (the hammer's head part has the body part's name). Harmless; the fix is renaming that part everywhere.

## Rewards, stats and leaderboard, 2026-12-20 (Claude; Codex review pending, Codex was out of usage)
- Daily reward day 5 is now a free Premium Case (opened from the case stand) instead of 250 coins; the blink day no longer says YOURS TO KEEP.
- The quests panel no longer shows the first-win line. The RUSH LEGENDS board ranks LEVEL instead of goals (`BR_TopLevel_v1`); its footer just says "All-time leaders".
- STATS is now lifetime: level, total XP, matches, wins, goals, Relays, K.O.s, steals, assists, slam K.O.s, blocks and hammers owned. New lifetime fields: matches, steals, assists, slamKos (counted from now on).
- The 2x Coins game pass costs 249 Robux (was 149).

## Exclusive hammer tier, 2026-12-20 (Claude)

- **The seven Legendary and Exclusive hammers were rebuilt (2026-12-21).** New models with moving parts, their own swing styles, trails and slams, and new K.O.s of 1 to 1.5 seconds (Rowan's rule). This replaces the effects in the two hammer-finisher entries below (`ExclusiveFx` and `KoFinishers` are gone). See `docs/systems/exclusive-hammers.md`. Not measured on phones or in a full server of players.
- **Core Breaker, Rink Captain and Victory Lap now sit a visible tier above the Legendaries** (`client/ExclusiveFx`, `Config.HammerSkins.Fx.<id>`, textures from `art/scripts/exclusive_textures.py`). Each has an uploaded textured swing trail with a bright core ribbon, an idle aura (Core Breaker: beating gold core, containment halo, orbiting shell plates; Rink Captain: ice glint, snowflakes; Victory Lap: laurel rotor, glitter) with a mark under the holder's feet, its own slam burst, and a staged K.O. with 3D pieces: **Core Breach** (shell plates cage the hit, the core beats three times and breaches in a gold dome, scorch left behind), **Freeze Frame** (an ice block freezes the hit under two spotlights, cracks and bursts into chunks, snow and confetti, centre ice left behind), **Podium Finish** (a three-step podium, spotlights, a rising trophy, fireworks and ticker tape, a star plaque left behind). The killer alone sees an edge glow and the finisher's name. Core Breaker had no effects before. Legendary effects unchanged.
- Checked in a Studio playtest on a client-side stage: idle, swing trails, slams and each K.O. stage. Not checked: a real match K.O. between players, phones and low-spec devices, many Exclusives on screen at once.

## Hammer K.O. finishers, 2026-12-20 (Codex + Claude)

- **Every Legendary and Exclusive hammer has its own K.O. finisher.** Cloud Nine keeps Codex's storm (`client/SkinFx`). The other five are in `client/KoFinishers`, each with its own uploaded texture sheet (`art/scripts/finisher_textures.py`): Split Orbit eclipse, Kiln Crown furnace and glazed shards, Sky Fold glass canopy that flies off as kites, Rink Captain centre-ice crack with crystals and pink/seafoam confetti, Victory Lap spotlight, laurel wreath and champagne. Tuning: `Config.HammerSkins.Fx.Ko`. Codex's swing trails and contact effects for these hammers came in with the same merge.
- The published place's scripts are patched to this commit; it still has to be saved and published. Checked: each finisher fires in a playtest without errors, and frame by frame in Studio. Not checked: a real match K.O. on another player, phones, low-spec devices.

## Hammer cases, 2026-12-16 (Claude)

- **Hammers now come from cases** in the lobby instead of direct sale (`docs/systems/cases.md`): a Hammer Case (250 coins or earned) and a Premium Case (Robux only, 79 for now, off sale until published). Odds signs, E to open, a 7-second reel that can't be skipped (the Instant Spin pass, 109 Robux, skips it), one case at a time, duplicates pay coins, no pity.
- Checked in Studio: E, the reel, results, OPEN 5, the odds panel, refused cheats. Purchases are tested against a failing data store, not with real Robux.
- **Rowan, before publishing:** put the product on sale, and declare paid random items in the maturity questionnaire.

## Skin effects and rarity tiles, 2026-12-17 (Codex prototypes, Claude integrating)

- **Kiln Crown and Victory Lap have their own effects in game** (`client/SkinFx`, `Config.HammerSkins.Fx`), ported from Codex's prototype (`prototypes/skin_fx/`). Kiln: embers and a pulsing forge glow, sparks on the swing, an ember burst and flash ring on a hit (Legendaries have no K.O. finisher). Victory Lap: orbiting gold stars and glow, a second wavy ribbon and confetti on the swing, a star pop on a slam hit, and confetti cannons, a firework ring and streamers on a K.O. Client only. Skipped when hidden, far away or over budget; scaled down in first person; still under reduced motion.
- **Rarity tiles:** Legendary and Exclusive tiles sweep a sheen and run a light round the border; the equipped card has a white ring and an EQUIPPED pill (`docs/systems/ui.md`).
- **Split Orbit, Sky Fold, Cloud Nine and Rink Captain are in too** (same module, ported from Codex's prototypes in `prototypes/skin_fx/`). Split Orbit: two moons and rings that meet and flash. Sky Fold: turning light shards, a spectrum ribbon, folding paper triangles. Cloud Nine: clouds and drizzle, a lightning crack. Rink Captain (Exclusive): frost and ice glints, skate-blade ribbons, ice shards and confetti; a K.O. adds a shattering ice ring, cannons and a crowd wave. Codex reviewed the port; its findings are fixed. **Not yet checked in Studio** (the Studio connection was down).
- Checked in Studio: the rigs build on world and first-person hammers, the dummy's swings and hits, the locker tiles. Not checked: a full match with many skinned players, phones, low-spec devices, the case reel.

## Hammer rarities, 2026-12-16 (Codex building, Claude reviewing)

- **Rarities:** Common, Rare, Epic, Legendary, Exclusive, each with a colour, a title and 1-5 marks (`Config.HammerSkins.Rarities`). The locker shows a turning 3D model, a rarity title that pops, and each hammer's own model on its card (`docs/systems/ui.md`). From Rowan's reference clip: `docs/references/hammer-rarity-reference.md`.
- **20 new hammers** (`docs/proposals/hammer-catalogue.md`, `art/reports/hammers.md`). All 20 are uploaded; 18 are in the cases. **Rink Captain** (Robux) and **Victory Lap** (Exclusive) models went up 2026-12-19: 124915017290434 and 78993198362988.
- Checked in Studio with the mouse: selecting, buying, equipping, refusals, arena look. Not checked: phones, gamepad, low-end performance, swings seen by other players.

## Rowan's feedback, 2026-12-15

- **Carrier:** shield kept, speed 1.15x (was 1.3x). A broken shield gives 0.2 s of safety (was 0.6 s) and slows the carrier to 0.7x walking speed for 1.2 s; Bomb Bash still works. Not yet playtested. Slide and wall-kick caps are unchanged.
- **Ability retune** (2026-12-22, docs/systems/combat.md): Snare Mine has 3 charges (count on the HUD tile), a 5-stud trigger, a short slow after the root, and is barely visible to enemies. Hammer Throw is faster, reaches 45 studs, breaks the carrier's shield and comes back sooner on a hit. Launch pads throw harder, can be broken, and carry the bomb carrier. Oil trails are twice as wide and no longer speed up a skid. Shorter cooldowns on Rewind and Barricade; Grapple reaches 45. Not yet played by two humans or on touch.
- **Ability pages** (2026-12-22, docs/systems/ui.md): the free ability pick is gone. Pressing an ability opens its own page with a looping diagram, a longer description, its real numbers and a big buy button, and it's obvious when you can't afford it. Gamepad navigation and a purchase that spends real coins are not checked yet.
- **Exposed screen** (2026-12-22, docs/systems/ui.md): when the carrier's shield breaks, their own screen shuts like a camera iris made of the bomb's casing, bursts open, and stays jammed in the corners with the fuse burning down along it (`client/ExposedFx`). Checked in Studio with real bot hits, both cameras, reduced motion; not on phones or a 16:9 or 32:9 screen.
- **Practice no longer skips matches, and name tags for staff** (2026-12-22, docs/systems/lobby-vote-and-afk.md, ui.md): players in the practice room are taken into the next match (AFK on to stay). [OWNER] and [ADMIN] tags show over names in the lobby only. Badges say LVL.
- **Level badges** (2026-12-21, docs/systems/ui.md): levels show beside names, with eight styles that change at levels 10, 25, 50, 100, 250, 500 and 1000. Level-up cases stop after level 5. The free ability at level 10 was removed on 2026-12-22.
- **Lobby v4, the bomb workshop** (2026-12-21, docs/handoff/lobby-v4.md): v3's lines and bays in a bigger room (112 x 72) with
  the bays further apart, a panelled floor, scaffolding round the bomb, a giant hammer and hammer line, rink sticks, dummies,
  racks, bunting and lights. Art `art/scripts/lobby_v4.py`; sizes in `Config.LobbyRoom`. Not checked on a real phone.
- **Lobby v3 "Follow the Fuse"** (2026-12-21, docs/handoff/lobby-v3.md): a plain floor with a coloured line to each bay (cases, leaderboard bomb, captain, practice); one art model plus hall, two lamps, no art shadows. Replaces the rooftop oval in the lobby only.
- **Lobby:** the three vote stands and the sample scoreboard are gone; the ARENA gate stays.
- **Arena floor:** a matte deck-panel material from Blender replaces DiamondPlate (`docs/art-direction.md`).
- **Decided, not built:** the 2x coins pass fills the one normal wallet, so its coins buy abilities too (`docs/proposals/gamepasses.md`).
- **Scrapped for now:** the AFK world.

## Seven new abilities, 2026-12-16

- Rewind, Barricade, Launch Pad, Tether, Oil Slick, Hammer Throw and Snare Mine, in the dash slot and the shop (`docs/systems/combat.md`). Numbers are first guesses; not playtested by people, nor on touch.
- Their icons are uploaded, and the published place's scripts are patched to 850fde3 plus the icon ids, and now the hammers below. The place still has to be saved and published.

## Daily and playtime rewards, 2026-12-16

- **Calendar:** 1,500 coins in the first week, Blink for good on day 2, the Core Breaker hammer (never sold) and 500 coins on day 7. Already-owned items pay coins. **Playtime:** 5/15/30/60 min, 265 coins a day, counted only within 60 s of an accepted action in a match or practice. The free ability pick moved from level 5 to 10. Numbers: `docs/PROGRESSION_COMPARISON.md`.
- Checked in Studio: the idle clock (0 in the lobby, stopped at 60.0 s after the last action), both panels as a new player and as an owner. **Not tested:** a real claim against live DataStores (Studio has no access).
- **When publishing:** restart all servers. An older server drops items and milestones it doesn't know when it saves.
- **Core Breaker** has its own model (by Codex in Blender, `art/reports/core-breaker.md`, asset 113749389467344). Checked in Studio: both cameras, live equip swaps, trails, hidden while carrying. The wiring was not reviewed by Codex (usage limit that night).

## Ability sounds, 2026-12-17

- 20 of Rowan's ElevenLabs takes for Rewind, Barricade, Launch pad, Tether, Oil slick, Hammer throw and Snare mine replace the borrowed sounds in `client/AbilityFx` (IDs and volumes: `assets/sfx/ability-ids.md`). Tether hums on a loop while the chain holds; each oil-trail puddle plays a different slice of the drips; `throwEnd` now carries `wall` so a wall hit gets its own clank. Tether miss, throw wind-up and the mine's arming tick keep their old sounds on purpose.
- Checked in Studio: all 20 load at the right lengths, and every ability cue fired at the local player played with no script errors; the tether loop stops with the chain. Volumes were set without listening; moderation was still reviewing the assets at upload. Codex reviewed the diff (two low findings, both fixed).
- **Not tested:** the abilities used in a real match, or heard by a second player.

## Shield break and sounds, 2026-12-15

- **Shield** (by Codex, two rounds; briefs `shield-break-codex.md` and `-2.md`): four armour clamps frame the carrier, tear off when the shield breaks, and leave an EXPOSED state on the body and HUD. Visual only.
- **Sounds**: 22 of Rowan's ElevenLabs takes are wired in (`docs/systems/ui.md`). Volumes were set without listening; Rowan judges them. Roblox moderation was still reviewing them at upload.
- Checked in Studio: a full bot match (21 shield breaks by real hits, buzzer then Win, quest and level-up sounds), and in practice the three abilities and claim sounds. No script errors.
- **Not tested:** the Purchase sound on a real purchase, the shield visuals on phones or with reduced motion on, and any of it with several players.

## Four Presses, 2026-12-15 (built by Codex, xhigh; `docs/reports/four-presses-codex.md`)

- Second 2 Teams map: four raised press decks with ramps, Blender art, its own bot navigation. Rotates with Foundry (`Config.Modes.Team2.maps`; pin one with `Config.ForceMap`).
- Claude's Studio tests: 13 full bot matches. No bot stuck for long, no bomb buried, no false drops, no errors. By hand (scripted keys): slides over ramps, and a carry over a deck, off its side and into the goal; a K.O. on a ramp leaves the bomb on the surface.
- Found and fixed: flank detours walked down the centre and almost never triggered (now 26% of carries leave the centre); the third-person camera looked straight down with your back to a press.
- With even numbers (3 bots a side plus an idle player) goals went to the side without the idle player, whichever it was: no sign that the map favours a colour.
- **Not tested:** several real players, latency, phones, frame rate on weak devices, 4v4 with people.

## Evening sprint 2026-12-12 (brief: docs/briefs/evening-sprint-2026-12-12.md)
All nine parts committed on `fix/playtest-parry-and-queue`; progress log in `art/reports/PROGRESS.md`.
- **Indoors** (Hall.luau, art/scripts/halls.py): Blender halls round all four venues; invisible collision walls/roof outside the play space, code-built fallback shell. **Lighting** (Config.Lighting): neutral overhead key, cool ambient, light haze; SpotLights on the lobby/practice lamp rigs.
- **Low-end** (client/Performance.luau): the scene measured light (~2.9k instances, worst view ~122k tris / 183 draw calls); low spec turns off lights, bloom and haze and thins particles at graphics quality <= 3 or sustained fps < 40.
- **Controllers** (client/Controls.luau): device-aware hints (PreferredInput), Y menu with selection navigation, B back, D-pad vote, practice prompt on L1. Still on ContextActionService (works with gamepads); the Input Action System migration needs `Workspace.PlayerScriptsUseInputActionSystem` set by hand.
- **Carrier**: head marker removed; team-coloured highlight with a flickering gold rim and electric arcs.
- **Gear** (Gear.luau): gear v3 armour on every combatant, fitted per R15 part.
- **Bots**: rate-limited steering with sway and hesitation (turn-rate p50 0 -> 20 deg/s, p99 1600 -> 401, snap turns 2.3% -> 0.2%).
- **Leaderboard** (PlayerStats.luau, Rules/LifetimeRules): lifetime K.O.s, wins, goals and (since 2026-12-14) blocks for real players in DataStores; RUSH LEGENDS board (K.O.s, wins, goals) from OrderedDataStores, read every 5 minutes with this server's own players shown live over it; offline fallback. Since 2026-12-13 the board sits on Codex's "Split Wing" leaderboard kit (picked by Rowan; header reads ALL-TIME; 0.85 scale at the lobby's +X wall, export art/leaderboard/integration/export_board.py, asset 94082818021619), with K.O.s / WINS / LEVEL columns on its screen (level replaced goals on 2026-12-20; each list scrolls to 100 since 2026-12-23). The top three by wins stand on its podiums as their own avatars, with name and wins on a plaque in front (Config.Lifetime.Podiums).
- **Left menu, coin shop and 2x Coins pass** (2026-12-15, by Codex; briefs `left-rail-codex.md` and `coin-pass-codex.md`): separate level and coin plates, ABILITIES, LOCKER (skins only), QUESTS, PRACTICE and AFK pads; four developer products and the pass (ids in `Config.Progress`). Published and put on sale 2026-12-15; Rowan confirmed purchases work.
- **Progression MVP part 1** (2026-12-13; docs/PROGRESSION_COMPARISON.md): levels, coins, per-match payout with caps, first win of the day x2, three daily quests with a reroll, the Relay assist credit, a LOCKER on the lobby menu (abilities, skins, quests), the level-5 free ability pick (the daily free ability trial was removed 2026-12-18). Saved per player in BR_Progress_v1 with a token-checked session lock (Rules/ProgressRules, Rules/RelayRules, server/Progress, client/ProgressUi). Abilities in the dash slot: Blink, Grapple, Shockwave (Config.Abilities; bots keep Dash). Verified in Studio with a scripted match (pops, payout, Relay, level-up). Not yet: a real live-DataStore test, ability balance playtests, streaks, cases, season pass, Robux products.
- **Playtest (part 7)**: two full Team2 matches (54 s, 35 s; 4 and 3 goals; 12 and 10 K.O.s) with no client or server errors or warnings. Weaknesses found and fixed during the sprint (each in its part's commit): duplicate Blender object names broke lamp glow; the stats board claimed "All-time" while offline and retried an impossible DataStore; gamepad Y/B conflicted with onboarding; the carrier rim stuck after a drop; armour collided in the ragdoll; a turn-limited bot could orbit a goal ring.
- **Unverified**: real gamepad and touch play (the MCP cannot emulate them); DataStores against a live server (Studio has no API access here); first-person gauntlets (added 2026-12-13, fitted by eye; swing and slam poses not checked frame by frame); bot movement against real player data (none recorded yet: the Telemetry samples can be used once people play); deep-flexion clipping of the armour on non-blocky avatars.
- **For Rowan**: enable Studio API access (Game Settings > Security) or test lifetime stats in a published server; try a controller; save the place (it holds every change, unsaved); publish.

## Known issues and untested areas

- Needs real players: multi-player voting (ties, early lock, over the cap), 4 Teams balance, AFK timings, combat feel at ~200 ms latency, whether Bomb Bash (0.6 s stun, ~14 studs knockback, not yet tested by hand) makes carriers too hard to stop, and whether the 0.3 s wind-up reads as fair at real latency (bots react with perfect information).
- Not seen live: the AFK countdown freezing during a goal pause.
- Untested input/devices: gamepad navigation of the vote buttons; real phones, consoles and controllers (emulated only, 2026-12-22).
- Sounds were chosen by description (can't be listened to by the agents); the user should judge them.
- Anti-cheat only drops the bomb and logs; no kick or server correction. Carrier teleports into a goal are blocked (per-frame check).
- Untested in play (needs 2+ humans): team backfill when a player leaves, and the guard that ends a match if the last human leaves while bots are being built.
- Practice room tested in Studio by script (joining, dummy K.O. and respawn, pickup, goal and bomb return, exit, practice surviving a vote cycle). Not checked by eye: the look of the portals and room.
- Skid prototype (`docs/systems/movement.md`) was tested in Studio by script and simulated keys only; nobody has played it by hand. Check feel, the slide pose (and how it looks on other players), and touch steering. Bots skid (Studio bot match: skid cues fire, no leftover skid state).
- Visual pass (`docs/art-direction.md`: Orange vs Blue, scrap-tech arena, palette UI) was checked by script only (geometry, collision, colours, orientations); nobody has looked at it yet. Judge the floor tint (team colour 70% towards gunmetal), lighting and bloom by eye.
- Checked by script only, not by eye or hand: the sparring switch, the PHOTO FINISH banner, the winning-goal pause (unit-tested), the CHAIN counter, and the impulse-aware anti-cheat under real latency.
- Not checked by hand: the new match screens on phones, how the dusk lighting reads to people, the wall kick and vertical aim with a real mouse.
- Studio's open place (`BombRush.rbxl`, untracked) must be synced by hand (`tools/studio_sync.*`) and saved by the user.

## Observations for the next decision

- Pace with lethal combat (bot-only matches): 2 Teams 26-101 s of live play to 3 goals, FFA ~40 s, 4 Teams ~85 s, all well under the 3:00 clock. If rounds feel too short with people, raise `Config.Match.GoalsToWin` rather than slowing combat.
- Parry and kill numbers were tuned against bots (perfect information, fixed reaction times); see `docs/systems/combat.md` for the data and the reasoning behind each value.

## Next steps

In progress: the combat and movement overhaul experiment in `docs/proposals/combat-movement-overhaul.md`. Step 0, telemetry, is done (`docs/systems/telemetry.md`). Pass A (combat retune and feedback) is in, checked by script and bot matches in Studio; the baseline playtest was skipped at the user's choice. Pass B (slide-jump) is in too, built by Claude Code and Codex together (`docs/AI_TEAM.md`, `docs/handoff/slide-jump.md`) and checked by script with keyboard input in Studio. The hammer is now held in both hands with a smoother overhead swing, and knocked-out bodies ragdoll (fling and fall). Next: Playtest B with 4-6 humans (the full experiment), comparing telemetry and the survey with earlier builds. Other candidate work, only when the user asks:
- Run a multi-player playtest (Studio "Start" with 2-4 clients) for the vote and team modes.
- Act on playtest feedback (tuning lives in `Config.luau`).
