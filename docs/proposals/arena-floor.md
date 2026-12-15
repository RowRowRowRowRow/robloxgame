# Foundry floor studies

> **Not used.** Rowan only wanted the metal material changed (15 December 2026): see "Arena floor" in `docs/art-direction.md`. No new floor markings.

**Try Goal Aprons first.** Give players a large team-coloured landmark near each end while keeping the little ring the only closed scoring outline. The flat centre leaves room for the carrier, parry and slam cues.

## What changes

At 8849ea8, World.luau 91–93 and 286–335 build two 80 × 130 DiamondPlate halves at 30% team colour over gunmetal, a 0.4 halfway stripe, centre disc, team edge lights and goals. The [overview](../../art/renders/ingame/foundry_overview.jpg) shows the seam grid. At [player height](../../art/renders/ingame/foundry_gameplay_centre.jpg) the near surface fills much of the view while the far ring gets small. These are older outdoor references. Judge final contrast under the indoor Rect hall.

There are two drawing layers. Config.Art.Foundry.Floor (111287446483429) is a 170 × 0.06 × 128 dressing envelope. The [export](../../art/scripts/foundry_export.py) already omits DF_Halfway and DF_SpawnRing. Replace the floor graphics in that layer, leaving walls, machinery and Crucible intact. For each study keep the two collision slabs and their physical properties, centre diameter 24, spot diameter 8, rings at X ±71 radius 4, edge glow and halfway stripe. The PNGs abstract the goal models and omit material texture and lighting.

Use Config.Palette.Gunmetal #252C38 mixed toward Orange #FF7138 or Blue #38C8FF by the stated fraction, rounded to the nearest channel. WarmWhite #F2EBDD marks neutral lines. Keep gold for the core and red for danger. New marks are matte and flush. Costs count simple paint rectangles if prototyped as individual pieces, excluding retained geometry. They are estimates before batching.

## A / Goal Aprons

![Sparse court with open brackets around each goal approach](../../art/proposals/aprons.png)

18% halves (#4C3838 and #28485C). Centre a 22 × 32 patch of 36% team mix at (±68,0). Draw full-colour side bars along Z ±16 from |X| 57 to 78, returning six studs inward at the midfield end. Twelve 1 × 4 sideline ticks at |X| 20, 40, 60 and Z ±61 give speed cues without crossing midfield.

**Cost and tradeoff.** Two fills, eight bars and twelve ticks, 22 rectangles. End patches help locate the pad from a shallow angle. If players stop on the patch expecting a score, shorten the bars and remove the fill first.

## B / Sprint Rails

![Two thin team stripes with distance ticks across the pitch](../../art/proposals/rails.png)

12% halves (#3F3438 and #273F50). Four 78 × 6 bands at (±40,±36), 35% team mix, each with a 0.6-wide full-team stripe. Place 1 × 2 white ticks at |X| 12, 32, 52, 72 and Z ±40. Parallel references make it easier to keep a straight slide while looking sideways.

**Cost and tradeoff.** Four fills, four stripes and sixteen ticks, 24 rectangles. Long stripes may suggest a boost or lane restriction. Keep them unlit and check for shimmer at grazing angles.

## C / Press Plates

![Broad alternating steel panels with quiet spaces at midfield and goals](../../art/proposals/panels.png)

22% halves (#553B38 and #294E64). Divide the pitch into eight columns and five rows on a 20 × 26 pitch. Inset each panel 0.25 on all sides. Alternate 15% and 27% mixes, mirrored across halfway. Skip the two central and two end cells on Z 0. Add two small fastener strokes per painted plate, 45% toward warm white from the half tint. Broad plates retain the industrial rhythm while reducing fine seams.

**Cost and tradeoff.** 36 panels and 72 strokes, 108 rectangles. Highest authoring cost and greatest risk of distracting from warning circles. Combine by material or omit strokes on the first pass.

## Acceptance pass

Prototype one variant at a time. Avoid overlapping coplanar faces. Keep paint anchored, non-colliding, non-touching, non-queryable and shadowless. Use the same slab tint without imported art if the set fails. Check that any changed export bounds match Config.Art and that the old seam mesh is absent. [Roblox performance guidance](https://create.roblox.com/docs/performance-optimization/improve) informs the rendering checks.

Compare the baseline and A/B/C at spawn, halfway and the far corner in first person and shoulder view, normal and low spec. Randomise side. Ask ten new players to point out the scoring surface within two seconds, aiming for nine correct and zero reports of a second scoring zone. Repeat with a low-fuse carrier, parry and slam visible. Reject flicker, extra collision, obscured warnings or over 0.5 ms added p95 frame time in matched phone runs. All costs and recognition targets await measurement.
