"""The Goal: energy-containment reactor. Local frame: pad centre at origin on the floor (z=0), the pitch is toward +X,
the end wall's inner face is at x=-9 (Config.Goal.WallGap). Scoring is Config.Goal.Radius=4 around the origin (server logic,
unchanged): the pad is flush (<=0.1 high, non-colliding) and the hoop housing stays within x in [-9,-7.2], so the ring
stays reachable from the front and both sides and there's a 3.2-stud corridor behind it.
Usage: blender -b -P goal.py"""
import sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
from brlib import *

HX = -8.25; HZ = 6.4   # hoop centre
def O(r_out, r_in, depth, x, z=HZ, **k):   # octagonal band facing +X
    return band(r_out, r_in, depth, loc=(x, 0, z), rot=(0, math.pi / 2, 0), verts=8, a0=math.pi / 8, a1=math.pi / 8 + 2 * math.pi, **k)

def build(team="orange"):
    reset(); M = lib(); C = coll("Goal_" + team)
    D = coll("Decor", C); G = coll("GameplayRef", C)
    paint, glow = M["paint_" + team], M["glow_" + team]
    vort = mat("BR_GoalVortex_" + team, PAL["core_dark"], 0.0, 0.4, emit=TEAMS[team], estr=0.6)
    P = []
    # ---- hoop (decor): dark structural octagon frame, team inner band (spins), glow lip, vortex disc with reactor rings
    P.append(finish(O(6.4, 5.1, 1.2, HX, bevel=0.12), "BR_Goal_HoopFrame", M["dark"], D))
    piv = empty("BR_Goal_Spin_Pivot", (HX, 0, HZ), D)
    P.append(finish(O(5.1, 4.45, 1.6, HX + 0.1, bevel=0.1), "BR_Goal_SpinBand", paint, D, pivot=(HX, 0, HZ), parent=piv))
    P.append(finish(O(4.47, 4.2, 0.25, HX + 0.8), "BR_Goal_GlowLip", glow, D, pivot=(HX, 0, HZ)))
    P.append(finish(cyl(4.25, 0.2, loc=(HX - 0.45, 0, HZ), rot=(0, math.pi / 2, 0), verts=32), "BR_Goal_Vortex", vort, D, pivot=(HX, 0, HZ)))
    rr = merge(band(2.9, 2.6, 0.12, loc=(HX - 0.3, 0, HZ), rot=(0, math.pi / 2, 0), verts=32),
               band(1.5, 1.25, 0.12, loc=(HX - 0.3, 0, HZ), rot=(0, math.pi / 2, 0), verts=24))
    P.append(finish(rr, "BR_Goal_ReactorRings", glow, D, pivot=(HX, 0, HZ)))
    P.append(finish(cyl(0.7, 0.5, loc=(HX - 0.2, 0, HZ), rot=(0, math.pi / 2, 0), verts=8, bevel=0.1, seg=1), "BR_Goal_Hub", M["paint_white"], D))
    # bolt lugs on the frame (8, at octagon corners) + plinth + angled side buttresses
    lugs = [box((1.5, 0.9, 0.9), loc=(HX, 5.75 * math.cos(a), HZ + 5.75 * math.sin(a)), rot=(a, 0, 0), bevel=0.1, seg=1) for a in (k * math.pi / 4 + math.pi / 8 for k in range(8))]
    P.append(finish(merge(*lugs), "BR_Goal_Lugs", M["steel"], D))
    P.append(finish(box((1.8, 7.0, 0.7), loc=(HX, 0, 0.35), bevel=0.15, seg=1), "BR_Goal_Plinth", M["steel"], D))
    bt = []
    for sy in (-1, 1):
        bt.append(box((1.6, 1.1, 7.5), loc=(HX - 0.1, sy * 6.9, 3.0), rot=(-sy * math.radians(14), 0, 0), bevel=0.15, seg=1))
    P.append(finish(merge(*bt), "BR_Goal_Buttress", paint, D))
    caps = [box((1.7, 1.2, 0.35), loc=(HX - 0.1, sy * 6.0, 6.85), rot=(-sy * math.radians(14), 0, 0), bevel=0.08, seg=1) for sy in (-1, 1)]
    P.append(finish(merge(*caps), "BR_Goal_ButtressGlow", glow, D))
    # ---- pad (flush floor graphic, decor; gameplay ref below): glow rim at r=4, dark plate, chevrons, inner target
    P.append(finish(band(4.0, 3.55, 0.06, loc=(0, 0, 0.03), verts=48), "BR_Goal_PadRim", glow, D))
    P.append(finish(cyl(3.56, 0.05, loc=(0, 0, 0.025), verts=48), "BR_Goal_PadPlate", M["void"], D))
    chev = []
    for k in range(8):
        a = k * math.pi / 4
        for s in (-1, 1):
            chev.append(box((0.8, 0.22, 0.04), loc=(2.75 * math.cos(a) + 0.25 * math.cos(a + s * 1.2), 2.75 * math.sin(a) + 0.25 * math.sin(a + s * 1.2), 0.07), rot=(0, 0, a + s * 0.6)))
    P.append(finish(merge(*chev), "BR_Goal_PadChevrons", paint, D))
    pr = empty("BR_Goal_PadRing_Pivot", (0, 0, 0), D)
    P.append(finish(band(1.7, 1.4, 0.05, loc=(0, 0, 0.07), verts=8, a0=math.pi / 8, a1=math.pi / 8 + 2 * math.pi), "BR_Goal_PadInner", glow, D, parent=pr))
    P.append(finish(cyl(0.55, 0.06, loc=(0, 0, 0.07), verts=8), "BR_Goal_PadHub", M["paint_white"], D))
    # ---- gameplay reference (not exported as art): the scoring cylinder r=4 and the end wall face
    ref = finish(cyl(4.0, 0.6, loc=(0, 0, 0.3), verts=32), "REF_ScoringRadius", M["glass"], G); ref.display_type = 'WIRE'; ref.hide_render = True
    wl = finish(box((2, 30, 12), loc=(-10, 0, 6)), "REF_EndWall", mat("BR_RefWall", "#2A303C", 0.5, 0.6), G)
    fl = finish(box((40, 40, 0.2), loc=(8, 0, -0.1)), "REF_Floor", M["floor_" + team] if team in ("orange", "blue") else M["floor"], G)
    empty("Attach_Score_Centre", (0, 0, 0), D, 'SPHERE', 0.5)
    empty("Attach_VFX_Hoop", (HX + 0.5, 0, HZ), D, 'SPHERE', 0.6)
    return M, vort, P, glow

def scored(M, glow, vort, team, on):
    set_emit(glow, TEAMS[team], 8 if on else 2.6)
    vort.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 9 if on else 0.6
    vort.node_tree.nodes["Principled BSDF"].inputs["Emission Color"].default_value = hexc("#FFF4D6") if on else hexc(TEAMS[team])
    bpy.data.objects["BR_Goal_Spin_Pivot"].rotation_euler.x = math.radians(22.5 if on else 0)

def run():
    out = os.path.join(ROOT, "renders", "iterations"); shots = []
    for team in ("orange", "blue"):
        M, vort, P, glow = build(team)
        dec = [o for o in bpy.data.collections["Decor"].all_objects if o.type in ('MESH', 'EMPTY')]
        print("GOAL", team, "tris", stats(dec))
        world("#4A3A6A", "#141826", 0.8)
        sun((52, 0, 120), 2.5)
        area((10, -10, 14), (-6, 0, 4), 5000, 14, (1, 0.92, 0.85), "Key")
        save(os.path.join(ROOT, "blender", "goal.blend" if team == "orange" else "goal_blue.blend"))
        export_fbx(os.path.join(ROOT, "exports", "goal", f"BR_Goal_{team}.fbx"), dec)
        cam = camera((17, -11, 4.5), (-5, 0, 4.2), 50, "Cam")
        for on in ((False, True) if team == "orange" else (False,)):
            scored(M, glow, vort, team, on)
            p = os.path.join(out, f"goal_v2_{team}_{'scored' if on else 'idle'}.png"); render(p, cam, (960, 600), 48); shots.append(p)
    pass

if __name__ == "__main__":
    run()
