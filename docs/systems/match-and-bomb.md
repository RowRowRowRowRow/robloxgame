# Match and bomb

Player-facing rules: README "Bomb" and "Modes and arenas". This file covers the implementation.

**Files:** `Rules/MatchRules.luau`, `Rules/BombRules.luau` (pure, tested), `server/Match.luau` (wiring), `server/World.luau` (arenas). **Config:** `Match`, `Bomb`, `Movement`, `Modes`, `Teams`.

## Match state machine (`MatchRules`)

`Idle → Countdown → Live ⇄ GoalPause → Results → Idle`

- Sides are team names (team modes) or combatant ids (FFA).
- The live clock only runs in `Live`; it pauses for goal pauses. The winning goal also goes through `GoalPause` (`MatchRules.pendingWinner`) so the goal can be seen before Results. A goal scored with 1.5 s or less of fuse left plays a PHOTO FINISH banner.
- In FFA, a player who leaves is removed from the standings (`MatchRules.removeSide`).
- Ends on `GoalsToWin`, on time (leader wins; a tie goes to sudden death, next goal wins) or by forfeit when the last human leaves (the match goes straight to `Idle`, no results screen).
- Events: `LiveStarted`, `Goal`, `SuddenDeath`, `MatchEnded{winner, reason}`, `PauseEnded`, `ResultsEnded`. `Match:_handleRuleEvents` turns them into messages, sounds, respawns and lobby returns.

## Bomb state machine (`BombRules`)

`AtCentre → Carried → (Loose | Exploded→Respawning | Scored→Respawning) → AtCentre`

- The fuse burns only while carried and doesn't reset on a steal (`FuseResetsOnPickup = false`). It resets after a goal or an explosion.
- The last carrier can't re-grab for `RepickupCooldown`.
- Events: `PickedUp`, `Dropped`, `Exploded`, `Scored`, `Respawned`.

## Server wiring (`Match`)

- One match at a time; `Match.pitch` picks the arena per mode (`Rect` at the origin, `Plus` at x=400). The bomb part is `workspace.Bomb`, outside both arenas.
- Pickup is a server proximity check (`PickupRadius` + 2 studs from the root), skipping stunned players and the re-grab cooldown.
- A goal counts when the carrier's position is inside any goal not keyed by their side (any goal in FFA).
- Explosion: `Match:eliminate` on the carrier (respawn after `Match.RespawnDelay`), knocks back everyone within `ExplosionRadius`. A hammer hit on the carrier also eliminates it and drops the bomb.
- Dropped bombs are clamped into the arena (`pitch.clamp`). Falling below the floor teleports you back and drops the bomb.
- Carrier: `CarrierSpeedMultiplier`, can't swing or dash, glows through walls.

## Fuse Burn (`Config.Burn`)

- The carrier's `Combat_Dash` goes to `Match:tryBurn` instead of a dash (bots call the same function). Refused unless Live, carrier, valid, not stunned, `Burn` cooldown ready and `BombRules:burn` accepts (fuse after cost >= `MinFuseAfter`).
- Success: fuse minus `FuseCost`, `combatant.burnUntil = now + Duration` (speed `WalkSpeed * SpeedMultiplier` in `_desiredSpeed`), `Cooldown("Burn")` to the player, `Fx_Play "burn"`, and a Bomb_State broadcast with `burnUntil`.
- `burnUntil` is cleared on drop, goal, explosion, pickup, respawn and cleanup; `_desiredSpeed` also requires the combatant to still be the carrier.
- Bots burn when an enemy is within `Bots.BurnRange` and at least `Bots.BurnMinFuseLeft` fuse would remain.
- Balance (bot playtests, 2 Teams): about 1.5x the goals per minute of no-burn play (3.9 vs 2.5), explosion rate unchanged once bots stopped burning into a near-empty fuse. 1.45 x 1.0 s gains about 8 studs on a chaser, a bit less than one dash wins back.

## Invariants worth testing after any change

- Only one carrier at a time; the bomb part is welded to the carrier or sitting in the arena, never both. The carrier hugs it in front in both arms: a `Weld` with a fixed offset from the UpperTorso (`Config.Bomb.CarryOffset`), so it moves with the arms. The hammer is hidden. The server tags the carrier model `BombCarrier`, and every client holds the arms round the bomb (replacing the walk/jump arm animation, so they stay locked on it) and leans the torso back (`SwingAnim`, `Config.CarryPose`).
- No score while not `Live`.
- A player leaving or dying while carrying drops the bomb.
- Snapshot `scores` order matches `rules.sides`.

## Tests

`tests/run.luau` suites `BombRules` (including burn) and `MatchRules`. The wiring (goals, pickup, explosion) is checked by playtesting only.
