"""The 15 thumbnails of the third set. blender -b --factory-startup -t 4 -P set3.py -- 01 05 [--pct 30 --spp 6]
The camera looks along +Y, +X is picture-right, a player turned z=180 faces the lens. The middle 1080 pixels must work alone: that is the square tile."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit3 import *
WHO = {"noobO": dict(skin=YELLOW, torso="#F4661B", legs="#58B04A"), "noobB": dict(skin=YELLOW, torso="#1B78E0", legs="#58B04A"),
    "o1": dict(skin=PALE, shirt="orange1", pants="shortsW", hair="brown"), "o2": dict(skin=BROWN, shirt="orange2", pants="shortsK", hair="bun", tint="#2A1C18"), "b1": dict(skin=PEACH, shirt="blue1", pants="shortsN", hair="brown", tint="#E3B04B"), "b2": dict(skin=DARK, shirt="blue2", pants="shortsN", hats=(("band", "#F2F2F2"),)),
    "b7": dict(skin=PALE, shirt="blue3", pants="shortsN", hair="girl", tint="#3A2A38"), "b3": dict(skin=PALE, shirt="blue3", pants="jeans", hair="bun", tint="#B8452A"), "santa": dict(skin=PALE, shirt="santa", pants="candy", hair="girl", tint="#5A3524", hats=("santa",)), "dummy": dict(skin="#AEAFB8", shirt="dummy", pants="dummy")}
def P(who, face, **k): return R6(face=face, **{**WHO[who], **k})
RUN = lambda s=1, a=1: dict(legL=(62*a if s > 0 else -46*a, 0, 0), legR=(-46*a if s > 0 else 62*a, 0, 0), bLL=38 if s > 0 else 62, bLR=62 if s > 0 else 38)
def carry(av, c=(0, 1.35, 3.1), tilt=(0, .1, 1), spin=20, scale=.92, lit=9, wide=1.0, name="fuse", z=-.35):
    b = Bomb(lit, name); C = V(c); b.place(aimed(av.root @ C, av.root.to_3x3() @ V(tilt), spin, scale))
    for n, s in (("L", -1), ("R", 1)): av.reach(n, C+V((s*1.06*scale*wide, 0, z*scale)), pole=(s, -.3, -.4), maxs=1.45)
    return b

def trimmed(kind, team, z):
    """A hammer with the handle pushed up to z, for a fist that hides the rest."""
    h = hammer(kind, team)
    for o, r in h.objs:
        q = r.inverted()
        for v in o.data.vertices:
            p = r @ v.co
            if p.z < z: v.co = q @ V((p.x*.5, p.y*.5, z))
    return h
def raised(av, kind, team, at=(1.95, .35, 4.85), shaft=(.10, -.42, 1), face=(0, 1, .4), s=1.0, left=(70, 6, 0), bend=24):
    """One hand up with the hammer, so the face stays clear; the other arm reaches for you."""
    M = grip(av, hammer(kind, team) if isinstance(kind, str) else kind, at, shaft, face, s, hands=(("R", -.2),), poles={"R": (1, -.4, -.2)}); limb(av, "armL", left, bend); return M
def limb(av, k, r, bend=0): p = PIV[k]; E = Euler([radians(a) for a in r], "XYZ").to_matrix().to_4x4(); av.put(k, k[:3], av.root @ Matrix.Translation(p) @ E @ Matrix.Translation(CEN[k]-p), bend)
def swing(av, h, head, shaft, face, s=1.0, hands=(("R", 0), ("L", -1.3)), poles={}):
    """Put the hammer's head at a world point; the hands follow."""
    z = V(shaft).normalized(); return grip(av, h, V(head)-z*3.6*s, shaft, face, s, hands=hands, world=True, poles=poles)
def squash(av, sx, sy, sz, drop=0): D = Matrix.Translation((0, 0, drop)) @ Matrix.Diagonal((sx, sy, sz, 1)); [setattr(o, "matrix_world", av.H @ D @ r) for o, r in av.headO]

# ---- drawn, thick ink, studs and sky
def k01():      # he has not looked up yet
    start(); sky(clouds=0); sun((42, 0, -40), 4.0); plate("#46B54C", (-12, 12), (-8, 22)); cam = camera((-.7, -9.9, 2.1), (.45, 1.2, 4.9), 74, 6)
    a = P("noobO", "panic"); a.pose((-.7, -2.3, 2.75), (-12, -6, 168), **RUN(1), neck=(10, 0, 0)); carry(a, (.15, 1.5, 2.55), (.3, .3, 1), 200, .84, 6)
    q = P("noobB", "evil"); q.pose((3.1, 2.6, 5.5), (-20, -10, 204), legL=(52, 6, 0), legR=(-34, -6, 0), bLL=70, bLR=74, neck=(12, 0, -8)); raised(q, trimmed("team", CYAN, -.75), CYAN, (2.3, .55, 4.35), (.80, .34, .50), (.25, 1, -.5), 1.2, (74, 20, 0)); return cam

def k02():      # the last thing you see
    start(); sky(clouds=0); sun((38, 0, -34), 4.0); plate("#46B54C", (-14, 14), (-6, 24)); cam = camera((0, -7.4, 2.0), (.1, 1, 4.6), 82, -8)
    q = P("noobB", "yell"); q.pose((2.55, 1.0, 4.45), (-20, 10, 204), legL=(58, 8, 0), legR=(-30, -8, 0), bLL=72, bLR=60, neck=(10, 0, -6)); swing(q, hammer("team", CYAN), (-2.05, -2.9, 2.95), (-.80, -.46, -.20), (.18, -1, .06), 1.25, (("R", -.2), ("L", -1.5)), {"R": (0, 0, -1), "L": (0, 0, -1)}); return cam

def k03():      # bonk
    start(); sky(clouds=0); sun((44, 0, -36), 4.0); plate("#46B54C", (-14, 14), (-7, 24)); cam = camera((0, -8.6, 3.7), (.2, 0, 4.25), 58, -4)
    a = P("noobO", "bonk"); a.pose((-.25, -.4, 2.45), (6, -4, 182), scale=1.05, armL=(30, 74, 0), armR=(30, -74, 0), bAL=48, bAR=48, legL=(26, 12, 0), legR=(20, -12, 0), bLL=54, bLR=48, neck=(-4, 0, 3)); squash(a, 1.75, 1.5, 1.02, -.02)
    q = P("noobB", "evil"); q.pose((3.9, 4.0, 4.5), (-14, -6, 146), legL=(46, 0, 0), legR=(-30, 0, 0), bLL=60, bLR=50, neck=(0, 0, 14)); swing(q, hammer("team", CYAN), (-.25, -.15, 6.72), (-.78, -.70, .10), (-.10, .05, -1), 1.25, (("R", .1), ("L", -1.3)))
    b = Bomb(5); b.place(aimed((-1.95, -2.6, 1.7), (-.5, -.1, 1), 160, .70)); return cam

def k04():      # home run, and he is the ball
    start(); sky(clouds=0); sun((40, 0, -36), 4.0); plate("#46B54C", (-14, 14), (-6, 30)); cam = camera((0, -7.6, 3.2), (.2, 2, 3.75), 82, 8)
    a = P("noobB", "panic"); a.pose((-1.3, -1.7, 3.55), (-62, 22, 190), armL=(128, 52, 0), armR=(100, -62, 0), bAL=24, bAR=30, legL=(-20, 30, 0), legR=(26, -34, 0), bLL=60, bLR=34, neck=(56, 0, 0), head=1.12)
    q = P("noobO", "laugh"); q.pose((3.6, 5.0, 3.1), (-4, 8, 208), legL=(38, 6, 0), legR=(-30, -6, 0), bLL=30, bLR=16, neck=(0, 0, -24)); grip(q, hammer("team", ORANGE), (1.9, .8, 3.9), (.62, -.25, .78), (.5, 1, 0), 1.1, hands=(("R", 0), ("L", -1.3))); mark("hit", (1.5, 3.6, 4.6))
    b = Bomb(4); b.place(aimed((1.5, .2, 7.0), (.6, -.3, .8), 200, .62)); return cam

# ---- painted, brush strokes and court lines
def quad(P, col, z): bm = bmesh.new(); bm.faces.new([bm.verts.new((x, y, z)) for x, y in P]); return obj("q", bm, flat("court", col, 0, .7, hero=0), False)
def k05():      # loose ball, from the rafters
    start(); sky(clouds=0); sun((32, 0, -50), 3.6); cam = camera((0, -4.6, 15.6), (0, .15, 0), 57, 0); quad([(-60, -60), (60, -60), (60, 60), (-60, 60)], "#5B62E8", 0); quad([(-60, 60), (-60, -60), (60, -60)], "#F07C3A", .01) ; t = .16; s = 2**.5
    quad([(-60-t, 60-t), (60-t, -60-t), (60+t, -60+t), (-60+t, 60+t)], "#FFFFFF", .02); bm = bmesh.new(); C = [[bm.verts.new((cos(2*pi*k/72)*r, sin(2*pi*k/72)*r, .03)) for k in range(72)] for r in (3.75, 4.05)]; [bm.faces.new((C[0][k], C[1][k], C[1][(k+1) % 72], C[0][(k+1) % 72])) for k in range(72)]; obj("circ", bm, flat("court", "#FFFFFF", 0, .7, hero=0), False)
    for k in (-1, 1): d = k*8.6; quad([(-60+d-t, 60+d-t), (60+d-t, -60+d-t), (60+d+t, -60+d+t), (-60+d+t, 60+d+t)], "#FFFFFF", .02)
    b = Bomb(7); b.place(aimed((0, .1, 1.6), (-.45, .45, 1), 30, 1.12))
    a = P("noobO", "yell"); a.pose((-2.85, -2.6, 1.9), (-74, 0, -46), armL=(168, 0, 0), armR=(176, 0, 0), legL=(-10, 12, 0), legR=(24, -12, 0), bLL=50, bLR=16, neck=(138, 0, 6))
    q = P("b1", "grit"); q.pose((2.95, 2.65, 2.0), (-70, 0, 134), armL=(178, 0, 0), armR=(166, 0, 0), legL=(26, 12, 0), legR=(-14, -12, 0), bLL=20, bLR=56, neck=(112, 0, -8)); return cam

def octring(r0, r1, y0, y1, col, hero=1, emit=0, c=(0, 0, 0)):
    bm = bmesh.new(); A = [[bm.verts.new((c[0]+cos(pi/8+k*pi/4)*r, c[1]+y, c[2]+sin(pi/8+k*pi/4)*r)) for k in range(8)] for r, y in ((r0, y0), (r1, y0), (r1, y1), (r0, y1))]
    for i in range(4): [bm.faces.new((A[i][k], A[i][(k+1) % 8], A[(i+1) % 4][(k+1) % 8], A[(i+1) % 4][k])) for k in range(8)]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); return obj("ring", bm, glow(col, emit, hero) if emit else flat("ring", col, 0, .5, hero=hero), False)
def k06():      # from inside the goal
    start(); sky(clouds=0, s=.7); sun((52, 0, 28), 3.6); cam = camera((0, -8, 3.6), (0, 0, 3.9), 95); quad([(-60, -60), (60, -60), (60, 60), (-60, 60)], "#5B62E8", 0); t = .2
    for y in (6, 14): quad([(-60, y-t), (60, y-t), (60, y+t), (-60, y+t)], "#FFFFFF", .02)
    c = (0, -4.4, 3.72); actor([octring(2.62, 4.4, -.5, .5, "#2B3352", c=c), octring(2.30, 2.62, -.30, .45, "#F7F4EA", c=c), octring(2.10, 2.30, -.18, .30, "#35D0FF", emit=1.2, c=c)])
    a = P("o1", "yell"); a.pose((.2, -.1, 4.15), (-26, -8, 182), legL=(40, 8, 0), legR=(-46, -8, 0), bLL=80, bLR=60, neck=(26, 0, -4)); C = V((.1, 2.5, 2.35)); b = Bomb(3); b.place(aimed(a.root @ C, (.75, .1, 1), 200, .80)); [a.reach(n, C+V((s*1.02, -.25, -.1)), pole=(s, -.2, -.2), maxs=1.5) for n, s in (("L", -1), ("R", 1))]
    q = P("b2", "scream"); q.pose((4.6, 6.5, 3.4), (-30, 0, 200), armL=(150, 10, 0), armR=(120, -10, 0), **RUN(1), neck=(24, 0, 0)); q = P("noobB", "cry"); q.pose((-4.9, 7.5, 3.2), (-26, 0, 160), armL=(130, 10, 0), armR=(150, -10, 0), **RUN(-1), neck=(22, 0, 0)); return cam

def k07():      # the exclusive one
    start(); sky("#FFB37A", "#FF9A5A", "#FFD9A8", clouds=0, s=.9); sun((50, 0, -28), 3.9, "#FFE2BE"); cam = camera((.2, -10.4, 1.9), (0, 0, 4.4), 56, -5); quad([(-80, -60), (80, -60), (80, 80), (-80, 80)], "#6A3FA8", 0)
    a = R6(skin=PEACH, face="bold", shirt="hoodK", pants="black", hair="girl", tint="#D8402A"); a.pose((.75, 0, 3), (4, -5, 192), armL=(-6, 26, 0), bAL=64, legR=(4, -6, 0), legL=(58, 8, 0), bLL=62, neck=(-2, 5, -10))
    grip(a, hammer("kiln", ORANGE), (1.65, 1.15, 3.3), (.30, -.34, .90), (.75, .65, 0), 1.12, hands=(("R", 0),), poles={"R": (.7, -.6, -.5)}); b = Bomb(8); b.place(aimed((1.75, -1.75, .98), (.35, -.2, 1), 160, .75)); return cam

# ---- soft 3D with a sticker outline, squared floor
def k08():      # batter up
    start(False); sky(clouds=0, s=1.15); sun((52, 0, -34), 3.6); grid("#8FE05C"); cam = camera((0, -10.4, 3.3), (.1, 0, 4.45), 64, 4)
    b = Bomb(9); b.place(aimed((-1.5, -3.2, 3.75), (-.42, -.1, 1), 160, 1.02))
    a = P("b3", "bold"); a.pose((1.75, .8, 3.0), (-6, 6, 158), legL=(34, 10, 0), legR=(-30, -10, 0), bLL=34, bLR=20, neck=(0, -6, 18)); grip(a, hammer("tempest", ORANGE), (-1.05, 1.2, 3.3), (-.16, -.35, .92), (1, .5, 0), 1.08, hands=(("R", 0), ("L", -1.2)), poles={"R": (0, 0, -1), "L": (-1, 0, -.5)}); return cam

def k09():      # nobody else is having it
    start(False); sky(clouds=0); sun((44, 0, -34), 3.6); grid("#8FE05C"); cam = camera((0, -9.4, 3.6), (0, 0, 3.55), 54, -3); b = Bomb(9); b.place(aimed((0, -1.5, 1.95), (.75, .2, 1), 200, 1.5))
    a = P("noobO", "snug"); a.pose((-.35, .75, 3.0), (-22, -10, 182), legL=(10, 14, 0), legR=(10, -14, 0), neck=(2, 16, 0)); [a.reach(n, V((s*1.55, -2.55, 2.75)), pole=(s, .2, .3), world=True, maxs=1.6) for n, s in (("L", 1), ("R", -1))]
    for w, x, y, h, f, r in (("b1", -4.9, 6.6, "team", "evil", 150), ("noobB", 5.9, 7.4, "team", "evil", 210), ("b2", 9.9, 9.2, "melon", "yell", 214), ("b3", -8.8, 9, "sucker", "yell", 146)): q = P(w, f); q.pose((x, y, 3.0), (-6, 0, r), **RUN(1 if x < 0 else -1, .5)); raised(q, h, CYAN, s=1.1)
    return cam

def k10():      # sweet tooth
    start(False); sky(clouds=0); sun((46, 0, -34), 3.5); grid("#DDEFFF"); cam = camera((0, -8.2, 2.8), (.1, 0, 4.25), 72, -8); sh = V((-.74, -.42, .36)); S = sh.normalized()
    a = P("santa", "bold"); a.pose((2.45, 1.2, 4.75), (-10, 10, 200), legL=(56, 8, 0), legR=(-28, -8, 0), bLL=74, bLR=62, neck=(2, -4, -12)); swing(a, hammer("sucker", ORANGE), (-1.35, -2.0, 4.0), sh, S.cross(V((.25, -1, -.05))), 1.42, (("R", -.2), ("L", -1.6))); return cam

def gift(M, col="#E0262E", rib="#FFD34A"):
    c, r = flat("gift", col, 0, .45), flat("rib", rib, .2, .35); O = [box((2.1, 2.1, 1.75), M @ Matrix.Translation((0, 0, -.12)), c), box((2.26, 2.26, .46), M @ Matrix.Translation((0, 0, .86)), c), box((.42, 2.16, 1.78), M @ Matrix.Translation((0, 0, -.12)), r), box((2.16, .42, 1.78), M @ Matrix.Translation((0, 0, -.12)), r), box((.46, 2.31, .50), M @ Matrix.Translation((0, 0, .86)), r), box((2.31, .46, .50), M @ Matrix.Translation((0, 0, .86)), r)]
    for s in (-1, 1): bm = sweep(catmull([(0, 0, 1.08), (s*.55, 0, 1.62), (s*1.05, .05, 1.60), (s*.95, .05, 1.20), (0, 0, 1.10)], 7), [.13]*29, 10, 2.6); o = obj("bow", bm, r, True, 60); o.matrix_world = M; O.append(o)
    f = obj("rope", sweep(catmull([(0, 0, 1.0), (.02, 0, 1.6), (.5, -.05, 1.95), (1.15, -.1, 1.95), (1.55, -.1, 2.35)], 8), [.13]*33, 12), flat("rope", "#D9BE8E", 0, .8), True, 60); f.matrix_world = M; mark("fuse", M @ V((1.6, -.1, 2.42))); actor([O[0:2], O[2:6], O[6:], f]); return O
def k11():      # it is the thought that counts
    start(False); sky(clouds=0); sun((44, 0, -32), 3.5); grid("#DDEFFF"); cam = camera((0, -8.4, 5.0), (0, 0, 3.75), 58, 4); a = P("noobO", "evil", hats=("santa",)); a.pose((.1, .4, 3.0), (-10, 0, 180), legL=(14, 6, 0), legR=(-8, -6, 0), neck=(4, 0, 0), head=1.12); M = Matrix.Translation((-.05, -2.45, 2.12)) @ Euler((radians(4), radians(-6), radians(24))).to_matrix().to_4x4() @ Matrix.Diagonal((.94, .94, .94, 1)); gift(M)
    [a.reach(n, V((-.05+s*1.30, -2.0, 2.2)), pole=(s, .2, -.4), world=True, maxs=1.5) for n, s in (("L", 1), ("R", -1))]; return cam

# ---- glossy toys in the snow
def k12a():     # what the hammer sees
    start(False); sky(clouds=0); sun((44, 0, -32), 3.5); snow(seed=3); cam = camera((0, -8.4, 4.2), (0, 0, 4.0), 44); a = P("noobO", "panic"); a.pose((0, 0, 3.1), (6, 0, 180), legL=(10, 6, 0), legR=(-10, -6, 0)); carry(a, (0, 1.4, 2.35), (.9, .1, 1), 200, .8, 5); return cam
def disc(M, r, path):
    def b(m, nt, p):
        N, L = nt.nodes, nt.links; im = N.new("ShaderNodeTexImage"); im.image = img(path); uv = N.new("ShaderNodeUVMap"); uv.uv_map = "UVMap"; L.new(uv.outputs[0], im.inputs[0]); L.new(im.outputs[0], p.inputs["Emission Color"]); p.inputs["Emission Strength"].default_value = .95; p.inputs["Base Color"].default_value = (0, 0, 0, 1); p.inputs["Roughness"].default_value = .08; T.hero_aov(nt, 1)
    bm = bmesh.new(); n = 64; vs = [bm.verts.new((cos(2*pi*k/n)*r, 0, sin(2*pi*k/n)*r)) for k in range(n)]; f = bm.faces.new(vs); uv = bm.loops.layers.uv.new("UVMap"); [setattr(l[uv], "uv", (.5-l.vert.co.x/r/2, .5+l.vert.co.z/r/2)) for l in f.loops]; o = obj("disc", bm, material("mirror", b), False); o.matrix_world = M; return o
def k12():      # found you
    start(False); sky(clouds=0); sun((46, 0, -30), 3.2); snow(seed=5, amp=.5); cam = camera((0, -9.6, 2.8), (0, 0, 3.0), 58, 0); [tree(x, y, h, -.4, i) for i, (x, y, h) in enumerate(((-13, 26, 7), (-9, 30, 8), (-17, 24, 6), (9, 30, 8), (13, 27, 6.5), (17, 25, 7), (4, 34, 6), (-4, 36, 6.5)))]
    a = solidman("#1667E8", .16); [a.headO.append((o, Matrix.Translation((0, 0, .06)))) for o in R.hatparts("santa", side=1)]; a.pose((2.3, 1.45, 2.8), (-14, 8, 214), legL=(66, 10, 0), legR=(-30, -10, 0), bLL=66, bLR=58, neck=(8, 0, -16)); h = hammer("team", ORANGE); M = swing(a, h, (-1.75, -1.9, 3.0), (-.88, -.34, .04), (.06, -1, .02), 1.36, (("R", -.1), ("L", -1.5)), {"R": (0, 0, -1), "L": (.4, 0, -1)}); repaint(a)
    y = M.to_3x3().col[1].normalized(); c = M @ V((0, 1.62, 2.800)); z = V((0, 0, 1)); z = (z-y*z.dot(y)).normalized(); d = disc(Matrix.Translation(c) @ Matrix((y.cross(z), y, z)).transposed().to_4x4(), .64*1.36, os.path.join(os.environ["R6_WORK"], "mirror.png")); actor([d]); return cam

def k13():      # do you want to build a bomb
    start(False); sky(clouds=0); sun((46, 0, -30), 3.2); snow(seed=8, amp=.4); cam = camera((0, -11.2, 3.3), (0, 0, 4.2), 57, 0); [tree(x, y, h, -.4, i) for i, (x, y, h) in enumerate(((-13, 26, 8), (-8.5, 30, 8), (-17, 24, 7), (9, 30, 8), (13, 27, 7.5), (17, 25, 7), (3, 34, 7)))]
    w = flat("snowball", "#F6FAFF", 0, .8); c = V((-1.25, -.9, 0)); actor([ball(c+V((0, 0, 1.15)), 1.5, w, 5, (1, 1, .92)), ball(c+V((0, 0, 3.0)), 1.08, w, 5, (1, 1, .92)), ball(c+V((0, -1.06, 3.2)), .11, flat("coal", "#1D1B22", 0, .5)), ball(c+V((0, -1.07, 2.8)), .11, flat("coal", "#1D1B22", 0, .5))])
    b = Bomb(9); b.place(aimed(c+V((0, 0, 4.62)), (.12, 0, 1), 90, .84)); hc = c+V((0, 0, 4.62)); actor([cone(hc+V((.02, -1.0, -.02)), hc+V((-.25, -2.1, -.08)), .19, flat("carrot", "#FF8A1F", 0, .5))]); wh = flat("eye", "#FFFFFF", 0, .4); bk = flat("coal", "#1D1B22", 0, .5)
    for s in (-1, 1): actor([ball(hc+V((s*.40, -.93, .33)), .25, wh), ball(hc+V((s*.38, -1.15, .33)), .11, bk)])
    st_ = flat("twig", "#7A4B2C", 0, .8)
    for s in (-1, 1): p0 = c+V((s*.9, -.2, 3.2)); p1 = p0+V((s*1.35, -.3, .95)); actor([cone(p0, p1, .09, st_, 8), cone(p0+(p1-p0)*.62, p0+(p1-p0)*.62+V((s*.10, -.1, .55)), .06, st_, 8), cone(p0+(p1-p0)*.7, p0+(p1-p0)*.7+V((s*.5, -.1, .02)), .05, st_, 8)])
    a = solidman("#EA1C12", .14); [a.headO.append((o, Matrix())) for o in R.hatparts("santa", side=-1)]; a.pose((2.15, .3, 2.9), (0, 5, 200), legL=(0, 6, 0), legR=(0, -6, 0), neck=(0, 0, 6)); a.reach("R", V((-.30, -.55, 3.75)), pole=(0, -.3, -1), world=True, maxs=1.5); limb(a, "armL", (168, 16, 0), 0); repaint(a); return cam

# ---- test dummies on white
def dummy(face="plus"): return P("dummy", face)
def white(): start(False); sky("#F4F2FF", "#F4F2FF", "#FFFFFF", clouds=0, s=.85); T.floor("#E9E8F6", 0, 600, .8); bpy.data.objects["floor"].data.materials[0] = flat("wfloor", "#ECEBF8", 0, .8, hero=0)
def k14():      # high noon
    white(); sun((40, 0, 40), 2.4, soft=6); cam = camera((-.2, -10.2, 2.1), (0, 2, 3.55), 56, -4)
    a = dummy(); a.pose((2.35, -2.3, 3.0), (2, 0, -12), legL=(4, 9, 0), legR=(-4, -9, 0), armR=(0, -8, 0), neck=(0, 0, 186)); grip(a, hammer("team", CYAN), (-2.0, 1.0, 2.45), (-.20, .16, .95), (-.45, -1, 0), .95, hands=(("L", 0),), poles={"L": (-.5, -1, -.4)})
    q = solidman("#EE1C1C"); q.pose((-3.9, 8.2, 3.0), (0, 0, 184), legL=(4, 12, 0), legR=(-4, -12, 0)); b = Bomb(7); C = V((0, .15, 6.65)); b.place(aimed(q.root @ C, (.3, 0, 1), 200, .92)); [q.reach(n, C+V((s*.95, 0, -.6)), pole=(s, -.2, -.2), maxs=1.4) for n, s in (("L", -1), ("R", 1))]; repaint(q); return cam

def k15():      # crash test
    white(); sun((42, 0, -40), 2.4, soft=6); cam = camera((0, -9.0, 2.7), (0, 0, 4.0), 64, 5); d = dummy(); d.pose((0, 0, 3)); E = lambda p, r: Matrix.Translation(V(p)) @ Euler([radians(x) for x in r]).to_matrix().to_4x4()
    d.put("torso", "torso", E((-1.75, -.9, 3.45), (12, -24, 158))); d.put("armL", "arm", E((-2.9, -3.2, 2.35), (50, 60, 20))); d.put("armR", "arm", E((-.35, -3.2, 6.35), (-40, -58, 30))); d.put("legL", "leg", E((-1.0, -3.7, 1.75), (64, -30, 80))); d.put("legR", "leg", E((-3.6, .6, 5.3), (20, 48, 100))); H_ = E((-2.05, -3.3, 5.0), (-14, 24, 196)); [setattr(o, "matrix_world", H_ @ r) for o, r in d.headO]
    q = solidman("#EE1C1C"); q.pose((2.75, 1.9, 4.3), (-8, 10, 132), legL=(-34, 6, 0), legR=(52, -6, 0), bLL=24, bLR=50); swing(q, hammer("team", ORANGE), (.30, -.30, 3.55), (-.62, -.60, -.10), (-1, .75, .05), 1.15, (("R", -.1), ("L", -1.4))); mark("hit", (-.45, .3, 4.5)); repaint(q); return cam

if __name__ == "__main__":
    arg = R.arg
    for n in [a for a in sys.argv[sys.argv.index("--")+1:] if ("k"+a) in globals()]: globals()["k"+n](); render3("k"+n, arg("--spp", 24), arg("--pct", 100), (1080, 1080) if n == "12a" else (1920, 1080))
