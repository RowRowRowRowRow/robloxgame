# Bomb Rush hammer skins and VFX

18 December 2026 · M0 · Live web research and working-tree review. Estimates below are design targets. No Studio playtest, device profiling or asset downloads.

## Recommendation

**Start with Split Orbit. Give it a swing you can identify in silhouette and a K.O. you can recognise with the sound off.** Its two moons already give us the idea. Pull two tracks together on the downstroke, strike one bright point, then let two chips escape in opposite directions. The player should see the same idea in the head, the motion and the aftermath.

Ranked by expected visual payoff per day, assuming the existing meshes and rigs.

1. **Shape the stroke.** Give each family a distinct edge on the existing ribbon. Try two rails converging for Split Orbit, a broken scallop for Kiln Crown and one folded wedge for Sky Fold. Keep the centre of the arc mostly transparent. One shared texture sheet for the art pass, one exported strip per Trail. Half to one day for the first comparison.
2. **Give the skin one clear instant at contact.** Replace the decorative expanding circle with a small, directional mark from the striking face. Keep the shared combat signal. A second circle on top of the K.O. shockwave tells us little about the hammer. One day for a two-frame test.
3. **Show the payoff back in the player's hand.** On a confirmed hammer K.O., run a white reflection from face to collar as the weapon returns to view. It works even when the victim flies off screen. Half a day using existing trim.
4. **Finish the sound after the clang.** Try a paired ceramic tick for Split Orbit, delayed about 70 ms. Match loudness against Classic and keep the start of the hit identical. Half a day with an original recording.
5. **Let players audition one swing before equipping.** In the lobby, offer a replayable normal swing and a separate K.O. sample on a neutral practice target. Show what the owner sees as well as the side profile. Two to three days using the world display.
6. **Spend the next mesh on a moving mechanism.** Prototype the sliding counterweight in Rail Ticket below. The weight arriving late makes the head feel heavy even at low quality. Two to four days including import and pose checks.
7. **Reserve a second beat for Exclusive.** After the initial hit clears, assemble a short broadcast emblem from the hammer's own parts. Try it on the stand first. One to two days per emblem. Keep it only if spectators can still follow the dropped bomb.

The first four make a useful vertical slice. Do the budget work below alongside them. The [earlier combat VFX report](vfx-research-codex.md) covers general feedback, engine support and profiling. This report focuses on what belongs to a particular hammer.

## What makes a melee cosmetic worth equipping?

The linked observations come from descriptions, patch notes and community reports. The choice of highlight, player motivation and Bomb Rush adaptations are my judgement. Prices are listing snapshots, not sales or evidence of popularity. Effort is estimated person-days for one example on existing systems, excluding upload review. Mobile counts are per visible example on low spec, subject to the shared limits below.

### 1. Flee the Facility · the head and gem make a pair

**Evidence.** A [fan catalogue](https://funsoft.app/roblox-dex/flee-the-facility/golden/) describes a rounded plated hammer with blue light on both faces and a matching gemstone. The [trading guide](https://ftfcalculator.com/methodology/) distinguishes complete sets from separate pieces. [Players discussing visibility](https://www.reddit.com/r/fleethefacility/comments/18tn8dn/do_any_hammersgems_give_an_advantage_and_if_so/) disagree about which glow helps them blend in or see. That's anecdotal, and I found no reliable basis for attributing a bespoke hit burst to this hammer.

**Appeal.** The face still has an identity when the weapon turns end-on. A matching second detail gives collectors a reason to look closely. The visibility discussion is also a warning about changing how easy opponents are to spot.

**For us.** Cut a distinctive opening through both end plates in Blender. Repeat that opening in miniature on the collar facing the owner. Put one recessed WarmWhite Neon MeshPart behind both windows. Keep its brightness local to the mesh. No change to avatar lighting, outline or detection. **1 day · one extra mesh, zero lights or particles.**

### 2. Fortnite · a tool that answers a good strike

**Evidence.** Epic listed an [800 V-Buck harvesting tool](https://www.fortnite.com/item-shop/pickaxes/baleful-bellow-6a87c160) with selectable styles that lights on weak-point strikes. A [reactive wrap](https://www.fortnite.com/item-shop/wraps/signal-override-07bf8b76) animates on firing. [Contrails](https://www.fortnite.com/item-shop/contrails/soaring-shield-d274d35e) are a separate cosmetic category. A [creator's showroom](https://www.fortnite.com/@welcome10/4908-4288-9391) explicitly invites matching them with outfits and gliders.

**Appeal.** The best part is the conditional light. The owner gets a small reward for execution. A pattern on a stationary surface and a related streak in motion make a coordinated set easy to recognise.

**For us.** Bake three slanted cuts into an ivory cheek plate, draw those same slants in a Trail texture and light the cuts in sequence only after a confirmed K.O. Treat the contrail as inspiration for a moving pattern, never as evidence of a pickaxe swing effect. **1–2 days · one existing Trail, one trim colour change on low, no continuous emission.**

### 3. VALORANT · the inspect sells the same object as the slash

**Evidence.** The [community upgrade table](https://wiki.playvalorant.com/en-us/Nocturnum_Collection) groups melee equip, slash and inspect animation, sound and VFX. Avoid assuming the collection's gun finisher belongs to the melee. [Riot's design account](https://playvalorant.com/en-us/news/dev/the-craft-and-fantasy-of-valorant-weapon-skins/) explains competitive constraints. [Patch 1.04](https://playvalorant.com/en-us/news/game-updates/valorant-patch-notes-1-04/) gives footsteps priority over cosmetic sounds.

**Appeal.** Inspect is repeatable on demand. A latch you hear release and then see snap into place makes an upgrade tangible between fights.

**For us.** Model a broad latch on the camera side. In the lobby roll the viewmodel to expose it, trip it once, then repeat its shape in the slash. Use a short pooled Sound. Immediately interrupt on carry, attack or menu exit. **2 days · one moving piece, one voice, static close-up under reduced motion.**

### 4. Overwatch 2 · the hammer finishes the sentence

**Evidence.** [Blizzard's Mythic weapon announcement](https://overwatch.blizzard.com/en-gb/news/24104748/) connects a hammer flourish, fiery ability treatment and burning elimination effect.

**Appeal.** The flourish is for the owner. The elimination repeats that identity at the far end of the action, where others can recognise a prestige item.

**For us.** Cut a press die into the head and draw its inverse as a short original flipbook at the victim's last position. Let the stamp break at the edges while its centre stays open. Do not attach anything to the ragdoll. **1–2 days · one ParticleEmitter sprite or a static cutout, no extra camera kick.**

### 5. Blade Ball · identity in a fraction of a swing

**Evidence.** [Rolimon's pass listing](https://www.rolimons.com/gamepass/223367086) records 240 Robux for a bundle including adjustable slash colour and a special finisher alongside coins and a tag. The bundle cannot tell us what a slash alone is worth.

**Appeal.** The slash is the frequent personal signature. A finisher gives the same player something rarer to show.

**For us.** Give each head a recognisable trail edge, with an optional locker comparison between clean and patterned versions. Fit the two Attachments to the striking surface. No new mesh or arbitrary team-colour picker. **0.5–1 day · one textured Trail replacing the plain one.**

### 6. Murder Mystery 2 · visible history

**Evidence.** The [archived evolution pass](https://www.rolimons.com/gamepass/1326724250) describes a limited, non-tradeable knife that unlocks successive forms through equipped XP.

**Appeal.** A final form can communicate time invested as well as possession. Side-by-side changes should be legible even in a still image.

**For us.** Test the visual idea within a single inspect. Start with a plain face, turn it to reveal stacked competition plates and illuminate the engravings in order. Model the plates as one stepped mesh. No XP, economy or ownership changes needed. **1 day · one mesh, one static final state on low.**

### 7. Apex Legends · a matched activation

**Evidence.** [EA's Artifact guide](https://help.ea.com/en/articles/apex-legends/crafting-and-currency/) describes universal melee cosmetics and requires the power source and activation emote to share a theme.

**Appeal.** A coherent mechanism makes a combination feel chosen. Its activation can become a player's ritual across different loadouts.

**For us.** Build one recessed socket in Blender. On preview, follow its perimeter with a Beam between Attachments, then illuminate the corresponding face insert. Bind both to the same style entry. **1–2 days · one insert, swap directly to lit on low.**

### 8. Guild Wars 2 · mass inside the hammer

**Evidence.** The [game wiki's legendary hammer entry](https://wiki.guildwars2.com/wiki/The_Juggernaut) describes a crafted weapon whose contained liquid responds to swings and whose material extends to the wielder.

**Appeal.** Internal motion gives a crafted trophy a physical property that ordinary recolouring cannot suggest. The player can demonstrate it on a miss.

**For us.** Use a solid weight sliding in an open rail. Drive a client-only insert from the existing swing phase, bottoming out just after peak speed. Keep the head and grip fixed. **2–3 days · one rigid transform locally, fixed end stop remotely, no transparent liquid.**

### 9. Team Fortress 2 · a sheen with meaning

**Evidence.** A [community killstreak guide](https://steamcommunity.com/sharedfiles/filedetails/?id=2501900403) distinguishes weapon sheen and escalating character effects. A [trading guide](https://steamcommunity.com/sharedfiles/filedetails/?id=514294229) discusses kit value by weapon and effect. These are historical player accounts.

**Appeal.** The fleeting shine makes performance visible without hiding the finish. It gives the owner a reason to glance down after a win.

**For us.** Sweep a reflection over an existing bevel once on the next recovery after a K.O. Skip streak tracking and body effects. **0.5 day · one colour envelope, no extra geometry.**

### 10. Warframe · a family resemblance at rest

**Evidence.** [Official update notes](https://www.warframe.com/en/patch-notes/psn/41-0-0) include a hammer within a coordinated weapon collection. [A separate update's image description](https://forums.warframe.com/topic/1497696-xbox-update-42-the-shadowgrapher/) calls out shared luminous accents across a heavy blade and rifle.

**Appeal.** Repeated material breaks make a set recognisable before anyone swings. This is useful for players choosing a look from small thumbnails.

**For us.** Carry one stepped bevel from the head to a gauntlet cuff in the preview. Keep team paint intact. Bake the chamfer into existing geometry and test it with bloom off. **1 day · no extra draw layer or emitters.**

## Model for three views

**Start with the black silhouette.** Keep the [scrap-tech sport language](../art-direction.md). Block out one blunt striking plane, a narrower neck, an opposing counterweight and a long uninterrupted grip. Spend the outline on one easy noun such as a ticket punch or bellows. A Common can be funny and immediately recognisable. A Legendary should also reveal how it works through one large opening, suspended element or split mass. Adding teeth, writing and a halo to the same slab buys little at distance.

- **Across the pitch.** At the configured 70° vertical FOV on a 720-pixel-high screen, a front-facing stud at 30 studs projects to about 17 pixels (720 divided by twice the distance and the tangent of 35°). At 60 studs it's about 9. Start with a 0.4-stud negative space for the signature cut, about 7 and 3 pixels respectively before foreshortening. Test the black shape against deck and sky at both distances. Leave tiny bolts for the close-up.
- **Over the shoulder.** Keep the 5.6-stud shaft, 1.6-stud grip offset and Classic's swept envelope. Compare at the 10-stud camera distance with the owner's 0.6 fade. Carve inward for drama. Longer spikes would imply extra reach.
- **In hand.** First person is the default. Put the most satisfying movement on the near cheek, with a second identifying mark on the rear cap. Check raised, looking down, slam and recovery poses with both gauntlets. Keep the centre clear even if the face disappears above frame. A light edge, dark recess and mid-value IvoryPaint panel should survive without bloom.
- **In the locker.** Reuse the diagonal full-length view and readable tier words from [Rowan's recording notes](../references/hammer-rarity-reference.md). Test a 96 px crop before polishing. Check the model without VFX, then show a selected close-up. The recording establishes neither live particles nor transaction prices.

Use bevels wide enough to catch the dusk light. Merge static pieces by material where naming allows. Target 2–4k triangles and 6–10 MeshParts for a new hammer, up to 6k and 12 for a hero model, excluding hands. These are proposed authoring ceilings. Prefer existing material slots. Test a shared 512 px SurfaceAppearance set only if close-up wear materially improves the read over plain faces. Keep recolourable plates separate. No custom full-body Highlight, extra avatar light or screen tint.

## Rarity ladder

Proposed defaults for new work. Each row describes the complete presentation. Preserve existing exceptions. Locker colours follow Config.HammerSkins.Rarities. Keep CoreGold for core, score and parry in play, DangerRed for actual threats and K.O. feedback. Use the wearer's team colour only on designated livery. Use WarmWhite and Gunmetal contrast for generic motion. Mint, Periwinkle and Orchid stay in the locker.

| Tier and locker tint | Model and idle aura | Stroke | Impact and K.O. | Equip or inspect | Sound over shared mix |
|---|---|---|---|---|---|
| Common · WarmWhite | One bold shape, matte face, still | Short clean taper | Shared sparks and K.O. | Standard ready pose | Base clang |
| Rare · Mint | Cutout or unusual material, recessed seam | Printed or notched edge | Shaped chips, wider scatter on K.O. | Turn to show end cap | Optional short material tick |
| Epic · Periwinkle | Layered head, one reactive insert | Distinct width rhythm | Directional stamp, recovery glint on K.O. | One latch or roll | One recognisable tail |
| Legendary · CoreGold | Open mechanism, restrained local aura | Two related tracks within one texture | Signature burst, repeat motif on K.O. without a separate finale | Mechanism cycles in close-up | Custom texture timed to the moving part |
| Exclusive · Orchid | Bespoke trophy silhouette, suspended emblem at rest | Signature stroke within the same envelope | Themed hit, then one brief K.O. emblem | Short staged activation in preview | One resolving phrase instead of another hit |

Keep wind-up, hit timing, camera response and maximum coverage equal. Exclusive can signal provenance. Core Breaker is a day-seven reward with its own model and ordinary style path. The other two Exclusive catalogue entries have zero model IDs here. Do not imply all three already have live finishers or change availability. Ember and Frost already have sound layers, and Thunderclap has a K.O. bolt.

## Four original directions

All dimensions and effects are visual. “Impact” below is the themed contact on a resolved slam or hammer K.O. A whiff gets only motion and any mechanical follow-through.

| Hammer | Model and idle | Trail and impact | K.O. and sound |
|---|---|---|---|
| **Seat Saver** · Rare | Salvaged folding arena seat compressed into a blunt T. IvoryPaint cushion, Gunmetal hinge, team stripe. Still, with a crescent gap under the seat. | One scalloped WarmWhite edge. Three short crescent chips kick sideways. | Chips fan like folding seats, then fall. A springy vinyl squeak ends in a dry click. |
| **Air Check** · Epic | A squat maintenance bellows between two octagonal plates. Dark pleats, pale outer rims. A single white slit shows at rest. | Three narrowing bands squeeze together. A flat white puff splits left and right around a clear middle. | The slit snaps shut and reopens in hand. One muted rubber pop with an air release. |
| **Rail Ticket** · Legendary | A transit punch rebuilt from turnstile hardware. Open Gunmetal bridge, ivory slider, team enamel end stop. A tiny reflection travels along the rail in preview. | Two perforated rails meet as the weight slides forward. A rectangular bite appears in a spray of square paper. | Two torn halves peel apart, revealing the action behind. A heavy ka-chunk followed by a paper flick. |
| **Last Transmission** · Exclusive | A retired broadcast camera with a square hood, offset reel and recessed white iris. Three dark shutters frame a small steady light. | A ribbon of open picture frames compresses into four corner marks at impact. | The corners close briefly around empty air, then fold into a tiny station emblem and vanish. A shutter clack resolves into two soft studio notes. No full-screen flash or imitation targeting overlay. |

For Rail Ticket, try the following timing against the existing animation clock. During wind-up hold the slider at the rear. During the last third of the downstroke move it through most of its slot. Seat it 35 ms after the visual strike even on a miss. On **confirmed contact**, emit the cutout immediately, peel the halves from 60–180 ms and fade by 320 ms. A late K.O. can trigger the recovery glint once without replaying the swing. Keep the insert still under reduced motion.

## Implementation order

1. **Define data and import once.** In `src/shared/Config.luau` put colours in Palette, motion and budgets in HammerSkins, sound definitions in Sounds and references in HitSounds. Add optional trail texture, face offsets, contact motif and recovery timing keyed by skin. Follow the existing registration and Art.HammerIds path for approved models. In Blender retain ShaftCore, HeadShell and FaceGlow with the face on −Z. [ArtAssets](../../src/server/ArtAssets.luau#L116) repairs materials and normalises the shaft centre, renaming the first two Handle and Head. Keep protrusions separate from HeadShell because its Z bounds drive the ribbon. Use existing shell, trim and seam naming. Verify unpainted and team slots after import. Keep the code-built fallback.
2. **Prototype the stroke.** In [HammerFx.ribbon](../../src/client/HammerFx.luau#L70) keep the two Attachments, fit offsets per head and reset Texture, TextureMode, TextureLength, width, colour and transparency when reusing a Trail. Start with one original 256 × 64 alpha strip, bright leading line and broken trailing edge. Compare stretch with repeating cuts using [Roblox's Trail controls](https://create.roblox.com/docs/effects/trails). Keep the current 0.09 s view and 0.12 s world base lifetimes. In [SkinFx.enhance](../../src/client/SkinFx.luau#L464) omit the extra core strip when the texture already supplies it.
3. **Drive motion from existing poses.** [SwingAnim](../../src/client/SwingAnim.luau#L335) owns world strike windows and AnimationConstraint.Transform posing. [ViewModel](../../src/client/ViewModel.luau#L480) owns the local smear and predicted impact. Sample the same normalised phase for inserts. Use a client visual clone relative to Head so moving it cannot move a welded character. Hide the corresponding static insert locally while active. Reset on cancellation, character replacement, throw, carry, view switch and skin swap. Never change C0. ViewModel.confirm corrects the swing type and landing, not whether someone was hit.
4. **Separate motion from outcome.** [Fx](../../src/client/Fx.luau#L965) already dispatches hammer K.O.s and [slam floor contacts](../../src/client/Fx.luau#L1055). Route the stamp through HammerFx.contact and the SkinFx contact table. Replace the decorative wave in [impact](../../src/client/SkinFx.luau#L574) with one disabled [flipbook emitter](https://create.roblox.com/docs/effects/particle-emitters) fired once, a 2 × 2 atlas played through once, or one static sprite on low. Keep the hole open. For a slam with several victims, play one ground mark and cap the finale to one per attacker per swing. Keep each shared K.O. cue. Use the pooled sound path and existing camera response. Suppress the optional tail during a parry or urgent fuse cue.
5. **Verify attribution.** The K.O. branch resolves byUserId through Players, then reads the current Hammer. Missing players, bots or a swapped model can yield Classic or the wrong look. Prefer the same server-stamped cosmetic ID from the combatant at resolution for all actors if exact attribution is required. Validate against configured styles, fall back to Classic and keep results independent of the skin. This would need a separate event-contract review. No client claim of a hit or equipped entitlement.
6. **Preview honestly.** Keep [HammerPreview](../../src/client/HammerPreview.luau#L110) for framing and late templates. Use the existing featured world stand pattern for live particles, with one local dummy and a separate preview clock. No combat remotes or kill feed. Keep [RarityFx](../../src/client/RarityFx.luau#L123) static through Epic. Its visibility walk checks ancestors, so also intersect tile bounds with the scrolling window before animating. Stop preview work on close and leave a still final pose when motion is reduced.

## Performance and acceptance

**Count the rendered pieces.** [Performance.emitHammer](../../src/client/Performance.luau#L42) limits ordinary bursts. [SkinFx.emit](../../src/client/SkinFx.luau#L108) calls Emit directly with a separate per-contact allowance. Four full contacts at 160 each permit 640 particles over their effects, two low at 48 permit 96. These are ceilings, not observations. [Each base ring](../../src/client/SkinFx.luau#L546) also builds 18 or 10 Beams. Two low rings alone can create 20 before themed additions. HammerFx counts admitted main strokes while SkinFx can add several Trails to each.

Proposed per-client limits within the [earlier overall targets](vfx-research-codex.md#client-budgets-and-readability). Treat low as the first phone test. Measure before raising anything.

| Hammer decoration | Normal | Low / mobile |
|---|---:|---:|
| World burst particles per contact / frame / rolling second | 15 / 60 / 240 | 6 / 24 / 96 |
| Owner view strike reserve within frame total | 12 | 4 |
| Live hammer particles including idle and view | 60 | 24 |
| Actual Trails including fading tails / Beams | 8 / 4 | 4 / 0 |
| Animated idle rigs including owner / cosmetic lights | 3 / 1 | 1 / 0 |
| Concurrent themed contacts / finales | 4 / 1 | 2 / 1 |
| Extra cosmetic audio voices | 2 | 1 |

- Extend Performance to return the actual granted count. Share the frame and rolling ledger across themed, ordinary and view bursts, reserving the owner slice first. Apply ParticleScale once. Charge the stamp before debris. A low contact can afford one stamp, two halves and three chips. Track continuous work by rate times maximum lifetime. The overall scene budget still wins.
- Keep SkinFx's hidden-head cleanup. Select the nearest visible idle rigs within the current 90-stud cutoff, try 30 on low. At distance leave the solid silhouette and one base stroke. Drop secondary strips, lights, glints and paper first. Under reduced motion freeze loops and suppress traveling flashes. Never spend the warning or core budget on a skin.
- **Check on device.** Compare Classic, current Split Orbit and the new version under identical swings. Record frame-time p95, active Trails, Beams, emit counts and cleanup after 30 repeated swaps. Aim for less than 1 ms added p95 frame time versus Classic on the test phone and no growing instance count. Check low quality at 30 fps and normal at 60. Reject if a one-frame mark disappears at 30.
- **Check the read.** Replay miss, parry, slam, multi-K.O. and carrier drop on mute from owner, victim and spectator views. Include bots, all four teams and a phone-sized crop. Ask five viewers to identify the outcome and then match the stroke to one of three unlabelled hammers. Target five correct outcomes and at least four correct matches per clip. Any confusion with fuse, threat or parry takes priority over cosmetic recognition.
