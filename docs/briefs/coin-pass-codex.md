# Brief: real coin packs and the 2x Coins pass (Codex, same session as left-rail-codex.md)

Rowan: "add the 2x coins pass there too, and make them actually work. create the products for now, we can adjust the prices later."

The products now exist on universe 10783721585, all OFF SALE until this code is published:

| Config entry | coins | productId | price now (never hard-code it) |
|---|---:|---:|---:|
| 1,000 Coins | 1000 | 3746449822 | 99 |
| 2,750 Coins | 2750 | 3746449834 | 249 |
| 7,000 Coins | 7000 | 3746449840 | 599 |
| 16,000 Coins | 16000 | 3746449845 | 1299 |
| 2x Coins (game pass) | | 2126142438 | 149 |

1. Put these ids and amounts in `Config.Progress.CoinPacks`, and `Config.Progress.CoinPass = { passId = 2126142438, ... }`. An id of 0 still means "not for sale".
2. The card shows the live price. If Roblox says `IsForSale` is false, or the lookup fails, the card says so and can't be pressed; retry failed lookups with a delay and refresh when the panel reopens.
3. Add the 2x Coins pass to the coin shop as its own, clearly different, prominent card (one-time, permanent). Owned: show OWNED. State exactly what it does: doubles the coins you earn in matches.
4. The pass, per `docs/proposals/gamepasses.md` (read its "Decided by Rowan" note first; the skin-only balance and the courtesy-credit ledger are dropped):
   - One wallet. B = finish + win + capped actions. An owner gets +B coins as its own payout line, "2x coins". First win, friend boost, quests, level rewards, gifts and codes are NOT doubled, and it gives no extra XP.
   - The bonus goes through `ProgressRules` (pure, tested) and is the same for live and pending payouts: record ownership with each match summary, like `friends`.
   - Ownership is checked on the server only: `UserOwnsGamePassAsync` with pcall and backoff on join, cached per session; a server-side `PromptGamePassPurchaseFinished` for this pass id and player turns it on at once, and a late stale false must not undo that. Never trust the client. A purchase mid-match counts for that match.
   - If ownership is still unknown at match end, retry briefly off the match thread before paying the bonus; the normal payout must never be delayed or lost because of it. Pay the bonus at most once per match.
   - The snapshot tells the client whether the pass is owned, so the shop and the rewards screen are right.
   - In-match coin pops must not disagree confusingly with the payout: keep them at base value and show the bonus on the results screen.
5. Tests for the pure parts: owner and non-owner, first win, friends, capped actions, unfinished match, pending payout.
6. Update the docs you touched, and mark the pass as built in `docs/proposals/gamepasses.md`.

Same rules as the first brief: no commits, no Studio, stay in scope, tests and selene clean, short report at the end.
