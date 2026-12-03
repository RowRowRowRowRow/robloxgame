# Movement

**Files:** `shared/Rules/MovementRules.luau` (pure, tested), `server/Match.luau` (`playerSkid`, `endSkid`), `server/Combatant.luau` (`skidUntil`), `client/SkidClient.luau` (predicted driver, HipHeight drop), `client/SkidPose.luau` (slide pose on every client), `client/Input.luau`, `client/Fx.luau` (sparks), `client/CameraController.luau` (FOV push, zoom out). Tunables: `Config.Skid`, `Config.SkidPose`, `Config.Camera.SkidZoomOut`.

## Direction

Movement is the game's identity: **momentum you keep by chaining moves on a metal arena.** It should be learnable through one rule (chain a move in time and you keep your speed; break the chain and you drop back to walking pace) and expressive through timing and route choice, not input combos. The planned verbs are Dash (exists), Skid (prototype), Wall kick, and arena pieces (launch vents, conveyors). Don't use rail grinding or graffiti tagging: they belong to *Bomb Rush Cyberfunk*.

Combat hooks: a parry ends the skid (speed is offense and escape; planting your feet is defence, and costs your momentum), a swing ends the skid (no lunge), and hits stay lethal regardless of speed.

## Practice room

A violet PRACTICE portal on the lobby's west wall leads to a small room (`World.buildPractice`, `server/Practice.luau`, origin (-250, 0, 250)) with one goal, a bomb with no fuse, and a training dummy. `Practice` implements Combat's `MatchContext`, so swing, parry, dash, skid and Fuse Burn (no fuse cost) behave as in a match. The dummy stands still (anchored) and never attacks (`Config.Practice.DummySwings` false). It can be K.O.'d and respawns after 2 s. A goal returns the bomb to its spot after 1.5 s. The exit portal returns you to the lobby. Practice state reaches the client as `Practice_State`. Players in practice never enter the match roster or snapshots.

## Skid (prototype)

Hold Ctrl / C (gamepad B, touch SKID) while moving.

- **Start:** you must be moving horizontally at `MinEntrySpeed` (12) or more, and the Skid cooldown must be ready. The entry speed is your current horizontal speed, plus `Boost` (8) if SkidBoost is ready (`BoostCooldown` 2 s), capped at `MaxSpeed` (38; `CarrierMaxSpeed` 26 for the carrier). A skid started during a dash takes over the dash velocity, so dash→skid is the momentum chain.
- **Each frame** (`MovementRules.skidStep`):
  - **Steering:** the skid steers towards the flat camera look (touch: move direction) at `TurnRate` 110°/s (carrier 70°/s).
  - **Friction:** it loses `Friction` 12 studs/s per second.
  - **Turn cost:** it loses `TurnSpeedLoss` 30% of speed per 90° turned.
- **End:**
  - **Triggers:** speed falls under `EndSpeed` 13, `MaxDuration` 1.5 s passes, you release the key or jump, or the server ends it. The server ends it on a swing, parry, dash, stun, elimination, explosion knockback, round reset or match end, and when its timer runs out (`MaxDuration + ServerGrace`).
  - **After it ends:** your velocity carries on, and the `Cooldown` of 0.35 s starts.
- **Authority:**
  - **Client:** it owns the physics, through a Plane-mode LinearVelocity, so gravity still applies.
  - **Server:** it gates state and cooldowns (`Move_Skid`), refuses with `Move_SkidEnd`, and sends the `skid` cue on `Fx_Cue` so everyone sees sparks.
  - **Anti-cheat:** the existing speed caps cover the skid (38 is under 110, and the carrier's 26 is under 40).
- **Bots** don't skid yet. The state lives on `Combatant`, so adding them later needs no combat changes.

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
