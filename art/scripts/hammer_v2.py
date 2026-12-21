"""Bomb Rush hammers, v2 concept models with moving parts. Preview only: writes art/hammer_v2/, never the game exports.
blender -b --factory-startup -P art/scripts/hammer_v2.py -- [ids...]"""
import sys, json
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from hammer_v2_kit import *

OUT = Path(__file__).resolve().parents[1]/"hammer_v2/preview/models"
# ================================================================ Split Orbit
def binary(r):
    r.head(); cz = .8; C = (0, 0, cz)
    collar(r, INK)
    NAVY = ("#2B2558", "#5A49A6")
    # Slim yoke: a porthole on each side of the planet, so the crescents lead the silhouette.
    for s in SIDES:
        x = s*.52
        r.add(None, "paint", NAVY, drum(.47, .1, .03, 32, "x", (x, 0, cz), inner=.36))
        r.add(None, "metal", GOLD, torus(.42, .026, (x+s*.06, 0, cz), AX["x"], 32))
        r.add(None, "paint", ("#1E1B3A", "#4A3C8C"), plate(fillet([(-.13, cz-.42), (-.26, 0), (-.17, -.16), (.17, -.16), (.26, 0), (.13, cz-.42)], .06), .1, x, .025))
        arm = [(.4, cz+.13), (.95, cz+.1), (1.28, cz+.4), (1.42, cz+.36), (1.42, cz-.36), (1.28, cz-.4), (.95, cz-.1), (.4, cz-.13)]
        r.add(None, "paint", NAVY, plate(fillet(arm, .09), .1, x, .03))
        r.add(None, "metal", GOLD, plate([(.56, cz+.04), (1.0, cz+.035), (1.3, cz+.24), (1.3, cz-.24), (1.0, cz-.035), (.56, cz-.04)], .05, x+s*.045, .012))
        back = [(-.4, cz+.13), (-1.0, cz+.1), (-1.32, cz+.26), (-1.32, cz-.26), (-1.0, cz-.1), (-.4, cz-.13)]
        r.add(None, "paint", NAVY, plate(fillet(back, .07), .1, x, .03))
        r.add(None, "metal", INK, drum(.18, .1, .03, 18, "x", (x+s*.02, 0, .0)))
        r.add(None, "glow", "#C490FF", drum(.09, .12, .02, 14, "x", (x+s*.03, 0, .0)))
    r.add(None, "metal", INK, box((1.1, .36, .2), (0, 0, -.06), bev=.05), box((1.06, .14, .42), (0, -1.3, cz), bev=.04))
    r.add(None, "metal", GOLD, lathe(fillet([(0, 0), (.38, 0), (.42, -.1), (.36, -.18), (0, -.18)], [0, .04, .04, .04, 0]), 28, "y", (0, -1.34, cz)))
    r.add(None, "soft", ("#241F47", "#7A64CC"), ball((.31, .26, .31), (0, -1.5, cz), u=20, v=12))
    r.add(None, "team", "#FFFFFF", torus(.38, .035, (0, -1.44, cz), AX["y"], 28))
    r.add(None, "metal", INK, drum(.5, .2, .04, 28, "y", (0, 1.36, cz)))
    strike(r, 1.68, .66, cz, NAVY)
    moon = ball((.41, .13, .41), (0, 1.66, cz), u=24, v=14); r.add(None, "soft", IVORY, moon)
    def crater(target, o, d, q, where, col="#C9B4C8", rim="#FFFDF4"):
        p, n = r.hit(target, o, d, .004)
        r.add(where, "soft", col, aim(lathe([(0, .004), (q*.72, .006)], 12), p, n))
        r.add(where, "soft", rim, aim(lathe([(q*.72, .004), (q*.86, q*.2), (q*1.12, -.01)], 12), p, n))
    for x, z, q in ((.12, .1, .12), (-.15, -.02, .09), (.04, -.2, .075), (-.08, .2, .06)): crater(moon, (x, 3, cz+z), (0, -1, 0), q, None)
    r.pivot("planet", C); r.add("planet", "planet", "#FFFFFF", ball(.34, C, u=28, v=18))
    r.pivot("ring", C)
    r.add("ring", "metal", GOLD, drum(.5, .018, .006, 40, "z", C, inner=.45), drum(.425, .014, .005, 40, "z", C, inner=.4))
    def crescent(R, w, t0, span, flat, n=16, steps=34):
        path = [(0, R*cos(t0+span*t), cz+R*sin(t0+span*t)) for t in [i/steps for i in range(steps+1)]]
        return tube(path, lambda t: w*sin(pi*min(max(t, .001), .999))**.75, n, flat)
    dist = lambda p: sqrt(p.y**2+(p.z-cz)**2)
    r.pivot("moonA", C)      # ivory, cratered
    A = crescent(.83, .29, .06, pi*.9, 1.12); r.add("moonA", "soft", lambda p: rgb("#B493E6").lerp(rgb("#FFF6E2"), min(1, max(0, (dist(p)-.58)/.3))), A)
    r.add("moonA", "metal", GOLD, crescent(.545, .05, .4, pi*.68, 2.6, 8, 26))
    for s in SIDES:
        for a, d, q in ((.28, .0, .085), (.4, .1, .06), (.47, -.07, .12), (.6, .08, .075), (.7, -.05, .09), (.2, .03, .045), (.54, .15, .045)):
            crater(A, (s*2, (.84+d)*cos(a*pi), cz+(.84+d)*sin(a*pi)), (-s, 0, 0), q, "moonA")
    r.pivot("moonB", C)      # violet, inlaid with a gold constellation
    B = crescent(.83, .28, pi*1.02, pi*.9, 1.12)
    r.add("moonB", "paint", lambda p: rgb("#2A1F66").lerp(rgb("#A46BFF"), min(1, max(0, (dist(p)-.58)/.36))), B)
    r.add("moonB", "metal", GOLD, crescent(.545, .05, pi+.4, pi*.68, 2.6, 8, 26))
    for s in SIDES:
        pts = [r.hit(B, (s*2, (.83+d)*cos(a*pi), cz+(.83+d)*sin(a*pi)), (-s, 0, 0), .006)[0] for a, d in ((1.2, .04), (1.33, -.05), (1.46, .09), (1.58, -.04), (1.7, .07), (1.8, -.02))]
        r.add("moonB", "glow", "#FFD98A", tube(pts, .013, 5), *[aim(star(4, .07, .025, .03, axis="z"), p, (s, 0, 0)) for p in pts])
    r.shaft()
    r.add(None, "metal", INK, lathe(fillet([(0, .2), (.15, .2), (.13, 2.8), (.13, 5.3), (0, 5.3)], .02, 1), 16))
    r.add(None, "paint", ("#4B3AA6", "#B98BFF"), helix(.15, 2.75, 5.25, 2.5, .05, 0, 6, 18, 1.7))
    r.add(None, "metal", GOLD, helix(.15, 2.75, 5.25, 2.5, .038, pi, 6, 18, 1.5))
    grip(r, ("#1C1830", "#4A3E7C"), ribs=10)
    r.add(None, "team", "#FFFFFF", torus(.265, .03, (0, 0, .36), major=24))
    r.add(None, "paint", NAVY, ball((.27, .27, .25), (0, 0, .16), u=20, v=12))
    r.add(None, "metal", GOLD, tube([(0, .31*cos(a), .14+.31*sin(a)) for a in [pi*1.08+pi*.84*i/18 for i in range(19)]], lambda t: .07*sin(pi*min(max(t, .01), .99))**.7, 8, 1.6))

HAMMERS = dict(binary=binary)
try:
    import hammer_v2_more; HAMMERS.update(hammer_v2_more.HAMMERS)
except ImportError as e: print("no extra hammers:", e)

def old(key):
    """The current in-game model, for the before/after toggle. Colours come from its flat materials."""
    f = "hammer_core_breaker" if key == "corebreaker" else "hammer_"+key
    bpy.ops.wm.open_mainfile(filepath=str(OUT.parents[2]/f"blender/{f}.blend"))
    tris = meshes = 0
    for o in list(bpy.context.scene.objects):
        if o.type != "MESH" or not o.name.startswith("BR_HammerCB"): bpy.data.objects.remove(o); continue
        o.data.calc_loop_triangles(); tris += len(o.data.loop_triangles); meshes += 1
    bpy.ops.export_scene.gltf(filepath=str(OUT/f"{key}_old.glb"), export_format="GLB", export_yup=True,
        export_texcoords=False, export_materials="EXPORT", export_animations=False)
    return dict(tris=tris, meshes=meshes)

if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
    ids = [a for a in args if a in HAMMERS] or list(HAMMERS)
    stats = {}
    for k in ids:
        br.reset(); bpy.data.orphans_purge(); r = Rig(k); HAMMERS[k](r)
        stats[k] = r.build(OUT/f"{k}.glb"); print("BUILT", k, stats[k])
        if "old" in args: stats[k+"_old"] = old(k); print("OLD", k, stats[k+"_old"])
    for k, v in stats.items(): (OUT.parents[1]/"stats").mkdir(exist_ok=True); (OUT.parents[1]/f"stats/{k}.json").write_text(json.dumps(v))   # one file each: safe in parallel
