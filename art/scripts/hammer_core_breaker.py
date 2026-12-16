"""Core Breaker | Crucible Works, day seven.

blender --background --factory-startup --python art/scripts/hammer_core_breaker.py
Optional after -- : check, asset, or one or more shot names. Add draft for proofs.
One unit is a stud. The shaft runs up Z, impact towards +Y, pivot at the origin.
"""
import sys
import os
from math import cos, sin, pi, radians, tan
from collections import defaultdict
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import bmesh
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
import brlib as br
import hammer

ART = Path(br.ROOT)
OUT = ART / "renders/core_breaker"
BLEND = ART / "blender/hammer_core_breaker.blend"
FBX = ART / "exports/hammer/BR_Hammer_CoreBreaker.fbx"
H = hammer.TOP
ORBIT = Vector((0, -.075, H))
OCT = (pi / 2, pi / 8, 0)
UP = (0, 0, pi / 8)
IDENTITY = Matrix.Identity(4)
PREFIX = "BR_HammerCB_"


def bounds(objects):
    points = [v.co for o in objects for v in o.data.vertices]
    return tuple((min(p[k] for p in points), max(p[k] for p in points)) for k in range(3))


def bridge(mesh, a, b):
    for i in range(len(a)):
        mesh.faces.new((a[i - 1], a[i], b[i], b[i - 1]))


def loft(sections):
    """Sweep a closed section. Explicit chamfers keep the bevel budget predictable."""
    mesh = bmesh.new()
    last = None
    for section in sections:
        ring = [mesh.verts.new(p) for p in section]
        if last:
            bridge(mesh, last, ring)
        else:
            mesh.faces.new(ring[::-1])
        last = ring
    mesh.faces.new(last)
    return mesh


def axial(*rows, cut=.55):
    corners = [(1, cut), (cut, 1), (-cut, 1), (-1, cut),
               (-1, -cut), (-cut, -1), (cut, -1), (1, -cut)]
    return loft([[(x * w, y, H + z * h) for x, z in corners] for y, w, h in rows])


def cheek(profile, width, x=0, bevel=.04):
    """Extrude a side elevation in head coordinates along the axle."""
    bm = loft([[(u, y, H + z) for y, z in profile] for u in (x - width / 2, x + width / 2)])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    if bevel:
        br._bevel(bm, bevel, 1)
    return bm


def dial(r, y, depth, n=8, bevel=0):
    return br.cyl(r, depth, (0, y, H), OCT, n, bevel=bevel, seg=1)


def fracture(sector, first, last):
    """A piece of a split spherical casing. Both sides of each fault follow the
    same zigzag stations, with more daylight between them towards the nose.
    The rolled-under perimeter meets the luminous sphere below the surface.
    """
    bm = bmesh.new()
    latitudes = [-68, -49, -30, -19, -5, 13, 29, 44, 66]
    ridge = [-5, 6, 1, 7, -15, 10, 0, 15, 9]
    gap = [4, 3, 3.5, 4, 5, 7.5, 8, 10, 12]
    meridians = [0, 63, 118, 180, 243, 298, 360]
    rows = []
    for i in range(first, last + 1):
        def seam(k):
            return meridians[k] + ridge[i] * (1 if k % 3 == 0 else -.36)

        a, b = seam(sector) + gap[i], seam(sector + 1) - gap[i]
        row = []
        for j in range(4):
            longitude = radians(a + (b - a) * j / 3)
            lat = latitudes[i]
            if i == 4 and sector in (3, 5):
                # Return the fault under the ball, visible above the upper glove.
                u = j if sector == 3 else 3-j
                lat += [0, .5, 7, -1][u] + (5 if first == 4 else -5)
                # Follow the bend of the neighbouring plate at the fork.
                if u == 0:
                    longitude += radians(8 if first == 4 else 7) * (1 if sector == 3 else -1)
            if i == 5 and (first == 5 or last == 5):
                lat += [0, -6.5, 4.8, 0][j] * (1 if sector == 0 else -1)
                lat += 4.2 if first == 5 else -4.2
            if i == 2:
                lat += [0, -6, 5, 0][j] * (-1 if sector % 2 else 1)
                lat += 3.6 if first else -3.6
            lat = radians(lat)
            unit = Vector((cos(lat) * cos(longitude), sin(lat), cos(lat) * sin(longitude)))
            r = .942 + (.018 if sector in (0, 2, 4) else 0) + (.015 if first else 0)
            row.append(bm.verts.new(ORBIT + r * unit))
        if rows:
            for j in range(3):
                bm.faces.new((rows[-1][j], rows[-1][j+1], row[j+1], row[j]))
        rows.append(row)
    rim = rows[0] + [r[-1] for r in rows[1:-1]] + rows[-1][::-1] + [r[0] for r in rows[-2:0:-1]]
    inside = [bm.verts.new(ORBIT + (v.co - ORBIT).normalized() * .765) for v in rim]
    bridge(bm, rim, inside)
    center = bm.verts.new(ORBIT + sum((v.co - ORBIT for v in inside), Vector()).normalized() * .715)
    for i in range(len(inside)):
        bm.faces.new((center, inside[i], inside[i-1]))
    return bm


def build(team="blue"):
    # Build the reference in memory only. Reuse its exact shaft, grip, pommel and sockets.
    mats, standard, proxy = hammer.build("orange")
    bpy.context.preferences.filepaths.save_version = 0
    std_count = br.stats(standard)
    std_bound = bounds(standard[5:])
    std_shell = bounds([standard[5]])
    print("STANDARD", std_count, std_bound, std_shell)
    c = standard[0].users_collection[0]
    c.name = "Core Breaker"
    parts = []
    for ob in standard[:3]:
        ob.name = ob.data.name = ob.name.replace("BR_Hammer_", PREFIX)
        parts.append(ob)
    pieces = defaultdict(list)
    roles = {}

    def add(name, mat, *meshes):
        assert roles.setdefault(name, mat) == mat
        pieces[name].extend(meshes)

    for ob, name, mat in [(standard[3], "HeadGlow", "glow_" + team),
                          (standard[4], "Hardware", "brushed")]:
        mesh = bmesh.new()
        mesh.from_mesh(ob.data)
        add(name, mat, mesh)
    for ob in standard[3:] + [proxy]:
        bpy.data.objects.remove(ob, do_unlink=True)

    def steel(*pieces):
        add("Cradle", "steel", *pieces)

    def dark(*pieces):
        add("Cage", "dark", *pieces)

    def bright(*pieces):
        add("Hardware", "brushed", *pieces)

    def enamel(*pieces):
        add("Armour", "paint_white", *pieces)

    def paint(*pieces):
        add("Livery", "paint_" + team, *pieces)

    def light(*pieces):
        add("HeadGlow", "glow_" + team, *pieces)

    # Separate pressure plates over a single continuous light source.
    add("Core", "glow_gold", br.sphere(.863, ORBIT, segs=16, rings=10))
    for k in range(6):
        add("Shards", "dark", fracture(k, 0, 2))
        if k in (0, 2):
            add("Shards", "dark", fracture(k, 2, 5), fracture(k, 5, 8))
        elif k in (3, 5):
            add("Shards", "dark", fracture(k, 2, 4), fracture(k, 4, 8))
        else:
            add("Shards", "dark", fracture(k, 2, 8))

    # The pair of socket flanges sets the Head bounds used by ViewModel's upper fist.
    lip = std_shell[2][1] - H
    add("HeadShell", "dark",
        axial((.59, .46, .46), (.72, .61, lip), (.8, .61, lip), (.865, .53, .61)),
        dial(.485, -.918, .18, bevel=.045))
    steel(dial(.57, .95, .36, bevel=.055))
    light(dial(.593, .942, .13))
    bright(dial(.645, 1.044, .08))

    # A flared shoe with a flat rubber tread, an inset team ring and a cast number seven.
    dark(axial((1.04, .67, .73), (1.135, .943, 1.082), (1.25, .97, 1.11)))
    paint(axial((1.12, .88, 1.045), (1.2, 1.03, 1.18), (1.36, 1.03, 1.18),
                (1.4, .986, 1.12)))
    add("Bumper", "rubber", axial((1.34, .94, 1.09), (1.405, .994, 1.145),
                                   (1.516, .994, 1.145), (1.57, .93, 1.081)))
    bright(br.band(.798, .733, .065, (0, 1.556, H), (pi/2, 0, 0), 24))
    add("FaceGlow", "glow_" + team,
        br.band(.677, .517, .073, (0, 1.555, H), (pi/2, 0, 0), 24))
    dark(dial(.489, 1.559, .09, bevel=.027))
    seven = [(-.23, .26), (.256, .26), (.233, .155), (-.038, -.277),
             (-.207, -.277), (.047, .128), (-.26, .128)]
    enamel(loft([[(-x, y, H+z) for x, z in seven] for y in (1.59, 1.625)]))
    for sign in (-1, 1):
        enamel(br.box((.77, .22, .14), (0, 1.282, H + sign * 1.156), bevel=.034, seg=1))
        for z in (-.795, .795):
            bright(br.cyl(.078, .061, (.61 * sign, 1.557, H + z), OCT, 6))

    # Continuous deep C rib. The open space behind the sphere must survive icon scale.
    dark(cheek([(.48, -1.01), (.26, -1.22), (-.53, -1.22), (-1.28, -.88),
                (-1.617, -.35), (-1.617, .51), (-1.04, 1.15), (-.45, 1.394),
                (-.08, 1.32), (.072, .86), (-.25, .83), (-.38, 1.085),
                (-.9, .905), (-1.327, .39), (-1.327, -.283), (-1.09, -.625),
                (-.46, -.89), (.22, -.735)], .59, bevel=.056))
    paint(cheek([(-1.65, -.36), (-1.65, .53), (-1.08, 1.178), (-.73, 1.314),
                 (-.634, 1.047), (-.91, .905), (-1.34, .39), (-1.34, -.32)],
                .706, bevel=.047))
    enamel(cheek([(-.6, 1.352), (-.42, 1.432), (-.012, 1.353), (.148, .917),
                  (.093, .8), (-.194, .83), (-.365, 1.088), (-.56, 1.16)], .766, bevel=.045))
    # Rear keeper, recessed signal and side trunnions.
    steel(br.box((.8, .37, .583), (0, -1.485, H-.035), bevel=.079, seg=1))
    light(br.box((.822, .214, .141), (0, -1.568, H-.035), bevel=.019, seg=1))
    for s in (-1, 1):
        for x, r, d, fn in [(.361, .16, .116, dark), (.425, .108, .047, bright)]:
            fn(br.cyl(r, d, (s*x, -1.206, H+.772), (0, pi/2, 0), 8))

    # Socket flares into the lower fork and two armoured cheeks grip the shell.
    dark(br.cyl(.305, .515, (0, 0, H-1.076), UP, 8, r2=.482, bevel=.034, seg=1))
    bright(br.cyl(.365, .119, (0, 0, H-1.275), UP, 8, bevel=.024, seg=1))
    light(br.cyl(.38, .111, (0, 0, H-1.166), UP, 8))
    steel(cheek([(-.49, -1.11), (.27, -1.19), (.865, -.59), (.799, -.304),
                 (.51, -.435), (.039, -.834), (-.53, -.707)], .8, bevel=.06))
    for s in (-1, 1):
        paint(cheek([(-.793, -.606), (-.47, -1.052), (.225, -1.079), (.551, -.769),
                     (.488, -.548), (.28, -.577), (.08, -.792), (-.385, -.752),
                     (-.59, -.49)], .246, s*.462, .036))
        enamel(cheek([(-.783, -.648), (-.542, -.788), (-.32, -.586), (-.346, -.328),
                      (-.536, -.24), (-.763, -.371)], .339, s*.609, .044))
        for x, r, d, fn in [(.785, .154, .065, dark), (.82, .096, .062, bright)]:
            fn(br.cyl(r, d, (s*x, -.525, H-.488), (0, pi/2, 0), 8))
        for i in range(3):
            enamel(br.box((.036, .064, .158), (s*.582, -.316+i*.134, H-.918),
                          rot=(-.48, 0, 0)))

    for name, meshes in pieces.items():
        bm = br.merge(*meshes)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        ob = br.finish(bm, PREFIX+name, mats[roles[name]], c, weld=False,
                       sharp_deg=42 if name == "Shards" else 31)
        parts.append(ob)
    bpy.context.view_layer.update()
    return parts, std_count, std_bound, std_shell


def audit(parts, std_count, std_bound, std_shell):
    count = br.stats(parts)
    print("CORE BREAKER", len(parts), count, "LIMIT", 1.5 * std_count)
    for ob in parts:
        m = ob.data
        print(ob.name, m.materials[0].name, br.stats([ob]), bounds([ob]))
        assert ob.matrix_world == IDENTITY and len(m.materials) == 1
        assert not m.validate() and min(t.area for t in m.loop_triangles) > 1e-9, ob.name
        bm = bmesh.new()
        bm.from_mesh(m)
        assert all(e.is_manifold and e.is_contiguous for e in bm.edges), ob.name
        assert all(v.is_manifold for v in bm.verts) and bm.calc_volume(signed=True) > 0, ob.name
        bm.free()
        if ob.name == PREFIX+"Shards":
            # Fracture edges must not cross even where two branches meet.
            tris = [tuple(t.vertices) for t in m.loop_triangles]
            tree = BVHTree.FromPolygons([v.co for v in m.vertices], tris, all_triangles=True)
            assert not any(set(tris[i]).isdisjoint(tris[j]) for i, j in tree.overlap(tree))
        assert br.stats([ob]) < 10000
    # Head-only bounds exclude the five inherited handle details, including the
    # shaft collars and pommel light packed with the corresponding head materials.
    head = [v.co for o in parts[3:] for v in o.data.vertices if v.co.z > 1]
    box = [(min(p[i] for p in head), max(p[i] for p in head)) for i in range(3)]
    print("HEAD", box, "TOTAL", bounds(parts), flush=True)
    for i, (a, b) in enumerate(zip(box, std_bound)):
        center = H if i == 2 else 0
        assert all(abs(u-center) <= 1.15 * abs(v-center) for u, v in zip(a, b))
    shell = bpy.data.objects[PREFIX+"HeadShell"]
    assert all(abs(a-b) < 1e-5 for a,b in zip(bounds([shell])[2], std_shell[2]))
    assert len(parts) <= 14 and count <= std_count * 1.5


def export(parts):
    sc = bpy.context.scene
    markers = [o for o in sc.objects if o.type == 'EMPTY']
    assert {o.name for o in markers} == {"Attach_Grip", "Attach_Handle_Butt", "Attach_Head_Impact"}
    br.export_fbx(str(FBX), parts + markers)
    bpy.ops.object.select_all(action='DESELECT')
    bpy.context.view_layer.objects.active = parts[0]
    sc.render.filepath = "//../renders/core_breaker/"
    for area in bpy.context.screen.areas:
        if area.type == 'VIEW_3D':
            vp = area.spaces.active
            vp.overlay.show_overlays = False
            vp.shading.color_type = 'MATERIAL'
            vp.region_3d.view_location = (0, 0, .65)
            vp.region_3d.view_distance = 10
            vp.region_3d.view_rotation = Vector((-7, -3.6, -2)).to_track_quat('-Z', 'Y')
    br.save(str(BLEND))
    # The render set is added after saving. Only the prop and three sockets go into the FBX.
    return ({o.name: (br.stats([o]), o.data.materials[0].name, bounds([o])) for o in parts},
            {o.name: o.location.copy() for o in markers})


def roundtrip(expected, sockets):
    sc = br.reset()
    bpy.ops.import_scene.fbx(filepath=str(FBX), use_anim=False)
    bpy.context.view_layer.update()
    assert {ob.name for ob in sc.objects} == set(expected) | set(sockets)
    for ob in sc.objects:
        if ob.name in sockets:
            assert (ob.matrix_world.translation - sockets[ob.name]).length < .0001
            continue
        count, material, box = expected[ob.name]
        assert ob.matrix_world.translation.length < .0001
        assert br.stats([ob]) == count and len(ob.data.materials) == 1
        assert ob.data.materials[0].name == material
        ob.data.transform(ob.matrix_world)
        assert all(abs(u-v) < .0001 for a,b in zip(bounds([ob]), box) for u,v in zip(a,b))
        assert not ob.data.validate() and min(t.area for t in ob.data.loop_triangles) > 1e-9
    print("ROUNDTRIP", len(expected), "meshes and", len(sockets), "attachments OK", flush=True)


def lighting(target=(0, 0, 1.65)):
    br.world("#687995", "#313951", .67)
    for name, loc, power, width, height, rgb in [
        ("Softbox", (4, 3, 8), 755, 5, 3, (1, .93, .83)),
        ("Bounce", (6, -4, .2), 480, 4, 6, (.54, .73, 1)),
        ("Edge", (-4, -2, 5), 1100, 2, 6, (.42, .67, 1)),
        ("Kicker", (-3, 5, .4), 470, 2, 5, (1, .79, .62)),
        ("Grip rim", (-2, -2, -1.7), 375, 1.5, 4, (.38, .65, 1)),
        ("Strip", (1, -5, 6), 490, 4, 1, (1, .94, .84))
    ]:
        panel = br.area(loc, target, power, width, rgb, name)
        panel.data.shape = 'RECTANGLE'
        panel.data.size_y = height


def bloom():
    tree = bpy.data.node_groups.new("Arena bloom", "CompositorNodeTree")
    tree.interface.new_socket(name="Image", in_out="OUTPUT", socket_type="NodeSocketColor")
    scene = bpy.context.scene
    scene.compositing_node_group = tree
    src = tree.nodes.new("CompositorNodeRLayers")
    src.scene = scene
    glare = tree.nodes.new("CompositorNodeGlare")
    glare.inputs["Type"].default_value = "Fog Glow"
    glare.inputs["Size"].default_value = .66
    glare.inputs["Threshold"].default_value = 1.55
    glare.inputs["Strength"].default_value = .58
    out = tree.nodes.new("NodeGroupOutput")
    src.location.x, out.location.x = -320, 340
    tree.links.new(src.outputs["Image"], glare.inputs["Image"])
    tree.links.new(glare.outputs["Image"], out.inputs[0])


def flat(name, color, power=1):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    shader = nt.nodes.new("ShaderNodeEmission")
    shader.inputs[0].default_value = br.hexc(color)
    shader.inputs[1].default_value = power
    nt.links.new(shader.outputs[0], nt.nodes["Material Output"].inputs[0])
    return mat


def backdrop(cam):
    """Out-of-focus banks of seats, track lights and floodlight arrays behind the product."""
    c = br.coll("Render only")
    d = 24
    width = d * cam.data.sensor_width / cam.data.lens
    frame = (cam.matrix_world @ Matrix.Translation((width*cam.data.shift_x,
             width*cam.data.shift_y, -d)) @ Matrix.Rotation(.19, 4, 'Z'))
    def panel(mat, x, y, w, h, z):
        ob = br.finish(br.box((w, h, .03)), "Stand", mat, c)
        ob.matrix_world = frame @ Matrix.Translation((x,y,z))
        ob.visible_diffuse = ob.visible_glossy = ob.visible_shadow = False
        return ob
    night = flat("Dusk", "#324565")
    wall = flat("Rail", "#1B2538")
    deck = flat("Tier", "#28354B")
    cyan = flat("Blue lane", "#238BD1", 1.22)
    amber = flat("Orange lane", "#E77B41", 1.12)
    lamp = flat("Floodlight", "#B2D3FF", 2.4)
    panel(night, 0, 0, 45, 42, -1)
    nt = night.node_tree
    tex = nt.nodes.new("ShaderNodeTexCoord")
    dist = nt.nodes.new("ShaderNodeVectorMath")
    dist.operation = 'DISTANCE'
    dist.inputs[1].default_value = (.49, .535, 1)
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = br.hexc("#586F92")
    ramp.color_ramp.elements[1].color = br.hexc("#141729")
    ramp.color_ramp.elements[1].position = .287
    nt.links.new(tex.outputs["Generated"], dist.inputs[0])
    nt.links.new(dist.outputs["Value"], ramp.inputs[0])
    nt.links.new(ramp.outputs[0], nt.nodes["Emission"].inputs[0])
    panel(wall, 0, -13.55, 46, 20, 0)
    for y in (-3.63, -5.45, -7.5):
        panel(deck, 0, y, 42, .44, .15)
        for j in range(-7, 7):
            panel(cyan if j < 0 else amber, j*2.1+1, y+.17, 1.88, .084, .25)
            for k in range(3):
                panel(deck, j*2.1+.22+k*.23, y+.58, .13, .13, .22)
    for x, h in [(-6.65, 3.7), (7.9, 3.45)]:
        panel(wall, x, h-4, .44, 8, .3)
        panel(wall, x, h, 2.85, 1.16, .4)
        for i in range(6):
            for j in range(2):
                panel(lamp, x+(i-2.5)*.42, h+(j-.5)*.44, .255, .255, .55)
    cam.data.dof.use_dof = True
    cam.data.dof.focus_distance = (cam.location - ORBIT).length - .38
    cam.data.dof.aperture_fstop = .64
    cam.data.dof.aperture_blades = 8


def setup_render(cam, size, samples, draft=False):
    sc = bpy.context.scene
    sc.camera = cam
    sc.render.engine = 'CYCLES'
    sc.render.compositor_device = 'CPU'
    sc.render.compositor_denoise_device = 'CPU'
    sc.cycles.samples = 4 if draft else samples
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 4
    sc.cycles.use_adaptive_sampling = True
    sc.cycles.adaptive_threshold = .035
    sc.render.resolution_x, sc.render.resolution_y = size
    sc.render.resolution_percentage = 42 if draft else 100
    sc.render.image_settings.file_format = 'PNG'
    sc.render.image_settings.color_mode = 'RGB'
    sc.view_settings.view_transform = 'Khronos PBR Neutral'
    sc.view_settings.exposure = -.35
    return sc


def shoot(name, cam, size, draft, samples=16):
    sc = setup_render(cam, size, samples, draft)
    sc.render.filepath = str(OUT / (name + ".png"))
    bpy.ops.render.render(write_still=True)


def hero_camera(parts, size):
    # Fit the complete prop by projecting its geometry, without changing its frame.
    c = br.camera((6.85, 4.45, 4.25), (0, 0, 1.4), 38, "Hero")
    c.rotation_euler.rotate_axis("Z", radians(41))
    bpy.context.view_layer.update()
    mat = c.matrix_world.inverted()
    pts = [mat @ v.co for o in parts for v in o.data.vertices]
    (l, r), (b, t) = [(min(vals), max(vals)) for vals in
                      [[v[k]/-v.z for v in pts] for k in (0, 1)]]
    span = max(r-l, (t-b) * size[0] / size[1]) / .875
    c.data.lens = c.data.sensor_width / span
    c.data.shift_x = (r+l) / (2*span)
    c.data.shift_y = (t+b) / (2*span)
    return c


def append(filename, prefixes):
    with bpy.data.libraries.load(str(ART / "blender" / filename), link=False) as (src, dst):
        dst.objects = [n for n in src.objects if n.startswith(prefixes) and "Collision" not in n]
    for ob in dst.objects:
        bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.update()
    return dst.objects


def label(text, x, z, height, ink):
    face = Path("C:/Windows/Fonts/seguibl.ttf")
    font = bpy.data.curves.new("Specimen", 'FONT')
    if face.exists():
        font.font = bpy.data.fonts.load(str(face), check_existing=True)
    font.body = text
    font.align_x = 'CENTER'
    font.align_y = 'CENTER'
    font.size = height
    font.space_character = 1.08
    font.materials.append(ink)
    ob = bpy.data.objects.new(text, font)
    bpy.context.scene.collection.objects.link(ob)
    ob.location = (x, -4, z)
    ob.rotation_euler.x = pi/2
    ob.visible_shadow = ob.visible_glossy = ob.visible_diffuse = False


def show(group, x, yaw, z=0, scale=1, pitch=0, ink=None, head_only=False):
    transform = (Matrix.Translation((x, 0, z)) @ Matrix.Rotation(radians(pitch), 4, 'X')
                 @ Matrix.Rotation(radians(yaw), 4, 'Z') @ Matrix.Scale(scale, 4))
    for ob in group:
        clone = ob.copy()
        if head_only and ob.name in (PREFIX+"Hardware", PREFIX+"HeadGlow"):
            clone.data = ob.data.copy()
            bm = bmesh.new()
            bm.from_mesh(clone.data)
            bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < 1], context='VERTS')
            bm.to_mesh(clone.data)
            bm.free()
        clone.hide_render = False
        clone.matrix_world = transform
        if ink:
            clone.material_slots[0].link = 'OBJECT'
            clone.material_slots[0].material = ink
        bpy.context.scene.collection.objects.link(clone)


def sheet(name, draft):
    parts = build("blue" if name == "views" else "orange")[0]
    original = append("hammer.blend", "BR_Hammer_")
    assert br.stats(original) == 3360
    for ob in parts + original:
        ob.hide_render = True
    cam = br.camera((0, -30, .48), (0, 0, .48), name="Orthographic")
    cam.data.type = 'ORTHO'
    span = 8.65
    width = 15.2 if name == "views" else 10
    cam.data.ortho_scale = width
    size = (round(192 * width), round(192 * span))
    if name == "silhouette":
        width, size = 10, (2000, 1730)
        black = flat("Silhouette", "#000000")
        ink = flat("Caption", "#313A4B")
        br.world("#FFFFFF", "#FFFFFF")
        for x, group, text in [(-2.25, original, "STANDARD"), (2.25, parts, "CORE BREAKER")]:
            show(group, x, -90, .06, ink=black)
            label(text, x, -3.326, .29, ink)
            low, high = bounds(group)[2]
            ratio = 60 * width / size[0] / (high-low)
            show(group, .59 if x > 0 else -.59, -90, -3.325 - ratio*(high+low)/2, ratio, ink=black)
        label("60 PX", 0, -3.326, .19, ink)
        sc = setup_render(cam, size, 4, draft)
        sc.view_settings.view_transform = 'Standard'
        sc.view_settings.exposure = 0
        sc.cycles.use_denoising = False
        sc.render.dither_intensity = 0
        sc.render.filter_size = .65
        sc.render.filepath = str(OUT / "silhouette.png")
        bpy.ops.render.render(write_still=True)
        return
    br.world("#414F6B", "#131B2C", .95)
    br.area((2, -6, 8), (0, 0, 1.2), 1420, 8, (1, .94, .86))
    br.area((-4, -5, .2), (0, 0, 1.4), 740, 6, (.64, .79, 1))
    br.area((0, 2, 5), (0, 0, 1.6), 1630, 7, (.52, .75, 1))
    edge = br.area((0, 1.45, -2.8), (0, 0, -1.5), 415, 13, (.55, .73, 1))
    edge.data.shape = 'RECTANGLE'
    edge.data.size_y = 1
    br.area((7, -3, -.8), (0, 0, .6), 460, 5, (1, .78, .65))
    br.finish(br.box((27, .2, 13), (0, 6.8, 0)), "Backdrop",
              br.mat("Slate", "#394761", 0, 1), br.coll("Review"))
    ink = flat("Warm white", "#F2EBDD", 1.35)
    bloom()
    if name == "compare":
        for x, group, text in [(-2.21, original, "STANDARD"), (2.21, parts, "CORE BREAKER")]:
            show(group, x, -119, pitch=9)
            label(text, x, -3.302, .32, ink)
    else:
        for x, yaw, text in [(-5.65, 180, "FRONT"), (-2.08, -90, "SIDE"), (1.42, 0, "BACK")]:
            show(parts, x, yaw)
            label(text, x, -3.30, .31, ink)
        show(parts, 5.245, -90, 2.93, pitch=90)
        label("TOP", 5.245, 1.316, .31, ink)
        # Rear three-quarter detail underneath the plan, cropped at the socket.
        head = [ob for ob in parts[3:]]
        show(head, 5.245, -56, -H-1.23, pitch=15, head_only=True)
        label("REAR DETAIL", 5.245, -3.30, .31, ink)
    shoot(name, cam, size, draft, 12)


def first_person(draft):
    parts = build()[0]
    # ViewModel.poseCFrame, with (x,y,z) Roblox -> (x,-z,y) Blender.
    butt = Vector((-2.4, 2.09, -1.76))
    axis = (Vector((3.6, 2, .35)) - butt).normalized()
    side = (Vector((1, 0, 0)) - axis * axis.x).normalized()
    basis = Matrix((side, axis.cross(side), axis)).transposed().to_4x4()
    bottom = bounds(parts)[2][0]
    upper = bounds([bpy.data.objects[PREFIX+"HeadShell"]])[2][0] - .35
    pose = Matrix.Translation(butt - axis * bottom) @ basis
    proj = [pose @ v.co for o in parts[3:] for v in o.data.vertices if v.co.z > 1]
    left = min(.5 + p.x/(2 * p.y * tan(radians(35)) * 16/9) for p in proj)
    print("CHECK Idle head left edge", left, "right and left hands", upper, bottom+.8, flush=True)
    assert left > .5
    for ob in parts:
        ob.matrix_world = pose
    # Use the local shaft openings from characters/gear.py. The imported template
    # compensation in ViewModel does not apply to Blender source meshes.
    for hand, s, z, roll in (("R", 1, upper, 1.07), ("L", -1, bottom+.8, .59)):
        m = (pose @ Matrix.Translation((0, 0, z)) @ Matrix.Rotation(roll, 4, 'Z')
             @ Matrix.Translation((s*.23, -.43, 0)))
        for ob in append(f"characters/BR_Gauntlet_Grip{hand}_blue.blend", "BR_Gauntlet_"):
            ob.matrix_world = m
    # Actual arena geometry, facing the orange end from just past centre.
    frame = Matrix.Rotation(-pi/2+.24, 4, 'Z') @ Matrix.Translation((34, -9, -5.25))
    for ob in append("foundry.blend", ("GP_", "DW_", "DF_", "DM_", "LM_")):
        if ob.parent is None:
            ob.matrix_world = frame @ ob.matrix_world
    for ob in append("goal.blend", "BR_Goal"):
        if ob.parent is None:
            ob.matrix_world = frame @ Matrix.Translation((-71, 0, 0)) @ ob.matrix_world
    br.world("#926899", "#514977", .85)
    br.sun((32, -25, -42), 2.2, (1, .78, .64))
    br.area((0, 32, 29), (0, 37, 0), 14800, 32, (.64, .77, 1))
    br.area((-3, -1, 4), (0, 2, 0), 345, 5)
    br.area((3, 5, 3), (0, 2, 0), 450, 4, (.62, .78, 1))
    br.area((3, -1, -1), (0, 2, 0), 130, 4, (1, .82, .69))
    cam = br.camera((0, 0, 0), (0, 1, 0), 70, "Idle", sensor_fit_vertical=True)
    cam.data.lens = cam.data.sensor_height / (2*tan(radians(35)))
    br.finish(br.cyl(.0015, .001, (0, .25, 0), (pi/2, 0, 0), 24),
              "Aim", flat("Dot", "#F2EBDD", 2), br.coll("Reticle"))
    bloom()
    shoot("first_person", cam, (1920, 1080), draft, 14)


def main():
    args = sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
    draft = "draft" in args
    parts, count, std, shell = build()
    audit(parts, count, std, shell)
    if "check" in args:
        return
    OUT.mkdir(parents=True, exist_ok=True)
    size = (2000, 1600)
    lighting()
    bloom()
    hero = hero_camera(parts, size)
    setup_render(hero, size, 24)
    reference = export(parts) if not args or "asset" in args else None
    if not args or "hero" in args:
        backdrop(hero)
        shoot("hero", hero, size, draft, 24)
    if reference:
        roundtrip(*reference)
    for name in ("views", "compare", "silhouette"):
        if not args or name in args:
            sheet(name, draft)
    if not args or "first_person" in args:
        first_person(draft)


if __name__ == "__main__":
    main()
