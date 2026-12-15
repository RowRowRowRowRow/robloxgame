# Brief: left menu rebuild and coin packs (Codex, gpt-6.3-astra, max effort)

Read `CLAUDE.md`, `docs/art-direction.md`, `docs/systems/ui.md`, then `src/client/MenuUi.luau`, `ProgressUi.luau`, `TopBar.luau`, `CoreKit.luau`, `Icons.luau`, `ChatClear.luau`, `src/server/Progress.luau`, `src/shared/Rules/ProgressRules.luau`, `src/shared/Net.luau`.

Rowan's request (the attached image is another game's left menu): "i want the layout on the left to be like this, size wise. locker should be for skins only, then make abilities its own separate pad. separate levels and coins, and add a plus icon for coins that players can use to buy coins (dev products). dont add emote, trade or clans. adjust size of the icons based on importance, like skills should be bigger."

## 1. The left rail
Copy the image's arrangement and size hierarchy, not its blue slanted style: keep our Core Plate look (`CoreKit`, `Config.Palette`, existing icons).
Suggested sizes at 1x (adjust if it looks or fits better, but keep the hierarchy):
- LEVEL: its own slim plate (level and XP bar), separate from coins.
- COINS: a wide, prominent plate under it: coin icon, balance, and a clear green plus button at its right end that opens the coin shop. About 292 x 60.
- ABILITIES: the dominant pad, about 150 x 130, with a large icon and its label. It is the largest icon in the rail.
- LOCKER (skins only): second in importance, beside ABILITIES, about 132 x 76, icon clearly larger than the rest but smaller than ABILITIES.
- QUESTS: under LOCKER beside ABILITIES, about 132 x 44.
- PRACTICE and AFK: the smallest, side by side in a bottom row, about 140 x 42.
No emote, trade or clans. AFK keeps its current ON/OFF toggle; do not build an AFK world.

Behaviour to keep: hidden in matches; LEAVE PRACTICE; Hide UI; never overlapping the chat window (`ChatClear`) or an open panel; a compact fold on short or narrow screens and phones (every touch target at least 44 px after scaling); gamepad selection (sensible NextSelection links, the top bar links included); long balances (9,999,999) fit.

## 2. Panels
- ABILITIES opens its own panel with abilities only (trial, free pick, buy and equip all still work).
- LOCKER shows hammer skins only. No tabs for abilities or quests in it.
- QUESTS opens the existing quests panel. The top bar's existing quests entry keeps working.
- Wherever other code or text sends players to the locker for abilities, fix it.

## 3. Coin packs (developer products)
- `Config.Progress.CoinPacks`: an ordered list { id, coins, productId, label }, four packs, coins increasing with a better rate in bigger packs (sensible against item prices of 1,200 to 3,000). Product ids do not exist yet: use `productId = 0`, meaning "not for sale". Never invent ids.
- Coin shop panel, opened by the plus: one card per pack. The Robux price is read from `MarketplaceService:GetProductInfoAsync` (or the current equivalent), never hard-coded. Packs with id 0 show COMING SOON and can't be pressed. Pressing calls `PromptProductPurchase`. A purchase that cannot be recorded must not be offered: if the profile isn't loaded or isn't saving, say the shop is closed.
- Server: one `ProcessReceipt`, its own small module or in `Progress`, wired from `init.server.luau`. Requirements:
  - Coins and the receipt's PurchaseId are written together in the SAME locked profile save. Return `PurchaseGranted` only after that save is confirmed; otherwise `NotProcessedYet`.
  - Idempotent: a PurchaseId already in the saved profile returns `PurchaseGranted` without paying twice, also after rejoining, on another server, and when an UpdateAsync timed out but really committed. Study how `s.claim` and `save` already do this and reuse that shape. It must coexist with a pending claim, an in-flight save, a leaving player and shutdown.
  - Receipts persist through `normalize`, bounded to a sensible number, newest kept.
  - Unknown product ids, players who left, unloaded or unsaved profiles: `NotProcessedYet`.
  - The client is never trusted for the amount or the product. Bought coins do not count as match or quest earnings and are not boosted.
- Pure parts go in `Rules` with tests in `tests/run.luau`: pack lookup, deposit once per PurchaseId, bounding, normalize round trip, bad data.

## Rules
- Stay inside this. No commits, no Studio. Don't touch `BombRush.rbxl`, `build/`, or the unrelated untracked files. All colours from `Config.Palette` or `CoreKit`, tunables in `Config`. New files CRLF. `--!strict`.
- No placeholder art: use the icons already in `Icons.luau`; draw the plus from Frames.
- Run `lune run tests/run` and `selene src` (in `~/.rokit/bin`); both must be clean.
- Update `docs/systems/ui.md` (and a short note wherever progression is documented).
- Finish with a short report: files changed, decisions, test and lint results, anything unresolved.
