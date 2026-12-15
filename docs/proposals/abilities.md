# Is it worth giving up Dash?

**Recommendation.** Keep free Dash and Grapple as controls. Try a larger Shockwave first, then a slightly longer Blink in a separate test. Shockwave is the weakest general pick on the open pitch. Blink asks a lot for a small distance gain. These are hypotheses for 4v4, without live win-rate evidence.

## Code facts at 8849ea8

See `src/shared/Config.luau:95-148,1043-1075`, `src/server/Combat.luau:568-683,769-808`, `Match.luau:383-389`, and `client/Input.luau:274`. Each alternative replaces Dash and costs 1,500 coins outside free access. Bots default to Dash. Distances below are commands in studs, times in seconds. Physics can overshoot or stop early.

| Slot | Reach and timing | Cooldown | Added invulnerability | Hammer K.O. refresh |
|---|---|---:|---|---|
| Dash | Immediate 70 × 0.18 = 12.6 travel, swing locked through burst | 8 | First 0.12, last 0.06 exposed | Yes |
| Blink | 0.15 tell then up to 16 at 90, 0.178 travel, 0.328 total | 9 | None | Yes |
| Grapple | Immediate ray up to 30, reel at 70 plus 6 lift, min(target distance / 70, 0.5) | 10 hit, 1 miss | None | Yes |
| Shockwave | 0.25 tell then radius 8, vertical difference ≤5, push 42 × 0.2 = 8.4 horizontal with 14 lift | 12 | None | Yes, from a separate hammer hit |

All use the Dash slot. A hammer elimination refreshes the killer, a goal refreshes everyone. No activation while carrying or in wall-kick air. Blink and Shockwave commit during windup and fizzle on invalid body, stun, pickup or stopped play at resolution. Cooldown is already spent. Blink uses knockback despite the shop's “teleport” wording. It reserves 1.5 before a wall and skips travel at ≤0.5. Blink and Grapple clear the predicted momentum endpoint. Config comments cite ~16 measured Dash and ~19 Blink at an **older 120 speed**. Do not attribute that Blink measurement to today's 90.

Grapple clamps pitch to 40° up and 60° down, fires from root +1.5 Y, rejects anchors over 10 above root, offsets the hit back 2 along aim and outward 1.5 along normal. A target under 1 away spends full cooldown without reeling. Shockwave ends enemy skids, ignores allies and invulnerable targets, and gives no stun, K.O. or forced drop. Its distance test has no wall occlusion.

## Trade-offs and exact proposed experiments

An 18-stud swing resolves in 0.35. At 23.4 studs/s a straight-running carrier moves 5.85 during Shockwave's tell. From 4 studs away moving outward they reach 9.85, outside today's ring. Even on hit they keep possession. A 12 s wait for that defensive niche is hard to justify. Blink gains 3.4 nominal studs over Dash while a carrier covers 3.51 during the shimmer alone, before considering caster movement. Grapple has a meaningful long route, but aiming down steeply shortens it. Dash remains the reliable dodge.

| Config path | Current → trial | Test and expected result |
|---|---|---|
| Abilities.shockwave.Radius | 8 → 11 | At resolution push the fleeing 9.85 case and exactly 11 at Y offset 5. Reject 11.01, Y 5.01, ally and protected target. Ring matches 11. |
| Abilities.shockwave.Cooldown | 12 → 10 | Test separately after radius. Even on empty cast reject at 9.99 and accept at 10. Check repeated goal defence against coordinated stacks. |
| Abilities.blink.Distance | 16 → 19 | Clear lane gives 19/90 = 0.211 travel after 0.15 tell. Wall 10 away gives 8.5 commanded. No swing until travel ends. Keep Speed 90 and check immediate pickup against carrier movement validation. |
| Combat.DashCooldown, DashDuration, DashInvulnerability | Hold 8, 0.18, 0.12 | Swing through at 0.119, vulnerable at 0.121, no attacking at 0.17, ready again at 8 absent resets. |
| Abilities.grapple.Range, Cooldown, MissCooldown | Hold 30, 10, 1 | Legal surface at 29.9 spends 10, clear ray through 30 or rise 10.1 spends 1. Check short-target case separately before considering a refund. |

Keep all other values fixed. Add pure boundary tests in Rules and tests/run for cooldown, geometry and timing. For every slot test K.O. at +1 on a full cooldown, goal reset, no refresh from an explosion, and denied carrier use. Have the Studio owner measure root travel, windup cancellation, client ring and wall stops. Do not widen Shockwave on a cover map until solid walls block the push.

Run paired 4v4 rounds with the same players swapping sides and inputs represented across cohorts. Record casts, misses, refreshes, K.O.s suffered within one second, possession changes and goals prevented or conceded within three seconds. Compare at least 30 casts per slot per input before judging direction. Reject an experiment if it permits wall bypass, unreadable tells or repeated uncontested goal denial. Keep free Dash competitive.
