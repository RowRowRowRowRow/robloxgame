# Brief 2: top bar changes and an AFK button (Codex, medium)

Your top bar is committed (`2b77205`), in Studio and playtested. The icon IDs are filled in. Rowan wants these changes.
His words:

> make the icons smaller, maybe half the size, then remove settings from the left cuz its already at the top, put stats to
> the top right as well, then add an afk button on the left that will toggle on and off, (red for off green for on), if on it
> keeps u in the lobby, remove the codex part in the gifts drop down, add a notification popup on the gifts when a playtime
> reward or quest has been completed, and put codex to the bottom of that dropdown, quests on top.

He then settled the codex question: "put CODES to the bottom, remove codex". The in-game guide goes; promo codes stay, as the last row.

## Changes

1. **Smaller top bar.** Pills and icons about half their current visible size (pills are 56x34, icons 32). Still clearly readable.
   Tighten the gaps to match. Keep the invisible hit areas as large as the spacing allows (44 px on touch devices), without overlap.
   Scale the SHOW UI button down to suit, but keep its text readable.
2. **Left rail:** LOCKER, PRACTICE, AFK. Remove SETTINGS and STATS. Fix the folded layout, gamepad selection links and height sums.
3. **Top bar order:** calendar, gift, stats, hide UI, settings. Stats opens the existing stats panel.
4. **Dropdown:** three rows, QUESTS, PLAYTIME REWARDS, CODES. Remove the CODEX guide completely: its row, `CodexUi.luau`, its title and
   icon entries in code, and references in code and docs. Leave the icon PNG and its source in `art/`. Resize the dropdown to fit.
5. **AFK button on the rail**, a toggle: red with "AFK: OFF" when off, green with "AFK: ON" when on. The words carry the state too, not
   just colour. Rowan chose red here, so this is an exception to the red-is-danger rule; note it in the docs.
   - On keeps you in the lobby: no match, vote-triggered start, late join or backfill may put you in. It stays on until you turn it off.
   - Server-authoritative: a typed, rate-limited remote; the server owns the flag and tells the client the real state. Read the
     existing AFK system, Vote, Match and Practice first and build on them. Don't make a second roster filter if one exists.
   - Decide and document: an AFK player's vote (it shouldn't count or start a match on its own), player counts and bot fill, turning it on
     during a countdown, a server where everyone is AFK, and practice while AFK. The rail is hidden in matches, so it isn't toggled there.
   - Session only, not saved. Show a short line so an AFK player knows why the match started without them.
6. **Gift notification.** When a quest completes or a playtime reward becomes ready:
   - a small popup attached under the gift pill, e.g. "Quest complete: Score a goal  +90 coins" or "Playtime reward ready: 15 min",
     with the right icon. It fades after a few seconds, queues if several arrive, and clicking it opens the right panel;
   - a count badge on the gift, and on the QUESTS and PLAYTIME rows. Quests pay automatically, so their count clears when the player opens
     Quests. Playtime counts clear when claimed.
   - It must not steal the mouse or block play in a match, must not cover the score or kill feed more than briefly, must respect Hide UI, and
     must not replay old completions on join or on a day rollover. In Studio saving is off, so `canClaim` is false: don't announce a
     playtime reward the player can't claim.

## Rules

Same rules as `docs/briefs/top-bar-codex.md`: Core Plate look, pure logic in Rules with tests, numbers in Config, CRLF, no git, fits
914x421, 1920x1080 and 844x390. Make an `afk` icon if none fits: 256 px PNG in `art/ui/icons/final/`, the source script extended, and the ID
left as `""` with `-- TODO upload`. Update `docs/systems/ui.md` and the vote/AFK doc. Finish with selene, tests and the rojo
build passing, then a short report: files, decisions, results, anything unverified.
