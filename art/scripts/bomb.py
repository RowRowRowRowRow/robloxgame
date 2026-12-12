"""The Bomb: unstable energy core in a segmented containment shell. 1 unit = 1 stud. Overall diameter 2.6 (Config.Bomb art scale).
Parts: Core (emissive), Shell panels (6 cube-sphere panels), Brass collars, Ring A (equator, spins about Z), Ring B (twin arcs, rocks about X).
Usage: blender -b -P bomb.py [-- state]   state in stable|warning|critical|off  (renders all when absent)"""
import sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
from brlib import *

R_SHELL = 1.0
def panel(axis, sign, n=4, k=0.94, hole=1, thick=0.2, bevel=0.03, seg=1):
    bm = bmesh.new()
    pts = {}
    for i in range(n + 1):
        for j in range(n + 1):
            u = -k + 2 * k * i / n; v = -k + 2 * k * j / n
            p = {0: Vector((sign, u, v)), 1: Vector((u, sign, v)), 2: Vector((u, v, sign))}[axis]
            pts[(i, j)] = bm.verts.new(p.normalized() * (R_SHELL + 0.02))
    mid = n // 2
    for i in range(n):
        for j in range(n):
            if mid - hole <= i < mid + hole and mid - hole <= j < mid + hole: continue
            bm.faces.new((pts[(i, j)], pts[(i + 1, j)], pts[(i + 1, j + 1)], pts[(i, j + 1)]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    # make sure normals face outward
    c = sum((f.calc_center_median() for f in bm.faces), Vector()) / len(bm.faces)
    if bm.faces[0].normal.dot(c) < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    r = bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=-thick)  # inward
    # chamfer panel edges
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=1, profile=0.5, affect='EDGES', clamp_overlap=True)
    return bm

def build(state="stable"):
    sc = reset(); M = lib()
    C = coll("Bomb")
    parts = []
    # --- core
    parts.append(finish(sphere(0.7, segs=24, rings=12), "BR_Bomb_Core", M["glow_gold"], C))
    cage = merge(cyl(0.62, 0.10, rot=(0, 0, 0), verts=32), cyl(0.62, 0.10, rot=(math.pi / 2, 0, 0), verts=32), cyl(0.62, 0.10, rot=(0, math.pi / 2, 0), verts=32))
    # --- shell panels (+/-Z poles dark, equatorial warm white)
    white, dark, collars = [], [], []
    for axis in (0, 1, 2):
        for s in (1, -1):
            (dark if axis == 2 else white).append(panel(axis, s))
            n = [0, 0, 0]; n[axis] = s
            rot = {0: (0, math.pi / 2 * s, 0), 1: (-math.pi / 2 * s, 0, 0), 2: (0 if s > 0 else math.pi, 0, 0)}[axis]
            collars.append(band(0.46, 0.30, 0.10, loc=tuple(x * (R_SHELL + 0.01) for x in n), rot=rot, verts=20))
    parts.append(finish(merge(*white), "BR_Bomb_ShellWhite", M["paint_white"], C))
    parts.append(finish(merge(*dark), "BR_Bomb_ShellDark", M["dark"], C))
    parts.append(finish(merge(*collars), "BR_Bomb_Collars", M["brass"], C))
    # --- axle pins joining shell to rings
    pins = []
    for sgn in (1, -1):
        pins.append(cyl(0.09, 0.45, loc=(sgn * 1.12, 0, 0), rot=(0, math.pi / 2, 0), verts=8))
        pins.append(cyl(0.09, 0.45, loc=(0, sgn * 1.12, 0), rot=(math.pi / 2, 0, 0), verts=8))  # ring B pivots (about X) sit on +-X
    parts.append(finish(merge(*pins), "BR_Bomb_Pins", M["steel"], C))
    # --- ring A (equator): dark flanges + recessed glow channel + 4 lugs; pivot at origin, spins about Z
    pa = empty("BR_Bomb_RingA_Pivot", (0, 0, 0), C)
    fl = merge(band(1.30, 1.13, 0.075, loc=(0, 0, 0.0875), verts=40, bevel=0.015, seg=1), band(1.30, 1.13, 0.075, loc=(0, 0, -0.0875), verts=40, bevel=0.015, seg=1))
    lugs = [box((0.34, 0.16, 0.26), loc=(1.22 * math.cos(a), 1.22 * math.sin(a), 0), rot=(0, 0, a), bevel=0.03, seg=1) for a in (math.pi / 4 + k * math.pi / 2 for k in range(4))]
    parts.append(finish(merge(fl, *lugs), "BR_Bomb_RingA_Frame", M["dark"], C, parent=pa))
    parts.append(finish(band(1.26, 1.15, 0.10, verts=40), "BR_Bomb_RingA_Glow", M["glow_gold"], C, parent=pa))
    # --- ring B: twin arcs (top/bottom) rocking about X; gaps where it would cross ring A
    pb = empty("BR_Bomb_RingB_Pivot", (0, 0, 0), C)
    arcs, garcs = [], []
    for c0 in (math.pi / 2, -math.pi / 2):       # arcs centred on +Z and -Z when ring lies in the YZ plane
        a0, a1 = c0 - 1.05, c0 + 1.05
        arcs.append(band(1.30, 1.13, 0.26, rot=(0, math.pi / 2, 0), a0=a0, a1=a1, verts=40, bevel=0.03, seg=1))
        garcs.append(band(1.27, 1.16, 0.12, rot=(0, math.pi / 2, 0), a0=a0 + 0.12, a1=a1 - 0.12, verts=40))
    parts.append(finish(merge(*arcs), "BR_Bomb_RingB_Frame", M["paint_white"], C, parent=pb))
    parts.append(finish(merge(*garcs), "BR_Bomb_RingB_Glow", M["glow_gold"], C, parent=pb))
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
    out = os.path.join(ROOT, "renders", "iterations"); os.makedirs(out, exist_ok=True)
    save(os.path.join(ROOT, "blender", "bomb.blend"))
    export_fbx(os.path.join(ROOT, 'exports', 'bomb', 'BR_Bomb.fbx'), objs)
    names = []
    for st in (st_arg or ["stable", "warning", "critical", "off"]):
        apply_state(M, st); gl.color = hexc(STATES[st][0])[:3] if st != "off" else (0.3, 0.3, 0.3)
        gl.energy = 500 if st != "off" else 0
        p = os.path.join(out, f"bomb_v1_{st}.png"); render(p, cam, (960, 720), 64); names.append(p)
    return names

if __name__ == "__main__":
    run()
