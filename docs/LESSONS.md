# Lessons from Bomb Rush, for the next game

Written 2026-12-27. Sources: git history, `docs/`, the Creator Hub and Ads Manager numbers, and Rowan's feedback. Lines marked *(judgment)* are opinion; the rest was measured or happened.

## The result

| Step | Number | Reading |
|---|---|---|
| Ad seen to click | 78,577 to 1,565 (2%) | Fine *(judgment)* |
| Click to play | 356 (23%) | Bad: 77% never got in |
| Time per ad play | 8.7 h / 356 = about 1.5 min | Half the 3-minute match clock (Roblox's playtime can lag 48 hours) |
| First session, 23 Dec | 34 joined, 14 started a match, 4 finished | Most left before or during match one (under two hours of data) |
| Next-day return | 1% of about 75 players a day | Roughly one person |
| Cost | $38.49, $0.11 a play | A cheap lesson |

**Still unknown:** whether the core loop is fun. The planned test (10 matches, 8+ real people, no coaching) was written on day 1, and there is no record of it being run.

## The five that matter most

1. **Test with people before polishing.** 398 commits in 28 days; the first real-player data came on day 26. Roughly half the commits were art, UI, skins and shop.
2. **The first three minutes are the game.** The tutorial, quit tracking and mid-match joining were all built within about a day of launch. Build them first.
3. **Pick a game that is fun with one real player online.** 4v4 with nobody on means you and 7 bots. The day-1 research named this risk ("team games bleed players at low CCU") and we built it anyway.
4. **"Not tested" is a blocker, not a footnote.** Real phones, controllers and two humans stayed on that list from the first week to launch.
5. **Don't buy ads for a build you haven't checked live.** In our first live build, anyone with a bundle avatar lost their hammer after a respawn.

## Gates for the next game *(cutoffs are judgment)*

1. **Week 1:** one mode, one map, grey boxes, working on a real phone. No shop, skins or lobby art.
2. **Play it with 8+ people, 10 matches, silent.** Continue only if they ask for another match. One round of tuning if not, then drop it.
3. **Before any ad:** join the live game on a new account, on a phone and a PC. Finish a match, leave, rejoin, check the save, make one real purchase.
4. **Spend $10.** Continue if ad plays average 3+ minutes and next-day return is 5%+ (about 20% is good). Wait for 50 to 100 new players before judging.
5. **Only then** build cosmetics, cases, a fancy lobby and more thumbnails.

## First session

- **Never force a tutorial.** Rowan saw people leave when it came up. A one-time popup with a reward (250 coins) and SKIP replaced it; we never measured whether that helped.
- **Teach by freezing time** until the right button is pressed, with the real key drawn on screen.
- **Make match one easier.** We went from a tutorial you couldn't fail to one-hit kills and bots of random skill. Use weak bots and a shorter match for new players (suggested, never built).
- **Let people join a running match.** Newcomers used to wait up to 3 minutes; now they replace a bot in about 3 seconds.
- **Pay something early.** Our coins and XP came only at the end, which most never reached *(judgment)*.

## Combat and movement

Judged by Rowan and bot matches, never by a group of players.

- **If the first to attack loses, everyone waits.** A slow swing plus a strong parry was boring. Attacks that lunge out of a slide or dash tied movement to combat.
- **Give the objective carrier its own move.** Slower and unable to fight felt like a punishment, so we added Bomb Bash.
- **Every defence needs a cost.** Free parries got spammed. A missed parry now locks you out for 0.4 s and slows you.
- **Reaction limits:** 0.35 s wind-ups can be parried; 0.15 s ones can only be guessed. Keep a parry stun (ours is 0.5 s) under reaction plus wind-up, or the counter is a guaranteed kill.
- **Buffer early presses** (0.25 s on the client, 0.15 s on the server). Silently dropped presses felt like a broken button.
- **Add depth without new buttons:** slide-jump, wall kick and slam all reuse jump and swing.
- **Cheap K.O. punch:** a few frozen frames, a shake, a flash and one strong sound. Keep kill effects under 1.5 s, with no text.

## Bots

- Give them human limits from the start: 0.17 to 0.6 s reactions, aim error, lapses and bad guesses. Perfect bots feel like a wall.
- Bot matches find crashes, stuck spots and match length. They can't tell you what is fun or fair.
- Deal out roles (guard, support, attackers), or they all chase the ball.

## Look, UI and sound

- **Lock the style before building screens.** We made seven HUDs and several lobbies. What stuck was: icons first, then one UI kit copied from the icons, then every screen.
- **Choose from real in-game screenshots, side by side.** References set the quality bar; close copies were rejected twice.
- **Lobby:** an open floor with one colour per destination. Too much clutter confused, too little looked bland. Menus must not cover what players walk up to.
- **Skins need their own silhouette and moving parts,** not recolours. The top tier must visibly beat the one below. Item grids use flat outlined pictures, not live 3D.
- **One colour, one meaning.** Red is danger only; team colours never appear on generic effects.
- **Players hear only their own actions** plus match-wide events. Repeated sounds must be very quiet (the slide ended at 0.015).
- **Thumbnails:** blocky avatars, thick ink, one huge prop, no words, readable as a small square. Smooth "clay" avatars read as AI. We never recorded results per image, so no style is proven. Keep 2 to 5 active: Roblox favours the ones that lead to real play, not just clicks.

## Phones, consoles and speed

- **Test touch in week 1.** On day 25, PARRY was off the bottom of every phone screen and an ability covered JUMP. Don't use ContextActionService's own buttons.
- **Don't read `AbsoluteSize` every frame.** It cost 1.2 ms; caching cut it to 0.2 ms.
- **Spawn characters one at a time.** The worst kick-off freeze fell from about 200 ms to 73 ms.
- **Build only the UI you show.** UI objects went from 2,815 to 1,286.
- **Looks must not depend on bloom.** Large white Neon areas flashed as Roblox changed graphics quality.

## Roblox traps

- **Limbs are swapped just after `CharacterAdded`** on bundle avatars, so attached gear falls off. Studio's default avatar hides it: also test `CharacterAppearanceId` 80254 and 261.
- **Joints are `AnimationConstraint`s now.** Write `Transform` in `PreSimulation`; `C0` is read-only.
- **Dead bodies:** the default `Health` script can heal them, so keep your own knocked-out flag. If the server owns a ragdoll, call `LoadCharacter` yourself.
- **The server sees fast players late** (13 studs behind just after a dash). Resolve lunges along the planned path, not the position the server sees.
- **New `Sound` objects start 15 to 300 ms late.** Keep ready copies.
- **Flush faces flicker.** Leave 0.03 studs between them.
- **FBX imports arrived 100x too big, grey and plastic.** Fix scale, colour and material from part names in code.
- **Studio can't prove saves, purchases or analytics.** Check those in the live game.

## Money and launch

- **Create the live game under its final owner on day 1.** Products belong to one game and cross-game sales ended on 2026-05-30, so ours had to be remade the night before the planned ads. Check that custom sounds are allowed there too.
- **New games are 16+ only.** Opening to younger players needs ID verification, 2-step, a content rating, a fee or two months of Plus or Premium, and 100 plays by highly engaged players within 60 days ([rules](https://create.roblox.com/docs/production/publishing/kids-and-select)). Plan for a 16+ first audience; some of the 77% who never got in may have been too young (unconfirmed).
- **Cases bought with Robux, or with coins sold for Robux, are paid random items.** Show the odds, check `PolicyService`, declare them in the questionnaire.
- **Save a purchase before confirming it to Roblox,** and store the purchase ID so it can't pay twice.
- **The shop can wait.** Coin packs, passes, cases and a 499 Robux hammer were live; the 26 Dec dashboard showed 0 Robux that day.
- **Run ads in a few busy hours, not all day,** so players meet each other *(judgment)*. Choose the campaign goal carefully, since it can't be changed later: there are ones for longer plays and for qualifying for the under-16 audience ([Ads Manager](https://create.roblox.com/docs/production/promotion/ads-manager)).

## Analytics

- **Ship these on day 1:** joined, match started, match finished, second match, plus time, deaths and score when someone quits.
- **Never renumber live funnel steps.** Roblox files by number, so old and new data mix. Add steps at the end.
- **A next match that starts by itself isn't proof of fun.** Count players who choose to play again.

## Working with Claude and Codex

- **Keep:** pure rules with tests outside Studio, every number in one `Config`, the server deciding everything, and a second AI reviewing gameplay code (it kept finding real bugs).
- **AI makes polish cheap, so scope grows by itself.** Before each feature ask: does this help a new player finish match one?
- **Ask for brutal honesty, then act on it.** "Playtest before adding more" was the advice on 3, 15 and 23 December.
- **Two AI versions are worth it for looks only** *(judgment)*. Pick one and delete the other.
- **One session per checkout,** or use worktrees. One commit dropped another session's notes.
- **Try an unattended run before leaving.** Several overnight jobs sat waiting for an approval.
- **Keep API keys in environment variables,** never in chat: chats are saved as plain text.

## Reuse in the next game

- **Server:** `Net` (remotes), `Progress` with `ProgressRules` (saves, receipts, quests), `Telemetry`, `Admin`, `LateJoinRules`, `SpawnRules`.
- **Client:** `TouchControls`, `Screen` (TV and phone sizes), `Controls`, the sound pool in `Fx`, `Performance`, `CoreKit`.
- **Tools:** `tools/playtest/`, `tools/studio_patch.py`, `tools/elevenlabs_sfx.py`, and the `blender-prop-modeling` and `roblox-thumbnails` skills.
- **Fallback idea:** Trap Rally, in [research-report.md](research-report.md). Test one-tap placement on a phone first.
