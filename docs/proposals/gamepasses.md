# Passes for Bomb Rush

> **Decided by Rowan, 15 December 2026.** The 2x Coins pass uses one ordinary wallet. Bonus coins buy both abilities and skins. Rowan accepted the earlier access to abilities in exchange for a simpler pass. Only base match coins double. The pass has its own payout line.

**Built, published and on sale since 2026-12-15.**

## 2x Coins

Pass `2126142438` and the four [coin packs](../PROGRESSION_COMPARISON.md#coin-packs) are configured for universe `10783721585`. The pass is a one-time permanent purchase. The [shop](../systems/ui.md#left-rail-and-coin-shop) displays the player's Roblox price and only opens a purchase prompt on an explicit selection.

## Match payouts

- `Progress.matchEnd` records eligibility, the UTC day, friend count and pass decision for each match. An unfinished match or fewer than three accepted actions earns nothing. Matches queued during profile load keep their original decisions.
- Base coins are 20 for finishing, 30 more for winning and up to 60 for actions after bot discounts and caps. First win adds another base payout with XP. Friend boost applies to base and first-win coins and rounds once, halves up. Owners get one more copy of base coins as **2x coins** with zero XP. The bonus never increases any other payout.
- For a first win with two friends and no action coins, the server pays 50 base + 50 first win + 20 friend boost + 50 pass = **170 coins and 200 XP** before quests and levels. The in-match popups stay at base value.
- On join, the server checks `UserOwnsGamePassAsync` with backoff and caches the answer for this session. The matching server `PromptGamePassPurchaseFinished` success takes effect immediately. A purchase during play counts for that match. A purchase after the result starts with the next match.
- If ownership is unknown at the result, the server pays and saves normal earnings immediately once the profile is available. It retries ownership off the match thread for up to three seconds while round stats are visible. Confirmation adds the bonus once. When the window ends the server sends the report even if Roblox never answered. Unresolved matches receive no later credit.

## Release checks

Keep sales off until publication. Check owner and non-owner views, cancellation, regional prices, device layouts, purchase during play and rejoin in a controlled published test. Keep free trials off for this permanent pass. Roblox also reports trial access through the [pass ownership and purchase APIs](https://create.roblox.com/docs/production/monetization/passes). Only repeatable packs use the server's `ProcessReceipt`.

## Other proposed passes

Base prices are design estimates in Robux. Test comprehension before selling.

| Permanent pass | Price | What the player gets and why this price | Friend / first win |
|---|---:|---|---|
| Banner kit | 39 | Three selectable profile borders in the lobby. Smallest purchase for a small static detail. | Neither changes it, no payout effect |
| Lobby poses | 79 | Three previewable idle poses, more animation work and visibility than borders. Cancel on move or venue change. | Neither changes it, no payout effect |

Keep the two cosmetic sets outside combat, team colours and warning effects. All passes coexist. Keep all coin skins earnable free.
