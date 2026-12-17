"""Integration export of Codex's rooftop oval (art/lobby/codex/RushTerminal.blend) for the game.
Same convention as Codex's publish.py (material batches named <Piece>_<Material>, FBX Y-up -Z forward, 0.01 scale),
with the agreed trims: the Stadium loses its four inner planters, Training its DASH/SPAR/SCORE words; Core (replaced in game by the bomb v2 template) and
Skyline (the game builds its own) are not exported. Writes art/exports/lobby/BR_Lobby_<Piece>.fbx and prints each
piece's bounds in Roblox axes (size and centre, relative to its origin) for Config.Art.
Usage: blender -b art/lobby/codex/RushTerminal.blend -P art/lobby/integration/export_lobby.py [-- Piece ...]"""
import bpy, os, sys
from collections import defaultdict
from mathutils import Vector, Matrix

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
OUT = os.path.join(REPO, "art", "exports", "lobby")
PIECES = ["Crown", "Plaza", "Arena", "Portal", "Legends", "Club", "Stadium", "Gallery", "Training"]
os.makedirs(OUT, exist_ok=True)

def centre(o):
    return sum((o.matrix_world @ Vector(v) for v in o.bound_box), Vector()) / 8

# trim: the four inner planters at (+-26, +-23)
removed = 0
for o in list(bpy.data.collections["Stadium"].all_objects):
    c = centre(o)
    if any((Vector((c.x, c.y)) - Vector((sx * 26, sy * 23))).length < 2.2 for sx in (-1, 1) for sy in (-1, 1)):
        bpy.data.objects.remove(o, do_unlink=True); removed += 1
print("TRIM removed", removed, "planter objects")

# trim (2026-12-13, Rowan): the practice-room zone words over the far wall
for word in ("DASH", "SPAR", "SCORE"):
    o = bpy.data.objects.get(word)
    if o:
        bpy.data.objects.remove(o, do_unlink=True)
        print("TRIM removed practice word", word)

# trim (2026-12-15, Rowan): the sample scoreboard over the arena gate (frame, screen, score, timer and the
# BOMB RUSH cap). The vote stands (collection "Vote") are no longer exported at all.
for o in list(bpy.data.collections["Arena"].all_objects):
    if o.name in {"Panel.577", "Panel.578", "Panel.579", "Inlay.152", "Inlay.153", "03:00", "FIRST TO 3", "00", "00.001", "BOMB RUSH"}:
        print("TRIM removed scoreboard piece", o.name)
        bpy.data.objects.remove(o, do_unlink=True)

# trim (2026-12-17, Rowan): the RUSH word on the spawn pad. The Club (RUSH TERMINAL sign) is no longer used in game.
o = bpy.data.objects.get("RUSH")
if o:
    bpy.data.objects.remove(o, do_unlink=True)
    print("TRIM removed spawn word RUSH")

only = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else PIECES
for name in only:
    origin = Vector((-250, 0, 0)) if name == "Training" else Vector((0, 0, 0))
    batch = defaultdict(list)
    for o in bpy.data.collections[name].all_objects:
        if o.type == 'MESH':
            batch[o.active_material].append(o)
    objs, allv = [], []
    for m, obs in batch.items():
        verts, faces = [], []
        for o in obs:
            mx = Matrix.Translation(-origin) @ o.matrix_world
            off = len(verts); verts.extend(mx @ v.co for v in o.data.vertices)
            o.data.calc_loop_triangles()
            faces.extend(tuple(i + off for i in t.vertices) for t in o.data.loop_triangles if t.area > 1e-9)
        me = bpy.data.meshes.new(name + "_" + m.name); me.from_pydata(verts, [], faces); me.update(); me.materials.append(m)
        ob = bpy.data.objects.new(me.name, me); bpy.context.scene.collection.objects.link(ob); objs.append(ob); allv += verts
    lo = [min(v[i] for v in allv) for i in range(3)]; hi = [max(v[i] for v in allv) for i in range(3)]
    tris = sum(len(o.data.polygons) for o in objs)
    # Roblox axes: (x, z, -y)
    size = (hi[0] - lo[0], hi[2] - lo[2], hi[1] - lo[1]); ctr = ((hi[0] + lo[0]) / 2, (hi[2] + lo[2]) / 2, -(hi[1] + lo[1]) / 2)
    print(f'BOUNDS {name} tris={tris} parts={len(objs)} size=Vector3.new({size[0]:.3f}, {size[1]:.3f}, {size[2]:.3f}) centre=Vector3.new({ctr[0]:.3f}, {ctr[1]:.3f}, {ctr[2]:.3f})')
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, f"BR_Lobby_{name}.fbx"), use_selection=True, global_scale=.01, apply_unit_scale=True,
                             apply_scale_options='FBX_SCALE_NONE', axis_forward='-Z', axis_up='Y', object_types={'MESH'}, bake_anim=False,
                             mesh_smooth_type='EDGE', bake_space_transform=True)
    for o in objs: bpy.data.objects.remove(o, do_unlink=True)
