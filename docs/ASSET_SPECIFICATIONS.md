# Bomb Rush: asset specifications (Blender prototypes)

Generation scripts live in `art/scripts/` (`brlib.py` is shared). Run each with `blender.exe -b -P art/scripts/<name>.py`, using Blender 5.3. Each script rebuilds its `.blend` from nothing, so the scripts are the source of truth and the `.blend` files are outputs.

## Units, axes, export
- **1 Blender unit = 1 Roblox stud.** The scene unit scale is 1.0.
- Blender is Z-up. FBX export (`brlib.export_fbx`) uses `axis_up=Y, axis_forward=-Z` and `FBX_SCALE_NONE`, so Blender +Z becomes Roblox +Y and Blender +Y becomes Roblox −Z.
- Objects carry no rotation or scale; meshes are baked. Each object's origin is its pivot.
- Materials are flat PBR colours with no textures. Roblox mapping: `BR_PaintedMetal_*` and `BR_Polymer_Panel` → SmoothPlastic; `BR_DarkStructural`, `BR_SteelGrey` and `BR_BrushedAccent` → Metal; `BR_BrassAccent` → Metal (brass colour); `BR_Rubberized` → Rubber/Fabric; `BR_Emissive_*` → Neon in the matching `Config.Palette` colour.

## Geometry budgets (Roblox, mobile included)
| Asset | Budget | Actual (render mesh) |
|---|---|---|
| Bomb | ≤ 8k tris (one on screen, often close up) | v2: 4.1k (v1 was 8.0k) |
| Hammer | ≤ 5k tris (up to 8 on screen) | 3.4k |
| Goal (decor, one team) | ≤ 6k tris | 3.3k |
| Foundry decor | each MeshPart ≤ 20k (Roblox limit), whole layer ≤ 60k unique tris; repeated pieces are instanced | ~10.7k unique tris; largest single part 1k |

## The Bomb (`bomb.py` → `art/blender/bomb.blend`, `art/exports/bomb/BR_Bomb.fbx`)
- **Size (v2):** 2.6 studs overall. Ring A spans radius 1.21 to 1.30, ring B 1.08 to 1.18, the shell's outer face 0.95 (raised plates 1.00) and the core 0.8.
- **Parts (v2):** `BR_Bomb_Core` (emissive gold; it shows only through the glowing seams between the panels), `BR_Bomb_ShellDark` (6 closed cube-sphere panels), `BR_Bomb_ShellWhite` (raised plates on the 4 equatorial panels), `BR_Bomb_Collars` (brass fuse sockets on the poles), `BR_Bomb_Pins` (rivet bands round every plate and 4 ring B guide rollers), `BR_Bomb_RingA_Pivot` → `RingA_Frame` + `RingA_Glow` (equator; spins about Z), and `BR_Bomb_RingB_Pivot` → `RingB_Frame` (full warm-white ring) + `RingB_Glow` (four inlay arcs). Ring B lies inside ring A's bore and outside the shell, so it spins a full turn about X; `BombVisuals` spins it in game.
- **Attachments:** `Attach_Core` (VFX), `Attach_Carry_Hold` (centre; `Config.Bomb.CarryOffset` places it), `Attach_Ground_Contact` (−1.3 Z) and `Attach_Fuse_Top` (+1.3 Z).
- **Collision:** `BR_Bomb_Collision`, a 120-tri sphere of radius 1.3. Not exported; in Roblox, keep using the Ball part for physics.
- **States (presentation only):** Stable is gold `#FFD23F`, Warning is amber `#FF9A1F` with brighter glow and the core 1.06× larger, and Critical is danger red with a hot core 1.12× larger. A fourth render, Off, checks the silhouette with emissives off.

## The Hammer (`hammer.py` → `art/blender/hammer.blend` and `hammer_blue.blend`, `art/exports/hammer/BR_Hammer_{orange,blue}.fbx`)
- **Size:** shaft 5.6 studs long (`HandleLength 3.2 × Scale 1.75`), from z −2.8 to +2.8. The head is centred on the shaft top, about 1.9 wide, 2.1 tall and 3.0 long.
- **Orientation:** this matches `shared/HammerModel`. The shaft runs along the handle's Y axis and the striking face is on −Z in Roblox (Blender +Y). The origin is the shaft centre, the same as `HammerModel`'s Handle part.
- **Attachments:** `Attach_Grip` sits 1.6 above the butt (`Config.Hammer.HoldFromEnd`), so `Config.Hammer.Grip` can keep using it unchanged. There is also `Attach_Head_Impact` (centre of the face) and `Attach_Handle_Butt`.
- **Team colour:** the barrel (`BR_Hammer_HeadShell`) and every `*Glow` part use the team material. Swap `BR_PaintedMetal_*` / `BR_Emissive_*`, or tint the Roblox parts.
- **Hit detection:** unchanged. Hits are server-side cones, not the mesh. `BR_Hammer_Collision` is a reference box only.

## The Goal (`goal.py` → `art/blender/goal.blend` and `goal_blue.blend`, `art/exports/goal/BR_Goal_{orange,blue}.fbx`)
- **Local frame:** the pad centre is at the origin, which is the GoalPad `center` in `World.luau`. The pitch is toward +X and the end wall's inner face is at x = −9 (`Config.Goal.WallGap`). Rotate 180° for the +X end.
- **Scoring is unchanged:** a radius-4 cylinder (`REF_ScoringRadius`, gameplay reference only). The pad graphics (`BR_Goal_Pad*`) are ≤ 0.1 high and meant to be non-colliding. The rim's outer edge sits exactly on the scoring radius, matching today's rim.
- **Housing:** the hoop, plinth and buttresses stay within x ∈ [−9, −7.2] and |y| ≤ 7.8, leaving a corridor of more than 3 studs behind the pad, so the ring can still be reached from the front and both sides. Set every housing part to CanCollide/CanQuery false in Roblox so it can't snag movement or rays.
- **Animatable parts:** `BR_Goal_Spin_Pivot` → `SpinBand` (rotates about the hoop axis), `BR_Goal_Vortex` (emission pulse), `BR_Goal_ReactorRings`, and `BR_Goal_PadRing_Pivot` → `PadInner` (spins about Z).
- **States:** Idle has team glow at 2.6. Scored has glow at 8, a white-hot vortex and the band rotated 22.5°.
- **Team variants:** pass the team to `build(team)`. Green and violet work through the same materials.

## The Foundry (`foundry.py` → `art/blender/foundry.blend`; combined scene in `showcase.py` → `art/blender/showcase.blend`)
- **Gameplay is untouched:** the collection `Gameplay` mirrors `World.buildRectPitch` (two floor halves of 80×130, 2-stud walls 12 high) for reference only.
- **`Decor_Floor`:** flush (≤ 0.06), non-colliding graphics. Panel seams every 16 studs, the halfway line, an octagonal spawn plate (r 16) around today's 24-stud centre ring, a gold spawn ring and team-colour goal aprons (r 14).
- **`Decor_Walls`:** everything sits outside the walls. A buttress module every 16 studs (instanced), team cladding bands and trim on the outer wall tops, gold conduits and stands.
- **`Decor_Machinery`:** four corner furnace towers (instanced), which also anchor the gantries, plus end-wall machinery blocks and "THE FOUNDRY" signs behind each goal.
- **`Landmark_CrucibleCore`:** a giant reactor sphere (core r 10.5, shell r 12.2, equator ring r 15.6) centred 38 studs above the spawn. Its lowest point is about 22 studs up, far above any jump or slam. It hangs from four truss gantries and an orbit ring.
- **`Modules`:** source meshes for the instanced pieces (hidden).
