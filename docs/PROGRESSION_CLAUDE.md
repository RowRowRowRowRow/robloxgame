# Bomb Rush progression: Claude's proposal

Brief: [docs/briefs/progression-2026-12-13.md](briefs/progression-2026-12-13.md). Research and design only; nothing is built.

**The pitch in one line:** every K.O. pays you on the spot, every match ends with a bar filling and something unlocking, every day has three fresh goals and a doubled first win, and every week the shop and the season give you a new thing to chase. Abilities that replace dash are the big coin goals: earned by everyone, buyable by no one with Robux, and sidegrades rather than upgrades.

---

## 1. What the research says

| Finding | Source | Confidence |
|---|---|---|
| Typical Roblox retention is low: median D1 10.3%, D7 1.6%, D30 0.5%; top 1% are 22.2 / 9.1 / 4.7%. The "20% D1 is good" folklore is inflated. | [GameAnalytics 2026 Roblox report](https://www.gameanalytics.com/reports/2026-roblox-report), [summary](https://gamedevreports.substack.com/p/gameanalytics-key-roblox-and-roblox) | High (500+ games, 1M+ MAU) |
| D1 is the first-time experience, D7 is progression, D30 is social and long-term depth. | Same report | Medium (framing, not an experiment) |
| Roblox discovery now weighs retention **and** monetization together, over a 28-day window (D1, D2-7, D8-28). | [velumix retention notes](https://github.com/velumix/research/blob/main/roblox/retention-2026.md) | Medium (secondary source) |
| Creator Rewards pay 5 Robux per day for each "active spender" who plays 10+ minutes, only if the game is one of their first three launched that day. Roblox designed this to reward replayable games over long grinds. **Daily return is literally paid; total minutes are not.** | [Roblox Creator Rewards docs](https://create.roblox.com/docs/creator-rewards) | High (official) |
| A 7-day streak makes a Duolingo learner 2.4x more likely to come back the next day. Streak Freezes exist to forgive a missed day, and Duolingo doubled down on them. | [Duolingo blog: improving the streak](https://blog.duolingo.com/improving-the-streak), [how the streak builds habit](https://blog.duolingo.com/how-duolingo-streak-builds-habit) | High for the correlation, not causal |
| Players feel bad breaking dailies (loss aversion), more so when the stakes are high. | ["Daily Quests or Daily Pests?"](https://www.researchgate.net/publication/365003534_Daily_Quests_or_Daily_Pests_The_Benefits_and_Pitfalls_of_Engagement_Rewards_in_Games) | Medium (qualitative) |
| Brawl Stars gives 2 daily quests (3 with the pass). Moving pass quests from twice-weekly to daily raised the rate players set and finish goals. Its daily streak resets after 2 missed days. | [Brawl Pass wiki](https://brawlstars.fandom.com/wiki/Brawl_Pass), [Deconstructor of Fun](https://www.deconstructoroffun.com/blog/2024/2/11/brawl-stars-to-the-moon), [Daily Streak wiki](https://brawlstars.fandom.com/wiki/Daily_Streak) | Medium |
| First Win of the Day is League's and Wild Rift's standing daily mission. Riot shortened its reset from 22 to 20 h to make it easier to keep. Legends of Runeterra uses a declining bonus for the first 3 matches a day. | [comicbook.com](https://comicbook.com/gaming/news/league-of-legends-first-win-of-the-day-blue-essence/), [Wild Rift support](https://support.riotgames.com/en-us/wild-rift/store/missions-tab-weekly-chests), [LoR XP caps](https://support-legendsofruneterra.riotgames.com/hc/en-us/articles/360038492774-Daily-XP-Caps) | High (official/reporting) |
| Rocket League's item drops used a chance that **rises the longer you play**, then resets after a drop: a built-in pity timer. | [PC Gamer](https://pcgamer.com/rocket-leagues-next-update-to-add-uncommon-loot-drops) | High |
| Blade Ball, the closest Roblox analogue: everyone starts with **Dash**, and about 60 abilities replace it. Coins come from play, kills, wins, quests and the pass. Abilities are the main coin sink (snapshot prices of 150 to 12,500 coins); swords are cosmetic and come from a wheel. | [Nerd Stash tier list](https://thenerdstash.com/blade-ball-ability-tier-list-all-abilities/), [Sabertooth progression guide](https://sabertoothgames.com/blade-ball-sword-and-deck-unlock-progression-guide/) | Medium (fan sources, prices drift) |
| Paying for **sidegrades** instead of upgrades avoids most pay-to-win damage and keeps a healthy meta. Heavy upgrade costs cause "ladder anxiety". | [Naavik: Power Tools](https://naavik.co/deep-dives/power-tools-monetizing-competitive-advantage/) | Medium (analysis) |
| Limiting the power of pay-to-win items can be better for the developer in competitive genres. | [Imperial College Business School](https://www.imperial.ac.uk/business-school/ib-knowledge/finance/when-winning-comes-price-the-business-pay-win-add-ons/) | Medium |
| Researchers found manipulative monetization (urgency timers, confusing currencies, pressure) common in child-heavy Roblox games. | [IEEE ConPro 2025](https://www.ieee-security.org/TC/SPW2025/ConPro/papers/eiger-conpro25.pdf), [USENIX SOUPS 2025](https://www.usenix.org/system/files/soups2025-song.pdf), [Univ. of Sydney](https://ses.library.usyd.edu.au/bitstream/handle/2123/35033/Misleading%20and%20Deceptive%20Monetisation%20in%20Roblox%20-%20Final.pdf?sequence=3&isAllowed=y) | High (peer-reviewed) |

**What I take from it.** Daily return matters more than raw minutes, both for retention and for Robux. The games that keep players add a fresh goal each day (quests, first win), soften missed days (freezes) instead of punishing them, and give a long-term collection to chase. Moment-to-moment rewards keep a session going. Selling power hurts competitive games, so the abilities must be earnable sidegrades.

## 2. Roblox rules that shape the design

- **Paid random items** ([docs](https://create.roblox.com/docs/production/monetization/paid-random-items)): any random reward bought with Robux, **or with an in-game currency that can be bought with Robux**, needs exact odds shown before purchase. It also needs `PolicyService:GetPolicyInfoForPlayerAsync().ArePaidRandomItemsRestricted` checked per player, with restricted players blocked. **Design choice: no paid random anything.** Cases are earned only (levels, quests, pass). Coins never buy a case. Skins and abilities are bought directly at fixed prices.
- **Developer Products vs Game Passes** ([docs](https://create.roblox.com/docs/production/monetization)): dev products can be bought repeatedly (coin packs); passes are one-time (premium pass track, VIP). Creators keep 70%. Dev products need an idempotent `ProcessReceipt`.
- **Season passes are recommended as subscriptions** in Roblox's own [subscription design](https://create.roblox.com/docs/production/game-design/subscription-design) and [monetization foundations](https://create.roblox.com/docs/production/game-design/monetization-foundations) docs (items, shop, season pass; rotating stock).
- **Data:** one record per player keyed by user ID (already `u_<id>` in `BR_Lifetime_v1`), updated with `UpdateAsync` and an op-ID guard (already in `LifetimeRules`). Roblox's right-to-be-forgotten automation needs user IDs in keys, which we already have. Economy fields join that record.
- **Creator Rewards** count a player once per day after 10 minutes. Two matches is about 10 minutes, so the daily loop should naturally ask for two to four matches.

## 3. The design at a glance

| Layer | Timescale | What it gives | Why it works |
|---|---|---|---|
| **Hit rewards** | seconds | "+5 ⚡" coin pop and XP tick on every K.O., goal, parry, steal | instant feedback on playing well |
| **Match rewards** | ~4 min | results screen: XP bar fills, coins count up, quest ticks, level-up burst | the "one more match" moment |
| **Levels** | every 1-5 matches | a reward on every level: coins, a case, a skin, an ability unlock | constant small unlocks |
| **Daily** | 1 day | first win x2, 3 quests (one reroll), streak calendar with freezes, daily shop | a reason to come back today |
| **Weekly** | 7 days | weekly challenge chest, featured shop set, weekend event mode | mid-term goals |
| **Season** | 30 days | Rush Pass: 40 tiers, free and premium tracks, season skin line | the long arc, and Robux |
| **Collection and mastery** | months | hammer skins and effects, ability mastery stars, profile badges, the RUSH LEGENDS board | what a day-30 player still chases |

## 4. Currencies

- **Coins:** the only soft currency. Earned by playing, spent on abilities, skins, rerolls. Purchasable with Robux in packs.
- **XP:** levels only; never spent.
- **No second premium currency.** One currency is clearer; the child-safety research above flags stacked currencies as one of the confusing patterns.

### Coin sources (per player, per match)

| Event | Coins | XP | Notes |
|---|---:|---:|---|
| Finish a match (active) | 20 | 60 | must pass the activity check (section 9) |
| Win | +30 | +40 | |
| K.O. | +5 | +10 | pops on screen at once |
| Goal | +15 | +25 | |
| Successful parry | +3 | +5 | rewards the skill move |
| Bomb steal (K.O. the carrier) | +5 | +10 | on top of the K.O. |
| MVP (most points in the match) | +15 | +20 | one per team |
| **Typical match** | **≈ 55** (loss) / **≈ 95** (win) | **≈ 120 / 180** | |
| First win of the day | x2 match coins and XP | | resets 20 h after it's earned (Riot's number) |
| Daily quests | 3 x 60-120 | 3 x 100 | one free reroll a day |
| Weekly challenges | 5 x 300 + chest | | |
| Level-ups | 50-500 | | see the level table |

A typical first day (8 matches, 3 quests, first win): **≈ 900 coins**. A returning daily player (4 matches + quests + first win + streak): **≈ 650 coins/day**.

### Coin sinks

| Sink | Price (coins) |
|---|---:|
| Ability (tier 1) | 1,500 |
| Ability (tier 2) | 3,500 |
| Ability (tier 3) | 6,000 |
| Skin: Common / Rare / Epic / Legendary | 400 / 1,200 / 3,000 / 7,500 |
| Daily shop discount slot | 20-30% off one item |
| Quest reroll (after the free one) | 50 |
| Streak repair (missed exactly 1 day) | 150 |

At ≈ 650 coins/day the first ability arrives on **day 1** (the level-5 reward plus day-one coins). A tier-3 ability takes about 9 days, and a Legendary skin about 12 days.

## 5. Levels

**XP to the next level = min(150 + 35 × (L − 1), 1,200).** Level 2 comes after one match. Levels 2-10 take about 25 matches (the first two hours). After level 30, levels arrive every ~6 matches, about once a day for a daily player. No cap; past 50 the number keeps counting and every 10 levels gives a prestige badge.

| Level | Reward |
|---|---|
| 2 | 100 coins + "Rookie" profile badge |
| 3 | free **Common hammer case** (shows the case-opening moment early) |
| **5** | **Ability slot unlocked: choose one tier-1 ability free** (the first big moment, ~40 min in) |
| 7 | Rare skin of your choice from 3 |
| 10 | 500 coins + "Rusher" title |
| every level | 50 coins + 10 × level, capped at 500 |
| every 5th level | a hammer case (Rare at 15+, Epic at 30+) |
| every 10th level | a title or badge, and the level shows in your nameplate colour |

**Why gate abilities to level 5:** new players learn the base kit (dash, parry, swing) for the first ~10 matches. The level-5 pick then feels like a reward, not a requirement.

## 6. Hammer skins with unique effects

A skin is a **look and feel package**, never a stat. Each one changes:

| Slot | Example (Epic "Thunderclap") | Rule |
|---|---|---|
| Hammer model or material | storm-blue head, copper coils | the team colour still shows on the head band |
| Swing trail | crackling lightning ribbon | the enemy **wind-up outline stays the standard red**, so skins never hide the telegraph |
| K.O. effect | the victim bursts into sparks with a thunder crack | the Blade Ball "explosion" equivalent: the most visible flex |
| Slam impact | a ring of lightning | same radius as the real slam; the red floor circle is unchanged |
| Parry flash | a blue arc | |
| Sound set | a pitched thunder on hit | volume matched to the default |
| Victory pose on the podium | lifts the hammer, lightning strikes | shows on the RUSH LEGENDS podium too |

Rarity tiers: **Common** (colour and material swap), **Rare** (+trail), **Epic** (+trail, K.O. effect, sound), **Legendary** (everything, plus an animated hammer and a lobby aura). There are 6 launch skins (2 Common, 2 Rare, 1 Epic, 1 Legendary), then 3-4 new ones each season.

**Where skins come from:** direct purchase in the shop, level rewards, pass tiers, and **earned** cases. A case shows its odds and rolls from the skins you don't own. Duplicates become 30% of the skin's coin price. Every 10th case without an Epic guarantees one (a visible pity counter, like Rocket League's rising drop rate). Cases are **never** sold for coins or Robux, so the paid-random-items rule never applies.

## 7. Abilities that replace dash

The ability takes the **dash slot** (Q / X / DASH button). You equip one at a time and can swap in the lobby. Every ability follows the same rules:

- **The same refresh hook as dash:** a K.O. or any goal refreshes the cooldown, so the existing rhythm holds.
- **A power budget:** each one is roughly a dash-worth of value. Tiers mean *more complex*, not *stronger*: a tier-3 ability has a higher skill ceiling, and a new player won't do better with it.
- **Visible and counterable:** every ability shows a tell (sound and VFX) that enemies can read, the way the wind-up does.
- **Bots use abilities too** (one random owned ability per bot), so free players see them early and learn the counters.

| # | Ability | Tier | Cooldown | What it does | Counter / cost |
|---|---|---|---:|---|---|
| 0 | **Dash** (default) | - | 8 s | burst in the move direction, 0.12 s invulnerable | - |
| 1 | **Blink** | 1 | 9 s | teleports 12 studs in the move direction after a 0.15 s shimmer; no invulnerability | the shimmer gives away the destination; can't pass walls |
| 2 | **Grapple** | 1 | 10 s | fires a hook up to 30 studs at a wall or floor point and reels you in at dash speed (great for wall-kick routes) | needs a surface; you can be swung at mid-pull |
| 3 | **Shockwave** | 1 | 12 s | stamp: everyone within 8 studs is pushed back 10 studs (no K.O., no stun); the carrier's bomb doesn't drop | 0.25 s wind-up with a floor ring; parry-able |
| 4 | **Bulwark** | 2 | 12 s | a 1.2 s front shield that blocks one swing **without** stunning the attacker (a weaker but longer parry) | slows you to 70%; useless from behind; doesn't refund like a parry |
| 5 | **Afterimage** | 2 | 13 s | leaves a decoy that copies your last move for 1.5 s while you turn translucent (not invisible) for 1 s | the decoy has no hammer outline; teammates' nameplates still show |
| 6 | **Magnet** | 2 | 15 s | pulls a **loose** bomb 15 studs toward you; never pulls it from a carrier | 0.4 s channel; you can't swing during it |
| 7 | **Rocket Jump** | 3 | 11 s | a vertical launch (about 18 studs) that sets up a slam from anywhere | the landing circle shows like every slam; a missed slam still costs 1 s |
| 8 | **Overclock** | 3 | 16 s | 2.5 s of +25% move speed and a 0.6 s swing cooldown; ends at once if you're hit | glowing aura; you're the obvious target |

**Why this is only *slightly* pay-to-win:**
- Every ability is **earned with coins at a normal play pace**. Robux can only speed up the coins (packs, 2x pass), never buy an ability directly or reach one that free players can't.
- They're sidegrades: Dash stays competitive (best i-frames, refreshes like the others). Balance is tested with the existing combat log tooling (`tools/playtest/combat_log.client.luau`) before each one ships.
- **Ability mastery** (uses, K.O.s within 3 s of using it) gives mastery stars and cosmetic flair (the ability's VFX colour), not power. That's the long tail for ability lovers.
- Later, ranked play could have an "abilities off" queue for purists.

## 8. Daily and weekly loops

**Daily (reset 00:00 UTC, shown as local time):**
1. **First win of the day: x2 coins and XP.** A big banner on the results screen ("FIRST WIN BONUS!"). The single strongest daily hook in the research; costs us nothing.
2. **Three daily quests**, picked from a pool so they suit the session length:
   - easy (~1 match): "Get 3 K.O.s", "Play 2 matches"
   - medium (~2-3 matches): "Parry 5 swings", "Score a goal", "Steal the bomb twice"
   - skill (~3-5 matches): "Win with your ability equipped", "K.O. someone with a slam", "Wall-kick into a K.O."
   One free reroll a day. Quests that teach the game (slams, wall kicks, parries) double as a tutorial.
3. **Login streak calendar (7 days, loops):** day 1: 100 coins, day 3: Common case, day 5: 300 coins, **day 7: Rare case + 1 streak freeze**. A missed day uses a freeze automatically (you can hold 2). With no freeze, you can repair a 1-day gap for 150 coins; otherwise you drop back **one step, not to day 1** (softer than Brawl Stars). Loss aversion works without punishing a missed day.
4. **Daily shop:** 4 slots that rotate each day (2 skins, 1 ability at 20% off, 1 case-free bundle). A "featured" slot changes weekly. Item prices are fixed; no countdown in red, only "new items tomorrow".

**Weekly:**
- **5 weekly challenges** (e.g. "Win 10 matches", "30 K.O.s", "Score 5 goals") → a **weekly chest** (Rare case + 500 coins).
- **Weekend event mode** (Friday-Sunday): a twist mode from config (e.g. "Low Gravity", "Double Bomb", "Hammer Throw") with **x1.5 coins**. Events give lapsed players a reason to come back and cost little to build, since the modes are config-driven.

## 9. Fair rewards and anti-farming

- **Reward playing well, but pay everyone:** the base 20 + 60 XP always comes; skill events add on top. A loser who fought hard (K.O.s, parries) earns close to a passive winner.
- **Activity check:** a match only pays if you were active for at least 60% of it (the AFK system already tracks this) and did at least one of: swing, parry, pickup.
- **Bot matches pay in full** (players are often alone right now and bots fill slots), **but** K.O.s on bots pay half, and the daily quests count bot K.O.s as half too. Revisit once CCU is higher.
- **Per-day soft cap:** after 30 matches in a day, match coins drop to 50% (XP keeps going). It stops farm scripts without touching normal players.
- **Server-authoritative:** coins only change on the server, from match events the server already owns. Clients only display.
- **Alts:** coins can't be traded or gifted, so alts gain nothing.

## 10. The instant-gratification layer

| Moment | What fires |
|---|---|
| **Join (first 10 s)** | "Welcome back! Day 4 🔥" streak card with today's reward one tap away; quest list slides in |
| **First K.O.** | a coin pop over the victim, a coin sound, the HUD counter ticks up |
| **Mid-match** | quest progress toasts ("Parry 3/5"); never more than one toast at a time |
| **Match end** | results screen: per-stat rows count up with sounds, XP bar fills, coins fly to the counter, quests tick, first-win banner |
| **Level up** | full-screen burst, the reward card flips, a fanfare; on levels 5, 10, 20 a choice of 3 |
| **Case open** | a 2-second spin with the odds shown, rarity colour flash, the skin presented on your own character |
| **Back in the lobby** | your new skin or ability equipped and shown on your character; the shop button pulses if you can afford something |

**First session target:** level 5 (an ability of your choice) in ~40 minutes, a case opened by level 3, and 3 daily quests done. Every 4-minute match ends with a visible bar movement; no match is "nothing happened".

## 11. The long tail (what a day-30 player chases)

- **Rush Pass seasons** (30 days, 40 tiers): free track (coins, cases, 1 Epic skin at tier 40) and premium track (Robux, roughly 400-500 R$; season skin line, an animated K.O. effect, profile banner, +10% XP). Tiers come from daily and weekly quests, so the pass rewards **days played**, not hours.
- **Collection:** all skins per season, completion badges, "Legendary owned" count on the profile.
- **Ability mastery:** 5 stars per ability, each with cosmetic flair.
- **Prestige levels** past 50 with nameplate colour tiers.
- **RUSH LEGENDS:** already built; add a weekly board (top wins this week) so new players have a board they can actually reach.
- **Later: ranked** (Bronze → Legend, season reset), **crews** (clan tag + crew quests: the D30 social layer), and **party bonus** (+10% coins when queued with a friend: the cheapest social hook).

## 12. Robux products

| Product | Type | Price (R$) | Notes |
|---|---|---:|---|
| Rush Pass premium | Game pass per season (or subscription later) | ~449 | the main monetization; cosmetic plus a small XP boost |
| Coin packs | Dev products | 99 / 249 / 599 / 1,299 | 1,000 / 2,750 / 7,000 / 16,000 coins |
| 2x Coins | Game pass | ~299 | the "slightly p2w" lever: speeds up ability unlocks, never exclusive power |
| Starter Pack | Dev product, once per player, shown after level 5 | ~99 | 2,000 coins + a Rare skin; best value; no countdown |
| VIP | Game pass | ~199 | lobby aura, chat tag, +1 daily quest reroll |

No paid random items, no countdown timers on offers, and no prompts mid-match. Purchases only from the shop or the results screen.

## 13. Risks and how the design avoids them

| Risk | Mitigation |
|---|---|
| Feels grindy after week 1 | level gaps cap at 1,200 XP (~6 matches); every level gives something; daily quests and first win pay most of a day's coins in 2-4 matches |
| Abilities feel pay-to-win | coin-only unlocks, sidegrade budget, bots use them, balance tests, Dash stays strong; Robux only speeds things up |
| Abilities break readability | every ability has a tell; skins never touch the red wind-up or slam circle |
| Manipulative for kids | no paid random, no red countdowns, streak freezes and soft streak loss, no mid-match purchase prompts, one currency, prices in coins shown next to the balance |
| Economy inflation | coin sinks scale (new abilities and skins each season); soft daily cap; dupes refund only 30% |
| New players feel behind | matchmaking can later weigh level; the first ability is free at level 5; Dash is competitive |
| DataStore loss | the existing op-ID merge pattern (`LifetimeRules.apply`) extends to coins; purchases recorded by receipt ID |

## 14. Build order

| Phase | Scope | Effort |
|---|---|---|
| **1. MVP (ship first)** | Profile record (XP, level, coins, owned, equipped) on the existing DataStore pattern; match rewards + results screen; coin and XP pops; level rewards (coins + level-5 ability pick); **3 abilities** (Blink, Grapple, Shockwave) + Dash; ability picker in the lobby; first win of the day; 3 daily quests | ~1-1.5 weeks (pure rules + tests for XP, rewards and quests; server wiring; client UI) |
| **2. Collection** | Shop (fixed prices + daily rotation); 6 skins with trails/K.O. effects/sounds; earned cases with odds and pity; streak calendar with freezes; weekly challenges | ~1.5 weeks (art-heavy: skins and VFX) |
| **3. Season** | Rush Pass (free + premium), coin packs, starter pack, 2x coins; 3 more abilities (Bulwark, Magnet, Afterimage); weekly board | ~1 week + the season's art |
| **4. Depth** | Ranked queue, crews, party bonus, weekend event modes, mastery stars, Rocket Jump and Overclock | ongoing |

## 15. Self-scores

| Criterion | Score | Why |
|---|---:|---|
| Daily return | 8/10 | first win, 3 quests, streak with freezes, daily shop, pass tiers from dailies; no social layer until phase 4 |
| Session length | 8/10 | every match pays visibly; quests span 1-5 matches; abilities and skins are near-term goals |
| Instant gratification | 9/10 | per-K.O. pops, results screen, a level after match one, a case at level 3, an ability at ~40 min |
| Fairness | 8/10 | coin-only abilities as sidegrades, no paid random; the 2x pass is a mild edge in unlock speed |
| Build cost | 6/10 | the MVP is moderate; skins, VFX and abilities are the expensive part |
