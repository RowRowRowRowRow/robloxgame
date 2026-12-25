# Shapes the hammers already solve

Find the function in `art/scripts/hammer_v2_more.py` (`binary` is in `hammer_v2.py`) and copy the lines.

| You want | Build it with | See |
| --- | --- | --- |
| Turned metal, cups, nozzles, bells | `lathe` of a filleted profile | `victorylap` cup, `corebreaker` thrusters |
| Fluted or scalloped round shape | `lathe(..., mod=f(angle, r, h))` | `victorylap` cup and shaft |
| Curved bricks, armour arcs, split drums | `sector` in a loop, each a slightly different radius | `kiln` courses, `corebreaker` clamps |
| Plates wrapped on a ball | pentagons from an icosahedron | `corebreaker` with `shell` |
| Soft body: animal, cloud, fruit | `blob` of overlapping ellipsoids, coloured by `f(co)` | `skipper` seal, `tempest` cloud |
| Eyes, nose, cheeks, whiskers | small `ball`s sunk into the blob, white glow dots for shine | `skipper` |
| Spots, curls or lines lying on a curved body | `r.hit` for the point and normal, then `aim` or `tube` through the points | `skipper` spots, `tempest` curls, `binary` constellation |
| Craters | rings and dishes placed by `r.hit`, on the sides only | `binary` with `crater` |
| Crescent, horn, tail, petal | `tube` along an arc with a radius that swells and tapers | `binary` moons, `victorylap` laurel |
| Feathers, layered wings | rows of flat tapered `tube`s, on two nested pivots | `victorylap` with `feather` |
| Cut gem, crystal, ice | `facet(lathe(...))` with 5 to 9 sides | `prism` gem, `skipper` floe and icicles |
| Folded paper, blades | hand-built bmesh with a raised spine, then `facet` | `prism` with `blade` |
| Flat emblem with thickness: bolt, arrow, bracket | `plate` of a (y, z) outline, stacked in smaller, brighter layers | `tempest` bolts, `binary` yoke |
| Crown, battlement | `crown` | `kiln` |
| Star, sun, medal | `star`, faceted for hard light | `tempest` sun, `victorylap` star |
| Bellows, ribs, springs | zigzag `lathe` profile, or `helix` | `kiln` bellows |
| Cap, cloth, scarf | tilted `lathe`s sharing one `xf`; `torus` and thin `box`es in `teamcloth` | `skipper` |
| Spiral | `tube` through `spiral` points | `tempest` face and curls |
| Rivets, studs, pearls | small `ball`s or `drum`s in one `add` call | `kiln`, `victorylap` |

## Shafts
Twin ribbons: `binary`. Bricks round a lava core: `kiln`. Twisted crystal: `prism`. Zigzag bolts: `tempest`. Hydraulics and hoses: `corebreaker`. Taped wooden stick: `skipper`. Fluted column: `victorylap`.

## Moving parts and how they read
Spin (gem, star, sun, ring), counter-rotate (moons, brick courses), slide out (bolts, crown), push out from a core (plates), fold and snap open (blades), beat (wings), recoil (face), squash (bellows), breathe (puffs), clap and blink (flippers, lids). A child pivot rides on its parent: `r.pivot("wingL2", at, "wingL")`. The motions themselves are in `src/client/HammerMotion.luau`.
