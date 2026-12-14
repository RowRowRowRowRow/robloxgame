"""The Bomb (v2): unstable energy core in a closed, riveted containment shell. 1 unit = 1 stud. Overall diameter 2.6 (Config.Bomb art scale).
Parts: Core (emissive, shows through the panel seams), ShellDark (6 closed panels), ShellWhite (raised plates), Collars (brass pole sockets),\nPins (rivets + ring B rollers), Ring A (equator, spins about Z), Ring B (full ring, spins about X inside ring A's bore).
Usage: blender -b -P bomb.py [-- state]   state in stable|warning|critical|off  (renders all when absent)"""
import sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
from brlib import *

R_SHELL = 0.95   # v2: closed shell; seams between the six panels show the core
def cube_patch(axis, sign, k, r, n):
    """Cube-sphere patch (n x n quads) on the face axis/sign, spanning +-k, at radius r."""
    bm = bmesh.new(); pts = {}
    for i in range(n + 1):
        for j in range(n + 1):
            u = -k + 2 * k * i / n; v = -k + 2 * k * j / n
            p = {0: Vector((sign, u, v)), 1: Vector((u, sign, v)), 2: Vector((u, v, sign))}[axis]
            pts[(i, j)] = bm.verts.new(p.normalized() * r)
    for i in range(n):
        for j in range(n):
            bm.faces.new((pts[(i, j)], pts[(i + 1, j)], pts[(i + 1, j + 1)], pts[(i, j + 1)]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    c = sum((f.calc_center_median() for f in bm.faces), Vector()) / len(bm.faces)
    if bm.faces[0].normal.dot(c) < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    return bm

def plate(axis, sign, k, r, n, thick, bevel):
    bm = cube_patch(axis, sign, k, r, n)
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=-thick)   # inward
    bmesh.ops.bevel(bm, geom=[e for e in bm.edges if not e.is_manifold or e.calc_face_angle(0) > 0.6], offset=bevel, segments=1, profile=0.5, affect='EDGES', clamp_overlap=True)
    return bm

def face_point(axis, sign, u, v, r):
    p = {0: Vector((sign, u, v)), 1: Vector((u, sign, v)), 2: Vector((u, v, sign))}[axis]
    return p.normalized() * r

def build(state="stable"):
    sc = reset(); M = lib()
    C = coll("Bomb")
    parts = []
    # --- core: just under the shell, so the seams glow
    parts.append(finish(sphere(0.8, segs=16, rings=8), "BR_Bomb_Core", M["glow_gold"], C))
    # --- shell: six closed base panels (dark), raised warm-white plates on the four equatorial faces,
    #     brass fuse sockets on the poles, steel rivets round every plate (the "rivet bands")
    base, raised, sockets, rivets = [], [], [], []
    for axis in (0, 1, 2):
        for s in (1, -1):
            base.append(plate(axis, s, 0.90, R_SHELL - 0.16, 4, 0.16, 0.025))   # solidify grows outward: outer face at R_SHELL
            n = Vector((0, 0, 0)); n[axis] = s
            if axis != 2:
                raised.append(plate(axis, s, 0.60, R_SHELL - 0.01, 2, 0.06, 0.02))   # stands 0.05 proud
                pts = [(u, v) for u in (-0.72, 0.72) for v in (-0.72, 0.0, 0.72)] + [(0.0, -0.72), (0.0, 0.72)]
            else:
                rot = (0, 0, 0) if s > 0 else (math.pi, 0, 0)
                sockets.append(band(0.36, 0.2, 0.08, loc=tuple(n * (R_SHELL - 0.01)), rot=rot, verts=16))
                sockets.append(cyl(0.2, 0.05, loc=tuple(n * (R_SHELL - 0.02)), rot=rot, verts=16))
                pts = [(0.62 * math.cos(a), 0.62 * math.sin(a)) for a in (math.pi / 8 + k * math.pi / 3 for k in range(6))]
            for (u, v) in pts:
                p = face_point(axis, s, u, v, R_SHELL + 0.005)
                q = p.normalized().to_track_quat('Z', 'Y').to_euler()
                rivets.append(cyl(0.045, 0.06, loc=tuple(p), rot=tuple(q), verts=5))
    parts.append(finish(merge(*base), "BR_Bomb_ShellDark", M["dark"], C))
    parts.append(finish(merge(*raised), "BR_Bomb_ShellWhite", M["paint_white"], C))
    parts.append(finish(merge(*sockets), "BR_Bomb_Collars", M["brass"], C))
    # --- ring B guide rollers: four small drums in the +-Y/+-Z seams, under ring B's track
    for a in (math.pi / 4 + k * math.pi / 2 for k in range(4)):
        rivets.append(cyl(0.06, 0.18, loc=(0, 1.02 * math.cos(a), 1.02 * math.sin(a)), rot=(0, math.pi / 2, 0), verts=6))
    parts.append(finish(merge(*rivets), "BR_Bomb_Pins", M["steel"], C))
    # --- ring A (equator, spins about Z): dark flanges + glow channel; lugs grow up/down, never inward
    pa = empty("BR_Bomb_RingA_Pivot", (0, 0, 0), C)
    fl = merge(band(1.30, 1.21, 0.06, loc=(0, 0, 0.075), verts=32), band(1.30, 1.21, 0.06, loc=(0, 0, -0.075), verts=32))
    lugs = [box((0.12, 0.2, 0.34), loc=(1.26 * math.cos(a), 1.26 * math.sin(a), 0), rot=(0, 0, a), bevel=0.025, seg=1) for a in (math.pi / 4 + k * math.pi / 2 for k in range(4))]
    parts.append(finish(merge(fl, *lugs), "BR_Bomb_RingA_Frame", M["dark"], C, parent=pa))
    parts.append(finish(band(1.28, 1.22, 0.09, verts=32), "BR_Bomb_RingA_Glow", M["glow_gold"], C, parent=pa))
    # --- ring B: a full ring in the YZ plane, inside ring A's bore (r 1.08-1.18 < 1.21) and outside the
    #     shell (<= 1.06), so it spins freely about X. Four warm-white sleeves make the spin readable.
    pb = empty("BR_Bomb_RingB_Pivot", (0, 0, 0), C)
    rb = band(1.18, 1.08, 0.13, rot=(0, math.pi / 2, 0), verts=40)
    parts.append(finish(rb, "BR_Bomb_RingB_Frame", M["paint_white"], C, parent=pb))
    # thin glow inlay on the outer face, in four arcs: the gaps show the ring turning
    inlay = [band(1.19, 1.15, 0.05, rot=(0, math.pi / 2, 0), a0=c + 0.22, a1=c + math.pi / 2 - 0.22, verts=10) for c in (k * math.pi / 2 for k in range(4))]
    parts.append(finish(merge(*inlay), "BR_Bomb_RingB_Glow", M["glow_gold"], C, parent=pb))
    # --- collision proxy + attachment points
    col = finish(sphere(1.3, segs=12, rings=6), "BR_Bomb_Collision", M["glass"], C); col.display_type = 'WIRE'
    empty("Attach_Core", (0, 0, 0), C, 'SPHERE', 0.2)
    empty("Attach_Carry_Hold", (0, 0, 0), C, 'ARROWS', 0.5)
    empty("Attach_Ground_Contact", (0, 0, -1.3), C, 'PLAIN_AXES', 0.3)
    empty("Attach_Fuse_Top", (0, 0, 1.3), C, 'PLAIN_AXES', 0.3)
    return M, parts, col

STATES = {  # presentation only: (core/glow colour, strength, core scale)
    "stable": ("#FFD23F", 9, 1.0), "warning": ("#FF9A1F", 16, 1.06), "critical": ("#FF3B30", 30, 1.12), "off": ("#2A2A2A", 0.0, 1.0),
}
def apply_state(M, st):
    c, s, sc = STATES[st]
    set_emit(M["glow_gold"], c, s)
    core = bpy.data.objects["BR_Bomb_Core"]; core.scale = (sc, sc, sc)
    if st == "critical":
        # hot white-red core centre via a second, brighter material tint on the core
        set_emit(M["glow_gold"], "#FF5A3C", 40)

def run():
    st_arg = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    M, parts, col = build()
    objs = [o for o in bpy.data.objects if o.name.startswith(("BR_Bomb", "Attach"))]
    for o in objs:
        if o.type=='MESH': print('  ', o.name, stats([o]))
    tris = stats([o for o in objs if o.name != "BR_Bomb_Collision"])
    print("BOMB tris (render mesh):", tris, " collision tris:", stats([col]))
    # studio
    fl = studio(floor_r=7, floor_z=-1.3)
    for o in bpy.data.objects:
        pass
    ctr = bpy.data.collections["RenderOnly"]
    gl = bpy.data.lights.new("CoreGlow", 'POINT'); gl.energy = 500; gl.color = (1, 0.8, 0.4); gl.shadow_soft_size = 0.4
    go = bpy.data.objects.new("CoreGlow", gl); ctr.objects.link(go)
    col.hide_render = True
    cam = camera((4.6, -5.6, 2.4), (0, 0, 0.05), 32, "Cam")
    if "ringtest" in st_arg:  # ring B turned 90 deg and ring A 45 deg: check nothing intersects
        bpy.data.objects["BR_Bomb_RingB_Pivot"].rotation_euler = (math.radians(55), 0, 0); bpy.data.objects["BR_Bomb_RingA_Pivot"].rotation_euler = (0, 0, math.radians(30)); st_arg = ["stable"]; cam = camera((0.3, -6.5, 1.2), (0, 0, 0), 30, "Cam2")
    out = os.path.join(ROOT, "renders", "iterations"); os.makedirs(out, exist_ok=True)
    save(os.path.join(ROOT, "blender", "bomb.blend"))
    export_fbx(os.path.join(ROOT, 'exports', 'bomb', 'BR_Bomb.fbx'), objs)
    names = []
    for st in (st_arg or ["stable", "warning", "critical", "off"]):
        apply_state(M, st); gl.color = hexc(STATES[st][0])[:3] if st != "off" else (0.3, 0.3, 0.3)
        gl.energy = 500 if st != "off" else 0
        p = os.path.join(out, f"bomb_v2_{st}.png"); render(p, cam, (960, 720), 64); names.append(p)
    return names

if __name__ == "__main__":
    run()
