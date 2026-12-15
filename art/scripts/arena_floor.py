"""The arena floor material: a 20 x 20 stud seamless tile of matte composite deck panels (2026-12-15, replaces Roblox's
DiamondPlate). The panels are real geometry (bevelled edges, recessed joints, one ribbed grip plate),
seen from straight above, so every map comes from the same model. Neutral on purpose: the game tints it per team. No bolts and no metalness: the first version had both and read as
riveted metal.
Writes art/materials/arena_floor/{color,normal,roughness}.png (the MaterialVariant "ArenaDeck" in
default.project.json, 20 studs per tile), a preview render and art/blender/arena_floor.blend.
Usage: blender -b --factory-startup -P art/scripts/arena_floor.py"""
import bpy, math, os, random

ART = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
OUT = os.path.join(ART, "materials", "arena_floor")
os.makedirs(OUT, exist_ok=True)
TILE, RES = 20.0, 1024
GAP, BEVEL, THICK = 0.11, 0.10, 0.10  # joint width, edge bevel, panel height over the joint floor (studs)
rng = random.Random(7)

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene

# kind -> (colour value as sRGB, roughness); colours multiply the team tint in game
KINDS = {"joint": (0.38, 0.85)}
PANELS = [(0, 0, 20, 10), (0, 10, 10, 10), (10, 10, 10, 5), (10, 15, 10, 5)]
GRIP = 3  # the ribbed one
for i, (v, r) in enumerate([(0.90, 0.56), (0.87, 0.59), (0.91, 0.55), (0.84, 0.64)]):
    KINDS[f"panel{i}"] = (v, r)

def material(name, value, rough, grain):
    """One material and its three outputs; `grain` adds the fine tileable speckle."""
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; nt.nodes.clear()
    N, L = nt.nodes.new, nt.links.new
    def math_(op, a, b=None):
        n = N("ShaderNodeMath"); n.operation = op
        for k, x in enumerate((a, b)):
            if x is None: continue
            if isinstance(x, (int, float)): n.inputs[k].default_value = x
            else: L(x, n.inputs[k])
        return n.outputs[0]
    # tileable noise: the tile wraps round a torus in 4D
    sep = N("ShaderNodeSeparateXYZ"); L(N("ShaderNodeNewGeometry").outputs["Position"], sep.inputs[0])
    def noise(radius, detail):
        ax, ay = (math_("MULTIPLY", sep.outputs[k], 2 * math.pi / TILE) for k in (0, 1))
        c = N("ShaderNodeCombineXYZ")
        for k, (f, a) in enumerate((("COSINE", ax), ("SINE", ax), ("COSINE", ay))):
            L(math_("MULTIPLY", math_(f, a), radius), c.inputs[k])
        n = N("ShaderNodeTexNoise"); n.noise_dimensions = "4D"
        n.inputs["Scale"].default_value = 1; n.inputs["Detail"].default_value = detail
        L(c.outputs[0], n.inputs["Vector"]); L(math_("MULTIPLY", math_("SINE", ay), radius), n.inputs["W"])
        return math_("SUBTRACT", n.outputs["Fac"] if "Fac" in n.outputs else n.outputs[0], 0.5)
    fine, broad = noise(26, 2), noise(1.6, 3)
    col = math_("ADD", math_("ADD", value, math_("MULTIPLY", fine, 0.10 * grain)), math_("MULTIPLY", broad, 0.07 * grain))
    rou = math_("ADD", math_("ADD", rough, math_("MULTIPLY", fine, 0.12 * grain)), math_("MULTIPLY", broad, 0.22 * grain))
    bump = N("ShaderNodeBump"); bump.inputs["Strength"].default_value = 0.35 * grain; bump.inputs["Distance"].default_value = 0.03
    L(fine, bump.inputs["Height"])
    nor = N("ShaderNodeVectorMath"); nor.operation = "MULTIPLY_ADD"
    L(bump.outputs[0], nor.inputs[0]); nor.inputs[1].default_value = nor.inputs[2].default_value = (0.5, 0.5, 0.5)
    emit = N("ShaderNodeEmission"); emit.name = "PASS"
    out = N("ShaderNodeOutputMaterial"); out.name = "OUT"; L(emit.outputs[0], out.inputs[0])
    return m, {"color": col, "roughness": rou, "normal": nor.outputs[0]}

MATS = {k: material(k, *v, 1.0 if k.startswith("panel") else 0.0) for k, v in KINDS.items()}

def add(ob, kind, bevel=0.0, seg=3):
    ob.data.materials.append(MATS[kind][0])
    if bevel:
        mod = ob.modifiers.new("Bevel", "BEVEL"); mod.width = bevel; mod.segments = seg; mod.limit_method = "ANGLE"
    return ob

def box(x, y, w, d, z0, z1, kind, bevel=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=(x + w / 2, y + d / 2, (z0 + z1) / 2))
    ob = bpy.context.object; ob.scale = (w, d, z1 - z0); bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return add(ob, kind, bevel)

box(-TILE / 2, -TILE / 2, 2 * TILE, 2 * TILE, -0.3, 0, "joint")
for i, (x, y, w, d) in enumerate(PANELS):
    kind, g = f"panel{i}", GAP / 2
    if i == GRIP:  # the grip plate: a plain border round low ribs
        box(x + g, y + g, w - GAP, d - GAP, -0.1, THICK - 0.035, kind, 0.08)
        for bx, by, bw, bd in ((x + g, y + g, w - GAP, 0.8), (x + g, y + d - g - 0.8, w - GAP, 0.8),
                               (x + g, y + g, 0.8, d - GAP), (x + w - g - 0.8, y + g, 0.8, d - GAP)):
            box(bx, by, bw, bd, -0.1, THICK, kind, 0.05)
        n = 8; step = (d - GAP - 1.6) / n
        for k in range(n):
            box(x + 1.15, y + g + 0.8 + (k + 0.28) * step, w - 2.3, step * 0.44, 0, THICK, kind, 0.035)
    else:
        box(x + g, y + g, w - GAP, d - GAP, -0.1, THICK, kind, BEVEL)

def render(path, engine="CYCLES", samples=32, raw=True):
    sc.render.engine = engine; sc.cycles.samples = samples; sc.cycles.use_denoising = not raw
    sc.view_settings.view_transform = "Raw" if raw else "Standard"
    sc.render.image_settings.file_format = "PNG"; sc.render.image_settings.color_mode = "RGB"
    sc.render.filepath = path; bpy.ops.render.render(write_still=True)

cam = bpy.data.objects.new("Top", bpy.data.cameras.new("Top")); sc.collection.objects.link(cam)
cam.data.type = "ORTHO"; cam.data.ortho_scale = TILE; cam.location = (TILE / 2, TILE / 2, 10); sc.camera = cam
sc.render.resolution_x = sc.render.resolution_y = RES; sc.render.resolution_percentage = 100
sc.render.dither_intensity = 0
for name in ("color", "roughness", "normal"):
    for m, socks in MATS.values():
        m.node_tree.links.new(socks[name], m.node_tree.nodes["PASS"].inputs["Color"])
    render(os.path.join(OUT, name + ".png"))

# Preview: the baked maps on a plane under a lamp, tinted like the two halves, 3 x 3 tiles each.
for o in list(bpy.data.objects):
    if o.type == "MESH": o.hide_render = True
def shown(name, tint, x):
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; b = nt.nodes["Principled BSDF"]
    uv = nt.nodes.new("ShaderNodeMapping"); uv.inputs["Scale"].default_value = (3, 3, 1)
    nt.links.new(nt.nodes.new("ShaderNodeTexCoord").outputs["UV"], uv.inputs[0])
    def tex(f, space):
        t = nt.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(os.path.join(OUT, f + ".png")); t.image.colorspace_settings.name = space
        nt.links.new(uv.outputs[0], t.inputs[0]); return t.outputs[0]
    mul = nt.nodes.new("ShaderNodeVectorMath"); mul.operation = "MULTIPLY"; mul.inputs[1].default_value = tint
    nt.links.new(tex("color", "sRGB"), mul.inputs[0]); nt.links.new(mul.outputs[0], b.inputs["Base Color"])
    nt.links.new(tex("roughness", "Non-Color"), b.inputs["Roughness"])
    nm = nt.nodes.new("ShaderNodeNormalMap"); nt.links.new(tex("normal", "Non-Color"), nm.inputs["Color"]); nt.links.new(nm.outputs[0], b.inputs["Normal"])
    bpy.ops.mesh.primitive_plane_add(size=60, location=(x, 30, 0)); bpy.context.object.data.materials.append(m)
shown("PreviewOrange", (0.13, 0.065, 0.065), -30); shown("PreviewBlue", (0.04, 0.10, 0.17), 30)
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN")); sun.data.energy = 4; sun.rotation_euler = (0.9, 0.2, 0.5); sc.collection.objects.link(sun)
sc.world = bpy.data.worlds.new("World"); sc.world.use_nodes = True
sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.6, 0.7, 0.9, 1)
eye = bpy.data.objects.new("Eye", bpy.data.cameras.new("Eye")); sc.collection.objects.link(eye)
eye.location = (4, -2, 7); eye.rotation_euler = (math.radians(68), 0, math.radians(8)); eye.data.lens = 24; sc.camera = eye
sc.render.resolution_x, sc.render.resolution_y = 1400, 700
render(os.path.join(OUT, "preview.png"), samples=64, raw=False)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ART, "blender", "arena_floor.blend"), relative_remap=True)
print("ARENA FLOOR done ->", OUT)
