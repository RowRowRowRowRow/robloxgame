# First-join tutorial

A new player's first minute, before their first match: one thing at a time, in a private lane where every door stays locked until that thing is done.

**Files:** `Rules/TutorialRules` (order, what each step lets you press, timeout; tested), `server/Tutorial` (who gets it, the lessons), `server/TutorialRoom` (the lane), `client/Tutorial` (prompts, stars, cheers, the freeze), `client/TutorialGuide` (arrows and glows). **Config:** `Tutorial` (layout, distances, times), `TutorialGuide` (looks).

## The steps

Walk, jump a hurdle, slide, knock someone out, **parry**, **dash past someone**, grab the bomb, bash someone, score. A flat-out run takes about 22 s; there is a cap at `MaxTime` (170 s).

- **Only the step's own button works.** The others show a padlock on the HUD tiles and touch buttons (`State.canUse`), and the server ignores them.
- **Parry and dash can't be missed.** The enemy winds up and its swing is held (`swingResolveAt = math.huge`) until the player presses the button, however long that takes. The client holds its own body, stops the hammer overhead (`SwingAnim.hold`), drains the colour and turns the view to the enemy. Then the real parry or dash runs, with a window that outlasts the swing.
- **Swing and bash** go where the enemy is once it's in reach, wherever the camera points.
- Stuck at the hurdle or the slide for `HelpAfter` seconds: the lane lets them by.
- Prompts show the real key, pad button or touch button (rings and arrows over the game's own touch controls), and follow the player's binds and device.

## Who gets it

- A profile that has never been saved (`profile.tutorial = false`). Records from before the tutorial have no such field and count as done. Finishing saves `true`.
- Out of time, or left half way: back to the lobby (or gone), and it starts again on the next join.
- While it's being decided (`DecideWithin`, 5 s at most), waited for or played, `Tutorial.busy` keeps the player out of matches (`match.isLearning`, read by `Vote`). It starts once `Player.Presence` is Connected, so not under Roblox's ad.
- A lost body (Reset) starts again at the same step, or at the bomb if they were carrying it.
- Without DataStores (Studio without API access) nobody gets it.

## How it's built

A lesson is a practice room for one: `Lesson` inherits `server/Practice` through its metatable and replaces the dummy's thinking, the K.O. rules, who sees the effects and which presses count. So `Practice` methods call each other through `self`, and tell players from dummies by `c.player`. Clients have `State.practice` on as in practice, plus `State.lesson` (`Tutorial_State`). `init.server.luau` sends each player's actions to their `venue`: lesson, practice room or match.

Lanes stand at `Config.Tutorial.Origin`, `Spacing` apart, over 200 studs from every other venue. Each is built when its lesson starts and destroyed after it. Enemies are built two steps ahead and cleared once beaten.

## Testing

- `Config.Tutorial.Force = true` gives it to everyone on every join. Never publish with it on: it also resets the saved flag.
- Drop-off: Creator Hub, the live game, Analytics > Funnels > Onboarding. Joining, starting, one per step finished, then the first matches ([telemetry.md](telemetry.md)). Roblox ignores Studio.

## Checked (Studio, 2026-12-23)

Full runs on keyboard and mouse and on simulated controller buttons; on an emulated iPhone, everything up to the parry; the freeze left alone for 18 s and wrong keys pressed; a reset half way; running out of time during the freeze with a menu open; joining a match straight after; the practice room (carry, bash, K.O., goal) after the refactor; an existing saved profile, which doesn't get it. Not checked: a real new account (and that finishing is saved), two learners at once, a real phone, the last steps on touch. Codex's review didn't run (usage limit).
