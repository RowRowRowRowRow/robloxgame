"""The Rush Terminal (Claude's lobby prototype): hub-and-spokes sports HQ round a suspended energy core.
1 Blender unit = 1 stud. Blender +Y = north = Roblox -Z. Plaza centre on the floor at the origin.
Collections: Functional (floors, collision walls, spawn, vote pads, triggers: the only geometry the game needs to
touch) and Decor_* (anchored, non-colliding dressing, one FBX each). Kit pieces live in Kit (instanced).
Usage: blender -b -P lobby.py -- [build|render|export|all] [draft]"""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
sys.path.insert(0, os.path.join(REPO, "art", "scripts"))
from brlib import *
from showcase import append

OUT = os.path.abspath(os.path.join(HERE, ".."))
pi = math.pi
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
MODE = args[0] if args else "all"
DRAFT = "draft" in args

# ---------------------------------------------------------------- layout (studs)
WALL_H = 14
PLAZA_R = 30                     # octagon apothem of the plaza floor graphic
ARM = 22                         # half-width of every wing
N_END, S_END, W_END, E_END = 70, -54, -74, 70
CORE_Z = 21                      # suspended core centre (bottom ~15: far above jump height)
WING = dict(match="#FFD23F", train="#B7FF43", legend="#A77BFF", spawn="#F2EBDD")

def L():
    M = lib()
    M["floor_plaza"] = mat("BR_Lobby_FloorPlaza", "#D9D3C6", 0.1, 0.55)
    M["floor_inlay"] = mat("BR_Lobby_FloorInlay", "#3A4254", 0.3, 0.5)
    M["floor_match"] = mat("BR_Lobby_FloorMatch", "#2F3A4E", 0.3, 0.5)
    M["floor_train"] = mat("BR_Lobby_FloorCourt", "#D9773F", 0.1, 0.55)
    M["floor_legend"] = mat("BR_Lobby_FloorLegends", "#34305A", 0.3, 0.45)
    M["floor_spawn"] = mat("BR_Lobby_FloorSpawn", "#C9C3B6", 0.1, 0.55)
    M["screen"] = mat("BR_Lobby_Screen", "#141A28", 0.2, 0.2, emit="#1E2A44", estr=0.6)
    M["ground"] = mat("BR_Lobby_Ground", "#8E97A6", 0.1, 0.7)
    return M

def octo(r_apothem, h, loc, rot=(0, 0, 0)):
    return cyl(r_apothem / math.cos(pi / 8), h, loc=loc, rot=rot, verts=8)

def oband(ro, ri, h, loc, rot=(0, 0, 0)):
    k = 1 / math.cos(pi / 8)
    return band(ro * k, ri * k, h, loc=loc, rot=rot, verts=8, a0=pi / 8, a1=pi / 8 + 2 * pi)

def text(body, size, loc, rot, m, C, name, extrude=0.12, align='CENTER', flip=True):
    cu = bpy.data.curves.new(name, 'FONT'); cu.body = body; cu.size = size; cu.extrude = extrude
    cu.align_x = align; cu.align_y = 'CENTER'
    o = bpy.data.objects.new(name, cu); C.objects.link(o); o.location = loc
    o.rotation_euler = (rot[0], rot[1], rot[2] + (pi if flip else 0))  # sign(): Blender text faces away at its angles
    cu.materials.append(m)
    return o

def inst(src, name, loc, rz, C):
    o = bpy.data.objects.new(name, src.data); o.location = loc; o.rotation_euler = (0, 0, rz); C.objects.link(o); return o

def face_rot(nx, ny):
    """Rotation (about Z) so a kit piece built facing +Y faces direction (nx, ny)."""
    return math.atan2(-nx, ny)

# ---------------------------------------------------------------- kit (modular pieces, built at the origin facing +Y)
def build_kit(M, K):
    kit = {}
    # wall panel: 10 wide, WALL_H tall, 1.2 deep. Dark plinth, warm-white painted face with a recessed bay, top cap.
    kit["wall"] = finish(merge(
        box((10, 1.2, 1.6), loc=(0, 0, 0.8), bevel=0.12, seg=1),
        box((9.6, 1.0, WALL_H - 2.4), loc=(0, 0, 1.6 + (WALL_H - 2.4) / 2), bevel=0.15, seg=1),
        box((10.2, 1.5, 0.8), loc=(0, 0, WALL_H - 0.4), bevel=0.12, seg=1)), "KIT_WallPanel", M["paint_white"], K)
    kit["wall_bay"] = finish(box((6.4, 0.3, 6.0), loc=(0, 0.42, 6.2), bevel=0.2, seg=1), "KIT_WallBay", M["dark"], K)
    kit["wall_stripe"] = finish(box((9.7, 0.25, 0.5), loc=(0, 0.55, 2.2)), "KIT_WallStripe", M["glow_white"], K)
    # pillar/buttress between panels: octagonal, dark, with a brass collar and a glow band
    kit["pillar"] = finish(merge(octo(1.1, WALL_H + 2.5, loc=(0, 0, (WALL_H + 2.5) / 2)),
                                  octo(1.45, 1.4, loc=(0, 0, 0.7)), octo(1.35, 0.9, loc=(0, 0, WALL_H + 2.9))), "KIT_Pillar", M["dark"], K)
    kit["pillar_glow"] = finish(oband(1.16, 1.0, 0.5, loc=(0, 0, WALL_H - 1.2)), "KIT_PillarGlow", M["glow_gold"], K)
    # truss beam segment (10 long, along X): two chords + diagonals, warm-white painted
    bars = [box((10, 0.5, 0.5), loc=(0, 0, 1.0)), box((10, 0.5, 0.5), loc=(0, 0, -1.0))]
    for i in range(5):
        x0 = -5 + i * 2
        d = Vector((2, 0, 2 if i % 2 == 0 else -2)); mid = Vector((x0 + 1, 0, 0))
        bars.append(box((d.length, 0.3, 0.3), loc=mid, rot=(0, -math.atan2(d.z, d.x), 0)))
    kit["truss"] = finish(merge(*bars), "KIT_Truss", M["paint_white"], K)
    # bench (social seating): painted seat on a dark plinth
    kit["bench"] = finish(merge(box((6, 1.6, 0.9), loc=(0, 0, 0.45), bevel=0.15, seg=1)), "KIT_BenchBase", M["dark"], K)
    kit["bench_top"] = finish(box((6.2, 1.8, 0.35), loc=(0, 0, 1.05), bevel=0.12, seg=1), "KIT_BenchTop", M["paint_blue"], K)
    # banner: hanging team-colour flag with a dark header bar
    kit["banner_bar"] = finish(box((4.4, 0.4, 0.4), loc=(0, 0, 0)), "KIT_BannerBar", M["dark"], K)
    # light pylon (plaza corners): octagonal post with a lamp head facing +Y
    kit["lamp"] = finish(merge(octo(0.45, 9, loc=(0, 0, 4.5)), box((2.4, 1.0, 1.2), loc=(0, 0.3, 9.2), bevel=0.15, seg=1)), "KIT_Lamp", M["dark"], K)
    kit["lamp_glow"] = finish(box((2.0, 0.2, 0.8), loc=(0, 0.85, 9.1)), "KIT_LampGlow", M["glow_white"], K)
    return kit

def place_wall(kit, C, p0, p1, inward, accent_mat, tag):
    """Wall panels from p0 to p1 (2D), facing `inward`, with pillars at every joint."""
    p0, p1 = Vector((*p0, 0)), Vector((*p1, 0)); d = p1 - p0; n = max(1, round(d.length / 10))
    rz = face_rot(*inward)
    for i in range(n):
        c = p0 + d * ((i + 0.5) / n)
        for key in ("wall", "wall_bay", "wall_stripe"):
            inst(kit[key], f"{tag}_{key}_{i}", c, rz, C)
    for i in range(n + 1):
        c = p0 + d * (i / n) + Vector((*inward, 0)) * 0.4
        inst(kit["pillar"], f"{tag}_pillar_{i}", c, 0, C); inst(kit["pillar_glow"], f"{tag}_pillarglow_{i}", c, 0, C)
    # a coloured accent band along the top of the run
    mid = (p0 + p1) / 2 + Vector((*inward, 0)) * 0.8
    finish(box((d.length, 0.4, 0.6), loc=(mid.x, mid.y, WALL_H - 1.4), rot=(0, 0, math.atan2(d.y, d.x))), f"{tag}_Accent", accent_mat, C)

def sign(C, M, body, loc, facing, width, accent, size=2.4, name="Sign"):
    """Overhead sign board: dark board, white text, accent stripe under it. Facing = unit 2D normal."""
    rz = face_rot(*facing)
    R = Matrix.Rotation(rz, 4, 'Z')
    off = lambda v: Vector(loc) + (R @ Vector(v).to_4d()).to_3d()
    finish(box((width, 0.6, size * 1.9), loc=loc, rot=(0, 0, rz), bevel=0.2, seg=1), name + "_Board", M["dark"], C)
    s = off((0, 0.25, -size * 0.95 - 0.3))
    finish(box((width + 0.4, 0.7, 0.5), loc=tuple(s), rot=(0, 0, rz)), name + "_Stripe", accent, C)
    t = text(body, size, tuple(off((0, 0.34, 0.05))), (pi / 2, 0, rz), M["paint_white"], C, name + "_Text")
    return t

# ---------------------------------------------------------------- areas
def build():
    reset(); M = L()
    K = coll("Kit"); F = coll("Functional")
    DS = coll("Decor_Shell"); DP = coll("Decor_Plaza"); DC = coll("Decor_Core"); DSp = coll("Decor_Spawn")
    DM = coll("Decor_Matchmaking"); DT = coll("Decor_Training"); DL = coll("Decor_Legends")
    kit = build_kit(M, K)
    # ---- functional floors (one slab per area, 1 thick, top at z=0) and the ground around
    finish(box((ARM * 2, N_END - 22, 1), loc=(0, (N_END + 22) / 2, -0.5)), "FN_Floor_Match", M["floor_match"], F)
    finish(box((32, -S_END - 22, 1), loc=(0, (S_END - 22) / 2, -0.5)), "FN_Floor_Spawn", M["floor_spawn"], F)
    finish(box((-W_END - 22, ARM * 2, 1), loc=((W_END - 22) / 2, 0, -0.5)), "FN_Floor_Train", M["floor_train"], F)
    finish(box((E_END - 22, ARM * 2, 1), loc=((E_END + 22) / 2, 0, -0.5)), "FN_Floor_Legend", M["floor_legend"], F)
    finish(octo(36, 1, loc=(0, 0, -0.48), rot=(0, 0, pi / 8)), "FN_Floor_Plaza", M["floor_plaza"], F)  # 0.02 proud of the wing slabs it overlaps: no coplanar z-fighting
    g = finish(box((600, 600, 1), loc=(0, 0, -1.2)), "RO_Ground", M["ground"], coll("RenderOnly"))
    # ---- plaza floor graphics (flush, decor)
    finish(oband(PLAZA_R + 0.6, PLAZA_R, 0.04, loc=(0, 0, 0.02)), "DP_PlazaEdge", M["floor_inlay"], DP)
    finish(oband(14, 12.6, 0.05, loc=(0, 0, 0.025)), "DP_CentreRing", M["floor_inlay"], DP)
    finish(band(11.6, 11.0, 0.06, loc=(0, 0, 0.03), verts=64), "DP_CentreGlow", M["glow_gold"], DP)
    finish(octo(8.5, 0.05, loc=(0, 0, 0.025)), "DP_CentreDisc", M["floor_inlay"], DP)
    ticks = [box((2.2, 0.5, 0.05), loc=(13.3 * math.cos(a), 13.3 * math.sin(a), 0.03), rot=(0, 0, a)) for a in (k * pi / 4 for k in range(8))]
    finish(merge(*ticks), "DP_CentreTicks", M["paint_white"], DP)
    # wayfinding: coloured lanes from the centre ring to each wing mouth (chevrons point outward)
    for key, ang in (("match", pi / 2), ("train", pi), ("legend", 0.0), ("spawn", -pi / 2)):
        m = mat("BR_Lobby_Lane_" + key, WING[key], 0.1, 0.4, emit=WING[key], estr=0.6)
        cs = []
        for i in range(4):
            r = 17 + i * 3.4
            for sgn in (-1, 1):
                cs.append(box((2.6, 0.6, 0.05), loc=(r * math.cos(ang) + 0.9 * math.cos(ang + sgn * pi / 2), r * math.sin(ang) + 0.9 * math.sin(ang + sgn * pi / 2), 0.035),
                              rot=(0, 0, ang + sgn * math.radians(55))))
        finish(merge(*cs), f"DP_Lane_{key}", m, DP)
    # ---- shell: walls round the plus-shaped footprint (chamfered inner corners), pillars, accent bands
    accent = {k: mat("BR_Lobby_Accent_" + k, v, 0.1, 0.4, emit=v, estr=1.5) for k, v in WING.items()}
    runs = [  # (p0, p1, inward normal, accent key)
        ((-ARM, 30), (-ARM, N_END), (1, 0), "match"), ((ARM, N_END), (ARM, 30), (-1, 0), "match"),
        ((-ARM, N_END), (ARM, N_END), (0, -1), "match"),
        ((30, ARM), (E_END, ARM), (0, -1), "legend"), ((E_END, -ARM), (30, -ARM), (0, 1), "legend"),
        ((E_END, ARM), (E_END, -ARM), (-1, 0), "legend"),
        ((W_END, ARM), (-30, ARM), (0, -1), "train"), ((-30, -ARM), (W_END, -ARM), (0, 1), "train"),
        ((W_END, -ARM), (W_END, ARM), (1, 0), "train"),
        ((-16, -30), (-16, S_END), (1, 0), "spawn"), ((16, S_END), (16, -30), (-1, 0), "spawn"),
    ]
    for i, (a, b, n, k) in enumerate(runs):
        place_wall(kit, DS, a, b, n, accent[k], f"DS_Run{i}")
    # chamfered corners between wings: big angled screens over benches (social corners)
    corners = [((ARM, 30), (30, ARM), "legend", "match"), ((-30, ARM), (-ARM, 30), "match", "train"),
               ((-ARM, -30), (-30, -ARM), "train", "spawn"), ((30, -ARM), (ARM, -30), "spawn", "legend")]
    # spawn wing is narrower (+-16): close the step between it and the chamfer
    place_wall(kit, DS, (-ARM, -30), (-16, -30), (0, 1), accent["spawn"], "DS_StepW")
    place_wall(kit, DS, (16, -30), (ARM, -30), (0, 1), accent["spawn"], "DS_StepE")
    for i, (a, b, k1, k2) in enumerate(corners):
        a, b = Vector((*a, 0)), Vector((*b, 0)); mid = (a + b) / 2; d = b - a
        n = Vector((-d.y, d.x, 0)).normalized()
        if n.dot(mid) > 0: n = -n
        place_wall(kit, DS, a[:2], b[:2], (n.x, n.y), accent[k1], f"DS_Corner{i}")
        rz = face_rot(n.x, n.y)
        scr = mid + n * 1.2 + Vector((0, 0, 8.5))
        finish(box((9.5, 0.5, 5.6), loc=scr, rot=(0, 0, rz), bevel=0.2, seg=1), f"DS_CornerScreenFrame{i}", M["dark"], DS)
        finish(box((8.6, 0.3, 4.8), loc=scr + n * 0.2, rot=(0, 0, rz)), f"DS_CornerScreen{i}", M["screen"], DS)
        for j, kk in enumerate((k1, k2)):  # two coloured bars on the screen: a tiny "highlights" layout
            finish(box((3.6, 0.2, 0.5), loc=scr + n * 0.4 + Vector((0, 0, 1.2 - j * 1.1)) + Vector((-d.y, d.x, 0)).normalized() * 0 , rot=(0, 0, rz)), f"DS_CornerBar{i}_{j}", accent[kk], DS)
        inst(kit["bench"], f"DS_Bench{i}", mid + n * 4.5, rz, DS); inst(kit["bench_top"], f"DS_BenchTop{i}", mid + n * 4.5, rz, DS)
    # roof trusses over the wings (z 17.5: well above any jump), plaza canopy ring + columns
    for i, y in enumerate(range(36, N_END, 10)):
        for j, x in enumerate((-15, -5, 5, 15)):
            o = inst(kit["truss"], f"DS_TrussN_{i}_{j}", (x, y, 17.5), 0, DS)
    for i, x in enumerate(range(36, E_END, 10)):
        for j, y in enumerate((-15, -5, 5, 15)):
            inst(kit["truss"], f"DS_TrussE_{i}_{j}", (x, y, 17.5), pi / 2, DS)
    for i, x in enumerate(range(-36, W_END, -10)):
        for j, y in enumerate((-15, -5, 5, 15)):
            inst(kit["truss"], f"DS_TrussW_{i}_{j}", (x, y, 17.5), pi / 2, DS)
    finish(oband(40, 30, 2.4, loc=(0, 0, 27)), "DS_Canopy", M["paint_white"], DS)
    finish(oband(30.6, 29.6, 0.6, loc=(0, 0, 25.6)), "DS_CanopyGlow", M["glow_gold"], DS)
    finish(oband(40.4, 39.6, 0.7, loc=(0, 0, 27.2)), "DS_CanopyRim", M["paint_orange"], DS)
    for k in range(8):  # canopy columns at the chamfers and wing mouths' outer corners
        a = pi / 8 + k * pi / 4; r = 37
        finish(merge(octo(1.0, 27, loc=(r * math.cos(a), r * math.sin(a), 13.5)), octo(1.4, 1.2, loc=(r * math.cos(a), r * math.sin(a), 0.6))), f"DS_Column{k}", M["dark"], DS)
    # ---- the core: the bomb, at landmark scale, held by four arms from the canopy
    root, objs = append("bomb.blend", "BR_Bomb", "Decor_Core", (0, 0, CORE_Z))  # the game bomb, at landmark scale
    root.scale = (4.6, 4.6, 4.6)
    for o in objs:
        if "Collision" in o.name: o.hide_render = True; o.hide_viewport = True
    arms = []
    for k in range(4):
        a = pi / 4 + k * pi / 2
        p0 = Vector((33 * math.cos(a), 33 * math.sin(a), 27)); p1 = Vector((6.5 * math.cos(a), 6.5 * math.sin(a), CORE_Z + 0.5))
        d = p1 - p0; rot = d.to_track_quat('X', 'Z').to_euler()
        arms.append(box((d.length, 1.4, 1.8), loc=(p0 + p1) / 2, rot=rot, bevel=0.25, seg=1))
        arms.append(box((1.6, 1.6, 2.4), loc=p1, rot=rot, bevel=0.25, seg=1))
    finish(merge(*arms), "DC_Arms", M["dark"], DC)
    glows = []
    for k in range(4):
        a = pi / 4 + k * pi / 2
        p0 = Vector((33 * math.cos(a), 33 * math.sin(a), 26.0)); p1 = Vector((7.5 * math.cos(a), 7.5 * math.sin(a), CORE_Z - 0.5))
        d = p1 - p0; glows.append(box((d.length, 0.4, 0.3), loc=(p0 + p1) / 2, rot=d.to_track_quat('X', 'Z').to_euler()))
    finish(merge(*glows), "DC_ArmGlow", M["glow_gold"], DC)
    # ---- spawn: arrival pad facing the core, entrance arch + RUSH TERMINAL sign
    SP = Vector((0, -42, 0))
    finish(octo(5, 0.2, loc=(SP.x, SP.y, 0.1)), "FN_SpawnPad", M["floor_spawn"], F)
    finish(oband(5.6, 5.0, 0.25, loc=(SP.x, SP.y, 0.12)), "DSp_SpawnRing", M["glow_white"], DSp)
    finish(oband(6.4, 5.6, 0.2, loc=(SP.x, SP.y, 0.1)), "DSp_SpawnRim", M["paint_orange"], DSp)
    ar = [box((2.4, 2.4, 13), loc=(sx * 9, S_END + 1.6, 6.5), bevel=0.3, seg=1) for sx in (-1, 1)] + [box((21, 2.4, 2.6), loc=(0, S_END + 1.6, 13.6), bevel=0.3, seg=1)]
    finish(merge(*ar), "DSp_Arch", M["dark"], DSp)
    finish(box((16, 0.4, 10), loc=(0, S_END + 1.0, 5.6)), "DSp_ArchGlass", M["screen"], DSp)
    sign(DSp, M, "RUSH TERMINAL", (0, S_END + 2.2, 17.6), (0, 1), 26, accent["spawn"], 2.4, "DSp_Sign")
    # ---- matchmaking: three vote terminals with floor pads, overhead scoreboard, arena gate
    modes = [("FREE FOR ALL", -12, ["violet"]), ("2 TEAMS", 0, ["orange", "blue"]), ("4 TEAMS", 12, ["orange", "blue", "green", "violet"])]
    for name, x, cols in modes:
        y = 46
        finish(octo(3.2, 0.2, loc=(x, y - 6, 0.1)), f"FN_VotePad_{name.replace(' ', '')}", M["floor_match"], F)
        n = len(cols)
        for i, c in enumerate(cols):  # pad ring split into the mode's team colours
            a0 = pi / 2 + i * 2 * pi / n; a1 = a0 + 2 * pi / n - (0.08 if n > 1 else 0)
            finish(band(4.2, 3.4, 0.12, loc=(x, y - 6, 0.06), verts=48, a0=a0, a1=a1 if n > 1 else a0 + 2 * pi - 1e-4), f"DM_PadRing_{name.replace(' ', '')}_{i}", M["glow_" + c], DM)
        finish(merge(octo(2.0, 1.2, loc=(x, y, 0.6)), box((2.4, 1.6, 4.2), loc=(x, y + 0.3, 3.2), bevel=0.3, seg=1)), f"DM_Kiosk_{name.replace(' ', '')}", M["dark"], DM)
        finish(box((3.6, 0.5, 2.6), loc=(x, y - 0.5, 5.4), rot=(math.radians(-18), 0, 0), bevel=0.2, seg=1), f"DM_KioskHead_{name.replace(' ', '')}", M["paint_white"], DM)
        finish(box((3.0, 0.2, 2.0), loc=(x, y - 0.8, 5.35), rot=(math.radians(-18), 0, 0)), f"DM_KioskScreen_{name.replace(' ', '')}", M["glow_" + cols[0]] if n == 1 else M["screen"], DM)
        for i, c in enumerate(cols):
            w = 2.8 / n
            finish(box((w * 0.9, 0.1, 0.5), loc=(x - 1.4 + w * (i + 0.5), y - 1.0, 4.7), rot=(math.radians(-18), 0, 0)), f"DM_KioskBar_{name.replace(' ', '')}_{i}", M["glow_" + c], DM)
        sign(DM, M, name, (x, y + 0.8, 9.4), (0, -1), 9.6, M["glow_" + cols[0]] if n == 1 else accent["match"], 1.15, f"DM_Sign_{name.replace(' ', '')}")
    # overhead scoreboard (hangs from the trusses), facing the plaza
    sb = Vector((0, 58, 23))
    finish(box((30, 2.0, 9.5), loc=sb, bevel=0.5, seg=1), "DM_BoardFrame", M["paint_white"], DM)
    finish(box((28, 0.4, 8), loc=sb + Vector((0, -1.05, 0))), "DM_BoardScreen", M["screen"], DM)
    finish(box((9, 0.3, 3.4), loc=sb + Vector((-8.5, -1.3, -1.6))), "DM_BoardOrange", M["glow_orange"], DM)
    finish(box((9, 0.3, 3.4), loc=sb + Vector((8.5, -1.3, -1.6))), "DM_BoardBlue", M["glow_blue"], DM)
    text("NEXT MATCH", 1.6, tuple(sb + Vector((0, -1.35, 2.3))), (pi / 2, 0, 0), M["glow_gold"], DM, "DM_BoardTitle", flip=False)
    text("VS", 2.0, tuple(sb + Vector((0, -1.35, -1.6))), (pi / 2, 0, 0), M["paint_white"], DM, "DM_BoardVS", flip=False)
    for sx in (-12, 12):
        finish(box((0.4, 0.4, 5), loc=(sx, 58, 30.2)), f"DM_BoardCable{sx}", M["steel"], DM)
    # arena gate: an octagonal ring in the north wall (the goal's language), gold lip, dark tunnel
    G = Vector((0, N_END - 0.6, 8.6))
    finish(oband(9.2, 7.0, 2.6, loc=G, rot=(pi / 2, 0, 0)), "DM_GateRing", M["dark"], DM)
    finish(oband(7.4, 6.8, 2.8, loc=G, rot=(pi / 2, 0, 0)), "DM_GateLip", M["glow_gold"], DM)
    finish(oband(9.8, 9.2, 1.4, loc=G + Vector((0, -0.6, 0)), rot=(pi / 2, 0, 0)), "DM_GateRim", M["paint_orange"], DM)
    finish(octo(7.0, 0.6, loc=G + Vector((0, 1.2, 0)), rot=(pi / 2, 0, 0)), "DM_GateVoid", M["void"], DM)
    finish(octo(6.4, 0.6, loc=(0, N_END - 3, 0.04 - 0.3 + 0.32)), "FN_ArenaGateTrigger", M["glass"], F)
    sign(DM, M, "ARENA", (0, N_END - 1.4, 19.6), (0, -1), 12, accent["match"], 1.8, "DM_GateSign")
    sign(DM, M, "MATCHMAKING", (0, 31.5, 12.6), (0, -1), 22, accent["match"], 1.6, "DM_MouthSign")
    # ---- training: court lines, dummies, parry posts, movement blocks, scoring goal, practice portal
    TX = (W_END - 22) / 2
    lines = [box((-W_END - 30, 0.35, 0.04), loc=(TX, y, 0.02)) for y in (-16, 16)] + [box((0.35, 32, 0.04), loc=(x, 0, 0.02)) for x in (-30, -48, W_END + 4)]
    lines += [band(6.2, 5.85, 0.04, loc=(-48, 0, 0.02), verts=48)]
    finish(merge(*lines), "DT_CourtLines", M["paint_white"], DT)
    for i, y in enumerate((-9, 0, 9)):  # combat dummies: base, post, octagonal torso target, white head disc
        p = Vector((-62, y, 0))
        finish(merge(octo(1.6, 0.6, loc=p + Vector((0, 0, 0.3))), octo(0.35, 3.2, loc=p + Vector((0, 0, 2.0)))), f"DT_DummyPost{i}", M["dark"], DT)
        finish(octo(1.3, 2.2, loc=p + Vector((0, 0, 3.8))), f"DT_DummyBody{i}", M["paint_orange"], DT)
        finish(cyl(0.9, 0.35, loc=p + Vector((1.25, 0, 3.8)), rot=(0, pi / 2, 0), verts=16), f"DT_DummyTarget{i}", M["paint_white"], DT)
        finish(octo(0.8, 1.2, loc=p + Vector((0, 0, 5.6))), f"DT_DummyHead{i}", M["paint_white"], DT)
    for i, y in enumerate((-12, 12)):  # parry posts: a column with a swinging arm (the incoming swing)
        p = Vector((-40, y, 0))
        finish(merge(octo(1.4, 0.8, loc=p + Vector((0, 0, 0.4))), octo(0.7, 6, loc=p + Vector((0, 0, 3.4)))), f"DT_ParryPost{i}", M["dark"], DT)
        finish(box((4.5, 0.6, 0.6), loc=p + Vector((2.0, 0, 5.2)), rot=(0, math.radians(20), 0), bevel=0.1, seg=1), f"DT_ParryArm{i}", M["paint_blue"], DT)
        finish(box((1.3, 1.3, 1.0), loc=p + Vector((4.1, 0, 4.4)), bevel=0.2, seg=1), f"DT_ParryHead{i}", M["paint_white"], DT)
    # movement: a ramp onto a low ledge, and a pair of wall-kick walls (all functional, collidable)
    finish(merge(box((8, 6, 2.5), loc=(-58, -19, 1.25), bevel=0.2, seg=1)), "FN_TrainLedge", M["paint_white"], F)
    bm = bmesh.new(); vs = [bm.verts.new(v) for v in ((-48, -22, 0), (-54, -22, 0), (-54, -16, 0), (-48, -16, 0), (-54, -22, 2.5), (-54, -16, 2.5))]
    for f in ((0, 3, 2, 1), (1, 2, 5, 4), (0, 1, 4), (3, 5, 2), (0, 4, 5, 3)): bm.faces.new([vs[i] for i in f])
    finish(bm, "FN_TrainRamp", M["paint_white"], F)
    for i, x in enumerate((-36, -44)):
        finish(box((1.2, 7, 9), loc=(x, 18.5, 4.5), bevel=0.15, seg=1), f"FN_KickWall{i}", M["dark"], F)
        finish(box((0.3, 6, 0.4), loc=(x + 0.6 * (1 if i == 0 else -1) * -1, 18.5, 7.5)), f"DT_KickWallGlow{i}", M["glow_green"], DT)
    # bomb-scoring practice: a small goal hoop on the west wall with a pad
    finish(oband(4.6, 3.6, 1.0, loc=(W_END + 1.2, 0, 6), rot=(0, pi / 2, 0)), "DT_MiniGoalRing", M["dark"], DT)
    finish(oband(3.7, 3.3, 1.1, loc=(W_END + 1.2, 0, 6), rot=(0, pi / 2, 0)), "DT_MiniGoalGlow", M["glow_green"], DT)
    finish(band(4.0, 3.4, 0.06, loc=(W_END + 8, 0, 0.03), verts=48), "DT_MiniGoalPadRing", M["glow_green"], DT)
    finish(octo(3.4, 0.05, loc=(W_END + 8, 0, 0.025)), "DT_MiniGoalPad", M["void"], DT)
    # practice portal: violet arch on the south wall of the wing (leads to the practice room)
    pp = Vector((-62, -ARM + 0.8, 0))
    finish(merge(box((1.4, 1.6, 9), loc=pp + Vector((-4.2, 0, 4.5)), bevel=0.2, seg=1), box((1.4, 1.6, 9), loc=pp + Vector((4.2, 0, 4.5)), bevel=0.2, seg=1),
                 box((9.8, 1.6, 1.4), loc=pp + Vector((0, 0, 9.4)), bevel=0.2, seg=1)), "DT_PortalFrame", M["dark"], DT)
    finish(box((7.0, 0.3, 8.6), loc=pp + Vector((0, 0.4, 4.4))), "DT_PortalGlow", M["glow_violet"], DT)
    finish(box((7.0, 2.0, 8.6), loc=pp + Vector((0, 1.6, 4.4))), "FN_PracticeTrigger", M["glass"], F)
    sign(DT, M, "TRAINING", (-31.5, 0, 12.6), (1, 0), 22, accent["train"], 1.6, "DT_MouthSign")
    # ---- RUSH LEGENDS: podium, trophy on a lit ring, leaderboard walls, big sign
    LX = 50
    finish(oband(10, 9.2, 0.06, loc=(LX - 8, 0, 0.03)), "DL_TrophyRing", M["glow_violet"], DL)
    finish(band(6.2, 5.8, 0.06, loc=(LX - 8, 0, 0.03), verts=64), "DL_TrophyRingIn", M["glow_gold"], DL)
    T = Vector((LX - 8, 0, 0))
    finish(merge(octo(2.6, 1.2, loc=T + Vector((0, 0, 0.6))), octo(1.8, 2.0, loc=T + Vector((0, 0, 2.2))), octo(0.5, 2.6, loc=T + Vector((0, 0, 4.5)))), "DL_TrophyBase", M["dark"], DL)
    finish(merge(cyl(1.6, 0.4, loc=T + Vector((0, 0, 3.4)), verts=24), cyl(0.9, 0.5, loc=T + Vector((0, 0, 5.9)), verts=24, r2=1.4)), "DL_TrophyBrass", M["brass"], DL)
    finish(sphere(1.6, loc=T + Vector((0, 0, 7.6)), segs=24, rings=12), "DL_TrophyCore", M["glow_gold"], DL)
    finish(merge(band(2.1, 1.85, 0.35, loc=T + Vector((0, 0, 7.6)), verts=32), band(2.1, 1.85, 0.3, loc=T + Vector((0, 0, 7.6)), rot=(0, pi / 2, 0), verts=32)), "DL_TrophyRings", M["brass"], DL)
    for i, (dy, h) in enumerate(((0, 2.2), (-5.2, 1.5), (5.2, 1.0))):  # 1st centre, 2nd left, 3rd right (seen from the plaza)
        p = Vector((LX + 10, dy, 0))
        finish(octo(2.3, h, loc=p + Vector((0, 0, h / 2))), f"FN_Podium{i + 1}", M["paint_white"], F)
        finish(oband(2.35, 2.0, 0.35, loc=p + Vector((0, 0, h - 0.3))), f"DL_PodiumBand{i + 1}", M["glow_" + ("gold" if i == 0 else "white" if i == 1 else "orange")], DL)
        text(str(i + 1), 1.2, tuple(p + Vector((-2.35, 0, h / 2))), (pi / 2, 0, -pi / 2), M["dark"], DL, f"DL_PodiumNum{i + 1}", flip=False)
    for side in (-1, 1):  # leaderboard walls: three tall boards per side, header + rows
        for j, x in enumerate((36, 47, 58)):
            y = side * (ARM - 1.3)
            fr = face_rot(0, -side)
            finish(box((8.6, 0.6, 9.5), loc=(x, y, 7.2), rot=(0, 0, fr), bevel=0.25, seg=1), f"DL_Board{side}_{j}", M["dark"], DL)
            finish(box((7.8, 0.2, 1.3), loc=(x, y - side * 0.4, 11.0), rot=(0, 0, fr)), f"DL_BoardHead{side}_{j}", M["glow_violet"], DL)
            rows = [box((6.8 - (k * 0.5 if k else 0), 0.15, 0.55), loc=(x - (k * 0.25 if k else 0), y - side * 0.4, 9.4 - k * 1.05), rot=(0, 0, fr)) for k in range(7)]
            finish(merge(*rows), f"DL_BoardRows{side}_{j}", M["glow_white"], DL)
            finish(box((0.9, 0.18, 0.55), loc=(x - 3.2, y - side * 0.45, 9.4), rot=(0, 0, fr)), f"DL_BoardRank{side}_{j}", M["glow_gold"], DL)
    sign(DL, M, "RUSH LEGENDS", (E_END - 1.4, 0, 15.6), (-1, 0), 26, accent["legend"], 2.4, "DL_Sign")
    sign(DL, M, "RUSH LEGENDS", (31.5, 0, 12.6), (-1, 0), 22, accent["legend"], 1.6, "DL_MouthSign")
    # ---- plaza dressing: lamp pylons at the wing mouths, team banners on the canopy columns
    for k in range(8):
        a = pi / 8 + k * pi / 4; p = Vector((34 * math.cos(a), 34 * math.sin(a), 0))
        rz = face_rot(-math.cos(a), -math.sin(a))
        inst(kit["lamp"], f"DP_Lamp{k}", p, rz, DP); inst(kit["lamp_glow"], f"DP_LampGlow{k}", p, rz, DP)
        col = ["orange", "blue", "green", "violet"][k % 4]
        q = Vector((37 * math.cos(a), 37 * math.sin(a), 0)) - p.normalized() * 1.2
        inst(kit["banner_bar"], f"DP_BannerBar{k}", q + Vector((0, 0, 22.5)), rz, DP)
        finish(box((4, 0.25, 7.5), loc=q + Vector((0, 0, 18.6)), rot=(0, 0, rz)), f"DP_Banner{k}", M["paint_" + col], DP)
        finish(box((4.1, 0.3, 0.6), loc=q + Vector((0, 0, 15.2)), rot=(0, 0, rz)), f"DP_BannerTip{k}", M["glow_" + col], DP)
    # ---- functional collision walls (simple boxes along each wall run, invisible in game)
    for i, (a, b, n, k) in enumerate(runs + [((-ARM, -30), (-16, -30), (0, 1), ""), ((16, -30), (ARM, -30), (0, 1), "")] + [(c[0], c[1], (0, 0), "") for c in corners]):
        a, b = Vector((*a, 0)), Vector((*b, 0)); d = b - a
        finish(box((d.length + 1.2, 1.6, WALL_H + 30), loc=((a + b) / 2 + Vector((0, 0, (WALL_H + 30) / 2))), rot=(0, 0, math.atan2(d.y, d.x))), f"FN_Wall{i}", M["glass"], F)
    F.hide_render = False
    for o in F.objects:
        if o.name.startswith(("FN_Wall", "FN_ArenaGate", "FN_PracticeTrigger")): o.hide_render = True
    K.hide_render = True
    return M

def lights():
    world("#9CC6F0", "#E8E2D6", 1.45)
    sun((52, 0, 35), 3.2, (1.0, 0.95, 0.86))
    for p, t, e in (((0, -20, 22), (0, 30, 4), 3500), ((-40, 0, 16), (-60, 0, 2), 6000), ((40, 0, 16), (60, 0, 2), 6000), ((0, 50, 16), (0, 60, 2), 6000)):
        area(p, t, e, 18, (1, 0.96, 0.9), "Fill")
    pl = bpy.data.lights.new("CoreLight", 'POINT'); pl.energy = 60000; pl.color = (1, 0.82, 0.45); pl.shadow_soft_size = 6
    po = bpy.data.objects.new("CoreLight", pl); po.location = (0, 0, CORE_Z); bpy.context.scene.collection.objects.link(po)

SHOTS = {  # name: (loc, target, vertical fov, ortho scale or None)
    "top_layout": ((-2, 8, 300), (-2, 8, 0), None, 156),
    "spawn_view": ((0, -44, 5.5), (0, 0, 12), 70, None),
    "plaza_hero": ((-17, -20, 3.2), (2, 3, 17), 70, None),
    "matchmaking": ((5, 20, 6), (-1, 58, 7), 70, None),
    "training": ((-26, 12, 7), (-60, -4, 2), 70, None),
    "legends": ((28, 12, 6.5), (60, -2, 6), 70, None),
    "overview": ((-110, -120, 95), (0, 4, 4), 40, None),
}

def render_all(only=None):
    out = os.path.join(OUT, "renders"); os.makedirs(out, exist_ok=True)
    res = (960, 540) if DRAFT else (1600, 900)
    spp = 12 if DRAFT else 40
    for name, (loc, tgt, fov, ortho) in SHOTS.items():
        if only and name not in only: continue
        hidden = []
        if ortho:  # plan view: lift the roof off (canopy, core, trusses, signs, banners)
            c = camera(loc, tgt, 40, name); c.data.type = 'ORTHO'; c.data.ortho_scale = ortho; c.rotation_euler = (0, 0, 0)
            for o in bpy.data.objects:
                if o.type in ('MESH', 'FONT') and not o.hide_render:
                    z = max((o.matrix_world @ Vector(v)).z for v in o.bound_box)
                    if z > 12.5 and not o.name.startswith(("DS_Run", "DS_Corner", "DS_Step", "DS_Column")):
                        o.hide_render = True; hidden.append(o)
        else:
            c = camera(loc, tgt, fov, name, sensor_fit_vertical=True)
        r = (1200, 1200) if ortho and not DRAFT else ((700, 700) if ortho else res)
        render(os.path.join(out, ("draft_" if DRAFT else "") + name + ".png"), c, r, spp)
        for o in hidden: o.hide_render = False

def export():
    ex = os.path.join(OUT, "exports"); os.makedirs(ex, exist_ok=True)
    report = []
    # fonts -> meshes, kit instances keep shared meshes
    for o in list(bpy.data.objects):
        if o.type == 'FONT':
            dg = bpy.context.evaluated_depsgraph_get(); me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); me.name = o.name
            n = bpy.data.objects.new(o.name, me); n.matrix_world = o.matrix_world.copy()
            for c in o.users_collection: c.objects.link(n)
            bpy.data.objects.remove(o)
    # bake the appended core's scale into its meshes (parented to an empty)
    for c in [c for c in bpy.data.collections if c.name == "Functional" or c.name.startswith("Decor_")]:
        objs = [o for o in c.all_objects if o.type == 'MESH' and not o.hide_viewport]
        if c.name == "Decor_Core":
            for o in objs:
                mw = o.matrix_world.copy(); o.parent = None; o.matrix_world = mw
                o.data = o.data.copy(); o.data.transform(Matrix.Diagonal(mw.to_scale()).to_4x4()); o.scale = (1, 1, 1)
        tris = stats(objs); big = max((stats([o]), o.name) for o in objs)
        p = os.path.join(ex, f"BR_Lobby_{c.name}.fbx"); export_fbx(p, objs)
        report.append((c.name, len(objs), tris, big))
        print(f"EXPORT {c.name}: {len(objs)} objects, {tris} tris, largest {big}")
    kit = [o for o in bpy.data.collections["Kit"].objects if o.type == 'MESH']
    export_fbx(os.path.join(ex, "BR_Lobby_Kit.fbx"), kit)
    print("EXPORT Kit:", len(kit), "pieces", stats(kit), "tris")
    print("EXPORT total decor+functional tris", sum(r[2] for r in report))

if __name__ == "__main__":
    build(); lights()
    save(os.path.join(OUT, "rush_terminal_claude.blend"))
    if MODE in ("render", "all"):
        only = [a for a in args[1:] if a in SHOTS] or None
        render_all(only)
    if MODE in ("export", "all"):
        export()
