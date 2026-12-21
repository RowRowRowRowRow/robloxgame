# Lobby v3, "Follow the Fuse" (docs/handoff/lobby-v3.md): a plain floor, painted lines that leave the
# spawn and each end in one colour-blocked bay. Blue: the leaderboard, a giant cartoon bomb wearing the
# live screen. Gold: the cases. Pink: the Rink Captain stand. Violet: the practice arch.
# Axes: Blender X = Roblox X, Blender Y = Roblox -Z, Z up; the lobby origin is 0,0,0. From the spawn
# (0, 18) you look toward -Y, so +X is on the left.
# Writes art/exports/lobby/BR_LobbyV3.fbx, art/exports/halls/BR_Hall_LobbyV3.fbx, the collision boxes
# (src/server/LobbyCollision.luau's format) to art/exports/lobby/lobby_v3_collision.txt, and renders.
import math
import os
import sys

import bmesh
from mathutils import Vector

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(__file__))
import brlib as br

br.reset()
m = br.lib()
box, cyl, band = br.box, br.cyl, br.band
LOOKS = {  # new looks: also in ArtAssets FOUNDRY_LOOK
    "lobby_floor": "#B9B4C6", "lobby_wall": "#3D3F96", "lobby_wave": "#6A70D8", "lobby_roof": "#2B2C6B",
    "lobby_cream": "#E9DFC9", "lobby_navy": "#1E2350",
}
for key, colour in LOOKS.items():
    m[key] = br.mat(key, colour, rough=.6)
m["paint_pink"] = br.mat("Orchid", "#FF78CD", rough=.5)
m["paint_gold"] = br.mat("Gold", "#FFD23F", rough=.5)
m["paint_violet"] = br.mat("Violet", "#A77BFF", rough=.5)
m["paint_blue"] = br.mat("Blue", "#38C8FF", rough=.5)

BOARD_AT, BOARD_SIZE = (0, -22.4, 12.155), (26.35, 7.65)  # the live screen (Config.Lifetime.Board)
PODIUMS = [(0, 2.848), (5.2, 2.355), (-5.2, 1.913)]  # x and height of places 1, 2, 3
PODIUM_Y = -17.5
CASES, CAPTAIN = (25, -13), (-24, -15)  # bay centres
SPAWN = (0, 18)
sets = {"Lobby": [], "Hall": []}
boxes = []


def piece(group, name, look, *parts):
    obj = br.finish(br.merge(*parts), name + "__" + look, m[look], br.coll(group), weld=False)
    sets[group].append(obj)
    return obj


def solid(note, loc, size, yaw=0.0):
    """A collision box: Blender centre and size, turned `yaw` about up."""
    x, y, z = loc
    c, s = math.cos(yaw), math.sin(yaw)
    row = (x, z, -y, c, 0, -s, 0, 1, 0, size[0], size[2], size[1])
    boxes.append("\t\t{ " + ", ".join("%.3f" % (v + 0.0) for v in row) + " }, -- " + note)


def prism(points, z, depth, bevel=0.0):
    """A flat polygon (x, y) standing up by `depth` from z."""
    bm = bmesh.new()
    lo, hi = [[bm.verts.new((x, y, z + d)) for x, y in points] for d in (0, depth)]
    bm.faces.new(lo)
    bm.faces.new(hi)
    for i in range(len(lo)):
        bm.faces.new((lo[i - 1], lo[i], hi[i], hi[i - 1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    br._bevel(bm, bevel, 1)
    return bm


def upright(points, y, depth, bevel=0.0):
    """A flat polygon (x, z) facing +Y, `depth` thick, its front at y."""
    bm = prism(points, 0, depth, bevel)
    return br._xf(bm, (0, y, 0), (math.pi / 2, 0, 0), (1, 1, 1))


def rounded(points, radius, steps=5):
    """The path with its corners rounded off."""
    out = [Vector(points[0])]
    for a, b, c in zip(points, points[1:], points[2:]):
        a, b, c = Vector(a), Vector(b), Vector(c)
        p, q = b + (a - b).normalized() * radius, b + (c - b).normalized() * radius
        out += [(1 - t) ** 2 * p + 2 * t * (1 - t) * b + t * t * q for t in [i / steps for i in range(steps + 1)]]
    return out + [Vector(points[-1])]


def line(points, width, top, radius=4):
    """A painted line along the path, its top at `top`."""
    path = rounded(points, radius)
    left, right = [], []
    for i, p in enumerate(path):
        d1 = (p - path[i - 1]).normalized() if i else None
        d2 = (path[i + 1] - p).normalized() if i + 1 < len(path) else None
        d = ((d1 or d2) + (d2 or d1)).normalized()
        n = Vector((-d.y, d.x)) * width / 2 / max(.5, d.dot(d1 or d2))
        left.append(p + n)
        right.append(p - n)
    return prism([tuple(v) for v in left + right[::-1]], .01, top - .01)


def toward_spawn(at):
    return math.atan2(SPAWN[1] - at[1], SPAWN[0] - at[0])


def bay(name, look, at, radius=11, height=5):
    """A coloured floor disc with a thick curved wall behind it, opening toward the spawn."""
    front = toward_spawn(at)
    a0, a1 = front + math.radians(105), front + math.radians(255)
    piece("Lobby", name + "Disc", look, cyl(radius, .14, (*at, .08), verts=40),
          band(radius, radius - 1.6, height, (*at, height / 2), verts=48, a0=a0, a1=a1, bevel=.3, seg=1))
    caps = [band(radius + .3, radius - 1.9, .7, (*at, height + .3), verts=48, a0=a0 - .02, a1=a1 + .02, bevel=.2, seg=1)]
    count = 7
    for i in range(count):
        a = a0 + (a1 - a0) * (i + .5) / count
        r = radius - .8
        solid(name + " wall", (at[0] + r * math.cos(a), at[1] + r * math.sin(a), height / 2 + .3),
              (2 * (radius + .1) * math.sin((a1 - a0) / count / 2), 1.9, height + .6), a + math.pi / 2)
    return caps


# ---------------------------------------------------------------- floor, lines and low walls
piece("Lobby", "Floor", "lobby_floor", box((80, 60, .05), (0, 0, .025)))
cream = [band(5, 3.9, .12, (*SPAWN, .07), verts=48)]
piece("Lobby", "Rim", "lobby_navy", *[box(s, p, bevel=.15, seg=1) for s, p in (
    ((82, 1.2, .8), (0, 30.4, 6.2)), ((82, 1.2, .8), (0, -30.4, 6.2)),
    ((1.2, 60, .8), (40.4, 0, 6.2)), ((1.2, 60, .8), (-40.4, 0, 6.2)))])
piece("Lobby", "Walls", "lobby_wave", *[box(s, p) for s, p in (
    ((80, .3, 5.9), (0, 29.85, 2.95)), ((80, .3, 5.9), (0, -29.85, 2.95)),
    ((.3, 60, 5.9), (39.85, 0, 2.95)), ((.3, 24, 5.9), (-39.85, 18, 2.95)), ((.3, 24, 5.9), (-39.85, -18, 2.95)))])
W = 1.3
piece("Lobby", "LineGold", "paint_gold", line([(W, 13.3), (W, 6), (19.5, -12.2)], W, .11))
piece("Lobby", "LinePink", "paint_pink", line([(-W, 13.3), (-W, 6), (-19.3, -12), (-20, -12.7)], W, .11))
piece("Lobby", "LineViolet", "paint_violet", line([(-4.6, 18), (-18, 18), (-36, 0), (-39.5, 0)], W, .11),
      cyl(6, .14, (-38, 1, .08), verts=32))

# ---------------------------------------------------------------- bays
cream += bay("Cases", "paint_gold", CASES)
cream += bay("Captain", "paint_pink", CAPTAIN)

# ---------------------------------------------------------------- the leaderboard: a bomb wearing the screen
BALL, SQUASH, BALL_AT = 14.5, .42, Vector((0, -29.2, 13.2))


def on_ball(az, el, grow=0.0):
    """A point on the bomb: az from straight ahead toward +X, el up from its middle (degrees)."""
    a, e, r = math.radians(az), math.radians(el), BALL + grow
    return BALL_AT + Vector((r * math.cos(e) * math.sin(a), r * SQUASH * math.cos(e) * math.cos(a), r * math.sin(e)))


ball = br.sphere(BALL, segs=40, rings=20)
br._xf(ball, BALL_AT, scale=(1, SQUASH, 1))
bmesh.ops.bisect_plane(ball, geom=ball.verts[:] + ball.edges[:] + ball.faces[:], plane_co=(0, 0, 0),
                       plane_no=(0, 0, 1), clear_inner=True)
piece("Lobby", "Bomb", "lobby_navy", ball, cyl(4.6, 3, (0, -29.2, 28.2), verts=28, bevel=.5))


def shine(az0, az1, el, half):
    """A cartoon highlight: a rounded stripe lying on the ball."""
    bm, rows = bmesh.new(), []
    for i in range(13):
        t = i / 12
        w = half * math.sqrt(max(.0, 1 - (2 * t - 1) ** 6)) + .15
        rows.append([bm.verts.new(on_ball(az0 + (az1 - az0) * t, el + s * w, .12)) for s in (-1, 1)])
    for a, b in zip(rows, rows[1:]):
        bm.faces.new((a[0], a[1], b[1], b[0]))
    return bm


cream += [shine(22, 50, 49, 3.2), shine(56, 62, 49, 3.2)]
x, y, z = BOARD_AT
bw, bh = BOARD_SIZE
piece("Lobby", "Frame", "paint_blue", box((bw + 2.4, 3.4, bh + 2.4), (x, y - 1.95, z), bevel=.8),
      cyl(12.5, .14, (0, PODIUM_Y - 1, .08), verts=44), line([(0, 13.3), (0, -8)], W, .11),
      band(5.1, 4.3, .9, (0, -29.2, 27.6), verts=28),
      *[box((5, 4.6, h - .3), (px, PODIUM_Y, (h - .3) / 2), bevel=.25, seg=1) for px, h in PODIUMS])
piece("Lobby", "Screen", "void", box((bw + .3, .3, bh + .3), (x, y - .2, z), bevel=.1, seg=1))
cream += [box((5.2, 4.8, .4), (px, PODIUM_Y, h - .2), bevel=.12, seg=1) for px, h in PODIUMS]

# Its fuse: the blue line climbs in at the podiums and comes out at the top, burning.
fuse = rounded([(0, 29.4), (0, 33.5), (6, 34.5), (9.5, 33)], 2.4, 6)
cords = []
for a, b in zip(fuse, fuse[1:]):
    d = b - a
    mid = (a + b) / 2
    cords.append(cyl(.75, d.length + .25, (mid.x, -29.2, mid.y), (0, math.atan2(d.x, d.y), 0), verts=10))
cream += cords


def star(cx, cz, outer, inner, n, turn=0.0):
    return [(cx + r * math.sin(a), cz + r * math.cos(a)) for i in range(2 * n)
            for r, a in [((outer, inner)[i % 2], turn + math.pi * i / n)]]


piece("Lobby", "SparkOut", "paint_orange", upright(star(10, 32.8, 3.7, 1.9, 8), -29.6, .8))
piece("Lobby", "SparkIn", "glow_gold", upright(star(10, 32.8, 2.2, 1.2, 8, .2), -28.7, .5))

# ---------------------------------------------------------------- the practice arch (opening 10 x 7.5, facing +X)
arch = [box((3.4, 2.6, 8), (-38.6, s * 6.4, 4), bevel=.4, seg=1) for s in (-1, 1)]
arch += [box((3.4, 15.4, 3), (-38.6, 0, 9.1), bevel=.6, seg=1)]
piece("Lobby", "Arch", "paint_violet", *arch)
turned = (0, math.pi / 2, 0)
cream += [cyl(3.1, .9, (-38.3, 0, 13.2), turned, verts=28), box((.9, 1.4, 1.6), (-38.6, 0, 11))]
piece("Lobby", "Target", "paint_orange", band(2.7, 1.9, .3, (-37.8, 0, 13.2), turned, verts=28),
      cyl(1, .3, (-37.8, 0, 13.2), turned, verts=20))
piece("Lobby", "Doorway", "lobby_navy", box((.3, 10.4, 7.6), (-39.8, 0, 3.8)))
piece("Lobby", "Cream", "lobby_cream", *cream)

# ---------------------------------------------------------------- the hall (inner faces 52, 42; 40 high)
HX, HY, H = 52, 42, 40
piece("Hall", "HallWalls", "lobby_wall", *[box(s, p) for s, p in (
    ((2 * HX + 8, 4, H + 2), (0, HY + 2, H / 2 - 1)), ((2 * HX + 8, 4, H + 2), (0, -HY - 2, H / 2 - 1)),
    ((4, 2 * HY, H + 2), (HX + 2, 0, H / 2 - 1)), ((4, 2 * HY, H + 2), (-HX - 2, 0, H / 2 - 1)))])


def wave(length, base, height, n):
    """A row of round humps, (along, up)."""
    pts = [(-length / 2, 0)]
    step = length / n
    for i in range(n):
        c = -length / 2 + step * (i + .5)
        pts += [(c - step / 2 * math.cos(math.pi * k / 8), base + height * math.sin(math.pi * k / 8)) for k in range(9)]
    return pts + [(length / 2, 0)]


def turn(bm, yaw):
    return br._xf(bm, rot=(0, 0, yaw))


burst = [(x, min(max(z, 0), H - .5)) for x, z in star(0, 14, 40, 25, 11)]
piece("Hall", "HallWave", "lobby_wave", upright(burst, -HY + .5, .5),
      turn(upright(wave(2 * HX, 12, 5, 6), -HY + .5, .5), math.pi),
      turn(upright(wave(2 * HY, 12, 5, 5), -HX + .5, .5), math.pi / 2),
      turn(upright(wave(2 * HY, 12, 5, 5), -HX + .5, .5), -math.pi / 2))
piece("Hall", "HallRoof", "lobby_roof", box((2 * HX + 8, 2 * HY + 8, 2), (0, 0, H + 1)),
      *[box((2 * HX, 2.4, 2.4), (0, y, H - 1.2)) for y in (-21, 21)],
      *[cyl(7.4, 1.6, (x, 0, H - .9), verts=32) for x in (-24, 24)])
for i, lx in enumerate((-24, 24)):
    piece("Hall", "HallLobbyLamp%d" % (i + 1), "glow_white", cyl(6, .5, (lx, 0, H - 1.9), verts=32))

# ---------------------------------------------------------------- collision
for px, h in PODIUMS:
    solid("podium", (px, PODIUM_Y, h / 2), (5.2, 4.8, h))
solid("bomb, below the screen", (0, -27.3, 3.5), (20, 5.4, 7))
solid("screen", (x, y - 1.95, z), (bw + 2.4, 3.4, bh + 2.4))
solid("bomb top", (0, -29.2, 23), (20, 8, 10))
for s in (-1, 1):
    solid("arch post", (-38.6, s * 6.4, 4), (3.4, 2.6, 8))
solid("arch top", (-38.6, 0, 9.1), (3.4, 15.4, 3))
yaw = toward_spawn(CAPTAIN) - math.pi / 2
c, s = math.cos(yaw), math.sin(yaw)


def on_stand(lx, ly, lz):  # stand space: +Y toward the spawn
    return (CAPTAIN[0] + lx * c - ly * s, CAPTAIN[1] + lx * s + ly * c, lz)


solid("Captain stand base", on_stand(0, 0, .575), (13, 8, 1.15), yaw)
solid("Captain stand net", on_stand(0, -2.6, 4.7), (10, 1.8, 7), yaw)
solid("Captain stand crossbar", on_stand(0, -.3, 9), (12, 2.4, 2.2), yaw)
for side in (-1, 1):
    solid("Captain stand post", on_stand(side * 5, 0, 4.6), (1.1, 1.1, 7), yaw)

# ---------------------------------------------------------------- export
out = os.path.join(br.ROOT, "exports", "lobby")
br.bpy.context.view_layer.update()
for group, path in (("Lobby", os.path.join(out, "BR_LobbyV3.fbx")),
                    ("Hall", os.path.join(br.ROOT, "exports", "halls", "BR_Hall_LobbyV3.fbx"))):
    objs = sets[group]
    pts = [o.matrix_world @ v.co for o in objs for v in o.data.vertices]
    lo, hi = [[f(a) for a in zip(*pts)] for f in (min, max)]
    print("SET %s: %d meshes, %s tris" % (group, len(objs), br.stats(objs)))
    print("  Roblox size %.3f, %.3f, %.3f centre %.3f, %.3f, %.3f" % (
        hi[0] - lo[0], hi[2] - lo[2], hi[1] - lo[1], (hi[0] + lo[0]) / 2, (hi[2] + lo[2]) / 2, -(hi[1] + lo[1]) / 2))
    for o in objs:
        print("   ", o.name, br.stats([o]))
    br.export_fbx(path, objs)
with open(os.path.join(out, "lobby_v3_collision.txt"), "w", newline="\r\n") as f:
    f.write("\n".join(boxes) + "\n")
print("boxes", len(boxes), flush=True)

# ---------------------------------------------------------------- stand-ins for the renders only
r = br.coll("RenderOnly")


def prop(look, *parts):
    return br.finish(br.merge(*parts), "Prop", m[look], r, weld=False)


def face(bm, at, yaw_):
    return br._xf(bm, (*at, 0), (0, 0, yaw_))


for side in (-1, 1):  # two cases
    yw = toward_spawn(CASES) - math.pi / 2
    at = (CASES[0] + side * 5.8 * math.cos(yw), CASES[1] + side * 5.8 * math.sin(yw))
    prop("lobby_navy", face(box((6.4, 4.6, 3.8), (0, 0, 1.9), bevel=.4), at, yw),
         face(box((6.4, .3, 1.3), (0, 0, 9), bevel=.1), at, yw))
    prop("paint_orange" if side > 0 else "paint_violet", face(box((3, 1.4, 1.4), (0, 0, 6.4), bevel=.3), at, yw))
prop("ice", face(box((13, 8, 1.15), (0, 0, .575), bevel=.2), CAPTAIN, yaw)) if "ice" in m else prop(
    "lobby_cream", face(box((13, 8, 1.15), (0, 0, .575), bevel=.2), CAPTAIN, yaw))
prop("paint_pink", *[face(cyl(.4, 7.3, (sd * 5, 0, 4.65)), CAPTAIN, yaw) for sd in (-1, 1)],
     face(box((12, 2.4, 2.1), (0, -.3, 8.95), bevel=.3), CAPTAIN, yaw))
prop("void", face(box((11.5, .3, 1.7), (0, .95, 8.95)), CAPTAIN, yaw),
     face(upright([(0, 9.6), (2, 10.8), (2.2, 13.3), (0, 14), (-2.2, 13.3), (-2, 10.8)], .4, .6), CAPTAIN, yaw))
prop("paint_violet", *[face(upright([(sd * 1, 10), (sd * 7.2, 11.6), (sd * 7.9, 12.6), (sd * 1, 12)], 0, .8), CAPTAIN, yaw)
                      for sd in (-1, 1)])
for px, h in PODIUMS:  # avatars
    prop("paint_orange", box((2, 1, 2), (px, PODIUM_Y, h + 3), bevel=.1), box((1.2, 1.2, 1.2), (px, PODIUM_Y, h + 4.6), bevel=.3))
    prop("lobby_navy", box((2, 1, 2), (px, PODIUM_Y, h + 1), bevel=.1))
for i, col in enumerate((8.4, 0, -8.4)):  # the live screen's three lists
    prop("lobby_cream", *[box((6.5, .1, .7), (col, y, z + 1.4 - 1.5 * k)) for k in range(3)])
    prop("paint_gold", box((4, .1, .8), (col, y, z + 3)))

br.world("#C9CCE8", "#8E90B8", .55)
br.area((-24, 0, 37), (-24, 0, 0), 9000, 12)
br.area((24, 0, 37), (24, 0, 0), 9000, 12)
br.area((0, 34, 30), (0, -20, 8), 7000, 16)
shots = {"spawn": ((0, 28, 8), (0, -24, 9), 96), "left": ((-14, 20, 12), (20, -14, 5), 75),
         "right": ((14, 20, 12), (-28, -8, 5), 75)}
want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [*shots, "plan"]
folder = os.path.join(br.ROOT, "renders", "lobby_v3")
DRAFT = "draft" in want  # `-- draft spawn`: a small quick picture, about a minute
RES, SAMPLES = ((640, 360), 6) if DRAFT else ((1280, 720), 16)
for name, (pos, aim, fov) in shots.items():
    if name in want:
        br.render(os.path.join(folder, name + ".png"), br.camera(pos, aim, fov), RES, samples=SAMPLES)
if "plan" in want:
    for o in sets["Hall"]:
        o.hide_render = "Roof" in o.name or "Lamp" in o.name
    br.render(os.path.join(folder, "plan.png"), br.camera((0, 30, 95), (0, -1, 0), 55), RES if DRAFT else (1280, 960), samples=SAMPLES)
