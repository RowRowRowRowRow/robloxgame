# Map 2 and rotation

> **Four Presses is built** (15 December 2026, Rowan's pick): `docs/reports/four-presses-codex.md`. Split Gate and Switchback stay as ideas.

**Build Four Presses first.** It preserves the fast run through midfield and gives a second pair of players a reason to split off. Compare it against flat Foundry with identical match settings before adding art.

Design study against 8849ea8. This branch still has three per team, first to three, a 12 s carry fuse and three spawn slots (Config 7–63, World 354–357). Design for the brief's four per side and first to five. Retest with the lead's actual shield and fuse values. All geometry, thresholds and route estimates below are proposals.

## Shared dimensions

Use local studs, X along attack, Z down the plans, Y up. Keep Rect's 160 × 130 slab, walls at X ±80 and Z ±65, ceiling centre Y 92, loose core at midfield and radius-4 goals at (±71,0) in X/Z. That leaves five studs behind each ring. World 773 and BombRules 28–41 use horizontal radius and root height relative to the pad (standing −2.5 through standing +0.6), without a grounded flag. Keep the last 20 studs at each end flat and all structure clear of the rings. Test jumping over, landing and circling behind both.

Proposed starts (±56,3,Z) with Z = −45, −15, 15, 45 face centre. Mirror assignments on side swap. All solids extend to the floor, with no underpasses. Each grid step is 10. White rims denote deck limits, ribs denote solid wedge ramps. Black centres on the goal symbols are diagram ink.

At 18 × 1.3 = 23.4 studs/s, a straight pickup to first contact with the ring takes 67/23.4 = **2.86 s**. Estimates exclude acceleration, turns, enemies and abilities. Compare routes against the **remaining** fuse on steals (Config.Bomb.FuseResetsOnPickup is false here). A nominal 18-stud swing reaches across half a 36-wide lane before body allowance. A maximum slam covers 24 across, ±10 vertically, with a 0.6 s tell. Elevation alone gives no immunity. Grapple reaches 30 with a 10-stud rise limit and pitch limits (Config 1071). Test actual hook lines from root height. Plan a walkable scoring route for carriers without relying on any ability.

### 01 / Four Presses

![Four raised press beds flanking a straight centre lane](../../art/proposals/four-presses.png)

Four 12 × 16 press beds centred at every combination of X ±26, Z ±26, height 8. Extend ramps 16 from both X ends of each bed, giving |X| 4–48 and |Z| 18–34. Vertical long faces give wall kicks and block low sightlines. The eight-stud gap between opposing ramp toes is a crossing, too narrow for a team fight. Keep the toes flush.

Send a runner and escort down Z 0, one support up a ramp and one defender to the inside shoulder. Slide along the 31-wide outside strip or grapple onto the shoulder to cut off a flank. A conservative outside path via (0,40), (52,40), (71,0) takes 5.82 s to ring centre. Watch for both teams ignoring the high route or slamming the same ramp exit.

### 02 / Split Gate

![Two transverse raised gates force a choice of outside lane](../../art/proposals/split-gate.png)

Two 12 × 24 crossheads at (±32,0), height 10. Run wedges 20 toward both sidelines from |Z| 12 to 32. A 52-wide central court feeds two 33-wide bypasses. A carrier can feint behind the near face, sweep around a toe or climb from the side. A support can grapple to the lip, then slam off it. Test wall kicks against the tall face and slide transitions across its feet. Via (22,36), (42,36), (71,0) is about 4.64 s. Strongest route choice, highest risk of defenders waiting behind a blind corner. No straight ground rush.

### 03 / Switchback

![Staggered uprights and paired raised side conveyors](../../art/proposals/switchback.png)

Two conveyor beds at (0,±34), 36 × 12, height 6, with 12-stud ramps on both X ends. Solid 10 × 20 uprights at (40,7) and (−40,−7) rise 12. The plan has half-turn symmetry. Keep tops recoverable by wall kick or provide a safe drop relocation if unreachable. Avoid assuming Grapple can crest a 12-stud face. Slide through the open side, use the upright for a reversal or take the 25-wide boundary lane. Via (30,−10), (50,−10), (71,0) is 3.20 s. Good for coordinated cuts, harder for bots and shoulder cameras, especially where the stagger favours one turn.

## What breaks and how to build safely

Paths below are relative to src. For server casts, [Roblox raycasting](https://create.roblox.com/docs/workspace/raycasting) documents filter descendants, query eligibility and hit normals. Keep collision and art separate.

| Current assumption | Failure and proposed change |
|---|---|
| server/Bots.luau 247–279 steers toward a clamped point with a Plus-specific detour | A target across a press draws a bot into the side. Author a small graph of floor corners offset by body clearance, toes, crests, deck centres and goals. Connect traversable segments both ways, price by surface length, use direct steering only on a clear walkable segment. Replan on changed target region or stalled progress. Apply after role selection to all roles. |
| server/Combat.luau 80–91 takes only collidable BaseParts directly under the arena | A grouped wedge physically stops a body but disappears from swing LOS (377), lunge, kick, blink and grapple rays (100, 245, 593, 638). Client WallKick 70–95 instead excludes characters and checks normals. Start with direct-child solids. For grouping use an explicit static collision set shared by queries, excluding bot rigs, VFX and dressing. Classify ramp normals separately from kick walls. |
| server/World.luau 363–368 clamps X/Z alone. server/Match.luau 341–342 forces Y to floorY + 1.5 | A deck drop gets buried. Project onto a reachable support surface below the last valid position, inset from sides. If blocked use nearest clear walkable node, then centre. Keep floorY −25 as void recovery (1139). Pickup at 1195–1206 checks 3D distance ≤6 without line of sight. Require a clear segment to prevent grabs through lips. |
| server/Combat.luau 159–200 predicts 4.2 forward, casts down 60 from ahead +2, falls back to ahead | A higher lip can sit above ray start. The warning can float, intersect a slope or disagree with impact. Validate lift, head clearance and descent against the same solids, select the first reachable walkable hit, cancel invalid landings before telegraph. Send surface point and normal for the warning and keep LOS at resolution. Check skids over seams and airborne detection (Combatant 383). |
| client/CameraController.luau 52–127, 189–200 uses default camera plus offset and effects | Default occlusion may shorten zoom. A 2.25 lateral shoulder offset, 10 distance and 3 skid pullback can hide a runner at a corner. Test both shoulders of each turn, first person and touch. Ease offset toward zero if a near-plane clearance test fails, restore with hysteresis. Keep aim server checked. |
| server/Match.luau 966–1023 and shared/Rules/AntiCheatRules.luau 29 onward check horizontal displacement | A vertical shortcut or slow crossing through a solid can pass. A scripted correction can falsely drop a carrier. Validate swept travel against geometry and plausible vertical motion before pickup or score, accounting for legal jumps, slam, impulses and latency. Use the existing teleport reset for server relocations. Keep the 40 carrier cap, 0.5 s gap and 2-stud tolerance pending traces. |

## Greybox and rotation sequence

1. Put dimensions, spawn arrays, graph and allowed map IDs in Config. Build a separate Presses pitch at (−400,0,0) using Rect's shell and goal helpers, four anchored blocks and eight wedges. Register it in server/init.server.luau 41–50 and Config.Halls with Rect-sized bounds and a matching hall builder entry. Keep the art optional. Verify separation from Practice and exclude the new room from rotation until ready.
2. Implement the query, drop, bot and camera changes above. Put pure graph, projection selection and rotation rules in shared/Rules with Lune cases for reflected routes, disconnected targets, blocked drops and empty lists. Test physical contacts separately. Use identical Combatant checks for humans and bots.
3. Keep Config.ModeOrder and the ready vote unchanged. Add a Team2 map list [Rect, Presses], retaining mode.pitch for FFA and Plus for Team4. Vote 211–261 still locks eligible players, chooses mode and calls m:start. Peek at the server's next valid map for display. In Match.start 468–475 resolve it once before roster placement, advance the per-server index once on successful Team2 start and include the actual ID in match and late-join snapshots. Never advance on AFK cancellation, empty ballot, goal, respawn or other mode. Ignore client map choices. Skip unavailable pitches, fall back to Rect and disable the extra entry if validation fails. Test Rect → Presses → Rect, cancellation, missing map and server restart.
4. Before enabling, run 20 mirrored 4v4 matches per map with bots and mixed players. Log pickup-to-ring time by lane, goals by side, fuse deaths, blocked bot seconds and camera obstruction. Require zero buried drops, through-cover hits, false carrier drops or stranded bots over 2 s on scripted routes. Investigate a side over 60% of goals or fewer than 20% of attacks using either flank combined. Repeat on low graphics and compare frame costs against [device targets](ps5-and-mobile.md).
