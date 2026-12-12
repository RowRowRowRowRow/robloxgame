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
