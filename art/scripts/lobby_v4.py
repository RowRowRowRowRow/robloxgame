# Lobby v4, "Follow the Fuse", dressed (docs/handoff/lobby-v4.md): the workshop where the giant bomb is being built.
# Painted fuse lines leave the spawn and each end in one colour-blocked bay. Gold, in the middle: the cases under
# a giant hammer. Blue, on the left: the leaderboard bomb in its scaffolding, turned to the spawn. Pink: the Rink Captain stand. Violet: the practice arch.
# Axes: Blender X = Roblox X, Blender Y = Roblox -Z, Z up; the lobby origin is 0,0,0. From the spawn you look
# toward -Y, so +X is on the left. All geometry of one look is one mesh.
# Writes art/exports/lobby/BR_LobbyV4.fbx, art/exports/halls/BR_Hall_LobbyV4.fbx, the collision boxes
# (src/server/LobbyCollision.luau's format) to art/exports/lobby/lobby_v4_collision.txt, and renders.
import contextlib
import math
import os
import random
import sys

import bmesh
from mathutils import Vector

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(__file__))
import brlib as br

br.reset()
random.seed(4)
m = br.lib()
box, cyl, band, sphere = br.box, br.cyl, br.band, br.sphere
PI = math.pi
LOOKS = {  # new looks: also in ArtAssets FOUNDRY_LOOK, with their Roblox materials
    "lobby_floor": "#B4AFC4", "lobby_floor2": "#A19CB6", "lobby_wall": "#3D3F96", "lobby_wave": "#6A70D8",
    "lobby_roof": "#2B2C6B", "lobby_cream": "#E9DFC9", "lobby_navy": "#1E2350", "lobby_wood": "#C98A52",
    "lobby_leaf": "#3FAE7C", "lobby_print": "#2F6FC0", "hall_wall": "#3D3F96", "cloth_gold": "#F2C033", "cloth_pink": "#F06CC0",
    "cloth_blue": "#35B8EC", "cloth_violet": "#9A70EE", "ice": "#CAE1E8", "paint_orange": "#FF7138",
    "paint_pink": "#FF78CD", "paint_gold": "#FFD23F", "paint_violet": "#A77BFF", "paint_blue": "#38C8FF",
}
for key, colour in LOOKS.items():
    m[key] = br.mat("L4_" + key, colour, rough=.6)

RX, RY = 56, 36                      # the room's half sizes (Config.LobbyRoom)
HX, HY, H = 68, 48, 40               # the hall's inner faces (Config.Halls.Lobby)
SPAWN = (0, 22)
BOARD_AT, BOARD_SIZE = (0, -28, 12.155), (26.35, 7.65)  # the live screen, before `at_board` moves it
PODIUMS = [(0, 2.848), (5.2, 2.355), (-5.2, 1.913)]     # x and height of places 1, 2, 3
PODIUM_Y = -23
CASES, CAPTAIN = (0, -16), (-36, -13)  # bay centres
BOARD_SPOT = (34, -15)  # where the screen's middle stands; it faces the spawn
ARCH_Y = 10
BAY_R = 12
bins = {"Lobby": {}, "Hall": {}}
boxes = []
group = "Lobby"


def add(look, *parts):
    assert look in m, look
    bins[group].setdefault(look, []).extend(parts)


def move(bm, at=(0, 0, 0), yaw=0.0):
    return br._xf(bm, at if len(at) == 3 else (*at, 0), (0, 0, yaw))


def put(at, yaw, looks):
    """Parts built about the origin (front +Y), placed at `at` and turned by `yaw`."""
    for look, parts in looks.items():
        add(look, *[move(p, at, yaw) for p in parts])


def solid(note, loc, size, yaw=0.0):
    """A collision box: Blender centre and size, turned `yaw` about up."""
    boxes.append((note, tuple(loc), size, yaw))


def box_row(note, loc, size, yaw):
    x, y, z = loc
    c, s = math.cos(yaw), math.sin(yaw)
    row = (x, z, -y, c, 0, -s, 0, 1, 0, size[0], size[2], size[1])
    return "\t\t{ " + ", ".join("%.3f" % (round(v, 3) + 0.0) for v in row) + " }, -- " + note


@contextlib.contextmanager
def at_board():
    """What is built inside (about the screen at BOARD_AT, facing +Y) is moved to BOARD_SPOT and turned to the spawn."""
    before, n = {k: len(v) for k, v in bins[group].items()}, len(boxes)
    yield
    for look, parts in bins[group].items():
        for bm in parts[before.get(look, 0):]:
            br._xf(bm, to_board(0, 0), (0, 0, yaw_to_spawn(BOARD_SPOT)))
    for i in range(n, len(boxes)):
        note, (x, y, z), size, yaw = boxes[i]
        boxes[i] = (note, to_board(x, y, z), size, yaw + yaw_to_spawn(BOARD_SPOT))


def to_board(x, y, z=0.0):
    return local(BOARD_SPOT, yaw_to_spawn(BOARD_SPOT), x, y - BOARD_AT[1], z)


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


def flat(points, z):
    """Paint: one upward polygon."""
    area = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(points, points[1:] + points[:1]))
    bm = bmesh.new()
    bm.faces.new([bm.verts.new((x, y, z)) for x, y in (points if area > 0 else points[::-1])])
    return bm


def upright(points, y, depth, bevel=0.0):
    """A flat polygon (x, z) facing +Y, `depth` thick, its front at y."""
    return br._xf(prism(points, 0, depth, bevel), (0, y, 0), (PI / 2, 0, 0))


def rounded(points, radius, steps=5):
    out = [Vector(points[0])]
    for a, b, c in zip(points, points[1:], points[2:]):
        a, b, c = Vector(a), Vector(b), Vector(c)
        p, q = b + (a - b).normalized() * radius, b + (c - b).normalized() * radius
        out += [(1 - t) ** 2 * p + 2 * t * (1 - t) * b + t * t * q for t in [i / steps for i in range(steps + 1)]]
    return out + [Vector(points[-1])]


def ribbon(path, width, top):
    left, right = [], []
    for i, p in enumerate(path):
        d1 = (p - path[i - 1]).normalized() if i else None
        d2 = (path[i + 1] - p).normalized() if i + 1 < len(path) else None
        d = ((d1 or d2) + (d2 or d1)).normalized()
        n = Vector((-d.y, d.x)) * width / 2 / max(.5, d.dot(d1 or d2))
        left.append(p + n)
        right.append(p - n)
    return prism([tuple(v) for v in left + right[::-1]], .01, top - .01)


def rod(a, b, r, verts=6):
    a, b = Vector(a), Vector(b)
    d = b - a
    return br._xf(cyl(r, d.length, verts=verts), (a + b) / 2, d.to_track_quat('Z', 'Y').to_euler())


def star(cx, cz, outer, inner, n, turn=0.0):
    return [(cx + r * math.sin(a), cz + r * math.cos(a)) for i in range(2 * n)
            for r, a in [((outer, inner)[i % 2], turn + PI * i / n)]]


def disc(r, z, at, verts=32):
    return flat([(at[0] + r * math.cos(2 * PI * i / verts), at[1] + r * math.sin(2 * PI * i / verts)) for i in range(verts)], z)


def toward_spawn(at):
    return math.atan2(SPAWN[1] - at[1], SPAWN[0] - at[0])


def yaw_to_spawn(at):
    return toward_spawn(at) - PI / 2


def local(at, yaw, x, y, z=0.0):
    c, s = math.cos(yaw), math.sin(yaw)
    return (at[0] + x * c - y * s, at[1] + x * s + y * c, z)


# ---------------------------------------------------------------- the floor: deck plates (the code floor shows in the seams)
STEP = 8
for i in range(int(2 * RX / STEP)):
    for j in range(int(2 * RY / STEP)):
        x, y = -RX + STEP * (i + .5), -RY + STEP * (j + .5)
        h = STEP / 2 - .09
        c = .7
        pts = [(x - h + c, y - h), (x + h - c, y - h), (x + h, y - h + c), (x + h, y + h - c),
               (x + h - c, y + h), (x - h + c, y + h), (x - h, y + h - c), (x - h, y - h + c)]
        tone = "lobby_floor2" if random.random() < .3 else "lobby_floor"
        add(tone, flat(pts, .08))
        if random.random() < .22:  # a riveted patch or a grille
            if random.random() < .5:
                add("lobby_navy", *[box((4.4, .28, .06), (x, y + k * .75, .1)) for k in range(-2, 3)])
            else:
                add("lobby_floor" if tone == "lobby_floor2" else "lobby_floor2", flat([(x - 2, y - 2), (x + 2, y - 2), (x + 2, y + 2), (x - 2, y + 2)], .11))
                add("lobby_navy", *[disc(.16, .13, (x + a, y + b), 6) for a in (-1.6, 1.6) for b in (-1.6, 1.6)])
# hazard edge
E = 1.5
for s in (-1, 1):
    add("lobby_navy", box((2 * RX, E, .1), (0, s * (RY - E / 2 - .3), .07)), box((E, 2 * RY - 2 * E, .1), (s * (RX - E / 2 - .3), 0, .07)))
    for i in range(int(2 * RX / 3)):
        x, y0 = -RX + 1 + 3 * i, s * (RY - E / 2 - .3)
        add("paint_orange", flat([(x, y0 - E / 2), (x + 1.3, y0 - E / 2), (x + 2.3, y0 + E / 2), (x + 1, y0 + E / 2)], .14))
    for i in range(int((2 * RY - 4) / 3)):
        y, x0 = -RY + 2.4 + 3 * i, s * (RX - E / 2 - .3)
        add("paint_orange", flat([(x0 - E / 2, y), (x0 + E / 2, y + 1), (x0 + E / 2, y + 2.3), (x0 - E / 2, y + 1.3)], .14))

# ---------------------------------------------------------------- the fuse lines, with burning arrows
W = 1.5


def fuse_line(look, points, radius=5):
    path = rounded(points, radius)
    add("lobby_navy", ribbon(path, W + .7, .13))
    add(look, ribbon(path, W, .17))
    left = 4.0
    for a, b in zip(path, path[1:]):
        d = b - a
        while left < d.length:
            p, u = a + d.normalized() * left, d.normalized()
            n = Vector((-u.y, u.x))
            tip = [p + u * .75, p + n * .5 - u * .1, p + n * .5 - u * .6, p + u * .2, p - n * .5 - u * .6, p - n * .5 - u * .1]
            add("lobby_cream", flat([tuple(v) for v in tip], .2))
            left += 4.5
        left -= d.length


SX, SY = SPAWN
fuse_line("paint_gold", [(0, SY - 5), (0, -6)])
fuse_line("paint_blue", [(2.4, SY - 4.4), (2.4, 9), (15, 0), (23, -5)])
fuse_line("paint_pink", [(-2.4, SY - 4.4), (-2.4, 9), (-18, 0), (-27, -7)])
fuse_line("paint_violet", [(-4.8, SY), (-30, SY), (-44, ARCH_Y), (-50, ARCH_Y)])
add("lobby_navy", disc(6.2, .15, SPAWN, 40))
add("lobby_cream", band(5.7, 4.8, .1, (*SPAWN, .15), verts=40))
add("paint_orange", flat([(SX + x, SY + y) for x, y in star(0, 0, 4.4, 2.7, 10)], .18))
add("paint_gold", flat([(SX + x, SY + y) for x, y in star(0, 0, 2.7, 1.7, 10, .3)], .21))

# ---------------------------------------------------------------- the low walls (6 high): kick plate, ribs, stripe, rim
ARCH_GAP = (ARCH_Y - 7.7, ARCH_Y + 7.7)
runs = [((0, RY), 2 * RX, PI), ((0, -RY), 2 * RX, 0), ((RX, 0), 2 * RY, PI / 2)]
for a, b in ((-RY, ARCH_GAP[0]), (ARCH_GAP[1], RY)):
    runs.append(((-RX, (a + b) / 2), b - a, -PI / 2))
for at, length, yaw in runs:  # built facing +Y, the wall's face at y=0
    n = max(1, round(length / 8))
    ribs = [box((.9, .6, 5.9), (-length / 2 + length * i / n, .3, 2.95)) for i in range(n + 1)]
    slats = [box((length / n - 2.4, .16, .3), (-length / 2 + length * (i + .5) / n, .34, 1.6 + .6 * k)) for i in range(n) if i % 3 == 1 for k in range(4)]
    put(at, yaw, {"lobby_wave": [box((length, .3, 5.9), (0, .15, 2.95))], "lobby_wall": ribs + slats,
                  "lobby_navy": [box((length, .42, .9), (0, .21, .45))], "paint_orange": [box((length, .4, .45), (0, .2, 4.9))]})
add("lobby_navy", *[box(s, p, bevel=.15, seg=1) for s, p in (
    ((2 * RX + 2, 1.3, .8), (0, RY + .4, 6.2)), ((2 * RX + 2, 1.3, .8), (0, -RY - .4, 6.2)),
    ((1.3, 2 * RY, .8), (RX + .4, 0, 6.2)), ((1.3, 2 * RY, .8), (-RX - .4, 0, 6.2)))])


# ---------------------------------------------------------------- props
def crate(at, size, yaw=0.0, z=0.0, hard=True):
    w, h = size, size * .82
    e = size * .09
    put((*at, z), yaw, {
        "lobby_wood": [box((w, w, h), (0, 0, h / 2))],
        "lobby_navy": [box((w + .16, w + .16, e * 1.6), (0, 0, k)) for k in (e, h - e)] +
                      [box((e * 1.6, w + .12, h), (sx * w * .3, 0, h / 2)) for sx in (-1, 1)]})
    if hard:
        solid("crate", (*at, z + h / 2), (w, w, h), yaw)
    return z + h


def barrel(at, look="paint_orange", z=0.0):
    put((*at, z), random.random() * 3, {
        "lobby_navy": [cyl(1.45, 3.8, (0, 0, 1.9), verts=12)],
        look: [cyl(1.6, .9, (0, 0, 1.9), verts=12)],
        "steel": [cyl(1.6, .22, (0, 0, k), verts=12) for k in (.35, 3.5)]})
    solid("barrel", (*at, z + 1.9), (2.7, 2.7, 3.8))


def spool(at, cord="lobby_cream", r=2.1, h=2.5):
    """A spool of fuse cord, the height of a seat."""
    put(at, random.random() * 3, {
        "lobby_wood": [cyl(r, .4, (0, 0, k), verts=16) for k in (.2, h - .2)],
        cord: [cyl(r * .78, .42, (0, 0, .62 + .42 * k), verts=14, r2=r * .72) for k in range(int((h - .8) / .42) + 1)],
        "lobby_navy": [cyl(r * .25, .1, (0, 0, h + .03), verts=10)]})
    solid("spool", (*at, h / 2), (r * 1.7, r * 1.7, h))


def topiary(at, r=2.3):
    """A bush clipped into a bomb."""
    z = 1.7 + r * .85
    put(at, yaw_to_spawn(at), {
        "lobby_cream": [cyl(1.5, 1.9, (0, 0, .95), verts=8, r2=1.95), rod((0, 0, z + r + .5), (.5, 0, z + r + 1.5), .16, 6),
                        rod((.5, 0, z + r + 1.45), (1.3, 0, z + r + 1.8), .16, 6)],
        "lobby_navy": [cyl(2.05, .4, (0, 0, 1.8), verts=8)],
        "lobby_leaf": [sphere(r, (0, 0, z), 12, 8), cyl(.85, .9, (0, 0, z + r + .1), verts=10)],
        "paint_orange": [upright(star(1.6, z + r + 1.95, .75, .35, 6), .15, .3)]})
    solid("topiary", (*at, 2.5), (3.4, 3.4, 5))


def toolbox(at, yaw, look="paint_orange"):
    put(at, yaw, {
        look: [box((4.6, 2.4, 3.6), (0, 0, 2.2), bevel=.15, seg=1)],
        "lobby_navy": [box((4.8, 2.6, .5), (0, 0, .35))] + [box((4.1, .1, .1), (0, 1.22, k)) for k in (1.5, 2.4, 3.2)],
        "brushed": [box((1.6, .25, .2), (0, 1.3, k)) for k in (1.1, 2, 2.85, 3.6)]})
    solid("toolbox", (*at, 2), (4.8, 2.6, 4), yaw)


def tyres(at, count, look="paint_violet"):
    for i in range(count):
        o = (at[0] + random.uniform(-.2, .2), at[1] + random.uniform(-.2, .2), .62 + 1.2 * i)
        add(look if i % 2 else "rubber", br.torus(1.45, .64, o, major=12, minor=5))
    solid("tyres", (*at, .6 * count), (3.7, 3.7, 1.2 * count))


def small_bomb(at, r, z, look="paint_blue", yaw=0.0, segs=10):
    put((*at, z), yaw, {"lobby_navy": [sphere(r, (0, 0, r), segs, segs // 2 + 1)],
                        look: [cyl(r * .38, r * .4, (0, 0, 2 * r), verts=8)],
                        "lobby_cream": [rod((0, 0, 2.1 * r), (r * .3, 0, 2.75 * r), r * .09, 5)]})


def bay(name, look, at):
    """A coloured floor disc with a thick curved, ribbed wall behind it, opening toward the spawn."""
    front = toward_spawn(at)
    r, height = BAY_R, 5
    a0, a1 = front + math.radians(108), front + math.radians(252)
    add("lobby_navy", disc(r + .5, .15, at, 44))
    add(look, disc(r - .1, .18, at, 44), band(r, r - 1.6, height, (*at, height / 2), verts=48, a0=a0, a1=a1, bevel=.3, seg=1))
    add("lobby_cream", band(r + .3, r - 1.9, .7, (*at, height + .3), verts=48, a0=a0 - .02, a1=a1 + .02, bevel=.2, seg=1))
    add("lobby_navy", band(r + .1, r - 1.75, .8, (*at, .4), verts=48, a0=a0, a1=a1))
    n = 28  # dashes round the open edge
    for i in range(n):
        a = 2 * PI * i / n
        if math.cos(a - front) > math.cos(math.radians(100)):
            q = [(at[0] + rr * math.cos(a + d), at[1] + rr * math.sin(a + d)) for rr, d in ((r - .9, -.06), (r - .3, -.06), (r - .3, .06), (r - .9, .06))]
            add("lobby_cream", flat(q, .21))
    count = 7
    for i in range(count + 1):  # ribs on the inner face
        a = a0 + (a1 - a0) * i / count
        add("lobby_navy", move(box((.5, .7, height - .3), (0, 0, height / 2)), (at[0] + (r - 1.6) * math.cos(a), at[1] + (r - 1.6) * math.sin(a), 0), a))
    for i in range(count):
        a = a0 + (a1 - a0) * (i + .5) / count
        rr = r - .8
        solid(name + " wall", (at[0] + rr * math.cos(a), at[1] + rr * math.sin(a), height / 2 + .3),
              (2 * (r + .1) * math.sin((a1 - a0) / count / 2), 1.9, height + .6), a + PI / 2)


# ---------------------------------------------------------------- gold: the cases, under a giant hammer
bay("Cases", "paint_gold", CASES)
yw = yaw_to_spawn(CASES)
at = local(CASES, yw, 0, -15.4)[:2]
hammer = {
    "lobby_navy": [cyl(3.4, 1.4, (0, 0, .7), verts=12, r2=2.8), cyl(1.05, 3.4, (0, 0, 9.4), verts=10)],
    "lobby_wood": [cyl(.8, 13, (0, 0, 7), verts=10)],
    "paint_orange": [box((9.6, 5, 5), (0, 0, 15.4), bevel=.6, seg=1)],
    "paint_gold": [box((1.3, 5.5, 5.5), (sx * 3.4, 0, 15.4), bevel=.25, seg=1) for sx in (-1, 1)] + [cyl(1.3, .6, (0, 0, 18.1), verts=10)],
    "lobby_cream": [cyl(1.6, .3, (0, 2.6, 15.4), (PI / 2, 0, 0), verts=16)]}
K = 1.4
put(at, yw, {look: [br._xf(b, scale=(K, K, K)) for b in parts] for look, parts in hammer.items()})
solid("giant hammer", (*at, 9), (6.4, 6.4, 18), yw)
for dx, dy, size, turn in ((-11.5, -15.5, 4, .2), (-15.6, -16.2, 3, -.3), (10.4, -15.6, 4, -.15)):
    p = local(CASES, yw, dx, dy)[:2]
    if abs(p[0]) < RX - 2.5 and abs(p[1]) < RY - 2.5:
        top = crate(p, size, yw + turn)
        if size >= 4:
            crate(p, size * .66, yw + turn + .5, top)

# the hammer line: a press drops hammer heads on a belt along the +X wall
LX, L0, L1 = RX - 4, 4, 23
add("lobby_navy", box((4.6, L1 - L0, .7), (LX, (L0 + L1) / 2, 2.3)), *[box((4.2, .6, 2), (LX, L0 + 1 + k * (L1 - L0 - 2) / 4, 1)) for k in range(5)])
add("rubber", box((3.6, L1 - L0 + .6, .3), (LX, (L0 + L1) / 2, 2.75), bevel=.1, seg=1))
add("paint_gold", *[box((.3, L1 - L0, .8), (LX + s * 2.2, (L0 + L1) / 2, 2.75)) for s in (-1, 1)])
add("lobby_cream", *[flat([(LX - 1.2, y), (LX, y - .8), (LX + 1.2, y), (LX + 1.2, y + .5), (LX, y - .3), (LX - 1.2, y + .5)], 2.93) for y in [L0 + 1 + 1.9 * k for k in range(10)]])
for k, look in enumerate(("paint_blue", "paint_orange", "paint_violet", "paint_gold")):
    y = L0 + 2.4 + 4.6 * k
    add(look, box((2.8, 1.5, 1.5), (LX, y, 3.7), (0, 0, .15 * (-1) ** k), bevel=.2, seg=1))
    add("brushed", *[box((.4, 1.7, 1.7), (LX + s * .9, y, 3.7), (0, 0, .15 * (-1) ** k)) for s in (-1, 1)])
    add("lobby_navy", cyl(.45, .5, (LX, y, 4.6), verts=8))
PY = L1 + 3.6
add("lobby_wall", box((6.6, 7, 10), (LX - .1, PY, 5), bevel=.4, seg=1))
add("lobby_navy", box((4, .3, 3), (LX, PY - 3.5, 4.4)), box((7, 7.4, .9), (LX - .1, PY, .45)))
add("paint_gold", box((6.9, 7.3, .8), (LX - .1, PY, 8.4)), cyl(1.4, .4, (LX - 3.5, PY + 1.4, 5.6), (0, PI / 2, 0), verts=16))
add("lobby_cream", cyl(1.1, .5, (LX - 3.5, PY + 1.4, 5.6), (0, PI / 2, 0), verts=16), box((.3, 2, .7), (LX - 3.45, PY - 1.6, 6.3)), box((.3, 2, .7), (LX - 3.45, PY - 1.6, 5)))
add("paint_orange", box((.6, .2, 1.2), (LX - 3.7, PY + 1.6, 5.9), (.6, 0, 0)), cyl(1.1, 1, (LX - 1.4, PY - 1.6, 10.5), verts=12))
add("steel", rod((LX + 1.4, PY + 1, 10), (LX + 1.4, PY + 1, 27), .8, 10), *[cyl(1.15, .6, (LX + 1.4, PY + 1, z), verts=10) for z in (10.3, 18, 26.5)])
solid("hammer line belt", (LX, (L0 + L1) / 2, 1.5), (4.7, L1 - L0, 3))
solid("hammer line press", (LX - .1, PY, 5), (6.6, 7, 10))

# ---------------------------------------------------------------- pink: the Rink Captain, on ice
bay("Captain", "paint_pink", CAPTAIN)
yw = yaw_to_spawn(CAPTAIN)
add("ice", disc(9.6, .21, CAPTAIN, 36))
put((*CAPTAIN, 0), yw, {"paint_pink": [flat([(-9, 5.2), (9, 5.2), (8.8, 5.8), (-8.8, 5.8)], .24)],
                        "paint_blue": [disc(.5, .24, (sx * 6.4, 3.2), 12) for sx in (-1, 1)]})
at = local(CAPTAIN, yw, 0, -15)[:2]
for s in (-1, 1):  # two giant crossed sticks behind the bay
    lean = s * .42  # blades up, crossing at the puck
    up, side = Vector((math.sin(lean), 0, math.cos(lean))), Vector((math.cos(lean), 0, -math.sin(lean)))
    foot = Vector((-s * 6.4, s * .5, 1))
    tip = foot + up * 24
    put(at, yw, {"lobby_wood": [rod(foot, tip, .6, 6)],
                 "paint_pink": [rod(foot, foot + up * 3, .72, 6), rod(tip - up * 3, tip - up * 1.2, .72, 6)],
                 "lobby_navy": [rod(tip - side * s * .4, tip + side * s * 5 + up * .6, .9, 6)]})
add("lobby_navy", move(cyl(2.9, 1.3, (0, 1.3, 15.4), (PI / 2, 0, 0), verts=20), at, yw))
add("paint_pink", move(band(2.4, 1.7, .2, (0, 2.05, 15.4), (PI / 2, 0, 0), verts=20), at, yw))
solid("crossed sticks", (*at, 3), (13, 2, 6), yw)
p = local(CAPTAIN, yw, 13.2, -7)[:2]  # pucks
for i, (dx, dy, k) in enumerate([(0, 0, 0), (2.5, .6, 0), (1.1, 2.3, 0), (1.2, .9, 1), (.2, .3, 1), (.9, .8, 2)]):
    o = (p[0] + dx, p[1] + dy, .45 + .85 * k)
    add("lobby_navy", cyl(1.25, .8, o, verts=14))
    add("paint_pink", cyl(.7, .06, (o[0], o[1], o[2] + .42), verts=10))
solid("pucks", (p[0] + 1.1, p[1] + 1, 1.3), (4.6, 4.4, 2.6))
p = local(CAPTAIN, yw, -13.8, 1.5)[:2]  # the bench
put(p, yw + .9, {"lobby_wood": [box((6.4, 1.8, .4), (0, 0, 2)), box((6.4, .35, 1.3), (0, -.9, 3.4))],
                 "paint_pink": [box((.5, 1.9, 4), (sx * 2.7, -.2, 2)) for sx in (-1, 1)]})
solid("bench", (*p, 1.1), (6.4, 1.8, 2.2), yw + .9)

# ---------------------------------------------------------------- blue: the leaderboard bomb in its scaffolding
with at_board():
    BALL, SQUASH, BALL_AT = 15.5, .42, Vector((0, -35, 13.6))


    def on_ball(az, el, grow=0.0):
        """A point on the bomb: az from straight ahead toward +X, el up from its middle (degrees)."""
        a, e, r = math.radians(az), math.radians(el), BALL + grow
        return BALL_AT + Vector((r * math.cos(e) * math.sin(a), r * SQUASH * math.cos(e) * math.cos(a), r * math.sin(e)))


    def strip(points):
        """Two rows of points on the ball, joined."""
        bm = bmesh.new()
        rows = [[bm.verts.new(p) for p in row] for row in points]
        for a, b in zip(rows, rows[1:]):
            bm.faces.new((a[0], a[1], b[1], b[0]))
        return bm


    ball = br._xf(sphere(BALL, segs=36, rings=18), BALL_AT, scale=(1, SQUASH, 1))
    bmesh.ops.bisect_plane(ball, geom=ball.verts[:] + ball.edges[:] + ball.faces[:], plane_co=(0, 0, 0), plane_no=(0, 0, 1), clear_inner=True)
    top = BALL_AT.z + BALL
    add("lobby_navy", ball, cyl(4.7, 3, (0, BALL_AT.y, top + .2), verts=28, bevel=.5))
    for az0, az1, half in ((22, 50, 3.2), (56, 62, 3.2)):  # the cartoon highlight
        rows = []
        for i in range(13):
            t = i / 12
            w = half * math.sqrt(max(.0, 1 - (2 * t - 1) ** 6)) + .15
            rows.append([on_ball(az0 + (az1 - az0) * t, 49 + s * w, .14) for s in (-1, 1)])
        add("lobby_cream", strip(rows))
    for az in (-62, -20, 20, 62):  # plate seams and bolts
        add("lobby_wall", strip([[on_ball(az + s * .9 / max(.25, math.cos(math.radians(el))), el, .1) for s in (-1, 1)] for el in range(22, 71, 6)]))
        for el in (26, 38, 62):
            for s in (-1, 1):
                add("brushed", sphere(.32, on_ball(az + s * 3.4 / math.cos(math.radians(el)), el, .05), 5, 3))
    rows = [[on_ball(az, e, .16) for e in (32, 46)] for az in range(-48, -29, 3)]  # an orange patch still being bolted on
    add("paint_orange", strip(rows))
    add("lobby_cream", *[sphere(.34, on_ball(a, e, .15), 6, 4) for a in (-46, -32) for e in (34, 44)])

    x, y, z = BOARD_AT
    bw, bh = BOARD_SIZE
    add("paint_blue", box((bw + 2.4, 3.4, bh + 2.4), (x, y - 1.95, z), bevel=.8), band(5.2, 4.4, .9, (0, BALL_AT.y, top - .4), verts=28),
        *[box((5, 4.6, h - .3), (px, PODIUM_Y, (h - .3) / 2), bevel=.25, seg=1) for px, h in PODIUMS])
    add("lobby_navy", disc(13, .15, (0, PODIUM_Y + .4), 44), *[cyl(.34, .3, (sx * (bw / 2 + .55), y - .2, z + sz * (bh / 2 + .5)), (PI / 2, 0, 0), verts=8) for sx in (-1, 0, 1) for sz in (-1, 1)])
    add("paint_blue", disc(12.4, .18, (0, PODIUM_Y + .4), 44))
    add("lobby_cream", band(11.7, 11.2, .06, (0, PODIUM_Y + .4, .19), verts=44), *[box((5.2, 4.8, .4), (px, PODIUM_Y, h - .2), bevel=.12, seg=1) for px, h in PODIUMS])
    add("void", box((bw + .3, .3, bh + .3), (x, y - .2, z), bevel=.1, seg=1))
    for sx in (-1, 1):  # bulbs along the frame's top
        add("lobby_navy", *[box((.35, 1, 3), (sx * 9, y - .8, z + bh / 2 + 2))])
    fuse = rounded([(0, top + 1), (0, top + 4.6), (6, top + 5.4), (9.5, top + 4)], 2.4, 6)
    for a, b in zip(fuse, fuse[1:]):
        add("lobby_cream", rod((a.x, BALL_AT.y, a.y), (b.x, BALL_AT.y, b.y), .8, 10))
    add("paint_orange", upright(star(10, top + 3.8, 3.7, 1.9, 8), BALL_AT.y - .4, .8))
    add("glow_gold", upright(star(10, top + 3.8, 2.2, 1.2, 8, .2), BALL_AT.y + .5, .5))

    for s in (-1, 1):  # scaffold towers
        cx, cy, wx, wy, levels = s * 20.2, -31, 2.7, 2.5, (7.5, 15, 22.5)
        posts = [(cx + a * wx, cy + b * wy) for a in (-1, 1) for b in (-1, 1)]
        add("steel", *[rod((px, py, 0), (px, py, 25.5), .24) for px, py in posts])
        add("lobby_navy", *[box((1.1, 1.1, .3), (px, py, .15)) for px, py in posts])
        lo = 0
        for i, lv in enumerate(levels):
            add("lobby_wood", *[box((1.7, 2 * wy + 1, .3), (cx + k * 1.85, cy, lv)) for k in (-1, 0, 1)])
            add("paint_orange", *[rod((cx - wx, cy + b * wy, lv + 2.4), (cx + wx, cy + b * wy, lv + 2.4), .18) for b in (-1, 1)])
            add("steel", rod((cx - wx, cy + wy, lo + .3), (cx + wx, cy + wy, lv - .2), .15), rod((cx + wx, cy + wy, lo + .3), (cx - wx, cy + wy, lv - .2), .15))
            lo = lv
        add("paint_orange", *[rod((cx - s * 3.3, cy + 1.6 * b - .2, 0), (cx - s * 3.3, cy + 1.6 * b - .2, 24), .16) for b in (-.5, .5)])
        add("paint_orange", *[rod((cx - s * 3.3, cy - 1, k * 1.5), (cx - s * 3.3, cy + .6, k * 1.5), .12, 4) for k in range(1, 16)])
        put((cx, cy, levels[1] + .15), 0, {"lobby_navy": [cyl(1, 1.9, (.6, .4, .95), verts=10)], "paint_blue": [cyl(1.08, .6, (.6, .4, 1), verts=10)]})
        put((cx, cy, levels[0] + .15), .2 * s, {"paint_gold": [box((2.6, 1.5, 1.3), (0, .8, .65), bevel=.1, seg=1)], "lobby_navy": [box((1, .3, .3), (0, .8, 1.5))]})
        solid("scaffold", (cx, cy, 12), (6, 5.6, 24))
        # confetti cannons beside the podiums
        aim = move(cyl(1.15, 4.4, verts=14, r2=1.5), (0, 0, 0))
        br._xf(aim, (0, 0, 2.5), (-.75, 0, 0))
        ring = [br._xf(band(1.75, 1.2, .5, (0, 0, k), verts=14), (0, 0, 2.5), (-.75, 0, 0)) for k in (1.9, -.2)]
        yy = -s * -.35
        put((s * 10.6, PODIUM_Y + 1, 0), yy, {"paint_blue": [aim], "lobby_cream": ring, "lobby_navy": [cyl(1.4, .5, (k * 1.6, 0, 1.4), (0, PI / 2, 0), verts=14) for k in (-1, 1)] + [box((3, 1, .7), (0, -.2, 1.2))],
                                                  "paint_orange": [cyl(.5, .6, (k * 1.6, 0, 1.4), (0, PI / 2, 0), verts=8) for k in (-1, 1)]})
        solid("confetti cannon", (s * 10.6, PODIUM_Y + 1, 1.7), (3.8, 3.4, 3.4), yy)
    for px, h in PODIUMS:
        solid("podium", (px, PODIUM_Y, h / 2), (5.2, 4.8, h))
    x, y, z = BOARD_AT
    solid("bomb, below the screen", (0, -32.9, 3.5), (22, 5.8, 7))
    solid("screen", (x, y - 1.95, z), (bw + 2.4, 3.4, bh + 2.4))
    solid("bomb top", (0, BALL_AT.y, 24), (22, 8, 12))

# ---------------------------------------------------------------- violet: the practice arch (opening 10 x 7.5, facing +X)
AX = -RX + 1.4
turned = (0, PI / 2, 0)
add("paint_violet", *[box((3.4, 2.6, 8), (AX, ARCH_Y + s * 6.4, 4), bevel=.4, seg=1) for s in (-1, 1)], box((3.4, 15.4, 3), (AX, ARCH_Y, 9.1), bevel=.6, seg=1))
add("lobby_navy", *[box((3.7, 2.9, .5), (AX, ARCH_Y + s * 6.4, k)) for s in (-1, 1) for k in (.25, 5.9)])
add("lobby_cream", cyl(3.1, .9, (AX + .3, ARCH_Y, 13.2), turned, verts=28), box((.9, 1.4, 1.6), (AX, ARCH_Y, 11)),
    *[br._xf(flat([(-.9, 0), (0, -.8), (.9, 0), (.9, .5), (0, -.3), (-.9, .5)], 0), (AX + 1.75, ARCH_Y + k * 2.6, 9.3), (PI / 2, 0, PI / 2)) for k in (-2, -1, 1, 2)])
add("paint_orange", band(2.7, 1.9, .3, (AX + .8, ARCH_Y, 13.2), turned, verts=28), cyl(1, .3, (AX + .8, ARCH_Y, 13.2), turned, verts=20))
add("lobby_navy", box((.3, 10.4, 7.6), (-RX + .2, ARCH_Y, 3.8)), disc(7.4, .15, (-RX + 6, ARCH_Y), 32))
add("paint_violet", disc(6.9, .18, (-RX + 6, ARCH_Y), 32))
tyres((-51.5, ARCH_Y + 10.6), 4)
tyres((-51.8, ARCH_Y + 14.8), 2)
tyres((-51.8, ARCH_Y - 9.9), 3)


def dummy(at, yaw, tilt):
    put(at, yaw, {"lobby_navy": [cyl(1.7, .5, (0, 0, .25), verts=12), cyl(.3, 2.4, (0, 0, 1.4), verts=8)],
                  "paint_violet": [cyl(1.15, 3, (tilt, 0, 3.6), (0, tilt, 0), verts=12, r2=1.45, bevel=.2, seg=1)],
                  "lobby_cream": [sphere(1, (tilt * 3.4, 0, 6), 10, 7), cyl(.95, .16, (tilt, 1.4, 3.8), (PI / 2, 0, 0), verts=14)],
                  "paint_orange": [cyl(.5, .2, (tilt, 1.48, 3.8), (PI / 2, 0, 0), verts=10), box((2.05, .5, .3), (tilt * 3.4, .72, 6.15))]})
    solid("dummy", (*at, 3.3), (2.6, 2.6, 6.6), yaw)


dummy((-46.5, ARCH_Y + 12), -PI / 2 - .5, .12)
dummy((-46.8, ARCH_Y + 17.5), -PI / 2 - .9, -.18)

# ---------------------------------------------------------------- behind the spawn: the bomb rack and a workbench
for bx in (-25, 25):  # clear of the spawn: the camera starts 12 studs behind the player
    w = 18
    add("steel", *[box((.5, .5, 9.6), (bx + k * w / 2, RY - 1.2 - d, 4.8)) for k in (-1, 0, 1) for d in (0, 2.6)])
    add("lobby_wood", *[box((w + 1, 3.4, .35), (bx, RY - 2.5, k)) for k in (.9, 4.6, 8.3)])
    for lv in (1.08, 4.78):
        for k in range(4):
            small_bomb((bx - 6.6 + 4.4 * k, RY - 2.5), 1.25, lv, ("paint_blue", "paint_gold", "paint_pink", "paint_violet")[(k + (lv > 2)) % 4], random.random() * 6)
    for k, cord in enumerate(("lobby_cream", "paint_orange", "lobby_cream")):
        add(cord, cyl(1.1, 2.6, (bx - 5.6 + 5.6 * k, RY - 2.5, 9.6), turned, verts=12))
        add("lobby_wood", *[cyl(1.4, .3, (bx - 5.6 + 5.6 * k + q * 1.4, RY - 2.5, 9.85), turned, verts=12) for q in (-1, 1)])
    solid("bomb rack", (bx, RY - 2.5, 5), (w + 1, 3.6, 10))
toolbox((0, RY - 2.4), PI)
crate((8.4, RY - 3.6), 4.2, .15)
crate((12.8, RY - 3.4), 3.2, -.2)
barrel((10.4, RY - 7.2))
barrel((-8.2, RY - 3))
barrel((-11.6, RY - 3.2), "paint_blue")
barrel((-9.6, RY - 6), "paint_gold")
spool((-14, 25.5))
spool((-18.4, 27.6), "paint_orange", 1.8, 2.2)
spool((14, 25.5), "paint_orange")
spool((18.6, 27.4), r=1.8, h=2.2)
for p in ((-20, -31.5), (-51.5, -31.5), (38, RY - 4), (-38, RY - 4), (-51.5, -1.2)):
    topiary(p)
crate((-33, -32.6), 4, .1)
crate((-33.2, -32.6), 2.6, .5, 4 * .82)
barrel((-37.4, -33))
toolbox((-27.4, -33), 0, "paint_blue")

# light strings on posts along the side and back walls
posts = [(-RX + .8, -RY + .8), (-RX + .8, -2.6)], [(-RX + .8, 30), (-20, RY - .7), (0, RY - .7), (22, RY - .7), (RX - .8, RY - .7)], [(-17, -RY + .7), (-36, -RY + .7), (-RX + .8, -RY + .8)]
seen = set()
for chain in posts:
    for p in chain:
        if p not in seen:
            seen.add(p)
            add("lobby_navy", rod((*p, 5.8), (*p, 12.4), .22), cyl(.45, .5, (*p, 12.4), verts=6))
    for a, b in zip(chain, chain[1:]):
        length = math.dist(a, b)
        n = max(4, round(length / 2.6))
        pts = [Vector((a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n, 12.3 - 2.3 * (1 - (2 * i / n - 1) ** 2))) for i in range(n + 1)]
        add("lobby_navy", *[rod(p, q, .07, 3) for p, q in zip(pts, pts[1:])])
        add("glow_gold", *[sphere(.27, p - Vector((0, 0, .34)), 7, 4) for p in pts[1:-1]])

# ---------------------------------------------------------------- the hall (inner faces HX, HY; H high)
group = "Hall"


def on_side(side, *bms):
    """Built on the far wall's plane (y=-HX+d, facing +Y), turned onto the +X (1) or -X (-1) wall."""
    return [br._xf(b, rot=(0, 0, side * PI / 2)) for b in bms]


def on_back(*bms):
    return [br._xf(b, rot=(0, 0, PI)) for b in bms]


add("hall_wall", *[box(s, p) for s, p in (
    ((2 * HX + 8, 4, H + 2), (0, HY + 2, H / 2 - 1)), ((2 * HX + 8, 4, H + 2), (0, -HY - 2, H / 2 - 1)),
    ((4, 2 * HY, H + 2), (HX + 2, 0, H / 2 - 1)), ((4, 2 * HY, H + 2), (-HX - 2, 0, H / 2 - 1)))])


# Light panelling up to a thick rail. The rail stands proud and covers the join: a thin wavy panel here
# flickered in game (Roblox simplified its curve and left slivers of its top edge).
DADO = 13
burst = bmesh.new()
rays = [burst.verts.new((x, z, 0)) for x, z in star(0, 17, 44, 25, 11)]
hub = burst.verts.new((0, 17, 0))
for a, b in zip(rays, rays[1:] + rays[:1]):
    burst.faces.new((hub, b, a))
for z, up in ((DADO, -1), (H - .5, 1)):  # cut off below the rail and above the eaves
    bmesh.ops.bisect_plane(burst, geom=burst.verts[:] + burst.edges[:] + burst.faces[:], plane_co=(0, z, 0), plane_no=(0, up, 0), clear_outer=True)
add("lobby_wave", br._xf(burst, (0, -HY + 1, 0), (PI / 2, 0, PI)),  # one flat sheet a stud off the wall, no edges to catch light
    *[box((2 * HX, 1.2, DADO), (0, s * (HY - .6), DADO / 2)) for s in (-1, 1)], *[box((1.2, 2 * HY, DADO), (s * (HX - .6), 0, DADO / 2)) for s in (-1, 1)])
add("lobby_navy", *[box((2 * HX, 2.6, 1.4), (0, s * (HY - 1.3), DADO)) for s in (-1, 1)], *[box((2.6, 2 * HY, 1.4), (s * (HX - 1.3), 0, DADO)) for s in (-1, 1)])
ROOF_Y = (-32, -11, 11, 32)
add("lobby_roof", box((2 * HX + 8, 2 * HY + 8, 2), (0, 0, H + 1)))
for y0 in ROOF_Y:  # columns and lattice beams
    add("lobby_roof", *[box((2, 2.6, H), (s * (HX - 1), y0, H / 2)) for s in (-1, 1)], box((2 * HX, 1, .9), (0, y0, H - 4.6)), box((2 * HX, 1.6, .9), (0, y0, H - .6)))
    n = 17
    for i in range(n):
        x0, x1 = -HX + 2 * HX * i / n, -HX + 2 * HX * (i + 1) / n
        add("lobby_roof", rod((x0, y0, H - (4.5 if i % 2 else .8)), (x1, y0, H - (.8 if i % 2 else 4.5)), .3, 4))
for sx in (-1, 1):
    add("lobby_roof", *[box((2.6, 2, H), (sx * 46, s * (HY - 1), H / 2)) for s in (-1, 1)])
    # pipes, a fan and cloth banners on the side walls
    for zz, look, r in ((33, "steel", .8), (30.6, "paint_orange", .55)):
        add(look, rod((sx * (HX - 2.3), -HY, zz), (sx * (HX - 2.3), HY, zz), r, 8))
        add("lobby_navy", *[cyl(r + .35, .7, (sx * (HX - 2.3), yy, zz), (PI / 2, 0, 0), verts=8) for yy in (-40, -21, 0, 21, 40)])
    add("lobby_navy", *on_side(sx, cyl(3.5, .3, (21.5 * sx, -HX + .7, 22), (PI / 2, 0, 0), verts=24)))
    add("brushed", *on_side(sx, band(4.2, 3.4, 1, (21.5 * sx, -HX + 1, 22), (PI / 2, 0, 0), verts=24),
                            *[box((1.3, .25, 3), (21.5 * sx + 1.8 * math.sin(a), -HX + 1.1, 22 + 1.8 * math.cos(a)), (0, a, 0)) for a in [2 * PI * k / 5 for k in range(5)]]))
    for off in (-21.5, 0):
        cx = off * sx
        cloth = [(cx - 4.6, 28.6), (cx + 4.6, 28.6), (cx + 4.6, 13), (cx, 16), (cx - 4.6, 13)]
        add("cloth_gold" if sx > 0 else "cloth_pink", *on_side(sx, upright(cloth, -HX + 1.6, .25)))
        add("lobby_navy", *on_side(sx, cyl(2.6, .2, (cx, -HX + 1.7, 21.4), (PI / 2, 0, 0), verts=20), box((1.8, .2, 1), (cx, -HX + 1.7, 24.2)), box((10.4, .8, .7), (cx, -HX + 1.6, 28.8))))
        add("lobby_cream", *on_side(sx, box((.4, .2, 1.4), (cx + .5, -HX + 1.75, 25.2), (0, .5, 0)), cyl(.55, .2, (cx - .9, -HX + 1.85, 22.4), (PI / 2, 0, 0), verts=10)))
    # tanks and stacked crates standing between the room and the hall
    for ty in (-26, 24):
        c = ("paint_gold" if sx > 0 else "paint_pink") if ty < 0 else ("paint_blue" if sx > 0 else "paint_violet")
        tx = sx * (RX + 6.6)
        add("lobby_cream", cyl(3.6, 11, (tx, ty, 6.5), verts=18), br._xf(sphere(3.6, segs=18, rings=8), (tx, ty, 12), scale=(1, 1, .5)))
        add(c, *[cyl(3.75, 1.3, (tx, ty, zz), verts=18) for zz in (8.6, 11)])
        add("steel", rod((tx, ty, 13), (tx, ty, 31), .5, 8))
    add("lobby_wood", box((5.4, 5.4, 5), (sx * (RX + 6), -10, 2.5)), box((5, 5, 4.6), (sx * (RX + 6), -4.4, 2.3)), box((4.6, 4.6, 4.2), (sx * (RX + 6), -7.4, 7.1), (0, 0, .3)))
    add("lobby_navy", box((5.6, 1, 5.1), (sx * (RX + 6), -10, 2.5)), box((5.2, 1, 4.7), (sx * (RX + 6), -4.4, 2.3)), box((4.8, .9, 4.3), (sx * (RX + 6), -7.4, 7.1), (0, 0, .3)))

# the blueprint behind the spawn
bz = 21
add("lobby_print", *on_back(box((46, .5, 17), (0, -HY + 1, bz))))
add("lobby_wood", *on_back(*[box((47.4, .9, .9), (0, -HY + 1.1, bz + s * 8.8)) for s in (-1, 1)], *[box((.9, .9, 18), (s * 23.3, -HY + 1.1, bz)) for s in (-1, 1)]))
P = -HY + 1.36
flat_rot = (PI / 2, 0, 0)
ink = [band(5.6, 5.2, .14, (-8, P, bz - 1), flat_rot, verts=36), band(2.6, 2.3, .14, (-8, P, bz - 1), flat_rot, verts=24), box((4, .14, .35), (-8, P, bz + 5.7)),
       *[box((.35, .14, 1.4), (-8 + s * 2, P, bz + 5)) for s in (-1, 1)], box((15, .14, .22), (-8, P, bz - 1)), box((.22, .14, 14), (-8, P, bz)),
       rod((-7, P, bz + 5.8), (-4.6, P, bz + 7.2), .2, 4), box((.22, .14, 11), (-16.2, P, bz - 1)), *[box((1.4, .14, .22), (-16.2, P, bz - 1 + s * 5.5)) for s in (-1, 1)],
       box((10, .14, 4.6), (11, P, bz + 2.6)), box((.9, .14, 8), (11, P, bz - 3.4))]
add("lobby_cream", *on_back(*ink))
add("lobby_print", *on_back(box((9.2, .2, 3.8), (11, P, bz + 2.6))))
add("lobby_cream", *on_back(*[box((.35, .26, 3.8), (11 + s * 3, P, bz + 2.6)) for s in (-1, 1)]))

# the overhead crane: a beam on the roof trusses carrying a bomb and a hammer head
CY = -30  # behind the bomb's fuse
add("paint_orange", box((2 * HX - 4, 1.7, 1.8), (0, CY, 34)))
add("lobby_navy", *[box((3, 2.6, 1.4), (s * 13, CY, 32.6)) for s in (-1, 1)], *[box((1.4, 2.4, 2.8), (s * (HX - 2.4), CY, 34)) for s in (-1, 1)],
    *[box((1.1, 1.74, 1.84), (k * 9, CY, 34)) for k in range(-6, 7)])
add("steel", *[rod((s * 13 + q, CY, 32), (s * 13 + q * 1.6, CY, 27.4), .14, 5) for s in (-1, 1) for q in (-.8, .8)])
add("lobby_navy", sphere(3.3, (13, CY, 22.6), 18, 11), cyl(1.3, 1.1, (13, CY, 26.1), verts=12))
add("paint_gold", cyl(3.42, .9, (13, CY, 22.6), verts=20), cyl(1.45, .4, (13, CY, 26.5), verts=12))
add("paint_violet", box((8, 3.8, 3.8), (-13, CY, 24), (0, .06, .25), bevel=.5, seg=1))
add("brushed", *[box((1, 4.1, 4.1), (-13 + s * 2.7 * math.cos(.25), CY + s * 2.7 * math.sin(.25), 24 - s * .16), (0, .06, .25)) for s in (-1, 1)])
add("lobby_navy", box((3, 2, 1.6), (-13, CY, 26.6)))

# bunting across the hall
CLOTH = ("cloth_gold", "cloth_blue", "cloth_pink", "cloth_violet")
for by, z0, sag in ((2, 33, 7), (25, 33, 6)):
    n = 40
    pts = [Vector((-HX + 1 + (2 * HX - 2) * i / n, by, z0 - sag * (1 - (2 * i / n - 1) ** 2))) for i in range(n + 1)]
    add("lobby_cream", *[rod(p, q, .1, 3) for p, q in zip(pts, pts[1:])])
    for i, (p, q) in enumerate(zip(pts, pts[1:])):
        c = (p + q) / 2
        add(CLOTH[i % 4], upright([(c.x - 1.15, c.z), (c.x + 1.15, c.z), (c.x, c.z - 2.5)], by + .05, .1))

LAMPS = [(sx * 31, sy) for sx in (-1, 1) for sy in (-21, 21)]
add("lobby_roof", *[cyl(5.4, 1.4, (lx, ly, 35.4), verts=20, r2=3.4) for lx, ly in LAMPS])
add("lobby_navy", *[rod((lx, ly, 36), (lx, ly, H), .4, 6) for lx, ly in LAMPS])

# ---------------------------------------------------------------- collision of the fixed pieces
for s in (-1, 1):
    solid("arch post", (AX, ARCH_Y + s * 6.4, 4), (3.4, 2.6, 8))
solid("arch top", (AX, ARCH_Y, 9.1), (3.4, 15.4, 3))
yaw = yaw_to_spawn(CAPTAIN)
for note, p, size in (("base", (0, 0, .575), (13, 8, 1.15)), ("net", (0, -2.6, 4.7), (10, 1.8, 7)), ("crossbar", (0, -.3, 9), (12, 2.4, 2.2)),
                      ("post", (-5, 0, 4.6), (1.1, 1.1, 7)), ("post", (5, 0, 4.6), (1.1, 1.1, 7))):
    solid("Captain stand " + note, local(CAPTAIN, yaw, *p), size, yaw)

# ---------------------------------------------------------------- one mesh per look, and the exports
sets = {}
for g, looks in bins.items():
    sets[g] = [br.finish(br.merge(*parts), ("Lobby" if g == "Lobby" else "HallLobby") + "__" + look, m[look], br.coll(g), weld=False, recalc=False)
               for look, parts in looks.items()]
for i, (lx, ly) in enumerate(LAMPS):
    sets["Hall"].append(br.finish(cyl(4.7, .4, (lx, ly, 34.6), verts=20), "HallLobbyLamp%d__lobby_lamp" % (i + 1), m["glow_white"], br.coll("Hall"), weld=False))
out = os.path.join(br.ROOT, "exports", "lobby")
br.bpy.context.view_layer.update()
for g, path in (("Lobby", os.path.join(out, "BR_LobbyV4.fbx")), ("Hall", os.path.join(br.ROOT, "exports", "halls", "BR_Hall_LobbyV4.fbx"))):
    objs = sets[g]
    pts = [o.matrix_world @ v.co for o in objs for v in o.data.vertices]
    lo, hi = [[f(a) for a in zip(*pts)] for f in (min, max)]
    print("SET %s: %d meshes, %s tris" % (g, len(objs), br.stats(objs)))
    print("  Roblox size %.3f, %.3f, %.3f centre %.3f, %.3f, %.3f" % (
        hi[0] - lo[0], hi[2] - lo[2], hi[1] - lo[1], (hi[0] + lo[0]) / 2, (hi[2] + lo[2]) / 2, -(hi[1] + lo[1]) / 2))
    for o in objs:
        print("   ", o.name, br.stats([o]))
    br.export_fbx(path, objs, flush=True)
with open(os.path.join(out, "lobby_v4_collision.txt"), "w", newline="\r\n") as f:
    f.write("\n".join(box_row(*b) for b in boxes) + "\n")
print("boxes", len(boxes), flush=True)

# ---------------------------------------------------------------- stand-ins for the renders only
rc = br.coll("RenderOnly")
for what, q in (("board", BOARD_AT), *(("podium %d" % (i + 1), (px, PODIUM_Y, h)) for i, (px, h) in enumerate(PODIUMS))):
    q = to_board(*q)
    print(what, "Vector3.new(%.3f, %.3f, %.3f)" % (q[0], q[2], 250 - q[1]))


def prop(look, *parts):
    return br.finish(br.merge(*parts), "Prop", m[look], rc, weld=False)


prop("lobby_navy", box((2 * RX, 2 * RY, .1), (0, 0, -.05)), box((2 * HX, 2 * HY, .1), (0, 0, -.2)))
for side in (-1, 1):  # two cases
    yw = yaw_to_spawn(CASES)
    p = local(CASES, yw, side * 5.8, 0)[:2]
    print("case", side, p[0], -p[1])
    prop("lobby_wall", move(box((6.4, 4.6, 3.4), (0, 0, 1.7), bevel=.4), p, yw))
    prop("paint_blue", move(box((3, 1.2, 1.2), (0, 0, 5.6), (0, .5, 0), bevel=.3), p, yw))
for sd in (-1, 1):
    prop("paint_pink", move(cyl(.4, 7.3, (sd * 5, 0, 4.65)), CAPTAIN, yaw))
prop("lobby_cream", move(box((13, 8, 1.15), (0, 0, .575), bevel=.2), CAPTAIN, yaw))
prop("void", move(box((12, 2.4, 2.1), (0, -.3, 8.95), bevel=.3), CAPTAIN, yaw))
BY = yaw_to_spawn(BOARD_SPOT)
for q in [to_board(px, PODIUM_Y, h) for px, h in PODIUMS] + [(3, 4, 0)]:  # avatars; one stands on the floor for scale
    prop("paint_orange", move(box((2, 1, 2), (0, 0, 3), bevel=.1), q, BY), move(box((1.2, 1.2, 1.2), (0, 0, 4.6), bevel=.3), q, BY))
    prop("lobby_navy", move(box((2, 1, 2), (0, 0, 1), bevel=.1), q, BY))
for col in (8.4, 0, -8.4):
    prop("lobby_cream", *[move(box((6.5, .1, .7), (col, 0, BOARD_AT[2] + 1.4 - 1.5 * k)), (*BOARD_SPOT, 0), BY) for k in range(3)])

br.world("#C9CCE8", "#8E90B8", .6)
for lx, ly in LAMPS:
    br.area((lx, ly, 33.5), (lx, ly, 0), 6500, 10)
br.area((0, 30, 30), (0, -20, 8), 7000, 16)
shots = {"spawn": ((0, 33, 9), (0, -28, 9.5), 100), "left": ((-18, 20, 12), (40, -14, 6), 80), "right": ((18, 20, 12), (-44, -4, 6), 80),
         "back": ((0, -14, 10), (0, 36, 9), 95), "line": ((30, 6, 10), (54, 18, 4), 75), "arch": ((-26, 6, 9), (-56, 14, 5), 80)}
want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [*shots, "plan"]
folder = os.path.join(br.ROOT, "renders", "lobby_v4")
DRAFT = "draft" in want
RES, SAMPLES = ((800, 450), 8) if DRAFT else ((1280, 720), 16)
for name, (pos, aim, fov) in shots.items():
    if name in want:
        br.render(os.path.join(folder, name + ".png"), br.camera(pos, aim, fov), RES, samples=SAMPLES)
if "plan" in want:
    for o in sets["Hall"]:
        o.hide_render = True
    br.render(os.path.join(folder, "plan.png"), br.camera((0, 20, 110), (0, -1, 0), 58), RES if DRAFT else (1280, 960), samples=SAMPLES)
