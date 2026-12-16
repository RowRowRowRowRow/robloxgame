# Brief: shield break, round 2 (Codex, gpt-6.3-astra)

Your first pass (uncommitted in this tree; brief `docs/briefs/shield-break-codex.md`, whose rules all still apply) runs without errors in Studio and the idea is right: clamps that lock round the carrier and get torn off. Keep it, its state logic and its tests. It fails one word of the request: **obvious**. Four attached Studio screenshots, with the effect slowed 12x:

1. `own break, first person`: about 0.1 s in. The plates are thin dark slabs at the far edges with pale rails, lost against bright walls and half under the lobby menu. You would miss it mid-fight.
2. `dummy, shield up` at 14 studs: reads as two small brackets. Fine in shape, small and thin.
3. `dummy, break` at 14 studs: little yellow sticks near the body.
4. `dummy, break` at 60 studs: a few yellow pixels.

The arena is bright: white neon, strong bloom, purple and blue light. White and pale gold vanish in it. Neon gold blooms to a thin yellow smear. Contrast needs a dark body beside a saturated gold edge, and mass.

## Targets
- **Shielded, world**: heavier plates, roughly twice the present size, clearly armour. Still clear of the torso, head, bomb and team colour.
- **Break, world**: at 60 studs the burst must span at least about three body widths at its peak and have a readable shape, not scattered specks. Use big plates thrown well clear, plus one bold graphic beat that only this event has, in the clamp language (for example a split bracket shape that snaps open around the body), facing the viewer and growing with distance so it keeps a minimum size on screen. It must not look like the goal ring, the Shockwave ring, the K.O. burst or a parry.
- **Exposed, world**: hunters should notice at 40 studs that this carrier is open, beyond the dimmer rim.
- **Break, own first person**: the plates should feel like your own armour ripping off past your face: large (each side reaching in to about 20 to 25 % of the screen width at the peak, the middle half staying clear), dark plate with thick saturated gold edges, moving fast outward, and readable on both white and dark backgrounds. Keep it under the HUD's interactive parts but make it visible beside them.
- **HUD plate**: good, but too small a change. At the break it should punch (scale up and settle, under 0.35 s) and say SHIELD BROKEN, so the eye goes there, then settle to the exposed state. Never cover the fuse or the tiles.
- Break length may go up to about 0.75 s. Reduced motion and LowSpec versions must hit the same size and contrast, with less movement and fewer parts. No strobing, no full-screen flash.

Same limits: client and `Config` only, no new assets, pooled parts, `--!strict`, CRLF, no commits, no Studio. Update the tests and the two docs if behaviour changes. Run `lune run tests/run` and `selene src`. Report briefly: what changed, the sizes you chose and the on-screen size you calculate at 60 studs on a 1080p screen, and test and lint results.
