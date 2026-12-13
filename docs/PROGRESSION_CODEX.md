# Bomb Rush progression • The Relay

**Codex proposal for Rowan · 13 December 2026 · Design only**

## 1. Research and the decisions it changes

**High** means a documented mechanic, platform constraint or measured local setting. **Medium** means a reported experiment, historical teardown or survey with limited transfer. **Low** applies to every forecast for Bomb Rush. All prices, thresholds, effects and effort below are proposals.

| Evidence | What I would borrow |
|---|---|
| **Medium.** [Roblox staff’s creator experiments](https://devforum.roblox.com/t/running-successful-experiments-insights-from-top-creators/4549276) report +10% D1 when Weird Gun Game replaced a conventional shop with levels. Trolls cannot break this tower tested a free end-of-level item and reported +12.5% playtime and +5.3% D1. Build a Crazy Tower tuned difficulty and reported +10% average session time. | Give players a visible first destination and a guaranteed finish reward. Test difficulty separately. These are selected wins, reported percentages, no raw baselines or intervals. Playtime and session length differ. Only about a quarter of experiments in that report detected a positive playtime effect. |
| **Medium.** [Naavik’s 2023 Blade Ball teardown](https://naavik.co/digest/blade-ball-ugc-success/) described seven coins per knockout, a roughly 300-coin ability and a long wait at its estimated kill rate. **High.** [Nosniy’s RIVALS](https://www.roblox.com/games/17625359962/RIVALS) advertises keys, contracts and visible streaks. | Tie immediate feedback to a skilled play, give a novice purchasing power even in defeat, and let accomplished players display *how* they play. Historical prices carry no evidence of an optimal grind. |
| **High.** [Rocket League Season 20](https://www.rocketleague.com/news/rocket-league-patch-notes-v2-56-season-20-live) made five weekly challenges available to everyone and documented match XP and win bonuses. [Clash Royale](https://support.supercell.com/clash-royale/en/articles/daily-battle-rewards-3.html) gives early battle bonuses alongside win chests. | Separate participation, performance and weekly progress. A player can finish the daily even on the weaker team. |
| **High.** Brawl Stars combines [daily win reveals](https://support.supercell.com/brawl-stars/en/articles/drop-chances.html), [quest rerolls and pass XP](https://support.supercell.com/brawl-stars/en/articles/quests-3.html) and [timed community events](https://supercell.com/brawlstars/en/blog/community/keepbrawlalive-community-event/). | A reveal gives a match a punctuation mark. Reveal a play the team actually made. Give players multiple ways to complete the same quest without reroll menus. |
| **High.** [Fortnite’s change to Battle Pass exclusivity](https://www.fortnite.com/news/change-to-item-exclusivity-in-future-fortnite-battle-passes?lang=en-US) allows eligible items to appear in the shop after at least 18 months, without guaranteeing it. | Seasonal themes can come back. Rotate the spotlight daily and keep the whole catalogue available. Skip an expiring paid pass until we can sustain fresh content. |
| **High** for availability of [Roblox login, streak and playtime rewards](https://create.roblox.com/docs/resources/feature-packages/engagement-rewards). **Medium** for player sentiment. [Frommel & Mandryk’s 178-person survey](https://doi.org/10.1145/3549489) found motivation alongside obligation and fear of missing out. | A login can show something fresh for free. Pay for playing. Preserve progress through absences and give a clear stopping point. The survey cannot establish a retention effect in Roblox children. |

[Roblox retention](https://create.roblox.com/docs/production/analytics/retention), [onboarding](https://create.roblox.com/docs/production/game-design/onboarding) and [engagement](https://create.roblox.com/docs/production/analytics/engagement) give useful diagnostics **(high)**. Check first-session exits and comprehension for D1, visible progress for D7 and reasons to revisit for D30. **Low** confidence that any specific daily, shop timer or pass raises D7 or D30 here. I found no transferable controlled estimate for those outcomes. [Discovery](https://create.roblox.com/docs/discovery) considers repeat play days, intentional co-play and playtime, with the latter signal capped at 60 minutes per user per game per day. Padding the vote or paying people to idle wastes the very minutes in which they could learn the sport.

## 2. The pitch

**Make the assist the collectible.** You knock the bomb loose. Blue’s other rookie scoops it up with 2.1 seconds left and scores at 0.4. The goal sweep ends. A strip reads **YOU stole → MIKA scored · 0.4s left**. At Results your hammer gets a little two-link engraving. Tomorrow that exact play is still on your card.

Ship the Relay, levels, earned coins and two reactive hammer finishes first. Trial movement alternatives later. Keep Robux out of competitive access. In a one-hit sport even a small paid timing edge can decide the whole possession.

### What counts as a Relay

Use the server’s existing pickup, hammer elimination, successful block and goal events. One chain per goal, with different players at the two ends.

| Play | Exact condition for the helper |
|---|---|
| Steal → Score | Knock out the carrier. A teammate makes the very next pickup within 3 live seconds and scores on that uninterrupted carry. |
| Clear → Score | During the scoring carry, knock out an enemy within 18 studs of your carrier, at most 4 live seconds before the goal. |
| Shield → Score | Block a swing or slam within 18 studs of your carrier in that same 4-second window. |

Count distance at resolution. Keep the earliest qualifying helper per distinct teammate, break ties by roster slot and show both if present. Credit each helper and the scorer once per linked goal. Clear on a new opposing possession, explosion, goal or match end. A drop ends that carry’s assists. A new carrier K.O. can start a fresh steal. A fallen helper keeps credit. No second payment for being both shield and clear.

The scorer gets the normal goal payout. Helpers get one bonus each. Everyone involved earns the shared stamp. A solo goal still earns full goal credit. Show bot partners with a CPU mark. Store only play type, role, final fuse tenths and score on the personal card. Names appear only in the current match. Pin one favourite and keep the latest. No replay capture, chat or friend requirement.

**Why here?** The 12-second fuse survives steals, the carrier moves at 23.4 studs/s and loses the hammer, parry and dash. A path cleared by someone else matters. The [original report](research-report.md) anticipated two hits and a slower carrier. Use [Config](../src/shared/Config.luau) and [combat](systems/combat.md) today, including 18-stud reach despite the older 16 in the README. Never pay for letting the fuse run down. A photo finish at ≤1.5 s changes the card art only.

## 3. What the player sees

| Moment | Experience |
|---|---|
| First 0–10 seconds | A blank steel band on the starter hammer stamps itself with the player’s number **01** in the existing How to Play illustration. One line under the objective reads **Finish a match to choose your first finish**. No extra tap. The first vote can lock in 1.5 s. If the pitch is occupied, offer Practice with the same finish preview immediately. |
| First live action | The first pickup lights the band. A real block or K.O. adds a tiny **+2 ◉** to the existing personal confirmation. A steal combines into **STEAL +5 ◉** while both awards remain available. Show actual capped deltas only, marked pending until Results. No new sound over fuse ticks or off-screen warnings. |
| First finish, even a loss | In the existing six seconds of ROUND STATS, the personal footer fills the XP bar, stamps **LV 2**, then opens a steel case showing two named choices. One tap equips either free finish. Ignore it and the choice waits indefinitely. Keep the stats and awards visible. |
| Next games | **Relay 1/3 · Finish two more or link a goal next game**. Completing the strip reveals the team play, or a personal match stat if there was no link. Show the exact balance toward one pinned purchase. No forced shop visit or extra intermission. |
| Return | The pinned play appears on the lobby locker beside today’s free movement trial. A small preview shows tomorrow’s trial. No claim screen. |

Place **Locker** on the existing menu rail, beneath the vote panel. Support M, Y and tap, preserve ChatClear, controller focus and the ready button. Let players browse in practice without voting. Close panels on countdown, retaining selection. Show one title in the VS plate. Leave RUSH LEGENDS and its wins podiums alone. Keep the centre, kill feed, fuse and touch buttons clear. Collapse repeated gains into one line for 0.8 s. Give reduced-motion users a static stamp and a readable ledger in the locker. No need to linger through Results to collect.

## 4. One wallet and a permanent level

All payouts below are for eligible finishes. No conversion of ROUND STATS score, carry seconds, awards, streaks or deaths to currency. Never deduct on a loss.

| Source | Coins | XP | Per-match limit |
|---|---:|---:|---|
| Finish | 20 | 60 | Once |
| Each full 30 s of Live including sudden death | 5 | 10 | 6 |
| Enemy hammer or slam K.O. | 2 | 4 | 4 victims total |
| Carrier steal, on top of K.O. | 3 | 6 | 2 |
| Successful parry, including Bash | 2 | 4 | 2 distinct windows |
| Goal | 6 | 12 | 3 |
| Relay helper | 4 | 8 | 2 |
| Win | 5 | 10 | Once |

Pool the five action rows in event order, cap at **20 coins / 40 XP** combined. Pay partial final deltas. Wins sit outside the cap. This keeps an exceptional game rewarding without making the weakest opponent the best source of income. The time component softens the difference between quick sweeps and long contests. [Local bot tests](systems/combat.md) averaged just 57 seconds in one six-game sample at the current respawn delay. Human pacing is unknown.

| Before daily and weekly extras | Coins | XP |
|---|---:|---:|
| 57 s loss, no scoring actions | 25 | 70 |
| 90 s loss, 2 K.O.s, 1 of them a steal, 1 block, 1 assist | 48 | 116 |
| 90 s win, 1 K.O., 1 block, 1 goal | 50 | 120 |
| 180 s win at action cap | 75 | 170 |

**Curve.** Start at level 1. First promotion costs 60 XP. From level L ≥ 2, the next costs 160 + 40 × (L − 2), capped at 600. Carry overflow, grant every crossed reward once, never reset. Each level updates the numbered band. Every fifth adds a selectable border variant, using repeated patterns and the earned numeral. No coin inflation from levels.

| Level | Total XP | Games at 120 XP | Extra milestone |
|---|---:|---:|---|
| 2 | 60 | 1 | Pick Rivet or Echo |
| 3 | 220 | 2 | Pin a highlight on the VS plate |
| 5 | 660 | 6 | Brass grip |
| 10 | 2,460 | 21 | Home Team title |
| 20 | 8,220 | 69 | Etched gauntlet trim |
| 30 | 14,220 | 119 | Animated locker plate |
| 50 | 26,220 | 219 | Foundry captain finish |

Then keep counting with a new engraved star every 10 levels. XP measures experience. Keep it out of team strength calculations.

### The return loop

- **Every three marks, forever.** One mark per eligible game, one extra if involved in any Relay that game. At three, stamp a strip and carry overflow. Each strip advances the engraved link count on the hammer. Preserve partial strips between sessions. No tradable pieces.
- **Daily.** First eligible finish gives 40 coins. Once per day, earn 20 more for a Relay, two successful blocks or three finishes, whichever comes first. Show the closest route. Each day spotlight one of the routes with a short animated example. All three stay valid. Pay automatically.
- **Weekly.** Finish four strips during the week for 120 coins, achievable in 6–12 matches from empty. Keep unfinished strips when the weekly counter rolls. Give the first three distinct days with an eligible finish each a permanent rivet on the locker plate. Missed days never remove one. Each 12 lifetime rivets changes its frame.
- **Timing.** Server UTC midnight and Monday midnight. Use match start for both keys, process in order, show reset in local time. A match straddling midnight pays against its original day. Rejoining never refills an award.
- **Seasonal.** Every four weeks feature a new card design for a week, starting with a Foundry night shift. Stamp it by finishing two strips. Afterwards the same target remains selectable in the archive, one design active at a time. No separate queue, currency or lost paid tiers.

**Mastery beyond spending.** In each eligible match light up to three permanent counters once each. Runner needs a goal or a net 20-stud advance toward the enemy pad in one carry. Guard needs a steal or successful block. Wing needs a helper credit. At 3, 12 and 40 qualifying matches per role unlock a shaft icon, a title and a reactive inlay usable on any skin. At 12 in all three unlock the interlocked crest. Display which play earned each mark. No need to equip a track or fight a teammate for the last touch. Watch Wing completion closely. If rare, let a clear followed by 20 studs of teammate advance count for mastery even if the run ends short.

### Prices and pacing

| Permanent sink | Coins | Effect |
|---|---:|---|
| Other starter finish | 100 | Rivet punches a brass dot into the grip on a K.O. Echo sends a ripple along the shaft on a block. First choice free, second purchase waits for that choice. |
| Movement replacement | 150 each | Four options below, once balanced |
| Kiln | 450 | Hairline seams fill like molten brass after a steal, then cool |
| Turnstile | 900 | An inset mechanical counter flips once per team goal |
| Constellation | 1,800 | A linked goal draws the helpers’ stars into the scorer’s star on the results hammer |
| Crown | 3,600 | A miniature version of the lobby crown unfolds around the hammer in a victory pose |
| Collector plates | 600 each | Six permanent patterns for the pinned play, freely swappable |

Keep the neutral surfaces distinctive at rest. Preserve team-painted parts, pose, grip, silhouette, hit timing, collision, camera coverage, danger red and carrier outline. During Live animate only the owner’s existing surface for ≤0.35 s after confirmation. Mirror it on the visible grip in first person because the head is often off-screen. Show shared flourishes at Results or in the locker, including for the scorer whose hammer was hidden. No opposing particles, lights, extra flashes or sound cues. Low spec gets static inlays. Fall back to the code-built hammer.

**Check the arithmetic.** At the illustrative 50 coins / 120 XP game, three games give 210 coins with both dailies, enough for a move with 60 left. At 25 coins per game with no actions, three give 135 and four give 160. Level 2 still comes in game one. At 90 live seconds plus 3 countdown, three 3-second pauses, 6 results and 1.5–15 seconds voting, three cycles take roughly 5½–6¼ minutes, excluding load and waiting for the current match.

A 30-day illustration starting Monday with four such games daily yields **14,400 XP, level 30 and 8,280 coins** before spending (6,000 from matches + 1,800 daily + 480 for four full weeks, assuming no linked goals for strip timing). All four moves, the other starter and four higher-priced coin finishes cost 7,450. There is room for one plate. A two-day-a-week player over four weeks at three games per day earns 1,680 before weeklies, enough for all moves and Turnstile. Neither example predicts actual behavior. A heavy player will exhaust the shop. Let balances accumulate, track unspent coins and add visible plate sets if demand exists. Never devalue saved coins to cover a content shortage.

## 5. Should coins buy a different dash?

**Yes, after a free test.** One slot, Q / X / existing touch Dash button. Lock the selection at roster creation. All moves free in Practice. Once released, offer one free live loan per day on a four-day rotation, unlimited matches that day. Keep an owned fallback when the loan ends. No Robux shortcut, upgrades, extra charges or loadout swapping after seeing opponents. The free default remains the only full-distance protected burst with a direct lunge.

| Move | Motion in studs/s × seconds | Protection from press | Cooldown | Trade and counterplay |
|---|---|---:|---:|---|
| Dash, free | 70 × 0.18 = 12.6 studs | 0.12 s | 8 s | Current skid and momentum lunge. Strong all-round choice. |
| Sprint | 60 × 0.26 = 15.6 | 0 | 9 s | Race to a loose ball. Straight gold chevrons, vulnerable the whole way. Can skid after, no direct lunge. Intercept the line. |
| Brace | 30 × 0.20 = 6 | 0.16 s | 9 s | Hold position against an early hit. Folded shoulder cue. No counter-stun, skid exit or lunge. Delay the swing and catch the short exit. |
| Cut | 50 × 0.10 forward along input, then 50 × 0.12 perpendicular = 11 path, 7.8 net | 0.08 s | 8 s | Dodge around a defender. Turn toward pitch centre, ties turn right. Bent arrow shows the chosen turn immediately. Can lunge, no skid exit. Cover the inside. |
| Shuffle | 45 × 0.16 = 7.2 | 0.06 s | 5 s | Frequent small corrections. Two short boot stripes. Can skid after, no direct lunge. A broad swing can still catch it. |

**Shared rules.** Keep the hammer K.O. refresh and everyone’s goal refresh. Never stack charges. Use the existing Dash gates, including recovery, stun, miss lock, wall-kick airtime and carrier ban. Bash stays on swing. Use horizontal input with facing fallback. For replacements, lock swings, parry, skid and new moves through the listed motion. No skid exit means an extra 0.30 s skid lock. No direct lunge clears old skid/dash grace. A newly started legitimate skid can still produce its normal lunge. Test that combination as part of balance.

Compute endpoints and Cut’s side on the server at press. Stop the whole path on first wall contact with the existing 1.5-stud clearance. Announce the path and duration, use the actual clipped endpoint for momentum. Cancel remaining replacement motion, protection and momentum on pickup, stun, death, rescue or reset. Never carry excess speed into a scoring pad. Preserve the server’s carrier checks. Show the move icon in VS, on use and beside its cooldown. Keep the carrying lock visible.

**Bots and fairness.** Give all combatants the same move definition, cooldown, collision rules and cues. Test bots with the same selections through Combatant. Sprint for chases, Brace for threatened positions, Cut for dodges with clear space, Shuffle for small spacing errors. Retain reaction delays and lapses. No perfect reads of future input. Start with Shuffle and Sprint. Keep Cut in practice if the turn surprises touch users or drifts at 200 ms.

Randomize free trials with consenting testers swapping sides and moves on matched rosters. Compare player-paired win differences against Dash, separating bot-heavy, human, phone and high-ping matches. Aim for a 95% interval inside ±3 percentage points before selling for coins. Small samples mean keep trials free. Check first pickup share, post-move K.O.s within 1 s, dodge rate and goals per minute. Investigate a >10% relative swing in any before release. Disable a dominant move and refund its paid coin price once on retirement. This is the most expensive uncertainty. If the sport reads worse, ship with Dash alone.

## 6. Integrity and platform constraints

### Who earns

- Only a rostered human in a completed public Team2 match, present through the deciding live instant. Settle after the winner is fixed, including anyone currently down. No waiting through the goal pause. Practice, private testing, bot-only simulations, forfeits, AFK removals and early departures earn zero. Explain this before play. A disconnect before the decision loses this match’s pending payout, never prior earnings.
- Keep the existing 10 s warning and 15 s removal. Separately divide controllable live time into 10 s windows, excluding death, stun and forced motion. Count a window with a verified action outcome or at least 6 studs of voluntary displacement near play (within 30 studs of bomb, carrier or contested goal). Require half of full windows rounded up, minimum one. For shorter games use the one partial window. Count an actual goal, steal, block, K.O. or linked assist in a partial window too. Monitor false denials for rookies and defenders. Run this check silently before enforcement.
- Five bots filling a public match still count. The solo human is helping seed the server. Never add a human-opponent multiplier that makes an idle alt valuable. Pay combat bonuses against a given opponent at most twice per match per category, one block per window. No transfers, gifting, referral coins or cashable rankings. Persist a rolling ceiling of 600 **base match coins** per 10 minutes across servers, excluding milestone bonuses. Flag excess for review, disclose the limit and keep XP. Repeated reciprocal feeding and implausibly fast sweeps warrant review, never an automatic ban from one pair of friends. Track solo earnings per active minute alongside full teams.
- The server derives awards from resolved events, never local effects, the client’s tally or a screenshot. Deduplicate event IDs and settlement. Validate gear IDs, ownership, permitted state and price server-side. Rate-limit and type-check every intent through Net and the existing server boundary. Keep balances private.

### Roblox checks • high confidence in the cited documentation

| Constraint | Decision |
|---|---|
| [Paid random items](https://create.roblox.com/docs/production/monetization/paid-random-items) | The case shows exact choices. No random grant or trading. If Robux, purchasable coins, keys, rerolls or purchased luck ever feed chance, disclose all final outcomes and true numerical percentage odds before spending, totaling 100% subject to the documented rounding rule. Update for ownership and boosts. Query PolicyService:GetPolicyInfoForPlayerAsync per player, block paid draws when ArePaidRandomItemsRestricted is true or lookup fails, and respect IsPaidItemTradingAllowed for any future trading. Offer fixed choices to everyone. |
| [Passes](https://create.roblox.com/docs/production/monetization/passes) and [Developer Products](https://create.roblox.com/docs/production/monetization/developer-products) | No sales in MVP. Later test one 99 Robux base-price Foundry Supporter pass for a brushed-steel finish and a locker pose. Show the player’s actual platform price and preview. Verify entitlement server-side. Active trials can return true for UserOwnsGamePassAsync, so check Owned via GetPassOwnershipAsync for permanent grants. Repeatable products would need server ProcessReceipt, durable PurchaseId deduplication with the grant, retry until saved, never prompt-close credit. Skip them. |
| [Monetization guidance](https://create.roblox.com/docs/production/monetization) | Keep purchases deliberate, in the locker only. No fake discounts, pressure on minors, offers after losses, timers blocking play, paid streak repair or purchase prompts during voting. |
| [DataStore limits](https://create.roblox.com/docs/cloud-services/data-stores/error-codes-and-limits) and [updates](https://create.roblox.com/docs/cloud-services/data-stores) | Name, scope and key each max 50 characters. Serialized value max 4,194,304 per key. Standard experience budgets per minute are 300 + 40 × concurrent users for reads and 300 + 20 × concurrent users for writes. UpdateAsync spends both. Check available server budgets too. Six players at one settlement each per minute add six reads and six writes before joins, purchases, retries and existing stats. |
| [Right to be forgotten](https://create.roblox.com/docs/cloud-services/data-stores/right-to-be-forgotten) | Use standard BR_Progress_v1 with key `u_{UserId}` in global scope. Configure and test deletion templates for it, BR_Lifetime_v1 and all three ordered boards (bare `{UserId}`). Avoid embedding other users’ IDs in highlight history. |

**Save boundary.** [PlayerStats](../src/server/PlayerStats.luau) merges positive increments and publishes ordered totals. Leave it intact. A spendable balance needs a separate atomic record containing schema version, XP, coins, unlocks, equipment, role counts, strips, calendar flags, recent coin buckets and bounded highlights. No retroactive money from old totals.

Serialize per player. Acquire a renewable session lease with a fencing generation. Within it tag each operation with a monotonic sequence. Use a pure non-yielding UpdateAsync transform to reject stale generations, duplicates and gaps. Commit payout, milestones and daily flags together. Debit and unlock together. Retry the same sequence with backoff, confirm the stored result before showing spendable credit. Flush on leave and shutdown. If loading fails, allow play with a clear saving warning, disable spending and retry queued results while connected. Never overwrite with defaults. A crash before durable settlement can still lose pending rewards. Track it.

## 7. How to find out whether it works

Start with the [README kill test](../README.md) of 8+ humans and 10+ games. Observe unprompted requeues, phone scoring and whether players can explain the goal. Fix confusion or poor inputs first. The old report’s 25% D1 is a local hypothesis. Compare with relevant Creator Hub cohorts once traffic exists.

The [current telemetry](systems/telemetry.md) logs matches and keeps ten summaries. Add server [economy and funnel events](https://create.roblox.com/docs/production/analytics/event-types) for join → first Live → first contribution → finish → saved grant → equip → next Live → third finish. Track each source, sink and ending balance. Include no-action losses and players who never reach Live.

| Decision | Experiment and primary measure | Failure signal |
|---|---|---|
| Session length | Same rewards, plain summary vs visible next strip. Compare median active Live minutes per first session. Check mean session length and second Live within 90 s of Results. | More menu time, unchanged play or extra exits after losses |
| D1 | Same free finish, visible first-match preview vs reveal only at Results. Compare next-day return among all new joins. | Worse first-match entry, especially touch |
| D7 | Daily with flexible weekly strip target vs same available weekly value spread over first finishes. Compare day-seven return. | More one-and-done visits, fewer completed games per week |
| D30 | Visible three-role roadmap vs identical awards surfaced only when earned. Compare day-30 return. | More possession hoarding, fewer team goals or more quits by new opponents |

Use [stable randomized assignments](https://create.roblox.com/docs/production/experiments) where available. Run one change at a time, plan sample size from baseline and minimum worthwhile lift, cover two weekly cycles and wait for cohort maturity. Count exact-day returns, including non-buyers. Report 95% intervals and split diagnostics by device, acquisition and bot share. At low traffic, use observations to fix friction and leave uplift unknown. Roll back on duplicated debits, obscured threat cues or a credible drop in match completion. Investigate if more than 10% of eligible three-game newcomers cannot afford their first move by game four before optional spending.

## 8. Build order

Rough person-days for one experienced contributor, including simple surface art and QA. Excludes time waiting for cohorts or bespoke meshes. Each row can stop independently.

| Phase | Effort | Exit test |
|---|---:|---|
| Baseline | 2–3 | Measure joins, requeues and Relay frequency without rewards. Review ten human games for missed helpers. |
| **Shippable MVP** | **10–15** | Durable settlement, levels with numbered bands, action payouts, basic Relay strips, daily 40/20, two starter finishes, Kiln, locker and Results footer. Rejoin after buying, repeat a settlement, simulate outage, finish across midnight and verify both camera views. |
| Return and mastery | 6–9 | Weekly, pinned plays, role counters, remaining milestone cosmetics and catalogue. Check economy after two cycles and test archive rollover. |
| Free movement lab | 6–9 | Shuffle and Sprint with bots, practice and live trials. Test walls, pickup mid-move, resets, slide-jumps, skid takeover and lag. |
| Conditional expansion | 8–13 | Brace and Cut, loan rotation and coin ownership only for cleared moves. Validate controller, phone, paired balance and retirement refund. |
| Optional sales | 2–4 | Pass entitlement, price and trial checks. Ship only after players use earned finishes voluntarily. |

Put tunables in Config, pure scoring, calendar, spend and movement rules in shared Rules with Lune tests. Include simultaneous trades, multiple helpers, capped actions, failed purchases and stale sessions. Verify server wiring and UI separately. If scope tightens, keep the helper stamp and cut the movement lab first.

## 9. Self-scores

Ten means strongest, with ten for build cost meaning cheapest to ship.

| Dimension | /10 | Reason |
|---|---:|---|
| Daily return | 8 | A fresh trial and achievable daily, with repeat novelty dependent on content |
| Session length | 8 | Two or three games tell a complete story, but auto-queue already does some work |
| Instant gratification | 9 | Immediate stamp, visible contributions and guaranteed first promotion |
| Fairness | 9 | Zero paid power, with movement and solo farming still to validate |
| Build cost | 6 | Existing match events and surfaces help. Durable spending and four movement options are substantial. |
