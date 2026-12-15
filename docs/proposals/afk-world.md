# A break room that works even if you log off

> **Scrapped for now by Rowan, 15 December 2026.** Kept for reference only.

## Roblox rules checked 14 December 2026

- **Allowed platform features** include AFK detection, user-directed travel between places and subscriber perks. [Player.Idled](https://create.roblox.com/docs/reference/engine/classes/Player#Idled) is client-only, fires around two minutes into idle and repeats about every 30 seconds. Roblox automatically disconnects idle players after at least 20 minutes. Never promise an overnight connection.
- **Prohibited under Creator Rewards** are automated activity and teleport manipulation to manufacture engagement or visits. Roblox may discount activity or impose penalties. [Creator Rewards terms](https://create.roblox.com/docs/creator-rewards) do not explicitly approve paying in-game coins for idle minutes. I found no blanket ban on a modest in-game rest gift there either. Avoid an online-only idle farm, simulated input, automatic rejoins, timed server hops, alt incentives and “stay for payouts” copy. [Engagement-based payouts](https://create.roblox.com/docs/production/monetization/engagement-based-payouts) ended in July 2025. Premium time is no business case for this room.
- Roblox [stopped selling Premium to new subscribers](https://devforum.roblox.com/t/introducing-roblox-plus/4567894). [MembershipType](https://create.roblox.com/docs/reference/engine/enums/MembershipType) is legacy. [Roblox staff confirm](https://devforum.roblox.com/t/playermembershiptype-returns-premium-for-roblox-plus-subscribers/4607269) that Plus can also report Premium. [Plus guidance](https://create.roblox.com/docs/production/monetization/roblox-plus) supports perks verified on the server via `Player.HasRobloxSubscription` and its change signal. Do not advertise an exclusive Premium check.

## Proposal

Offer **Take a break** in the lobby. “Visit the quiet room or sign off. Your break counts either way.” Make it a small second place in the same experience with seats, hammer previews, volume controls and a permanent Back to lobby button. No vote, bots, match roster, shopping prompts or automatic transfer on inactivity. Keep the existing lobby AFK opt-out and match idle removal separate.

**Pay for the preceding match.** One eligible completed match per UTC day opens one nonrenewable rest credit. Start its timer on explicit break selection, including a stay-here/sign-off option. Let ordinary departure after qualification start it too if unused. Save server start time, day, fixed tier and paid block count. Grant on next loaded session, return or scheduled save, equally offline and online. No claim deadline or need to keep a device on.

| Tier at start | Each full 5 minutes | Maximum after 15 minutes | Equivalent per minute during accrual |
|---|---:|---:|---:|
| Standard | 1 skin coin | 3 | 0.2 |
| Premium or Plus | 2 skin coins | 6 | 0.4 |

Use server Premium enum OR verified Plus once, never stack both. Default to standard on unknown, recheck before settling if unavailable. No subscription prompts. Revalidate legacy API behavior in a published test before promising Premium. Use [skin-only funds](gamepasses.md) or postpone money rewards. No XP, levels, quests, friend, pass or first-win multiplier. Never multiply gifts. Disable normal connection-time accrual and playtime claims in the room and during lobby rest. `Progress.advance` runs even from save, so move its cursor forward without banking that interval. Resume normally on return. End rest early on next match entry, settling full blocks only.

At 8849ea8 `Config.Match` gives 180 live seconds. `Config.Progress` pays 20 for an eligible finish, 50 with win, up to 110 including actions before bonuses. Even budgeting five minutes per whole cycle gives 4 regular coins/min at the floor, ten times the boosted rate. The **entire** daily gift is below one qualifying loss. Queue time is unbounded and incomplete or under-three-action matches can pay zero. No positive idle rate can beat that mathematical exception in every time window. Requiring play and giving identical offline credit removes any reason to idle online.

## Proposed travel and ownership protocol

[Data stores](https://create.roblox.com/docs/cloud-services/data-stores) are shared across places in one experience. [Roblox teleport guidance](https://create.roblox.com/docs/projects/teleport) covers server travel, secure access, late failures and published-client testing. Teleport data is unsuitable for money or locks.

1. Publish the second place under the same owner and experience. Restrict entry to server-initiated travel within the experience. Deploy compatible profile normalization to both places before enabling entry. Share `BR_Progress_v1`, key format and Progress lifecycle. Only bootstrap room services there. Validate destination from Config, player location, no match/transfer, loaded writable session and rate limit server-side.
2. Freeze mutations and roster eligibility. Drain pending awards, claims and busy saves. Save rest state under current token, wait for confirmed durable write, then call protected `TeleportService:TeleportAsync(placeId, {player})`. Keep ownership until departure. `Progress.luau:159-208` can return true while busy or saving disabled. Require a completion barrier for the intended revision. On thrown error or matching `TeleportInitFailed`, clear transfer state if still present and owner, restore controls and offer manual retry. Ignore stale attempt callbacks. Never issue a second credit.
3. On removal use `Progress.finalize` to flush and release under token. Destination `load` (252–305) waits with backoff on a live lock. No rewards, shop or writable defaults while waiting. Show loading and a safe leave option. Saves renew every 60 s, expiry 300 s. After crash wait for expiry, acquire via UpdateAsync with fresh token, reject stale writes. Use the same procedure home. Carry no balances in transit.
4. Under lock compute earned blocks = clamp(floor((serverNow − start)/300), 0, 3). Deposit only positive difference from paid blocks and persist both together via serialized profile save. Retry the same revision on ambiguous timeout. Keep spent day through rejoin. Settle an outstanding old credit before starting another, no midnight duplication or bank of missed days. Test 299/300/900 seconds, clock rollback, concurrent joins, teleport failure both directions, crash before unlock, token loss, offline parity and zero playtime leakage.

**Cheaper first release** uses the current lobby AFK toggle plus the same saved rest calculation and sign-off option. No second place, handoff delay or extra server. If the policy interpretation remains uncertain, grant the same tiny cosmetic thank-you immediately on the first eligible finish and remove time entirely.
