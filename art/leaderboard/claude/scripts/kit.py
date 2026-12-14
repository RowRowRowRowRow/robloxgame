"""Bomb Rush leaderboard kit (Claude's version, 2026-12-13; brief: docs/briefs/leaderboard-2026-12-13.md).

Design ("Standings Gantry"): a thick chamfered screen housing, slung in a splayed steel gantry of angled
legs with hydraulic struts, under a raked visor that carries the category header. Gunmetal structure,
warm-white painted cheek panels, restrained orange (left) / blue (right) light lines, one gold line on
the champion podium. Every display is a separate flat "Screen" mesh for a Roblox SurfaceGui.

Modules (one collection and one FBX each): Freestanding, WallMount, Header, Podiums, Signage.
Axes: Blender X = Roblox X, Blender Y = Roblox -Z, Z up. Displays face Blender -Y (Roblox +Z).
Usage:
  blender -b -P kit.py -- concepts     three silhouette concepts (renders/concept_*.png)
  blender -b -P kit.py -- build        the kit: .blend, FBX exports, renders
"""
import sys, os, math
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "..", "..", "scripts"))
from brlib import *

HERE = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
RENDERS = os.path.join(HERE, "renders")
EXPORTS = os.path.join(HERE, "exports")
FONT = "C:/Windows/Fonts/impact.ttf"

# Screen: 16 x 9 studs (16:9 SurfaceGui), housing depth 2.6, recess 0.7.
SW, SH = 16.0, 9.0
FRAME = 1.5        # housing border around the screen
CHAMF = 2.0        # corner chamfer of the housing silhouette
DEPTH = 2.6
RECESS = 0.7
SCREEN_Z = 9.5     # screen centre height (freestanding)


# ------------------------------------------------------------------ geometry helpers
def poly_prism(pts, y0, y1):
    """Extrude a polygon in the XZ plane (list of (x, z)) from Blender y0 to y1 (y0 < y1 is front to back)."""
    bm = bmesh.new()
    front = [bm.verts.new((x, y0, z)) for x, z in pts]
    back = [bm.verts.new((x, y1, z)) for x, z in pts]
    bm.faces.new(front)
    bm.faces.new(list(reversed(back)))
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((front[i], front[j], back[j], back[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def ring_prism(outer, inner, y0, y1):
    """A frame: the ring between two polygons with the same vertex count, extruded from y0 to y1."""
    bm = bmesh.new()
    of = [bm.verts.new((x, y0, z)) for x, z in outer]
    inf = [bm.verts.new((x, y0, z)) for x, z in inner]
    ob = [bm.verts.new((x, y1, z)) for x, z in outer]
    ib = [bm.verts.new((x, y1, z)) for x, z in inner]
    n = len(outer)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((of[i], of[j], inf[j], inf[i]))      # front ring
        bm.faces.new((ob[j], ob[i], ib[i], ib[j]))        # back ring
        bm.faces.new((of[j], of[i], ob[i], ob[j]))        # outer wall
        bm.faces.new((inf[i], inf[j], ib[j], ib[i]))      # inner wall (the recess)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def chamfered_rect(w, h, c, cx=0.0, cz=0.0, top_only=False):
    """An octagon-cornered rectangle (x, z) centred at (cx, cz); top_only chamfers just the top corners."""
    x0, x1, z0, z1 = cx - w / 2, cx + w / 2, cz - h / 2, cz + h / 2
    if top_only:
        return [(x0, z0), (x1, z0), (x1, z1 - c), (x1 - c, z1), (x0 + c, z1), (x0, z1 - c)]
    return [(x0 + c, z0), (x1 - c, z0), (x1, z0 + c), (x1, z1 - c), (x1 - c, z1), (x0 + c, z1), (x0, z1 - c), (x0, z0 + c)]


def bar(p0, p1, w, h=None):
    """A box from p0 to p1 (Blender coords), w x h cross-section."""
    h = h or w
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= w; v.co.y *= d.length; v.co.z *= h
    fwd = d.normalized()
    side = fwd.cross(Vector((0, 0, 1)))
    if side.length < 1e-6:
        side = Vector((1, 0, 0))
    side.normalize()
    up = side.cross(fwd).normalized()
    R = Matrix((side, fwd, up)).transposed().to_4x4()
    bmesh.ops.transform(bm, matrix=Matrix.Translation((p0 + p1) / 2) @ R, verts=bm.verts)
    return bm


def rod(p0, p1, r, verts=12):
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    bm = cyl(r, d.length, verts=verts)
    q = d.normalized().to_track_quat('Z', 'Y')
    bmesh.ops.transform(bm, matrix=Matrix.Translation((p0 + p1) / 2) @ q.to_matrix().to_4x4(), verts=bm.verts)
    return bm


def text_mesh(s, size, extrude, loc, name, material, coll, align='CENTER'):
    cu = bpy.data.curves.new(name, 'FONT')
    cu.body = s
    try:
        cu.font = bpy.data.fonts.load(FONT, check_existing=True)
    except Exception:
        pass
    cu.size = size
    cu.extrude = extrude
    cu.align_x = align
    cu.align_y = 'CENTER'
    ob = bpy.data.objects.new(name, cu)
    ob.rotation_euler = (math.radians(90), 0, 0)  # stand up, facing -Y
    ob.location = loc
    coll.objects.link(ob)
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    mw = ob.matrix_world.copy()
    bpy.data.objects.remove(ob)
    me.transform(mw)
    o = bpy.data.objects.new(name, me)
    me.materials.append(material)
    coll.objects.link(o)
    return o


class Kit:
    """Collects bmeshes per (module, look) and bakes them into named objects."""
    def __init__(self, M):
        self.M = M
        self.parts = {}
        self.objs = {}

    def add(self, module, look, bm):
        self.parts.setdefault((module, look), []).append(bm)

    def bake(self, offset=(0, 0, 0)):
        for (module, look), bms in self.parts.items():
            c = coll(module)
            bm = merge(*bms)
            bmesh.ops.translate(bm, vec=Vector(offset), verts=bm.verts)
            key, _, own = look.partition(".")
            name = f"{own}__{key}" if own else f"{module}_{key}__{key}"  # own: a named part (a Screen, a podium top)
            o = finish(bm, name, self.M[key], c)
            self.objs.setdefault(module, []).append(o)
        self.parts.clear()


# ------------------------------------------------------------------ the housing (shared by both displays)
def housing(k, module, cz, screen_name):
    """Thick chamfered housing round a 16x9 screen centred at height cz, front face at y = 0."""
    ow, oh = SW + 2 * FRAME, SH + 2 * FRAME
    outer = chamfered_rect(ow, oh, CHAMF, 0, cz)
    inner = chamfered_rect(SW, SH, 0.5, 0, cz)
    # main shell: gunmetal ring, deep
    shell = ring_prism(outer, inner, 0.0, DEPTH)
    bmesh.ops.bevel(shell, geom=shell.edges[:], offset=0.22, segments=2, profile=0.6, affect='EDGES', clamp_overlap=True)
    k.add(module, "dark", shell)
    # back cover
    k.add(module, "dark", poly_prism(chamfered_rect(ow - 0.4, oh - 0.4, CHAMF, 0, cz), DEPTH, DEPTH + 0.5))
    # screen bezel lip (steel), set into the recess
    lip_o = chamfered_rect(SW + 0.5, SH + 0.5, 0.6, 0, cz)
    lip_i = chamfered_rect(SW, SH, 0.5, 0, cz)
    k.add(module, "steel", ring_prism(lip_o, lip_i, RECESS - 0.15, RECESS + 0.05))
    # the screen itself: separate object, flat, facing -Y, in the recess
    sm = bmesh.new()
    vs = [sm.verts.new((x, RECESS, z)) for x, z in [(-SW / 2, cz - SH / 2), (SW / 2, cz - SH / 2), (SW / 2, cz + SH / 2), (-SW / 2, cz + SH / 2)]]
    sm.faces.new(vs)
    bmesh.ops.recalc_face_normals(sm, faces=sm.faces[:])
    for f in sm.faces:
        if f.normal.y > 0:
            f.normal_flip()
    k.add(module, "screen." + screen_name, sm)
    # warm-white painted cheek panels on the sides (angled plates, slightly proud)
    for s in (-1, 1):
        x = s * (ow / 2 + 0.12)
        pts = [(x - s * 0.0, cz - oh / 2 + CHAMF), (x, cz + oh / 2 - CHAMF)]
        k.add(module, "paint_white", bar((x, 0.5, cz - oh / 2 + CHAMF + 0.4), (x, 0.5, cz + oh / 2 - CHAMF - 0.4), 0.35, DEPTH - 0.6))
        # vents on the cheeks
        for i in range(5):
            z = cz - 1.6 + i * 0.8
            k.add(module, "dark", box((0.1, 1.4, 0.18), loc=(x + s * 0.18, 1.3, z)))
    # chamfer plates: warm-white angled caps on the four cut corners
    for sx in (-1, 1):
        for sz in (-1, 1):
            cx, czc = sx * (ow / 2 - CHAMF / 2), cz + sz * (oh / 2 - CHAMF / 2)
            ang = math.atan2(sz, sx)
            k.add(module, "paint_white", box((CHAMF * 1.3, DEPTH - 0.6, 0.34), loc=(cx + sx * 0.12, 1.0, czc + sz * 0.12), rot=(0, (math.pi / 4) * sx * sz, 0), bevel=0.06))
    # restrained light line under the bottom edge: orange left half, blue right half
    zb = cz - oh / 2 - 0.08
    k.add(module, "glow_orange", box((ow / 2 - CHAMF, 0.12, 0.1), loc=(-(ow / 2 - CHAMF) / 2, -0.02, zb)))
    k.add(module, "glow_blue", box((ow / 2 - CHAMF, 0.12, 0.1), loc=((ow / 2 - CHAMF) / 2, -0.02, zb)))
    # bolt heads round the frame face
    for x in (-ow / 2 + 0.6, ow / 2 - 0.6):
        for z in (cz - 2.5, cz, cz + 2.5):
            k.add(module, "brushed", cyl(0.14, 0.12, loc=(x, -0.04, z), rot=(math.pi / 2, 0, 0), verts=8))
    return ow, oh


def visor(k, module, cz, oh, ow):
    """The raked visor over the housing, carrying the header slot."""
    top = cz + oh / 2
    pts = [(-ow / 2 - 0.6, top), (ow / 2 + 0.6, top), (ow / 2 - 0.4, top + 1.2), (-ow / 2 + 0.4, top + 1.2)]
    bm = poly_prism(pts, -1.4, DEPTH + 0.3)
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=0.15, segments=2, profile=0.6, affect='EDGES', clamp_overlap=True)
    k.add(module, "dark", bm)
    # warm white leading edge
    k.add(module, "paint_white", bar((-ow / 2 - 0.4, -1.45, top + 0.15), (ow / 2 + 0.4, -1.45, top + 0.15), 0.25, 0.35))
    # under-visor light: two short lines, orange and blue, aimed at the screen
    k.add(module, "glow_orange", box((4.0, 0.12, 0.08), loc=(-4.5, -1.1, top - 0.04)))
    k.add(module, "glow_blue", box((4.0, 0.12, 0.08), loc=(4.5, -1.1, top - 0.04)))
    return top + 1.2


def header(k, module, base_z, screen_name):
    """Illuminated category header: a trapezoid light box with a recessed screen for the category name."""
    w0, w1, h = 11.0, 8.6, 2.6
    pts = [(-w0 / 2, base_z), (w0 / 2, base_z), (w1 / 2, base_z + h), (-w1 / 2, base_z + h)]
    hb = poly_prism(pts, -0.5, 1.4)
    bmesh.ops.bevel(hb, geom=hb.edges[:], offset=0.12, segments=2, profile=0.6, affect='EDGES', clamp_overlap=True)
    k.add(module, "dark", hb)
    # face panel: warm white frame round a glowing slot
    inner = [(-w0 / 2 + 0.9, base_z + 0.45), (w0 / 2 - 0.9, base_z + 0.45), (w1 / 2 - 0.6, base_z + h - 0.45), (-w1 / 2 + 0.6, base_z + h - 0.45)]
    k.add(module, "paint_white", ring_prism(pts, inner, -0.62, -0.5))
    # header screen (category text via SurfaceGui): a flat rectangle inside the slot
    hw, hh = 7.6, 1.5
    sm = bmesh.new()
    vs = [sm.verts.new((x, -0.3, z)) for x, z in [(-hw / 2, base_z + h / 2 - hh / 2), (hw / 2, base_z + h / 2 - hh / 2), (hw / 2, base_z + h / 2 + hh / 2), (-hw / 2, base_z + h / 2 + hh / 2)]]
    sm.faces.new(vs)
    bmesh.ops.recalc_face_normals(sm, faces=sm.faces[:])
    for f in sm.faces:
        if f.normal.y > 0:
            f.normal_flip()
    k.add(module, "screen." + screen_name, sm)
    # end caps: orange left, blue right, small emissive chevrons
    for s, look in ((-1, "glow_orange"), (1, "glow_blue")):
        x = s * (w0 / 2 - 0.45)
        k.add(module, look, box((0.18, 0.1, 0.9), loc=(x - s * 0.1, -0.66, base_z + 0.9), rot=(0, s * 0.35, 0)))
    k.add(module, "glow_gold", box((w1 - 1.2, 0.1, 0.1), loc=(0, -0.64, base_z + h - 0.2)))
    # mast between visor and header
    for s in (-1, 1):
        k.add(module, "steel", bar((s * 2.6, 0.4, base_z - 0.9), (s * 3.1, 0.4, base_z + 0.1), 0.35))


def gantry(k, module, cz, ow, oh):
    """Splayed legs with hydraulic struts, feet and a rear cross-brace."""
    bot = cz - oh / 2
    for s in (-1, 1):
        top = (s * (ow / 2 - 1.2), 0.9, bot + 0.6)
        foot = (s * (ow / 2 + 2.4), 0.4, 0.4)
        k.add(module, "dark", bar(foot, top, 0.9, 1.1))
        k.add(module, "paint_white", bar((foot[0] - s * 0.05, foot[1] - 0.58, foot[2] + 0.8), (top[0] - s * 0.05, top[1] - 0.58, top[2] - 1.2), 0.5, 0.12))
        # rear leg
        k.add(module, "dark", bar((s * (ow / 2 + 1.2), 4.4, 0.4), (s * (ow / 2 - 1.6), DEPTH + 0.3, bot + 1.0), 0.8, 0.9))
        # hydraulic strut: steel cylinder + brushed rod
        a = Vector((s * (ow / 2 + 1.7), 1.8, 1.0))
        b = Vector((s * (ow / 2 - 0.4), 1.6, bot + 2.2))
        mid = a.lerp(b, 0.55)
        k.add(module, "steel", rod(a, mid, 0.32))
        k.add(module, "brushed", rod(mid, b, 0.18))
        # foot plate
        k.add(module, "steel", box((2.6, 5.4, 0.4), loc=(s * (ow / 2 + 1.8), 2.3, 0.2), bevel=0.08))
        # orange / blue marker on each foot
        k.add(module, "glow_orange" if s < 0 else "glow_blue", box((1.6, 0.1, 0.1), loc=(s * (ow / 2 + 1.8), -0.42, 0.32)))
    # cross brace behind
    k.add(module, "dark", bar((-(ow / 2 - 1.6), DEPTH + 0.6, bot + 0.6), ((ow / 2 - 1.6), DEPTH + 0.6, bot + 0.6), 0.6, 0.8))


def wall_brackets(k, module, cz, ow, oh):
    """Wall-mount: a back plate and angled bracket arms (the wall is at y = DEPTH + 2.2)."""
    wall_y = DEPTH + 2.2
    k.add(module, "steel", box((ow - 3, 0.3, oh - 2), loc=(0, wall_y - 0.15, cz), bevel=0.05))
    for s in (-1, 1):
        for sz in (-1, 1):
            a = (s * (ow / 2 - 3), wall_y - 0.3, cz + sz * (oh / 2 - 2.2))
            b = (s * (ow / 2 - 4.5), DEPTH + 0.5, cz + sz * (oh / 2 - 3.2))
            k.add(module, "dark", bar(a, b, 0.6, 0.6))
            k.add(module, "brushed", rod((a[0], a[1], a[2] + 0.5 * sz), (b[0], b[1], b[2] + 0.5 * sz), 0.12, verts=8))


def podiums(k, module, x0):
    """1st, 2nd, 3rd champion podiums: faceted pedestals with a lit band and a rank numeral."""
    spec = [(1, 0.0, 3.0, "glow_gold"), (2, -5.2, 2.1, "glow_white"), (3, 5.2, 1.5, "glow_orange")]
    tops = []
    for rank, dx, h, glow in spec:
        x = x0 + dx
        r_top, r_base = 2.15, 1.6
        # tapered octagonal body
        k.add(module, "paint_white", cyl(r_base, h - 0.5, loc=(x, 0, (h - 0.5) / 2), rot=(0, 0, math.pi / 8), verts=8, r2=r_top * 0.92))
        k.add(module, "dark", cyl(r_base + 0.06, 0.4, loc=(x, 0, 0.5), rot=(0, 0, math.pi / 8), verts=8))
        # warm white cap with lip, then the top (separate object name via look key)
        k.add(module, "dark", cyl(r_top, 0.35, loc=(x, 0, h - 0.33), rot=(0, 0, math.pi / 8), verts=8, bevel=0.06))
        tops.append((rank, x, h))
        k.add(module, glow, cyl(r_top * 0.97, 0.08, loc=(x, 0, h - 0.55), rot=(0, 0, math.pi / 8), verts=8))
        # base plinth
        k.add(module, "steel", cyl(r_base + 0.45, 0.3, loc=(x, 0, 0.15), rot=(0, 0, math.pi / 8), verts=8, bevel=0.05))
        # angled fins at the sides
        for s in (-1, 1):
            k.add(module, "dark", bar((x + s * (r_base + 0.2), -0.2, 0.3), (x + s * (r_top - 0.2), -0.2, h - 0.6), 0.25, 0.9))
    for rank, x, h in tops:
        bm = cyl(2.0, 0.06, loc=(x, 0, h - 0.12), rot=(0, 0, math.pi / 8), verts=8)
        k.add(module, f"steel.Podium{rank}_Top", bm)
    return spec


def podium_numerals(M, x0, y_off):
    c = coll("Podiums")
    out = []
    for rank, dx, h, glow in [(1, 0.0, 3.0, "glow_gold"), (2, -5.2, 2.1, "glow_white"), (3, 5.2, 1.5, "glow_orange")]:
        size = 1.5 if rank == 1 else 1.2
        z = max(1.05, (h - 0.5) * 0.55)
        out.append(text_mesh(str(rank), size, 0.12, (x0 + dx, y_off - 1.83, z), f"Podiums_Rank{rank}__{glow}", M[glow], c))
    return out


def signage(k, module, M, z, y):
    """RUSH LEGENDS: bold extruded letters on a gunmetal beam with raked end caps and edge light."""
    c = coll(module)
    t = text_mesh("RUSH LEGENDS", 3.2, 0.35, (0, y - 0.45, z), f"{module}_Letters__paint_white", M["paint_white"], c)
    # beam behind the letters
    k.add(module, "dark", box((26.0, 1.0, 2.2), loc=(0, y + 0.35, z), bevel=0.12))
    for s in (-1, 1):
        k.add(module, "dark", poly_prism([(s * 13.0, z - 1.1), (s * 14.6, z - 1.6), (s * 14.6, z + 1.6), (s * 13.0, z + 1.1)], y - 0.1, y + 0.85))
        k.add(module, "glow_orange" if s < 0 else "glow_blue", box((0.14, 0.1, 2.6), loc=(s * 14.1, y - 0.18, z)))
    # under-lit edge line
    k.add(module, "glow_white", box((24.0, 0.1, 0.08), loc=(0, y - 0.5, z - 1.2)))
    return t


def materials():
    M = lib()
    M["screen"] = mat("BR_Screen", "#0B1220", 0.2, 0.12, emit="#16324A", estr=0.6)
    return M


def build_kit():
    reset(); M = materials()
    k = Kit(M)
    # freestanding display at the origin
    ow, oh = housing(k, "Freestanding", SCREEN_Z, "Freestanding_Screen")
    vtop = visor(k, "Freestanding", SCREEN_Z, oh, ow)
    gantry(k, "Freestanding", SCREEN_Z, ow, oh)
    header(k, "Header", vtop + 0.9, "Header_Screen")
    # podiums in front-left; wall variant to the right; signage high behind (layout for the overview only;
    # each module exports about its own origin)
    k.bake()
    k2 = Kit(M)
    housing(k2, "WallMount", 7.0, "WallMount_Screen")
    wall_brackets(k2, "WallMount", 7.0, ow, oh)
    k2.bake(offset=(30, 6, 0))
    k3 = Kit(M)
    podiums(k3, "Podiums", 0)
    k3.bake(offset=(0, -12, 0))
    nums = podium_numerals(M, 0, -12)
    k4 = Kit(M)
    signage(k4, "Signage", M, 21.5, 7.0)
    k4.bake()
    return M, {"Freestanding": k.objs.get("Freestanding", []), "Header": k.objs.get("Header", []),
               "WallMount": k2.objs.get("WallMount", []), "Podiums": k3.objs.get("Podiums", []) + nums,
               "Signage": k4.objs.get("Signage", []) + [o for o in bpy.data.collections["Signage"].objects if o.name.startswith("Signage_Letters")]}


# ------------------------------------------------------------------ concepts
def concepts():
    os.makedirs(RENDERS, exist_ok=True)
    def scene_for(name, build):
        reset()
        sil = mat("Sil", "#12151C", 0, 0.9)
        c = coll("C")
        bms = build()
        finish(merge(*bms), name, sil, c)
        world("#E8E4DC", "#E8E4DC", 1.0)
        cam = camera((0, -42, 9), (0, 0, 9), fov_deg=40)
        render(os.path.join(RENDERS, f"concept_{name}.png"), cam, res=(900, 600), samples=8, engine='BLENDER_EEVEE' if 'BLENDER_EEVEE' in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties['engine'].enum_items] else 'CYCLES')
    # A gantry
    def a():
        ow, oh = SW + 2 * FRAME, SH + 2 * FRAME
        bms = [poly_prism(chamfered_rect(ow, oh, CHAMF, 0, SCREEN_Z), 0, DEPTH)]
        top = SCREEN_Z + oh / 2
        bms.append(poly_prism([(-ow / 2 - 0.6, top), (ow / 2 + 0.6, top), (ow / 2 - 0.4, top + 1.2), (-ow / 2 + 0.4, top + 1.2)], -1.4, DEPTH))
        bms.append(poly_prism([(-5.5, top + 2.1), (5.5, top + 2.1), (4.3, top + 4.7), (-4.3, top + 4.7)], 0, 1))
        for s in (-1, 1):
            bms.append(bar((s * (ow / 2 + 2.4), 0.4, 0.4), (s * (ow / 2 - 1.2), 0.9, SCREEN_Z - oh / 2 + 0.6), 0.9, 1.1))
        return bms
    # B monolith
    def b():
        bms = [poly_prism(chamfered_rect(12, 20, 3, 0, 10.5, top_only=True), 0, 3)]
        bms.append(poly_prism([(-8, 0), (8, 0), (7, 1.5), (-7, 1.5)], -1, 4))
        for s in (-1, 1):
            for i in range(4):
                bms.append(box((0.4, 3.4, 2.5), loc=(s * 6.4, 1.5, 4 + i * 3)))
        return bms
    # C broadcast wing
    def c():
        bms = [poly_prism(chamfered_rect(22, 10, 1.0, 0, 10), 0, 2)]
        for s in (-1, 1):
            bms.append(poly_prism([(s * 11, 3), (s * 16, 0), (s * 17.5, 16), (s * 11, 14)], -0.5, 2.5))
        bms.append(poly_prism([(-4, 15), (4, 15), (2.5, 19), (-2.5, 19)], 0, 1.5))
        return bms
    scene_for("A_gantry", a); scene_for("B_monolith", b); scene_for("C_wing", c)


# ------------------------------------------------------------------ renders and export
def engine():
    ids = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties['engine'].enum_items]
    return 'BLENDER_EEVEE' if 'BLENDER_EEVEE' in ids else ('BLENDER_EEVEE_NEXT' if 'BLENDER_EEVEE_NEXT' in ids else 'CYCLES')


def stage():
    floor = mat("Floor", "#AEB4BE", 0.1, 0.45)
    finish(box((140, 90, 0.2), loc=(8, 5, -0.1)), "Stage", floor, coll("Stage"))
    world("#2B3350", "#10131C", 0.9)
    sun((52, 8, -28), energy=2.6)
    area((-16, -26, 22), (0, 0, 8), 3500, 18, name="Key")
    area((28, -18, 14), (0, 0, 8), 1600, 14, color=(0.85, 0.92, 1.0), name="Fill")


def build():
    M, mods = build_kit()
    os.makedirs(EXPORTS, exist_ok=True)
    for name, objs in mods.items():
        objs = [o for o in objs if o and o.type == 'MESH']
        export_fbx(os.path.join(EXPORTS, f"BR_Leaderboard_{name}.fbx"), objs)
        lo = Vector((1e9,) * 3); hi = Vector((-1e9,) * 3)
        for o in objs:
            for v in o.data.vertices:
                w = o.matrix_world @ v.co
                lo = Vector(map(min, lo, w)); hi = Vector(map(max, hi, w))
        print(f"EXPORT {name}: objects={len(objs)} tris={stats(objs)} size(Roblox)=({hi.x-lo.x:.2f}, {hi.z-lo.z:.2f}, {hi.y-lo.y:.2f})")
    save(os.path.join(HERE, "leaderboard_kit.blend"))
    stage()
    eng = engine()
    shots = {
        "front": ((0, -40, 11), (0, 0, 11), 40),
        "side": ((40, 1, 10), (0, 1, 10), 40),
        "threequarter": ((-26, -30, 16), (2, 0, 10), 42),
        "playercam": ((3, -17, 5.5), (0, 0, 10), 70),
        "kit": ((14, -66, 20), (13, 0, 11), 45),
    }
    for name, (loc, tgt, fov) in shots.items():
        cam = camera(loc, tgt, fov_deg=fov, name="Cam_" + name)
        render(os.path.join(RENDERS, f"selected_{name}.png"), cam, res=(1280, 720), samples=64, engine=eng)


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["build"]
    if "concepts" in args:
        concepts()
    if "build" in args:
        build()
