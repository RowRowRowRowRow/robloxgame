# Bomb Rush contestant gear | Crucible Works Relay

## Direction and fit

Relay is a court kit with an open race helmet, ear cups, sloped shoulder caps, chest yoke, belt, rear air unit, gloves, knee guards and high-top shoes. The face belongs to the player. The hardware uses the same polygonal housings and round centres as the goal and hammer. The short double stripes on both shoulders follow the angle of the arms. White marks the peak, yoke, wrist, laces and soles. Gold and emissive effects stay with the objective and arena equipment.

I compared the three silhouettes in [the concept strip](../art/renders/characters/concepts/silhouettes.png), left to right.

1. The light kit leaves space for movement but loses the shoulders and the plain sleeve looks like a tube.
2. The selected kit slopes from neck to arm, with space between the jaw and the caps. Its tapered guard has a separate wrist and a raised skid visible from above.
3. The heavy kit gives a clear outline, but the pads crowd the head and its deep forearms would consume too much screen space.

I used the 23 supplied reference images and the previous hero, lineup and gameplay renders to compare silhouette, colour blocking and the scale of the rings. The mannequin is an original neutral standing fit model with a simple face and a dark undersuit. It is 5.20 studs tall before the helmet, with a 1.26-wide head and a torso up to 1.99 wide by 1 deep. Its limbs taper. It is a visual approximation of R15. The Fit collection stays in the armour blends only. The armour needs a compatible base outfit to reproduce the dark areas in the renders.

## Attachment contract

One Blender unit is one stud. The kit faces Blender +Y. Convert Blender (x,y,z) to Roblox (x,z,-y). The table already uses Roblox coordinates with the origin on the floor between the shoes. R means the wearer's right (+X), L the left. Every material object in a row shares the listed pivot. Keep the mesh offsets from that pivot. If the importer recentres the meshes, restore the pivot from this table before welding the material parts into a single rigid accessory per row. Do not centre every mesh independently.

| Piece | R15 host and socket | Rest pivot in studs | Offset from fit socket | Triangles |
|---|---|---|---|---:|
| Helmet | Head / HatAttachment | (0,5.20,0) | (0,0,0) | 1,340 |
| Chest | UpperTorso / BodyFrontAttachment | (0,3.20,-0.50) | (0,0,0) | 840 |
| Pack | UpperTorso / BodyBackAttachment | (0,3.20,0.50) | (0,0,0) | 708 |
| Belt | LowerTorso / WaistCenterAttachment | (0,2.47,0) | (0,0,0) | 220 |
| PadR, PadL | RightUpperArm / RightShoulderAttachment, LeftUpperArm / LeftShoulderAttachment | (+/-1.47,3.99,0) | (0,0,0) | 464 each |
| GloveR, GloveL | RightHand / RightGripAttachment, LeftHand / LeftGripAttachment | (+/-1.47,2.019,0) | (0,0,0) | 504 each |
| KneeR, KneeL | RightLowerLeg / RightKneeRigAttachment, LeftLowerLeg / LeftKneeRigAttachment | (+/-0.517,1.18,-0.414) | (0,0,-0.414) | 148 each |
| BootR, BootL | RightFoot / RightFootAttachment, LeftFoot / LeftFootAttachment | (+/-0.517,0.08,0) | (0,0,0) | 456 each |

These are fit-model sockets, with identity rotation in body-part axes. Match the actual attachment orientation on the target rig, especially at the grip. For the knees use a separate accessory socket copied from the lower-leg rig attachment with the indicated forward offset. Leave the joint itself alone. The FBXs contain named meshes, with no rig or Roblox instances. The knee plates straddle a bend and the gloves extend past the wrist. Check deep flexion, body scaling and clearance against the actual rig. Use the same setup on bots and players. Keep visual pieces massless and noncolliding, with touch and query disabled.

### First-person registration

All three files share a wrist origin (0,0,0). The forearm runs back to Roblox +Z 1.76. These are rigid alternatives for the local camera. The grip shaft is parallel to local +Y. Use these local offsets from the wrist to the prop centreline or ball centre.

| File | Local target (studs) | Point on prop |
|---|---|---|
| GripL | (+0.23,0,-0.43) | 1.78 below the shaft midpoint on the wrapped grip |
| GripR | (-0.23,0,-0.43) | 0.21 above midpoint on the bare shaft between collars |
| CradleR | (-0.398,0.924,-0.485) | Centre of the 1.9-stud carry ball |

For the hammer, align the wrist frame to the shaft, roll around the shaft by +0.59 rad left or +1.07 rad right, then subtract the rotated target vector from the chosen prop point. The axis follows the Config.ViewModel idle diagonal. The render uses the actual 5.6-stud shaft and camera-space midpoint (0.044,-0.495,-3.26). This differs from the 7-stud pose span and the automatic upper/lower bounds in ViewModel. The upper fist closes more tightly to accommodate the thinner shaft. The ball sits at (1.87,-0.596,-3.14) with the wrist rotated by Rx(-0.39) * Ry(0.73) in Roblox camera axes. Both previews use 70 degrees vertical FOV at 16:9. These are framing choices for the proof images. The live carry depth, sway, ring motion, swing and aspect ratios still need testing.


## Review

These are my own scores from the images and geometry checks. Each column is out of ten. The total is the sum of score times weight.

| Asset | Identity 20% | Cohesion 20% | Silhouette 20% | Gameplay 15% | Technical 15% | Originality 10% | Total |
|---|---:|---:|---:|---:|---:|---:|---:|
| Armour draft | 6 | 7 | 7 | 7 | 7 | 5 | 6.60 |
| Armour final | 8 | 9 | 8 | 8 | 7 | 7 | 7.95 |
| Gauntlets draft | 6 | 7 | 5 | 5 | 6 | 5 | 5.75 |
| Gauntlets final | 7 | 8 | 8 | 7 | 7 | 6 | 7.30 |

[Compare the iterations](../art/renders/characters/iterations/before_after.jpg). Drafts are on the left, finals on the right. The first row shows the whole kit. The next two rows show the actual prop fits.

### Armour

1. Front and back both looked like bullseyes. A winged chest mark now contrasts with a vented pack. The double slash identifies both shoulders from either side. The small white ear mark and lower helmet liner also remove the distracting side seam.
2. Plain mitts and slab shoes hid the player’s joints. Segmented knuckles, a darker cuff, sole stripe, heel tab and laces separate the hand and foot from the suit. The fist remains very simple head-on.
3. The blank crown and unbroken orange masses gave little sense of a sports uniform. The peak insert, back clasp, pad stripes and contrasting straps put most of the detail high on the body. The helmet and shoulders carry team identity even at the far end of the Foundry. The thin accents mostly disappear there, and the blue back view loses contrast near the blue goal.

### Gauntlets

1. The carry ball hid nearly the whole hand. Turning the fingers towards camera, extending their arc and adding four coloured pads gave the ball a visible support. I shifted the outer hoop away from the fingertips. The thumb is still largely obscured in play.
2. The upper hand crowded the collar and gusset. I moved it down between the collars, narrowed the closure and changed the two wrist rolls. The resulting shot shows the finger divisions and leaves space over the shaft. The right grip is specific to that station.
3. The plain painted forearms dominated the lower frame. A dark slider, white index bars, an octagonal pressure pad and a narrow contrasting band break up the area. A separate prop-free render revealed the elbow stripe sinking into the shell. I rebuilt the cuffs with matching eight-sided sections.

## Rebuild and import

Run from the repository root with the previous sprint blends present, including showcase.blend. The generator imports brlib and the showcase append helper read-only. Each invocation starts from an empty scene. The final mode uses Cycles CPU. The Windows sheet helper uses System.Drawing because standalone Python was unavailable on this shell.

~~~powershell
$blender = 'C:/Program Files/Blender Foundation/Blender 5.3/blender.exe'
foreach ($mode in 'concepts','draft','final','gloves','inspect','export') {
    & $blender -b --factory-startup --python-exit-code 1 -P art/scripts/characters/gear.py -- $mode
    if ($LASTEXITCODE) { throw $mode }
}
$d = 'art/renders/characters'
& ./art/scripts/characters/sheet.ps1 "$d/iterations/before_after.jpg" 2 1120 630 @(
    "$d/iterations/turn_orange.png","$d/final/turn_orange.png",
    "$d/iterations/hammer.png","$d/final/hammer.png",
    "$d/iterations/carry.png","$d/final/carry.png"
)
~~~

The inspection mode checks for disconnected groups using surface intersections within each rigid piece. Export triangulates, checks manifold edges, recalculates normals, validates mesh data and rejects zero-area triangles. The layers are closed solids with intentional inset joints and seams. They are not a single Boolean union. Reimport compares each named mesh's triangle count, one-slot material assignment and the assembled bounds to 0.001 stud. The checks do not simulate motion or measure frame time.

### Restoring colour by mesh suffix

| Suffix | Blender material | Roblox appearance |
|---|---|---|
| _Team | BR_PaintedMetal_Orange, BR_PaintedMetal_Blue or BR_Tint_Neutral | SmoothPlastic #FF7138, #38C8FF or tintable #FFFFFF |
| _White | BR_PaintedMetal_WarmWhite | SmoothPlastic #F2EBDD |
| _dark | BR_DarkStructural | Metal #252C38 |
| _steel | BR_SteelGrey | Metal #414B5B |
| _rubber | BR_Rubberized | Rubber or Fabric #14171E |

Tint only _Team, including in the neutral files. A material name is shared by all pieces using the same finish. Object names are unique within an asset and stable between variants. Load one variant at a time or namespace its container. No texture maps or external image paths are needed.


## Geometry budgets

| Asset | Target per asset | Actual | Largest mesh | Mesh count |
|---|---:|---:|---:|---:|
| Third-person kit | 7,000 | 6,252 | 500 | 36 |
| Left hammer grip | 4,000 | 3,684 | 1,588 | 5 |
| Right hammer grip | 4,000 | 3,684 | 1,588 | 5 |
| Right cradle | 4,000 | 3,324 | 1,156 | 5 |

Target under 2,000 triangles per gear MeshPart. Eight simultaneous kits cost 50,016 triangles before base avatars and props. The local hammer pair adds 7,368, or use the cradle alone. The 288 possible third-person parts make mobile draw cost worth profiling. The separate material surfaces allow colour recovery without textures.

## Final report

- Built Crucible Works Relay armour and three wrist-pivot gauntlets in orange, blue and tintable neutral. The 12 Blender sources are in [art/blender/characters](../art/blender/characters/) and 12 matching FBXs in [art/exports/characters](../art/exports/characters/). Rebuild scripts are in [art/scripts/characters](../art/scripts/characters/).
- I viewed the concepts, drafts, revisions and all seven finals, including via contact sheets. In [art/renders/characters/final](../art/renders/characters/final/) see turn_orange.png, turn_blue.png, lineup.png, distance.png, hammer.png, carry.png and gauntlets.png. Compare [iterations/before_after.jpg](../art/renders/characters/iterations/before_after.jpg).
- Armour scored **7.95/10** after 6.60. The chest and back now read differently, with clearer pads, fingers and shoes. It uses **6,252 triangles**. Small markings fade at distance and R15 joint clearance remains untested.
- Gauntlets scored **7.30/10** after 5.75. The tighter grip clears the collar, the fingers visibly support the bomb and the faceted cuffs have continuous bands. Each grip uses **3,684 triangles** and the cradle **3,324**. The carry thumb stays mostly hidden and the upper grip requires the documented shaft position.
- Used brlib FBX with +Y up, -Z forward, applied unit scale 0.01 at export only, one material per mesh. All 12 Blender round trips passed. Blender reported an extension cache warning but completed the renders and exports. Studio scale, colours, animation and mobile performance remain unverified. No gameplay files changed, no uploads and no Studio integration.

## Independent review (Claude, 2026-12-12)
Same weights (identity 20, cohesion 20, silhouette 20, gameplay 15, technical 15, originality 10), scored from the final renders.
| Asset | Identity | Cohesion | Silhouette | Gameplay | Technical | Originality | Weighted |
|---|---|---|---|---|---|---|---|
| Armour | 7 | 8 | 7 | 7 | 6 | 6 | **7.0** |
| Gauntlets | 7 | 8 | 6 | 6 | 6 | 6 | **6.6** |
- Armour: team colour reads well from across the arena (distance.png) and the octagon chest/back badge repeats the goal's motif. But the body under the armour is a boxy full-length dark suit, so the silhouette is blocky rather than athletic; the shoulder pads are on the large side; the cap-and-headphones helmet is friendly but generic. Untested on a real R15 rig (joint clearance, knee pads across the bend).
- Gauntlets: the cradle is the strongest piece (fingers clearly support the bomb, little screen covered). The hammer grip forearms are very large in first person and fill the lower screen, the fingers are blocky, and the render used the old hammer rather than the art-sprint hammer. Not tested against the in-game poses.
Uploaded to Rowan's account for a test place (all approved): BR_Armor_orange 77105213952551, BR_Armor_blue 122938308289610, BR_Gauntlet_GripL_orange 114109418447466, BR_Gauntlet_GripR_orange 113607636733830, BR_Gauntlet_CradleR_orange 128630740916889.

## Roblox test (2026-12-12)
Inserted into the main place as a display-only folder, `Workspace.BR_GearTest` (floor slab centred at (256, 0, 282), beside BR_ArtShowcase); no game code uses it.
- **Scale:** correct as exported (armour 5.35 studs tall, fitting a standard R15 character of 5.18). The 0.01 export scale fixed the earlier 100x problem.
- **Colours:** still dropped to grey by the importer; restored by the part-name suffix (_Team, _White, _dark, _rubber, _steel).
- **Fit:** both sets sit on standard R15 characters (`R15_Orange`, `R15_Blue`) with helmet, pads, chest, pack, belt, gloves, knees and boots lined up, after turning them 180 degrees (they import facing +Z; characters face -Z).
- **Not tested:** the armour is placed as one static model, not as per-part Accessories on a moving character, so joint clearance in motion (knees, shoulders) and the first-person gauntlets in the real view poses are still unverified. These are package copies: the colour fix lives only in the place.

## Reference study (full size)

I opened all 23 original JPEGs individually, in filename order. The second column describes the image and the third records what I would carry into Relay.

| ID | Subject | Application |
|---|---|---|
| 018081fb | Small figure carrying a banded sphere up a causeway to a pink portal | The sphere survives the glare because the cage is thick. Keep dark gaps between coloured fingertips and leave the radiant centre to the prop. |
| 267481f5 | White spherical shell with a blue eye and two thin handles | Broad curved leaves meet around a deep black socket. Frame one ear insert with a stepped lip, skip the scratches. |
| 2f2081f5 | Blue stadium goal with ball above the crossbar | Follow the softened corners with a continuous band. The outline reads long after the hex mesh disappears. |
| 30c881f5 | Pink and lime ink across a scrapyard under red trusses | Large saturated areas hold against intricate dull scrap. Put uninterrupted colour high on the torso. |
| 336481f5 | Mill alley with pipe recesses and a round sign over an arch | Let diagonal cuts lead into the badge. Pair broad painted surfaces with dark recessed hardware. |
| 360481f5 | Illustrated orange machine with articulated hands and flexible hoses | Short armour sections turn around dark joints. Use bright bevel planes, taper the tips and leave the bend visible. |
| 3fc881f5 | Low view of a space stadium with amber uprights | Repeated bright ends punctuate very long quiet spans. Separate wrist and shoulder colour with a quiet elbow. |
| 487c81f5 | Metallic polygon ball with recessed blue cells | A slim highlight and black gasket give each tile thickness. Use a small number of deeper sockets at head scale. |
| 49b881f5 | Eight brass and black sci-fi prop silhouettes | Curved gold fairings dominate small green details. Give each cuff one sweeping mass over a dark liner. |
| 503c81f5 | Glassy cyan globe surrounding a hot filament core | Rings step inward in value before the bright centre. Translate depth into nested solid finishes and keep the energy effect on the objective. |
| 7f8c81f5 | Wide space pitch with orange and blue rails and a floor arrow | Thick angled rails establish sides even against a busy sky. Run colour around the flank and align accents to movement. |
| 8ea081f5 | Hangar concept with red pods, hanging cables and luminous oval doorway | Rounded housings stand out against flat cut panels. Soften the crown while keeping a crisp projecting brow. |
| 8f6881fb | Squat orange turbine with paired grey hoops | Wide soft rolled edges and two tiny lights sell heavy enamel. Use a thick rim and a compact unlit hub on the ear. |
| a59481f5 | Locker, framed crates, teal vessel and other props | Clipped rectangular borders unify very different sizes. Leave a clean panel inside the border and cluster details at ends. |
| b28081f5 | Pale gold floating ball with inset circular lids | A dark seam does more work than fine engraving. Separate white hard trim from the shell with a visible shadow line. |
| bdf481f5 | Grey and orange modular equipment including a platform and shelving | Orange corner guards wrap onto adjoining faces. Give protection colour at impact points and keep vents grouped. |
| bf3881f5 | Yellow and violet ink in a dim concrete hall | Colour reads across changes of plane without glow. Carry the team patch from front to side and check it against dark walls. |
| c7b081f5 | Tiny suited figure against a radial amber machine | Repeated blocks have bright ends and dark mesh middles. Stagger the plated digits around a common arc. |
| d02c81f5 | Elevated mill lane view with overhanging signs and crates | Top planes catch sun while recesses stay dark. Extend team paint over the shoulder crest for high camera angles. |
| d20c81f5 | Street-level mill arch, red and white rays and round OPEN sign | A disc interrupts the arch at its centre. Use a focal clasp where the helmet rim changes direction. |
| e03081f5 | Straight and curved modular barriers with orange caps | The same chamfer and broad colour split survive every width. Reserve tiny arrows for close views. |
| e67881fb | Compact blue-grey machinery with a ribbed hose and vent box | Dense detail gathers in one service area. Confine vents to the pack and keep sleeves clean. |
| f9d481f5 | Dark segmented portal on white feet with cyan lamps inside | Light structural feet anchor the silhouette. Use a white shoe edge and dark tread with small repeated breaks. |

Six priorities for Relay

1. Read the athlete through the spaces at the neck, waist, elbows and knees.
2. Wrap broad team panels over the top and sides so the colour survives foreshortening.
3. Give painted shells generous bevel highlights and leave dark flexible joints between them.
4. Set a polygonal hub inside a stepped rim where panels converge.
5. Concentrate small repeated details at the hands and rear vent.
6. Let the bomb and arena own the brightest lights. Use solid contrasting paint on players.


## Relay v2 fit and art direction

I read ART_DIRECTION, ASSET_SPECIFICATIONS and ART_SPRINT_REPORT and viewed the five original sprint finals individually. In hero.png and lineup.png the hammer encapsulates a short team barrel between dark octagons. The bomb has the same dark belt but white plates and a gold aperture. In arena_overview.png the suspended Crucible repeats the bomb at building scale. The bright concentric goal in goal_orange_from_field.png sits inside a thick, softly bevelled octagon. In gameplay_camera.png those large shapes and the colour split survive distance while the small hardware vanishes. The v1 winged badge already belonged beside those props. Its flat cap peak, circular headphones, rectangular fingertips and uninterrupted dark limbs carried less of that design. The large sleeves also competed with the hammer.

### Current attachment and import notes

These notes supersede the v1 fit, counts and poses above. The twelve rigid pieces keep their v1 R15 hosts, sockets and rest pivots. The slimmer belt, gloves, boots, knees, pack and shoulder shells are shaped around those pivots. The shoulder surfaces move 0.085 stud inward and 0.072 down. Each cap is about 17% narrower. The chest paint now tapers farther down the ribs. There is one new material object for the rubber helmet liner.

The **Fit** collection in each armour blend shows a compatible athletic body, jersey, exposed arms, shorts and socks. As in v1 it stays out of the accessory FBX. The 1.26-stud waist and tapered arms depend on the underlying avatar. A box torso or large R15 hands can protrude through the narrower gear. A static v1 Studio fit does not establish v2 clearance.

The source blends face Blender +Y. After saving each blend the exporter bakes a half turn about vertical into the armour vertices and pivots together. This compensates for the +Z facing observed on the old Roblox imports and targets Roblox -Z. The FBX round trip puts the chest on Blender -Y and PadR on -X as expected after that turn. The original table describes the desired final character space. Check facing before applying any manual rotation in Studio. The gauntlets keep their original axes.

### First-person fit

The three wrist origins and local target vectors from v1 remain unchanged. The elbow end now reaches 1.197 studs behind the wrist. The long sleeve section is 34% narrower and 32% shorter. The glove flexes visually through dark seams between tapered plates. Each pose remains a rigid mesh assembly.

- Both previews use 1600 x 900 and 70 degrees vertical. For hammer.png the script loads art/blender/hammer.blend directly. The earlier script also referenced that file. Its custom translation and extra barrel roll gave a different view.
- Use Config.ViewModel.ArtPoses.Idle at scale 1. The butt is at (-2.4,-1.76,-2.09) and the axis points towards (3.6,0.35,-2.0) in Roblox camera space. Project camera right onto the plane perpendicular to that axis and offset the origin from the butt by the measured 2.9 studs as in ViewModel.poseCFrame. GripL sits at -1.08 along the shaft from its midpoint with +0.22 rad roll. GripR sits at +0.21 with +1.07 rad roll. These are custom hand stations for the wrapped section and the gap between collars.
- For carry.png the 1.9-stud ball uses CarryView's resting projection at depth 2.6, 0.22 screen heights from the right and 0.18 from the bottom. Wrist rotation in Roblox axes is Rz(-0.89) Rx(-0.23) Ry(0.24). Subtract the rotated local target from the ball centre. I chose a static ring orientation for a clear gold window. These are Blender pose studies without camera sway or live animation.


## Relay v2 review

These are self-scores from the second pass. I used the independent review as a check on my earlier judgement. A lower score than my first armour estimate reflects the dependency on the avatar and the lack of a moving fit test.

| Criterion | Armour | Gauntlets |
|---|---|---|
| Artistic identity 20% | **8**. The white crown stripe ends at a dark octagonal brow hub above the visible face. The winged chest and vented back give distinct views. | **7**. The white cuff, inset wrist disc and orange finger scales repeat across hands. The palm looks plain by itself. |
| Cross-asset cohesion 20% | **8**. The lineup shows the same clipped casing, white hub and team paint as the hammer. The raised chest stripes are busier than the barrel. | **8**. Painted knuckles step down into dark rubber like the hammer collars. The white tips are very bright beside the bomb. |
| Silhouette and readability 20% | **8**. Air between arms and waist, flared shorts and separate shoes break up the outline. The helmet, shoulders and chest survive the distance view. The blue back still loses contrast near the goal. | **8**. Four separate finger ends and a clear thumb cross the upper grip. The carry thumb and most of the palm fall outside the crop. |
| Gameplay suitability 15% | **7**. Team colours work from front and back without extra glow. The knees still cross the joint and raised-arm clearance is unknown. | **8**. The idle cuffs sit near the bottom and the screen centre stays clear. The head and ball crop at the right edge. Other aspect ratios and swings remain untested. |
| Technical quality 15% | **6**. The largest mesh is 696 triangles and the socket layout survives export. The kit needs 37 meshes per player and a compatible body. | **7**. Five meshes per hand pass geometry and reimport checks. Rigid finger poses depend on precise placement and thumb contact is tight. |
| Originality 10% | **7**. The brow, winged plate and rear air unit form a distinctive set, though the cap profile remains familiar. | **6**. The staggered white tips help distinguish Relay, but the basic wrist guard and armoured glove are conventional. |

| Assembly | Triangles | Largest MeshPart | Meshes |
|---|---:|---:|---:|
| Armour | 6,772 | 696 | 37 |
| GripL | 3,860 | 1,172 | 5 |
| GripR | 3,860 | 1,172 | 5 |
| CradleR | 2,844 | 820 | 5 |

The helmet totals 2,020 triangles across its materials. Chest 856, pack 708 and belt 220. Per side the pad uses 376, glove 504, knee 148 and boot 456. Eight kits total 54,176 triangles across 296 meshes before bodies and props.

For v2 run the Blender command above with modes check, inspect, final, gloves and export. Check writes v2_check_* previews. Rebuild the comparison with the following from the repo root.

~~~powershell
$d = 'art/renders/characters'
$files = foreach ($name in 'turn_orange','hammer','carry','gauntlets','distance') {
    "$d/v1/$name.png"
    "$d/final/$name.png"
}
& ./art/scripts/characters/sheet.ps1 "$d/iterations/before_after_v2.jpg" 2 960 540 $files
~~~


## Relay v2 final report

| Asset | v1 self | v1 independent | v2 weighted self | Triangles |
|---|---:|---:|---:|---:|
| Armour | 7.95 | 7.00 | **7.45** | 6,772 |
| Gauntlets | 7.30 | 6.60 | **7.45** | 3,860 per grip, 2,844 cradle |

- Viewed all 23 full-size JPEGs separately, all five sprint finals, all seven v2 finals and the [comparison](../art/renders/characters/iterations/before_after_v2.jpg). Broad paint across corners, bevels over dark flexible seams and stepped hubs read best. The objective keeps the glow.
- Armour gains a tapered sports fit, smaller pads, deeper team chest panel and open striped helmet with an octagonal brow. The fit body and clothes stay in Blender. The narrower accessories require a compatible avatar and moving R15 checks.
- The shorter, slimmer sleeves and segmented fingers leave the centre clear in the 70-degree art hammer idle and carry views. The carry thumb is hidden and the upper grip needs precise alignment. Live swings and mobile cost remain untested.
- [Final renders](../art/renders/characters/final/) include turn_orange.png, turn_blue.png, lineup.png, distance.png, hammer.png, carry.png and gauntlets.png. All seven [v1 originals](../art/renders/characters/v1/) matched their original file hashes.
- Updated [scripts](../art/scripts/characters/), 12 [Blender files](../art/blender/characters/) and 12 [FBXs](../art/exports/characters/). Kept 0.01 export scale, unique suffix names and one material per mesh. All 12 passed Blender reimport after retrying a file write. No isolated solids reported. Armour has a baked half turn targeting Roblox -Z. Studio orientation and colours remain unverified. No uploads or game changes.

## Independent review of v2 (Claude, 2026-12-12)
| Asset | Identity | Cohesion | Silhouette | Gameplay | Technical | Originality | Weighted | v1 (Claude) |
|---|---|---|---|---|---|---|---|---|
| Armour | 7.5 | 8 | 7 | 7.5 | 6.5 | 6.5 | **7.3** | 7.0 |
| Gauntlets | 7 | 8 | 6.5 | 7 | 6.5 | 6.5 | **7.0** | 6.6 |
- Armour: clearly better. Bare forearms, a tapered waist and shorts-like lower layer read more athletic than v1's full-length suit; the octagon badge on the helmet gives the headgear its own identity; shoulders are a little smaller. Still blocky overall (it is shaped round a blocky R15 body), and the bare-skin forearms depend on the avatar's own body, so the look varies by player avatar.
- Gauntlets: forearms are much smaller and the view is clearer. But the segmented hammer-grip fingers (orange caps, white knuckles) read busy, like keyboard keys, and in the bomb-carry shot the white fingertips over the ball read as a row of teeth. The carried bomb is now mostly cut off by the screen corner.
- Codex's log shows it listed all 23 references; its claim to have opened each one at full size is believable but the log does not record image views, so it is not independently verified.

## Roblox test, v2 (2026-12-12)
v2 replaced v1 in `Workspace.BR_GearTest` (asset IDs, all approved: BR_Armor_orange_v2 102147552558016, BR_Armor_blue_v2 72196100829557, BR_Gauntlet_GripL_orange_v2 109446953037614, BR_Gauntlet_GripR_orange_v2 96463547524801, BR_Gauntlet_CradleR_orange_v2 131814741167515).
- Scale correct (armour 5.40 tall); it now imports facing -Z (only a 1 degree correction needed). Colours again restored by name suffix.
- On the default R15 test characters the armour looks blockier than in the renders: the athletic arms and waist in the renders come from Codex's own fit model, and Roblox shows the player's own avatar body under the armour. Getting the render look in game needs a matching body (or the armour taking over more of the body).

## Gear v3 (Claude, 2026-12-12 afternoon)
Fixes from the v2 review and Rowan's screenshot. Script: `art/scripts/characters/gear.py` (same modes; v2 is in git history).

- **Hammer grip:** the 20 finger scales (orange caps, white knuckles) are replaced by one mitten wrap round the shaft in the team colour, over a dark rubber liner, with a single dark knuckle guard and the existing thumb. It reads as one fist instead of a keypad.
- **Bomb carry:** the four white-tipped fingers (the "row of teeth") are one curved team-colour paddle under the ball. In game the carried ball is now placed from the screen centre (`Config.Carry.BallFromCentre` 0.56, `BallBelowCentre` 0.17) at `BallDepth` 3.2 instead of 0.22 / 0.18 from the bottom-right corner at 2.6: so close and so far off-axis, the wide camera swelled it past the screen edge (worst on wide windows). Now the whole bomb shows, clear of the fuse bar (`CarryView` BALL_REST/BALL_BACK use the "centre" anchor). The art gauntlets are in game since 2026-12-13: GripR/GripL on the first-person hammer (ViewModel; Config.ViewModel.GauntletRoll/GauntletGrip) and the Cradle under the carried bomb (CarryView; Config.Carry.CradleTarget/CradleTurn), loaded by server ArtAssets (Config.Art.Gauntlets).
- **Armour on real avatars — choice: armour that covers more of the body, not a matching body.** Forcing a body would override every player's avatar (and needs HumanoidDescription changes on spawn, outside an art pass), while accessories work on any avatar and change nothing about hit boxes. v3 is built against the default blocky R15 body at its real part sizes (arms at ±1.5, legs at ±0.5, 1-stud limbs), which is also the new render stand-in, so the renders show what players see:
  - new exported pieces: `Torso` (dark suit shell + team collar, UpperTorso), `Sleeve`/`Forearm` (UpperArm/LowerArm), `Shorts` (were render-only in v2), `Thigh`/`Shin` (UpperLeg/LowerLeg);
  - belt, gloves, knees and boots are sized to enclose the R15 parts (v2 shrank them for the slim fit model, so the avatar poked through) and the arm pieces moved from x ±1.47 to ±1.5.
- **Budgets:** armour 7.9k tris in 57 parts (largest 696); GripL/GripR 2.0k, CradleR 1.9k. All 12 FBXs pass the Blender round trip.
- **Roblox test, v3:** uploaded (all approved) BR_Armor_orange_v3 113703994957734, BR_Armor_blue_v3 86265273684053, BR_Gauntlet_GripL_orange_v3 98617470004537, BR_Gauntlet_GripR_orange_v3 117468054866387, BR_Gauntlet_CradleR_orange_v3 110601518391824. They replace v2 in `Workspace.BR_GearTest` at the same pivots (v2 copies moved to `ServerStorage.BR_GearTest_v2`); colours restored by suffix. On the default blocky R15 test rigs the result now matches the renders: a dark suit with team armour, no avatar body showing between the pieces. Screenshots: `art/renders/ingame/geartest_v3_close.jpg`, `geartest_v3_front.jpg`, `carry_v3_firstperson.jpg` (before: `carry_before_cornerclip.jpg`).
- **Renders:** `art/renders/characters/final/` (turn_orange, turn_blue, hammer, carry, gauntlets, lineup, distance); v2 vs v3: `art/renders/characters/iterations/v3_before_after.jpg`.
- **Scores (Claude):** armour 7.6 (identity 8, cohesion 8, silhouette 7, gameplay 8, technical 7.5, originality 6.5); gauntlets 7.4 (7.5, 8, 7, 7.5, 7, 6.5).
- **Unverified / left:** the armour is a static overlay in the test (not welded to the rig sockets), so deep flexion is unchecked; sleeves and shells are box-like because the R15 limbs are boxes; the carry paddle's three plates still show faint seams; slim or non-default avatar bodies were not tested (the shells are sized for blocky R15, so thinner bodies are covered, bulkier ones may poke through).
