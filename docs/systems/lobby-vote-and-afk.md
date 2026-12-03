# Lobby vote and AFK

Player-facing rules: README "Lobby vote" and "AFK". This file covers the implementation.

**Files:** `Rules/VoteRules.luau` (pure, tested), `server/Vote.luau`, `server/Match.luau` (`_trackAfk`, `sendToLobby`), client `VoteUi.luau`. **Config:** `ModeOrder`, `Modes`, `Vote`, `Afk`.

## Vote loop (`Vote.start`)

- Polls every `Vote.PollInterval`. When the match is idle and at least one eligible player is in the lobby, it opens a `Vote.Duration` vote and broadcasts `Vote_State`.
- Eligible: in the lobby and not sitting out for AFK. Votes for unknown modes are ignored.
- `VoteRules.decided` locks the vote early once no remaining voter can change the winner; the match starts `LockedDelay` seconds after the lock.
- `VoteRules.winner` picks the top mode; on a tie it leaves out last game's mode and picks randomly (random among all tied modes on the first game). Randomness is injectable for tests.
- `Match:start(mode, players)` takes up to the mode's `maxPlayers`; bots fill empty slots.
- Practice room: players in it still count as present (a vote opens), but `VoteRules.matchPlayers` drops any practising player who didn't vote, so practice is never interrupted. The vote panel shows in practice too, and frees the mouse while it's open; clicks on its buttons take priority over the practice swing. Once a vote locks, the ballot and winner are fixed (leavers' votes stay), and casting closes exactly at the deadline on both server and client (`VoteRules.canCast`). A rejected vote doesn't clear the AFK flag; walking does. If everyone left is practising and nobody voted, no match starts and the vote reopens on the next poll. `Match.beforeStart` pulls voting practice players out of practice before they're placed.

## AFK

- Only live play counts: not countdowns, goal pauses, being dead or stunned. Being knocked around isn't movement; moving faster than `Afk.MoveSpeed` or any combat action is.
- `WarnAfter` seconds: `Afk_Warning(kickAt)` to that player. `KickAfter`: sent to the lobby, and `Match.onAfk` adds them to `Vote`'s sit-out list.
- Sitting out ends when they move 4 studs or vote.
- If the last human goes AFK, the match ends.

## Tests

`tests/run.luau` suite `VoteRules`. Multi-player votes (ties, early lock, more players than the cap) and the AFK freeze during a goal pause are untested.
