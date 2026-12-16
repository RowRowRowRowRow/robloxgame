# Hammer skins

The shop's equipped skin is cosmetic. Combatant sets `BR_HammerSkin` on each world Hammer before parenting it. It checks the in-memory `Progress.skin` again every 0.5 seconds for late profile loads and live equips, writing only changes. The check stops when the body dies, leaves or loses the hammer. No new remote, save field or asset is needed.

`Config.HammerSkins.Models` names each custom template in `ReplicatedStorage.ArtAssets`, loaded by `ArtAssets` from `Config.Art`. Equipping it live replaces the world hammer and rebuilds the viewmodel. If the download fails, the standard hammer is repainted with the skin's colours. A new model must keep the standard shaft, the part names ShaftCore, HeadShell and FaceGlow, and HeadShell's lower edge, which places the hands.

SwingAnim dresses the world hammer on first use, on attribute changes and when parts arrive late. ViewModel reads the same attribute and rebuilds on a skin or art change. HammerModel paints the normalized Head and the standard hammer's FaceGlow seam. In first person `HammerFx.dress` collects unpainted `BR_Team` parts for team tinting. Core Breaker's Livery, HeadGlow and FaceGlow take team colour. Its untagged Neon Core stays gold, as do the catalogue cores. The code-built fallback paints Head, Blade, BladeHook, FaceRim and BladeEdge. Its untagged Neon PanelL, PanelR, four CollarGlow strips and HeadRing still take team colour.

| Skin | Head and seam | Downstroke and contact |
| --- | --- | --- |
| Classic | Gunmetal and warm white | Narrow silver fade and short falling sparks |
| Ember | Burnished dark shell and orange seam | Wide flame-coloured ribbon and rising embers |
| Frost | Ice blue and white | Blue fade and falling slivers |
| Thunderclap | Violet steel and violet | Pulsed ribbon, fast streaks and a short zigzag beam on K.O. |
| Core Breaker | Its own model, dark metal and core gold | Wide gold ribbon and gold chips |

## Rarity and preview

`Config.HammerSkins.Rarities` defines display order, title and colour. Each skin's `rarity` names one entry. Keep `Progress.SkinOrder` in rank order, with every skin exactly once and a corresponding `HammerSkins.Styles` entry. The locker reads this list directly. Rarity has no effect on price, ownership, reach or saved data.

| Rank | Locker colour | Base skins and catalogue prices on release |
| --- | --- | --- |
| Common | Warm white | Classic, starter. New skins cost 500 coins |
| Rare | Mint | Ember and Frost, 1,200 coins each |
| Epic | Periwinkle | Thunderclap, 3,000 coins |
| Legendary | Core gold | 5,000 coins |
| Exclusive | Orchid | Core Breaker, daily calendar day 7 only |

`client/HammerPreview` runs the same turntable for the [locker](ui.md#hammer-locker) and calendar. The calendar keeps its close-up. The locker frames the whole hammer by bounding each visible part's corners as they turn around the shaft. Both use neutral warm white on team accents and apply `HammerModel.paint` to an anchored copy. A missing custom template uses the standard art, or a code-built hammer while both are missing. The preview updates if a template or its parts arrive late. It never attaches a swing trail or modifies the world model.

Each tall card uses the same lighting and paint on a separate static `ViewportFrame`. The camera fits the posed part corners once, with the head at upper left. Stadium Frank and Crust Crusher tilt toward the camera to show the toppings. Repaints use the standard Hammer template. A custom card keeps its flat swatch until its own template, primary part and Head arrive. The panel retries missing art at `HammerSkins.RefreshSeconds` intervals and rebuilds a nearby card if another mesh arrives. Cards have no spin or individual render callbacks.

The [catalogue](../proposals/hammer-catalogue.md) adds up to 18 priced designs to the original five. Positive IDs in `Config.Art.HammerIds` enable priced entries. Rink Captain and Victory Lap remain hidden and unobtainable even with IDs. See the [art report](../../art/reports/hammers.md) and [reference study](../references/hammer-rarity-reference.md).

## What triggers effects

The first-person chop plays its original impact once at `T.strike`, including on a miss. It uses the aim at the press or the server's slam landing point. Bloom, colour grade, bottom tint, shockwave ball and ring, and camera shake stay the same. Only sparks and streaks take skin colours. Classic keeps the original white and blue.

Server-confirmed skin effects layer over the original red K.O. text, bursts and rings, and the slam rings and dust. Cancelling before the strike stops the local impact and clears the trail.

- `slamImpact` scatters particles up from the confirmed floor position, even when no opponent was hit. A parried slam has no such event.
- `eliminate` with cause `hammer` scatters particles at the victim. A slam that eliminates gets both effects. Bomb explosions keep their own effects.
- The slam cue supplies the attacker model. The K.O. cue supplies `byUserId`, so the client reads that player's current character at receipt. Bots, unavailable hammers and unknown skin IDs use Classic. A simultaneous equip or respawn can therefore show a different finish from the one at the press.

## Limits and cleanup

`Config.HammerSkins` holds the palette mixes and budgets. Performance caps explicit hammer emissions independently of continuous particle rate. These limits cover hammer decoration only.

| Limit | Normal | Low |
| --- | ---: | ---: |
| First-person sparks / streaks, separately reserved each frame | 40 / 24 | 16 / 10 |
| Slam / K.O. particles | 10 / 15 | 4 / 6 |
| Contact particles per frame / rolling second | 60 / 240 | 24 / 96 |
| Concurrent bursts | 8 | 4 |
| Trails including one reserved for first person | 8 | 4 |
| Thunderclap bolts | 1 | 0 |

Contact effects stop beyond 120 studs. Terrain attachments expire after at most 0.32 seconds of particle life or 0.11 seconds for a bolt. Switching views, carrying, cancellation, elimination and disarming clear ribbon history. Holder removal disconnects the late-part listener. The hidden first-person model is cached for reuse.

## Verification

Run `lune run tests/run`. The offline checks use Lune instances, simulated art names and stubbed engine callbacks. They cover the shop catalogue, both paint paths, ribbon reuse and clearing, burst limits, distance, bolt cleanup and low FPS.

For Studio verification, compare two clients on opposite teams with art loaded and with fallback models. Equip each skin in practice and before a match. Check both cameras, whiffs, parries, a slam with and without victims, a trade and an explosion. Pick up the bomb mid-swing, drop it, respawn and leave. Check for lingering ribbons or extra attachments. Repeat on low quality and verify that warning edges, team strips and the reticle stay readable.
