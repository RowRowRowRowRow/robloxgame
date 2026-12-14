# Progression: Claude vs Codex

Brief: [briefs/progression-2026-12-13.md](briefs/progression-2026-12-13.md). Proposals: [Claude](PROGRESSION_CLAUDE.md), [Codex (gpt-6.3-astra), "The Relay"](PROGRESSION_CODEX.md). Written independently; nothing is built.

## The two in one paragraph each

**Claude: a full live-game loop.** Coins and XP pop on every K.O., goal and parry. Every match ends with a results screen where bars fill, and every level gives something. Level 5 unlocks a free ability pick (~40 min in). The daily loop is a double first win, 3 daily quests, a 7-day streak with freezes and a rotating daily shop. Weekly challenges and weekend event modes sit on top, and later a 30-day Rush Pass with free and premium tracks. Eight abilities replace dash as coin-bought sidegrades (Blink, Grapple, Shockwave, Bulwark, Afterimage, Magnet, Rocket Jump, Overclock). Hammer skins change trails, K.O. bursts, slam rings and sounds. Cases are earned only, so there are no paid random items. Robux buys the pass, coin packs, 2x coins and VIP.

**Codex: teamwork as the collectible.** The signature idea is the **Relay**: steal→score, clear→score and shield→score chains between teammates get stamped on a personal card and engraved on your hammer. The economy is small and capped (≈ 25-75 coins a match, with skill bonuses capped per match) and the prices are low. The daily loop is +40 coins for the first finish and +20 for an easy goal, plus a weekly strip target and permanent "rivets" for days played that never get taken away. There are no quests menu, rerolls or streak loss. Hammer "finishes" animate only your own hammer for ≤0.35 s and never put effects on opponents. Four subtle movement alternatives (Sprint, Brace, Cut, Shuffle) cost 150 coins each, but only after a free balance trial, with a free daily loan of one. There are no Robux sales in the MVP. It goes deep on save safety (a separate spendable record with session leases) and on A/B testing.

## Side by side

| | Claude | Codex |
|---|---|---|
| Instant dopamine | **Stronger**: coin pops, level-up bursts, case openings, flashy K.O. effects | Restrained: small stamps, pending deltas, no new sounds mid-match |
| Daily return | First win x2, 3 quests, streak + freezes, daily shop | First finish +40, one easy daily goal, rivets that never break, daily free move loan |
| Long tail | Pass seasons, skin collection, ability mastery, prestige, ranked/crews later | Role mastery (Runner/Guard/Wing), Relay card collection, seasonal card designs |
| Abilities | 8 distinct abilities with real identities | 4 subtle movement variants; would ship with Dash alone if balance fails |
| Pay-to-win | Slight, as you allowed: Robux speeds up coins (packs, 2x), never buys an ability | **Zero** paid power, no Robux in the MVP |
| Skins | Visible to everyone (trails, K.O. bursts, slam rings, sounds), never over the red telegraphs | Owner-only surface animation; shared flourishes only on the results screen |
| Economy depth | Prices 400-7,500 coins; weeks of goals | Prices 100-3,600; Codex admits a heavy player exhausts the shop in about a month |
| Robux | Pass, coin packs, 2x coins, starter pack, VIP | One optional 99 R$ supporter pass, later |
| Anti-farm and data | Activity check, half pay for bot K.O.s, daily soft cap | **Stronger**: activity windows, per-category caps, cross-server 10-min ceiling, leased atomic saves |
| Measuring it | Not covered in depth | **Stronger**: funnel events, one-change-at-a-time experiments |
| Unique idea | Abilities as the main coin goal + weekend event modes | **The Relay**: assists become collectibles, which fits a team sport |
| Self-scores (daily / session / instant / fair / cost) | 8 / 8 / 9 / 8 / 6 | 8 / 8 / 9 / 9 / 6 |

## Where each is right

- **Codex is right** that the game is one-hit: a paid timing edge decides whole possessions. Abilities must be balanced in free trials before anyone pays for them. It's also right that Roblox's discovery playtime signal is capped at 60 minutes per player per day, so padding sessions is worthless and *days played* matter most. And it's right that a spendable balance needs a safer save than the lifetime-stats increments.
- **Claude is right** that you asked for instant dopamine, flashy skins and abilities worth buying. Codex's restrained version (tiny owner-only effects, 150-coin movement tweaks, almost no prices) undershoots that and would run out of content fast. Daily quests and a streak with freezes are the best-evidenced daily hooks, and Codex leaves them out.

## Recommendation: merge, with Claude's structure and Codex's safeguards

1. **Claude's loop and economy:** coins + XP pops, results screen, a reward every level, first win x2, 3 daily quests, streak with freezes, daily shop, weekly challenges, a pass later, Robux packs and 2x coins as the "slightly p2w" lever.
2. **Codex's Relay as the signature:** steal→score / clear→score / shield→score credit pays helpers, feeds a "Relay" daily quest, and engraves the hammer. It rewards team play in a team sport, and neither Claude's design nor most Roblox games have it.
3. **Claude's abilities, Codex's rules for them:** distinct abilities (start with Blink, Grapple, Shockwave), but free in practice, a **free daily ability trial** (Codex's loan, also a great daily hook), locked at match start, balanced with paired trials before they're sold, and refunded if retired.
4. **Skins in between:** K.O. bursts, trails and slam rings visible to everyone (that's the flex), but never covering the red wind-up, slam circle, fuse or carrier outline, and turned off on low-spec devices (Codex's point).
5. **Codex's integrity and data layer:** a separate `BR_Progress_v1` record with session leases and idempotent operations, activity windows, per-match caps, a cross-server ceiling, and funnel and economy analytics from day one.

**Suggested MVP (≈ 2 weeks):** profile save, coins/XP/levels with pops and the results screen, first win x2, 3 daily quests, Relay credit, 3 abilities with a daily free trial, 2-3 skins, and the shop. Then streaks/cases/weekly, then the pass and Robux.
