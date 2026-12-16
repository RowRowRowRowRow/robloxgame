# Brief: hammer cases (Codex, gpt-6.3-astra, same session as hammer-rarities)

Branch / worktree: `codex/hammer-cases` in `../robloxgame-codex-hammers`

## What Rowan asked for (their words)
> i was thinking we add cases, and players roll for them instead of buying them
> i want them to be alot more accessible and common
> build it. no pity system for legendaries. just coins for the duplicates, no free rerolls or cases. then, a premium case with boosted odds for only robux. cases should be displayed in the lobby. and then their odds should pop up above them. then add with the option E to purchase, displaying the price.

Hammers on sale today can no longer be bought directly. They come from cases. Abilities stay direct purchases and never appear in a case. What players already own stays owned.

## Numbers (all in `Config.Progress.Cases`)
| | Hammer Case | Premium Case |
|---|---|---|
| Cost | 250 coins, or a free case | Robux only (developer product) |
| Common / Rare / Epic / Legendary | 50 / 32 / 14 / 4 % | 0 / 50 / 35 / 15 % |
| Duplicate pays (coins) | 50 / 75 / 125 / 200 | - / 200 / 400 / 800 |

- Roll the rarity, then a hammer evenly within it. Contents: every released Common to Legendary hammer, including Ember, Frost and Thunderclap. Never Classic, Core Breaker, Rink Captain or Victory Lap. Derive contents and per-item odds from Config, so a new hammer joins by itself. A rarity with a chance but no released hammer is a config error a test must catch.
- **No pity, luck boost or guarantee.** Odds never depend on the player. Duplicates pay coins only, never a case or a reroll.
- **Free Hammer Cases:** 3 once per profile (existing profiles too), 1 per level gained, 1 for finishing all three daily quests (once a day; a quest reroll must not allow a second). Show them on the match results with the other rewards.
- Premium product id: use 0 for now (disabled and shown as COMING SOON). Claude fills it in. Never hard-code its price: show the live one as the coin shop does.

## Roblox paid random item policy (must hold)
Coins are sold for Robux, so a coin case counts as a paid random item.
- Before any purchase the player sees the real percentages. The floating sign shows the odds per rarity. A control labelled with the word **Details**, next to the purchase prompt, opens the full list: every hammer with its own %, and what duplicates pay. Displayed numbers come from the same table the roll uses, and add to exactly 100 (if rounded, say so in the text).
- Check `PolicyService:GetPolicyInfoForPlayerAsync` on the server (pcall, retries). While `ArePaidRandomItemsRestricted` is true **or still unknown**, refuse coin and Robux cases on the server and don't prompt for the product. Free earned cases still work for everyone. The sign explains this plainly and shows no purchase price. Put the state in the snapshot.

## In the lobby
- Two cases on pedestals in the lobby, clearly different, premium more impressive. Place them where players walking from spawn see both, without blocking the routes to the practice gate, leaderboard or arena gate, or overlapping `LobbyCollision` boxes. Give the pedestals collision. Report the positions.
- The odds sign pops up above a case when you come near (short scale pop; respect reduced motion) and hides when you leave. Rarity colours from `HammerSkins.Rarities`. It must be readable on a phone and not sit behind top-of-screen UI.
- A ProximityPrompt on **E** whose text shows the price: "250 coins", the live Robux price, or "FREE (3 left)" while the player has free cases. Follow the existing Prompt key binding, gamepad key (`Config.Controls.PromptGamepad`) and touch. These prompts are per player, so set the text on the client. A second prompt with another free key opens Details.
- If free cases are left, E uses one. The client states which payment it showed ("free" or "coins"); the server refuses if that no longer holds, so coins are never spent when the sign said FREE.
- Details panel: full odds, owned hammers marked, OPEN, and OPEN 5 (coins only, 1,250, refused whole if short).

## Opening
- The server decides the result before anything is shown. Then a short reel of hammers slows down on the real result, and the won hammer turns in 3D with the rarity title pop (reuse `HammerPreview` and the locker's title). Duplicate: say so and show the coins. Buttons: EQUIP (new hammers) and OPEN AGAIN with its price. About 3 s, skippable at once; reduced motion goes straight to the result. OPEN 5 shows one reel and then five results.
- Never show near misses that the reel fakes on purpose: fill the reel by sampling the real odds.
- Reuse existing sounds; list any you would like made.
- If a match starts, the player dies or the menu closes mid-reel, the result is already theirs; close cleanly.

## Server rules
- Pure logic in `src/shared/Rules/CaseRules.luau` (time-free, random numbers passed in) with tests. Use a server `Random`, never the client.
- Cost and result are applied to the profile in the same step and saved in the same write, so a failed save can't keep one without the other. Follow the existing `notsaved` rule: never spend what can't be saved.
- **Premium purchases must never be lost or granted twice.** Extend the receipt path: the confirmed receipt adds one saved premium credit, then the server opens it at once if the player is still there. A credit left over (disconnect, match started) stays saved, and E on the premium case opens it without a new purchase. Mind that `save` merges only the purchase part into the live profile after the write (`s.profile.coins += ...`); premium credits need the same care against changes made while it yielded. `coinPack` validation must keep rejecting unknown and duplicate product ids across both catalogues.
- New remotes in `Net.luau`, type-checked and rate-limited in `init.server.luau`. The server checks the player is in the lobby and near the case for prompt openings, one opening at a time, and that a match hasn't taken them. Opening again from the result screen follows the same checks.
- Server refuses direct purchase of any skin. `buy` still works for abilities.
- Normalize new saved fields safely: malformed, missing (gives the 3 free cases exactly once), huge.
- `UnlockAll` accounts own everything, so every roll is a duplicate for them. That's fine.

## Elsewhere
- Locker: unowned case hammers show FROM CASES instead of a price, with their chance in the Hammer Case. The button closes the locker and points to the cases.
- Rename the coin pack label "Coin Case" to "Coin Chest" (keep its id and product id).
- Update `docs/systems/hammer-skins.md`, `docs/systems/ui.md`, and add `docs/systems/cases.md`.

## Art
Model both cases in Blender in our style (industrial sport equipment, see `docs/ART_DIRECTION.md`): a hinged lid that can open, the Hammer Case in dark metal and warm white, the Premium Case richer with core gold. Script in `art/scripts/hammer_cases.py`, `.blend` in `art/blender/`, FBX in `art/exports/cases/`, renders in `art/renders/cases/`. Lid as separate meshes with a stated hinge, under 6,000 triangles each. Keep paints below the arena bloom: pale colours wash out (compare `Config.Palette.IvoryPaint`). Asset ids start at 0 in Config with a decent code-built fallback.

## Files you may change
`src/**`, `tests/**`, `art/**`, `docs/systems/**`, this file. Not `build/`, `BombRush.rbxl` or other docs.

## Acceptance tests to include
Odds sum to 100 for both cases and match a large seeded sample; each payment type; not enough coins; OPEN 5 atomic; duplicates pay the right coins and nothing else; excluded hammers never drop; free cases from profile migration, levels and quests, once each; restricted and unknown players refused for coins and Robux but not free; receipt replay, save timeout after commit, leaving mid-save, and credit kept when not opened; spending during a yielding save; direct skin purchase refused.

## Rules
Same as `docs/handoff/hammer-rarities.md`: CRLF, tests and selene must pass, no commits, pushes, uploads or Studio. Work in this order: rules and server with tests, then client, then art. Append `## Codex report`: decisions, case positions, what is unverified, anything you disagree with.
