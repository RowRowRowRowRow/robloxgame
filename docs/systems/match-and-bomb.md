# Match and bomb

Player-facing rules: README "Bomb" and "Modes and arenas". This file covers the implementation.

**Files:** `Rules/MatchRules.luau`, `Rules/BombRules.luau` (pure, tested), `server/Match.luau` (wiring), `server/World.luau` (arenas). **Config:** `Match`, `Bomb`, `Movement`, `Modes`, `Teams`.

## Match state machine (`MatchRules`)

`Idle → Countdown → Live ⇄ GoalPause → Results → Idle`

- Sides are team names (team modes) or combatant ids (FFA).
- Since 2026-12-15: 2 Teams is 4v4, first to 5, with an 18 s fuse (3v3, 3 and 12 s before).
- **Goal reset** (`Match:_respawnAll`): every combatant goes back to a spawn for the pause. Anyone knocked out comes back now rather than when their respawn timer ends: players get a new character (`LoadCharacter`, then `onCharacterAdded` places and protects them), and bots get a new body at their slot (`_respawnBot`). Each bot respawn takes a sequence number (`botRespawnSeq`), so the K.O.'s pending timed respawn is superseded, and `botRespawning` stops two bodies being built at once; a rig that fails to build retries after 1 s. Before 2026-12-03 the reset teleported K.O. bodies onto the spawns (bots appeared where none should be) and dead players waited out their timer on the K.O. screen. Checked in Studio by calling `Match:eliminate` and `_scoreGoal` from a script: the player and the bot were back on spawns within 0.5 s, no bodies were left, and the timed respawns did nothing afterwards. A knocked-out combatant is recognised by `Combatant.knockedOut` (set in `kill`, cleared in `attach`), not by `Health`: Roblox's default `Health` script regenerated dead humanoids, so a player knocked out more than about 1 s before a goal looked alive and stayed on the ground (fixed by the flag, and `kill` removes that script from the body; verified with a goal 3 s after the K.O.: respawned 0.3 s after the goal). `isValid` also rejects a humanoid in the `Dead` state, for deaths outside `kill`.
- **Bot respawns** all go through `Match:_scheduleBotRespawn` (`botRespawnPending` until it runs). Each frame, a bot that is out of play with no respawn coming (it died outside a K.O., or its body was destroyed) gets one after `RespawnDelay`; none are built once the match reaches Results. Verified: a bot killed with `Health = 0` and one whose body was destroyed both came back after 5.1 s, with no duplicates.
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

- One match at a time. The bomb stays in `workspace.Bomb` outside the pitch models. FFA uses Rect at the origin and Team4 uses Plus at X = 400.
- Team2 rotates per server through `Config.Modes.Team2.maps`, starting with Rect (The Foundry), then Presses (Four Presses) at X = −400. `MapRules.peek` skips missing pitches. Only a successful start commits the next cursor, after the roster check. Cancellations, other modes, goals and respawns leave it alone. Set `Config.ForceMap` to `"Presses"` or `"Rect"` to pin an available map. Clear it to resume after the last one played. `Vote_State.nextMap` previews Team2 and `Match_State.pitch` gives the current pitch, including for late arrivals.
- Four Presses reuses the rectangular court. Each 12 × 16 bed rises eight studs above the slab at local X and Z ±26. Both ends have 16-stud wedge ramps. `Config.Art.Presses` takes four model IDs. Until all four load, visible solids and edge strips mark the same playable surfaces. The hall reuses Rect's art.
- Pickup is a server proximity check (`PickupRadius` + 2 studs from the root), skipping stunned players and the re-grab cooldown.
- The rectangular pitch (Free-for-all and 2 Teams) is 160 x 130 studs since 2026-12-06 (was 140 x 80). Team spawns are 26 studs in from each end wall, spread across the width (z -45, -15, 15, 45, one per player since 4v4 on 2026-12-15); the six FFA spawns sit on an ellipse 50 x 47 studs from the centre. The 4 Teams plus arena is unchanged. Checked in Studio: walls at x ±81 and z ±66, goal rings at x ±71, gravity 137.3; a 2 Teams match spawned the player and bots at x ±54, z -38/0/38; a bot scored on the ring within 21 s; no errors.
- A goal counts when the carrier stands on any goal not keyed by their side (any goal in FFA). Since 2026-12-06 a goal is a small ring on the floor, not an 8 x 10 x 20 box: a team-coloured neon rim with a dark core and a faint white column of light over it (`World` `goal`, `Config.Goal`: `Radius` 4, `WallGap` 9 studs from the end wall so it can be reached from every side, `ColumnHeight` 9). It scores only while the carrier stands on it (`World.onGoal` → `BombRules.onGoalPad`, tested): root within the radius horizontally and no more than `StandTolerance` 0.6 above standing height, so jumping over it doesn't count; sliding across it does. The practice ring sits 16 studs to the side of the dummy. A carrier bot within 3 radii walks straight at the centre (no weave or drift). Known risk: the stand check reads the carrier's replicated height, which a modified client controls (it must still reach the ring). Checked in Studio (practice ring, carrier moved in small steps; a one-frame teleport while carrying trips the anti-cheat and drops the bomb): 6 studs from the centre no goal; on a raised platform over the ring no goal, bomb kept; on the rim 2.8 from the centre, goal. The column is now faint white Neon at 0.92 transparency (2026-12-06, asked for; it was team-coloured at 0.82); the rim and point light carry the team colour.
- Explosion: `Match:eliminate` on the carrier (respawn after `Match.RespawnDelay`), knocks back everyone within `ExplosionRadius`. A hammer hit on the carrier also eliminates it and drops the bomb.
- Drops use `pitch.clamp`. On Presses the server places the bomb on the surface under the last valid sample, inset from either side of a drop. A bad support falls back to centre. Pickup also requires a clear path from the root. The carrier check tests the swept path before scoring, including the height at each ramp crest and edge. It allows for gravity over a replication gap when leaving or reaching raised ground. Falling into the void still drops the bomb and returns the carrier to spawn.
- **Carrier shield** (2026-12-15, `Config.Bomb.ShieldHits` 1, 0 turns it off): `Combatant.setCarrying` gives a fresh shield on every pickup (Match and Practice) and clears it, and its grace, on every way of losing the bomb. A hammer or slam hit on it is `shielded` in `CombatRules.resolveSimultaneous` (tested): the swing counts as a hit (no whiff recovery), the carrier stays up and keeps the bomb, however many land that frame it costs one hit, and the carrier can't be hit for `ShieldGrace` 0.2 s (0.6 until later on 2026-12-15). Breaking it staggers the carrier: any slide ends and its walk is capped at `ShieldBreakSpeedMultiplier` 0.7x `WalkSpeed` for `ShieldBreakSlow` 1.2 s (`CombatRules.carrierSpeed`, tested); Bomb Bash still works, and a wall kick already in the air keeps its momentum. Not yet playtested. The explosion ignores it. The `BR_Shield` attribute draws the shell and the reliable cue `shieldHit` the break (`client/ShieldFx`, `Config.ShieldFx`); your own shell isn't drawn in first person, a toast says when it breaks. Bot matches, 2026-12-15 (idle local player): pickups that scored were 25/63 without it, 26/42 with it, 26/43 with a 0.2 s grace, and 18/48 with it and a 1.1x carrier; matches averaged 90, 88, 87 and 117 s.
- Carrier: `CarrierSpeedMultiplier`, can't swing or dash, glows through walls.

## Bomb Bash (`Config.Bash`)

Replaced Fuse Burn (spend fuse for a sprint) on 2026-12-03: the carrier now has a way to fight back instead of only running.

- The carrier's `Combat_Swing` (left click) goes to `Combat.bash` instead of a hammer swing (Match and Practice; bots call it directly), with the camera aim; Q does nothing while carrying (it was the bash until 2026-12-11).
- It's a committed strike in the swing pipeline (`swingKind = "bash"`): refused unless the combatant carries the bomb and could act (`canAct`, not slide-airborne, not inside an unblocking parry window; a counter-bash after a block closes the window like a counter-swing), `Bash` cooldown from the press, ends the skid and spawn protection. The `swing` cue carries `kind = "bash"`, so clients telegraph it without the hammer animation, and bots react to it with the bash cone.
- **Lunge:** at the press the carrier is pushed along the aim (`LungeSpeed` 28 for `LungeDuration` 0.14 s, about 4 studs; `Windup` 0.15 s and `Cooldown` 2.5 s since 2026-12-03, so it lands before a hammer swing and is ready for a second chaser; shortened to stop 1.5 studs short of an arena wall). The server stores the lunge's start and end (`swingFrom`, `swingOrigin`) and resolves the bash along that line (`CombatRules.lungeConeOrigin`: the cone from the start, middle or end, nearest wins), not from where it sees the carrier: the carrier's client moves it, so the server's view lags behind the lunge (a bash from 9 studs whiffed in Studio before this). Bots defend against the whole reach (`Range` + lunge).
- **Look:** clients play a shoulder ram on the carrier's waist over the carry pose (`SwingAnim.playBash`, `Config.CarryPose.Bash*`): load (twist away, rock back), ram (lead shoulder in, drive forward) landing with the wind-up, hold, recover by 0.5 s. Your own starts on the key press; others' from the `swing` cue; a `swingCancel` stops it. **Sound:** a heavy whoosh on the lunge (`Sounds.BashWhoosh`, played for everyone instead of the hammer's rising charge) and a body-impact thump on a hit (`Sounds.Bash`), both Pro Sound Effects and distinct from the hammer clang.
- Resolves `Windup` later in `Combat.step` with the same snapshot as swings (`CombatRules.resolveSimultaneous`, `lethal = false`): cone `Range`/`HalfAngle` along the lunge. Parried: the carrier is stunned and bounced like any parried attacker (the parrier's refund applies). Whiff: `WhiffRecovery`. Hit: each target (unless a hammer eliminates it the same frame) loses its skid, is stunned `Stun`, gets `Recovery` on its HUD, and is knocked back `Knockback`/`Lift` for `KnockbackDuration`; cue `bash`.
- A wind-up is cancelled (`swingCancel`) if the carrier loses the bomb, is stunned or dies before it resolves.
- Bots: a carrier bashes an enemy within `Bots.BashRange` and `Bots.BashAngle` of its facing, after `ReactionTime`.
- Not yet balanced against people: whether 0.6 s of stun plus ~14 studs gives the carrier too easy an escape is a playtest question.

## Invariants worth testing after any change

- Only one carrier at a time; the bomb part is welded to the carrier or sitting in the arena, never both. The carrier hugs it in front in both arms: a `Weld` with a fixed offset from the UpperTorso (`Config.Bomb.CarryOffset`), so it moves with the arms. The hammer is hidden. The server tags the carrier model `BombCarrier`, and every client holds the arms round the bomb (replacing the walk/jump arm animation, so they stay locked on it) and leans the torso back (`SwingAnim`, `Config.CarryPose`).
- No score while not `Live`.
- A player leaving or dying while carrying drops the bomb.
- Snapshot `scores` order matches `rules.sides`.

## Tests

`tests/run.luau` suites `BombRules`, `MatchRules` and `CombatRules.resolveSimultaneous` (bash cases). The Lune suite also builds both rectangular courts, checks art fallback and exercises rotation with a stubbed roster. Verify live physics, pickup and explosions in Studio.
