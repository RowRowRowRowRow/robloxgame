# Exclusive hammer effects

The reference for every Exclusive hammer, current and future. Rowan's rule (2026-12-20): an Exclusive must feel worth buying and clearly better than any Legendary. Each must be original to its own hammer. Legendary effects (`client/SkinFx`, `client/KoFinishers`) are a separate tier and stay as they are.

Code: `client/ExclusiveFx.luau`. Tuning: `Config.HammerSkins.Fx.<id>`. Textures: `art/scripts/exclusive_textures.py` → `art/textures/exclusive/`. Frames from the approved pass: `art/renders/exclusive/tier_preview.jpg`.

## What makes the tier

Every Exclusive has all of these. A new one isn't finished until it has each.

| Layer | Standard | Legendary has it? |
| --- | --- | --- |
| Swing trail | An uploaded trail strip (`Trail`, 512x128, length along X) on the main ribbon, plus a bright core ribbon inside it, plus swing particles | No: colour ribbons only |
| Idle | A glow on the camera side of the head (inside the head the geometry hides it), orbiting pieces from its own atlas, a turning halo (world view only), a brief flicker, a pulsing light | Partly |
| Floor mark | A mark under the holder's feet while carried (world hammers with a Humanoid holder, not on low spec) | No |
| Slam | Its own burst: a floor mark, a ring, thrown pieces | Generic |
| K.O. | A staged finisher of 2.9 to 3.1 s with a build-up, one big moment and a release. It uses **real 3D parts** (ForceField, Glass, Neon or SmoothPlastic), not only sprites | Sprites only, about 2 s |
| Aftermath | A floor mark that lingers about 4 s after the finisher (`Ko.Linger`), fading over the last 1.4 to 1.6 s | No |
| Killer flourish | The killer only: an edge glow in the hammer's colour and its emblem below centre. **No text on a kill.** | No |

Rules learned while building the first three:
- Keep it original to the hammer. Don't reuse another hammer's look (Cloud Nine's storm, grey mist) or a real-world brand.
- Bake colours into the textures. Tinting white sprites is what made the old effects look grey.
- In first person, drop the halo and shrink the glow. Right at the camera they cover the view.
- Billboards sit inside the head and the victim unless they're offset toward the camera (`back` is away from the camera; use `-ctx.back`).
- A SurfaceGui floor plate draws a frame late in Edit mode. That's not a bug.
- Low spec gets fewer pieces and no 3D chunks or floor aura. Reduced motion holds one settled frame and fades it.
- A local player's own K.O. always plays, even past `MaxActive`.

## The three so far

| Hammer | Theme | Idle | Slam | K.O. (`Ko.Name`) | Leaves |
| --- | --- | --- | --- | --- | --- |
| Core Breaker (`corebreaker`) | A captive bomb core | A beating gold core (two pulses a beat), a containment halo, orbiting shell plates, gold filaments, a hex ring underfoot | A gold crack, a shock ring, shell chips | **Core Breach**: 14 shell plates fly in and lock into a turning cage, the core beats three times in a ForceField orb, then a flash, a gold dome, a shock ring, smoke and sparks blow the plates out | A scorch crater with glowing cracks |
| Rink Captain (`skipper`) | Rink ice and a cheering crowd | An ice glint, snowflakes, pink sparkles, a centre-ice disc underfoot | Snow sprays, ice chips | **Freeze Frame**: a glass ice block grows over the hit under two sweeping spotlights, cracks, then bursts into ice chunks, snow sprays and pink, seafoam and white confetti cannons | Centre ice |
| Victory Lap (`victorylap`) | A trophy lap | A laurel-leaf rotor, glitter, a star plaque underfoot | Gold medals, a starburst | **Podium Finish**: a three-step navy podium with gold trim rises, spotlights sweep in, a trophy rises behind it with laurel leaves spiralling up, three fireworks, ticker tape and glitter | A star plaque |

## Adding a new Exclusive

1. Design a theme from the hammer's own concept (`docs/proposals/hammer-catalogue.md` or its art report). Plan one idea for each layer above, then check it against the three so far: nothing should repeat.
2. Add its cells to `exclusive_textures.py`: two 2x2 sheets (cells 0-7) and a trail strip. Look at the contact sheet before uploading. Upload them as **Image** assets from `art/exports/exclusive/` (an approved upload folder). The published place must be open for Open Cloud.
3. Add `Config.HammerSkins.Fx.<id>` with `Accent`, `Exclusive = true`, `Paired = true`, `Atlas`, `Trail`, `TrailWidth`, `Light`, `Floor`, `Orbit`, `Brightness` and `Ko = { Name, Time, Linger, ... }`. Add the id to `IDS`, the idle cell choices and `finishers` in `ExclusiveFx`. Write the slam's cells and its finisher function.
4. Extend `tests/hammer-skins.luau` (the Exclusive loop) and preview it in a showcase place before it ships.

The atlas cell map for the current three is in `exclusive_textures.py` (`SETS`).
