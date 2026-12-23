# Learn to score in Practice

_Superseded 2026-12-23: built instead as a private lane before the first match, see [systems/tutorial.md](../systems/tutorial.md)._

## Existing room at 8849ea8

`src/server/Practice.luau` routes attacks to Combat, chooses the nearest eligible pickup and checks the ring with World.onGoal. Everyone shares one bomb and one dummy. There is no fuse or match anti-cheat. Sparring starts off but the switch affects everyone. The dummy returns after 2 s and the bomb after 1.5 s (Config.Practice). `init.server.luau:59-72,209-238` wires Practice to match entry and portals. `Vote.luau:167` lets practising voters join matches. Practice_State only carries active and carrying. It cannot prove a goal.

## Proposal for a first visit

Show one small card after a confirmed new writable profile reaches a quiet lobby. Defer during vote, match, loading or another modal. “Try a practice run? Learn to score in about a minute. Earn 25 coins once.” Equal-size **Show me** and **Skip**. No forced entry or repeat nagging. Save seen on display acknowledgement, including dismissal. Skipping keeps the reward available via Menu → Practice → Learn to play. Completed players see Replay without reward. Existing players get the menu entry only.

| Target elapsed | One instruction at a time | Server evidence |
|---|---|---|
| 0–8 s | “Move toward the dummy.” | Confirm Practice.join and movement from spawn. Highlight dummy spot even during rebuild. |
| 8–22 s | “Face the dummy and swing.” | Own accepted Combat.swing. A miss counts. Show “Aim before you swing.” |
| 22–32 s | “Raise your guard before a hit.” | Own accepted Combat.parry. No need to block or change global sparring. |
| 32–47 s | “Walk up to the bomb to grab it.” | Own Practice._setCarrier transition. Wait out recovery. Follow loose bomb. |
| 47–65 s | “Run onto the glowing goal ring.” | Own Practice._score before clearing carrier. While running show “Swing becomes Bash. In matches, beat the fuse!” |
| 65–75 s | “You scored!” | Confirm saved gift, offer Stay here or Back to lobby. |

End guided prompts at 85 seconds without failing or ejecting anyone. Leave regular Practice open with untimed Continue. Skip exits immediately. Never show a penalty timer.

Track objectives independently per learner. If they grab first, switch to goal and keep that score while they learn swing and guard. If someone holds the bomb for 8 seconds, offer “Ball busy? Try the route.” Require server-observed proximity to bomb spot then floor goal in order, plausible travel time and the same floor-ring test for that player. Substitute for pickup and score only. Never seize the shared bomb. On dummy K.O. retain steps and repoint after reset. On drop return to pickup. Keep one marker visible. Explain that voting into a match pauses the lesson. Clear UI, inputs and markers on leave, death, match transfer or disconnect. Keep partial steps in server memory this session only.

## Input and presentation

Use live bindings from Settings and Config.Controls, matching `Input.luau:325-379`. Roblox [PreferredInput](https://create.roblox.com/docs/input) can change mid-session. Refresh hints and focus without resetting steps.

| Action | Keyboard and mouse defaults | Xbox / PlayStation | Touch |
|---|---|---|---|
| Move and aim | WASD and mouse | Left and right sticks | Thumbstick and drag, face target |
| Swing / Bash | Left click | RT / R2 | SWING / BASH |
| Guard | F or right click | LT / L2 | PARRY |
| Select or dismiss card | Click or focus + Enter, Skip | D-pad, A / cross selects, B / circle dismisses | Tap buttons |
| Skip while moving | Menu (M) → Skip lesson | Menu (Y / triangle) → Skip lesson | Skip chip or MENU |

Free locked cursor like vote for the modal, restore previous camera and focus on exit. Consume modal inputs so jumping and skidding do not fire. Leave gameplay controls free during steps. Use ChatClear, Palette, icons plus text, 44 px minimum targets and no audio-only instructions.

## Server and save plan

- Add Config tutorial values and pure rules for steps and eligibility. Normalize `tutorialSeen` and `tutorialRewarded` in ProgressRules. New profiles start false/false. Migrate existing records missing fields to seen/unpaid, rewarded implies seen. Persist explicit false before deferral. Never infer new from level or failed reads.
- Add rate-limited validated Net intents for shown/start/skip/resume. Reuse Practice join guards, membership checks and Combat return values. Ignore client completion, positions, amounts and FX. Check bounds and implausible jumps for both routes. Send private objective snapshots, no match stats.
- On completion stage +25 regular coins and rewarded together on the locked profile using the serialized Progress claim pattern. Recheck unpaid in the saved revision. Retry the same staged result on timeout, show pending until confirmed. No XP or multipliers. A crash before commit leaves retry available. A committed save survives lost acknowledgement.
- Test migration, skip then replay, duplicate completion, failed save, two learners and a stationary holder, scoring early, vote interruption, controller hot swap, locked cursor and small landscape phone. Time first-time runs on each input. Aim for 90% of uninterrupted guides finishing within 85 s.
