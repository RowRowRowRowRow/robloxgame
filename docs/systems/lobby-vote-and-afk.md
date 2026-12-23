# Lobby vote and AFK

Player-facing rules: README "Lobby vote" and "AFK". This file covers the implementation.

**Files:** `Rules/VoteRules.luau` (pure, tested), `server/Vote.luau`, `server/Match.luau` (`_trackAfk`, `sendToLobby`), client `VoteUi.luau`. **Config:** `ModeOrder`, `Modes`, `Vote`, `Afk`.

**Voting is off for now (2026-12-17):** the client shows `IntermissionUi` (an "Intermission" plate and a timer) instead of `VoteUi`. The server loop below is unchanged: nobody votes, so the countdown runs the full `Vote.Duration` and `VoteRules.winner` picks the mode (never last game's mode twice in a row while others are tied). To bring voting back, start `VoteUi` again in `init.client.luau`.

## Vote loop (`Vote.start`)

- Polls every `Vote.PollInterval`. When the match is idle and at least one lobby or practice player has manual AFK off, it opens a `Vote.Duration` vote and broadcasts `Vote_State`.
- Eligible: in the lobby or the practice room, and not sitting out for AFK. Votes for unknown modes are ignored.
- `VoteRules.decided` locks the vote early once no remaining voter can change the winner; the match starts `LockedDelay` seconds after the lock.
- `VoteRules.winner` picks the top mode; on a tie it leaves out last game's mode and picks randomly (random among all tied modes on the first game). Randomness is injectable for tests.
- `Match:start(mode, players)` takes up to the mode's `maxPlayers`; bots fill empty slots.
- Practice room: players in it play the next match like anyone in the lobby (Rowan, 2026-12-22; before that they sat out unless they had voted, so with voting off they never played). `Match.beforeStart` takes them out of practice just before they're placed. To keep practising through matches, turn AFK on. The vote panel shows in practice too, and holding Vote cursor (default Left Alt) frees the mouse. Clicks on vote buttons take priority over the practice action bound to left click. Once a vote locks, manual withdrawal is the only exception to a fixed winner (leavers' votes stay), and casting closes exactly at the deadline on both server and client (`VoteRules.canCast`). A rejected vote doesn't clear the AFK flag; walking does.

## Joining a running match

Anyone who could play the next match but reaches the lobby while one is running joins it, in place of a bot (2026-12-22; before that a newcomer waited over 3 minutes at worst). `Config.LateJoin`, `Rules/LateJoinRules.luau` (pure, tested), `Match.joinLate`, `Vote.joinRunning`.

- **When:** `Delay` seconds after the server first sees them ready in the lobby, during the countdown, live play or a goal pause. Not with less than `MinTimeLeft` on the clock, in sudden death, or after the winning goal: they get the next match. Team modes only.
- **Who:** not players with AFK on, sent back as idle (until they move), in the practice room, or sent out by an admin (until the next match starts, even if they rejoin the server; `Match.sitOut`, and `BR_SitOut` for the HUD).
- **Side:** the one with fewer players, then the one behind. Someone who left the server and came back gets their old side while it has room, so leaving isn't a way to swap teams.
- **Bot:** one that's knocked out, else the furthest from the bomb. Never the carrier: if that's the side's only bot, the player waits for it to lose the bomb. Its line leaves the round stats. An empty slot (bots off) is filled without removing anyone.
- They arrive at one of their side's spawns with nobody on it (`Match:_spawnFor`), with spawn protection and fresh cooldowns, the camera facing the arena.
- **Rewards:** leaving a match drops what they earned in it (`Progress.left`), so coming back starts from zero and practice in between doesn't count.
- **Loading players** (`Player.Presence`, which also covers Roblox's ad before the game) aren't put in a match, late or at the start, until they can see it.
- Daily Rewards, which opens by itself on joining, waits until they're back in the lobby.

## Manual AFK

The gunmetal button shows red OFF or green ON text. While manual AFK is on in the lobby, the camera stays in third person with a free mouse even when the ballot disappears. This leaves the saved View unchanged for practice, matches and returning from AFK.

- The left button requests a boolean through `Lobby_Afk` (two requests per second). The server sets the session-only `BR_Afk` player attribute. Absence means off. Walking, voting, practice and respawning never clear manual AFK. Turning it off also clears automatic sit-out.
- `VoteRules.participation` feeds the existing eligible list. Manual AFK removes a player from the ballot audience, voter count, early lock and roster. Their vote is discarded and new votes are ignored. If everyone opts out, voting stops until someone returns. Automatic idle returnees can still vote back in.
- During the locked lobby countdown, opting out withdraws the player. Withdrawing a locked vote reopens voting until the original deadline with remaining votes. No eligible players ends the countdown. After roster selection the server rejects changes through match countdown and play. Late joiners only receive snapshots. Bots fill empty slots and handle backfill. No bots-only match starts.
- Practice remains available while opted out and cannot pull the player into a match. A short notice explains skipped matches. The automatic in-match idle rules below are unchanged.

## Automatic AFK

- Only live play counts: not countdowns, goal pauses, being dead or stunned. Being knocked around isn't movement; moving faster than `Afk.MoveSpeed` or any combat action is.
- `WarnAfter` seconds: `Afk_Warning(kickAt)` to that player. `KickAfter`: sent to the lobby, and `Match.onAfk` adds them to `Vote`'s sit-out list.
- Sitting out ends when they move 4 studs or vote.
- If the last human goes AFK, the match ends.

## Tests

`tests/run.luau` suite `VoteRules`. Multi-player votes (ties, early lock, more players than the cap) and the AFK freeze during a goal pause are untested.
