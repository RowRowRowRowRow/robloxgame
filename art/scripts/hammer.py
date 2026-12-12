"""The Hammer: oversized arena mallet. 1 unit = 1 stud. Shaft along +Z (Roblox +Y after FBX export), centre of shaft at origin,
length 5.6 (Config.Hammer HandleLength 3.2 x Scale 1.75), striking face on +Y (Roblox -Z, as in shared/HammerModel).
Grip point = 1.6 studs above the butt (Config.Hammer.HoldFromEnd) -> local z=-1.2 : Attach_Grip.
Usage: blender -b -P hammer.py [-- orange|blue]"""
import sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
from brlib import *

L = 5.6; TOP = L / 2
def build(team="orange"):
    sc = reset(); M = lib(); C = coll("Hammer")
    paint = M["paint_" + team]; glow = M["glow_" + team]
    X = (math.pi / 2, 0, 0)   # cylinder axis Z -> Y
    parts = []
    # --- shaft: steel core + rubber grip rings, brushed collars, pommel
    parts.append(finish(cyl(0.12, L - 0.3, verts=12), "BR_Hammer_ShaftCore", M["steel"], C))
    grips = [cyl(0.2, 0.34, loc=(0, 0, -TOP + 0.5 + i * 0.5), verts=14, bevel=0.04, seg=1) for i in range(7)]
    parts.append(finish(merge(*grips), "BR_Hammer_Grip", M["rubber"], C))
    pom = merge(cyl(0.33, 0.34, loc=(0, 0, -TOP + 0.05), verts=20, bevel=0.07, seg=1), cyl(0.27, 0.1, loc=(0, 0, -TOP - 0.15), verts=20))
    parts.append(finish(pom, "BR_Hammer_Pommel", M["brushed"], C))
    parts.append(finish(band(0.3, 0.2, 0.08, loc=(0, 0, -TOP + 0.3), verts=20), "BR_Hammer_PommelGlow", glow, C))
    col1 = merge(cyl(0.3, 0.28, loc=(0, 0, 0.55), verts=16, bevel=0.05, seg=1), cyl(0.3, 0.28, loc=(0, 0, -1.9), verts=16, bevel=0.05, seg=1))
    parts.append(finish(col1, "BR_Hammer_Collars", M["brushed"], C))
    # --- head: layered barrel (team paint) with dark end rings, rubber bumper, glowing striker channel, rear piston
    H = TOP
    barrel = cyl(0.86, 1.55, loc=(0, 0.15, H), rot=X, verts=28, bevel=0.14, seg=2)
    parts.append(finish(barrel, "BR_Hammer_HeadShell", paint, C))
    rings = merge(cyl(0.97, 0.32, loc=(0, -0.72, H), rot=X, verts=28, bevel=0.07, seg=1),
                  cyl(0.97, 0.32, loc=(0, 1.0, H), rot=X, verts=28, bevel=0.07, seg=1))
    parts.append(finish(rings, "BR_Hammer_HeadRings", M["dark"], C))
    parts.append(finish(cyl(1.06, 0.5, loc=(0, 1.45, H), rot=X, verts=28, bevel=0.14, seg=2), "BR_Hammer_Bumper", M["rubber"], C))
    parts.append(finish(band(0.8, 0.6, 0.1, loc=(0, 1.72, H), rot=X, verts=28, bevel=0.02, seg=1), "BR_Hammer_FaceRim", M["brushed"], C))
    parts.append(finish(band(0.58, 0.46, 0.12, loc=(0, 1.72, H), rot=X, verts=28), "BR_Hammer_FaceGlow", glow, C))
    parts.append(finish(cyl(0.42, 0.1, loc=(0, 1.74, H), rot=X, verts=20), "BR_Hammer_FaceHub", M["paint_white"], C))
    # glow channel round the barrel (recessed look: thin band between the dark rings)
    parts.append(finish(band(0.9, 0.82, 0.16, loc=(0, 0.14, H), rot=X, verts=28), "BR_Hammer_HeadGlow", glow, C))
    # rear piston + cap + vents
    rear = merge(cyl(0.55, 0.8, loc=(0, -1.3, H), rot=X, verts=20, bevel=0.08, seg=1))
    parts.append(finish(rear, "BR_Hammer_RearPiston", M["steel"], C))
    parts.append(finish(cyl(0.38, 0.2, loc=(0, -1.78, H), rot=X, verts=16, bevel=0.05, seg=1), "BR_Hammer_RearCap", M["brushed"], C))
    # angled gusset struts (head to shaft collar) + top fins: silhouette
    gus = []
    for sx in (-1, 1):
        gus.append(box((0.14, 1.5, 0.7), loc=(sx * 0.0, 0.2, H - 1.0), rot=(0, 0, 0), bevel=0.04, seg=1))
    parts.append(finish(merge(*gus), "BR_Hammer_Gusset", M["dark"], C))
    fins = merge(box((0.2, 1.4, 0.55), loc=(0, -0.1, H + 0.95), rot=(math.radians(-14), 0, 0), bevel=0.06, seg=1))
    parts.append(finish(fins, "BR_Hammer_TopFin", M["paint_white"], C))
    # attachment points + hit proxy (hits are server cones; proxy for reference only)
    empty("Attach_Grip", (0, 0, -TOP + 1.6), C, 'ARROWS', 0.4)
    empty("Attach_Head_Impact", (0, 1.8, H), C, 'SPHERE', 0.3)
    empty("Attach_Handle_Butt", (0, 0, -TOP), C, 'PLAIN_AXES', 0.3)
    col = finish(box((1.4, 3.2, 2.1), loc=(0, 0.1, H)), "BR_Hammer_Collision", M["glass"], C); col.display_type = 'WIRE'
    return M, parts, col

def mannequin(M, C):
    """Rough R15-scale stand-in (about 5.4 studs tall), facing +Y, for the 'equipped' render only."""
    d = M["steel"]; ps = []
    ps.append(box((0.8, 0.9, 2.0), loc=(-0.45, 0, 1.0), bevel=0.15)); ps.append(box((0.8, 0.9, 2.0), loc=(0.45, 0, 1.0), bevel=0.15))
    ps.append(box((2.0, 1.0, 2.0), loc=(0, 0, 3.0), bevel=0.2))
    ps.append(box((0.7, 0.8, 1.9), loc=(-1.35, 0, 3.0), bevel=0.15))
    ps.append(box((0.7, 0.8, 1.9), loc=(1.35, 0.5, 3.1), rot=(math.radians(-50), 0, 0), bevel=0.15))
    ps.append(sphere(0.8, loc=(0, 0, 4.75), segs=20, rings=10))
    return finish(merge(*ps), "RenderOnly_Mannequin", mat("BR_Mannequin", "#6B7487", 0.0, 0.6), coll("RenderOnly"))

def run():
    arg = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    teams = arg or ["orange", "blue"]
    out = os.path.join(ROOT, "renders", "iterations")
    for team in teams:
        M, parts, col = build(team)
        objs = [o for o in bpy.data.objects if o.name.startswith(("BR_Hammer", "Attach"))]
        tot = stats([o for o in objs if o.name != "BR_Hammer_Collision"])
        print("HAMMER", team, "tris", tot)
        if team == teams[0]:
            for o in objs:
                if o.type == 'MESH': print("   ", o.name, stats([o]))
        col.hide_render = True
        studio(floor_r=7, floor_z=-TOP - 0.1, key=(6, -8, 6), tgt=(0, 0.3, 1.0))
        bpy.data.objects["Stage"].location.z = -TOP - 0.3
        cam = camera((6.5, -7.5, 2.5), (0, 0.3, 1.5), 40, "Cam")
        save(os.path.join(ROOT, "blender", f"hammer_{team}.blend") if team != "orange" else os.path.join(ROOT, "blender", "hammer.blend"))
        render(os.path.join(out, f"hammer_v1_{team}.png"), cam, (720, 960), 64)
        # head close-up
        cam2 = camera((4.2, -3.8, TOP + 1.0), (0, 0.5, TOP), 38, "Cam2")
        render(os.path.join(out, f"hammer_v1_{team}_head.png"), cam2, (960, 720), 64)
        if team == teams[0]:
            m = mannequin(M, None)
            # equipped: pivot hammer so Attach_Grip lands in the right hand
            hand = Vector((1.35, 0.95, 3.3)); ang = math.radians(-58)
            Rm = Matrix.Rotation(ang, 4, 'X')
            grip_local = Vector((0, 0, -TOP + 1.6))
            for o in objs:
                if o.parent is None and o.name != "Attach_Grip" or True:
                    pass
            root = bpy.data.objects.new("HammerRoot", None); bpy.context.scene.collection.objects.link(root)
            for o in objs:
                if o.parent is None: o.parent = root
            root.rotation_euler = Rm.to_euler(); root.location = hand - Rm @ grip_local
            bpy.data.objects["Stage"].location.z = -0.15
            cam3 = camera((7.5, -6.0, 3.6), (0.5, 0.5, 3.2), 34, "Cam3")
            render(os.path.join(out, f"hammer_v1_equipped.png"), cam3, (960, 720), 64)

if __name__ == "__main__":
    run()
