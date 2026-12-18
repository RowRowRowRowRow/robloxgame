"""The featured stand, Claude's build (Config.Art.Featured.Claude; client/FeaturedClaude).

"The Resurfacer": a chunky toy ice-resurfacing machine parked on a patch of fresh ice behind a low run of rink
boards. The player's own avatar rides on its driver deck holding Rink Captain up like a trophy, under a roll
cage that carries a scoreboard visor (name and price, drawn by code at AnchorBoard). Beacons on the visor,
a mint water bar and a snow pile at the back, cones and wet tyre tracks on the ice.

Frame: the stand's base (floor centre) at the origin, Z up, the front (the side shown to the spawn) toward -Y.
1 unit = 1 stud. Parts are "<Piece>__<look>" (server/ArtAssets FOUNDRY_LOOK); Anchor*__void boxes mark where
code places the avatar (AnchorAvatar, its feet) and the scoreboard text (AnchorBoard, the visor's face centre).
Usage: blender -b -P featured_claude.py
"""
import sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
from brlib import *
import bmesh

OUT_FBX = os.path.join(ROOT, "exports", "featured", "BR_FeaturedClaude.fbx")
OUT_BLEND = os.path.join(ROOT, "blender", "featured_claude.blend")
RENDERS = os.path.join(ROOT, "renders", "featured")

PI = math.pi
parts = {}   # (piece, look) -> [bmesh]


def add(piece, look, bm):
    parts.setdefault((piece, look), []).append(bm)


def scale(bm, s):
    bmesh.ops.scale(bm, vec=s, verts=bm.verts)
    return bm


def rod(a, b, r, verts=12):
    """A cylinder from point a to point b."""
    a, b = Vector(a), Vector(b)
    d = b - a
    bm = cyl(r, d.length, verts=verts)
    q = d.to_track_quat('Z', 'Y')
    bmesh.ops.transform(bm, matrix=q.to_matrix().to_4x4(), verts=bm.verts)
    bmesh.ops.translate(bm, vec=(a + b) / 2, verts=bm.verts)
    return bm


# ---------------------------------------------------------------- dimensions
WHEEL_R, WHEEL_W = 1.15, 0.9
AXLE_X = 3.0
HALF_W = 2.25            # body half-width (Y)
DECK_Z = 3.0             # driver deck top: the avatar's feet
AVATAR = (0.9, -0.2, DECK_Z)
CAGE_TOP = 8.7
BOARD = dict(x=0.85, y=-0.35, z=9.75, w=4.8, h=1.9)


def ice_patch():
    bm = cyl(1.0, 0.12, loc=(0, 0, 0.06), verts=96)
    scale(bm, (8.6, 6.2, 1))
    bmesh.ops.translate(bm, vec=(0, 0.4, 0), verts=bm.verts)
    add("IcePatch", "ice", bm)
    # a thin bright edge where the fresh ice meets the floor
    ring = band(1.0, 0.985, 0.13, loc=(0, 0, 0.065), verts=96)
    scale(ring, (8.6, 6.2, 1))
    bmesh.ops.translate(ring, vec=(0, 0.4, 0), verts=ring.verts)
    add("IceEdge", "glow_white", ring)


def rink_boards():
    """A low run of rink boards round the back half of the patch, with a pink kick line and a white cap."""
    a0, a1 = 0.06 * PI, 0.94 * PI
    for name, look, r_out, r_in, h, z in (
        ("Boards", "paint_white", 1.0, 0.972, 1.5, 0.75 + 0.12),
        ("BoardsKick", "paint_pink", 1.004, 0.968, 0.32, 0.30 + 0.12),
        ("BoardsCap", "dark", 1.008, 0.964, 0.14, 1.57 + 0.12),
    ):
        bm = band(r_out, r_in, h, loc=(0, 0, z), verts=80, a0=a0, a1=a1)
        scale(bm, (8.4, 6.0, 1))
        bmesh.ops.translate(bm, vec=(0, 0.4, 0), verts=bm.verts)
        add(name, look, bm)
    # glass panes on top of the boards
    bm = band(0.99, 0.982, 1.6, loc=(0, 0, 1.64 + 0.8 + 0.12), verts=80, a0=a0 + 0.05, a1=a1 - 0.05)
    scale(bm, (8.4, 6.0, 1))
    bmesh.ops.translate(bm, vec=(0, 0.4, 0), verts=bm.verts)
    add("BoardsGlass", "glass", bm)
    # posts between the panes
    for i in range(9):
        t = a0 + 0.05 + (a1 - a0 - 0.1) * i / 8
        x, y = 8.4 * 0.986 * math.cos(t), 6.0 * 0.986 * math.sin(t) + 0.4
        add("BoardsPosts", "dark", box((0.14, 0.14, 1.7), loc=(x, y, 2.5)))


def wheel(x, y):
    side = 1 if y > 0 else -1
    add("Tyres", "rubber", cyl(WHEEL_R, WHEEL_W, loc=(x, y, WHEEL_R), rot=(PI / 2, 0, 0), verts=32, bevel=0.18, seg=3))
    add("Hubs", "chrome", cyl(0.55, 0.12, loc=(x, y + side * (WHEEL_W / 2 + 0.02), WHEEL_R), rot=(PI / 2, 0, 0), verts=24, bevel=0.04))
    add("HubCaps", "glow_pink", cyl(0.2, 0.08, loc=(x, y + side * (WHEEL_W / 2 + 0.09), WHEEL_R), rot=(PI / 2, 0, 0), verts=16))
    # fender over the wheel
    f = band(WHEEL_R + 0.45, WHEEL_R + 0.2, WHEEL_W + 0.25, loc=(x, y, WHEEL_R), rot=(PI / 2, 0, 0), verts=32, a0=0.05 * PI, a1=0.95 * PI, bevel=0.06)
    add("Fenders", "paint_violet", f)


def machine():
    for x in (AXLE_X, -AXLE_X + 0.4):
        for y in (HALF_W + 0.1, -HALF_W - 0.1):
            wheel(x, y)
    # chassis and skirt
    add("Chassis", "dark", box((8.8, 3.6, 0.8), loc=(0, 0, 1.15), bevel=0.15))
    # main body: rounded white tub
    add("Body", "paint_white", box((7.6, 2 * HALF_W, 1.7), loc=(0.2, 0, 2.15), bevel=0.42, seg=3))
    # hood sloping down to the front
    hood = box((2.4, 2 * HALF_W - 0.3, 1.0), loc=(3.3, 0, 3.05), rot=(0, -0.32, 0), bevel=0.32, seg=3)
    add("Body", "paint_white", hood)
    # livery: pink stripe and a glow line along both flanks, number roundel
    for s in (1, -1):
        add("Stripe", "paint_pink", box((7.4, 0.08, 0.42), loc=(0.2, s * (HALF_W + 0.01), 2.45)))
        add("StripeGlow", "glow_pink", box((7.2, 0.06, 0.08), loc=(0.2, s * (HALF_W + 0.02), 2.05)))
        add("Roundel", "dark", cyl(0.62, 0.06, loc=(-0.6, s * (HALF_W + 0.03), 2.45), rot=(PI / 2, 0, 0), verts=32))
        add("RoundelRing", "paint_gold", band(0.62, 0.5, 0.07, loc=(-0.6, s * (HALF_W + 0.035), 2.45), rot=(PI / 2, 0, 0), verts=32))
    # front: bumper, grille, headlights
    add("Bumper", "rubber", box((0.5, 2 * HALF_W + 0.4, 0.55), loc=(4.55, 0, 1.25), bevel=0.2))
    add("Grille", "dark", box((0.12, 2.4, 0.7), loc=(4.36, 0, 2.05), bevel=0.05))
    for y in (1.45, -1.45):
        add("Headlights", "glow_white", cyl(0.32, 0.14, loc=(4.42, y, 2.25), rot=(0, PI / 2, 0), verts=20))
        add("HeadlightRims", "chrome", band(0.42, 0.32, 0.16, loc=(4.41, y, 2.25), rot=(0, PI / 2, 0), verts=20))
    # rear snow tank (violet) with chrome rails and a vent grille
    add("Tank", "paint_violet", box((3.0, 2 * HALF_W - 0.1, 1.8), loc=(-2.55, 0, 3.85), bevel=0.36, seg=3))
    add("TankLid", "paint_white", box((3.2, 2 * HALF_W + 0.1, 0.3), loc=(-2.55, 0, 4.85), bevel=0.12))
    for s in (1, -1):
        add("TankRails", "chrome", rod((-3.9, s * (HALF_W + 0.1), 5.15), (-1.2, s * (HALF_W + 0.1), 5.15), 0.09))
        for x in (-3.9, -1.2):
            add("TankRails", "chrome", rod((x, s * (HALF_W + 0.1), 4.8), (x, s * (HALF_W + 0.1), 5.15), 0.07))
        for i in range(3):
            add("TankVents", "dark", box((2.0, 0.06, 0.12), loc=(-2.55, s * (HALF_W - 0.02), 3.45 + i * 0.32)))
    # rear conditioner: dark housing, mint water blade, chrome spray bar
    add("Conditioner", "dark", box((1.1, 2 * HALF_W + 0.5, 1.1), loc=(-4.95, 0, 0.95), bevel=0.18))
    add("ConditionerBlade", "glow_mint", box((0.16, 2 * HALF_W + 0.3, 0.14), loc=(-5.5, 0, 0.32)))
    add("SprayBar", "chrome", rod((-5.55, -HALF_W - 0.2, 1.55), (-5.55, HALF_W + 0.2, 1.55), 0.13))
    for i in range(7):
        y = -HALF_W + 0.2 + i * (2 * HALF_W - 0.4) / 6
        add("SprayNozzles", "glow_mint", cyl(0.07, 0.25, loc=(-5.6, y, 1.38), verts=8))
    # driver deck, seat, steering
    add("Deck", "steel", box((3.4, 3.6, 0.22), loc=(0.9, 0, DECK_Z - 0.11), bevel=0.06))
    add("DeckEdge", "glow_mint", box((3.3, 0.06, 0.06), loc=(0.9, -1.82, DECK_Z - 0.02)))
    add("Seat", "vinyl", box((0.9, 2.2, 1.9), loc=(-0.75, 0, DECK_Z + 0.95), bevel=0.3, seg=3))
    add("SeatPiping", "paint_pink", box((0.95, 2.25, 0.12), loc=(-0.75, 0, DECK_Z + 1.75), bevel=0.05))
    add("Steering", "chrome", rod((2.55, 0.6, DECK_Z), (2.25, 0.6, DECK_Z + 1.7), 0.1))
    add("Steering", "chrome", torus(0.5, 0.07, loc=(2.2, 0.6, DECK_Z + 1.78), rot=(0, -0.5, 0), major=28, minor=8))


def cage():
    """Roll cage over the deck carrying the scoreboard visor and two beacons."""
    xs = (2.85, -1.2)
    for x in xs:
        for s in (1, -1):
            add("Cage", "chrome", rod((x, s * 1.95, DECK_Z - 0.1), (x, s * 1.75, CAGE_TOP), 0.14))
        add("Cage", "chrome", rod((x, -1.75, CAGE_TOP), (x, 1.75, CAGE_TOP), 0.14))
    for s in (1, -1):
        add("Cage", "chrome", rod((xs[0], s * 1.75, CAGE_TOP), (xs[1], s * 1.75, CAGE_TOP), 0.14))
    # scoreboard visor: dark face with a pink frame, dark back, brackets to the cage
    b = BOARD
    add("Board", "void", box((b["w"], 0.4, b["h"]), loc=(b["x"], b["y"] + 0.25, b["z"]), bevel=0.06))
    add("BoardBack", "dark", box((b["w"] + 0.3, 0.35, b["h"] + 0.3), loc=(b["x"], b["y"] + 0.6, b["z"]), bevel=0.1))
    t = 0.14
    for dx, dz, w, h in ((0, b["h"] / 2 + t / 2, b["w"] + 2 * t, t), (0, -b["h"] / 2 - t / 2, b["w"] + 2 * t, t),
                         (b["w"] / 2 + t / 2, 0, t, b["h"]), (-b["w"] / 2 - t / 2, 0, t, b["h"])):
        add("BoardFrame", "glow_pink", box((w, 0.18, h), loc=(b["x"] + dx, b["y"] + 0.02, b["z"] + dz)))
    for x in (b["x"] - 1.5, b["x"] + 1.5):
        add("BoardBrackets", "dark", box((0.3, 0.3, 0.8), loc=(x, b["y"] + 0.7, CAGE_TOP + 0.35)))
    # beacons
    for x in (b["x"] - b["w"] / 2 - 0.2, b["x"] + b["w"] / 2 + 0.2):
        add("BeaconBases", "dark", cyl(0.32, 0.3, loc=(x, b["y"] + 0.5, b["z"] + b["h"] / 2 + 0.3), verts=16))
        dome = sphere(0.32, loc=(x, b["y"] + 0.5, b["z"] + b["h"] / 2 + 0.55), segs=16, rings=8)
        add("Beacons", "glow_gold", dome)


def dressing():
    # traffic cones
    for x, y in ((6.6, -3.6), (-6.9, -2.6), (6.2, 3.4)):
        add("ConeBases", "rubber", box((1.1, 1.1, 0.14), loc=(x, y, 0.19), bevel=0.05))
        add("Cones", "paint_orange", cyl(0.48, 1.4, loc=(x, y, 0.96), verts=20, r2=0.07))
        add("ConeBands", "paint_white", cyl(0.33, 0.22, loc=(x, y, 1.1), verts=20, r2=0.28))
    # wet tyre tracks behind the machine
    for y in (HALF_W + 0.1, -HALF_W - 0.1):
        add("Tracks", "brushed", box((3.4, 0.75, 0.02), loc=(-7.0, y, 0.13)))
    # snow pile off the conditioner
    for (x, y, r, sq) in ((-6.3, 0.6, 0.75, 0.45), (-6.6, -0.5, 0.6, 0.45), (-6.1, -1.3, 0.45, 0.5), (-6.9, 1.4, 0.4, 0.5)):
        add("Snow", "paint_white", scale(sphere(r, loc=(0, 0, 0), segs=16, rings=8), (1, 1, sq)))
        bm = parts[("Snow", "paint_white")][-1]
        bmesh.ops.translate(bm, vec=(x, y, 0.12 + r * sq * 0.6), verts=bm.verts)


def anchors():
    add("AnchorAvatar", "void", box((0.2, 0.2, 0.2), loc=AVATAR))
    add("AnchorBoard", "void", box((0.2, 0.2, 0.2), loc=(BOARD["x"], BOARD["y"], BOARD["z"])))


def build():
    reset()
    M = lib()
    looks = {
        "ice": mat("BR_Ice", "#CAE1E8", 0.0, 0.08, coat=0.8),
        "chrome": mat("BR_Chrome", "#C8D0DC", 1.0, 0.12),
        "vinyl": mat("BR_Vinyl", "#1C202C", 0.0, 0.7),
        "paint_pink": mat("BR_PaintedMetal_Pink", "#FF78CD", 0.15, 0.4, coat=0.4),
        "paint_gold": mat("BR_PaintedMetal_Gold", "#FFD23F", 0.2, 0.4, coat=0.4),
        "glow_pink": mat("BR_Emissive_Pink", "#FF78CD", 0.0, 0.3, emit="#FF78CD", estr=5),
        "glow_mint": mat("BR_Emissive_Mint", "#4FECCB", 0.0, 0.3, emit="#4FECCB", estr=4),
        "glass": mat("BR_RinkGlass", "#A0D7EB", 0.0, 0.03, alpha=0.3),
    }
    looks.update({k: v for k, v in M.items() if k not in looks})
    C = coll("FeaturedClaude")
    ice_patch(); rink_boards(); machine(); cage(); dressing(); anchors()
    objs = []
    for (piece, look), bms in parts.items():
        ob = finish(merge(*bms), f"{piece}__{look}", looks[look], C)
        objs.append(ob)
    lo = Vector((1e9, 1e9, 1e9)); hi = -lo
    for o in objs:
        for v in o.data.vertices:
            w = o.matrix_world @ v.co
            lo = Vector(map(min, lo, w)); hi = Vector(map(max, hi, w))
    print("FEATURED_OBJECTS", len(objs), "TRIS", stats(objs))
    print("FEATURED_BOUNDS", tuple(round(c, 3) for c in lo), tuple(round(c, 3) for c in hi))
    export_fbx(OUT_FBX, objs)
    # ---- renders: a blocky stand-in avatar holding a hammer, lobby-ish lighting
    R = coll("RenderOnly")
    skin = mat("R_Skin", "#E8C39E", 0, 0.6); shirt = mat("R_Shirt", "#FF7138", 0, 0.6); pants = mat("R_Pants", "#2B3350", 0, 0.6)
    ax, ay, az = AVATAR
    for bm, m in ((box((2, 1, 2), loc=(ax, ay, az + 3)), shirt), (box((0.95, 1, 2), loc=(ax - 0.5, ay, az + 1)), pants),
                  (box((0.95, 1, 2), loc=(ax + 0.5, ay, az + 1)), pants), (box((1.2, 1.2, 1.2), loc=(ax, ay, az + 4.6)), skin),
                  (box((1, 1, 2), loc=(ax - 1.5, ay, az + 3)), shirt), (box((1, 1, 2.2), loc=(ax + 1.5, ay, az + 4.4)), skin)):
        finish(bm, "R_Avatar", m, R)
    finish(rod((ax + 1.5, ay - 0.2, az + 4.5), (ax + 1.6, ay - 0.2, az + 9.0), 0.12), "R_Shaft", M["dark"], R)
    finish(box((1.6, 1.0, 1.0), loc=(ax + 1.6, ay - 0.2, az + 9.4), bevel=0.2), "R_Head", looks["paint_pink"], R)
    finish(cyl(30, 0.2, loc=(0, 0, -0.1), verts=64), "R_Floor", mat("R_Floor", "#D9DDE6", 0.1, 0.5), R)
    world("#4A5A8C", "#141826", 1.1)
    area((10, -14, 16), (0, 0, 3), 9000, 14, (1.0, 0.95, 0.88), "Key")
    area((-14, 10, 10), (0, 0, 4), 5000, 12, (0.6, 0.7, 1.0), "Rim")
    area((-10, -12, 5), (0, 0, 2), 2500, 10, (1.0, 0.85, 0.9), "Fill")
    os.makedirs(RENDERS, exist_ok=True)
    for name, loc, tgt, fov in (("claude_front", (8, -27, 9), (0, 0, 5.2), 40), ("claude_spawn", (-16, -27, 14), (0, 0, 5), 40)):
        render(os.path.join(RENDERS, name + ".png"), camera(loc, tgt, fov), res=(1280, 720), samples=40)
    save(OUT_BLEND)


build()
