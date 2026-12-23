"""Stops flush faces from flickering (z-fighting). Two faces of different looks on the same plane, facing the same way,
swap places on screen as the camera moves. `separate` lifts one LIFT studs off the other: the one already a hair in
front, or the smaller one when they are level.
br.export_fbx(..., flush=True) runs it on what it exports. As a script it repairs FBX files that are already there,
together when they stand in the same place:
  blender -b -P art/scripts/unfight.py -- check|fix <group> ...      (groups: see GROUPS)
`fix` rewrites the files that needed it and prints their bounds for Config.Art. Upload those again afterwards."""
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

LIFT = .03    # studs: enough for a phone's depth buffer across a hall
FLUSH = .016  # closer than this flickers
LEVEL = .002  # no telling which one was meant to be in front
SPECK = .002  # square studs

GROUPS = {  # FBX files (under art/exports) that stand together; the hall's inner half sizes and the highest a player's camera gets
    "lobby": (("lobby/BR_LobbyV4", "halls/BR_Hall_LobbyV4"), (68, 48, 38)),
    "practice": (("lobby/BR_Lobby_Training", "halls/BR_Hall_Practice"), (72, 48, 38)),
    "rect": (("foundry/BR_Foundry_Decor_Floor", "foundry/BR_Foundry_Decor_Walls", "foundry/BR_Foundry_Decor_Machinery",
              "foundry/BR_Foundry_Landmark_CrucibleCore", "halls/BR_Hall_Rect"), (114, 100, 92)),
    "recthall": (("halls/BR_Hall_Rect",), (114, 100, 92)),
    "plus": (("halls/BR_Hall_Plus",), (98, 98, 92)),
    "presses": (("presses/BR_Presses_Beds", "presses/BR_Presses_Gantry", "presses/BR_Presses_Floor", "presses/BR_Presses_Surround"), (114, 100, 92)),
    "featured": (("featured/BR_FeaturedCodex",), None),
    "goal": (("goal/BR_Goal_orange",), None),
}
WIDTH = {"lobby/BR_Lobby_Training": 131.625, "presses/BR_Presses_Beds": 96, "presses/BR_Presses_Gantry": 72,  # studs along
         "presses/BR_Presses_Floor": 141.468, "presses/BR_Presses_Surround": 186}                             # X: some were exported small


def look(o):
    """What it looks like in game: the part name's ending. Same look: no flicker to see."""
    return o.name.split("__")[-1].split(".")[0]


class Facet:
    """Connected faces of one mesh on one plane."""
    __slots__ = ("o", "verts", "tris", "n", "d", "area", "lo", "hi")

    def update(self):
        co = [self.o.data.vertices[i].co for i in self.verts]
        self.d = sum(self.n.dot(c) for c in co) / len(co)
        self.lo, self.hi = [Vector([f(c[k] for c in co) for k in range(3)]) for f in (min, max)]


def facets(o):
    me = o.data
    me.calc_loop_triangles()
    polys = me.polygons
    parent = list(range(len(polys)))

    def root(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i
    at = {}
    for p in polys:
        for v in p.vertices:
            for q in at.get(v, ()):
                if root(q) != root(p.index) and p.normal.dot(polys[q].normal) > .99999:
                    parent[root(p.index)] = root(q)
            at.setdefault(v, []).append(p.index)
    out = {}
    for p in polys:
        if p.area < 1e-6:
            continue
        f = out.get(root(p.index))
        if not f:
            f = out[root(p.index)] = Facet()
            f.o, f.verts, f.tris, f.n, f.area = o, set(), [], Vector((0, 0, 0)), 0
        f.verts.update(p.vertices)
        f.n += p.normal * p.area
        f.area += p.area
    for t in me.loop_triangles:
        f = out.get(root(t.polygon_index))
        if f and t.area > 1e-6:
            f.tris.append(tuple(t.vertices))
    for f in out.values():
        f.n.normalize()
        f.update()
    return list(out.values())


def overlap(a, b):
    """The shared area of two flush facets, and points spread over it."""
    n = a.n
    u = n.orthogonal().normalized()
    w = n.cross(u)

    def flat(f):
        co = f.o.data.vertices
        for t in f.tris:
            p = [(co[i].co.dot(u), co[i].co.dot(w)) for i in t]
            if (p[1][0] - p[0][0]) * (p[2][1] - p[0][1]) - (p[1][1] - p[0][1]) * (p[2][0] - p[0][0]) < 0:
                p.reverse()
            yield p, min(q[0] for q in p), max(q[0] for q in p), min(q[1] for q in p), max(q[1] for q in p)
    total, spots = 0, []
    B = list(flat(b))
    for pa, ax0, ax1, ay0, ay1 in flat(a):
        for pb, bx0, bx1, by0, by1 in B:
            if ax1 <= bx0 or bx1 <= ax0 or ay1 <= by0 or by1 <= ay0:
                continue
            poly = pb
            for i in range(3):
                (px, py), (qx, qy) = pa[i], pa[(i + 1) % 3]
                ex, ey, new = qx - px, qy - py, []
                for (sx, sy), (tx, ty) in zip(poly, poly[1:] + poly[:1]):
                    ds, dt = ex * (sy - py) - ey * (sx - px), ex * (ty - py) - ey * (tx - px)
                    if ds >= 0:
                        new.append((sx, sy))
                    if (ds >= 0) != (dt >= 0):
                        k = ds / (ds - dt)
                        new.append((sx + (tx - sx) * k, sy + (ty - sy) * k))
                poly = new
                if len(poly) < 3:
                    break
            if len(poly) < 3:
                continue
            area = abs(sum(s[0] * t[1] - t[0] * s[1] for s, t in zip(poly, poly[1:] + poly[:1]))) / 2
            total += area
            x, y = sum(p[0] for p in poly) / len(poly), sum(p[1] for p in poly) / len(poly)
            spots.append((area, u * x + w * y + n * a.d))
            for px, py in poly:  # and most of the way to each corner
                spots.append((area / 2, u * (x + (px - x) * .8) + w * (y + (py - y) * .8) + n * a.d))
    spots.sort(key=lambda q: -q[0])
    return total, [q[1] for q in spots[:60]]


def pairs(every):
    """Flush facets of different looks: (area, points, the one behind, the one in front)."""
    planes = {}
    for f in every:
        key = tuple(round(c * 40) for c in f.n)
        planes.setdefault((key, math.floor(f.d / .25)), []).append(f)
    for (key, d), here in planes.items():
        near = here + [f for f in planes.get((key, d + 1), ()) if f.d - (d + 1) * .25 < FLUSH]
        near.sort(key=lambda f: f.lo.x)
        mine = set(map(id, here))
        for i, a in enumerate(near):
            for b in near[i + 1:]:
                if b.lo.x > a.hi.x + FLUSH:
                    break
                if abs(a.d - b.d) >= FLUSH or look(a.o) == look(b.o) or a.n.dot(b.n) < .9999 or not (id(a) in mine or id(b) in mine):
                    continue
                if any(a.lo[k] > b.hi[k] + .02 or b.lo[k] > a.hi[k] + .02 for k in (1, 2)):
                    continue
                area, at = overlap(a, b)
                if area > SPECK:
                    if abs(a.d - b.d) > LEVEL:
                        back, front = (a, b) if a.d < b.d else (b, a)
                    else:
                        back, front = (a, b) if (a.area, a.o.name) > (b.area, b.o.name) else (b, a)
                    yield area, at, back, front


GOLDEN = math.pi * (3 - math.sqrt(5))
DOME = [Vector((math.cos(i * GOLDEN) * math.sqrt(1 - z * z), math.sin(i * GOLDEN) * math.sqrt(1 - z * z), z)) for i, z in enumerate([(k + .5) / 48 for k in range(48)])]


def seer(objs, room=None):
    """A test: can this spot be seen by someone in the room? Not when it is sealed in, on the floor or outside."""
    co, faces = [], []
    for o in objs:
        k = len(co)
        co += [v.co.copy() for v in o.data.vertices]
        faces += [[k + i for i in p.vertices] for p in o.data.polygons]
    tree = BVHTree.FromPolygons(co, faces)

    def seen(at, n):
        if n.z < -.9 and at.z < .06:
            return False
        if room and any(abs(at[k]) > room[k] - .3 and at[k] * n[k] > 0 and abs(n[k]) > .5 or abs(at[k]) > room[k] + .1 for k in (0, 1)):
            return False  # on the hall's wall and facing it
        turn = Vector((0, 0, 1)).rotation_difference(n)
        for ray in DOME:
            way = turn @ ray
            _, face, _, far = tree.ray_cast(at + n * (LIFT * 2), way)
            if room and at.z + way.z * 2 > room[2]:
                continue
            if face is None:
                end = at + way * 3
                if end.z > 0 and not (room and (abs(end.x) > room[0] or abs(end.y) > room[1])):
                    return True
            elif face.dot(way) < 0 and far > 2.5:
                return True
        return False
    return seen


def separate(objs, room=None, tell=False):
    """Lift what is flush and can be seen. The objects' transforms must be applied. Returns how many spots it found, how
    many are left and the objects it changed."""
    every = [f for o in objs for f in facets(o)]
    seen = seer(objs, room)
    known, first, changed = {}, None, set()
    for turn in range(20):
        found, lifted = [], {}
        for area, spots, back, front in pairs(every):
            key = frozenset((id(back), id(front)))
            if key not in known:
                known[key] = next((at for at in spots if seen(at, front.n)), None)
            if known[key]:
                found.append((area, known[key], back, front))
        if first is None:
            first = found
            if tell:
                for area, at, back, front in sorted(found, key=lambda f: -f[0]):
                    n = front.n
                    print("  %.2f sq at Roblox %.1f %.1f %.1f facing %.0f %.0f %.0f: %s over %s" % (
                        area, at.x, at.z, -at.y, n.x, n.z, -n.y, front.o.name, back.o.name))
        if not found or tell == "only":
            break
        for _, _, back, front in found:
            lifted[id(front)] = front, max(lifted.get(id(front), (0, 0))[1], back.d + LIFT - front.d)
        for front, by in lifted.values():
            changed.add(front.o)
            for i in front.verts:
                front.o.data.vertices[i].co += front.n * by
        for f in every:
            f.update()
    return len(first), len(found), changed


def main(mode, names):
    sys.path.insert(0, os.path.dirname(__file__))
    import brlib as br
    for name in names:
        files, room = GROUPS[name]
        bpy.ops.wm.read_factory_settings(use_empty=True)
        sets, every = {}, []
        for path in files:
            before = set(bpy.data.objects)
            bpy.ops.import_scene.fbx(filepath=os.path.join(br.ROOT, "exports", path + ".fbx"))
            new = [o for o in bpy.data.objects if o not in before]
            meshes = [o for o in new if o.type == "MESH"]
            for o in meshes:
                if o.data.users > 1:
                    o.data = o.data.copy()
                o.data.transform(o.matrix_world)
                if o.matrix_world.determinant() < 0:
                    o.data.flip_normals()
                o["parent"] = o.parent.name if o.parent else ""
            xs = [v.co.x for o in meshes for v in o.data.vertices]
            size = WIDTH.get(path, 0) / (max(xs) - min(xs))
            for o in meshes:
                if size > 1.01:
                    o.data.transform(Matrix.Scale(size, 4))
                o.parent = None
                o.matrix_world.identity()
            sets[path] = meshes
            every += meshes
            others = [o.name for o in new if o.type != "MESH"]
            if others:
                print("  not meshes in", path, others)
        bpy.context.view_layer.update()
        found, left, changed = separate(every, room, "only" if mode == "check" else True)
        print("GROUP %s: %d flush spots in view%s" % (name, found, "" if mode == "check" else ", %d left" % left), flush=True)
        for path, meshes in sets.items():
            pts = [v.co for o in meshes for v in o.data.vertices]
            lo, hi = [[f(a) for a in zip(*pts)] for f in (min, max)]
            print("  %s: %d meshes, %d tris, size %.3f, %.3f, %.3f centre %.4f, %.4f, %.4f" % (
                path, len(meshes), sum(len(p.vertices) - 2 for o in meshes for p in o.data.polygons),
                hi[0] - lo[0], hi[2] - lo[2], hi[1] - lo[1], (hi[0] + lo[0]) / 2, (hi[2] + lo[2]) / 2, -(hi[1] + lo[1]) / 2), flush=True)
            if mode == "fix" and changed & set(meshes):
                br.export_fbx(os.path.join(br.ROOT, "exports", path + ".fbx"), meshes)
                print("  written:", path, flush=True)


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:]
    main(args[0], args[1:] or list(GROUPS))
