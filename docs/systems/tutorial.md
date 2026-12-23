# Tutorial (optional)

A new player is asked once, by a popup in the lobby: **PLAY TUTORIAL** (250 coins for finishing) or **SKIP**. Yes takes them to a private lane, about a minute, one thing at a time, where every door stays locked until that thing is done. It was forced until 2026-12-23; people left when they saw it.

**Files:** `Rules/TutorialRules` (order, what each step lets you press, timeout; tested), `server/Tutorial` (who gets it, the lessons), `server/TutorialRoom` (the lane), `client/TutorialOffer` (the popup), `client/Tutorial` (prompts, stars, cheers, the freeze), `client/TutorialGuide` (arrows and glows). **Config:** `Tutorial` (layout, distances, times), `TutorialGuide` (looks), `Progress.TutorialCoins` (the pay).

## The steps

Walk, jump a hurdle, slide, knock someone out, **parry**, **dash past someone**, grab the bomb, bash someone, score. A flat-out run takes about 22 s; there is a cap at `MaxTime` (170 s).

- **Only the step's own button works.** The others show a padlock on the HUD tiles and touch buttons (`State.canUse`), and the server ignores them.
- **Parry and dash can't be missed.** The enemy winds up and its swing is held (`swingResolveAt = math.huge`) until the player presses the button, however long that takes. The client holds its own body, stops the hammer overhead (`SwingAnim.hold`), drains the colour and turns the view to the enemy. Then the real parry or dash runs, with a window that outlasts the swing.
- **Swing and bash** go where the enemy is once it's in reach, wherever the camera points.
- Stuck at the hurdle or the slide for `HelpAfter` seconds: the lane lets them by.
- Prompts show the real key, pad button or touch button (rings and arrows over the game's own touch controls), and follow the player's binds and device.

## Who gets it

- **Who is asked:** a profile that hasn't finished the tutorial (`profile.tutorial = false`) and hasn't seen the popup (`profile.tutorialOffered = false`). Records from before the tutorial have no `tutorial` field and count as done.
- **Once:** `tutorialOffered` is saved when the player's device says the popup is on screen (it waits for a panel they had open), so it never comes back: not after a skip, running out of time or leaving half way. There is no other way into the tutorial.
- **The popup** comes up in the lobby once `Player.Presence` is Connected, so not under Roblox's ad, and waits `OfferTime` (30 s). No answer, the menu key and B all count as a skip. The daily rewards panel waits for the answer.
- **A slow profile** (over `DecideWithin`): they play first and are asked when they're back in the lobby.
- **The pay:** `ProgressRules.finishTutorial` adds the coins and sets `tutorial = true` in one step, so one save holds both and it can't pay twice. A goal counts only on the score step. The last card shows it.
- While it's being decided (`DecideWithin`, 5 s at most), asked, waited for or played, `Tutorial.busy` keeps the player out of matches (`match.isLearning`, read by `Vote`). After a skip they join the running match like anyone else.
- A lost body (Reset) starts again at the same step, or at the bomb if they were carrying it.
- Without DataStores (Studio without API access) nobody gets it.

## How it's built

A lesson is a practice room for one: `Lesson` inherits `server/Practice` through its metatable and replaces the dummy's thinking, the K.O. rules, who sees the effects and which presses count. So `Practice` methods call each other through `self`, and tell players from dummies by `c.player`. Clients have `State.practice` on as in practice, plus `State.lesson` (`Tutorial_State`). `init.server.luau` sends each player's actions to their `venue`: lesson, practice room or match.

Lanes stand at `Config.Tutorial.Origin`, `Spacing` apart, over 200 studs from every other venue. Each is built when its lesson starts and destroyed after it. Enemies are built two steps ahead and cleared once beaten.

## Testing

- `Config.Tutorial.Force = true` asks everyone on every join. Never publish with it on: it resets the saved flags, so it would pay every time.
- Drop-off: Creator Hub, the live game, Analytics > Funnels > **Tutorial**: popup shown, said yes, one per step finished ([telemetry.md](telemetry.md)). Roblox ignores Studio.

## Checked (Studio, 2026-12-23)

The popup: on desktop and an emulated iPhone 17 Pro; yes by mouse, then the whole lane from a script (250 coins, shown and paid once); skip (no coins, into a match 16 s later); no answer for 30 s; simulated controller buttons (PLAY is selected, B skips). Also a menu open as it arrives (the popup waits, then gets its full time) and a goal reached by teleport from the first step (ignored, no coins). Not checked: a real new account, a real phone or pad.

The lane, from before the popup:

Full runs on keyboard and mouse and on simulated controller buttons; on an emulated iPhone, everything up to the parry; the freeze left alone for 18 s and wrong keys pressed; a reset half way; running out of time during the freeze with a menu open; joining a match straight after; the practice room (carry, bash, K.O., goal) after the refactor; an existing saved profile, which doesn't get it. Not checked: a real new account (and that finishing is saved), two learners at once, a real phone, the last steps on touch. Codex's review didn't run (usage limit).
