# Brief: top-right bar, rewards and guide (Codex, xhigh)

You (Codex) do all of the work: design, icons, client, server, rules, tests and docs. Claude only uploads
the icon PNGs to Roblox, syncs to Studio, playtests and commits. Read `CLAUDE.md`, `docs/art-direction.md`,
`docs/systems/ui.md` (Core Plate section) and the code you touch first. Nobody else is editing the repo now.

## What Rowan (the owner) asked for, word for word

> scrap the how to play card. at the top right, add something like this. no need for the globe icon, but add a
> calender for daily rewards, then JUST a gift icon, with a dropdown that will show a codex, playtime rewards,
> and quests. put a hide ui and settings cog too that are functional. if needed, make icons for these.

The attached screenshot is a layout reference from another game: a row of dark rounded pills in the top bar, the
open one lighter, with a dark rounded dropdown of big icon + label rows under it. Take the layout idea only.
Draw it in our own Core Plate style and don't copy its art.

## Build

1. **Remove the How to Play card**: the module, its start call, its rail button and every other reference.
   Keep everything it did for others working (it set `State.menuOpen`; MenuUi checks for its ScreenGui).
2. **Top-right bar**, right-aligned in the Roblox top bar row, clear of Roblox's own buttons (use
   `GuiService.TopbarInset` or the matching `ScreenInsets`). Icon-only, left to right:
   calendar, gift, hide UI, settings cog. No globe, no Stats pill, no text on the gift.
3. **Calendar: daily rewards.** A 7-day track, claimed once per UTC day. Show claimed, today and upcoming days.
   Decide and document what a missed day does; keep it kind to players.
4. **Gift: a dropdown** with exactly four rows, icon + label: CODEX, CODES, PLAYTIME REWARDS, QUESTS. Each opens its panel.
   - **Codex:** an in-game guide (separate from promo codes, below). It replaces the How to Play card, so it must cover the goal,
     the controls for the current device, the modes and the abilities. Take facts and numbers from `Config`
     and the rules, not from memory.
   - **Codes** (added by Rowan afterwards: "i meant promo codes too"): a text box and a REDEEM button, with clear results
     (redeemed and what it paid, already used, expired, not a code, try again in a moment). Each code works once per player,
     ever, saved in the profile. Ignore case and surrounding spaces. The code list lives in server code only, never in
     `src/shared` or any client-readable place; each entry has coins, XP and an optional expiry, and is easy for Rowan to
     edit. Ship one modest starter code and say what it is in the report. Limit the length, rate-limit attempts and
     never send the list to clients. Typing must not trigger game keys (M, Q, F...), and touch and gamepad need a way in.
   - **Playtime rewards:** several milestones of time played today, with live countdowns and claim buttons.
   - **Quests:** today's quests, from the existing data. Reuse the existing code; don't duplicate quest logic.
5. **Hide UI:** really hides the game's UI, including the HUD, menu rail, vote, feed and this bar. There must always
   be an obvious way back on keyboard, gamepad and touch. It must not break the ScreenGuis' own Enabled/Visible logic,
   and a vote or match starting while hidden must not trap the player or the mouse.
6. **Settings cog:** opens the existing settings panel (one implementation, shared with the rail).
7. **Badges:** a small gold dot on the calendar or gift when something can be claimed.

## Rules

- **Server-authoritative.** The client only asks to claim; the server checks the day, the playtime and what's already
  claimed, then pays. No double payment on spam, rejoin, day rollover or a failed save. Declare remotes in `Net.luau`,
  type-check and rate-limit them like the others. Old saved profiles must load unchanged.
- Pure logic goes in `src/shared/Rules` with tests in `tests/run.luau`. Numbers go in `Config`.
- Rewards are coins and XP only. No Robux, no random rewards. Keep the amounts modest against the existing quest and
  match pay, and state the daily total you chose.
- Use `CoreKit.luau` for the look: gunmetal plates, 3 px navy outline, navy lip, gold for the core and rewards, red for
  danger only. Use `CoreKit.plate` for slanted pieces; don't use `ScaleType.Slice` (it distorted in Studio).
- Mouse, keyboard, gamepad and touch must all work. Touch targets at least 44 px. Escape hatches: X button, B, M.
- Check it fits at 914x421 (Studio's small window), 1920x1080 and 844x390. It must not collide with the vote panel, kill
  feed, chat, menu rail or Roblox's player list. An open panel frees the mouse the way the menu does now.
- Don't change combat, match rules or anything else out of scope. Keep files CRLF. Don't touch git.

## Icons

Make any icons you need in the same style as `art/ui/icons/final/` (look at them; `art/ui/icons/replica/codex/` has your
own scripts). At least: calendar, hide UI, show UI, codex, codes, playtime. Reuse `reward` for the gift only if it reads as a gift at
24 px; otherwise make a gift. Save 256 px transparent PNGs to `art/ui/icons/final/` and extend the source scripts.
In `Icons.luau`, add each new name with the value `""` and a `-- TODO upload` comment. Claude fills in the IDs.

## Done means

- `selene src`, `lune run tests/run` and `rojo build -o build/BombRush.rbxl` all pass (tools are in `~/.rokit/bin`).
- `docs/systems/ui.md` and the progression doc are updated.
- You finish with a short report: files changed, reward tables, decisions, test results, anything unverified.
