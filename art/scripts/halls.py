"""The indoor halls (evening sprint 2026-12-12, part 1): a closed hall around each venue -- the Rect pitch
(Foundry), the Plus pitch, the lobby and the practice room. Clad walls with steel columns and a neon band
in each wall's accent colour, an arched roof on lattice trusses, purlins, and a lamp rig hung over the
venue. Everything sits outside the play space (walls beyond the venue's art) and above it (eaves at
Config.Halls height; the pitches' invisible ceiling is at 92). Display only: src/server/Hall.luau adds
the collision (walls, roof, apron floor) and the lights at the "Lamp" parts.

Axes: Blender X = Roblox X, Blender Y = Roblox -Z, Blender Z = Roblox Y. Each hall is built about its
venue origin. Export: one FBX per hall (art/exports/halls/BR_Hall_<Name>.fbx), meshes merged per look
and named "<Hall>_<piece>__<look>" (src/server/ArtAssets.luau restores colour and material from the
look); each lamp lens is its own object named "Hall<Name>Lamp<i>__glow_white" so the game can light it.
Usage: blender -b -P art/scripts/halls.py [-- render]"""
import sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
from brlib import *

T = 4.0  # wall thickness
SPACING = 24.0  # columns / trusses

# name: half X, half Z (Roblox), eave height, arch rise, accents (-X, +X, -Z, +Z walls), rig (height, half X, half Z), lamps per side (x, z)
HALLS = {
    "Rect": dict(hx=114, hz=100, H=96, rise=22, accents=("orange", "blue", "gold", "gold"), rig=(70, 62, 50), lamps=(4, 3)),
    "Plus": dict(hx=98, hz=98, H=96, rise=20, accents=("orange", "blue", "green", "violet"), rig=(70, 40, 40), lamps=(3, 3)),
    "Lobby": dict(hx=52, hz=42, H=40, rise=10, accents=("violet", "gold", "orange", "blue"), rig=(34, 36, 27), lamps=(3, 2)),
    "Practice": dict(hx=72, hz=48, H=40, rise=10, accents=("violet", "violet", "violet", "violet"), rig=(34, 50, 28), lamps=(4, 2)),
}


def mats(M):
    M["concrete"] = mat("BR_HallConcrete", "#3A404E", 0.0, 0.85)
    M["panel"] = mat("BR_HallPanel", "#4A5262", 0.3, 0.5)
    M["roof"] = mat("BR_HallRoof", "#232937", 0.4, 0.6)
    return M


def beam(p0, p1, w, h):
    """A box from p0 to p1 (Blender coords), w wide (horizontal, across) and h tall (up)."""
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    L = d.length
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= w; v.co.y *= L; v.co.z *= h
    fwd = d.normalized()
    side = fwd.cross(Vector((0, 0, 1)))
    if side.length < 1e-6:
        side = Vector((1, 0, 0))
    side.normalize()
    up = side.cross(fwd).normalized()
    R = Matrix((side, fwd, up)).transposed().to_4x4()
    bmesh.ops.transform(bm, matrix=Matrix.Translation((p0 + p1) / 2) @ R, verts=bm.verts)
    return bm


def slab(verts2d, axis_pt, normal, depth):
    """Extrude a planar polygon (list of 3D points) by `depth` along `normal`."""
    bm = bmesh.new()
    vs = [bm.verts.new(Vector(p)) for p in verts2d]
    f = bm.faces.new(vs)
    r = bmesh.ops.extrude_face_region(bm, geom=[f])
    moved = [e for e in r["geom"] if isinstance(e, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, vec=Vector(normal) * depth, verts=moved)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def build_hall(name, cfg, M, C):
    hx, hy, H, rise = cfg["hx"], cfg["hz"], cfg["H"], cfg["rise"]
    looks = {}  # look -> [bmesh]

    def add(look, bm):
        looks.setdefault(look, []).append(bm)

    # Long axis: the trusses span the short one.
    span_y = hy <= hx  # trusses run along Y (across the short side) and are spaced along X
    long_h, short_h = (hx, hy) if span_y else (hy, hx)

    def P(a, s, z):
        """A point from (along the long axis, across the short axis, height)."""
        return (a, s, z) if span_y else (s, a, z)

    def arch(s):
        return H + rise * (1 - (s / short_h) ** 2)

    band_z = round(H * 0.32, 1)
    # ---- walls: outer slab, lower cladding panels, neon band and skirt, upper ribs
    walls = [  # (outward normal, inner offset, half length along the wall, accent)
        (Vector((-1, 0, 0)), hx, hy, cfg["accents"][0]),
        (Vector((1, 0, 0)), hx, hy, cfg["accents"][1]),
        (Vector((0, 1, 0)), hy, hx, cfg["accents"][2]),  # Roblox -Z
        (Vector((0, -1, 0)), hy, hx, cfg["accents"][3]),  # Roblox +Z
    ]
    for n, d, half, accent in walls:
        along = Vector((abs(n.y), abs(n.x), 0))
        face = n * d  # inner face centre at floor level
        long_wall = abs(n.x) < 0.5 if span_y else abs(n.y) < 0.5
        wall_top = H
        size = along * (2 * half + 2 * T) + Vector((0, 0, wall_top + 2)) + Vector((abs(n.x), abs(n.y), 0)) * T
        add("concrete", box(tuple(size), loc=tuple(face + n * (T / 2) + Vector((0, 0, wall_top / 2 - 1)))))
        # gable: fill above the end walls up to the arch
        if not long_wall:
            pts = []
            steps = 16
            for i in range(steps + 1):
                s = -short_h - T + (2 * short_h + 2 * T) * i / steps
                sc = max(-short_h, min(short_h, s))
                pts.append(face + n * 0.0 + along * s + Vector((0, 0, arch(sc) + T)))
            pts.append(face + along * (short_h + T) + Vector((0, 0, H - 0.5)))
            pts.append(face + along * (-short_h - T) + Vector((0, 0, H - 0.5)))
            pts = [pts[-1]] + pts[:-1]
            add("concrete", slab([tuple(p) for p in pts], None, tuple(n), T))
        # columns along the wall (I-beams), every SPACING
        nb = max(1, round(2 * half / SPACING))
        for i in range(nb + 1):
            t = -half + 2 * half * i / nb
            base = face + along * t
            add("steel", box(tuple(along * 3.2 + Vector((0, 0, wall_top)) + Vector((abs(n.x), abs(n.y), 0)) * 0.6), loc=tuple(base - n * 2.7 + Vector((0, 0, wall_top / 2)))))
            add("steel", box(tuple(along * 0.7 + Vector((0, 0, wall_top)) + Vector((abs(n.x), abs(n.y), 0)) * 2.4), loc=tuple(base - n * 1.2 + Vector((0, 0, wall_top / 2)))))
            add("dark", box(tuple(along * 4.4 + Vector((0, 0, 2.4)) + Vector((abs(n.x), abs(n.y), 0)) * 3.6), loc=tuple(base - n * 1.8 + Vector((0, 0, 1.2))), bevel=0.3))
        # cladding panels between columns: two rows below the band, panel seams as gaps
        for i in range(nb):
            t0 = -half + 2 * half * i / nb
            t1 = -half + 2 * half * (i + 1) / nb
            w = (t1 - t0) - 4.0
            mid = (t0 + t1) / 2
            for z0, z1 in ((0.6, band_z * 0.5 - 0.3), (band_z * 0.5 + 0.3, band_z - 1.2)):
                add("panel", box(tuple(along * w + Vector((0, 0, z1 - z0)) + Vector((abs(n.x), abs(n.y), 0)) * 0.6),
                                 loc=tuple(face + along * mid - n * -0.0 - n * 0.3 + Vector((0, 0, (z0 + z1) / 2)))))
            # upper ribs
            k = max(1, round((t1 - t0) / 6))
            for j in range(1, k):
                tt = t0 + (t1 - t0) * j / k
                add("dark", box(tuple(along * 0.8 + Vector((0, 0, wall_top - band_z - 2)) + Vector((abs(n.x), abs(n.y), 0)) * 0.8),
                                loc=tuple(face + along * tt - n * 0.4 + Vector((0, 0, band_z + 1 + (wall_top - band_z - 2) / 2)))))
        glow = "glow_" + accent
        add(glow, box(tuple(along * (2 * half) + Vector((0, 0, 1.4)) + Vector((abs(n.x), abs(n.y), 0)) * 0.5), loc=tuple(face - n * 0.25 + Vector((0, 0, band_z)))))
        add(glow, box(tuple(along * (2 * half) + Vector((0, 0, 0.35)) + Vector((abs(n.x), abs(n.y), 0)) * 0.3), loc=tuple(face - n * 0.15 + Vector((0, 0, 0.5)))))
        # a cornice where the wall meets the roof
        add("dark", box(tuple(along * (2 * half) + Vector((0, 0, 1.6)) + Vector((abs(n.x), abs(n.y), 0)) * 2.0), loc=tuple(face - n * 1.0 + Vector((0, 0, wall_top - 0.8)))))

    # ---- arched roof skin: strips across the short span, running the full long length
    steps = 18
    for i in range(steps):
        s0 = -short_h - T + (2 * short_h + 2 * T) * i / steps
        s1 = -short_h - T + (2 * short_h + 2 * T) * (i + 1) / steps
        z0 = arch(max(-short_h, min(short_h, s0))) + T / 2
        z1 = arch(max(-short_h, min(short_h, s1))) + T / 2
        a0, a1 = P(0, s0, z0), P(0, s1, z1)
        bm = beam(a0, a1, 2 * long_h + 2 * T, T)
        add("roof", bm)

    # ---- lattice trusses at every column of the long walls, plus purlins
    nb = max(2, round(2 * long_h / SPACING))
    seg = 14
    for i in range(1, nb):
        a = -long_h + 2 * long_h * i / nb
        top = []
        bot = []
        for j in range(seg + 1):
            s = -short_h + 2 * short_h * j / seg
            top.append(P(a, s, arch(s) - 0.9))
            bot.append(P(a, s * 0.97, arch(s) - 0.9 - (5.5 if abs(s) < short_h * 0.98 else 2.0) - 1.5 * (1 - abs(s) / short_h)))
        for j in range(seg):
            add("steel", beam(top[j], top[j + 1], 1.4, 1.4))
            add("steel", beam(bot[j], bot[j + 1], 1.2, 1.2))
            # Warren web: diagonals alternate direction
            if j % 2 == 0:
                add("dark", beam(top[j], bot[j + 1], 0.6, 0.6))
            else:
                add("dark", beam(bot[j], top[j + 1], 0.6, 0.6))
    for f in (-0.75, -0.45, -0.15, 0.15, 0.45, 0.75):
        s = f * short_h
        add("dark", beam(P(-long_h, s, arch(s) - 0.3), P(long_h, s, arch(s) - 0.3), 1.0, 1.0))
    # LED strips along the roof between the purlins
    for f in (-0.3, 0.3):
        s = f * short_h
        add("glow_white", beam(P(-long_h, s, arch(s) - 0.05), P(long_h, s, arch(s) - 0.05), 0.8, 0.3))

    # ---- lamp rig: a rectangular box-truss frame hung from the roof, lamps under it
    rz, rx, ry = cfg["rig"]
    corners = [(-rx, -ry), (rx, -ry), (rx, ry), (-rx, ry)]
    for k in range(4):
        (x0, y0), (x1, y1) = corners[k], corners[(k + 1) % 4]
        for dz in (0.0, 2.2):
            add("dark", beam((x0, y0, rz + dz), (x1, y1, rz + dz), 1.0, 1.0))
        L = math.hypot(x1 - x0, y1 - y0)
        m = max(2, int(L / 4))
        for j in range(m + 1):
            px, py = x0 + (x1 - x0) * j / m, y0 + (y1 - y0) * j / m
            add("steel", beam((px, py, rz), (px, py, rz + 2.2), 0.4, 0.4))
        # hangers up to the roof
        for f in (0.15, 0.85):
            px, py = x0 + (x1 - x0) * f, y0 + (y1 - y0) * f
            s = py if span_y else px
            add("steel", beam((px, py, rz + 2.2), (px, py, arch(s) - 1), 0.25, 0.25))
    lamps = []
    nx, ny = cfg["lamps"]

    def lamp(px, py, idx):
        add("dark", box((3.0, 3.0, 1.8), loc=(px, py, rz - 1.2), bevel=0.25))
        add("steel", box((0.5, 0.5, 1.0), loc=(px, py, rz - 0.1)))
        ob = finish(box((2.4, 2.4, 0.3), loc=(px, py, rz - 2.2)), f"Hall{name}Lamp{idx}__glow_white", M["glow_white"], C, pivot=(px, py, rz - 2.2))
        lamps.append(ob)

    idx = 1
    for j in range(nx):
        px = -rx + 2 * rx * (j + 0.5) / nx
        for py in (-ry, ry):
            lamp(px, py, idx); idx += 1
    for j in range(ny):
        py = -ry + 2 * ry * (j + 0.5) / ny
        for px in (-rx, rx):
            lamp(px, py, idx); idx += 1

    objs = []
    for look, bms in looks.items():
        objs.append(finish(merge(*bms), f"Hall{name}_{look}__{look}", M[look] if look in M else M["steel"], C))
    return objs + lamps


def run(render_preview=False):
    reset(); M = mats(lib())
    out = os.path.join(ROOT, "exports", "halls")
    for name, cfg in HALLS.items():
        C = coll("Hall_" + name)
        objs = build_hall(name, cfg, M, C)
        tris = stats(objs)
        lo = Vector((1e9,) * 3); hi = Vector((-1e9,) * 3)
        for o in objs:
            for v in o.data.vertices:
                w = o.matrix_world @ v.co
                lo = Vector(map(min, lo, w)); hi = Vector(map(max, hi, w))
        c = (lo + hi) / 2; sz = hi - lo
        print(f"BOUNDS {name}: size=Vector3.new({sz.x:.3f}, {sz.z:.3f}, {sz.y:.3f}) centre=Vector3.new({c.x:.3f}, {c.z:.3f}, {-c.y:.3f}) objects={len(objs)} tris={tris}")
        export_fbx(os.path.join(out, f"BR_Hall_{name}.fbx"), objs)
        if name != "Rect":
            for o in objs:
                o.hide_render = True
    save(os.path.join(ROOT, "blender", "halls.blend"))
    if render_preview:
        world("#05060A", "#05060A", 0.2)
        for k in range(3):
            area((0, 0, 60 + k), (0, 0, 0), 60000, 120, name=f"Fill{k}")
        cam = camera((-95, 80, 22), (40, -30, 60), fov_deg=70)
        render(os.path.join(ROOT, "renders", "halls", "rect_inside.png"), cam, samples=24)
        cam2 = camera((0, 0, 30), (0, 60, 85), fov_deg=80, name="Up")
        render(os.path.join(ROOT, "renders", "halls", "rect_up.png"), cam2, samples=24)


if __name__ == "__main__":
    run("render" in sys.argv)
