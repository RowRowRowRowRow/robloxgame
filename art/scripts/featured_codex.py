# The Captain's Call turns a hockey goal into the players' entrance.
# A winged varsity C bursts above the crossbar like a crowd throwing its arms up.
# Goal sirens flank the live score strip. The price takes the away team's slot.
# The player steps out of the diamond net onto a strip of fresh ice.
import os
import sys
import math
import bmesh
from mathutils import Vector

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(__file__))
import brlib as br

br.reset()
m = br.lib()
m["paint_pink"] = br.mat("Orchid", "#FF78CD", coat=.4)
m["glow_pink"] = br.mat("Flash", "#FF78CD", emit="#FF78CD", estr=2)
m["paint_gold"] = br.mat("Gold", "#FFD23F", coat=.4)
m["ice"] = br.mat("Ice", "#BCEAFF", rough=.28)
group = br.coll("Captain")
objects = []
sides = (-1, 1)
box, cyl = br.box, br.cyl


def piece(name, look, *parts):
    obj = br.finish(br.merge(*parts), name + "__" + look, m[look], group, weld=False)
    objects.append(obj)
    return obj


def plate(points, y, depth, bevel=.05):
    mesh = bmesh.new()
    rows = [[mesh.verts.new((x, y + s * depth / 2, z)) for x, z in points] for s in sides]
    for row in rows:
        mesh.faces.new(row)
    a, b = rows
    for i in range(len(a)):
        mesh.faces.new((a[i-1], a[i], b[i], b[i-1]))
    bmesh.ops.recalc_face_normals(mesh, faces=mesh.faces[:])
    br._bevel(mesh, bevel)
    return mesh


def rod(a, b, radius, verts=12):
    delta = Vector(b) - Vector(a)
    return cyl(radius, delta.length, Vector(a) + delta / 2,
               delta.to_track_quat('Z', 'Y').to_euler(), verts=verts)


# Chamfered rink boards with a recessed illuminated seam and skate markings.
piece("Boards", "dark", box((13, 8, .72), (0, 0, .36), bevel=.26))
piece("Seam", "glow_pink", box((12.84, 7.84, .13), (0, 0, .73), bevel=.06))
piece("Crease", "ice", box((12.95, 7.95, .42), (0, 0, .94), bevel=.19))
piece("GoalLine", "paint_pink", box((11.9, .16, .025), (0, 0, 1.15)),
      br.band(3.5, 3.35, .025, (0, 0, 1.15), a0=math.pi))
piece("Marks", "paint_blue", *[box((.13, .64, .03), (s*x, -2.84, 1.15))
                               for s in sides for x in (3.9, 4.28, 4.66)])
piece("Bumpers", "paint_violet", *[box((2.5, .36, .61), (s*4.88, -3.88, .42), bevel=.1)
                                    for s in sides])
piece("Reflectors", "glow_white", *[box((.19, .07, .38), (s*x, -4.07, .42), (0, s*.4, 0))
                                     for s in sides for x in (4.45, 4.88, 5.31)])

# Clip both families of diagonal cords to a sloped back and two side returns.
def net(width, point):
    cords = []
    for direction in sides:
        for k in range(-7, math.ceil(width)+1):
            lo, hi = max(0, -k), min(7, width-k)
            if hi-lo > .01:
                cords.append(rod(*(point(k+t, t if direction == 1 else 7-t)
                                   for t in (lo, hi)), .034, 6))
    return cords


piece("Net", "brushed", *net(10, lambda u, v: (u-5, 3.5-.25*v, 1.15+v)),
      *[c for s in sides for c in net(3.5, lambda u, v: (5*s, u*(1-v/14), 1.15+v))])
piece("Cage", "steel", *[rod((5*s, 3.5, 1.15), (5*s, 1.75, 8.15), .15) for s in sides],
      *[rod((5*s, 0, 8.15), (5*s, 1.75, 8.15), .17) for s in sides],
      rod((-5, 1.75, 8.15), (5, 1.75, 8.15), .17))
piece("Posts", "paint_pink", *[cyl(.37, 7.3, (s*5, 0, 4.65)) for s in sides])
piece("Pads", "dark", *[cyl(.52, 2.3, (s*5, 0, 2.25), bevel=.12) for s in sides])
piece("Tape", "paint_white", *[cyl(.39, .25, (s*5, 0, z)) for s in sides for z in (3.7, 4.12, 7.3)])
piece("Pulse", "glow_pink", *[cyl(.54, .12, (s*5, 0, z)) for s in sides for z in (1.45, 3.02)])
piece("Crossbar", "paint_pink", box((12, 2.4, 2.12), (0, .3, 8.95), bevel=.36))
piece("Score", "void", box((11.55, .32, 1.73), (0, -.94, 8.95), bevel=.14))
piece("Divider", "glow_gold", *[box((.14, .08, .14), (1.14, -1.12, z)) for z in (8.68, 9.22)])
piece("Sockets", "dark", *[cyl(.78, .34, (s*5, .1, 10.14), bevel=.08) for s in sides])
piece("Sirens", "glow_orange", *[cyl(.59, 1.1, (s*5, .1, 10.84), r2=.49, bevel=.18) for s in sides])
piece("Caps", "brass", *[cyl(.54, .13, (s*5, .1, 11.36), bevel=.05) for s in sides])

# Three swept feathers per wing, each with a raised leading edge.
for i, length in enumerate((4.25, 6.12, 7.95)):
    z = 9.97 + i*.65
    def feather(s, trim):
        return plate([(s*x, h) for x, h in [(1, z+.05), (length-.84, z+.56),
                      (length, z+1.45), (1, z+.83)]] if not trim else
                     [(s*x, h) for x, h in [(1, z+.63), (length-.23, z+1.22),
                      (length-.04, z+1.42), (1, z+.8)]],
                     .92 if not trim else .51, .8 if not trim else .1)
    piece("Wing"+str(i), ("paint_violet", "paint_pink", "paint_gold")[i], *[feather(s, False) for s in sides])
    piece("Edge"+str(i), "glow_pink" if i < 2 else "glow_white", *[feather(s, True) for s in sides])

for scale, y, look in [(1, .22, "paint_gold"), (.9, -.12, "dark")]:
    piece("Shield", look, plate([(x*scale, 11.69+z*scale) for x, z in
          [(0,-2.07), (1.93,-.95), (2.21,1.6), (0,2.31), (-2.21,1.6), (-1.93,-.95)]], y, .54, .09))
letter = [(1.13,.39),(1.13,.85),(.69,1.29),(-.68,1.29),(-1.16,.81),(-1.16,-.8),
          (-.68,-1.28),(.69,-1.28),(1.13,-.84),(1.13,-.39),(.46,-.39),(.3,-.6),
          (-.31,-.6),(-.47,-.44),(-.47,.44),(-.31,.6),(.3,.6),(.46,.39)]
piece("Captain", "glow_pink", plate([(x, z+11.82) for x,z in letter], -.49, .28))

anchors = dict(Avatar=(0,-1.45,1.15), Prompt=(0,-3.65,2.3),
               Title=(-2.25,-1.16,8.95), Price=(3.4,-1.16,8.95))
for name, pos in anchors.items():
    piece("Anchor"+name, "void", box((.08,)*3, pos))

br.bpy.context.view_layer.update()
points = [obj.matrix_world @ v.co for obj in objects for v in obj.data.vertices]
print("Meshes", len(objects), "XYZ bounds", [(round(min(a),5), round(max(a),5)) for a in zip(*points)], flush=True)
br.export_fbx(os.path.join(br.ROOT, "exports/featured/BR_FeaturedCodex.fbx"), objects, flush=True)

# Render-only typography stands in for SurfaceGuis. No price is invented.
for obj in objects:
    obj.hide_render = obj.name.startswith("Anchor")
for key, value, width in [("Title", "RINK CAPTAIN", 6.1), ("Price", "OWNED", 3.7)]:
    br.bpy.ops.object.text_add(location=anchors[key], rotation=(math.pi/2,0,0))
    text = br.bpy.context.object
    text.data.body, text.data.align_x, text.data.align_y = value, 'CENTER', 'CENTER'
    text.data.offset = .016
    text.data.materials.append(m["glow_white" if key == "Title" else "glow_pink"])
    br.bpy.context.view_layer.update()
    text.scale *= width/text.dimensions.x
br.studio(floor_r=70, key=(8,-12,17), tgt=(0,0,7))
br.area((-8,-6,16), (0,0,8), 1250, 8, (.62,.72,1))
for view, pos in [("spawn",(0,-31,7)), ("angle",(18,-25,15))]:
    br.render(os.path.join(br.ROOT, "renders/featured/codex_"+view+".png"),
              br.camera(pos,(0,0,6.8),36), (1080,960), samples=12)
