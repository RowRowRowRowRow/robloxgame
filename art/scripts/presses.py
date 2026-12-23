"""Four Presses. Run blender -b --factory-startup -P art/scripts/presses.py
Optional -- draft for low-sample review. One Blender unit = one stud, Z up.
Only the four named collections export. The gameplay reference and reused
Rect hall are here to check scale and sightlines in the actual enclosure.
"""
import os
import sys
from collections import defaultdict
from math import atan, cos, pi, sin, sqrt

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(__file__))
from brlib import (ROOT, bpy, bmesh, Vector, Matrix, reset, coll, lib, box, cyl,
                   band, merge, finish, stats, world, area, camera, render, export_fbx, save)
import halls

OUT = os.path.join(ROOT, "renders", "presses")
DRAFT = "draft" in sys.argv
SIDES = (-1, 1)
TEAMS = ((-1, "orange"), (1, "blue"))
PIECES = ("Beds", "Gantry", "Floor", "Surround")
# Roblox's 100x importer needs headroom below 2048. ArtAssets restores
# authored dimensions by bounds, independently for each piece.
FBX_SCALE = 0.1


class Piece:
    def __init__(self, name):
        self.name = name
        self.parts = defaultdict(list)

    def put(self, look, bm):
        self.parts[look].append(bm)

    def block(self, look, pos, size, bevel=0, rot=(0, 0, 0)):
        self.put(look, box(size, pos, rot, bevel, seg=1))

    def drum(self, look, pos, radius, depth, n=12, rot=(0, 0, 0), caps=True):
        self.put(look, cyl(radius, depth, pos, rot, verts=n, caps=caps))

    def plate(self, look, points):
        # Flat graphics have just the outward face. No hidden backing tris.
        bm = bmesh.new()
        bm.faces.new([bm.verts.new(p) for p in points])
        self.put(look, bm)

    def bake(self, mats):
        group = coll(self.name)
        objs = []
        for look, meshes in self.parts.items():
            bm = merge(*meshes)
            # brlib.finish recalculates outside for solids. Open graphics
            # have no enclosed volume, so preserve their authored winding.
            bm.normal_update()
            normals = [face.normal.copy() for face in bm.faces]
            obj = finish(bm, "FP_" + self.name + "__" + look, mats[look], group, weld=False)
            bm = bmesh.new()
            bm.from_mesh(obj.data)
            for face, wanted in zip(bm.faces, normals, strict=True):
                if face.normal.dot(wanted) < 0:
                    face.normal_flip()
            bm.normal_update()
            bm.to_mesh(obj.data)
            bm.free()
            obj.data.update()
            objs.append(obj)
        return objs


def wedge(x, y, side, half_width=8):
    bm = bmesh.new()
    verts = [bm.verts.new((x + side * dx, y + dy, z)) for dy in (-half_width, half_width)
             for dx, z in ((6, 0), (22, 0), (6, 8))]
    for ids in ((0, 1, 2), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)):
        bm.faces.new([verts[i] for i in ids])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def beds(b):
    # Side relief occupies a 0.16 stud envelope centred on the solid.
    # The top plates, stripes and grip ribs are within 0.045 of the profile.
    for sx, team in TEAMS:
        x, paint, glow = sx * 26, "paint_" + team, "glow_" + team
        for y in (-26, 26):
            b.block("dark", (x, y, 4), (12, 15.89, 8), .045)
            b.block("steel", (x, y, 8.009), (11.92, 14.5, .018))
            for s in SIDES:
                b.put("dark", wedge(x, y, s, 7.92))
                b.block("glow_white", (x, y + s * 7.74, 8.02), (12, .39, .04))
                b.block(paint, (x, y + s * 7.18, 8.022), (12, .64, .036))
                # Twin shock cylinders under a bevelled die frame.
                def face(look, dx, z, w, h, relief, depth=.04):
                    b.block(look, (x + dx, y + s * (8 + relief), z), (w, depth, h))
                face("rubber", 0, 3.9, 11.88, 6.25, -.063)
                face("steel", 0, .58, 11.98, 1.05, -.01, .14)
                face(paint, 0, 6.87, 11.97, 1.62, -.01, .14)
                face("glow_white", 0, 7.82, 12, .24, .012)
                face("dark", 0, 6.84, 5, .74, .063)
                face(glow, 0, 6.84, 4.35, .26, .085, .015)
                for end in SIDES:
                    face("steel", end * 5.4, 3.53, 1.12, 5.22, -.026, .122)
                    # Bolt heads, shadow lines and twin shoulder keys break up the frame.
                    for h in (1.5, 5.55):
                        b.drum("brushed", (x+end*5.4, y+s*8.05, h), .265, .064, 6, (pi/2,0,0))
                    face("rubber", end*5.4, 3.44, .48, 2.5, .051)
                    face("brushed", end*3.2, 5.12, 2.16, .18, .078, .03)
                    for z, r, depth, look in ((3.54, .64, 4.85, "brushed"),
                                              (2.15, 1.07, 2.1, paint),
                                              (3.12, 1.17, .43, "steel"),
                                              (5.45, 1.15, 1.2, "steel")):
                        ram = cyl(r, depth, verts=8, caps=False)
                        for v in ram.verts:
                            v.co.y *= .095 / r
                            v.co += Vector((x + end * 3.2, y + s * 7.985, z))
                        b.put(look, ram)
                    face(glow, end * 3.2, 3.55, 1.13, .19, .079, .02)
                    face("steel", 0, 3.51 + end * .68, 2.1, .32, .012)
                for i in range(4):
                    u = x - 1.1 + .62 * i
                    pts = [(u + a, y + s * 8.064, 1.66 + h) for a, h in
                           ((0, 0), (.32, 0), (.64, .86), (.32, .86))]
                    b.plate("paint_white", pts if s < 0 else pts[::-1])
                # Every ramp is a solid wedge, with grip ridges painted across
                # its slope, and an inset armour panel on each vertical cheek.
                def stripe(look, u, v, length, width, height):
                    b.plate(look, [(x + s * u + du, y + v + dv, (22 - u - s * du) / 2 + height)
                                   for du, dv in ((-length/2, -width/2), (length/2, -width/2),
                                                  (length/2, width/2), (-length/2, width/2))])
                stripe("steel", 14, 0, 15.9, 14.5, .012)
                for edge in SIDES:
                    stripe("glow_white", 14, edge * 7.74, 16, .39, .042)
                    stripe(paint, 14, edge * 7.18, 16, .64, .037)
                    def cheek(look, depth, outline):
                        pts = [(x + s * u, y + edge * depth, z) for u, z in outline]
                        b.plate(look, pts if s * edge < 0 else pts[::-1])
                    cheek("steel", 7.97, [(6, 0), (21.96, 0), (6, 7.98)])
                    cheek("dark", 8, [(6.6, .6), (18, .6), (7.4, 5.9), (6.6, 5.9)])
                    cheek(paint, 8.03, [(6, 6.25), (17.8, .35), (20.8, .35), (6, 7.75)])
                    cheek("glow_white", 8.05, [(6, 7.76), (21.5, .01), (21.98, .01), (6, 8)])
                    cheek("brushed", 8.056, [(6.62, .52), (17.85, .52), (17.57, .72), (6.62, .72)])
                    for k in range(4):
                        u = 7.25 + k * 1.38
                        h = 4.8 - k * .68
                        cheek("rubber", 8.04, [(u, 1.12), (u+.7, 1.12), (u+1.28, h), (u+.58, h)])
                        cheek("steel", 8.059, [(u, 1.12), (u+.16, 1.12), (u+.74, h), (u+.58, h)])
                    for k in range(4):
                        u = 6.6 + k * 1.46
                        z = (22-u)/2
                        cheek("dark", 8.06, [(u, z-1.7), (u+.7, z-2.05), (u+1.44, z-1), (u+.74, z-.65)])
                for k in range(9):
                    stripe("dark", 7.05 + k * 1.71, 0, .24, 12.7, .029)
                    stripe("brushed", 7.23 + k * 1.71, 0, .08, 12.7, .038)


def gantry(g):
    for sx, team in TEAMS:
        x, paint, glow = sx * 26, "paint_" + team, "glow_" + team
        # Two bridge cranes. The only uprights are beyond the side walls.
        for side in SIDES:
            y = side * 73
            g.block("dark", (x, y, 30), (12, 9, 60), .85)
            g.block(paint, (x, y - side * 4.3, 34), (8, 1.3, 39))
            g.block("steel", (x, y - side * 5, 35), (4.4, .4, 29))
            g.block(glow, (x, y - side * 5.3, 35), (1, .35, 27))
            for z in (16, 53, 59):
                g.block("steel", (x, y, z), (14, 11, 2.4))
            for offset in SIDES:
                g.drum("brushed", (x + offset * 5, y - side * 4, 34.5), .95, 36, 8, caps=False)
            g.block("dark", (x, side * 61, 52), (8, 24, 3), rot=(side * -.63, 0, 0))
        for s in SIDES:
            u = x + s * 5.9
            g.block("steel", (u, 0, 58), (3.6, 155, 6), .38)
            g.block(paint, (u + s * 1.8, 0, 58), (.4, 151, 3.4))
            g.block(glow, (u, 0, 54.88), (1, 147, .33))
        for y in (-26, 26):
            g.block("dark", (x, y, 57), (19, 20, 7), .9)
            g.drum("steel", (x, y, 60.8), 6.9, 1.6)
            g.drum("brass", (x, y, 61.6), 4.6, .9)
            g.drum("dark", (x, y, 62.2), 3.5, .72)
            g.block(paint, (x, y, 55), (19.5, 20.5, 2.15), .4)
            g.drum("steel", (x, y, 52.8), 7.2, 3.8)
            g.drum("brushed", (x, y, 49), 4.9, 6.9, 12, caps=False)
            g.drum(glow, (x, y, 50.6), 5.25, .75, 16)
            for i in SIDES:
                for j in SIDES:
                    u, v = x + i * 6.9, y + j * 7.5
                    g.drum("brushed", (u, v, 49.6), .84, 8, 8, caps=False)
                    g.drum("dark", (u, v, 52.3), 1.32, 3, 8, caps=False)
                    g.drum("brass", (u, v, 46.2), 1.34, 2.3, 8, caps=False)
            g.block("dark", (x, y, 43.8), (19.6, 21.6, 4.7), .83)
            g.block(paint, (x, y, 44.3), (20, 22, 2.4), .46)
            g.block("steel", (x, y, 41.6), (17.4, 19.2, 2.2), .54)
            g.drum("rubber", (x, y, 40.3), 6.4, .84, 12)
            g.drum(glow, (x, y, 39.88), 5.4, .2, 12)
            g.drum("steel", (x, y, 39.64), 4.65, .58, 12)
            for s in SIDES:
                g.block("glow_white", (x + s * 7.2, y, 40.33), (.94, 15.5, .5))
                for k in range(-3, 4):
                    g.block("dark", (x + k * 2, y + s * 11, 44.34), (1.05, .14, 2.6),
                            rot=(0, .46, 0))



def floor(f):
    def ribbon(look, x, y, w, h, z=.025, slant=0):
        f.plate(look, [(x + i*w/2 + j*slant/2, y + j*h/2, z)
                       for i, j in ((-1,-1), (1,-1), (1,1), (-1,1))])

    def arc(look, x, y, radius, width, start, end, n, z):
        for i in range(n):
            a = start + (end-start)*i/n
            b = start + (end-start)*(i+1)/n
            f.plate(look, [(x + r*cos(t), y + r*sin(t), z)
                           for r, t in ((radius,a), (radius,b), (radius-width,b), (radius-width,a))])

    for sx, team in TEAMS:
        paint = "paint_" + team
        angle = pi if sx > 0 else 0
        arc("paint_white", 71*sx, 0, 15, .38, angle-1.55, angle+1.55, 32, .03)
        arc(paint, 71*sx, 0, 14, 1.2, angle-1.55, angle+1.55, 32, .028)
        for i in range(-4, 5):
            a = angle + i * .32
            arc(paint, 71*sx, 0, 17, 1.3, a-.07, a+.07, 2, .025)
        for sy in SIDES:
            a = (pi if sx < 0 else 0) + sy*sx*pi/4
            arc("dark", 0, 0, 15.6, 3.4, a-.73, a+.73, 14, .02)
            arc(paint, 0, 0, 15.55, .72, a-.72, a+.72, 14, .036)
            for i in range(4):
                u = a + (i-1.5)*.115
                arc("paint_white", 0, 0, 14.32, 1.24, u-.032, u+.032, 1, .04)
            # Keyline follows the silhouette, with open mouths at each ramp.
            for sign in SIDES:
                y = sy * (26 + sign*9.22)
                ribbon("paint_white", 26*sx, y, 43.9, .27)
                ribbon(paint, 26*sx, y + sign*sy*.67, 34, .58)
                for x in (4, 48):
                    ribbon("paint_white", x*sx, y - sign*sy*1.44, .27, 2.62)
            for i in range(6):
                ribbon(paint, sx*(7.5 + i*7.4), sy*42, 4.9, .36)
            for x in (21, 27, 33):
                ribbon("paint_white", x*sx, sy*57, 2.6, 5.4, .025, sx*2.4)
            for y in (15,45):
                ribbon(paint, 56*sx, y*sy, .64, 7)
                for i in SIDES:
                    ribbon(paint, 54*sx, y*sy + i*3.2, 3.6, .6)
            for i in range(4):
                ribbon(paint, sx*(37+i*2), sy*3.9, 1, 3.5, .027, -sx*sy*1.5)
    # Give each planar look real thickness at import, inset below the deck.
    for look, x in (("dark", 13.7), ("paint_white", 16.5), ("paint_orange", -21), ("paint_blue", 21)):
        f.block(look, (x, 0, 0), (.48, 1.9, .074))


def letters(piece, s):
    # Low-resolution stencil face. Bake the built-in type to triangles, no
    # external font and no backfaces hidden inside the enamel housing.
    font = bpy.data.curves.new("PressType", "FONT")
    font.body, font.align_x, font.align_y = "FOUR PRESSES", "CENTER", "CENTER"
    font.resolution_u, font.offset, font.shear, font.space_character = 2, .015, .15, 1.09
    obj = bpy.data.objects.new("PressType", font)
    bpy.context.scene.collection.objects.link(obj)
    bpy.context.view_layer.update()
    mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bm = bmesh.new()
    bm.from_mesh(mesh)
    for v in bm.verts:
        x, y, _ = v.co
        v.co = (-s * 82.76, s * 7.8 * x, 24 + 9.2*y)
    bm.normal_update()
    for face in bm.faces:
        if face.normal.x * s < 0:
            face.normal_flip()
    # The visible face looks back into court.
    piece.put("glow_white", bm)
    bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.meshes.remove(mesh)
    bpy.data.curves.remove(font)


def surround(w):
    for sx, team in TEAMS:
        x, paint, glow = 86 * sx, "paint_" + team, "glow_" + team
        # Clad the shell just outside the exact x=80 / y=65 collision lines.
        # The code hides Wall (only) with a complete art set. Trim stays.
        w.block("dark", (sx*81.09, 0, 6), (2, 130, 12))
        w.block("dark", (0, sx*66.09, 6), (164, 2, 12))
        w.block("dark", (sx*90, 0, 21), (3.6, 126, 22), 1)
        w.block("steel", (x, 0, 24), (5.4, 74, 13), .82)
        w.block("rubber", (sx*84, 0, 24), (2, 70, 10.7), .58)
        letters(w, -sx)
        for z in (17.5, 30.5):
            w.block(glow, (sx*83.1, 0, z), (.45, 71, .52))
        for sy in SIDES:
            y = 46 * sy
            for j in range(4):
                u = 13 + j*14
                # Flat enamel panels. Only the inward faces are ever seen.
                for look, d, wide, high in (("steel", .063, 6.85, 4.075), ("dark", .035, 6.15, 3.6)):
                    w.plate(look, [(sx*(80+d), sy*u-sx*a*wide, 5.8+b*high)
                                   for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))])
                for k in range(2):
                    for dz in SIDES:
                        pts = [(80.007*sx, sy*(u-3.32+4*k+a), 5.8+dz*b)
                               for a,b in ((0,0),(2,0),(3.64,2.78),(1.64,2.78))]
                        w.plate(paint, pts if sx*sy*dz < 0 else pts[::-1])
                for look, d, z, wide, high in (("steel", .063, 5.8, 9.8, 3.9),
                                               ("dark", .035, 5.8, 9.42, 3.42),
                                               (paint, .007, 8.31, 8.35, .22)):
                    w.plate(look, [(sx*(10+j*20)+sy*a*wide, sy*(65+d), z+b*high)
                                   for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))])
            # Accumulator banks, collared tanks and bundled return pipes.
            w.block("steel", (sx*90, y, 19), (6, 18, 32), 1.2)
            for j in range(3):
                v = y + (j - 1)*5.4
                w.drum(paint, (x, v, 25), 2.5, 25, 8, caps=False)
                for z in (15, 30, 36):
                    w.drum("dark", (x, v, z), 2.66, 1.64, 8, caps=False)
                w.drum("brushed", (x, v, 38.1), 1.74, 3.8, 8)
                w.drum(glow, (x, v, 32), 2.55, 1.3, 8)
            for z in (15, 19, 23, 27):
                w.block(paint, (sx*87.5, sy*59, z), (1.44, 7, 1.6), rot=(.3*sy,0,0))
            w.block("dark", (sx*40, sy*78, 16.5), (79.8, 6, 27))
            w.block("steel", (sx*40, sy*71, 16), (79.8, 5, 7))
            w.block(paint, (sx*40, sy*68.4, 16), (79.8, 1, 3.8))
            w.block(glow, (sx*40, sy*67.82, 14.77), (79.8, .32, .46))
            for z, look in ((22, "brushed"), (25, paint), (28, "steel")):
                w.drum(look, (sx*40, sy*71, z), 1.2, 79.8, 8, (0, pi/2, 0))
            for k in (9, 42, 56, 70):
                u = sx*k
                w.block("dark", (u, sy*71, 21), (4.2, 8, 19))
                w.block("steel", (u, sy*67.3, 20), (3.3, .9, 15))
                w.block("glow_white", (u, sy*67.3, 29), (2.5, .96, 1.6))
            # Four oblique slashes run along both flanks.
            for k in range(4):
                w.block("paint_white", (sx*(41+k*4.6), sy*74, 36), (2.6, 2, 11),
                        rot=(0, sx*.46, 0))
            w.block("dark", (sx*47, sy*75, 34), (28, 1.2, 17))


def bounds(objs):
    coords = [o.matrix_world @ v.co for o in objs for v in o.data.vertices]
    return tuple(Vector(fn(q) for q in zip(*coords)) for fn in (min, max))


def vector(v, centre=False):
    return f"Vector3.new({v.x:.3f}, {v.z:.3f}, {(-v.y if centre else v.y):.3f})"


def check_winding(name, o):
    # Exercise the imported faces, including transforms and winding. A
    # two-sided Cycles render alone can hide a backface in Roblox.
    for poly in o.data.polygons:
        c = (o.matrix_world @ poly.center) / FBX_SCALE
        n = (o.matrix_world.to_3x3() @ poly.normal).normalized()
        if name == "Floor" and c.z > .005 and abs(n.z) > .9:
            assert n.z > 0, (o.name, c, n)
        if name == "Surround":
            if abs(abs(c.x)-82.76) < .001 or 80 < abs(c.x) < 80.08:
                assert c.x*n.x < 0, (o.name, c, n)
            if 65 < abs(c.y) < 65.08:
                assert c.y*n.y < 0, (o.name, c, n)
        if name == "Beds" and abs(abs(c.x)-26) > 6.02 and abs(n.z) > .8 and c.z > .01:
            assert n.z > 0, (o.name, c, n)


def export_and_check(pieces):
    bpy.context.view_layer.update()
    count = total = 0
    for name, objs in pieces.items():
        lo, hi = bounds(objs)
        print(f"BOUNDS {name} size = {vector(hi-lo)}, centre = {vector((hi+lo)/2, True)}")
        if name == "Beds":
            peak = side = 0
            for obj in objs:
                for v in obj.data.vertices:
                    x, y, z = v.co
                    dx, dy = abs(abs(x)-26), abs(abs(y)-26)
                    height = min(8, (22-dx)/2)
                    peak = max(peak, z-height)
                    side = max(side, dy-8)
                    assert dx <= 22.1 and dy <= 8.1 and -.1 <= z <= height+.05, (obj.name, tuple(v.co))
            print(f"CLEARANCE tallest {peak:.4f} side relief {side:.4f}")
        if name == "Floor":
            assert hi.z <= .05
        if name in ("Gantry", "Surround"):
            for obj in objs:
                for v in obj.data.vertices:
                    x, y, z = v.co
                    assert abs(x) >= 80 or abs(y) >= 65 or z >= 38, (obj.name, tuple(v.co))
        tris = stats(objs)
        total += tris
        count += len(objs)
        path = os.path.join(ROOT, "exports", "presses", "BR_Presses_" + name + ".fbx")
        expected = {o.name: (bounds([o]), stats([o])) for o in objs}
        assert len(expected) == len(objs)
        for o in objs:
            o.scale *= FBX_SCALE
        bpy.context.view_layer.update()
        export_fbx(path, objs)  # then repair flush faces: unfight.py fix presses
        for o in objs:
            o.scale = (1, 1, 1)
            o.name = "Source_" + o.name
        before = set(bpy.data.objects)
        bpy.ops.import_scene.fbx(filepath=path, use_custom_normals=True)
        imported = list(set(bpy.data.objects) - before)
        assert set(expected) == {o.name for o in imported}, [o.name for o in imported]
        largest = 0
        for o in imported:
            ((a, b), n) = expected[o.name]
            low, high = bounds([o])
            largest = max(largest, max(high-low)*100)
            assert stats([o]) == n
            check_winding(name, o)
            assert max((a-low/FBX_SCALE).length, (b-high/FBX_SCALE).length) < .001
            me = o.data
            bpy.data.objects.remove(o, do_unlink=True)
            bpy.data.meshes.remove(me)
        for o in objs:
            o.name = o.name.removeprefix("Source_")
        assert largest < 2048
        print(f"ROUNDTRIP {name}: {len(objs)} parts {tris} tris max import {largest:.2f} OK")
    print(f"TOTAL {count} parts, {total} triangles", flush=True)
    assert count <= 40 and total <= 15000



def references(mats):
    gp = coll("Gameplay")
    solids = coll("Collision")
    # Same solid parts World hides once the Beds set loads. Toggle in the
    # viewport to inspect them. A cutaway overview renders these unclad.
    def place(bm, name, look="dark", collection=gp):
        o = finish(bm, name, mats[look], collection)
        if name in ("EndWall", "SideWall"):
            o.hide_render = o.hide_viewport = True
        return o
    for sx, team in TEAMS:
        paint, glow = "paint_" + team, "glow_" + team
        place(box((80, 130, 2), (40*sx, 0, -1)), "Floor_" + team, "floor_" + team)
        place(box((2, 130, 12), (sx*81, 0, 6)), "EndWall")
        place(box((164, 2, 12), (0, sx*66, 6)), "SideWall")
        place(box((.18, 130, .5), (sx*79.99, 0, 11.2)), "EndTrim", glow)
        place(box((.7, 129, .08), (sx*79.5, 0, .04)), "EndEdge", glow)
        place(cyl(4, .1, (sx*71, 0, .05)), "GoalPad", "rubber")
        place(band(4, 3.3, .18, (sx*71, 0, .1)), "GoalRing", glow)
        for r, inner, look, depth in ((6.3, 4.3, "steel", 1.25), (5.4, 4.35, glow, 1.5)):
            place(band(r, inner, depth, (sx*78, 0, 6), (0, pi/2, 0), verts=24), "Hoop", look)
        for sy in SIDES:
            x, y = sx*26, sy*26
            place(box((12, 16, 8), (x, y, 4)), "PressBed", paint, solids)
            for end in SIDES:
                place(wedge(x, y, end), "PressRamp", "steel", solids)
            place(box((80, .18, .5), (sx*40, sy*64.99, 11.2)), "SideTrim", glow)
            place(box((80, .7, .08), (sx*40, sy*64.5, .04)), "SideEdge", glow)
            place(box((2, 2, 38), (sx*88, sy*73, 19)), "Pylon")
            place(box((8, 3, 4), (sx*88, sy*73, 38)), "Flood", "glow_white")
    place(box((.4, 130, .05), (0,0,.03)), "Halfway", "paint_white")
    place(cyl(12, .08, (0,0,.04), verts=64), "Kickoff", "rubber")
    place(band(12, 11.3, .08, (0,0,.07), verts=64), "CentreRing", "glow_white")
    place(cyl(4, .1, (0,0,.08), verts=48), "Spot", "paint_white")
    place(cyl(1.3, 2.5, (0,0,1.5), verts=12, bevel=.48), "Core", "rubber")
    place(band(1.33, 1.18, .41, (0,0,1.56)), "CoreLight", "glow_gold")
    solids.hide_render = solids.hide_viewport = True
    for i, (x,y,z,t) in enumerate(((-26,26,8,"orange"), (-33,-13,0,"orange"),
                                   (47,-43,0,"blue"), (27,24,8,"blue"), (63,8,0,"blue"),
                                   (11,8,0,"blue"), (-18,-39,0,"orange"))):
        # Five-stud contestant in padded kit, facing the centre.
        for look, parts in (
            ("paint_" + t, [((1.08,1.95,1.68),(0,0,2.86)), ((1.28,1.33,1.25),(0,0,4.375))] +
             [((1.09,.68,1.1),(0,s*1.24,3.18)) for s in SIDES]),
            ("rubber", [((1.23,1.44,.46),(-.14*(1 if x>0 else -1),0,4.35))] +
             [((1,.77,2.11),(.26*s,s*.5,1.055)) for s in SIDES] +
             [((.86,.7,1.1),(-.18,s*1.21,2.38)) for s in SIDES]),
            ("paint_white", [((1.16,2,.25),(0,0,3.2))])):
            place(merge(*(box(size, Vector((x,y,z))+Vector(d), bevel=.11, seg=1)
                          for size,d in parts)), f"Scale_5_{i}_{look}", look)


def run():
    reset()
    bpy.context.preferences.filepaths.save_version = 0
    mats = halls.mats(lib())
    # Matte preview of ArenaDeck. Avoid specular hotspots hiding the lanes.
    for key in ("floor_blue", "floor_orange", "steel"):
        material = mats[key].node_tree.nodes["Principled BSDF"]
        material.inputs["Roughness"].default_value = .72
    for key in ("glow_white", "glow_blue", "glow_orange"):
        material = mats[key].node_tree.nodes["Principled BSDF"]
        material.inputs["Emission Strength"].default_value = 1.55
    pieces = {}
    for name, builder in zip(PIECES, (beds, gantry, floor, surround)):
        piece = Piece(name)
        builder(piece)
        pieces[name] = piece.bake(mats)
    export_and_check(pieces)
    references(mats)
    hall = coll("RectHallReference")
    halls.build_hall("Rect", halls.HALLS["Rect"], mats, hall)
    world("#8897AE", "#525962", 1.2)
    for sx in SIDES:
        for sy in SIDES:
            area((sx*55, sy*44, 41), (sx*17,sy*12,0), 34000, 36, (1,.93,.88))
        area((sx*36, 0, 70), (sx*26,0,25), 90000, 42, (.8,.89,1))
    area((0,0,34), (0,0,0), 17000, 30)
    views = {
        "overview": ((-223,-136,162),(0,0,7),60),
        "spawn": ((-54,-15,5),(4,1,9),87),
        "centre": ((-13,1,5),(29,0,10),97),
        "deck": ((-24,24,13),(8,15,9),97),
        "flank": ((-40,-48,5),(-13,-25,8),85),
        "goal": ((34,12,5),(74,0,10),91),
        "layout": ((0,-85,153),(0,0,0),83),
        "collision": ((0,-30,201),(0,0,0),69),
    }
    cams = {key: camera(a, b, fov, key) for key, (a,b,fov) in views.items()}
    bpy.context.scene.camera = cams["spawn"]
    bpy.context.scene.cycles.max_bounces = 2
    bpy.context.scene.cycles.diffuse_bounces = 1
    bpy.context.scene.cycles.glossy_bounces = 1
    bpy.context.scene.view_settings.view_transform = "Standard"
    if not DRAFT:
        save(os.path.join(ROOT, "blender", "presses.blend"))
    if "check-only" in sys.argv:
        return
    os.makedirs(OUT, exist_ok=True)
    for key, cam in cams.items():
        hall.hide_render = key in ("overview", "layout", "collision")
        if key == "layout":
            bpy.data.collections["Gantry"].hide_render = True
        if key == "collision":
            for n in PIECES:
                bpy.data.collections[n].hide_render = True
            bpy.data.collections["Collision"].hide_render = False
            for o in bpy.data.collections["Gameplay"].objects:
                if o.name.startswith(("EndWall", "SideWall")):
                    o.hide_render = False
        dest = os.path.join(OUT, key + ".png")
        render(dest, cam, (672,378) if DRAFT else (1280,720), 3 if DRAFT else 12)


if __name__ == "__main__":
    run()
