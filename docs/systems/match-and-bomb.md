# Match and bomb

Player-facing rules: README "Bomb" and "Modes and arenas". This file covers the implementation.

**Files:** `Rules/MatchRules.luau`, `Rules/BombRules.luau` (pure, tested), `server/Match.luau` (wiring), `server/World.luau` (arenas). **Config:** `Match`, `Bomb`, `Movement`, `Modes`, `Teams`.

## Match state machine (`MatchRules`)

`Idle → Countdown → Live ⇄ GoalPause → Results → Idle`

- Sides are team names (team modes) or combatant ids (FFA).
- The live clock only runs in `Live`; it pauses for goal pauses.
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
- Explosion: kills the carrier (respawn after `CarrierRespawnDelay`), knocks back everyone within `ExplosionRadius`.
- Dropped bombs are clamped into the arena (`pitch.clamp`). Falling below the floor teleports you back and drops the bomb.
- Carrier: `CarrierSpeedMultiplier`, can't swing or dash, glows through walls.

## Invariants worth testing after any change

- Only one carrier at a time; the bomb part is welded to the carrier or sitting in the arena, never both.
- No score while not `Live`.
- A player leaving or dying while carrying drops the bomb.
- Snapshot `scores` order matches `rules.sides`.

## Tests

`tests/run.luau` suites `BombRules` and `MatchRules`. The wiring (goals, pickup, explosion) is checked by playtesting only.
