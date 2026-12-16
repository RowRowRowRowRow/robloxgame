# Progression: Claude vs Codex

Brief: [briefs/progression-2026-12-13.md](briefs/progression-2026-12-13.md). Proposals: [Claude](PROGRESSION_CLAUDE.md), [Codex (gpt-6.3-astra), "The Relay"](PROGRESSION_CODEX.md). The proposals below predate implementation. The live reward design follows.

## Top bar rewards

### Calendar and time played

Each UTC day allows one calendar claim. Missing a day pauses the track indefinitely. Day 7 stays marked as claimed until midnight, then the next claim starts a new cycle. There are no catch-up claims or streak losses.

| Calendar day | Coins | XP | Item |
|---|---:|---:|---|
| 1 | 100 | 25 | |
| 2 | 0 | 50 | Blink, for good (already owned: 300 coins) |
| 3 | 150 | 50 | |
| 4 | 200 | 75 | |
| 5 | 250 | 75 | |
| 6 | 300 | 100 | |
| 7 | 500 | 200 | Core Breaker hammer, never sold (already owned: 500 more coins) |

| Playtime today | Coins | XP |
|---|---:|---:|
| 5 min | 15 | 10 |
| 15 min | 25 | 20 |
| 30 min | 75 | 40 |
| 60 min | 150 | 80 |
| Total | 265 | 150 |

Set 2026-12-16 (approved by Rowan); until then a week paid 115 coins and a day of playtime 30. The first week pays 1,500 coins and both items, later weeks 2,300 coins. A full day of playtime is about a full day of quests (270 coins). The free ability pick moved from level 5 to level 10, because day 2 now gives an ability.

Playtime counts only for `Config.Progress.ActiveWindow` (60 s) after an accepted swing, parry, dash or pickup, in a match or in practice (`Progress.active`). Standing in the lobby or leaving the game open earns nothing, and the panel reads PAUSED. Each threshold is independent. Rejoining resumes saved time without counting the gap. Midnight UTC clears the time and unclaimed milestones. The server counts only the part of an interval after midnight on the new day. An abrupt server failure can lose time since the last save.

### Adding a promotion

Edit only `src/server/PromoCodes.luau`. Give each entry a unique uppercase ASCII key up to `Config.Progress.CodeMaxBytes` (32 bytes), integer `coins` and `xp`, and optionally `expiresAt` as a UTC Unix timestamp in seconds. A code stops working at that instant. Keep expired entries for the expired message. Never reuse keys. Redemption trims surrounding whitespace and ignores case. The starter pays 25 coins and 30 XP once per player, outside the daily total. Code text and receipts stay off the replicated state.

### Authority and persistence

- `Config.Progress.Calendar` and `Playtime` hold public tuning. `Progress_Claim` accepts a kind with a row index and snapshot day, or a code string. The shared bucket allows two attempts per second. The server checks input type and length, its own UTC day and connection time, the actual row and prior receipts. A stale click cannot collect tomorrow's reward. `Progress_ClaimResult` returns only the kind, status and direct amounts. `Progress_State` carries the updated balance, time anchor, calendar and milestone state.
- The existing locked `BR_Progress_v1` profile gains `calendarDay`, `calendarStep`, `daily.played`, `daily.paid` and a permanent `redeemed` map. Missing fields default to an empty track and history. Existing balances, equipment, quests, first win and reroll survive loading. Milestone keys use the threshold in seconds. Day rollover leaves code history and calendar progress intact.
- `ProgressRules.reward` resolves a claim without mutation. `Progress` reserves one claim at a time and stages the receipt, grant and ordinary level rewards together in the same locked save. Only a successful write deposits into the live profile, preserving matches paid during the write. A failed or ambiguous write keeps the reservation for retry, autosave or finalization. The retry stages from the unpaid balance, even if the first attempt reached storage. A lost lock, missing DataStore access or an unloaded profile prevents new claims. Studio without API access can preview panels but cannot grant these rewards.

### Coin packs

`Config.Progress.CoinPacks` maps the four [developer products](https://create.roblox.com/docs/production/monetization/developer-products) in universe `10783721585` to 1,000, 2,750, 7,000 and 16,000 coins. The shop reads sale status and price from Roblox. All are on sale since 2026-12-15. An ID of zero disables a listing.

Only `Progress.processReceipt` grants purchased coins. It stages the balance and purchase ID together in the existing locked profile save, alongside any pending reward claim. A failed write leaves the reservation for retry, autosave or finalization. The server acknowledges only confirmed purchases. The profile keeps the newest 512 distinct purchase IDs across sessions. The coins grant no XP, quest progress or match bonuses.

### 2x Coins pass

The [permanent pass](proposals/gamepasses.md) adds one copy of finish, win and capped action coins to the same wallet. First win, friend boost, quests, levels, gifts, codes, purchased packs and XP are unchanged. The server checks ownership each session. Only earned coins persist. If verification is still pending at match end, regular rewards proceed immediately and the server has up to three seconds to confirm the extra line.

### Saved settings

The optional `profile.settings` field in the existing locked profile stores music and effect gain (0–1), camera shake, control hints, first-person preference and keyboard/mouse bindings. Older profiles use `Config.Settings` defaults. AFK and rail visibility remain session choices.

`Progress_Settings` sends only preferences after 0.35 seconds of quiet, flushing on panel close when spaced far enough apart. The server accepts up to five requests per second. `SettingsRules.validate` checks every required field, range and unique allowed input and copies only known fields. Invalid updates leave the old values intact. The server coalesces changes into existing profile writes, including the autosave and final save. Saving disabled means session-only changes.

The client applies the first loaded snapshot once. Edits made while loading win for the fields changed, treating bindings as a single set. Later reward snapshots cannot undo local changes.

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
