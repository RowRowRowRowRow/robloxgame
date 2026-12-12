"""Combined showcase: The Foundry + goals in position + bomb on the centre spawn + hammer at contestant scale.
Builds the Foundry from foundry.py, appends the other assets from their .blend files (run bomb/hammer/goal first).
Usage: blender -b -P showcase.py [-- lineup]"""
import sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
from brlib import *
import foundry

def append(blend, prefix, coll_name, loc=(0, 0, 0), rz=0.0):
    path = os.path.join(ROOT, "blender", blend)
    with bpy.data.libraries.load(path, link=False) as (src, dst):
        dst.objects = [n for n in src.objects if n.startswith(prefix)]
    C = coll(coll_name); root = bpy.data.objects.new(coll_name + "_Root", None); C.objects.link(root)
    for o in dst.objects:
        if o is None: continue
        C.objects.link(o)
        if o.parent is None: o.parent = root
    root.location = loc; root.rotation_euler = (0, 0, rz)
    return root, [o for o in dst.objects if o]

def run():
    mode = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = os.path.join(ROOT, "renders", "final")
    if "lineup" in mode:
        reset(); studio(floor_r=16, key=(10, -14, 12), tgt=(0, 0, 3))
        append("goal.blend", "BR_Goal", "Goal", (-9, 3, 0), 0)
        bpy.data.objects["Goal_Root"].scale = (0.55, 0.55, 0.55)
        append("bomb.blend", "BR_Bomb", "Bomb", (1.5, -2, 1.3))
        bpy.data.objects["BR_Bomb_Collision"].hide_render = True
        append("hammer.blend", "BR_Hammer", "Hammer", (5.0, -1, 2.95), math.radians(-60))
        bpy.data.objects["BR_Hammer_Collision"].hide_render = True
        cam = camera((-1, -36, 8), (-1.5, 0, 3.2), 34, "Lineup")
        save(os.path.join(ROOT, "blender", "lineup.blend"))
        render(os.path.join(out, "lineup.png"), cam, (1600, 800), 64); return
    foundry.build()
    bpy.data.collections["Modules"].hide_render = True
    append("goal.blend", "BR_Goal", "Goal_Orange", (-71, 0, 0), 0)
    append("goal_blue.blend", "BR_Goal", "Goal_Blue", (71, 0, 0), math.pi)
    append("bomb.blend", "BR_Bomb", "Bomb", (0, 0, 1.3))
    append("hammer.blend", "BR_Hammer", "Hammer", (5, -3, 2.95), math.radians(25))
    for n in ("BR_Bomb_Collision", "BR_Hammer_Collision"): bpy.data.objects[n].hide_render = True
    world("#6A4E8C", "#1C1830", 1.0); sun((62, 0, -35), 3.0, (1.0, 0.75, 0.55))
    for (x, y) in [(sx * 96, sy * 85) for sx in (-1, 1) for sy in (-1, 1)]:
        area((x * 0.8, y * 0.8, 40), (0, 0, 0), 60000, 12, (1, 0.95, 0.88), "Flood")
    pl = bpy.data.lights.new("CoreLight", 'POINT'); pl.energy = 2e5; pl.color = (1, 0.82, 0.4); pl.shadow_soft_size = 8
    po = bpy.data.objects.new("CoreLight", pl); po.location = (0, 0, 38); bpy.context.scene.collection.objects.link(po)
    bl = bpy.data.lights.new("BombLight", 'POINT'); bl.energy = 300; bl.color = (1, 0.8, 0.4)
    bo = bpy.data.objects.new("BombLight", bl); bo.location = (0, 0, 1.3); bpy.context.scene.collection.objects.link(bo)
    save(os.path.join(ROOT, "blender", "showcase.blend"))
    shots = {
        "hero": ((-9, 5, 1.5), (30, -3, 9), 62, True),
        "gameplay_camera": ((-50, -10, 5.5), (40, 0, 14), 70, True),
        "arena_overview": ((-60, -250, 150), (0, 0, 6), 40, False),
        "goal_orange_from_field": ((-48, -14, 6), (-75, 0, 5), 70, True),
    }
    if "hero" in mode: shots = {"hero": shots["hero"]}
    for name, (loc, tgt, fov, vert) in shots.items():
        cam = camera(loc, tgt, fov, name, sensor_fit_vertical=vert)
        render(os.path.join(out, f"{name}.png"), cam, (1600, 900), 48)

if __name__ == "__main__":
    run()
