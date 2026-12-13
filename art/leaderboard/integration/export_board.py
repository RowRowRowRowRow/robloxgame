"""Integration export of Codex's Split Wing leaderboard (art/leaderboard/codex/SplitWing.blend) for the lobby.
Takes the Stand, Header, Legends and Podium1-3 modules (not Wall), merges each material into one mesh named
"Board_<i>__<look>" (ArtAssets reads the look after the double underscore), and places the kit where it stands
in the lobby: facing -X against the +X wall, scaled to SCALE so it clears the gallery balcony (x >= 39.5,
|z| >= 8.5, 12-18 up) and the stands (x >= 41, |z| >= 13). Same FBX convention as export_lobby.py.
Prints the bounds and the screen's centre in Roblox axes (relative to the lobby origin) for Config.
Usage: blender -b art/leaderboard/codex/SplitWing.blend -P art/leaderboard/integration/export_board.py"""
import bpy, os
from collections import defaultdict
from mathutils import Vector, Matrix

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
OUT = os.path.join(REPO, "art", "exports", "lobby")
MODULES = ["Stand", "Header", "Legends", "Podium1", "Podium2", "Podium3"]
SCALE = 0.85
X0 = 39.3  # kit origin, lobby Blender coordinates (Roblox x is the same)
os.makedirs(OUT, exist_ok=True)

# Kit front faces Blender -Y; the lobby wants it facing -X: turn -90 degrees about Z, scale, move.
place = Matrix.Translation((X0, 0, 0)) @ Matrix.Rotation(-1.5707963267948966, 4, 'Z') @ Matrix.Scale(SCALE, 4)

batch = defaultdict(list)
screen = None
for name in MODULES:
    for o in bpy.data.collections[name].all_objects:
        if o.type != 'MESH':
            continue
        look = o.name.split("__")[-1]
        batch[look].append(o)
        if o.name.startswith("Stand_Screen__"):
            screen = o

objs, allv = [], []
for i, (look, obs) in enumerate(sorted(batch.items())):
    verts, faces = [], []
    for o in obs:
        mx = place @ o.matrix_world
        off = len(verts); verts.extend(mx @ v.co for v in o.data.vertices)
        o.data.calc_loop_triangles()
        faces.extend(tuple(j + off for j in t.vertices) for t in o.data.loop_triangles if t.area > 1e-9)
    me = bpy.data.meshes.new(f"Board_{i}__{look}"); me.from_pydata(verts, [], faces); me.update()
    me.materials.append(obs[0].active_material)
    ob = bpy.data.objects.new(me.name, me); bpy.context.scene.collection.objects.link(ob); objs.append(ob); allv += verts

def roblox(v):
    return (v[0], v[2], -v[1])

lo = [min(v[i] for v in allv) for i in range(3)]; hi = [max(v[i] for v in allv) for i in range(3)]
size = (hi[0] - lo[0], hi[2] - lo[2], hi[1] - lo[1]); ctr = ((hi[0] + lo[0]) / 2, (hi[2] + lo[2]) / 2, -(hi[1] + lo[1]) / 2)
tris = sum(len(o.data.polygons) for o in objs)
print(f'BOUNDS Leaderboard tris={tris} parts={len(objs)} size=Vector3.new({size[0]:.3f}, {size[1]:.3f}, {size[2]:.3f}) centre=Vector3.new({ctr[0]:.3f}, {ctr[1]:.3f}, {ctr[2]:.3f})')
sv = [place @ screen.matrix_world @ v.co for v in screen.data.vertices]
slo = [min(v[i] for v in sv) for i in range(3)]; shi = [max(v[i] for v in sv) for i in range(3)]
print('SCREEN front x', round(slo[0], 3), 'centre', roblox([(a + b) / 2 for a, b in zip(slo, shi)]),
      'width', round(shi[1] - slo[1], 3), 'height', round(shi[2] - slo[2], 3))

bpy.ops.object.select_all(action='DESELECT')
for o in objs: o.select_set(True)
bpy.context.view_layer.objects.active = objs[0]
bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, "BR_Lobby_Leaderboard.fbx"), use_selection=True, global_scale=.01, apply_unit_scale=True,
                         apply_scale_options='FBX_SCALE_NONE', axis_forward='-Z', axis_up='Y', object_types={'MESH'}, bake_anim=False,
                         mesh_smooth_type='EDGE', bake_space_transform=True)
