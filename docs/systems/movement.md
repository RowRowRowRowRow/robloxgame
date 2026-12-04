# Movement

**Files:** `shared/Rules/MovementRules.luau` (pure, tested), `server/Match.luau` (`playerSkid`, `endSkid`), `server/Combatant.luau` (`skidUntil`), `client/SkidClient.luau` (predicted driver, HipHeight drop), `client/SkidPose.luau` (slide pose on every client), `client/Input.luau`, `client/Fx.luau` (sparks), `client/CameraController.luau` (FOV push, zoom out). Tunables: `Config.Skid`, `Config.SkidPose`, `Config.Camera.SkidZoomOut`.

## Direction

Movement is the game's identity: **momentum you keep by chaining moves on a metal arena.** It should be learnable through one rule (chain a move in time and you keep your speed; break the chain and you drop back to walking pace) and expressive through timing and route choice, not input combos. The planned verbs are Dash (exists), Skid (prototype), Wall kick, and arena pieces (launch vents, conveyors). Don't use rail grinding or graffiti tagging: they belong to *Bomb Rush Cyberfunk*.

Combat hooks: a parry ends the skid (speed is offense and escape; planting your feet is defence, and costs your momentum), a swing ends the skid into a momentum lunge (`docs/systems/combat.md`), and hits stay lethal regardless of speed.

## Practice room

A violet PRACTICE portal on the lobby's west wall leads to a small room (`World.buildPractice`, `server/Practice.luau`, origin (-250, 0, 250)) (120 x 70 studs, `Config.Practice.RoomLength`/`RoomWidth`) with one goal, a bomb with no fuse, and a training dummy. The over-the-shoulder camera stays locked in practice even while the vote panel is open; hold Alt to free the mouse and vote. `Practice` implements Combat's `MatchContext`, so swing, parry, dash, skid and Bomb Bash behave as in a match. The dummy stands still (anchored). It doesn't attack until you switch sparring on at the pedestal next to it (a ProximityPrompt; a SPARRING billboard shows over the dummy while it's on). It can be K.O.'d and respawns after 2 s; a rig that fails to build (at start or on a respawn) is retried every second. A goal returns the bomb to its spot after 1.5 s. The exit portal returns you to the lobby. Practice state reaches the client as `Practice_State`. Players in practice never enter the match roster or snapshots.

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
