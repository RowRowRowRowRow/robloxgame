# Combat

Player-facing rules: README "Combat". This file covers the implementation.

**Files:** `Rules/CombatRules.luau` (pure, tested), `server/Combat.luau`, `server/Combatant.luau`, `server/Bots.luau`, `server/Match.luau` (`eliminate`), client `Input`, `SwingAnim`, `Fx` (telegraph), `Hud`. **Config:** `Combat`, `Match.RespawnDelay`, `RateLimit`, `Bots`, `Swing`.

## Design intent

A hammer hit eliminates, so a hit must be earned. Every swing is a readable commitment: a defender who is watching and free to act should parry or dodge it. Hits land by punishing commitments (an attacker's wind-up or whiff, a parried attacker's stun, a spent parry, a swarmed carrier), not by standing close.

## Swing lifecycle (`Combat.swing` → `Combat.step`)

1. **Press:** refused if not Live, carrying, stunned, recovering, already winding up, dead or on `SwingCooldown` (1.0 s from the press). Aim is locked to the validated look direction. `Fx_Play "swing"` (the telegraph) goes to everyone. Swinging ends your own spawn protection.
2. **Wind-up** (`SwingWindup` 0.3 s): attacker at `WindupSpeedMultiplier` speed and can't parry or dash. Stun, death, picking up the bomb or leaving Live cancels the swing.
3. **Resolve:** targets at their **current** server positions (no rewind: the wind-up already pays for the attacker's latency, and rewinding would let a hit land on someone who had already stepped out). Cone `SwingRange` 7, `SwingHalfAngle` 45°, no point-blank auto-hit. `CombatRules.resolveSwing` ignores invulnerable targets, then:
   - anyone in the cone parrying (window `ParryWindow` + latency allowance) → the nearest parrier blocks the whole swing: attacker stunned `ParryStun`, bounced, parry cooldown refunded;
   - otherwise everyone in the cone is eliminated (`Match:eliminate`, cause "hammer");
   - empty cone (or only invulnerable targets) → whiff: `WhiffRecovery` 0.6 s at `RecoverySpeedMultiplier` speed, no actions; the attacker gets `Cooldown("Recovery")`.

## Elimination (`Match:eliminate`)

Used by hammer hits and explosions: drops the bomb if carrying, kills, respawns after `Match.RespawnDelay` (3 s, also `Players.RespawnTime`), then `SpawnProtection` 1.5 s with a ForceField.

## Parry and dash

- Parry: `ParryWindow` 0.25 s (+ latency allowance), `ParryCooldown` 2 s from the press, refunded on a block. Carriers can parry. Fx `parryStart` shows the guard to everyone.
- Successful block: the swing is cancelled, the attacker is stunned `ParryStun` 0.5 s and bounced `ParryKnockback` 10 (about 2 studs, so a counter is in reach). Fx `parry` {parrier, attacker, stun}.
- Missed parry (`CombatRules.parryMissed`, checked in `Combat.step` after swing resolution): slowed to `ParryMissSpeedMultiplier` 0.7 for `ParryMissSlow` 0.8 s from the window end; Fx `parryMiss` and Cooldown `ParrySlow`. No other lock. Speed penalties never stack (`CombatRules.speedPenalty` takes the lowest).
- Dash: `DashSpeed` for `DashDuration`, `DashCooldown` 4 s, invulnerable for `DashInvulnerability` 0.23 s. Carriers can't dash (Q is Fuse Burn).

## Bots

React to every enemy wind-up they're inside the cone of: after `Bots.ReactionTime`, parry with `ParryChance`, else dash sideways with `DodgeChance` (reactions due while stunned retry at the stun's end). After their own successful parry they counter-swing with `CounterChance`. They attack targets in range and in front, and go after stunned, recovering or parry-slowed enemies first. `ParrySpamChance` (default 0) makes them parry blindly when an enemy is near, for testing.

## Measured (bot-only 2 Teams matches)

| Defenders | Swings landed | Parried | Whiffed |
|---|---|---|---|
| Naive (never react) | 53% | 0% | 47% |
| Skilled (parry 0.9 / dodge 0.8, react 0.15-0.25 s) | 13-32% | 30-65% | 15-30% |

Victims' state when hit, skilled defenders (36 eliminations classified over 4 matches): 31 were committed (winding up their own swing, recovering from a whiff, stunned after a parry, parry on cooldown, or carrying while swarmed); 5 were free to act, mostly caught in multi-kills after walking into a swing already under way. Hits are spread across distance bands rather than concentrated up close.

Closed after QA: parry-then-swing (a parry window can't cover your own wind-up), dash-then-swing lunges (no swing while dashing), roster-order trades (same-frame swings resolve simultaneously; mutual hits trade), and cancelling a wind-up by picking up the bomb (no pickup while winding up or recovering).

## Parry tuning (bot-only 2 Teams matches, `tools/playtest/`)

| Experiment | Result |
|---|---|
| Reactive skilled defenders | 30% of parry presses miss; 44% of misses are punished by death within 2 s |
| Parry spammers (`ParrySpamChance` 0.5) | 96% of presses miss, 3 successful blocks in 180 s, swings land ~60% vs ~25% against reactive defenders |
| Counter-kills after a block, knockback 35 | 0 of 6 (the attacker is bounced out of reach) |
| Counter-kills, knockback 10, stun 0.65 / 0.5 | 33% / 29% |

Stun 0.5 was chosen over 0.65 on timing: reaction (~0.2 s) + wind-up (0.3 s) = 0.5 s, so at 0.65 any alert human counter would land on a frozen attacker (a guaranteed kill); at 0.5 only a very fast counter does.

## Exploit surface

Directions are client-chosen but type/NaN-checked; all remotes are rate-limited; every action gate (cooldowns, wind-up, recovery, stun, invulnerability) is server-side. The client only predicts its own animation and greys out inputs.

## Tests

`tests/run.luau` suites `CombatRules` (cone without point-blank), `CombatRules.resolveSwing` (invulnerable targets, parry precedence, whiff, simultaneous resolution).
