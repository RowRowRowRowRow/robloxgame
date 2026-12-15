# Passes for Bomb Rush

> **Decided by Rowan, 15 December 2026.** 2x coins is one ordinary wallet: the bonus coins buy abilities as well as skins. A little pay-to-win is accepted, in exchange for a simpler pass and a stronger reason to buy it. This overrides everything below about skin-only coins, separate balances and `skinCoins`. Keep the rest: B (base match coins) is doubled once, first-win and friend bonuses are added separately, and quests, levels, codes and gifts aren't doubled. Pay it as a normal payout line, "2x coins +50". The pass isn't built yet.

**Recommendation, 14 December 2026.** Start with the lobby cosmetics. Hold 2x until the server can prevent bonus coins buying abilities. Show the full benefit and a preview in the shop only. No loss prompts, countdown deals, random contents or prompts on join.

## What exists

At 8849ea8, `src/shared/Config.luau:976-1054` gives Dash and Classic free, one ability pick at level 5, three ability alternatives at 1,500 coins each and skins at 1,200 or 3,000. One wallet pays for both. Even a balanced sidegrade gives a paying player options sooner. `Rules/ProgressRules.luau:350-411,498-529` totals capped rows, doubles match coins **and XP** on the first win, then adds quests and grants levels. Friend boost is a concurrent brief, absent here.

## Proposed catalogue

Base prices are design estimates in Robux. Test comprehension before selling.

| Permanent pass | Price | What the player gets and why this price | Friend / first win |
|---|---:|---|---|
| 2x base match coins for skins | 149 | A second copy of base coins, usable only for hammer looks. At 50 per win a 1,200 skin takes 12 wins instead of 24 ignoring bonuses. Highest price for repeat value. | Adds one base copy independently of both |
| Banner kit | 39 | Three selectable profile borders in the lobby. Smallest purchase for a small static detail. | Neither changes it, no payout effect |
| Lobby poses | 79 | Three previewable idle poses, more animation work and visibility than borders. Cancel on move or venue change. | Neither changes it, no payout effect |

Keep the two cosmetic sets outside combat, team colours and warning effects. All passes coexist. Keep all coin skins earnable free. Show “50 regular + 50 skin-only” before purchase, separate balances afterwards. Add normalized nonnegative `skinCoins` to the existing profile. Spend these first on skins, standard coins only on abilities. No exchange or gifts. If two balances confuse testers, shelve 2x.

### Settlement contract

1. In `Progress.matchEnd` keep completion and three accepted actions as gates. Save the end day, friend count and pass decision with each summary, including queued payouts. Use the same pure calculation in live and pending paths.
2. B = finish 20 + win 30 if won + capped actions (0–60 after row rounding and bot discount). X = corresponding base XP. Add a separate first-win row B and X once per eligible day. Add friend coins once as floor(B × 0.10 × clamp(friends,0,3)), shown as “Friend boost +20%” for two. Coordinate this base and rounding with Job A before integration.
3. Add B skin-only for verified owners. Exclude friend and first-win additions, gifts, codes, quests, level rewards, tutorial and rest. No extra XP. Keep skin credit outside the regular line sum. Add quests then grant levels as today.
4. Example with no actions paying coins but three accepted inputs, first win, two friends and pass yields 50 + 50 + 10 = 110 regular, 50 skin-only and 200 XP before quests. Maximum from match rows with three friends is 253 regular + 110 skin-only. A skipped rewards animation changes nothing.

## Platform facts and proposed wiring

Roblox [passes](https://create.roblox.com/docs/production/monetization/passes) grant one-time privileges. [MarketplaceService](https://create.roblox.com/docs/reference/engine/classes/MarketplaceService) caches ownership, updates it on prompt completion and can lag purchases made elsewhere. Passes need no receipt callback. For any future repeatable developer products use a single server `ProcessReceipt`, persist PurchaseId and grant atomically before acknowledging, retry unresolved receipts. [Roblox purchase security](https://create.roblox.com/docs/scripting/security/client-server-boundary)

- Put pass IDs and enable switches in Config. In a server entitlement module connect `PromptGamePassPurchaseFinished` once before loading current and joining players. Run protected `UserOwnsGamePassAsync(userId, passId)` calls outside the match loop. Cache per session and ID with a generation counter. Discard stale replies and clean up on leave. Unknown blocks use and re-prompting. Retry with backoff and offer manual refresh for outside purchases.
- On an explicit shop selection use `PromptGamePassPurchase` for an allowlisted pass. Display current personalized price via client `GetProductInfoAsync(id, Enum.InfoType.GamePass)`, hide purchase on failure or off sale. Ignore cancellation. On successful **server** event check player and ID, invalidate stale reads and refresh ownership immediately. Enable cosmetics on confirmation. A verified change before settlement counts this match, later purchases start next match. Never trust client IDs, balances or success flags.
- For lookup outages record unresolved eligible base amounts by unique match ID in the locked profile, alongside regular settlement. Retry against ownership before another purchase prompt, clear on definitive false or consume once with skin credit on true. A later positive cannot prove historical ownership, so explicitly allow that bounded courtesy credit for unresolved matches only. Deduplicate retries. Test late loads, double callbacks, offline refresh, stale false, quest/level exclusions, two wins across midnight and ability purchases with only skin funds.

## Rowan's manual steps

Publish the experience under its intended owner. In Creator Dashboard select the experience, Monetization → Passes, create each approved pass with original icon and exact scope, copy each pass ID into the integration handoff. Keep sales off until both award and display paths work. In Sales set base prices, review regional pricing and listing visibility, then enable approved items. Check owner/non-owner, cancellation, device layouts and rejoin in a controlled published test before promotion. No pass or sale was created here.
