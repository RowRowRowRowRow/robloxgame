# Movement

**Files:** `shared/Rules/MovementRules.luau` (pure, tested), `server/Match.luau` (`playerSkid`, `endSkid`), `server/Combatant.luau` (`skidUntil`), `client/SkidClient.luau` (predicted driver, HipHeight drop), `client/SkidPose.luau` (slide pose on every client), `client/Input.luau`, `client/Fx.luau` (sparks), `client/CameraController.luau` (FOV push, zoom out). Tunables: `Config.Skid`, `Config.SkidPose`, `Config.Camera.SkidZoomOut`.

## Direction

Movement is the game's identity: **momentum you keep by chaining moves on a metal arena.** It should be learnable through one rule (chain a move in time and you keep your speed; break the chain and you drop back to walking pace) and expressive through timing and route choice, not input combos. The planned verbs are Dash (exists), Skid (prototype), Wall kick (prototype), and arena pieces (launch vents, conveyors). Don't use rail grinding or graffiti tagging: they belong to *Bomb Rush Cyberfunk*.

Combat hooks: a parry ends the skid (speed is offense and escape; planting your feet is defence, and costs your momentum), a swing ends the skid into a momentum lunge (`docs/systems/combat.md`), and hits stay lethal regardless of speed.

## Gravity

`Workspace.Gravity` is `Config.Movement.Gravity`, 0.7x Roblox's 196.2 (137.3), set at server start (it replicates). Since 2026-12-05 (0.85x, then 0.75x, then 0.7x on 2026-12-06), for floatier, longer air time; a plain jump now rises ~9.1 studs instead of ~6.4 (Combat.SlamHeight 10 stays above it). Being tried for feel; the slam's drop speed reads the live gravity.

## Practice room

A violet PRACTICE portal on the lobby's west wall leads to a small room (`World.buildPractice`, `server/Practice.luau`, origin (-250, 0, 250)) (120 x 70 studs, `Config.Practice.RoomLength`/`RoomWidth`) with one goal, a bomb with no fuse, and a training dummy. The over-the-shoulder camera stays locked in practice even while the vote panel is open; hold Alt to free the mouse and vote. `Practice` implements Combat's `MatchContext`, so swing, parry, dash, skid and Bomb Bash behave as in a match. The dummy stands still (anchored). It doesn't attack until you switch sparring on at the pedestal next to it (a ProximityPrompt; a SPARRING billboard shows over the dummy while it's on). It can be K.O.'d and respawns after 2 s; a rig that fails to build (at start or on a respawn) is retried every second. A goal returns the bomb to its spot after 1.5 s. The exit portal returns you to the lobby. Practice state reaches the client as `Practice_State`. Players in practice never enter the match roster or snapshots.

## Wall kick (prototype, 2026-12-04)

No new input: press jump again while in the air next to any solid, near-vertical wall (`client/WallKick.luau`; rules `MovementRules.wallKick`, tested; tunables `Config.WallKick`).

- **Trigger:** a fresh jump press (a held key's repeats don't count) at least `MinAirTime` 0.1 s after leaving the ground, with a wall within `Reach` 2.6 studs (raycast along our velocity, facing and 8 directions, at two heights; characters and the dummy don't count). A press up to `Buffer` 0.12 s before reaching the wall still kicks. In a corner it uses the nearest wall we're moving into or along. One kick per airtime; touching the ground rearms it.
- **Speed-based:** out speed `BaseSpeed` 16 + `SpeedScale` 0.6 x incoming horizontal speed, capped at `MaxSpeed` 40, so a full slide comes back out at full speed (carrier 12 + 0.35x, cap 22). Incoming speed is the fastest of the last 0.25 s, because hitting the wall stops you before the press is read. You keep `AlongKeep` 85% of your speed along the wall, and at least `MinPushFraction` 55% of the kick pushes you off it; moving away from the wall (more than 30% of your speed) gives no kick. Upward pop `UpSpeed` 30 + 0.15x speed (cap 36; carrier 26, cap 28).
- **Physics:** the pop is set once; the push is held by a planar LinearVelocity (named `KnockbackVelocity`, so a slam or a real knockback replaces it), because the Humanoid's air control snaps you to walking speed. Straight for `HoldTime` 0.3 s, then **carried until you land** (2026-12-05; before, the push ended after 0.3 s and fast kicks dropped to walking speed mid-air): `MovementRules.kickAirStep` (tested) bleeds `AirDrag` 4 studs/s per second, never under walking speed, and steers toward the stick at `AirTurnRate` 120°/s (carrier 90°/s), but only within `AirSteerAngle` 110° of the motion, so still holding forward into the wall neither brakes you nor turns you back. On landing the speed eases to walking speed over `LandBlend` 0.18 s; a skid pressed then takes over the carried speed (`SkidClient.begin` reads the planar velocity). The character faces its motion while carried. A kick ends the skid.
- **Server (`Combat.wallKick`, remote `Move_WallKick(normal)`):** refused unless free to act (`canAct`), not dashing or parrying, not already kicked this airtime, off `Cooldown` 0.35 s, and an arena wall facing `normal` is within `ServerReach` 4 studs + `LagComp` 0.3 s of the server-seen speed (three heights). Refused (any reason, including a stun or an action lock): it stops the player's horizontal speed and sends `Move_WallKickRefused`, which undoes the client's locks and drops the carried momentum. Accepted: the skid ends and the `wallKick` cue goes to everyone. The kick's airtime (`Combatant.kickAirUntil`, `AirTime` 1.5 s) ends when the server sees ground after `JumpGrace` 0.3 s (`updateKickAir`, every frame in Match and Practice).
- **Combat:** a swing in the air after a kick is the slam (`isSlamAirborne`, which also needs the server to see you off the ground, so a kick accepted while standing can't open it). Parry and dash wait for the landing (client and server); the carrier can Bomb Bash in the air after a kick (since 2026-12-05). The bash ends the kick's carried momentum (client `WallKick.stopCarry`; a bash blocked by a wall sends a zero knockback), and its 0.14 s lunge holds you level, a brief air hang, before you fall. Bots don't wall-kick.
- **Look:** `KickPose` (pushing leg driven back, other knee tucked, free arm flung up, body tucked) for `PoseTime` 0.45 s; the character turns to face the way it kicked off; a ring on the wall at the foot, a puff, a short streak behind the body (gold for the carrier, warm white otherwise); a hollow metal thunk (`Sounds.WallKick`, Pro Sound Effects) and a light whoosh. Your own plays on the press; the server's echo is skipped.
- **Measured in Studio** (practice room wall, keyboard): ran in at 18 studs/s, jumped, pressed jump again at the wall: kicked out at 24 studs/s with a pop of about 5 studs, server accepted; a swing 0.15 s later was a slam that landed on time. A kick off the practice wall while in a match (not that arena) was refused: speed stopped, and the swing after it was a normal swing. Not checked: how the pose and effects look to a person, the carrier's kick live (unit-tested only), corners, gamepad and touch.
- **Measured 2026-12-05** (gravity 0.85x, W held toward the wall throughout): 38 studs/s in → 37 out, held at 37 through the air, landed at 0.56 s, eased to 18 by 0.77 s. A slam right after was accepted with radius 13.8 (16.2 before the server bounded it by observed motion; both with the first radius numbers, since cut to 0.6x). Not yet felt by a person.

## Skid (prototype)

Hold Ctrl / C (gamepad B) while moving. On touch-only devices the SKID button toggles it (tap on, tap off).

- **Start:** you must be moving horizontally at `MinEntrySpeed` (10) or more, and the Skid cooldown must be ready. The entry speed is your current horizontal speed, plus `Boost` (8; carrier `CarrierBoost` 4) if SkidBoost is ready (`BoostCooldown` 2 s), capped at `MaxSpeed` (40; `CarrierMaxSpeed` 26 for the carrier). A skid started during a dash takes over the dash velocity, so dash→skid is the momentum chain.
- **Each frame** (`MovementRules.skidStep`):
  - **Steering:** the skid steers towards the flat camera look (touch: move direction) at `TurnRate` 110°/s (carrier 70°/s).
  - **Friction:** it loses `Friction` 7 studs/s per second.
  - **Turn cost:** it loses `TurnSpeedLoss` 30% of speed per 90° turned.
- **End:**
  - **Triggers:** on the ground, speed falls under `EndSpeed` 13 or `MaxDuration` 2.2 s passes (carrier `CarrierMaxDuration` 1.5 s); you release the key on the ground; you jump within `JumpCooldown` of the slide starting; you land from a slide-jump without the key; or the server ends it. The server ends it on a swing, parry, dash, stun, elimination, explosion knockback, round reset or match end, and when its timer runs out (`MaxDuration + ServerGrace`).
  - **After it ends:** your velocity carries on, and the `Cooldown` of 0.35 s starts.
- **Authority:**
  - **Client:** it owns the physics, through a Plane-mode LinearVelocity, so gravity still applies.
  - **Server:** it gates state and cooldowns (`Move_Skid`), refuses with `Move_SkidEnd`, and sends the `skid` cue on `Fx_Cue` so everyone sees sparks.
  - **Anti-cheat:** the existing speed caps cover the skid (40 is under 110, and the carrier's 26 is under 40).
- **Slide-jump** (Pass B of `docs/proposals/combat-movement-overhaul.md`; rules and server by Codex, client by Claude Code):
  - **Takeoff:** jump during a slide, at least `JumpCooldown` 0.15 s (carrier 0.3) after it started or last landed. You keep `JumpRetention` (100%) of your horizontal speed. In the air there's no friction and you steer at `AirTurnRate` 40°/s (carrier 30°/s). Jumping earlier ends the skid, as before.
  - **Landing:** with the key held, or pressed within `LandWindow` 0.25 s of touching down, the slide continues with `LandBoost` +4 (carrier +2; it ignores `BoostCooldown`) and a fresh duration, so the chain goes on. Otherwise the skid ends and you drop to walking pace.
  - **Combat:** a swing while airborne in a slide-jump is the slam (`docs/systems/combat.md`; the server accepts it via `Combatant:isSlamAirborne`: its own floor raycast, or within `Combat.SlamJumpGrace` 0.3 s of accepting the jump; a stale jump flag on a grounded skid gets neither a slam nor a swing). Otherwise no parry while airborne in a slide-jump (the client blocks the input; the server refuses it via `Combatant:isSlideAirborne`, from its own flag or a floor raycast, and keeps refusing after a mid-air release until you're back on the ground, capped at `MaxAirTime` 2 s). Dash is still allowed.
  - **Remote:** `Move_Skid(active, phase?)`: `(true)` start, `(false)` end, `(true, "jump")`, `(true, "land")`. Invalid phases are dropped; a phase the server rejects ends the skid. Rate limit 16/s.
  - **Look:** a white ring and a lighter whoosh on takeoff (no sparks in the air), a gold ring, a puff and the scrape on a chained landing. The view widens by 3° during a dash.
  - **Measured in Studio** (practice room, keys W, C, Space): walk 18 → slide 25 → about 24 through the first jump → 26 after a held landing → about 24 through the second jump → released mid-air: the slide ended on landing and speed returned to 18. A swing fired at the server mid-air was refused. No errors. Not yet felt by a person, and touch is untested.
- **Bots** skid toward far, straight-ahead targets (`BotRules.shouldSkid`, `Config.Bots` skid keys); the server simulates their slide.

### Look

- **Body:** the skidder's own client lowers `Humanoid.HipHeight` by `SkidPose.HipDrop` (0.8 studs), so the body (and a carried bomb) really drops; it replicates as the root's position.
- **Slide pose** (`SkidPose`, on every client; the server's `skid` cue drives it for other players, input drives your own): the right leg goes straight out in front, the left folds under, and the hips lean back. It replaces the walk animation on those joints, so the legs don't run mid-slide. The legs fold by how far the body has really dropped (a raycast to the floor, one frame ahead while falling) or by the timer, whichever is further along. The body drops and rises through physics, which lags any timer, so this keeps the feet out of the floor on the way down and back up. Measured in a real skid: the lowest leg point stays at or above the floor (+0.06), while plain walking with the default animation dips about 0.3 below it.
- **Camera:** pulls back `Camera.SkidZoomOut` (3 studs) and widens the FOV by 6, both eased.
- **Carrying:** the arms stay locked round the bomb through the skid (`Config.CarryPose`).

### Measured in Studio (Studio playtest, keyboard input)

| Case | Speed | Ground covered |
|---|---|---|
| Walk → skid (boost ready) | 26, down to 13 in ~1.1 s | ~21 studs (walking: ~20) |
| Dash → skid | 70 (dash), then 37, down to 20 at the 1.5 s cap | ~40 studs in 1.5 s (walking: ~27) |
| Carrier walk → skid | 25 (carrier cap 26), down to 13 | Bomb kept; no anti-cheat strikes |

A plain skid is mostly a burst plus a lower profile; the reward is in chaining it out of a dash. Nobody has played it by hand yet: feel, the slide pose and touch steering are all unchecked.
