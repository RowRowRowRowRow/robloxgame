"""The Foundry: artistic layer around the existing Rect pitch (World.buildRectPitch: 160 x 130, walls 12 high, goals at x=+-71).
Blender X = Roblox X (orange end -X), Blender Y = Roblox -Z. Gameplay geometry (collection Gameplay) only mirrors World.luau
for reference and is never exported as art. Everything in Decor_* is non-colliding dressing: flush floor graphics inside
the pitch, everything else outside the walls or >= 40 studs up (the Crucible Core landmark centred at z=40).
Usage: blender -b -P foundry.py"""
import sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
from brlib import *

L, W, WH = 160, 130, 12
hL, hW = L / 2, W / 2

def inst(src, name, loc, rz=0.0, c=None):
    o = bpy.data.objects.new(name, src.data); o.location = loc; o.rotation_euler = (0, 0, rz)
    (c or src.users_collection[0]).objects.link(o); return o

def build():
    reset(); M = lib()
    GP = coll("Gameplay"); DF = coll("Decor_Floor"); DW = coll("Decor_Walls"); DM = coll("Decor_Machinery")
    LM = coll("Landmark_CrucibleCore"); MOD = coll("Modules")
    # ---------------- gameplay reference (mirrors World.luau)
    finish(box((hL, W, 2), loc=(-hL / 2, 0, -1)), "GP_FloorOrange", M["floor_orange"], GP)
    finish(box((hL, W, 2), loc=(hL / 2, 0, -1)), "GP_FloorBlue", M["floor_blue"], GP)
    wm = mat("BR_WallPanel", "#323A48", 0.6, 0.5)
    for s in (-1, 1):
        finish(box((L + 4, 2, WH), loc=(0, s * (hW + 1), WH / 2)), f"GP_WallSide{s:+d}", wm, GP)
        finish(box((2, W, WH), loc=(s * (hL + 1), 0, WH / 2)), f"GP_WallEnd{s:+d}", wm, GP)
    # ---------------- decor floor (flush, <=0.06 high): panel seams, halfway line, spawn platform graphic, goal aprons
    seams = [box((0.25, W - 2, 0.03), loc=(x, 0, 0.015)) for x in range(-64, 65, 16) if x != 0]
    seams += [box((L - 2, 0.25, 0.03), loc=(0, y, 0.015)) for y in range(-48, 49, 16)]
    finish(merge(*seams), "DF_PanelSeams", M["dark"], DF)
    finish(box((0.4, W, 0.04), loc=(0, 0, 0.02)), "DF_Halfway", M["glow_white"], DF)
    ob = lambda ro, ri, z, n=8: band(ro, ri, 0.04, loc=(0, 0, z), verts=n, a0=math.pi / 8, a1=math.pi / 8 + 2 * math.pi)
    finish(ob(16, 12.6, 0.02), "DF_SpawnPlate", M["steel"], DF)
    finish(band(12.0, 11.3, 0.05, loc=(0, 0, 0.03), verts=64), "DF_SpawnRing", M["glow_gold"], DF)
    finish(ob(16.4, 16.0, 0.03), "DF_SpawnEdge", M["paint_white"], DF)
    tri = []
    for k in range(8):
        a = k * math.pi / 4
        tri.append(box((1.6, 0.5, 0.04), loc=(14.3 * math.cos(a), 14.3 * math.sin(a), 0.04), rot=(0, 0, a)))
    finish(merge(*tri), "DF_SpawnTicks", M["glow_gold"], DF)
    for s, t in ((-1, "orange"), (1, "blue")):
        finish(band(14, 13.4, 0.04, loc=(s * 71, 0, 0.02), verts=48, a0=-math.pi / 2 if s > 0 else math.pi / 2, a1=(math.pi / 2 if s > 0 else 3 * math.pi / 2)), f"DF_GoalApron_{t}", M["paint_" + t], DF)
    # ---------------- wall modules (outside the walls): buttress every 16 studs + team cladding band + conduit
    but = finish(merge(box((3, 2.2, WH + 4), loc=(0, 0, (WH + 4) / 2), bevel=0.3, seg=1),
                       box((2.2, 6, 2.2), loc=(0, 3.5, 3), rot=(math.radians(-40), 0, 0), bevel=0.25, seg=1),
                       box((3.4, 2.6, 1.2), loc=(0, 0, WH + 4.4), bevel=0.3, seg=1)), "MOD_Buttress", M["dark"], MOD, pivot=(0, 0, 0))
    for x in range(-80, 81, 16):
        for s in (-1, 1):
            inst(but, f"DW_Buttress_{x}_{s}", (x, s * (hW + 3.2), 0), 0 if s > 0 else math.pi, DW)
    for s in (-1, 1):
        for half, t in ((-1, "orange"), (1, "blue")):
            finish(box((L / 2 + 2, 0.5, 2.2), loc=(half * (L / 4 + 1), s * (hW + 2.25), WH - 1.6), bevel=0.15, seg=1), f"DW_Cladding_{t}_{s}", M["paint_" + t], DW)
            finish(box((L / 2 + 2, 0.3, 0.35), loc=(half * (L / 4 + 1), s * (hW + 2.1), WH - 0.2)), f"DW_TrimGlow_{t}_{s}", M["glow_" + t], DW)
        finish(cyl(0.7, L + 6, loc=(0, s * (hW + 5.2), 2.2), rot=(0, math.pi / 2, 0), verts=10), f"DW_Conduit_{s}", M["brushed"], DW)
        finish(cyl(0.35, L + 6, loc=(0, s * (hW + 5.2), 3.4), rot=(0, math.pi / 2, 0), verts=8), f"DW_ConduitGlow_{s}", M["glow_gold"], DW)
    # stands (stepped tiers) along both long sides
    for s in (-1, 1):
        tiers = [box((L - 24, 4, 2 + 2.2 * i), loc=(0, s * (hW + 9 + 4 * i), (2 + 2.2 * i) / 2)) for i in range(5)]
        finish(merge(*tiers), f"DW_Stands_{s}", M["steel"], DW)
        rails = [box((L - 24, 0.3, 0.3), loc=(0, s * (hW + 7 + 4 * i), 2.6 + 2.2 * i)) for i in range(5)]
        finish(merge(*rails), f"DW_StandRails_{s}", M["paint_white"], DW)
    # ---------------- machinery: four corner furnace towers (also the gantry anchors), end-wall sign frames
    tw = finish(merge(cyl(7, 30, loc=(0, 0, 15), verts=8, bevel=0.6, seg=1, rot=(0, 0, math.pi / 8)),
                      cyl(8, 2.5, loc=(0, 0, 8), verts=8, bevel=0.4, seg=1, rot=(0, 0, math.pi / 8)),
                      cyl(8, 2.5, loc=(0, 0, 22), verts=8, bevel=0.4, seg=1, rot=(0, 0, math.pi / 8)),
                      cyl(5, 26, loc=(0, 0, 43), verts=8, bevel=0.4, seg=1, rot=(0, 0, math.pi / 8)),
                      cyl(6.5, 3, loc=(0, 0, 56), verts=8, bevel=0.4, seg=1, rot=(0, 0, math.pi / 8))), "MOD_FurnaceTower", M["dark"], MOD)
    twg = finish(merge(band(7.05, 6.5, 1.2, loc=(0, 0, 15), verts=8, a0=math.pi / 8, a1=math.pi / 8 + 2 * math.pi),
                       band(5.05, 4.5, 1.0, loc=(0, 0, 36), verts=8, a0=math.pi / 8, a1=math.pi / 8 + 2 * math.pi)), "MOD_FurnaceGlow", M["glow_gold"], MOD)
    corners = [(sx * (hL + 16), sy * (hW + 20)) for sx in (-1, 1) for sy in (-1, 1)]
    for i, (x, y) in enumerate(corners):
        inst(tw, f"DM_Furnace_{i}", (x, y, 0), 0, DM); inst(twg, f"DM_FurnaceGlow_{i}", (x, y, 0), 0, DM)
        t = "orange" if x < 0 else "blue"
        finish(band(8.1, 7.0, 3, loc=(x, y, 29), verts=8, a0=math.pi / 8, a1=math.pi / 8 + 2 * math.pi), f"DM_FurnaceBand_{i}", M["paint_" + t], DM)
    # end-wall machinery block behind each goal + sign
    for s, t in ((-1, "orange"), (1, "blue")):
        finish(box((10, 60, 22), loc=(s * (hL + 8), 0, 11), bevel=0.8, seg=1), f"DM_EndBlock_{t}", M["steel"], DM)
        finish(box((1, 40, 7), loc=(s * (hL + 2.6), 0, 18), bevel=0.3, seg=1), f"DM_SignBoard_{t}", M["dark"], DM)
        finish(box((0.6, 41, 0.6), loc=(s * (hL + 2.1), 0, 21.6)), f"DM_SignGlowTop_{t}", M["glow_" + t], DM)
        finish(box((0.6, 41, 0.6), loc=(s * (hL + 2.1), 0, 14.4)), f"DM_SignGlowBot_{t}", M["glow_" + t], DM)
        cu = bpy.data.curves.new(f"Sign_{t}", 'FONT'); cu.body = "THE FOUNDRY"; cu.size = 5.2; cu.extrude = 0.15; cu.align_x = 'CENTER'; cu.align_y = 'CENTER'
        so = bpy.data.objects.new(f"DM_SignText_{t}", cu); DM.objects.link(so)
        so.location = (s * (hL + 1.95), 0, 18); so.rotation_euler = (math.pi / 2, 0, -math.pi / 2 * s)
        cu.materials.append(M["paint_white"])
    # ---------------- landmark: the Crucible Core (giant reactor sphere, the bomb's motif at arena scale)
    CZ = 40  # orbit ring's lowest point ~21 studs: clear of the play space below 20
    finish(sphere(10.5, loc=(0, 0, CZ), segs=32, rings=16), "LM_Core", M["glow_gold"], LM)
    shell = []
    for k in range(8):   # 8 vertical shell staves with gaps, warm white, like the bomb's panels
        a0 = k * math.pi / 4 + 0.09; a1 = (k + 1) * math.pi / 4 - 0.09
        bm = bmesh.new()
        n, m_ = 6, 8
        vs = [[bm.verts.new((12.2 * math.cos(a0 + (a1 - a0) * i / n) * math.sin(math.pi * (0.12 + 0.76 * j / m_)),
                             12.2 * math.sin(a0 + (a1 - a0) * i / n) * math.sin(math.pi * (0.12 + 0.76 * j / m_)),
                             CZ + 12.2 * math.cos(math.pi * (0.12 + 0.76 * j / m_)))) for j in range(m_ + 1)] for i in range(n + 1)]
        for i in range(n):
            for j in range(m_):
                bm.faces.new((vs[i][j], vs[i + 1][j], vs[i + 1][j + 1], vs[i][j + 1]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        c = Vector((0, 0, CZ))
        if bm.faces[0].normal.dot(bm.faces[0].calc_center_median() - c) < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
        bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=-0.9)
        if k % 2 == 0: shell.append(bm)
    finish(merge(*shell), "LM_ShellStaves", M["paint_white"], LM)
    finish(band(15.6, 12.9, 2.8, loc=(0, 0, CZ), verts=8, a0=math.pi / 8, a1=math.pi / 8 + 2 * math.pi, bevel=0.3, seg=1), "LM_EquatorRing", M["dark"], LM)
    finish(band(15.1, 13.3, 0.9, loc=(0, 0, CZ), verts=8, a0=math.pi / 8, a1=math.pi / 8 + 2 * math.pi), "LM_EquatorGlow", M["glow_gold"], LM)
    finish(merge(cyl(4, 3, loc=(0, 0, CZ + 12.6), verts=8, bevel=0.4, seg=1), cyl(4, 3, loc=(0, 0, CZ - 12.6), verts=8, bevel=0.4, seg=1)), "LM_PoleCaps", M["brass"], LM)
    finish(band(19.5, 18.2, 1.3, loc=(0, 0, CZ), rot=(math.radians(70), 0, math.radians(30)), verts=48), "LM_OrbitRing", M["brushed"], LM)
    arms = []
    for (x, y) in corners:   # truss gantry arms from each furnace tower top to the equator ring
        p0 = Vector((x, y, 56)); p1 = Vector((x, y, 0)).normalized() * 15 + Vector((0, 0, CZ))
        d = p1 - p0; mid = (p0 + p1) / 2; ln = d.length
        rot = d.to_track_quat('X', 'Z').to_euler()
        arms.append(box((ln, 2.2, 2.6), loc=mid, rot=rot, bevel=0.3, seg=1))
        arms.append(box((ln, 0.6, 0.6), loc=mid + Vector((0, 0, -2.2)), rot=rot))
    finish(merge(*arms), "LM_GantryArms", M["steel"], LM)
    return M, corners

def run():
    M, corners = build()
    dec = [o for c in ("Decor_Floor", "Decor_Walls", "Decor_Machinery", "Landmark_CrucibleCore") for o in bpy.data.collections[c].all_objects]
    print("FOUNDRY decor objects", len(dec), "tris", stats([o for o in dec if o.type == 'MESH']))
    big = [(o.name, stats([o])) for o in bpy.data.collections["Modules"].all_objects] + [(o.name, stats([o])) for o in dec if o.type == 'MESH' and not o.name.startswith(("DW_Buttress", "DM_Furnace_", "DM_FurnaceGlow"))]
    print("max part", max(big, key=lambda t: t[1]))
    bpy.data.collections["Modules"].hide_render = True; bpy.data.collections["Modules"].hide_viewport = True
    world("#6A4E8C", "#1C1830", 1.0)
    sun((62, 0, -35), 3.0, (1.0, 0.75, 0.55))
    for (x, y) in corners:
        a = area((x * 0.8, y * 0.8, 40), (0, 0, 0), 60000, 12, (1, 0.95, 0.88), "Flood")
    pl = bpy.data.lights.new("CoreLight", 'POINT'); pl.energy = 2e5; pl.color = (1, 0.82, 0.4); pl.shadow_soft_size = 8
    po = bpy.data.objects.new("CoreLight", pl); po.location = (0, 0, 40); bpy.context.scene.collection.objects.link(po)
    save(os.path.join(ROOT, "blender", "foundry.blend"))
    out = os.path.join(ROOT, "renders", "iterations")
    cam = camera((-60, -250, 150), (0, 0, 6), 40, "Overview"); render(os.path.join(out, "foundry_v2_overview.png"), cam, (1280, 720), 40)
    cam = camera((-48, -14, 5.5), (40, 0, 16), 70, "Gameplay", sensor_fit_vertical=True); render(os.path.join(out, "foundry_v2_gameplay.png"), cam, (1280, 720), 40)

if __name__ == "__main__":
    run()
