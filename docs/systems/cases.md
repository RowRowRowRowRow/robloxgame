# Hammer cases

Hammers come from cases, not direct sale (Rowan, 2026-12-16). Abilities are still bought directly and are never in a case. Numbers: `Config.Progress.Cases`. A hammer is in the cases when its item has `case = true`; Classic, Core Breaker and the two withheld Exclusives are not.

| | Hammer Case | Premium Case |
|---|---|---|
| Cost | 250 coins, or a free case | Robux (developer product 3750461499, "Premium Hammer Case") |
| Common / Rare / Epic / Legendary | 50 / 32 / 14 / 4 % | 0 / 50 / 35 / 15 % |
| Duplicate pays | 50 / 75 / 125 / 200 coins | - / 200 / 400 / 800 coins |

- The rarity is rolled first, then a hammer evenly within it, so adding a hammer lowers the chance of the others in its rarity.
- No pity, boosts or guarantees. A duplicate pays coins only, always less than a Hammer Case costs.
- Free Hammer Cases: 3 once per profile, 1 for reaching each of levels 2 to 5 (`FreeLevelMax`; later levels pay coins only, Rowan 2026-12-21), 1 a day for finishing all three quests.

## Roblox's paid random item rules

Coins are sold for Robux, so both cases count as paid random items ([policy](https://create.roblox.com/docs/production/monetization/paid-random-items.md)).

- Odds are shown before paying: per rarity on the sign above each case, per hammer under **Details**. Both come from `CaseRules.contents`, the table the roll uses.
- `PolicyService` is asked for each player on the server. While paid random items are restricted, or the answer is unknown, coin and Robux cases are refused. Earned cases open for everyone.
- Any future luck boost, pity or limited stock must change the numbers shown. The experience's maturity questionnaire must declare paid random items.

## How it works

- `Rules/CaseRules` (pure): contents, roll, checks, opening. Tests: `tests/cases.luau`.
- `server/Progress.openCase`: takes the cost and gives the hammers without yielding, so one save holds both or neither. Refused while saving is broken or a match has the player. The client says which payment its sign showed (`free`, `coins`, `credit`); the server never falls back to another.
- **Premium purchases:** the receipt adds one saved credit (`profile.cases.premium`), then the server opens it at once. If it can't (match, disconnect), the credit waits and E opens it without paying again. `tests/case-server.luau` runs the real module against a data store that stalls, fails and times out.
- `World.buildCases` builds the stands in the lobby, at ±8 studs beside the walk from spawn to the arena gate. `client/CaseStands` adds the case's name, seen from further off, with how many you have to open in green below it (`CaseUi.waiting`; nothing at none), the odds sign, the prompt words (E to open, R for Details) and the hammer floating above.
- `client/CaseUi`: the odds panel, the reel and the result. The reel is decoration: its cards are drawn with the real odds and it stops on what the server already rolled. It runs about 7 seconds and can't be skipped; the Instant Spin game pass (`Config.Progress.Cases.InstantPass`, client-only, offered on the reel) and reduced motion go straight to the result. Hammers are flat pictures on the locker's tiles, loaded when you walk up to a case or open the odds (`Icons.preloadSkins`). Cases open one at a time (no open 5; the server refuses any other count).
- **Sounds** (`Config.Cases.Sounds`, ElevenLabs takes by Rowan in `assets/sfx/`): `CaseOpen` as either case starts, `CaseTick` per card (`CaseSkip` is unused since the reel can't be skipped), then a reveal by the best rarity rolled (Legendary and Exclusive share `RevealLegendary`). Volumes were set without listening.

Not checked: a live Robux purchase (the product is off sale), phones and gamepad.
