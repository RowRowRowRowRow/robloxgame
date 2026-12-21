# Hammer visuals
Direct request from Rowan, 19 December 2026. Codex handles design, implementation and Studio capture independently.
Branch codex/hammer-visuals in ../robloxgame-codex-visuals, based on fbad735.
Files allowed are src/client/SkinFx.luau, src/client/HammerFx.luau, src/client/ViewModel.luau, src/client/Fx.luau, src/shared/Config.luau and this brief.
Use docs/research/hammer-skins-vfx-research-codex.md and the Split Orbit briefs as references.
Give Kiln Crown, Sky Fold, Cloud Nine, Victory Lap and Rink Captain distinct strokes, contact marks and owner recovery effects. No sound, entitlement, server or combat changes.
Check reduced motion, low cost, cleanup, run Lune, Selene and Rojo, record Studio practice swings and K.O.s in a temporary copy. Keep footage outside the repository.

## Codex report
- Files changed in src/client are SkinFx, HammerFx, Fx and ViewModel. Shared tuning is in src/shared/Config.luau.
- Distinct paired strokes, delayed impact marks and smaller confirmed K.O. echoes travelling to the grip. Slams mark immediately. No audio or availability changes.
- 334 Lune tests passed. Selene reported zero errors or warnings. Rojo built both place formats.
- Studio practice in a disposable copy covered five skins, two views and forced low effects with reduced motion. Marks cleared between shots. Both recordings used automatic practice swings.
- Victory Lap and Rink Captain use the existing fallback model. Physical mobile performance and multiplayer load remain unmeasured.
- No disagreements. Build and recordings delivered separately.

### Visual revision requested by Rowan
- Replaced drawn crests, hit outlines and grip badges in SkinFx and Config with textured bursts, moving facets, metal medals and shaft reflections. Smoothed stroke profiles. Audio untouched.
- Lune passed 334 tests. Selene clean. Rojo built the playable place separately from the instrumented Studio copy.
- Checked 24 practice swings in Studio with the last ten forcing the low-effects branch and reduced motion. No visible signature remained before the next swing. No device timing or multiplayer load test.
- Existing fallback models remain for the two Exclusives. No disagreements.

### Cloud Nine revision
- SkinFx and Config now give Cloud Nine a blue mist trail, storm bank, branching discharge and sparks. No sound changes.
- 334 tests passed, Selene clean, Rojo build succeeded. Verified eight practice swings including two with low effects and reduced motion in Studio. Physical device performance remains unmeasured.

### Cloud Nine storm finisher
- Fx and HammerFx pass the victim to SkinFx. Cloud Nine raises an inert afterimage into swirling rain, collapses it into a strike and throws spray across the floor. Config holds the new tuning. Knockback and sound are unchanged.
- Lune passed 334 tests, Selene clean, Rojo built the playable place outside the checkout. Studio practice covered both cameras and forced low effects with reduced motion. No visible marks remained before the next swing.
- The real dummy remains visible during knockback. No physical mobile or multiplayer profiling. No disagreements.

### Cloud Nine wave revision
- SkinFx and Config replace the sphere, body echo and flat pool with rotating mesh waves, a shaded cloud and a fast outward splash. Victim height only sets floor position. Sound and combat unchanged.
- Lune passed 334 tests. Selene and Rojo clean. Recorded side and first-person K.O.s in a disposable Studio copy and checked forced low effects with reduced motion. No visible signature carried into the next swing.
- The cloud fills the upper first-person view briefly. No physical mobile profiling. No disagreements.

### Cloud Nine textured storm
- SkinFx and Config replace the smooth tubes with shaded cloud and spray layers in 3D. One shared 192px EditableImage is generated on equip. Built-in mist covers warmup and allocation failures. No combat or audio edits.
- Studio verified texture generation, side and first-person practice, forced low effects and reduced motion. No visible marks before the next swing. Published client permissions and mobile performance remain unverified.
- 334 tests passed and Rojo built. Selene passes with a temporary copy of the project standard declaring buffer, Content, math.noise and table.create. Default lint flags five references until roblox_min.yml can be updated outside this brief.

### Restore the softer Cloud Nine take
- Restored SkinFx and Config exactly from CloudNineNimbus.rbxlx, the layered mist take between Flow and the custom texture tests. Original silent side, first-person and slow motion footage exported separately.
- All 334 tests passed. Default Selene and Rojo clean. No lint definition changes needed. The user identified the take by appearance, so the comparison includes Cirrus and Silver for confirmation.

### Five finishers using the Nimbus reference
- Rowan requested the remaining five finishers including Split Orbit. SkinFx and Config add the eclipse, rising forge crown, unfolding violet wings, ice fracture and trophy reveal with layered shaded mist. No sound, gameplay or entitlement edits.
- Compared the Nimbus effect and tuning to 9285692 and verified both unchanged. Studio capture sources matched the branch. Separate playable build and silent videos outside the checkout.
- 334 Lune tests passed. Selene clean. Rojo build succeeded. Studio logged all five skins in side and first-person views, then both angles under forced low effects with reduced motion. No visible signature carried over before the next swing.
- Physical mobile performance and multiplayer load remain untested. Victory Lap and Rink Captain still use the existing fallback hammer models. No disagreements.

### Softer textures for the five finishers
- SkinFx and Config now shape the eclipse, fire crown, wings, ice and trophy with layered smoke, changing light and drifting particles. Removed the solid part silhouettes from these K.O.s. Nimbus and sound unchanged.
- 334 project tests passed. Selene and Rojo clean. Simulated all five at 60 Hz with mocked instances across four quality and motion combinations. All 20 cleared their registered objects by 2.09 seconds.
- Standalone looping Studio showcase outside checkout. Both place formats loaded in Lune with matching source and 106 scripts compiled. No Studio playtest or recording this revision. Visual balance and mobile performance still need in-engine review. No disagreements.

### Claude: original K.O. finishers for the five non-Cloud Nine hammers
- Rowan liked Cloud Nine but found the other five too grey and stormy. Replaced the shared smoke finisher with KoFinishers.luau: each hammer has its own 2x2 texture atlas (art/scripts/finisher_textures.py, uploaded as Images) and its own choreography. Split Orbit: moons close into an eclipse and ring out as star chips. Kiln Crown: furnace grate, three stacks and a flame crown fire into glazed shards. Sky Fold: glass facets unfold, light pours through, they leave as kites. Rink Captain: centre-ice crack, crystals, crowd-wave ring, snow and two-colour confetti. Victory Lap: spotlight, laurel wreath, champagne bubbles and streamers.
- Config.HammerSkins.Fx.Finisher replaced by Fx.Ko. Cloud Nine, contacts, trails and sound unchanged.
- 334 Lune tests, Selene clean, Rojo build OK. Each finisher stepped frame by frame in Studio Edit and captured; not yet seen in a live playtest or on mobile. Split Orbit atlas v2 (113297869991697) was still in moderation review when committed.
