"""Modelling kit for the v2 hammers (see hammer_v2.py). 1 unit = 1 stud, shaft along +Z, striking face +Y.
A Rig collects pieces by (pivot, material class); every piece carries its own baked colour (gradient, lighter
bevels, ambient occlusion) as corner colours, so one mesh can hold many colours."""
import sys
from math import sin, cos, pi, radians, sqrt, atan2
from collections import defaultdict
from pathlib import Path
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy, bmesh, random, os
from mathutils import Vector, Matrix, Euler
from mathutils.bvhtree import BVHTree
import brlib as br

GAME = bool(os.environ.get("HV_GAME"))   # the Roblox build: fewer segments, fewer meshes (hammer_v2_game.py)
D = float(os.environ.get("HV_DETAIL", ".62")) if GAME else 1
def seg_n(n, lo=6): return n if D == 1 or n <= 8 else max(lo, int(round(n*D/2))*2)

SIDES = (-1, 1)
TOP = 2.8
UNLIT = ("glow", "team", "lava", "planet", "plasma", "flame")
GOLD = ("#C8791C", "#FFD66B"); INK = ("#151626", "#2C3150"); IVORY = ("#E3D3C0", "#FFF8EA")

# ---------------------------------------------------------------- outline helpers
def fillet(points, r, seg=2, closed=True):
    """Round the corners of a 2D polyline. r may be a list, one per point."""
    out, n = [], len(points)
    for i, p in enumerate(points):
        rr = r[i] if isinstance(r, (list, tuple)) else r
        if rr <= 0 or (not closed and i in (0, n-1)):
            out.append(tuple(p)); continue
        p = Vector(p); a = Vector(points[i-1])-p; b = Vector(points[(i+1) % n])-p
        d = min(rr, a.length*.45, b.length*.45)
        a, b = p+a.normalized()*d, p+b.normalized()*d
        for k in range(seg+1):
            t = k/seg
            out.append(tuple(a*(1-t)**2+p*2*t*(1-t)+b*t*t))
    return out

def arc(r, a0, a1, n, c=(0, 0)):
    return [(c[0]+r*cos(radians(a0+(a1-a0)*i/n)), c[1]+r*sin(radians(a0+(a1-a0)*i/n))) for i in range(n+1)]

# ---------------------------------------------------------------- solids (bmesh)
def edge_layer(bm):
    return bm.faces.layers.int.get("edge") or bm.faces.layers.int.new("edge")

def bevel(bm, w, seg=1, edges=None):
    lay = edge_layer(bm)
    if w > 0:
        got = bmesh.ops.bevel(bm, geom=edges or bm.edges[:], offset=w, segments=seg, profile=.5, affect='EDGES', clamp_overlap=True)
        for f in got["faces"]: f[lay] = 1
    return bm

def box(size, loc=(0, 0, 0), rot=(0, 0, 0), bev=.03, seg=1):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts: v.co = Vector((v.co.x*size[0], v.co.y*size[1], v.co.z*size[2]))
    return xf(bevel(bm, min(bev, min(size)*.45), seg), loc, rot)

def xf(bm, loc=(0, 0, 0), rot=(0, 0, 0), scale=1):
    s = (scale,)*3 if isinstance(scale, (int, float)) else scale
    m = Matrix.Translation(loc) @ Euler(rot).to_matrix().to_4x4() @ Matrix.Diagonal((*s, 1))
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
    if s[0]*s[1]*s[2] < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    return bm

def mirror_x(make):
    """make(s) for s=-1, 1."""
    return [make(s) for s in SIDES]

AX = dict(z=(0, 0, 0), y=(-pi/2, 0, 0), x=(0, pi/2, 0))

def lathe(profile, n=28, axis="z", loc=(0, 0, 0), a0=0, a1=360, mod=None):
    """Revolve (r, h). mod(angle, r, h) -> r lets flutes and dents in. Open ends at r=0 close themselves."""
    n = seg_n(n, 8 if abs(a1-a0) >= 360 else 2)
    bm = bmesh.new(); edge_layer(bm); full = abs(a1-a0) >= 360; m = n if full else n+1
    cols = []
    for i in range(m):
        a = radians(a0+(a1-a0)*i/n); col = []
        for r, h in profile:
            rr = mod(a, r, h) if mod else r
            col.append(bm.verts.new((rr*cos(a), rr*sin(a), h)))
        cols.append(col)
    for i in range(n):
        p, q = cols[i], cols[(i+1) % m]
        for j in range(len(profile)-1):
            bm.faces.new((p[j], q[j], q[j+1], p[j+1]))
    if not full:
        for c in (cols[0], cols[-1]):
            if len(set(c)) > 2: bm.faces.new(c)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges[:], dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return xf(bm, loc, AX[axis])

def drum(r, depth, bev=.05, n=28, axis="z", loc=(0, 0, 0), r2=None, seg=1, inner=0):
    """Solid (or hollow with inner>0) disc with rounded rims, centred on loc."""
    h = depth/2; r2 = r if r2 is None else r2
    if inner:
        p = fillet([(r, -h), (r2, h), (inner, h), (inner, -h)], bev, seg); p.append(p[0])
    else:
        p = [(0, -h)]+fillet([(0, -h), (r, -h), (r2, h), (0, h)], [0, bev, bev, 0], seg)[1:]
    return lathe(p, n, axis, loc)

def torus(R, r, loc=(0, 0, 0), rot=(0, 0, 0), major=28, minor=6, squash=1):
    if GAME: major, minor = seg_n(major, 12), min(minor, 5 if r > .035 else 4)
    bm = br.torus(R, r, loc, rot, major, minor, squash); edge_layer(bm); return bm

def ball(half, loc=(0, 0, 0), rot=(0, 0, 0), u=16, v=10):
    half = (half,)*3 if isinstance(half, (int, float)) else half
    if GAME: u, v = (6, 4) if max(half) < .06 else (seg_n(u, 8), max(5, int(v*D+.5)))
    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=u, v_segments=v, radius=1); edge_layer(bm)
    return xf(bm, loc, rot, half)

def plate(points, width, x=0, bev=.03, seg=1):
    """Extrude a (y, z) outline across x."""
    bm = bmesh.new()
    vs = [bm.verts.new((x-width/2, p[0], p[1])) for p in points]
    f = bm.faces.new(vs)
    g = bmesh.ops.extrude_face_region(bm, geom=[f])
    bmesh.ops.translate(bm, vec=(width, 0, 0), verts=[v for v in g["geom"] if isinstance(v, bmesh.types.BMVert)])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    rim = [e for e in bm.edges if abs(e.verts[0].co.x-e.verts[1].co.x) < 1e-6]
    corners = [e for e in bm.edges if e not in rim and e.calc_face_angle(0) > .6]
    bevel(bm, min(bev, width*.45), seg, rim+corners)
    return bm

def tube(path, radius, n=8, flat=1, closed=False, up=(1, 0, 0), caps=True):
    """Sweep an ellipse along a path. radius: number or f(t). flat scales it across the `up` axis."""
    if GAME and n > 5: n = max(5, int(n*.75))
    P = [Vector(p) for p in path]; m = len(P); bm = bmesh.new(); edge_layer(bm); rings = []; up = Vector(up)
    for i, p in enumerate(P):
        d = (P[(i+1) % m]-P[i-1]) if closed else (P[min(i+1, m-1)]-P[max(i-1, 0)])
        d.normalize(); a = (up-d*up.dot(d))
        a = a.normalized() if a.length > 1e-4 else d.orthogonal().normalized()
        b = d.cross(a); r = radius(i/(m-1)) if callable(radius) else radius
        r = max(r, .002)
        rings.append([bm.verts.new(p+a*cos(2*pi*k/n)*r*flat+b*sin(2*pi*k/n)*r) for k in range(n)])
    for i in range(m if closed else m-1):
        A, B = rings[i], rings[(i+1) % m]
        for k in range(n): bm.faces.new((A[k], A[(k+1) % n], B[(k+1) % n], B[k]))
    if not closed and caps:
        bm.faces.new(rings[0]); bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm

def helix(r, z0, z1, turns, thick, phase=0, n=6, steps=14, flat=1, taper=None):
    k = max(4, int(turns*steps)); f = taper or (lambda t: 1)
    return tube([(r*f(i/k)*cos(phase+2*pi*turns*i/k), r*f(i/k)*sin(phase+2*pi*turns*i/k), z0+(z1-z0)*i/k) for i in range(k+1)],
                thick, n, flat, up=(0, 0, 1))

def displace(bm, f):
    """Move every vertex by f(co) along its normal."""
    bm.normal_update()
    d = [(v, v.normal*f(v.co)) for v in bm.verts]
    for v, o in d: v.co += o
    return bm

def blob(balls, voxel=.06, smooth=8, keep=1):
    """Melt ellipsoids (half, loc, rot) into one smooth skin."""
    bm = br.merge(*[ball(h, l, r, 24, 16) for h, l, r in balls])
    me = bpy.data.meshes.new("blob"); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new("blob", me); bpy.context.scene.collection.objects.link(ob)
    m = ob.modifiers.new("r", "REMESH"); m.mode = "VOXEL"; m.voxel_size = voxel*(1.25 if GAME else 1)
    m = ob.modifiers.new("s", "SMOOTH"); m.iterations = smooth; m.factor = .5
    if GAME: keep = min(keep, .6)
    if keep < 1:
        m = ob.modifiers.new("d", "DECIMATE"); m.ratio = keep
    dg = bpy.context.evaluated_depsgraph_get(); ev = ob.evaluated_get(dg)
    out = bmesh.new(); out.from_mesh(ev.to_mesh()); edge_layer(out); bpy.data.objects.remove(ob)
    return out

def aim(bm, loc, normal, spin=0):
    """Turn a piece modelled along +Z to face `normal` at loc."""
    q = Vector(normal).to_track_quat("Z", "Y").to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=Matrix.Translation(loc) @ q @ Matrix.Rotation(spin, 4, "Z"), verts=bm.verts); return bm

def hit(bm, origin, direction, lift=0):
    """Where a ray meets a piece: (point, normal)."""
    d = Vector(direction).normalized(); p, n, _, _ = BVHTree.FromBMesh(bm).ray_cast(Vector(origin), d)
    if p is None: raise ValueError(f"ray missed: {origin} {direction}")
    return p+n*lift, n

def sector(r0, r1, depth, a0, a1, axis="y", loc=(0, 0, 0), bev=.03, n=3):
    """A curved brick: part of a hollow drum."""
    h = depth/2; p = fillet([(r1, -h), (r1, h), (r0, h), (r0, -h)], [bev, bev, 0, 0], 1); p.append(p[0])
    return lathe(p, n, axis, loc, a0, a1)

def star(points, r0, r1, depth, loc=(0, 0, 0), axis="y", turn=90):
    """Faceted star: ridged on both faces."""
    bm = bmesh.new(); edge_layer(bm); m = points*2
    ring = [bm.verts.new(((r0 if i % 2 == 0 else r1)*cos(radians(turn)+pi*i/points), (r0 if i % 2 == 0 else r1)*sin(radians(turn)+pi*i/points), 0)) for i in range(m)]
    for h in (depth/2, -depth/2):
        c = bm.verts.new((0, 0, h))
        for i in range(m): bm.faces.new((c, ring[i], ring[(i+1) % m]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); return xf(bm, loc, AX[axis] if axis != "y" else (pi/2, 0, 0))

# ---------------------------------------------------------------- shared hammer parts
def collar(r, col, z=0, rad=.3, trim=GOLD):
    r.add(None, "metal", col, lathe(fillet([(0, z-.42), (.2, z-.42), (.24, z-.2), (rad, z-.08), (rad, z+.1), (0, z+.1)], [0, .03, .06, .05, .05, 0], 2), 24))
    r.add(None, "metal", trim, torus(rad, .045, (0, 0, z), major=24), torus(.235, .035, (0, 0, z-.3), major=22))

def strike(r, y, rad, z=0, body=INK, trim=GOLD, where=None, depth=.34, n=32, team=True, x=0):
    """Striking face on +Y: body, trim, rubber bumper and team ring."""
    r.add(where, "paint", body, drum(rad*.93, depth, .05, n, "y", (x, y-depth*.5, z)))
    r.add(where, "metal", trim, torus(rad*.94, .05, (x, y-depth*.82, z), AX["y"], n, 6))
    r.add(where, "rubber", "#1B1D29", drum(rad, depth*.5, .06, n, "y", (x, y-depth*.18, z), inner=rad*.62))
    if team: r.add(where, "team", "#FFFFFF", drum(rad*.8, .06, .02, n, "y", (x, y+.075, z), inner=rad*.66))

def grip(r, col, z0=.5, z1=2.68, rad=.2, ribs=9, trim=GOLD, tilt=0):
    """Wrapped grip between two trim rings (shaft frame), as one ribbed lathe."""
    p = [(0, z0)]; h = (z1-z0)/ribs
    for i in range(ribs):
        z = z0+i*h; p += [(rad*.84, z+h*.02), (rad*1.06, z+h*.25), (rad*1.1, z+h*.55), (rad*1.02, z+h*.86)]
    r.add(None, "leather", col, lathe(p+[(rad*.84, z1), (0, z1)], 16))
    if trim: r.add(None, "metal", trim, *[lathe(fillet([(.1, z-.07), (.24, z-.07), (.28, z), (.24, z+.07), (.1, z+.07)], .03, 1), 22) for z in (z0, z1)])

# ---------------------------------------------------------------- colour
def rgb(h): return Vector(br.hexc(h)[:3])

def painter(col, bm):
    """'#hex', ('#low', '#high'[, axis]) across the piece, or f(co) -> Vector."""
    if callable(col): return col
    if isinstance(col, str):
        c = rgb(col); return lambda p: c
    a, b = rgb(col[0]), rgb(col[1]); i = "xyz".index(col[2] if len(col) > 2 else "z")
    lo = min(v.co[i] for v in bm.verts); hi = max(v.co[i] for v in bm.verts)
    def f(p):
        t = (p[i]-lo)/max(hi-lo, 1e-6); t = t*t*(3-2*t); return a.lerp(b, t)
    return f

class Rig:
    def __init__(self, key):
        self.key = key; self.parts = defaultdict(list); self.piv = {}; self.off = Vector((0, 0, TOP))
        random.seed(key)
    def shaft(self): self.off = Vector((0, 0, -TOP)); return self
    def head(self): self.off = Vector((0, 0, TOP)); return self
    def pivot(self, name, loc=(0, 0, 0), parent=None, rot=(0, 0, 0)):
        self.piv[name] = (Vector(loc)+self.off, parent, rot); return name
    def add(self, where, mat, col, *bms, edge=1.35):
        """Paint pieces and file them under a pivot (None = fixed) and a material class."""
        if GAME:   # one lit mesh per pivot; the look comes from the baked corner colours
            moving = where is not None; where = where or ("shaft" if self.off.z < 0 else "head")
            if mat in ("soft", "leather", "rubber", "paper"): mat = "paint"
            if mat == "planet": mat, col = "paint", (lambda p: rgb("#FF9A3C").lerp(rgb("#FFE3A0"), .5+.5*sin(p.z*21+sin(p.y*6))))
            if moving and mat == "metal" and where != "crown": mat = "paint"
            if moving and mat == "glow" and not where.startswith(("bolt", "star")): mat = "paint"
        for bm in bms:
            lay = edge_layer(bm); f = painter(col, bm)
            c = bm.loops.layers.float_color.new("Col")
            for face in bm.faces:
                k = edge if face[lay] else 1
                for l in face.loops:
                    v = f(l.vert.co); l[c] = (min(v.x*k+(k-1)*.03, 1), min(v.y*k+(k-1)*.03, 1), min(v.z*k+(k-1)*.03, 1), 1)
            bmesh.ops.translate(bm, vec=self.off, verts=bm.verts)
            self.parts[(where, mat)].append(bm)

    def hit(self, bm, origin, direction, lift=0):
        """hit() on a piece already filed with add(), in the current shaft/head frame."""
        p, n = hit(bm, Vector(origin)+self.off, direction, lift); return p-self.off, n

    def bake_ao(self, rays=20, reach=1.1):
        verts, polys = [], []
        for (w, m), bms in self.parts.items():
            for bm in bms:
                n = len(verts); bm.verts.index_update()
                verts += [v.co.copy() for v in bm.verts]
                polys += [[v.index+n for v in f.verts] for f in bm.faces]
        tree = BVHTree.FromPolygons(verts, polys)
        dirs = []
        for i in range(rays):   # cosine-weighted hemisphere
            u = (i+.5)/rays; a = i*2.399963; r = sqrt(u); dirs.append((r*cos(a), r*sin(a), sqrt(1-u)))
        for (w, m), bms in self.parts.items():
            if m in UNLIT: continue
            for bm in bms:
                c = bm.loops.layers.float_color["Col"]; cache = {}; bm.normal_update()
                for f in bm.faces:
                    mid = f.calc_center_median(); fn = f.normal
                    for l in f.loops:
                        v = l.vert; n = Vector()
                        for g in v.link_faces:
                            if g.normal.dot(fn) > .8: n += g.normal
                        n = n.normalized() if n.length > .1 else fn
                        key = (v.index, round(n.x, 1), round(n.y, 1), round(n.z, 1))
                        if key not in cache:
                            o = v.co*.94+mid*.06+n*.012; t = n.orthogonal().normalized(); b = n.cross(t); s = 0
                            for x, y, z in dirs:
                                h = tree.ray_cast(o, t*x+b*y+n*z, reach)
                                s += 1 if h[0] is None else min(1, h[3]/reach)*.8
                            cache[key] = s/rays
                        a = .3+.7*min(1, cache[key]*1.12); k = l[c]
                        # Shade toward a cool deep tone instead of black.
                        l[c] = (k[0]*a**1.15, k[1]*a**1.1, k[2]*a**.95, 1)
        if GAME:   # Roblox shows corner colours as they are, so store display values
            enc = lambda x: 12.92*x if x <= .0031308 else 1.055*max(x, 0)**(1/2.4)-.055
            for bms in self.parts.values():
                for bm in bms:
                    c = bm.loops.layers.float_color["Col"]
                    for f in bm.faces:
                        for l in f.loops: k = l[c]; l[c] = (enc(k[0]), enc(k[1]), enc(k[2]), 1)

    def build(self, out):
        self.bake_ao(); root = bpy.data.objects.new(self.key, None); col = bpy.context.scene.collection
        col.objects.link(root); obs = {}
        for n, (loc, parent, rot) in self.piv.items():
            e = bpy.data.objects.new("P_"+n, None); col.objects.link(e); obs[n] = e
            e.parent = obs[parent] if parent else root
            e.location = loc-(self.piv[parent][0] if parent else Vector())
        tris = 0; meshes = 0
        for (w, m), bms in self.parts.items():
            bm = br.merge(*bms); bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
            name = f"{w or 'fixed'}_{m}"; mt = bpy.data.materials.get(m) or bpy.data.materials.new(m)
            ob = br.finish(bm, name, mt, col, pivot=self.piv[w][0] if w in self.piv else (0, 0, 0), sharp_deg=38, weld=False, recalc=False)   # split facets would each guess a side
            w = w if w in self.piv else None
            ob.parent = obs[w] if w else root
            if w: ob.location = (0, 0, 0)
            ob.data.color_attributes.active_color = ob.data.color_attributes["Col"]
            ob.data.color_attributes.render_color_index = 0
            if m != "soft": 
                k = ob.modifiers.new("wn", "WEIGHTED_NORMAL"); k.keep_sharp = True
            ob.data.calc_loop_triangles(); tris += len(ob.data.loop_triangles); meshes += 1
        bpy.ops.export_scene.gltf(filepath=str(out), export_format="GLB", export_apply=True, export_yup=True,
            export_texcoords=False, export_vertex_color="ACTIVE", export_materials="EXPORT", export_animations=False)
        vs = [v for bms in [] for v in bms]
        lo = [1e9]*3; hi = [-1e9]*3
        bpy.context.view_layer.update()
        for o in bpy.context.scene.objects:
            if o.type == "MESH":
                for v in o.data.vertices:
                    p = o.matrix_world @ v.co
                    for i in range(3): lo[i] = min(lo[i], p[i]); hi[i] = max(hi[i], p[i])
        return dict(tris=tris, meshes=meshes, lo=[round(x, 2) for x in lo], hi=[round(x, 2) for x in hi])
