# Combat

Player-facing rules: README "Combat". This file covers the implementation.

**Files:** `Rules/CombatRules.luau` (pure, tested), `server/Combat.luau`, `server/Combatant.luau`, `server/Bots.luau`, `server/Match.luau` (`eliminate`), client `Input`, `SwingAnim`, `Fx` (telegraph, miss and stun tints), `CombatCues` (off-screen attacker arrow, own-miss vignette, KO toast), `Hud`. **Config:** `Combat`, `Match.RespawnDelay`, `RateLimit`, `Bots`, `Swing`, `Hammer`, `Ragdoll`.

## Design intent

A hammer hit eliminates, so a hit must be earned. Every swing is a readable commitment: a defender who is watching and free to act should parry or dodge it. Hits land by punishing commitments (an attacker's wind-up or whiff, a parried attacker's stun, a spent parry, a swarmed carrier), not by standing close.

## Swing lifecycle (`Combat.swing` → `Combat.step`)

1. **Press:** refused if not Live, carrying, stunned, recovering, locked out by a missed parry, still dashing, already winding up, dead or on `SwingCooldown` (1.2 s from the press). Also refused inside your own parry window, unless that window has already blocked a swing: then the swing (a counter) is allowed and closes the window, so a window never covers its own wind-up. Aim is locked to the validated look direction. `Fx_Play "swing"` (the telegraph) goes to everyone. Swinging ends your own spawn protection.
2. **Wind-up** (`SwingWindup` 0.35 s): attacker at `WindupSpeedMultiplier` speed and can't parry or dash. Stun, death, picking up the bomb or leaving Live cancels the swing.
3. **Resolve:** targets at their **current** server positions (no rewind: the wind-up already pays for the attacker's latency, and rewinding would let a hit land on someone who had already stepped out). Cone `SwingRange` 18 (8, then 16 until 2026-12-11; bots attack from `Bots.SwingRange` 14.5), `SwingHalfAngle` 50°, no point-blank auto-hit. **Vertical aim** (2026-12-06): a player's swing also needs some part of the target's body (root ± `SwingBodyHalfHeight` 2.5) within `SwingVerticalHalfAngle` 25° of the aim's pitch (`CombatRules.inSwingCone`, tested). The client sends the camera's yaw with the pitch toward what the centre of the screen hits (`Input` `aimDirection3D`; touch aims flat); the server clamps it to `SwingMaxPitch` 75° and stores it in `Combatant.swingPitch`; a player swing with no aim counts as level. So mid-air you look down at an enemy below to hit them. Bots, the bash and the slam skip the check; bots read a player's pitch when judging whether a swing threatens them. Measured in Studio against the practice dummy 6 studs away (swing remote fired with set aims): level on the ground K.O.; 60° up whiffed; from 5.5 studs above, aimed down at it K.O.; aimed level whiffed. Not checked: real mouse aim through `aimDirection3D`, gamepad, touch. `CombatRules.resolveSwing` ignores invulnerable targets, then:
   - anyone in the cone parrying (window `ParryWindow` + latency allowance) → the nearest parrier blocks the whole swing: attacker stunned `ParryStun`, bounced. The window stays open to its normal end and blocks every swing that resolves in it; the parry cooldown refunds once per window;
   - otherwise everyone in the cone is eliminated (`Match:eliminate`, cause "hammer");
   - empty cone (or only invulnerable targets) → whiff: `WhiffRecovery` 0.8 s at `RecoverySpeedMultiplier` speed, no actions; the attacker gets `Cooldown("Recovery")`.

## Slam (2026-12-04)

A swing pressed while airborne in a slide-jump (`Combatant.isSlamAirborne`) is a slam (`Combat.luau` local `slam`, `swingKind = "slam"`). The landing point is fixed at the press: the momentum start (`momentumStart`, lag-compensated), plus the lift's forward drift (`SlamForward` 14 x `SlamLiftTime` 0.3 s, stopped 1.5 studs short of a wall), dropped to the floor. The attacker is lifted (`SlamLift` 28 up, `stop`), coasts, then `SlamDropTime` 0.25 s before impact is driven straight down, fast enough to land within `SlamDropTime - SlamDropLatency` (a late client still lands by impact); `Knockback.apply` ends any downward push when the floor is within the next frame's travel (raycast in the root's collision group, so K.O. bodies don't count) and sets the body on it (held on, the push pressed the body into the floor and physics launched it ~20 studs back up). Fall rescues and goal resets stop a slam's lift too (`Combat.cancelWindup` sends a zero knockback). It resolves `SlamWindup` 0.6 s after the press: everyone within the slam's radius horizontally (`CombatRules.slamRadius`, tested, from speed at the press since 2026-12-05: `SlamRadius` 7.2 + `SlamRadiusPerSpeed` 0.216 per stud/s over `SlamRadiusMinSpeed` 18, up to `SlamMaxRadius` 12 (cut to 0.6x of 12/0.36/20 after a play test: far too big); the speed is the replicated velocity but no more than the path the server saw the attacker cover in the last 0.3 s, `Combatant.recentSpeed`, so a client can't fake it; stored per slam in `Combatant.slamRadius`) and `SlamHeight` 10 vertically (8 until gravity went to 0.75x, when a plain jump started clearing it) of the landing (`CombatRules.inSlamRadius`, tested) is K.O.'d, unless parried (`SlamParryStun` 0.9 s) or a whiff (`SlamWhiffRecovery` 1.0 s). `SlamCooldown` 2.5 s.

**Cues:** the swing cue carries `kind = "slam"`, `landing`, `floorY` and `radius`; clients play the overhead slam (`SwingAnim.slamPoseAt`) and draw a red warning disc at `floorY` (on Presses the client projects strips of the disc onto each floor, ramp and deck under it), one per attacker, removed on `swingCancel`, elimination, or the end of the wind-up. `slamImpact` (shockwave, boom, shake) fires at the landing unless parried. Fall rescues and goal resets call `Combat.cancelWindup`, which emits `swingCancel`. Your own predicted swing skips the server echo only if it was the same kind (`SwingAnim.startedRecently(model, window, slam)`). Bots defend inside the radius plus their margin and time the reaction to the impact (`swingResolveAt - ParryWindow / 2`), not the press.

On Presses, the server checks lift clearance and support before using the cooldown. Combat rays use only the court's collidable parts. The movement checks include the body radius, and a wall kick needs a vertical side of a bed or wall. Ramp parts never count as kick walls.

**Measured in Studio** (practice dummy): slide-jump then swing: slam cue 0.05 s after the jump, landing 4 studs ahead, root peaks ~17 studs, is back on the floor 0.1 s before impact with no bounce, disc on the floor, dummy 6.5 studs away K.O.'d, disc gone at the end. A grounded skid then swing is a normal swing. Not tested: parrying a slam (same code path as a hammer parry, longer stun), bots against a slam, and a real mouse click (the test fired the swing remote when the character was airborne, as Input does). Known risk accepted: a modified client could send a jump and a swing within `SlamJumpGrace` while grounded; it still gets lifted, with the same slow, parryable slam.

## Momentum lunge (2026-12-04)

A swing started mid-skid, or within `MomentumGrace` (0.3 s) of a skid or dash ending (`CombatRules.hasMomentum`, tested; `Combatant.skidEndedAt` is set in `clearSkid(now)`), lunges along the aim (`MomentumLungeSpeed` 26 for `MomentumLungeDuration` 0.2 s, about 5 studs) through the wind-up, using the same `startLunge` helper as Bomb Bash: stopped 1.5 studs short of an arena wall, ending dead where aimed (`Knockback.apply` with `stop`), and resolved along the lunge path (start, middle, end), not from where the server sees the attacker.

**Where it starts:** the attacker's client moves it, and the server's view lags far behind fast movement (in Studio it was 13 studs behind the client 0.22 s after a dash, with zero velocity). A lunge right after a dash starts at the dash's end, which the server computes in `Combat.dash` (`Combatant.dashEndPos`, wall-clamped). Out of a skid it starts at the server's view pushed ahead along the replicated velocity by `MomentumLagComp` (0.2 s), at most `MomentumLagMax` (6 studs). Fall rescue clears momentum and cancels a swing in progress (`Combatant.forgetMomentum`).

**Telegraph and bots:** the swing cue carries `lunge`; clients draw the arc and measure the loud-cone and off-screen warnings from where it lands. Bots defend along the lunge (`lungeConeOrigin` with their margin), and a bot with momentum swings from up to a lunge further.

**Measured in Studio** (practice dummy): standing swing from 12 studs whiffs; dash from 24 studs then swing lunges 5.2 studs and K.O.s; dash from 32 studs whiffs. Bot 2 Teams match: 7 of 23 bot swings lunged (6 out of a skid, 1 after a dash), no errors. Not yet tried by hand out of a skid.

## Elimination (`Match:eliminate`)

Used by hammer hits and explosions: drops the bomb if carrying, kills, respawns after `Match.RespawnDelay` (3 s since 2026-12-11, was 5 s; also `Players.RespawnTime`, with a 0.25 s `PlayerRespawnGrace` fallback). Bot-only 2-team playtests on 2026-12-11 (7 matches at 5 s vs 6 at 3 s; the idle local player made Orange short, so Blue won all of them): matches ran 50 s -> 57 s on average, goals per minute 4.4 -> 4.2, K.O.s per minute 11.8 -> 11.1, carries ended by a K.O. 55% -> 50%, bots alive 57% -> 63% of the time. Within noise for samples this small; no sign it makes scoring much harder, then `SpawnProtection` 1.5 s with a ForceField.

**K.O. ragdoll** (cosmetic, `Combatant:kill(fling)` / `Combatant:ragdoll`; also the practice dummy):
- **Limbs go loose:** every joint except the root (found by the parts it connects) is switched off. The root joint is replaced by a rigid `WeldConstraint` (root made massless): the `AnimationConstraint` was too weak to hold a flung body, so the non-colliding root came apart, sank through the floor and dragged the body after it (seen on explosion deaths). Any forced velocity on the root (`KnockbackVelocity`, `SkidVelocity`) is removed; the dying player's client drops its own and ignores knockback while dead. On the upgraded R15 rigs each `AnimationConstraint` already has a limited `<Joint>BallSocket` partner, which takes over; classic Motor6D joints get a new limited socket (`Ragdoll.JointAngle`, `TwistAngle`).
- **Thrown:** the server takes network ownership of every part and sets its velocity from `CombatRules.deathFling` (tested): away from the attacker on a hammer K.O. (`HitFling` 42, `HitLift` 26), up and out in a random direction when the bomb goes off in your hands (`ExplosionFling` 38, `ExplosionLift` 62; the exploding carrier gets no blast knockback, only this fling), plus a tumble (`Spin`).
- **Lands and stays:** limbs collide (the root doesn't), and the dead humanoid's state machine is switched off once the death has registered, so it stops resetting the limbs' collisions (bodies fell through the floor after ~2.5 s without it). The body lies there until the respawn replaces it.
- **Respawn:** because the server takes the body over, Roblox's own respawn never sees a player's death (players stayed dead after a K.O.). `Match.eliminate` respawns players itself with `LoadCharacter` after `RespawnDelay` + 0.25 s, unless they already have a new character or left; it isn't tied to the match, so a player knocked out as the match ends still comes back. Verified in Studio: bomb explosion at +13.3 s, new character at +18.8 s.
- **Dressing the new body** (`Combatant:_dressPlayer`): at `CharacterAdded` a player's body has stand-in limbs and isn't in the world yet. Roblox then swaps in the avatar's own limbs, scales them and parents the body. The hammer and armour go on after that, and again if a limb is swapped later. Anything else welded to a player's limbs has to wait too; the root part and the Humanoid are never swapped.
- **Collision groups:** live characters are `Characters`, bodies become `Ragdoll`. A body hits the map but never a live character, so a corpse can't shove the carrier, and the server's slide-airborne raycast ignores bodies (found in Codex's review).
- **Measured in Studio:** a bot K.O. threw the body about 21 studs; it settled lying flat at floor level and stayed there. After the root weld (2026-12-03): the player's own explosion death threw the body ~35 studs and it lay at floor level (torso Y 0.6) with the root attached; a bot hammer K.O. threw it ~25 studs, same result.

## Parry and dash

- Parry: `ParryWindow` 0.25 s (+ latency allowance), `ParryCooldown` 3 s from the press, refunded once per window on a block. Refused while your own window is open. Switches: `ParryEnabled` (everyone) and `CarrierCanParry` (default false since 2026-12-03: the carrier answers with Bomb Bash). Picking up the bomb with a window open ends it with no miss penalty (`Combat.onPickup`, cue `parryCancel`), and a window can't block once its owner carries. Carrier bots answer a wind-up with a bash instead. Allowed while skidding: an accepted parry ends the skid. Fx `parryStart` shows the guard to everyone.
- Successful block: the swing is cancelled, the attacker is stunned `ParryStun` 0.5 s and bounced `ParryKnockback` 10 (about 2 studs, so a counter is in reach). Fx `parry` {parrier, attacker, stun}.
- Missed parry (`CombatRules.parryMissed`, checked in `Combat.step` after swing resolution): locked out for `ParryMissLockout` 0.4 s from the window end (no swing, parry, dash, skid or Bomb Bash; server state, `Combatant.parryLockUntil`), and slowed to `ParryMissSpeedMultiplier` 0.6 until `ParryMissSlow` 1.0 s after the window end (times from `CombatRules.parryMissPenalty`). Sends Cooldown `Recovery` (lockout end) and `ParrySlow`, and Fx `parryMiss` {model, duration, lockout, side}. Speed penalties never stack (`CombatRules.speedPenalty` takes the lowest).
- Parry input: F, right mouse (added because Studio's playtest window can swallow F before the game sees it) or L2.
- Bomb Bash (the carrier's left click): a non-lethal strike through this same pipeline; see `docs/systems/match-and-bomb.md`.
- Parry presses are buffered (2026-12-15): one made in the air, while recovering or at the end of the cooldown is kept for `ParryBuffer` 0.25 s on the client and raised once allowed. `ParryServerBuffer` 0.15 s does the same on the server, whose view of a landing lags the client's. They used to be dropped silently. Carriers still can't parry.
- Dash: `DashSpeed` 70 for `DashDuration` 0.18 s, `DashCooldown` 8 s (refreshed by a goal for everyone, in `Match._respawnAll`: `DashResetOnGoal`; and by a hammer K.O.: `DashResetOnKO`, `Combat.onKO` from `Match.eliminate`/`Practice.eliminate`; 3 s until 2026-12-11), invulnerable for `DashInvulnerability` 0.12 s (shorter than the dash, so a dodge needs direction or timing). No swing until the dash ends (`Combatant.dashUntil`). Carriers can't dash; their Bomb Bash is on the swing input (left click) since 2026-12-11 (it was Q).

## Bots

On Four Presses, `PressRules` builds a graph of corners, toes, crests, beds, crossings and goals once per pitch. It prices the true walking distance over ramps and rejects edges that cross a vertical side. At each decision the bot tries the direct route first. For a blocked destination it connects both ends to the precomputed distances. The frame loop checks the steering or skid direction against nearby sides. A stalled bot temporarily heads for another reachable node.

Support opens on a high route. Wide attackers can split outside, while the guard still plays the home goal. On contested centre pickups a bot can take a high or outside route away from a visible opponent if the fuse covers the trip and reserve. Everyone can track the highlighted carrier. Attacks, counters, threat reactions and chase dashes check cover. The other pitches keep their existing steering.

**Human-like since 2026-12-03** (`Config.Bots`, pure helpers in `BotRules`, tested): each bot rolls a `Skill` (0 clumsy .. 1 sharp) at spawn, and `{ skill 0, skill 1 }` pairs are interpolated by it. Reactions to anything seen take `BotRules.reactionDelay` (a clamped normal around 0.36 s at skill 0 to 0.24 s at skill 1, spread 0.05, 0.17-0.6). Mistakes: `LapseChance` (no reaction), skill-scaled `ParryChance`/`DodgeChance`/`CounterChance` (`LowSkillFactor`), `WrongDodgeChance`, `AimError` on swings, bashes and dashes, `RangeError` on judged reach (re-judged about every second; candidates up to 3 studs past the true reach, so some swings whiff), `PanicParryRate` (guess-parries when an enemy is close and facing). Movement: paths drift (`WanderRadius`), they weave near an enemy that isn't their target (`StrafeAmplitude`), hop (`JumpChance`, by velocity: `MoveDirection` is 0 on the server for a `MoveTo` bot), chase-dash an enemy carrier 9-15 studs away (not on the plus arena), and decide at a random `ThinkInterval`. Measured in a Studio 2 Teams match: reactions 0.17-0.42 s (median 0.29, n=102), bot whiff rate 44%, parry block rate 25% (many guesses), 12 hops in 57 s, 5 goals, no errors. Before: fixed 0.15-0.35 s reactions, ~65% parry blocks.

**Roles since 2026-12-15** (team modes; `BotRules.roles`, tested; `Bots.rolePost`): at every kick-off each team's bots are dealt one guard, one support and attackers (humans count as attackers; two-player teams have no support). The guard waits `GuardDistance` 20 studs in front of its goal, toward the bomb, and leaves for a play within `EngageRadius` 48 studs of the goal, an intruder close to it, or a bomb nobody has taken for `GuardPatience` 5 s. Support follows `SupportDistance` behind the play, and cuts an enemy carrier off `InterceptLead` studs ahead instead of trailing it. `Config.Bots.Roles = false` gives the old behaviour. Seen in Studio: 4.5 s after kick-off a guard stood at x ±51 on each side while the others fought at midfield.

React to every enemy wind-up they're inside the cone of (unless they lapse): after a reaction, parry with `ParryChance`, else dash sideways with `DodgeChance` (reactions due while stunned retry at the stun's end). After their own successful parry they counter-swing with `CounterChance`. They attack targets in range and in front, and go after stunned, recovering or parry-slowed enemies first. `ParrySpamChance` (default 0) makes them parry blindly when an enemy is near, for testing.

## Pass A check (Studio, 2026-12-02)

The values above are Pass A of `docs/proposals/combat-movement-overhaul.md`; the measurements below were taken with the earlier values (wind-up 0.3, cone 7/45°, parry cooldown 2, missed parry 0.7x for 0.8 s, dash 4 s / 0.23 s, respawn 3). Checked by script in a live match: a missed parry sends Recovery at window end + 0.4 and ParrySlow at + 1.0; a dash during the lockout is refused and one just after it is accepted; skid (C) then parry (F) ends the skid and starts the parry at the same moment. Three bot-only 2 Teams matches ran without errors and recorded a counter-kill after a block. Bot matches say little about balance: the real test is the human playtest.

## Measured (bot-only 2 Teams matches, pre-Pass A values)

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

## Dash-slot abilities (playtest 2026-12-13)

Blink, Grapple and Shockwave replace Dash for players who own one (`Config.Abilities`, `Combat.lua` useAbility). Measured in Studio, practice room and live 2 Teams vs bots, with a temporary server hook forcing the ability:

| Ability | Measured | Change |
|---|---|---|
| Dash (reference) | ~16 studs (nominal 12.6: knockback moves overshoot) | none |
| Blink 12 / 80 | ~16 studs, same as Dash but with a wind-up and no invulnerability: strictly worse | Distance 16 (~19 studs measured at Speed 120); Speed 90 so the anti-cheat allowance stays near Dash's |
| Grapple | floor 15-20 deg down: 13-15 studs; level at a wall: 25 studs with a 4-stud rise; straight up hooked the dressing and flew 42 studs high | MaxPitch 40 up (60 down), hooks over MaxRise 10 studs above you are misses (1 s penalty) |
| Shockwave 55 | push applied, but a bot ended up ~17+ studs away (bots also move fast) | PushSpeed 42 (verified: 42 studs/s push, 14 up) |

**2026-12-15 (Rowan):** Blink is now an instant server teleport of 19 studs (22 since 2026-12-22) (`Combatant.hop`; no wind-up, `blinkOffset` walks the path in 1-stud steps, so it stops at walls and ledges and climbs ramps; the anti-cheat baselines move with the hop, which earns no extra allowance; checked at ~300 ms lag: one server jump, no stale snap-back, and a blink onto the bomb keeps it). Shockwave's radius is 20 (was 8) and a K.O. no longer refreshes it (`ResetOnKO = false`); a goal still does.

Bots still use Dash. Not yet measured with two humans or on touch.

## Seven more dash-slot abilities (2026-12-16)

`server/Abilities.luau` (called by Combat), pure maths in `Rules/AbilityRules.luau`, the two that move a body in `shared/AbilityMotion.luau`, visuals and the client half in `client/AbilityFx.luau`, numbers in `Config.Abilities`. Prices since 2026-12-22 (Rowan; all 1,500 before): Oil Slick and Snare Mine 1,000; Blink, Barricade and Launch Pad 1,500; Shockwave 2,000; Rewind 2,500; Grapple and Tether 3,500; Hammer Throw 7,500 (the daily free trial was removed 2026-12-18). Carriers can't use them; bots still only use Dash, but are affected by all of them. Everything placed goes with a goal, the end of play or its owner leaving; one per owner (mines: one per charge).

**Charges** (`Config.Abilities.<id>.Charges`): uses are spent one at a time and come back one at a time, one per Cooldown. There is no counter: `Cooldowns.useCharge` moves a ready time kept under the ability's own id, and `CombatRules.chargesLeft` reads the count off it on both sides (`Combatant.sendCharges`). The shared "Dash" slot only waits once they are gone. A goal refills them all. The HUD tile shows the count and the next charge's progress; the touch button shows it in its title.

**Rowan's retune, 2026-12-22:** the numbers above. The carrier's speed cap (40) equals the pad's forward speed, so a pad's throw gets `AntiCheat.ImpulseSlack` 8 studs/s of room in the anti-cheat (at most ~5 studs a launch). Checked in Studio with the updated `tools/playtest/abilities_check.server.luau`: the carrier rode a pad 5 times out of 5 with the bomb (up ~21 studs, 13 forward standing still), a throw from 40 studs broke the shield, the hammer was back 0.79 s after release, three key presses set three mines and the fourth was refused. Not checked live: steering a skid on oil (unit-tested), touch, two humans.

| Ability | Cooldown | Refreshed by a K.O. | Does | Counter |
|---|---|---|---|---|
| Rewind | 10 s | yes | after 0.15 s, back to where you were 2 s ago | a ghost shows the spot |
| Barricade | 16 s | no | solid 22 x 8 stud wall for 12 s | jump it; three enemy hammer blows break it; not near a goal |
| Launch Pad | 14 s | yes | throws anyone up (55 studs/s) and forward (40), slam ready; the bomb carrier can ride it, but not place it | enemies can use it; one enemy hammer breaks it |
| Tether | 13 s | no | enemy within 30 studs is held to 12 for 2 s; you walk at 60% | parry, dash, or stun the holder |
| Oil Slick | 12 s | no | 4 s of 8-stud puddles behind you, 6 s each; enemies steer at 10 studs/s per second on it, walking or skidding | jump it |
| Hammer Throw | 12 s, 6 s if it hits someone (both from the press) | no | 45 studs at 120 studs/s: 0.5 s stun and 1.5 s at 60% speed, no K.O.; breaks a carrier's shield (the bomb stays) | parry; no swing for 1.5 s after a miss, 0.75 s after a hit |
| Snare Mine | 9 s a charge, 3 charges | no | arms in 1 s, roots within 5 studs for 0.8 s, then 0.5 s at 50% speed (30 s life, 3 standing) | any enemy swing in reach destroys it; enemies see only a faint disc |

Checked in Studio with `tools/playtest/abilities_check.server.luau` (28 checks; bots standing still, the player as user and victim). **Not balanced and not played by two humans:** the numbers are first guesses. Trust model: the chain and oil run on the victim's own client, like knockback and the skid, so a modified client can ignore them (Codex review; accepted for now).
