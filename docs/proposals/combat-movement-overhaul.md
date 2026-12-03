# Proposal: combat and movement overhaul experiment (M0)

_Status: proposal, nothing implemented. 2026-12-02._ Sources: four read-only investigations (combat, movement, UI feedback, QA exploits) against the code on `fix/playtest-parry-and-queue`, reconciled here.

**Question this experiment answers:** do more skill-based combat and distinctive momentum movement make the core loop substantially more fun? Everything below is the smallest change that can answer that. Anything that doesn't help answer it is postponed.

## 0. Starting point (what the code already does)

The brief assumed hammer hits were knockback-only. They aren't: **a hit already eliminates** (`Match:eliminate`), and a missed parry already slows you (0.7x for 0.8 s). Knockback only appears on a parry bounce, a dash and the explosion. So this is a retune of an existing one-hit system plus one new movement verb, not a rewrite.

Why it can still feel static and low-consequence:
- **Defence is nearly free.** Against an alert defender, the 0.3 s wind-up is answered by a 0.25 s parry (2 s cooldown, refunded on a block) or a 0.23 s i-frame dash. A missed parry costs about 4 studs of distance. In bot tests 31 of 36 kills landed on players who were already committed. The safe play is to not swing.
- **Attacking costs more than defending.** A whiff costs 0.6 s, and being parried costs a 0.5 s stun. The defender's dodge costs nothing but a cooldown.
- **Death is cheap.** A 3 s respawn in a 180 s match.
- **The cone is narrow** (7 studs, 45°) against 18 studs/s walking, so fights are easy to avoid.
- **Movement has no flow.** A plain skid covers about 21 studs against 20 for walking. Dash is one fixed burst every 4 s, and nothing chains.
- **The baseline has never been played by humans.** All numbers so far were tuned against bots.

## 1. Recommended combat ruleset

Keep one-hit eliminations. Make attacks a bit easier to land and a bit more readable. Make defence a real commitment that can fail. Make death cost tempo.

| Parameter (`Config.Combat` unless noted) | Now | Proposed | Why |
|---|---|---|---|
| Hit outcome | eliminate | **eliminate** | Already high-stakes. Ring-out and stagger need arena work (L) and are postponed. |
| `SwingWindup` (+ `Config.Swing.StrikeTime`) | 0.30 s | **0.35 s** | More readable at real ping. UI and combat agreed. |
| `WindupSpeedMultiplier` | 0.5 | **0.5** (keep) | The combat agent wanted 0.65 for a small lunge. Rejected: movement and QA want no lunge, so the telegraphed reach stays the real reach. |
| `SwingRange` / `SwingHalfAngle` | 7 / 45° | **8 / 50°** | More contact, so fights are harder to avoid. The combat agent wanted 55°; 50° limits multi-kills. |
| `SwingCooldown` | 1.0 s | **1.2 s** | No swing spam. |
| `WhiffRecovery` / `RecoverySpeedMultiplier` | 0.6 s / 0.4 | **0.8 s / 0.35** | A miss becomes punishable. |
| `ParryWindow` | 0.25 s | **0.25 s** (keep) | The combat agent wanted 0.20. Rejected for the first test: with the longer wind-up and harsher miss, shrinking the window too would make parry unreliable at 150-250 ms ping. Try 0.20 in a later pass. |
| `ParryCooldown` | 2.0 s | **3.0 s**, still refunded on a block | Parry can't be held as a stance. |
| **A block covers the whole window** (new, S) | the window closes on the first block | **stays open until its normal end; refund once** | QA P3: today a second, staggered attacker kills you right after a clean parry (`parryUntil = 0` in `Combat.luau`). That's frustrating, and it makes the stronger miss penalty unfair in 2v1s. |
| **Missed-parry penalty** (new lockout, S) | 0.7x for 0.8 s | **0.4 s lockout (no swing, parry or dash), then 0.6x speed until 1.0 s after the window**, plus the 3 s cooldown | It reads as "punish now". The lockout is server state, so a cheater can't skip it the way they can skip a `WalkSpeed` slow (QA X1). Total cost is about 7 studs plus no defence for about 1.5 s. Not run-ending. |
| `ParryStun` / `ParryKnockback` | 0.5 s / 10 | **0.5 / 10** (keep) | Stun 0.5 vs reaction ~0.2 + wind-up 0.35 = 0.55. A counter lands only on a very fast reaction (bots: about 30%). It's a reward, not a guaranteed kill loop. Never raise the stun above the wind-up plus about 0.15 s. |
| **Parry while skidding** (S) | refused silently | **allowed: the parry ends the skid** | QA P4: the skid is a dead zone today. "Plant your feet to defend" still holds, because defending costs your momentum. |
| `DashCooldown` | 4.0 s | **3.0 s** | Compromise: combat wanted 5 (dash answers every swing), movement wanted 2.5 (flow). |
| `DashInvulnerability` | 0.23 s | **0.12 s** | Dash stays a great movement verb, but as a dodge it now needs direction (out of the cone) or tight timing, not just a press. |
| `Match.RespawnDelay` | 3 s | **5 s** | A kill should cost real tempo: a 5 s man-down in a 3v3. Faster movement shortens the walk back. |
| `SpawnProtection` | 1.5 s | **1.5 s** (keep) | The combat agent wanted 1.0. QA found protection already starts before the client has the character (S1), so don't shorten it. |
| Carrier rules | can parry (refund), can't swing or dash, 0.9x speed | **unchanged** | The agents disagree on whether the carrier is too safe or too doomed. Measure carrier survival in the first test before changing it. The "block covers the whole window" fix already helps a swarmed carrier. |
| `Config.Bots` reactions | tuned for 0.30 s | re-check `ReactionTime` and `ParryChance` against 0.35 s and 0.25 s | Bots fill empty slots, so they mustn't become unbeatable. |

## 2. Recommended movement ruleset

The identity rule from `docs/systems/movement.md` stays the one thing to learn: **chain a move in time and you keep your speed; break the chain and you're back to walking pace.**

Essential (one new verb):
1. **Slide** (the existing Skid, retuned). It's the momentum bank: low friction while held, longer duration.
2. **Slide-jump** (new). Press jump during a slide and you keep 100% of your horizontal speed through the air. This replaces today's "jump ends the skid". Land with slide held (or pressed within the land window) and the slide continues with a small boost. Land without it and you drop to walking pace: the chain breaks, which is exactly the identity rule. No separate momentum-decay system is needed.
3. **Dash** stays the burst and chain starter. It is already directional (move direction, else aim). Dash into slide already carries the dash speed. Only the cooldown and i-frames change (see section 1).

Combat rules that keep fast fights readable:
- **No swing or parry while airborne in a slide-jump.** A fast player has to land first, which gives defenders a readable beat. A swing on landing starts normally.
- A swing still ends the slide and clamps you to wind-up speed (0.5x). Speed closes distance *before* the press, never during it, so there is no unreadable lunge.
- No i-frames on slide or slide-jump. A predictable slide path can be punished with a swing aimed ahead.
- Speed never scales hits. Hits stay lethal at any speed.
- **Carrier:** can slide and slide-jump, capped at 26 (chasers 40). A skilled chaser catches a carrier who chains badly. Teammates and the parry are the carrier's defence. If carriers can't score in testing, raise the cap to 30, but not higher.

Experimental (only after the essentials feel good): a momentum chain bonus (+2 per chained slide-jump, max +6) and the wall kick (section 7).

## 3. Starting values

**Movement** (`Config.Skid` plus new fields):

| Parameter | Now | Proposed | Carrier |
|---|---|---|---|
| Walk | 18 | 18 | 16.2 (0.9x) |
| `MinEntrySpeed` | 12 | **10** | 10 |
| `Boost` (`BoostCooldown` 2 s) | +8 | +8 | **+4** (new `CarrierBoost`) |
| `MaxSpeed` | 38 | **40** | 26 (keep) |
| `Friction` (studs/s per s) | 12 | **7** | 7 |
| `MaxDuration` | 1.5 s | **2.2 s** | 1.5 s (new `CarrierMaxDuration`) |
| `TurnRate` / `TurnSpeedLoss` | 110°/s / 30% per 90° | keep | keep |
| `JumpRetention` (new) | jump ends the skid | **1.0** of horizontal speed, no air friction | 1.0, still capped at 26 |
| `AirTurnRate` (new) | n/a | **40°/s** (commit to the jump) | 30°/s |
| `JumpCooldown` (new, from slide start) | n/a | **0.15 s** | 0.3 s |
| `LandWindow` (new) | n/a | **0.25 s** to re-slide after landing | 0.25 s |
| `LandBoost` (new, ignores `BoostCooldown`) | n/a | **+4** | +2 |
| `MaxDuration` reset on a landing re-slide | n/a | yes (the chain can continue) | yes |
| Dash speed / duration | 70 / 0.18 s | keep | no dash (Burn) |

The result: a good chain sustains about 30-40 studs/s against 18 walking, so the 140-stud arena takes about 4 s to cross instead of about 8 s. All values stay under the anti-cheat caps (110, or 40 for the carrier).

**Combat:** see the table in section 1. Summary: wind-up 0.35, cone 8 / 50°, swing cooldown 1.2, whiff 0.8 at 0.35x, parry 0.25 window / 3.0 cooldown (refunded), missed parry 0.4 s lockout then 0.6x to 1.0 s, stun 0.5, dash cooldown 3.0 / i-frames 0.12, respawn 5, protection 1.5.

## 4. Potential balance problems

| Risk | Why | What to watch, and the fallback |
|---|---|---|
| Unseen deaths | One-hit kills plus an over-the-shoulder camera: swingers behind you. At 200 ms ping the telegraph arrives ~0.1 s late. | "I died and don't know why" reports. The edge marker (section 5) is the fix; if it isn't enough, try wind-up 0.4. |
| Parry unreliable at ping | 0.35 s wind-up minus RTT minus ~0.2 s reaction. | Parry success by player ping. The latency allowance is capped at 0.1 s; raise the cap before lengthening the wind-up. |
| Snowballing | A 5 s respawn and a wider cone favour the team that wins the first fight. | Goal-difference spread, and the share of matches decided by the first kill. Fallback: respawn 4 s. |
| Multi-kills | 8 / 50° cone, with no cap on targets. | Kills per swing. Fallback: 45°, or the first target only. |
| Dash too weak or too strong | 0.12 s i-frames could make dash useless as a dodge, while a 3 s cooldown makes it common. | Dash-dodge success rate. Tune i-frames between 0.12 and 0.18. |
| Carrier doomed or untouchable | Can't swing or dash; capped at 26 against 40 chasers. | Carrier survival time and goals per match. Fallback: carrier cap 30, or a longer fuse. |
| Bunny-hop forever | If landing without a slide kept speed. | By design, speed is only kept when you re-slide in the window. Test chains of 10 or more. |
| Movement drowns combat | At 40 studs/s fights could become fly-bys. | Kills per minute. Swing and parry are refused while airborne. Fallback: `MaxSpeed` 34. |
| Bots don't move like players | Bots don't slide or chain. | Bot matches give no movement signal. Playtests need humans (4+). |
| Too many knobs at once | Hard to tell what helped. | Test in passes (section 5). |

QA also found security gaps (speed cap 6x walk speed, client-trusted slows, aim direction accepted without checks). They don't affect a friends-only fun test and are postponed until before any public test (section 7).

## 5. Implementation order

Dependencies: Config → pure rules + tests → server gates → client. Files have single owners, so the server and client halves of a pass run in parallel.

| Step | What | Owner | Size | Depends on |
|---|---|---|---|---|
| 0 | **Done** (`docs/systems/telemetry.md`). **Telemetry**: per-match counters logged at match end (section 6). Extend the existing `tools/playtest/combat_log` ideas into a server module. | gameplay | S-M | none |
| 1 | **Skipped** (user's call). **Baseline playtest** on today's build with telemetry: 3-5 human matches. | manager + humans | none | 0 |
| 2 | **Done.** **Pass A: combat.** All section 1 Config values. Block covers the whole window. Missed-parry lockout. Parry cancels the skid. Bot reaction re-check. | gameplay | S (Config, `Combat.luau`, `Combatant.luau`) | 0 |
| 2 | **Done.** **Pass A feedback.** Swing animation timings for 0.35 s. A steady high-contrast telegraph (no strobe) and a louder charge sound when you're inside the swinger's cone. An off-screen edge marker for an in-range attacker aimed at you. A distinct "open" colour for a missed parry (not grey; distinct from guard cyan and stun gold). Fix the stun fallback (0.65 → `Config.Combat.ParryStun`). A short "KO <name>" confirm for the killer. A lockout cue on your own screen (brief vignette). | ui | S + one M (edge marker) | Config keys from gameplay |
| 3 | **Playtest A**, compared against the baseline. | manager + humans | none | 2 |
| 4 | **Done** (by Codex, `docs/handoff/slide-jump.md`). **Pass B: movement.** `MovementRules` slide-jump, landing and re-entry functions + tests. Config values. Server: skid survives a jump, airborne flag, swing and parry refused while airborne, `Move_Skid` carries jump/land events (declared in `Net.luau`, rate-limited). | gameplay | M (~150 lines + tests) | A done |
| 4 | **Done.** **Pass B client.** `SkidClient` keeps the Plane LinearVelocity through the jump (no air friction, `AirTurnRate`) and re-slides on landing in the window. Cues: reuse the burst ring on takeoff and landing, the whoosh at a new pitch, FOV +3 on dash. Touch: SKID becomes a toggle on touch; JUMP does the slide-jump. | ui | M (~100 lines) | gameplay's rules/Config |
| 5 | **Playtest B**: the full experiment. | manager + humans | none | 4 |
| 6 | QA pass after each implementation pass (combat resolution and new remotes are high-impact). | qa | review | 2, 4 |

Roughly: Pass A is about half a day, Pass B about a day, plus playtest time. Total new code is about 350 lines.

## 6. Playtesting criteria and telemetry

**Setup:** 4-6 humans, 2 Teams on Rect (bots only fill gaps), 3+ matches per build (baseline, A, B), each player's ping noted. Same players across builds if possible.

**Telemetry** (server, one log line or JSON per match, plus per-player totals):
- **Combat:**
  - Swings, hits, whiffs and parried swings.
  - Parry presses, blocks, misses, and misses punished by death within 2 s.
  - Counter-kills within 1 s of a block.
  - Kills per swing (multi-kills).
- **Victim state at each death:** committed (wind-up, recovery, stun, lockout, carrying) vs free. Reuse the `victim_state` classification from `tools/playtest/`.
- **Pacing:**
  - Eliminations per match.
  - Seconds between a player's deaths.
  - Deaths within 3 s of spawn protection ending (spawn camping).
  - Goals per match, and the goal difference.
- **Carrier:** time from pickup to drop, goal or explosion, and the cause of the drop.
- **Movement:**
  - Each player's share of time above 22 studs/s.
  - Slides, slide-jumps, and the chain-length distribution.
  - Dash uses, and dash dodges (a swing that passed through i-frames).
  - Swings refused while airborne.

**Pass/fail targets** (first guesses; recorded with the results in `docs/systems/combat.md` and `movement.md`):

| Metric | Target | Red flag |
|---|---|---|
| Eliminations per 6-player match | 12-18 (about 1 per 10-15 s) | under 8 (still static) or over 30 (chaos) |
| Kills on "free to act" victims | under 25% | over 40% (feels unavoidable) |
| Parry block rate on presses that faced a real swing | 40-70% | under 25% (unreliable) or over 85% (too safe) |
| Counter-kill after a block | 20-40% | over 60% (kill loop) |
| Deaths within 3 s of protection ending | under 10% | over 20% (spawn camping) |
| Carrier time to drop or score | median 4-8 s; goals 3-6 per match | median under 2 s or over 10 s |
| Time above 22 studs/s (Pass B) | over 25% for the better half of players by match 3 | under 10% (nobody uses it) |
| Median chain length (Pass B) | 2+ by match 3 | stays at 1 |

**Qualitative** (one 30-second survey after each build):
- "Want another round?" (1-5).
- "Did a death feel unfair?" (count).
- "Describe one play you were proud of."
- "Did you move differently than in the last build?"

**The kill test passes** if B beats the baseline on "another round" by about 1 point, more than half of players name a combat or movement play they were proud of, and no red flag stays red after one round of tuning.

## 7. Postponed

Not needed to answer the question. Revisit only if the experiment passes or a playtest demands it:
- **Movement:** wall kick (L: raycasts, server gate, wall cues), 2-charge dash, momentum chain bonus, a separate momentum-decay system, launch vents and ramps, bots that slide or chain.
- **Combat:** swing active frames, ring-out and hazards, knockback on hit, multi-kill cap, carrier-specific rule changes (until carrier telemetry says so), a shorter parry window (0.20).
- **Security** (before any public test):
  - Per-state server speed caps, and vertical and position-delta checks.
  - Enforcing slows server-side.
  - Validating the aim direction.
  - Spawn protection starting when the client is ready.
  - Collision groups against flinging.
  - Rate-limit bucket cleanup on player leave.
- **UI:**
  - A counter-window bar.
  - A self-stun screen.
  - A kill-cam.
  - Speed lines.
  - Damage, combo or per-move HUD icons.
  - A crosshair parry ring.
  - Touch aim assist.
  - A full mobile layout pass (test on PC first; Pass B only makes touch SKID a toggle).
