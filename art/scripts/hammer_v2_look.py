"""Quick look at a v2 GLB: blender -b --factory-startup -P art/scripts/hammer_v2_look.py -- <id>  -> art/hammer_v2/stills/<id>_look.png"""
import sys; from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy, brlib as br
from mathutils import Vector
k = sys.argv[sys.argv.index("--")+1]; D = Path(__file__).resolve().parents[1]/"hammer_v2"
sc = br.reset(); bpy.ops.import_scene.gltf(filepath=str(D/f"preview/models/{k}.glb"))
for o in [o for o in bpy.data.objects if "lids" in o.name and o.type == "MESH"]: bpy.data.objects.remove(o)
SET = dict(metal=(1, .28), paint=(.1, .3), soft=(0, .6), leather=(0, .7), paper=(0, .5), teamcloth=(0, .7), rubber=(0, .8), ice=(0, .08), crystal=(.2, .1))
for m in bpy.data.materials:
    m.use_nodes = True; nt = m.node_tree; nt.nodes.clear()
    b = nt.nodes.new("ShaderNodeBsdfPrincipled"); o = nt.nodes.new("ShaderNodeOutputMaterial"); nt.links.new(b.outputs[0], o.inputs[0])
    a = nt.nodes.new("ShaderNodeVertexColor"); at = next((x.data.color_attributes[0].name for x in bpy.data.objects if x.type == "MESH" and x.data.color_attributes and m.name in x.data.materials), "")
    a.layer_name = at; n = m.name.split(".")[0]
    if n == "teamcloth": b.inputs["Base Color"].default_value = br.hexc("#2F9BFF"); continue
    if n in SET: nt.links.new(a.outputs[0], b.inputs["Base Color"]); b.inputs["Metallic"].default_value, b.inputs["Roughness"].default_value = SET[n]
    else:
        c = br.hexc(dict(team="#38C8FF", planet="#FFB347", lava="#FF6A1C", plasma="#FFC93C").get(n, "#FFD98A")); b.inputs["Base Color"].default_value = c
        b.inputs["Emission Color"].default_value = c; b.inputs["Emission Strength"].default_value = .8 if n != "planet" else .3
br.world("#8FA6E8", "#3A2F66", .55); t = Vector((0, 0, 3.0))
br.area((6, 4, 8), t, 420, 4); br.area((5, -6, 3), t, 260, 3, (.7, .75, 1)); br.area((-5, 1, 5), t, 300, 3, (1, .6, .8)); br.area((3, 8, 3), t, 200, 3)
sc.render.engine = "CYCLES"; sc.cycles.samples = 8; sc.cycles.use_denoising = True
sc.render.resolution_x = sc.render.resolution_y = 520; sc.view_settings.view_transform = "Standard"
for n, pos, at, lens in (("look", (8.2, 5.2, 5.4), (0, 0, 3.3), 26), ("side", (9.6, -1.2, 4.6), (0, 0, 1.0), 44), ("front", (3.5, 9, 5), (0, 0, 3.3), 26)):
    sc.camera = br.camera(pos, at, lens); sc.render.filepath = str(D/f"stills/{k}_{n}.png"); bpy.ops.render.render(write_still=True)
