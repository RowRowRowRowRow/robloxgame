# Telemetry

Per-match numbers for comparing playtests (the baseline against later combat and movement passes, see `docs/proposals/combat-movement-overhaul.md`). Recording only: it never changes gameplay.

**Files:** `shared/Rules/TelemetryRules.luau` (pure, tested: victim classes, tallies, rates), `server/Telemetry.luau` (recorder). Match and Combat call it directly at each event point; it doesn't use the `Combat.onWindup` / `onParried` hooks (Bots owns those). **Config:** `Telemetry`.

## Output

At the end of every match (also one that ends early, with `completed = false`):
- the server prints one line, `[Telemetry] <json>` (Studio Output, or the server log in the F9 developer console on a live server);
- `workspace` attribute `Telemetry_Last` holds that JSON, and `Telemetry_History` a JSON array of the last 10 matches. Read them from Studio with `execute_luau` (Server).

Only combatants in the match roster are recorded, so the practice room adds nothing.

## What's in it

- **Top level:** `mode`, `completed`, `winner`, `duration` (seconds from the start of the match), `players`, `bots`.
- **`counts` (everyone) and `humanCounts` (humans only):**
  - By the actor: `swings`, `swingsHit`, `swingsWhiff`, `swingsParried`, `victimsHit`, `kills`, `parries`, `parryBlocks`, `parryMisses`, `counterKills` (the parrier kills the attacker it parried within 1 s), `dashes`, `dashDodges` (a swing target in the cone during its dash invulnerability), `skids`, `slideJumps`, `slideLands`, `goals`, `fastTime` (seconds above 22 studs/s), `aliveTime`.
  - By the victim: `deaths`, `explosionDeaths`, `victim_<class>` for hammer deaths (`winding`, `recovering`, `stunned`, `parryLocked`, `parrySlowed`, `parryCooldown`, `carrying`, `exposed` = free to act), `missesPunished` (hammer death within 2 s of a missed parry), `spawnCampDeaths` (hammer death within 3 s of spawn protection ending).
  - `holdEnd_<cause>`: how each carry ended (`drop`, `goal`, `explosion`, `eliminated`, `matchEnd`).
- **`rates` / `humanRates`:** `hitRate`, `whiffRate`, `parriedRate`, `killsPerSwing`, `parryBlockRate`, `parryMissRate`, `missPunishRate`, `counterKillRate`, `exposedKillShare`, `spawnCampShare`, `fastTimeShare`, `dashDodgeRate`. A rate with nothing to divide by is left out.
- **`chainMedian`, `chainMax` (and `humanChainMedian`, `humanChainMax`):** chained landings per skid, from start to end (a skid with no slide-jump counts 0).
- **`holds`:** number of carries and median carry time, for everyone and humans.
- **`combatants[]`:** per combatant `id`, `isBot`, `swings`, `kills`, `deaths`, `fastTime`, `aliveTime`, `avgPingMs` (humans).

## Verified (Studio, 2026-12-02)

A bot-only 2 Teams match, checked against `tools/playtest/combat_log.client.luau`. They agree on swings (23), whiffs (8), parry presses (5), blocks (2), misses (3), hammer kills (14) and misses punished (2). The victim classes sum to the kills. The carry end causes sum to the carries (12). Counter-kills differ by design: the logger counts a kill by anyone within 1 s of a parry, while telemetry counts only the parrier's own kill. No errors in the output.

## Where new players leave (Creator Hub)

`Telemetry.onboarding` logs a new player's first session as the onboarding funnel. The steps and their order are `TutorialRules.FUNNEL`:

| Step | Name | Logged when | A drop here means they left |
|---|---|---|---|
| 1 | Joined | their profile loads and they haven't been offered the tutorial before | |
| 2 | First match started | a match they're in kicks off, or they join a running one | while loading, in the lobby or in the tutorial |
| 3 | First match finished | a match runs to a result with them still in it | mid-match |
| 4 | Second match started | the next match they're in | after one match |

`Telemetry.tutorial` logs the optional [tutorial](tutorial.md) as a funnel of its own, "Tutorial" (`TutorialRules.LESSON_FUNNEL`): Popup shown, Said yes, then walk ... score as each step is finished. The drop at "Said yes" is everyone who skipped.

- **Strictly in order:** only a player's next step is logged. Roblox counts every step before a logged one as done, so a returning player's matches must not count. That goes for both funnels.
- **One visit:** someone who joins, sees the popup, leaves and plays their first match on another visit shows as leaving before step 2.
- **A match cut short** (an admin stopped it) isn't finished: step 3 waits for the next one.
- **Leaving before the profile loads** (usually about a second) isn't seen at all.
- **Where:** Creator Hub, the live game, Analytics > Funnels > Onboarding, and Tutorial beside it. Start the dates at the day these steps were published (2026-12-23, 11:46 AM Pacific): Roblox files steps by number, and the tutorial's nine steps left the onboarding funnel when it became optional. Older dates mix the two. New steps go at the end.

### Why they quit the first match

`Telemetry.left` logs every new player who leaves the server between steps 2 and 3 above, once, as a funnel of its own: **First match quit** (`TelemetryRules.QUIT_STEPS`). Together they are the drop at "First match finished".

- **Steps, how long they lasted** from their first kick-off: Quit (everyone), Lasted 20 s, 1 min, 2 min, 3 min. The drop at "Lasted 20 s" is those who left within 20 s, and so on.
- **Custom fields, how it was going** (use Filter by): `K.O.s - 0 / 1 or 2 / 3 or more`, `Deaths - 0 / 1 or 2 / 3 to 5 / 6 or more`, `Score - winning / level / losing by 1 or 2 / losing by 3 or more / not in the match`. The last one: they had been sent to the lobby (standing still, or an admin), or the match was stopped.
- **One player at a time:** View events, Funnel Events, search for "First match quit". Each row has the user ID and the three fields.
- **Reading it:** gone within 20 s suggests a bug, lag or a bad first look; many deaths and no K.O.s, too hard; late and level or winning, too long.
- **Not quits:** a server restart at a publish throws everyone out, and they can count. Leave out the minutes around one.
- **A match cut short** and the next one count as one: time, K.O.s and deaths add up. The score is the current match's.
- **Why a funnel, not a custom event:** see the note on `MatchRealPlayers` below.
- **Checked** (Studio, 2026-12-23): a player kicked 28 s into a real match, while still in the server's player list: two steps sent, fields matching the match's own record. **Not checked:** that it arrives in the Creator Hub from a live server, above all when the last player leaves and the server closes.

## Real players per match (Creator Hub)

**Not seen yet:** at 12:50 PM on 2026-12-23 neither View Events nor Explore had any `MatchRealPlayers`, though matches had finished live since the 9:18 AM publish and the Error report shows no failed call. Charts can take a day, so look again on 2026-12-24 before looking for a bug.

Each match sends one custom event, `MatchRealPlayers`, from `Telemetry.finish`. It's the number that says when bots can go: total players online doesn't show how many share a match.

- **Value:** the average number of real players during the match, weighted by time (one player for half of it and three for the rest is 2).
- **Fields:** `Real players - N` (that average as a whole number, for the spread), `Map - Rect` or `Presses`, `Ended - finished` or `cut short` (the last player left, or an admin stopped it).
- **Where:** Creator Hub, the live game, Analytics > Custom events. Roblox ignores events from Studio, and charts can take a day; View Events there is close to live.
