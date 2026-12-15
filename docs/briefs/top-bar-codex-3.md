# Brief 3: ping badges, AFK camera, hide UI, settings with sliders and keybinds (Codex, medium)

Round 2 is committed (`7759e8d`), in Studio and playtested; the AFK icon is uploaded. Rowan's next changes, in his words:

> change the color for only the text of the afk button. stop forcing me back to first person in the lobby if im on afk, when
> i hide ui, only hide the left part of the ui, and just slightly dim the top part, then add a daily rewards section in the
> gifts. remove [m] menu on the left. and i meant a like red ping button like the screenshot. in the settings, add a keybinds
> section where they can change the keybinds, then add a revert to original button as well. add a reset to default button all
> the way at the bottom fo the settings. add a music volume, we will add the music later, then sound volume and music should
> be like a scale like the screenshot.

Attached: (1) the ping he means: a red circle with a white number overlapping the pill's top-right corner; (2) the volume rows he
means: label, a small undo button, a slider with a round knob and a filled left part, and a number box. Take the layout, not the art or
the blue theme; draw both in Core Plate.

## Changes

1. **AFK button:** the same gunmetal plate as LOCKER and PRACTICE. Only the text changes colour: red "AFK: OFF", green "AFK: ON".
   Both must be readable on gunmetal.
2. **AFK camera:** while AFK is on and the player is in the lobby (not in a match, not in practice), don't put them in first person. Use the
   third-person view with a free mouse, as during a vote, and leave it that way until AFK goes off. The View setting is untouched and
   applies again in matches, in practice and after AFK goes off.
3. **Hide UI:** now hides only the left side (rail and level badge). The top-right bar stays, slightly dimmed but readable and fully
   clickable, and its eye icon switches between hide and show. Nothing else is hidden: HUD, vote, kill feed, name tags, popups and
   touch buttons all stay. Remove the SHOW UI pill and the code that muted other GUIs for hiding (keep what open panels need).
   M goes back to only freeing the mouse or closing the menu.
4. **Gift dropdown:** QUESTS, DAILY REWARDS, PLAYTIME REWARDS, CODES. Daily Rewards opens the same panel as the calendar, which stays in the bar.
5. **Ping badges:** red circle, white bold number, thin dark outline, overlapping the top-right corner, on the calendar, the gift and the dropdown
   rows. A claimable daily reward counts 1 on the calendar, on its row and in the gift total. Must be readable at the small pill size.
   Rowan chose red, so note the exception in the docs.
6. **Remove the "[M] MENU" hint** above the rail, and close the gap it leaves.
7. **Settings panel**, scrolling, in this order:
   - **Volume:** "Music" and "Sound" rows built like screenshot 2: label, undo button (back to that row's default), slider 0 to 100, number box. Drag, click
     on the track, gamepad left/right and touch must all work; dragging must not turn the camera or close the panel. Sound applies live, as now. There is
     no music yet: create a `Music` SoundGroup driven by the setting, so later tracks only need to join it. Say where in the docs.
   - The existing toggles (camera shake, control hints, view).
   - **Keybinds:** one row per rebindable keyboard/mouse action (Swing, Parry, Dash slot, Slide, Menu, and any other game action we bind; not Roblox
     movement). Click a bind, it says "Press a key", the next key or mouse button becomes the bind; Escape cancels. Keep Parry's two default
     inputs working. Each row has an undo button back to its original key. Define and test the conflict rule (swap is suggested), and refuse
     keys that would break the game (WASD, Escape, Roblox's own, number keys if reserved). The vote's click and gamepad binds stay fixed.
     Every label that shows a key (HUD key caps, hints, prompts) must follow the new bind at once. Controller and touch keep their binds; say so in one line.
   - **RESET TO DEFAULT** at the very bottom: resets every setting and keybind. Ask for a second press to confirm.
8. **Remember settings between sessions:** save volumes, toggles and keybinds with the player's profile. Server-validated (types, ranges, allowed keys),
   rate-limited and debounced, old profiles load unchanged, and it degrades to session-only when saving is off.

## Rules

Same as the earlier briefs: Core Plate look, pure logic (binds, conflicts, validation, badge counts) in Rules with tests, numbers in Config, CRLF, no git,
touch targets 44 px, fits 914x421, 1920x1080 and 844x390. Don't change combat timing or input behaviour beyond which key triggers it: prediction,
holding to slide and Bash on the swing key must work with rebound keys. Make an `undo` icon if none fits: 256 px PNG in `art/ui/icons/final/`, the source
script extended, and the ID left as `""` with `-- TODO upload`. Update the docs. Finish with selene, tests and the rojo build passing, then a short
report: files, decisions, results, anything unverified.
