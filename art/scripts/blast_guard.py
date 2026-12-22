"""The bomb carrier's shield, "Blast Guard": three pieces of the bomb's own casing (ink shell, gold fuse, ivory lip)
that lock round the carrier's back and shoulders. Origin = the UpperTorso's centre (2 x 1.6 x 1 studs), Z up, front +Y.
Stills: blender -b --factory-startup -P art/scripts/blast_guard.py            -> art/renders/blast_guard/*.png
Game:   HV_GAME=1 blender -b --factory-startup -P art/scripts/blast_guard.py  -> art/exports/bomb/guard/guard.glb
        and src/shared/GuardRig.luau"""
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from hammer_v2_kit import *
ART = Path(__file__).resolve().parents[1]
SHELL = ("#171930", "#363C66")   # the bomb's body

class Curve:
    """A curved wall: u, v in -1..1 across and up it. Everything on a plate is laid on the same surface."""
    def __init__(s, mid, half, rx, ry, z0, z1, over, cut):
        s.mid, s.half, s.rx, s.ry, s.z0, s.z1, s.over, s.cut = mid, half, rx, ry, z0, z1, over, cut
    def flat(s, u, v):
        a = radians(s.mid+s.half*u); c, h = (s.z0+s.z1)/2, (s.z1-s.z0)/2
        k = 1-s.over*max(v, 0)**2.4-.05*max(-v, 0)**2          # the top leans in over the shoulder
        return Vector((s.rx*k*cos(a), s.ry*k*sin(a), c+h*v))
    def at(s, u, v, off=0):
        e = .02; n = (s.flat(u+e, v)-s.flat(u-e, v)).cross(s.flat(u, v+e)-s.flat(u, v-e)).normalized()
        return s.flat(u, v)+n*off

def slab(c, w, h, base, top, bev=.05, cut=None, u0=0, v0=0):
    """A bevelled sheet on curve c: half sizes w, h (in u, v), from height base to top, corners cut."""
    cut = c.cut if cut is None else cut; nu, nv = (8, 6) if GAME else (20, 14)
    bm = bmesh.new(); lay = edge_layer(bm)
    def row(n): return [-1]+[-1+2*i/n for i in range(1, n)]+[1]
    def ring(shrink, off):
        g = []
        for a in row(nu):
            r = []
            for b in row(nv):
                lim = 1-cut*max(0, abs(a)-(1-cut*1.6))/(cut*1.6) if cut else 1
                r.append(bm.verts.new(c.at(u0+a*(w-shrink), v0+b*lim*(h-shrink), off)))
            g.append(r)
        return g
    lo, mid, hi = ring(0, base), ring(0, top-bev*.6), ring(bev, top)
    def quad(a, b, c_, d, e):
        f = bm.faces.new((a, b, c_, d)); f[lay] = e
    for i in range(nu):
        for j in range(nv):
            quad(hi[i][j], hi[i+1][j], hi[i+1][j+1], hi[i][j+1], 0); quad(lo[i][j+1], lo[i+1][j+1], lo[i+1][j], lo[i][j], 0)
    loop = [(i, 0) for i in range(nu)]+[(nu, j) for j in range(nv)]+[(i, nv) for i in range(nu, 0, -1)]+[(0, j) for j in range(nv, 0, -1)]
    for (a, b), (d, e) in zip(loop, loop[1:]+loop[:1]):
        quad(lo[a][b], lo[d][e], mid[d][e], mid[a][b], 0); quad(mid[a][b], mid[d][e], hi[d][e], hi[a][b], 1)
    inner = {v for g in (mid,) for i, r in enumerate(g) for j, v in enumerate(r) if 0 < i < nu and 0 < j < nv}
    bmesh.ops.delete(bm, geom=[v for v in inner if not v.link_faces], context="VERTS")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); return bm

def fuse(c, v, w, lift, thick=.105, slope=.1):
    """A piece of the bomb's fuse, lying across the plate with rounded ends."""
    n = 10 if GAME else 26; us = [-w+2*w*i/n for i in range(n+1)]
    return tube([c.at(u, v+slope*u, lift) for u in us], lambda t: thick*min(1, .55+6*min(t, 1-t)), 8 if GAME else 14, up=(0, 0, 1))

def bolt(c, u, v, off, r=.075):
    p = c.at(u, v, off); return aim(drum(r, .07, .02, 6 if GAME else 12), p, p-c.at(u, v, off-.1))

PLATES = dict(
    back=Curve(-90, 44, 1.85, 1.30, -.78, .98, .10, .34),
    left=Curve(188, 27, 2.42, 1.42, -.52, 1.06, .17, .38),
    right=Curve(-8, 27, 2.42, 1.42, -.52, 1.06, .17, .38))

def guard(r):
    r.off = Vector((0, 0, 0))
    for name, c in PLATES.items():
        big = name == "back"; mid = c.at(0, 0); r.pivot(name, mid); r.pivot("cell"+name, mid)
        r.add(name, "rubber", "#1B1D29", slab(c, .95, .95, -.10, .02, .03))
        r.add(name, "paint", IVORY, slab(c, 1, 1, .0, .085, .04))                      # the lip shows as a thin rim
        r.add(name, "paint", SHELL, slab(c, .93, .93, .05, .17, .06), edge=1.9)
        # A side-coloured panel at the foot, then the fuse in its channels.
        r.add(name, "teamcloth", "#FFFFFF", slab(c, .5 if big else .52, .13, .12, .205, .03, .2, v0=-.66))
        slope = .1 if name != "left" else -.1
        for v, w in (((.46, .62), (.02, .74)) if big else ((.24, .66),)):
            r.add(name, "paint", "#0E0F1C", tube([c.at(-w*1.06+2.12*w*i/12, v+slope*(-w*1.06+2.12*w*i/12), .165) for i in range(13)], .15, 8 if GAME else 14, flat=.4, up=(0, 0, 1)))
            r.add("cell"+name, "glow", ("#FF9E1A", "#FFC83D"), fuse(c, v, w, .19, slope=slope))
        for u in SIDES: r.add(name, "metal", GOLD, bolt(c, u*.76, -.66, .18))
        # What holds it on: a short arm back to the armour.
        for v in ((-.35, .35) if big else (.3,)):
            p = c.at(0, v, -.22); r.add(name, "rubber", "#2A2D45", aim(drum(.17, .3, .04, 10), p, p-c.at(0, v, -.4)))

def game():
    out = ART/"exports/bomb/guard"; out.mkdir(parents=True, exist_ok=True)
    br.reset(); r = Rig("guard"); guard(r); st = r.build(out/"guard.glb"); parts = []
    rb = lambda v: [round(v.x, 4), round(v.z, 4), round(-v.y, 4)]
    for o in bpy.context.scene.objects:
        if o.type != "MESH": continue
        w = [o.matrix_world @ v.co for v in o.data.vertices]
        lo = Vector([min(p[i] for p in w) for i in range(3)]); hi = Vector([max(p[i] for p in w) for i in range(3)]); s = hi-lo
        parts.append((o.name, rb((lo+hi)/2), [round(s.x, 4), round(s.z, 4), round(s.y, 4)]))
    v = lambda a: "v(" + ", ".join(f"{x:.4g}" if x else "0" for x in a) + ")"
    L = ["--!strict", "-- Generated by art/scripts/blast_guard.py: do not edit. The carrier's Blast Guard: where every part sits, from the",
         "-- UpperTorso's centre (studs, front -Z). cell<plate> is that plate's glowing fuse.", "local v = Vector3.new", "",
         "local rig: { parts: { [string]: { at: Vector3, size: Vector3 } } } = {", "\tparts = {"]
    L += [f"\t\t{n} = {{ at = {v(a)}, size = {v(s)} }}," for n, a, s in sorted(parts)]
    (ART.parent/"src/shared/GuardRig.luau").write_bytes("\r\n".join(L+["\t},", "}", "", "return rig", ""]).encode())
    print("GAME", st, len(parts))

def stills():
    import bomb_v3
    out = ART/"renders/blast_guard"; out.mkdir(parents=True, exist_ok=True)
    sc = br.reset(); r = Rig("guard"); guard(r)
    # A stand-in body in the armour's proportions, and the bomb in its arms.
    T = "#FF7138"; body = [("#252C38", (2.1, 1.1, 1.55), (0, 0, 0)), (T, (2, .4, .9), (0, .6, .2)), (T, (1.5, .4, 1), (0, -.7, .1)),
        ("#252C38", (2, 1, .4), (0, 0, -1)), (T, (.95, 1.05, 1.9), (-.52, 0, -2.1)), (T, (.95, 1.05, 1.9), (.52, 0, -2.1)), (T, (1.7, 1.7, 1.1), (0, 0, 1.6))]
    for s in SIDES: body += [(T, (1.1, 1.2, 1), (s*1.5, .15, .55)), ("#252C38", (.95, 1.5, .8), (s*1.45, 1.1, .1))]
    for col, size, at in body: r.add(None, "soft", col, box(size, at, bev=.12, seg=3))
    b = Rig("bomb"); bomb_v3.bomb(b)
    for (w, m), bms in b.parts.items():
        for bm in bms: bmesh.ops.translate(bm, vec=(0, 1.75, -.1), verts=bm.verts); r.parts[(None, m)].append(bm)
    print("STILLS", r.build(out/"t.glb")); (out/"t.glb").unlink(); bomb_v3.shade()
    m = bpy.data.materials.new("teamcloth") if not bpy.data.materials.get("teamcloth") else bpy.data.materials["teamcloth"]
    m.use_nodes = True; m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = br.hexc(T)
    bpy.ops.mesh.primitive_plane_add(size=400, location=(0, 0, -3.1)); g = bpy.data.materials.new("ground"); g.use_nodes = True
    g.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = br.hexc("#5C6AA8"); bpy.context.object.data.materials.append(g)
    br.world("#A9BBF2", "#4A4384", .7); t = Vector((0, 0, 0))
    br.area((5, 4, 7), t, 620, 4); br.area((-6, 3, 3), t, 300, 3, (.75, .8, 1)); br.area((-3, -7, 6), t, 620, 4); br.area((6, -5, 4), t, 300, 3)
    sc.render.engine = "CYCLES"; sc.cycles.samples = 24; sc.cycles.use_denoising = True; sc.view_settings.view_transform = "Standard"
    sc.render.resolution_x = sc.render.resolution_y = 560
    for name, pos in dict(back=(0, -13, 3), quarter=(8, -9, 4), side=(13, 0, 2), front=(5, 11, 3)).items():
        sc.camera = br.camera(pos, (0, .3, -.3), 34); sc.render.filepath = str(out/f"{name}.png"); bpy.ops.render.render(write_still=True)

if __name__ == "__main__": (game if GAME else stills)()
