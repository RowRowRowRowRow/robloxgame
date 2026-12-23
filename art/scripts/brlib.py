"""Bomb Rush shared Blender library: palette, material library, bmesh primitives, render/export helpers.
Units: 1 Blender unit = 1 Roblox stud. Blender is Z-up; FBX export converts to Roblox Y-up (-Z forward).
Run headless:  blender -b -P <script>.py
"""
import bpy, bmesh, math, os, sys
from mathutils import Matrix, Vector, Euler

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))

def hexc(h, lin=True):
    h = h.lstrip("#"); r, g, b = (int(h[i:i+2], 16) / 255 for i in (0, 2, 4))
    f = (lambda c: ((c + 0.055) / 1.055) ** 2.4 if c > 0.04045 else c / 12.92) if lin else (lambda c: c)
    return (f(r), f(g), f(b), 1.0)

PAL = dict(
    orange="#FF7138", blue="#38C8FF", green="#B7FF43", violet="#A77BFF", white="#F2EBDD",
    gun="#252C38", steel="#414B5B", gold="#FFD23F", red="#FF3B30", core_dark="#0B0E16",
)
TEAMS = {"orange": PAL["orange"], "blue": PAL["blue"], "green": PAL["green"], "violet": PAL["violet"]}

# ---------------------------------------------------------------- scene / collections
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.unit_settings.system = 'METRIC'; sc.unit_settings.scale_length = 1.0
    return sc

def coll(name, parent=None):
    c = bpy.data.collections.get(name)
    if not c:
        c = bpy.data.collections.new(name)
        (parent or bpy.context.scene.collection).children.link(c)
    return c

# ---------------------------------------------------------------- materials (shared library)
_M = {}
def mat(name, color, metal=0.0, rough=0.5, emit=None, estr=0.0, coat=0.0, alpha=None):
    key = name
    if key in bpy.data.materials: return bpy.data.materials[key]
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    c = hexc(color) if isinstance(color, str) else color
    b.inputs["Base Color"].default_value = c
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    if coat: b.inputs["Coat Weight"].default_value = coat; b.inputs["Coat Roughness"].default_value = 0.15
    if emit:
        b.inputs["Emission Color"].default_value = hexc(emit) if isinstance(emit, str) else emit
        b.inputs["Emission Strength"].default_value = estr
    if alpha is not None:
        b.inputs["Alpha"].default_value = alpha
    m.diffuse_color = c
    return m

def lib():
    """The reusable material library (names are the contract with docs/ASSET_SPECIFICATIONS.md)."""
    M = {}
    M["paint_orange"] = mat("BR_PaintedMetal_Orange", PAL["orange"], 0.15, 0.42, coat=0.4)
    M["paint_blue"] = mat("BR_PaintedMetal_Blue", PAL["blue"], 0.15, 0.42, coat=0.4)
    M["paint_green"] = mat("BR_PaintedMetal_Green", PAL["green"], 0.15, 0.42, coat=0.4)
    M["paint_violet"] = mat("BR_PaintedMetal_Violet", PAL["violet"], 0.15, 0.42, coat=0.4)
    M["paint_white"] = mat("BR_PaintedMetal_WarmWhite", PAL["white"], 0.1, 0.38, coat=0.4)
    M["dark"] = mat("BR_DarkStructural", PAL["gun"], 0.7, 0.45)
    M["steel"] = mat("BR_SteelGrey", PAL["steel"], 0.6, 0.4)
    M["brushed"] = mat("BR_BrushedAccent", "#9AA3B0", 0.9, 0.32)
    M["brass"] = mat("BR_BrassAccent", "#C49C48", 0.9, 0.3)
    M["rubber"] = mat("BR_Rubberized", "#14171E", 0.0, 0.85)
    M["poly_white"] = mat("BR_Polymer_Panel", PAL["white"], 0.0, 0.5)
    M["floor"] = mat("BR_ArenaFloor", "#2E3644", 0.35, 0.55)
    M["floor_orange"] = mat("BR_Floor_Orange", "#5A3A30", 0.35, 0.55)
    M["floor_blue"] = mat("BR_Floor_Blue", "#2F4A5C", 0.35, 0.55)
    M["void"] = mat("BR_CoreDark", PAL["core_dark"], 0.2, 0.3)
    for k, hx, s in (("orange", PAL["orange"], 2.5), ("blue", PAL["blue"], 3), ("green", PAL["green"], 2.5),
                     ("violet", PAL["violet"], 3), ("white", PAL["white"], 4), ("gold", PAL["gold"], 8),
                     ("red", PAL["red"], 8)):
        M["glow_" + k] = mat("BR_Emissive_" + k.capitalize(), hx, 0.0, 0.3, emit=hx, estr=s)
    M["glass"] = mat("BR_EnergyGlass", "#9FE8FF", 0.0, 0.05, emit="#38C8FF", estr=0.4, alpha=0.25)
    M["glass"].blend_method = 'BLEND' if hasattr(M["glass"], "blend_method") else None
    return M

def set_emit(m, color, strength):
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = hexc(color); m.diffuse_color = hexc(color)
    b.inputs["Emission Color"].default_value = hexc(color); b.inputs["Emission Strength"].default_value = strength

# ---------------------------------------------------------------- bmesh primitives (all return bmesh in asset space)
def _xf(bm, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    M = Matrix.Translation(loc) @ Euler(rot, 'XYZ').to_matrix().to_4x4() @ Matrix.Diagonal((*scale, 1))
    bmesh.ops.transform(bm, matrix=M, verts=bm.verts)
    return bm

def _bevel(bm, w, seg=2):
    if w and w > 0:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=w, segments=seg, profile=0.5, affect='EDGES', clamp_overlap=True)

def box(size, loc=(0, 0, 0), rot=(0, 0, 0), bevel=0.0, seg=2):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts: v.co.x *= size[0]; v.co.y *= size[1]; v.co.z *= size[2]
    _bevel(bm, min(bevel, min(size) * 0.45), seg)
    return _xf(bm, loc, rot)

def cyl(r, depth, loc=(0, 0, 0), rot=(0, 0, 0), verts=24, r2=None, bevel=0.0, seg=2, caps=True):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=caps, cap_tris=False, segments=verts, radius1=r, radius2=r if r2 is None else r2, depth=depth)
    _bevel(bm, min(bevel, r * 0.45, depth * 0.45), seg)
    return _xf(bm, loc, rot)

def sphere(r, loc=(0, 0, 0), segs=24, rings=12):
    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=r)
    return _xf(bm, loc)

def torus(R, r, loc=(0, 0, 0), rot=(0, 0, 0), major=48, minor=10, squash=1.0):
    """Ring around local Z. squash scales the tube along Z (flat bands)."""
    bm = bmesh.new(); rings = []
    for i in range(major):
        a = 2 * math.pi * i / major; ca, sa = math.cos(a), math.sin(a); ring = []
        for j in range(minor):
            b = 2 * math.pi * j / minor
            rr = R + r * math.cos(b)
            ring.append(bm.verts.new((rr * ca, rr * sa, r * math.sin(b) * squash)))
        rings.append(ring)
    for i in range(major):
        for j in range(minor):
            a, b = rings[i], rings[(i + 1) % major]
            bm.faces.new((a[j], b[j], b[(j + 1) % minor], a[(j + 1) % minor]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return _xf(bm, loc, rot)

def band(r_out, r_in, h, loc=(0, 0, 0), rot=(0, 0, 0), verts=48, a0=0.0, a1=2 * math.pi, bevel=0.0, seg=2):
    """Flat annulus / annular sector extruded along local Z (centred). Chunky ring segments."""
    bm = bmesh.new(); full = abs(a1 - a0 - 2 * math.pi) < 1e-6
    n = verts if full else max(2, int(verts * (a1 - a0) / (2 * math.pi)))
    cnt = n if full else n + 1
    top_o, top_i, bot_o, bot_i = [], [], [], []
    for i in range(cnt):
        a = a0 + (a1 - a0) * i / n; c, s = math.cos(a), math.sin(a)
        top_o.append(bm.verts.new((r_out * c, r_out * s, h / 2))); top_i.append(bm.verts.new((r_in * c, r_in * s, h / 2)))
        bot_o.append(bm.verts.new((r_out * c, r_out * s, -h / 2))); bot_i.append(bm.verts.new((r_in * c, r_in * s, -h / 2)))
    rng = range(cnt) if full else range(cnt - 1)
    for i in rng:
        j = (i + 1) % cnt
        bm.faces.new((top_o[i], top_o[j], top_i[j], top_i[i]))
        bm.faces.new((bot_i[i], bot_i[j], bot_o[j], bot_o[i]))
        bm.faces.new((bot_o[i], bot_o[j], top_o[j], top_o[i]))
        bm.faces.new((top_i[i], top_i[j], bot_i[j], bot_i[i]))
    if not full:
        bm.faces.new((bot_o[0], top_o[0], top_i[0], bot_i[0]))
        bm.faces.new((top_o[-1], bot_o[-1], bot_i[-1], top_i[-1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    _bevel(bm, min(bevel, h * 0.45, (r_out - r_in) * 0.45), seg)
    return _xf(bm, loc, rot)

def merge(*bms):
    out = bmesh.new()
    for b in bms:
        me = bpy.data.meshes.new("tmp"); b.to_mesh(me); out.from_mesh(me); bpy.data.meshes.remove(me); b.free()
    return out

def finish(bm, name, material, collection, pivot=(0, 0, 0), sharp_deg=32, parent=None, weld=True, recalc=True):
    """Bake bm (asset space) into an object: origin at `pivot`, no rotation/scale left on the object."""
    if weld: bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
    if recalc: bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    lim = math.radians(sharp_deg)
    for e in bm.edges:
        if len(e.link_faces) == 2 and e.calc_face_angle(0) > lim: e.smooth = False
        else: e.smooth = True
    for f in bm.faces: f.smooth = True
    p = Vector(pivot)
    bmesh.ops.translate(bm, vec=-p, verts=bm.verts)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(name, me); ob.location = p
    if material: me.materials.append(material)
    collection.objects.link(ob)
    if parent:  # plain local offset (no parent-inverse matrix): survives append/rotate/scale
        ob.parent = parent; ob.location = p - parent.location
    return ob

def empty(name, loc, collection, kind='PLAIN_AXES', size=0.3, parent=None):
    e = bpy.data.objects.new(name, None); e.empty_display_type = kind; e.empty_display_size = size
    e.location = loc; collection.objects.link(e)
    if parent: e.parent = parent; e.location = Vector(loc) - parent.location
    return e

def stats(objs):
    tris = 0
    for o in objs:
        if o.type == 'MESH':
            o.data.calc_loop_triangles(); tris += len(o.data.loop_triangles)
    return tris

# ---------------------------------------------------------------- render
def world(top="#2B3350", bottom="#10131C", strength=1.0):
    w = bpy.data.worlds.new("W"); bpy.context.scene.world = w; w.use_nodes = True
    nt = w.node_tree; nt.nodes.clear()
    tc = nt.nodes.new("ShaderNodeTexCoord"); sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    ramp = nt.nodes.new("ShaderNodeValToRGB"); bg = nt.nodes.new("ShaderNodeBackground"); out = nt.nodes.new("ShaderNodeOutputWorld")
    nt.links.new(tc.outputs["Generated"], sep.inputs[0])
    mr = nt.nodes.new("ShaderNodeMapRange"); mr.inputs[1].default_value = 0.0; mr.inputs[2].default_value = 1.0
    nt.links.new(sep.outputs["Z"], mr.inputs[0]); nt.links.new(mr.outputs[0], ramp.inputs[0])
    ramp.color_ramp.elements[0].color = hexc(bottom); ramp.color_ramp.elements[1].color = hexc(top)
    nt.links.new(ramp.outputs[0], bg.inputs[0]); bg.inputs[1].default_value = strength
    nt.links.new(bg.outputs[0], out.inputs[0])

def sun(rot_deg, energy=3, color=(1, 0.93, 0.85), name="Sun"):
    d = bpy.data.lights.new(name, 'SUN'); d.energy = energy; d.color = color
    o = bpy.data.objects.new(name, d); o.rotation_euler = [math.radians(a) for a in rot_deg]
    bpy.context.scene.collection.objects.link(o); return o

def area(loc, target, energy, size, color=(1, 1, 1), name="Area"):
    d = bpy.data.lights.new(name, 'AREA'); d.energy = energy; d.size = size; d.color = color
    o = bpy.data.objects.new(name, d); o.location = loc
    bpy.context.scene.collection.objects.link(o); look_at(o, target); return o

def look_at(obj, target, roll=0.0):
    d = Vector(target) - obj.location
    obj.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()

def camera(loc, target, fov_deg=35, name="Cam", lens=None, sensor_fit_vertical=False):
    c = bpy.data.cameras.new(name); c.lens_unit = 'FOV'; c.angle = math.radians(fov_deg)
    if sensor_fit_vertical: c.sensor_fit = 'VERTICAL'
    c.clip_end = 2000
    o = bpy.data.objects.new(name, c); o.location = loc
    bpy.context.scene.collection.objects.link(o); look_at(o, target)
    return o

def render(path, cam, res=(1280, 720), samples=48, engine='CYCLES', bloom=True):
    sc = bpy.context.scene; sc.camera = cam
    sc.render.resolution_x, sc.render.resolution_y = res; sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = 'PNG'
    sc.render.engine = engine
    if engine == 'CYCLES':
        sc.cycles.samples = samples; sc.cycles.device = 'CPU'
        sc.cycles.use_denoising = True
        sc.cycles.max_bounces = 6
        try: sc.cycles.use_adaptive_sampling = True
        except Exception: pass
    sc.view_settings.view_transform = 'Standard'  # closest to Roblox Neon: keeps team hues saturated (AgX pushed orange glow to yellow)
    try: sc.view_settings.look = 'None'
    except Exception: pass
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    return path

def export_fbx(path, objs, flush=False):
    if flush:  # no two looks on the same plane: they flicker in game (scene pieces standing still, transforms applied)
        import unfight
        found, left, _ = unfight.separate([o for o in objs if o.type == 'MESH'])
        print("  flush faces lifted: %d, left: %d" % (found, left))
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, global_scale=1.0, apply_unit_scale=True,
                             apply_scale_options='FBX_SCALE_NONE', axis_forward='-Z', axis_up='Y',
                             object_types={'MESH', 'EMPTY'}, mesh_smooth_type='EDGE', add_leaf_bones=False,
                             bake_anim=False, path_mode='COPY', embed_textures=False)

def save(path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=path)

# ---------------------------------------------------------------- studio helpers
def studio(floor_r=14, floor_z=0.0, floor_color="#1A1F2A", key=(8, -9, 9), tgt=(0, 0, 1)):
    """Shared product-shot setup: dark stage disc, soft three-point lighting, gradient world."""
    rc = coll("RenderOnly")
    M = lib()
    bm = cyl(floor_r, 0.3, loc=(0, 0, floor_z - 0.15), verts=96)
    fl = finish(bm, "Stage", mat("BR_Stage", floor_color, 0.2, 0.5), rc)
    world("#33406A", "#0E1118", 0.9)
    k = area(key, tgt, 2600, 10, (1.0, 0.94, 0.86), "Key"); rc.objects.link(k); bpy.context.scene.collection.objects.unlink(k)
    r = area((-9, 8, 7), tgt, 1800, 10, (0.55, 0.75, 1.0), "RimBlue"); rc.objects.link(r); bpy.context.scene.collection.objects.unlink(r)
    f = area((-8, -7, 3), tgt, 700, 8, (1.0, 0.8, 0.7), "Fill"); rc.objects.link(f); bpy.context.scene.collection.objects.unlink(f)
    return fl

def contact_sheet(paths, out, cols=3, cell=(640, 360)):
    from PIL import Image
    rows = (len(paths) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * cell[0], rows * cell[1]))
    for i, p in enumerate(paths):
        im = Image.open(p).convert("RGB"); im.thumbnail(cell)
        sheet.paste(im, ((i % cols) * cell[0], (i // cols) * cell[1]))
    sheet.save(out)
