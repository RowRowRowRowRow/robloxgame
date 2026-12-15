# Overnight brief, 2026-12-14 (Claude leads; Codex gpt-6.3-astra, medium)

Rowan's checklist, word for word:

> gamepasses (double coins, and more?), friend boost when friends in the server, afk world (premium players get more, sends you to a diff
> server), optimize for ps5 and mobile, reduce size of the voting screen, declutter the lobby, tutorial? (maybe optional, and give a reward.
> pops up for first time players.), change to 4v4, first to 5, increased bomb fuse, bomb holder buff (maybe a shield? like they can get hit
> twice), map floor change, click to skip the aftermatch thing where you get coins and xp, changed bot movement (some bots stay back at the
> start of the round who defend, while others attack/support), change after-match stats to E (eliminations), G (goals), etc. picking up the
> bomb shows more than one waypoint (bug), only the red text shows when you die, actual structures and objects in the map, not just a flat
> map (make a NEW map and rotate between the two), adjust abilities (some abilities are not worth), make skins, vfx for hammers. sfx needed:

He's asleep: nobody can answer questions. Small things get built. Major or nuanced things get research and ideas only, no game changes.

**Claude builds (don't touch):** 4v4, first to 5, longer fuse, carrier shield, bot roles, the waypoint and death-text bugs.
Claude edits `Match.luau`, `Combat.luau`, `Bots.luau`, `World.luau`, `Hud.luau`, `BombRules`, `BotRules`, and the Match, Modes, Bomb and Bots parts of Config.

## Rules for every Codex job
Read CLAUDE.md and docs/AI_TEAM.md first. Work only in your worktree. No git commands that write, no Studio, no uploads, no purchases.
Change only the files your job names. Don't edit `build/`. CRLF, tunables in Config, pure logic in Rules with tests, colours from Config.Palette.
Tools: `export PATH="$HOME/.rokit/bin:$PATH"`, then `lune run tests/run`, `selene src`, `rojo build -o "$TMPDIR/check.rbxl"`.
Finish with a short report: files, decisions, check output, anything unverified. Never claim something was seen in Studio.

## Job A: lobby and after-match UI, friend boost (build)
Files: VoteCore, VoteUi, ProgressUi, RoundStats, Progress.luau, ProgressRules, StatsRules, `Config.Progress`, tests, docs/systems/ui.md.
1. **Smaller vote panel:** about 60% of today's area, for one mode or three. Keep the countdown, votes, your pick, the gamepad hints and 44 px touch
   targets. It must fit 844x390, 914x421 and 1920x1080.
2. **Skip the rewards panel:** one click or tap on the REWARDS panel finishes the count-up at once (final totals, XP bar, level-up), the next closes it. Also a gamepad
   button that doesn't clash with the menu or vote. A small "Click to skip" / "Click to close" hint that follows the input device. It must never block
   the mouse elsewhere, and it must work when the player is in first person with a locked mouse (look at how the vote frees the cursor).
   No leaks or double rewards when it's skipped mid-animation: this is display only.
3. **ROUND STATS headers:** letters instead of icons: E (eliminations), G (goals), S (steals), P (parries), and PTS. Put E before G. Add D (deaths) if it fits;
   rows already carry `deaths`. A one-line key under the table explains the letters.
4. **Friend boost:** +10% match coins for each Roblox friend in the server, up to +30%, coins only, as its own payout line ("Friend boost +20%").
   Server-decided with `Player:IsFriendsWithAsync`, cached, refreshed on join and leave, errors count as no friend, never yielding the match loop. Snapshot the count at match end.
   Works with pending payouts and the first-win bonus; say which order you apply them in. Show the current boost in the lobby badge only if it's tidy. Tests.

## Job B: hammer skins and hammer VFX (build)
The shop already sells Ember, Frost and Thunderclap (`Config.Progress.Items`), but equipping one changes nothing on the hammer.
Files: HammerModel, SwingAnim, ViewModel, a new client/HammerFx.luau, Fx.luau (only the swing trail, slam impact and K.O. hooks), Performance.luau, the hammer-styling parts of
Combatant.luau, a new `Config.HammerSkins`, tests, a new docs/systems/hammer-skins.md.
1. The equipped skin shows on the third-person hammer (everyone sees it) and the first-person one. The server sets it as an attribute; clients draw it.
   The team must stay readable: keep the team colour on at least the accent strips. Works with the uploaded art hammer and the code-built one.
2. Per skin: head and seam look, a swing trail, an impact burst and a K.O. accent, matching the shop blurbs. Classic gets a modest improvement too.
   Use built-in particles, beams, trails and lights only: no new asset IDs.
3. Follow docs/research/vfx-research-codex.md: confirmed results only for impact effects, danger red stays reserved, cap every Emit, low spec thins it, warnings stay readable.
4. No gameplay change: timing, reach and telegraphs stay identical. Clean up on death, carry, respawn and leaving a match.

## Job C: maps, floor, lobby and performance (research, no game changes)
Write only under docs/proposals/ and art/proposals/. Read the code, the art docs and the existing renders. Use the web for Roblox facts and cite the pages.
1. `docs/proposals/map-2-and-rotation.md`: three distinct layouts with real structures (cover, height, lanes, flanks) for 4v4 in this ruleset: 18-stud hammer, slam, wall kick, slide,
   grapple, 23.4 studs/s carrier, floor-ring goals. Dimensioned top-down drawings as PNGs in art/proposals/. Compare them, recommend one, and give a greybox build plan.
   Say exactly what breaks today on a non-flat map: bots walk straight, arenaRayParams, clamps, slam floor rays, camera, anti-cheat. Then how rotation fits Match, Vote and Config.
2. `docs/proposals/arena-floor.md`: three floor looks for the current pitch, each as a top-down PNG with palette values, what it fixes, and the cost. Recommend one.
3. `docs/proposals/lobby-declutter.md`: inventory what's in the lobby (code and `Config.Art.Lobby`), then keep / move / remove with reasons, and a before/after plan PNG.
   Rowan chose this lobby himself, so cut clutter and keep its identity.
4. `docs/proposals/ps5-and-mobile.md`: what the code does now, ranked risks with file:line, measurable targets, a test plan, and small safe fixes first. Include console requirements
   and gamepad / TV-distance UI gaps.

## Job D: economy, AFK world, tutorial, abilities, sound (research, no game changes)
Write only under docs/proposals/. Use the web for Roblox facts (policies, APIs, limits) and cite the pages. Separate facts from suggestions. The audience is young: no pay-to-win, no pressure.
1. `docs/proposals/gamepasses.md`: 2x coins and a short list of other fair passes, suggested Robux prices with reasoning, how each stacks with friend boost and first win, the server
   code needed (ownership checks, purchase during play, receipts), and what Rowan has to do by hand.
2. `docs/proposals/afk-world.md`: a separate place players are teleported to, Premium players earn more. Check current Roblox rules on AFK rewards, Premium benefits and the idle kick
   first and say plainly what is allowed. Earn rates against match pay so AFK never beats playing, teleport and data-lock design (the profile has a session lock), and a cheaper alternative.
3. `docs/proposals/tutorial.md`: optional, first-time popup, a reward once. A step list under 90 seconds that reuses the Practice room, skip rules, saved flag, all input devices.
4. `docs/proposals/abilities.md`: compare Dash, Blink, Grapple and Shockwave with numbers from the code (distance, time, cooldown, K.O. refresh, invulnerability). Say which aren't worth
   it and why. Exact proposed Config values, each with a test. No edits to Config.
5. `docs/proposals/sfx-needed.md`: every event with no sound or a shared one, checked against `Config.Sounds` and its call sites. Priority, length, description, and a generation prompt each.
