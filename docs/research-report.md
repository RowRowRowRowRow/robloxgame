# Finding the Next Blade Ball — Research & Design Report
Date: 2026-11-28. No code has been written. Implementation waits for your approval.

## 0. How this was researched

### Agents
| Agent | Role | Output file (same folder) |
|---|---|---|
| 1 | Game discovery | agent1_discovery.md |
| 2a–2e | Roblox market research, five groups | agent2a…2e_market.md |
| 2f | Skeptical re-check of the survivors | agent2f_verify.md |
| 3 | Game design analyst | agent3_design.md |
| 4 | Technical feasibility | agent4_tech.md |
| 5 | Critical evaluator | agent5_critic.md |

### Coverage
- 92 concepts were investigated: 48 seed concepts plus 44 from discovery.
- 70 were market-checked against the 5,000 CCU threshold.
- 26 survivors were re-checked to try to disprove them.

### Limits on the player-count data
- **No direct page reads.** This environment's network policy blocks roblox.com and the CCU trackers, so no page could be read directly.
- **Where the numbers come from.** Every CCU figure is from a tracker page as it appeared in a web-search result on 2026-11-28. Trackers used: Rolimons, RoWatcher, Rotrends, Bloxodes. The tracker's own capture date is usually unknown. That makes "current CCU" mostly stale or Unknown, while peaks are more reliable.
- **Known tracker biases.**
  - RoWatcher only records from about late 2025, so it understates older peaks.
  - Rotrends is deprecated, so its figures are final snapshots.
  - Trackers sometimes disagree by 2–3×. Where they conflicted, the higher figure was used, which makes the threshold stricter.
- **IDs.** Some IDs below come from tracker URLs and may be universe IDs rather than place IDs.

### Getting live numbers
A personal environment named **"Roblox market research"** now exists. It allows only the Roblox and tracker hosts. A session started there could read live CCU directly, which would firm up the numbers before you commit.

### Excluded: concepts that already reached 5,000+ CCU on Roblox
| Concept | Roblox game that already did it | Peak CCU |
|---|---|---|
| Liar's Bar | Liar's Club / Liar's Table | 7.8K |
| Buckshot Roulette | BUCKSHOT | 7.3K |
| Word Bomb | Word Bomb | 10.9K |
| Skribbl-style drawing | Speed Draw | 40K |
| Spyfall | Who's Lying? | 9.6K |
| Prop Hunt | Hide and Sneak | 25K |
| PEAK | CLIFF / RISE | ~7K |
| Mario Party | Epic Minigames | 32K |
| Lúcioball | Turbo Soccer / Blue Lock: Rivals | 38K / 246K |
| TTT | Murder Mystery 2 | 1M+ |
| Deathrun | Deathrun | 9.9K |
| Yeti Hunter, Saxton Hale (1 vs many) | Forsaken | 100K+ |
| Snowball Offensive, Dodgebolt, Knockout City | Prison Dodgeball | 13K |
| Block Party | Color Block | 34.5K |
| Build Battle | Build Battle! | 23.9K |
| SkyWars | SKYWARS | 13.4K |
| Jump Club | Jump-rope clones | 19.3K |
| Hole in the Wall | Hole in the Wall | 7.8K |
| Slither | Snake Simulator | 5.7K |
| Paper.io | Paper Simulator | 5.6K |
| Agar.io / Hole.io | Be a Hole | 8K |
| Party mini golf | Super Golf! | 31K |
| Chained Together | Direct clone | 14K |
| ROUNDS | OVERKILL | 9–12K |
| Bonk.io | Knockout! | Large |
| Lethal League | Blade Ball / Death Ball | — |
| Diep.io | Tank Game! | 52.6K |
| TNT Tag | Pass or Explode | 10.8K |
| Keep Talking and Nobody Explodes | BOMBANANA! | 7K |
| Bridge Race | Bridge Battles! | 23.5K |
| How to Fish | Clones | 18K |
| Gang Beasts | Slap Battles / Ragdoll Engine (similar, not identical) | — |
| Getting Over It | Tower of Hell (similar, not identical) | — |
| Battle Box | RIVALS (similar, not identical) | — |

### Rejected for Roblox's audience, even though they pass the threshold
| Concept | Why it doesn't work on Roblox |
|---|---|
| Mage Arena, Spaceteam | Since Jan 2026, chat and voice need an age check, and voice needs verification. A public lobby can't count on either. |
| Fibbage, GeoGuessr | They rely on reading and knowledge. The mandatory text filter turns typed answers into "####". |
| Nidhogg, The Bridge | 1v1 timing games: latency hurts them, and they leave most of a server idle. |
| Gmod Flood | Physics exploits and the largest scope of any candidate. |
| Tetris 99 | Trademark risk, and it's a solo puzzle UI. |
| Worms | Turn-based waiting, plus destructible 2D terrain. |

### Two findings that frame everything
1. **Blade Ball's mechanic was not new on Roblox.** DEFLECT shipped lock-on deflect dodgeball in September 2022, about nine months before Blade Ball (June 2023), and never broke out. Naavik credits Blade Ball's rise to execution: polish, roughly weekly updates, an early TikTok spike that the Roblox algorithm then amplified, a Discord of over 500K, and ability spins. An untapped mechanic lowers risk; on its own it does not make a hit.
2. **Breakouts get cloned within about 3 weeks.** Roblox clones of Meccha Chameleon passed the Steam original in about 3 weeks, reaching roughly 50K and 37K CCU. How to Fish clones hit 18K within weeks of the Steam launch. Being first buys weeks. After that, update speed and community decide who keeps the audience.

## 1. The 15 most promising concepts
Scoring weights: Fun 20%, Market 20%, Replay 12%, Social 12%, Content 10%, Feasibility 10%, Accessibility 8%, Expansion 8%. The final scores come from the Critical Evaluator, which overrode the other agents where it disagreed. All CCU figures are 2026-11-28 search-snippet observations.

| # | Proposed name | Original & source of mechanic | Original gameplay | Roblox translation | Why players enjoy it | Roblox competitors (ids) | Verified Roblox CCU | Passes 5K? | Score /100 | Difficulty |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | **Trap Rally** | Ultimate Chicken Horse (Clever Endeavour, Steam) | Each round every player places one trap or platform on a course, then all race. You score only if you finish and some others don't. | 3D obby course; top-down snap-grid placement in a ~15s build phase; 90s race; collectible trap pieces | Players make the content; betraying friends; never the same round twice | The Ultimate Robloxian (8304017433); Party Chaos (86832525327994); 3+ small clones (97282163258832, 104357942444684, 139527016733592) | Party Chaos peak 1.9K (Rolimons, 2025-12-22). The Ultimate Robloxian: steady ~470–770 (stale Bloxodes), peak Unknown | PASS (tried; best attempt ~1.9K) | 68.2 | Hard |
| 2 | **Bomb Rush** | Halo "Grifball" (Rooster Teeth community gametype → official in Halo: Reach) | Two teams of hammer-wielders; grab the bomb in the centre and carry it into the enemy goal | Hammers, a centre bomb, a fuse that burns while carried, a Blade-Ball-style timed parry, abilities | One glowing object everyone watches; big hammer hits; clutch goal runs | None found in ~9 searches. Adjacent: Super Striker League (soccer with bombs), Hammer Battles (115243667587017), Pass or Explode (tag) | n/a: no same-mechanic game found | PASS (absence, med confidence) | 67.6 (hybrid 70.6) | Medium |
| 3 | **Outbreak Escape** | Counter-Strike "Zombie Escape" community mode | Humans run a scripted map with timed set pieces toward an escape vehicle; zombies infect anyone they touch | Round-based escape maps; late joiners spawn as zombies; 16–30 players | Infection balances teams by itself; cinematic last-second escapes | Zombie Tag chapter mode (4638503280 / 10325203255); Escape Zombies. Infection core: Infectious Smile (2157872230) | Zombie Tag peak 3K (RoWatcher). Escape Zombies 341. Infectious Smile (infection, not escape) ~15.6K (Rotrends) | PASS for the escape format; the infection core is proven | 65.6 | Medium |
| 4 | **Viral Footage** | Content Warning (Landfall, Steam app 2881650) | A co-op squad films spooky things in a haunted site; the footage earns views and money | Squads film creatures; clips play on a lobby "ViewTube" screen to the whole server | "Your failure is the content"; a TikTok-native hook | A self-described CW-inspired place (17121106661): title and CCU Unknown | Unknown | PASS (low-med confidence) | 64.6 | Hard |
| 5 | **Blink Games** | WarioWare (Nintendo) | Chains of 5-second microgames that get faster; lose a life on a fail | Server-wide microgame chain, everyone plays at once, speed ramps, last one standing | Instantly understood, frantic, great for short sessions | RoWare (875362100), MGDWare S10 (7073069564), RBLXWare; Epic Minigames (partial) | RoWare/MGDWare Unknown. Epic Minigames peak 32K (RoWatcher, Oct 2025; different format) | UNCLEAR (format tried for years without traction) | 63.8 | Medium |
| 6 | **Ricochet Rumble** | Wii Play "Tanks!" (Nintendo) | Top-down tanks; bullets bounce off walls a limited number of times | Mini tanks in maze arenas, server-simulated slow bullets, FFA and team | Bank-shot skill, self-kill comedy | Maze tank game (83758160828937), Tiny Tanks (204990346), Tank Simulator (408 peak) | Unknown for ricochet games. Tank Game! (Diep-style, different mechanic) 52.6K, which shows tank demand | PASS (med) | 62.4 | Medium |
| 7 | **Blast Grid** | Bomberman (Konami/Hudson) | Grid arena; place bombs that blast in a cross; break crates for power-ups | 3D grid arena, explosion cosmetics, revenge mode for eliminated players | Timeless; touch-friendly | Bomb Blitz (76758209512698), RoBombz (540251481), RoBomber: 7+ tiny attempts | All Unknown/tiny. A free Steam Bomberman BR (Bombergrounds) peaked at 129–270, a weak-demand signal | PASS, but tried repeatedly and failed | 62.4 | Easy |
| 8 | **Scribble Chain** | Gartic Phone (browser) | Telephone game alternating drawing and describing | Draw-only chain with pick-from-options guessing (avoids free text) | Hilarious drift from start to end | Broken Phone (7912016255 / 70908299096902), exact mechanic; Copyrighted Artists (partial) | Broken Phone: 0 playing (stale). Copyrighted Artists peak 4,383 (Rolimons, 2021-04-21) | PASS (narrow) | 61.6 | Medium |
| 9 | **Splat Turf** | Splatoon "Turf War" (Nintendo) | Paint the most floor in 3 minutes | Paint-tile arena with a "swim in your paint" movement hook | Weak fighters still help; constant visible progress | Paint Wars; PaintBurst | Paint Wars peak 3.3K (Rotrends); 1.1K online, 24h peak 1.2K (Bloxodes) | UNCLEAR, leaning pass (real incumbent) | 60.6 | Medium |
| 10 | **Crumble Floor** | Minecraft Spleef / TNT Run / Fall Guys Hex-A-Gone | The floor breaks under or because of players; last standing wins | Layered breakable floors plus knock tools | Explained in 1 sentence | Rocket Spleef (126857641130765); Laser Gun Spleef (214); also a minigame in Epic Minigames | Rocket Spleef peak 3,093 (Rolimons, 2026-05-29) | UNCLEAR, leaning pass | 60.2 | Easy |
| 11 | **Runner vs Hunters** | Minecraft "Manhunt" (Dream YouTube series) | One speedrunner must finish an objective; several hunters try to kill them | 2–3 runners complete a checkpointed objective; hunters track them | Famous format; underdog clips | ManHunt (7830025591); a bounty-hunter game (12095715548) | ManHunt peak 382 (RoWatcher, 2026-03-14) | PASS (med-high) | 58.8 | Hard |
| 12 | **Big Blast** | Mario Party "Bowser's Big Blast" | Take turns pulling plungers; one detonates and eliminates | Server-wide press-your-luck elimination | Pure tension, laughs | The Button (7243236309); Bomb Chip; Impossible Glass Bridge | The Button peak ~14–16K (Rotrends/RoWatcher; rules unconfirmed). Glass Bridge 5.8K. Bomb Chip ~85K | **Likely FAILS** | 57.2 | Easy |
| 13 | **Light Trails** | Tron light cycles / Curve Fever | Leave a trail; anyone who touches a trail dies | Server-grid light-cycle arena | Instantly readable | Light Riders (136319083865486); trail arenas (118409884948207, 17185128436) | Light Riders: 0 playing (stale). Others Unknown | PASS (med) | 53.4 | Medium |
| 14 | **Last Bullet** | CoD "One in the Chamber" | One bullet; a kill refills it; limited lives | Arena shooter with the one-bullet economy | Every shot matters | CHAMBERED (89772838187511); [FPS] Flick (8795154789) is adjacent | CHAMBERED Unknown. Flick peak 32K (one-shot FPS, unlimited ammo) | PASS (low-med) | 53.2 | Medium |
| 15 | **Arrow Arena** | TowerFall (Matt Makes Games) / Duck Game | One-hit kills; limited arrows you must retrieve; small arenas | 3D arena bow fights with retrievable arrows | Tense, skillful | Bow Battle Arena (5360715404); BOW ARENA : RIVALS (10470196966) | Peaks 237 and 14 (RoWatcher) | PASS (med-high) | 52.2 | Hard |

### Sources
**Origins and evidence the originals are fun**
- [Halopedia: Grifball](https://www.halopedia.org/Grifball)
- [Red vs Blue wiki: Grifball](https://rvb.fandom.com/wiki/Grifball)
- [Ultimate Chicken Horse on Steam](https://store.steampowered.com/app/386940/)
- [Content Warning on Steam](https://store.steampowered.com/app/2881650)
- [MCC Island games list](https://mccisland.wiki/Games)
- [OpenCritic: WarioWare: Move It!](https://opencritic.com/game/15395/warioware-move-it-/reviews)
- [Naavik on Blade Ball's success](https://naavik.co/digest/blade-ball-ugc-success/)
- [The Nerd Stash: what was the original Blade Ball (DEFLECT)](https://thenerdstash.com/what-is-the-original-blade-ball-explained)
- [Itemlevel: Blade Ball Juggernaut mode](https://itemlevel.net/blade-ball-new-update-guide-december-2023-clans-quantum-arena-juggernaut/)

**Roblox games**
Open any listing as `https://www.roblox.com/games/<id>` using the ids in the table. Tracker pages follow the same pattern: `https://rowatcher.com/games/<id>`, `https://www.rolimons.com/game/<id>`, `https://bloxodes.com/stats/games/<name>-<id>`. Examples:
- [ManHunt on RoWatcher](https://rowatcher.com/games/7830025591/manhunt/dying)
- [The Ultimate Robloxian on Bloxodes](https://bloxodes.com/stats/games/the-ultimate-robloxian-8304017433)
- [Blade Ball on Rotrends](https://rotrends.com/game/4777817887)

**Full source lists**
Every per-concept source is in agent2a…2f_market/verify.md and agent5_critic.md.

## 2. Deep-dive: top 5

### 2.1 Bomb Rush (from Halo Grifball). Recommended.

**Core loop.** Spawn → sprint to the centre bomb → the carrier runs for the enemy goal while their fuse burns down → teammates escort, enemies hammer the carrier to knock the bomb loose → slam it into the goal (big explosion, score) → bomb resets.

**Round structure**
- First to 3 goals or 3 minutes, with sudden death if tied.
- Average match is about 3 minutes, plus a 10s intermission and instant requeue.

**Players**
- Servers hold 16–24 players across 2–4 pitches in one lobby.
- Modes: 3v3 / 4v4, plus a Free-For-All mode for low population. In FFA, everyone hunts the single carrier and any goal scores for the carrier.

**Objective and win/loss**
- Score goals by carrying the bomb in.
- The fuse (about 15s, visible) explodes on the carrier if they don't score in time. That eliminates them briefly and resets the bomb.
- Hammer hits knock players back. Two hits on the carrier make them drop the bomb.

**Skill layer (from Blade Ball).** A one-button **Parry**: a 0.25s window with a cooldown. Parrying a hammer swing stuns the attacker and is the clip moment. The carrier can't attack but can parry, so a skilled carrier can thread through defenders.

**What makes it addictive**
- Rounds are short.
- Every possession is a mini-story.
- The fuse creates constant urgency.
- Parry mastery gives a visible skill ceiling.
- Ability and cosmetic unlocks.

**Social interactions**
- Escorting friends.
- Last-second hero runs.
- Comedy self-detonations.
- Team chants via emote wheel, since chat may be unavailable.

**Progression**
- Account level unlocks abilities (sidegrades, earned with coins).
- Hammer mastery tracks.
- Seasonal ranked tier in a later version.
- Daily and weekly quests.

**Cosmetics**
- Hammer skins
- Bomb skins
- Goal-explosion effects (the "Blade Ball sword" slot)
- Fuse trails
- Victory emotes
- Titles

**Maps and variations**
- **Maps:** a flat stadium, a rooftop with fall-off edges, an ice rink (low friction), a pinball pitch (bumpers), a moving-platform sky arena.
- **Limited-time modes:** two bombs, a giant bomb, low gravity, King (one juggernaut).

**Monetization (no pay-to-win)**
- Cosmetic shop with a daily rotation.
- Cosmetic spin wheel (only where legally compliant).
- Season pass.
- Private servers.
- Emote packs.
- Abilities are earnable only with in-game coins and are balanced as sidegrades.

**MVP vs later**
- **MVP:** 1 map, 3v3 + FFA, hammer/parry/dash, bomb and fuse, scoring, lobby queue pads, coins and level, 10 cosmetics, 3 abilities, bots, mobile controls, tutorial.
- **Later:** ranked, clans, more maps and limited-time modes, season pass, trading, spectator cam, replays, map-voting.

**Technical challenges**
- Fair melee and parry over 50–200ms latency.
- Knockback on characters the clients control.
- Carrier/bomb authority.
- Matchmaking with few players.
- Exploiters (speed or teleport to the goal).

**Reasons it could fail**
- **Absence may mean "tried and died quietly".** Search coverage is about 9 queries. Treat it as med confidence.
- **Team games bleed players at low CCU.** Hence FFA and bots at launch.
- **Weak fantasy.** "Hammers and a bomb" is less of a draw than anime ability-sports.
- **Parry readability.** It may be unreadable in a crowd.
- **Copying.** A big sports or brawler studio can copy it in 2–3 weeks.
- **Niche proof.** The original's popularity was niche: Halo and Rooster Teeth fans, not mass market.

**What makes it distinctive vs. Halo Grifball**
- Original setting: a cartoon "Bomb Rush League" sport, not a sci-fi shooter.
- The fuse mechanic (a reversal of hot-potato).
- The Blade-Ball parry.
- FFA carrier-hunt mode.
- Arena hazards.
- No Halo names, assets, the Grifball name or Rooster Teeth branding.

### 2.2 Trap Rally (from Ultimate Chicken Horse)

**Core loop.** Each player is offered a pick of 3 random trap or platform pieces → places theirs on the shared course (15s, top-down snap grid) → everyone races (≤90s) → points: finish while others fail, bonus for traps that kill others → repeat until someone reaches the target score (about 6–8 rounds, 8–10 min).

**Players and win/loss**
- 4–8 per lobby; servers of 16 run 2 lobbies.
- Win by reaching the target score first.
- If everyone finishes, or nobody does, no one scores and the course gets harder.

**What makes it addictive**
- Players generate the content.
- A clear "one more round" score race.
- Rare trap collection.

**Social interactions**
- Betraying friends.
- Alliances that last until they don't.
- Kill-replay of whose trap got you.

**Progression and cosmetics**
- Trap collection with rarities.
- Saved player courses that become user-made levels.
- Character skins, death effects, trails.

**Maps and modes**
- Themed course bases: lava factory, candy, space.
- Modes: party, speedrun, creative.

**Monetization**
- Cosmetic skins.
- Trap *skins* (functional traps are earned only).
- Season pass, private servers.

**MVP vs later**
- **MVP:** 1 course base, 15 traps, placement UX, race, scoring, 6 cosmetics.
- **Later:** user-made level sharing, more bases, ranked.

**Technical challenges**
- Mobile 3D placement UX (the make-or-break).
- Many unique trap behaviours.
- Fairly validating a race across clients.

**Reasons it could fail**
- **Tried with a visible ceiling.** Party Chaos (marketed) peaked at about 1.9K, and The Ultimate Robloxian holds hundreds of players.
- **Build-phase downtime.**
- **Mobile fiddliness.**

**Distinctive**
- 3D obby framing (Roblox-native).
- Trap-collection economy.
- Shared courses.
- Kill-cam clips.

### 2.3 Outbreak Escape (from CS Zombie Escape)

**Core loop.** One or two players start as zombies → humans run a scripted map through set pieces (doors that hold for X seconds, elevators, bridges) to the escape vehicle → anyone touched becomes a zombie → humans who reach the vehicle win; zombies win by infecting everyone.

**Rounds and players**
- 4–6 min per round; 16–30 players.
- Late joiners spawn as zombies.

**What makes it addictive**
- Cinematic tension.
- Hold-the-door moments.
- Never sitting out (you become a zombie).

**Social interactions**
- Sacrifices.
- Betrayals.
- "Last human" clips.

**Progression and cosmetics**
- Human weapon unlocks (knockback guns are sidegrades).
- Zombie skins.
- Map completion badges.
- Weapon skins, zombie outfits, infection effects.

**Maps and modes**
- One new handcrafted map every 2–3 weeks is the content treadmill.
- Hard and "nightmare" variants.

**Monetization**
- Cosmetics, map-pass early access (cosmetic only), private servers.

**MVP vs later**
- **MVP:** 2 maps, infection, knockback weapons, escape win, 10 cosmetics.
- **Later:** more maps, bosses, community map program.

**Technical challenges**
- Scripted set-piece choreography.
- Knockback on client-owned characters.
- Pathing over complex maps.

**Reasons it could fail**
- The infection core is proven (Infectious Smile ~15K), so incumbents can add escape maps.
- Map production is labor-intensive.
- No voice means poor coordination.

**Distinctive**
- Original cinematic maps.
- Human "tools" (barricades, flares) instead of guns, which suits the kid audience.

### 2.4 Viral Footage (from Content Warning)

**Core loop.** A 3–4 player squad enters a haunted site with one camera → films monsters and accidents for 6–8 min → escapes → the footage plays on the lobby's giant screen for the whole server, and views are counted → upgrade gear → repeat.

**Players and win/loss**
- 4 per squad, 20 per server.
- Score by views. The team fails if everyone dies, but the death footage still counts.

**Addiction and social**
- "Your failure is content."
- Server-wide watch parties.
- Leaderboard of best clips.

**Progression and cosmetics**
- Camera and gear upgrades, new sites.
- Skins, camera filters, reaction emotes.

**Monetization**
- Cosmetic filters and outfits, extra-site early access (cosmetic only).

**MVP vs later**
- **MVP:** 1 site, 3 monsters, a recorded-replay camera, a lobby screen.
- **Later:** more sites, clip sharing.

**Technical challenges**
- Recording and replaying gameplay (positional replay, not video).
- Monster AI.
- Horror atmosphere on mobile.

**Reasons it could fail**
- **No voice.** The original's comedy is voice panic, which most Roblox lobbies lack since Jan 2026.
- **Hardest build in the top 5.**
- **Co-op squads hurt drop-in play.**

**Distinctive**
- The server-wide "ViewTube" premiere is new.
- Monsters that react to being filmed.

### 2.5 Blink Games (from WarioWare)

**Core loop.** The whole server plays the same 3–5s microgame at once → fail = lose a heart → the speed tier rises every 5 games → boss microgame → last player standing.

**Rounds and players**
- 3–4 min per round; up to 30 players.

**Addiction and social**
- Panic and speed.
- Spectators vote on the next microgame.

**Progression and cosmetics**
- Microgame collection book.
- Heart and avatar effects, fail animations.

**Monetization**
- Cosmetics, season pass.

**MVP vs later**
- **MVP:** 25 microgames built from templates.
- **Later:** weekly microgame packs, community submissions.

**Technical challenges**
- Content volume.
- Tight input windows over latency.

**Reasons it could fail**
- The format has existed on Roblox for years (RoWare, MGDWare) without traction.
- It reads as "another minigames game" next to Epic Minigames.

**Distinctive**
- Server-wide simultaneous play with a speed ramp.
- Microgame authoring templates.

## 3. Final recommendation: **Bomb Rush**

Honest framing: no candidate has strong evidence of being a hit. The top five scores sit within about 4.6 points of each other, which is less than the uncertainty in the inputs. The goal is the best risk-adjusted bet, not a guarantee.

### Why Bomb Rush beats the other four
1. **It is the only top candidate that is both proven fun and genuinely untried on Roblox.**
   - Grifball ran from Halo 3 community play to an official Halo: Reach gametype.
   - About 9 searches across agents found no carry-the-bomb hammer sport on Roblox.
   - Trap Rally and Blink Games were tried and stalled.
   - Outbreak Escape's infection core is already proven by others.
   - Viral Footage's appeal depends on voice.
2. **It has Blade Ball's shape.**
   - One glowing object everyone watches.
   - A one-button skill check (parry) that works on touch.
   - Rounds of about 3 minutes.
   - A cosmetic slot that shows off on every goal.
   - No dependence on text or voice.
3. **It's the cheapest to kill-test.** A grey-box takes 2–3 weeks. Trap Rally needs a solved mobile-placement UX first, Viral Footage needs a replay system and AI, and Outbreak Escape needs a map pipeline.
4. **It sits next to Roblox's biggest proven appetite.** Ability team sports (Blue Lock: Rivals ~246K, Volleyball Legends, Turbo Soccer 38K) show kids love competitive arena sports with abilities. Bomb Rush is a new sport in that space, not a copy of one.

### Where it is weaker than an alternative
- Trap Rally has deeper replay and user-made content.
- Viral Footage has the best TikTok hook.
- Bomb Rush's main structural weakness is that team games need population. The FFA carrier-hunt mode and bots are not optional.

### Gate before committing
Build the 2–3 week grey-box and test it with 8+ real players, ideally kids.

Kill it if any of these happen:
- Players don't requeue on their own.
- Nobody laughs or replays a moment.
- Day-1 retention in a soft launch is far below about 25%.

The fallback is Trap Rally, if a 1-tap mobile placement prototype feels good.

## 4. Development blueprint: Bomb Rush MVP

### 4.1 MVP feature list
1. **Lobby:** 2 queue pads (Team 3v3, FFA), coin and level display, shop and inventory buttons.
2. **Match flow:** queue → teleport to pitch → 3s countdown → play (first to 3 goals or 3 min, sudden death) → results (MVP, rewards) → back to lobby / instant requeue.
3. **Bomb:**
   - Spawns centre; pick up on touch.
   - Carrier moves at 90% speed and can't swing.
   - A 15s fuse is shown on a world billboard and the HUD.
   - Explodes when the fuse runs out: carrier ragdolls for 3s, bomb respawns centre.
   - Goal scores on contact with the goal volume.
4. **Combat:**
   - Hammer swing: 0.6s cooldown, knockback; 2 hits on the carrier make them drop the bomb.
   - Parry: 0.25s window, 3s cooldown; a successful parry stuns the attacker for 1s with a VFX burst.
   - Dash: 4s cooldown.
5. **Abilities (pick 1):** Shockwave Slam, Grapple, Bubble Shield. All are earned with coins.
6. **Bots:** fill teams when there aren't enough players. Simple state machine: chase bomb / chase carrier / defend goal.
7. **Controls:** PC (LMB swing, F parry, Shift dash, Q ability), mobile (4 on-screen buttons via ContextActionService), gamepad.
8. **Progression:** coins and XP per match, level 1–50, daily quests (3).
9. **Cosmetics:** 6 hammer skins, 4 goal-explosion effects; equip from inventory.
10. **Monetization:** cosmetic Developer Products/bundles, a VIP Game Pass (cosmetic plus private-server perks). No gameplay purchases.
11. **Tutorial:** a 60-second interactive first match against bots.
12. **Analytics:** tutorial complete, first match, requeue, session length, D1 return (AnalyticsService custom events + funnels).

### 4.2 Round architecture: server state machine per pitch
`Idle → Filling (queue) → Countdown → Live → GoalPause (3s, bomb reset) → Live … → SuddenDeath? → Results → Idle`
- One `Match` object per pitch, owned by MatchService. Several pitches per server run independently.
- The bomb has states `AtCentre | Carried(player) | Loose(position, ownerless 1s) | Exploding`, all owned by the server.

### 4.3 Studio / Rojo project structure
```
src/
  ReplicatedStorage/Shared/
    Config.luau            -- all tunables (fuse, cooldowns, knockback)
    Net.luau               -- creates/returns every Remote (single source of truth)
    Types.luau
    Defs/Abilities.luau, Cosmetics.luau, Quests.luau
    Util/Timer.luau, Signal.luau, Validation.luau
  ServerScriptService/Server/
    init.server.luau       -- boots services in order
    Services/
      DataService.luau     -- ProfileStore load/save, session lock
      QueueService.luau    -- pads, party grouping, bot fill
      MatchService.luau    -- per-pitch state machine
      BombService.luau     -- bomb state, fuse, pickup, goal detection
      CombatService.luau   -- swing/parry/dash validation, hits, knockback
      AbilityService.luau
      BotService.luau
      EconomyService.luau  -- coins, XP, quests, rewards
      ShopService.luau     -- MarketplaceService, ProcessReceipt
      LeaderboardService.luau -- OrderedDataStore
      AntiCheatService.luau   -- speed/teleport/rate checks
  StarterPlayer/StarterPlayerScripts/Client/
    init.client.luau
    Controllers/
      InputController.luau   -- PC/mobile/gamepad → actions
      CombatController.luau  -- local animation/VFX prediction, sends intents
      KnockbackController.luau -- applies server-ordered knockback to own character
      CameraController.luau
      HUDController.luau, ShopController.luau, InventoryController.luau, TutorialController.luau
  ServerStorage/Pitches/, Maps/, BotTemplates/
  StarterGui/ (UI built with code; React-Lua or plain instances)
Workspace/Lobby
tests/ (Jest-Lua or TestEZ specs for pure modules)
```

### 4.4 Server vs client responsibilities
| Server (authoritative) | Client |
|---|---|
| Queue, match state, timers, scoring | Input, animations, VFX, sounds, camera |
| Bomb ownership/fuse/goal detection | Predicted swing/parry animation for responsiveness |
| Hit validation (range, angle, cooldown, lag-compensated position history ~250ms) | Sends intents with client timestamp |
| Parry resolution (server compares swing time vs parry window ± latency allowance) | Applies knockback to its own character when told (it owns its physics) |
| Economy, data, purchases, rewards | HUD, shop UI, tutorial |
| Anti-cheat: speed/teleport checks, rate limits | — |

### 4.5 Remotes
- **Client→Server RemoteEvents:**
  - `Combat_Swing(clientTime, lookDir)`
  - `Combat_Parry(clientTime)`
  - `Combat_Dash(dir)`
  - `Ability_Use(abilityId, target?)`
  - `Queue_Join(mode)`
  - `Queue_Leave()`
  - `Emote_Play(id)`
- **Server→Client RemoteEvents:**
  - `Match_State(pitchId, state, scores, timeLeft)`
  - `Bomb_State(state, carrier, fuseEnd)`
  - `Hit_Confirm(attacker, victim, kind)`
  - `Knockback(vector, duration)`, sent to the victim
  - `Reward_Granted(summary)`
  - `Notify(msg)`
- **UnreliableRemoteEvent:** `Fx_Play(effectId, cframe)` for cosmetic effects.
- **RemoteFunctions** (request/response only, never server→client):
  - `Shop_Purchase(itemId)` → result
  - `Inventory_Equip(itemId)` → result
  - `Data_GetSnapshot()` → profile view
- All inputs are type-checked and rate-limited in `Validation.luau`.

### 4.6 Data persistence
- **ProfileStore** (session-locked), one profile per player:
  ```
  { v=1, coins, xp, level, owned={cosmetics={}, abilities={}}, equipped={hammer, goalFx, ability},
    stats={matches, wins, goals, parries, explosions}, quests={day, progress}, settings={}, receipts={} }
  ```
- Purchases: `ProcessReceipt` grants idempotently via stored receipt ids.
- Leaderboards: OrderedDataStore (weekly goals, wins).
- Save points: autosave, plus saves on leave and on BindToClose.
- Schema version field for migrations.

### 4.7 UI requirements
- **Lobby HUD:** coins, level bar, quest panel, shop/inventory buttons, queue status.
- **Match HUD:** score, timer, fuse bar (big when you carry), cooldown rings, mobile buttons, goal banner, killfeed-style "PARRY!" pops, off-screen bomb indicator.
- **Results screen:** MVP, stats, rewards, requeue button (auto-requeue toggle).
- **Shop, inventory, settings** (sensitivity, button layout).
- **Accessibility:** colour-blind team colours, large mobile buttons.
- **Chat assumptions:** an emote wheel and quick pings, since chat may be unavailable for many players.

### 4.8 Multiplayer and networking
- Characters stay client-owned (Roblox default). Knockback is sent to the victim's client, and the server checks for compliance (speed and position sanity).
- The bomb is never physics-simulated by a client. It is welded or attached by the server, or anchored and moved by the server when loose.
- Lag fairness: a server-side position history buffer for hit checks, and a generous parry window that scales with ping up to a cap.
- Don't depend on the opt-in Server Authority (prediction/rollback) feature for the MVP; re-evaluate when it matures.
- Performance: pooled VFX parts, StreamingEnabled with the lobby and pitches as persistent models, ≤24 players per server.

### 4.9 Testing strategy
- **Unit tests** (Jest-Lua/TestEZ, run via Lune/run-in-roblox in CI) for pure logic: fuse timing, scoring rules, cooldowns, parry-window resolution, validation, economy math, data migrations.
- **Studio multi-client tests** (Test > Clients and Servers, 4–8 clients) with simulated incoming replication lag (100–250ms) for combat fairness.
- **Device emulation** for mobile layouts, plus at least one real phone.
- **Bots** let one developer test full matches alone.
- **Exploit tests:** speed hack, teleport to goal, remote spam.
- **Playtest gates:** week 2–3 grey-box with 8+ real players; private beta; then a soft launch with analytics funnels.

### 4.10 Milestones
| Week | Milestone | Exit criterion |
|---|---|---|
| 1–2 | **M0 Grey-box kill test:** 1 pitch, bomb + fuse, swing, parry, goal, 3v3 + FFA, bots | Playtesters requeue unprompted and create clip-worthy moments |
| 3 | **M1 Feel:** knockback tuning, dash, lag compensation, mobile controls | Feels fair at 200ms simulated lag; mobile players can score |
| 4 | **M2 Flow:** lobby, queue, multiple pitches, results, requeue | 16-player server runs a full session cleanly |
| 5 | **M3 Meta:** ProfileStore, coins/XP/levels, quests, cosmetics, shop, purchases | Purchases and saves verified, no data loss on rejoin |
| 6 | **M4 Content & polish:** 3 abilities, 2nd map, tutorial, VFX/SFX pass, analytics, anti-cheat | Tutorial completion >80% in testing |
| 7 | **M5 Soft launch:** private beta → public, a few ad credits, first TikTok clips | Measure D1, session length, requeue rate |
| 8+ | Weekly updates: new map or limited-time mode, cosmetics | Grow or pivot to fallback (Trap Rally) |

### 4.11 IP note
Use the gameplay idea only. Avoid the names "Grifball" and "Halo", Rooster Teeth or Microsoft assets, sounds and map layouts. Everything visual and audio must be original.
