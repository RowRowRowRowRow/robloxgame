# Admin commands and panel

**Files:** `Rules/AdminRules` (pure: roles, refusals, parsing, limits), `server/Admin` (everything that acts), `client/AdminUi` (the panel), `Config.Admin` (all numbers). Tests: `tests/admin.luau`, which runs the real server module against fake Roblox services.

## Who can do what

| | Owner | Admin |
|---|---|---|
| Kick, ban, mute, send to the lobby | anyone | anyone but the owner, other admins and themselves |
| Give coins, hammers and abilities (people in the server) | yes | yes, within `Config.Admin.Budgets` |
| Bots on/off, restart or end the match, announcement | yes | yes |
| `/admin`, `/unadmin`, `/unban`, the log | yes | no |

- The **owner** is a user id in `Config.Admin.Owners` (Rowan, 202186284). It can't be given or taken away in the game.
- **Admins** are a list in the data store `BR_Admin_v1` (key `admins`). `/admin` and `/unadmin` work for anyone, in the server or not. Other running servers are told through MessagingService and also check every minute.

## Chat commands

`/kick <player id>`, `/ban <player id> [days] [note]`, `/unban <player id>`, `/admin <player id>`, `/unadmin <player id>`. For someone in the server the exact username works too. No days: for good. The note is only saved with the ban on Creator Hub (Bans); the banned player sees a set reason. Commands aren't shown in chat to others and aren't suggested while typing. The answer comes back as a chat line only the admin sees.

Someone whose account can't use chat can't type commands: use the panel (PLAYERS, "someone who isn't here").

## Safety

- The server takes the sender from Roblox, never from the request, and checks the role for every request, again after anything that waits (name lookup).
- A request from someone who isn't an admin does nothing, gets no answer, and leaves one warning in the server log. Admin state is only ever sent to admins, so nobody else's game knows there is a button to draw. Forcing the panel open with an exploit gains nothing.
- If the list can't be read, or is malformed, only the owner is an admin. A server that had read it before keeps going for 10 minutes (`StaleAfter`), so a short outage doesn't lock admins out. A malformed list is never overwritten: look at it in Creator Hub's Data Stores Manager.
- Every value is checked (whole numbers in range, known items, text length); requests share one rate limit (`Config.RateLimit.Admin_Request`).
- An admin (not the owner) has limits per server: 10 kicks and bans per 10 minutes, 250,000 coins and 40 items per hour.
- An admin's ban covers only that account. The owner's also covers accounts Roblox links to the same person. Otherwise an admin could hit the owner by banning another account the owner uses.
- Typed text other people see (announcements) goes through Roblox's text filter, one a minute per admin.
- Everything done is printed in the server log and kept in the data store (key `log`, the last 100, saved every 10 s). The owner reads it in the panel's LOG tab.

## Notes

- **Bans** use Roblox's own ban system (`Players:BanAsync`, whole experience). They need `Players.BanningEnabled` in the place (on). They also show on Creator Hub, where they can be lifted by hand. Bans made in Studio don't count in the live game.
- **Mute** lasts until that server closes, also if the player rejoins it.
- **Bots off** is per server until it closes. Turned off, the bots leave at once. Turned back on, a team match fills up straight away and a free-for-all from the next match.
- **Restart** pays nothing for the part already played. **End** sends everyone to the lobby with no result.
- Gifts are refused while the player's progress isn't saving.
