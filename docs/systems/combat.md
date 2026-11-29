# Combat

Player-facing rules: README "Combat". This file covers the implementation.

**Files:** `Rules/CombatRules.luau`, `Rules/PositionHistory.luau` (pure, tested), `server/Combat.luau`, `server/Combatant.luau`, `server/Bots.luau`, `shared/Knockback.luau`, client `Input`, `SwingAnim`, `KnockbackClient`. **Config:** `Combat`, `LagComp`, `AntiCheat`, `RateLimit`, `Bots`, `Swing`.

## Swing (`Combat.swing`)

1. Cooldown check (`SwingCooldown`); carriers can't swing (`CarrierCanSwing`).
2. Lag compensation: each target's position is read from its history at `now - rewind`, where `rewind = clamp(ping/2 + InterpolationDelay, 0, MaxRewind)`. Bots don't rewind.
3. Targets inside the cone (`SwingRange`, `SwingHalfAngle`; point-blank under 1.5 studs always hits).
4. `CombatRules.resolveSwing`: if anyone hit is parrying, the nearest parrier blocks the whole swing. The attacker is stunned (`ParryStun`) and bounced, the parry cooldown is refunded, and nobody is hit.
5. Otherwise every target gets knockback; a carrier hit `CarrierHitsToDrop` times within `CarrierHitMemory` drops the bomb.

## Parry and dash

- Parry window `ParryWindow` plus a latency allowance `clamp(ping/2, 0, ParryLatencyAllowanceMax)`; cooldown `ParryCooldown`. Carriers can parry.
- Dash: `DashSpeed` for `DashDuration`, cooldown `DashCooldown`; carriers can't dash. The server sets the velocity and exempts the player from the anti-cheat speed check for the duration.

## Combatant

One interface for players and bots: knockback (server sets velocity; the owning client re-applies it through the `Knockback` remote), stun, cooldowns (`Cooldown` remote to the player), highlights, hammer model, position history. Combat and match code must not branch on player vs bot.

## Client side

`Input` sends intent (`Combat_Swing` with the look direction, `Combat_Parry`, `Combat_Dash` with the move direction) and plays your own swing at once. `SwingAnim` poses joints by writing `Transform` in `PreSimulation`. Other players' swings arrive as `Fx_Play "swing"`.

## Exploit surface

- Look/move directions are client-chosen (by design) but type- and NaN-checked; all remotes are rate-limited.
- Speed hacks: sampled every `SampleInterval`; over `MaxSpeed` drops the bomb and adds a strike; `StrikesToFlag` only logs a warning. No kicks.

## Tests

`tests/run.luau` suites `CombatRules`, `CombatRules.resolveSwing` and `PositionHistory`. Hit feel at real latency is untested.
