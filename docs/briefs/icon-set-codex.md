# Codex: finish the Bomb Rush icon set (remaining icons)

Rowan picked your style from the replica test (art/ui/icons/replica/compare.png, bottom row). Keep working in art/ui/icons/replica/codex/ with your render.ps1 approach (vector paths, local WPF rendering) and the same style: thick deep-navy outline, bevelled chunky shapes, bolts, metallic gradients, soft glow on energy parts, top-left light, no text, transparent background, reads at 40 px. Match the ForgeGUI originals too (art/ui/icons/src/: core, swing, parry, blink; attached).

Palette: warm white #F2EBDD, electric blue #38C8FF, energy orange #FF7138, core gold #FFD23F, acid green #B7FF43, neon violet #A77BFF, danger red #FF3B30 (threat/K.O. only), gunmetal #252C38, steel #414B5B, navy #151B25. The energy core is a glowing gold sphere in a dark gunmetal hexagon cage (see core.png). The weapon is a chunky two-handed sledge hammer (see swing.png). Playful sport, contestants not soldiers: no guns, no blood, no skulls.

## Make these 21 new icons

Actions:
- bash: the carrier's Bomb Bash, the energy core thrust forward to the right with a white impact burst and push lines.
- grapple: chunky three-pronged metal claw flying up-right, trailing a taut glowing blue energy cable.
- shockwave: hammer head slamming the ground, two expanding orange ground rings, debris chips, gold sparks.
- blink: redo (the ForgeGUI one is too busy). Short teleport hop: a dashed violet ghost outline on the left, a solid blue arrival burst on the right, joined by a dotted arc. Keep it simple, no background disc.

Match:
- ko: cartoon blocky helmet head with X eyes and little circling stars, danger-red impact starburst behind.
- steal: chunky gloved hand snatching the energy core, curved swipe arrow.
- relay: two curved acid-green arrows in a loop passing a small glowing core between them (baton hand-off).

Progression:
- level: hexagon badge (blue) with two stacked white chevrons and a small gold star on top. No numbers.
- quest: chunky clipboard, three checklist rows, the top one ticked with a green check.
- reward: scrap-metal crate with bolted corners, lid popped open, gold light and coins bursting out, orange hazard stripe.

Menu:
- locker: blue sports locker, door open, a hammer hanging inside, vent slots.
- practice: blocky training dummy on a spring base, orange target on its chest.
- settings: chunky machined gear, six teeth, bolt in the centre, small blue centre.
- stats: three rising bar columns (blue, orange, gold) with slanted tops and a white up arrow.
- skins: upright hammer with a decorated violet head (zig-zag pattern), small paint brush and sparkles.

Modes:
- mode_ffa: four small blocky violet player heads in a diamond facing inward, gold burst in the centre.
- mode_2teams: round badge split diagonally, blue left / orange right, lightning-bolt divider, a small blocky head on each half.
- mode_4teams: plus-shaped badge, arms orange, blue, green, violet, glowing core in the centre.

Awards:
- mvp: gold crown, three points tipped with hexagon gems, on a short warm-white laurel ribbon. No letters.
- finisher: energy core flying into a gold goal ring, chequered flag behind.
- kaboom: big cartoon explosion cloud, rounded orange and gold puffs, white-hot centre, hexagon cage fragments flying out. Playful.

## Also polish your 3 weakest test icons
dash and lock (a bit flat: more bevel and gradient depth) and coin (richer metallic shine). Keep goal and win as they are unless something is clearly off.

## Output and checks
- art/ui/icons/replica/codex/<name>.png, 512x512 RGBA, transparent corners, for all 26 (21 new + dash, lock, coin, goal, win).
- art/ui/icons/replica/codex/sheet.png: every icon at 128 px with a 40 px copy beneath, on #252C38, in the order of this brief, plus the 4 ForgeGUI originals (from art/ui/icons/256/) on the first row for comparison.
- Look at your own sheet before finishing, and redo any icon that is muddy at 40 px, off-palette, or clearly weaker than the rest. Consistent outline weight and padding across the set matters more than detail.
- Touch nothing outside art/ui/icons/replica/codex/. No ForgeGUI or online services. Do not commit.
Finish with a short report: what you made, what you redid after checking, and any icon you are still unhappy with.
