# Bomb Rush: art direction (Blender asset sprint, 2026-12-12)

This doc extends `docs/art-direction.md` (the in-game palette, lighting and type rules, which still apply) to the Blender assets in `art/`. All four assets come from one fictional manufacturer: **Crucible Works**, the company that builds Bomb Rush arenas and equipment.

## The shared visual language

**One sentence:** industrial sport equipment built from octagons and rings: chunky beveled shells around a glowing core, with colour on what matters for gameplay.

| Principle | How it shows up |
|---|---|
| **Octagon + ring motif** | The hammer head, its collars and pommel, the goal hoop, the goal pad's inner ring, the arena's spawn plate, the furnace towers and the Crucible's equator ring are all octagons. Round rings are kept for energy: the bomb's core window collars, the reactor rings in the goal, and the gold spawn ring. |
| **Shell around a core** | The bomb (panels around a gold core), the goal (a hoop around a vortex), the hammer (armour rings around a team-colour barrel) and the Crucible Core landmark (staves around a giant gold core). |
| **Layered bands** | Dark structural ring, then painted band, then a thin recessed glow channel. The same three-step stack is used on the hammer head, the goal hoop, the bomb equator and the Crucible equator. |
| **Chunky, rounded industrial edges** | Every hard-surface piece is beveled (0.03–0.8 studs, scaled to the piece). No knife edges and no micro-greebles. |
| **Restrained emissive** | Glow is limited to thin channels, rings and the cores. Big surfaces stay matte paint or metal. Team glows run at low strength so the hue holds (bright orange blows out to yellow and clashes with core gold). |

### Colour roles (from `Config.Palette` / `docs/art-direction.md`)
- **Core gold `#FFD23F`** is reserved for the bomb, the spawn ring and the Crucible Core. It means *the objective*.
- **Team colours** (orange `#FF7138`, blue `#38C8FF`, plus green and violet in 4 Teams) go only on team-owned things: the goal, the hammer barrel, wall cladding and floor halves.
- **Warm white `#F2EBDD`** is used for neutral "manufacturer" panels: the bomb shell, the hammer fin and face hub, the goal hub and the Crucible staves. It ties the four assets together without picking a side.
- **Gunmetal `#252C38`** and **steel `#414B5B`** are the structure.
- **Danger red `#FF3B30`** appears only in the bomb's Critical state preview.

### Material library (`art/scripts/brlib.py`, `lib()`)
`BR_PaintedMetal_{Orange,Blue,Green,Violet,WarmWhite}` (painted industrial metal with a light clear coat), `BR_DarkStructural`, `BR_SteelGrey`, `BR_BrushedAccent`, `BR_BrassAccent`, `BR_Rubberized`, `BR_Polymer_Panel`, `BR_ArenaFloor` / `BR_Floor_{Orange,Blue}`, `BR_CoreDark`, `BR_Emissive_<colour>` and `BR_EnergyGlass`. They are flat-colour PBR values with no textures, so they map 1:1 onto Roblox materials (see `docs/ASSET_SPECIFICATIONS.md`).

### Things we avoid
Military shapes, dark cyberpunk, neon everywhere, dirt or scratch textures, random greebles, and anything that hides the silhouette.

## Reference manifest

The images are in `Downloads\bombrush refrences\` and are identified here by the 8 hex digits after `saved-image-file_00000000`. Only principles were borrowed; no asset was copied.

| Ref | What it is | Informs | Principle borrowed |
|---|---|---|---|
| 018081fb | Rift-tunnel corridor of concentric rings | Goal | Concentric glowing rings drawing the eye to a centre: the goal's vortex + reactor rings |
| 267481f5 | White spherical robot with an eye | Bomb | A clean spherical shell with one bright aperture, readable at any size |
| 2f2081f5 | Car-football goal mouth | Goal | The goal is a lit frame that reads from the far end; the team colour sits on the frame |
| 30c881f5 | Ink-game warehouse arena | Foundry | Bright team-coloured play surface inside a neutral industrial shed |
| 336481f5 | Hero-shooter junk-town street | Foundry | Chunky, oversized, warm-metal architecture with big readable signs |
| 360481f5 | Orange stylised mech | Hammer | Exaggerated chunky mechanical proportions; orange paint over dark joints |
| 3fc881f5 | Futuristic stadium (space arena) | Foundry | A landmark in the sky above the field; stands framing the pitch |
| 487c81f5 | Hex-panelled ball | Bomb | Panels with gaps over a glowing inner layer; the panel rhythm reads as a ball |
| 49b881f5 | Stylised gadget turnaround | Hammer | One dominant head mass on a thin grip; colour blocking by part |
| 503c81f5 | Reactor core in a glass sphere | Bomb, Crucible | A hot core inside a cage, standing on stepped rings |
| 7f8c81f5 | Space-stadium field | Foundry | Floor graphics and panel seams that describe the play space flat on the floor |
| 8ea081f5 | Stylised workshop concept | Foundry | Machinery with a clear primary shape; saturated accents only on key objects |
| 8f6881fb | Orange spherical drone prop | Bomb, Hammer | Layered bands around a sphere; a sturdy base under a round body |
| a59481f5 | Sci-fi crate kit | Foundry | Modular, beveled hard-surface kit pieces |
| b28081f5 | Sport ball in the sky | Bomb | The objective ball is pale with thin glowing seams: separate from team colours |
| bdf481f5 | Orange/white sci-fi prop set | All | The "manufacturer" palette: warm white + orange + dark, used consistently |
| bf3881f5 | Industrial hall with heavy columns | Foundry | Heavy structural rhythm (buttresses every bay) |
| c7b081f5 | Circular vault door with lights | Goal, Crucible | A radial mechanical aperture as a focal landmark |
| d02c81f5 | Big stylised venue sign | Foundry | Venue branding at the end of the arena ("THE FOUNDRY") |
| d20c81f5 | Junk-town plaza | Foundry | Framing architecture around a clear open floor |
| e03081f5 | Orange modular barrier kit | Foundry | Painted top band over a metal panel: the wall cladding |
| e67881fb | Stylised generator | Hammer, Foundry | Big rounded masses with small purposeful detail |
| f9d481f5 | Ring portal gate | Goal | A thick hoop on a plinth with side housings |
