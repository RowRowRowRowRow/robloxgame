"""The ten Bomb Rush ad thumbnails. The camera looks along +Y, so +X is picture-right; an avatar turned rot z=180 faces the lens.
blender -b --factory-startup -P scenes.py -- 01 05 [--pct 33 --spp 12]"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from thumblib import *
TURN = Matrix.Rotation(radians(90), 4, "Z")      # blue half ahead of the camera
CASUAL = "--casual" in sys.argv                # the everyday player instead of the armoured one, in 03 05 07 08 10
WHO = dict(kit="casual") if CASUAL else {}
LIGHT, TAN, BROWN, DEEP = "#F7C7A0", "#E0A070", "#9A6038", "#6B3F28"

def trail(tex, path, w, normal, tint="#FFFFFF", s=5): return ribbon(path, w, normal, tex_glow(os.path.join(FX, tex+"_trail.png"), tint, s))
def burst(kind, loc, size, cam, s=6, tint="#FFFFFF", roll=0, cell=(1, 1)):       # cell in the 2x2 atlas, (column, row from the bottom)
    return card(tex_glow(os.path.join(FX, kind+"_fx.png"), tint, s, (cell[0]*.5, cell[1]*.5, cell[0]*.5+.5, cell[1]*.5+.5)), loc, (size, size), cam.location, roll)

def s01():      # first person: the bomb is in YOUR hands and they're coming
    world("#6C8BFF", "#38408F", "#15123A", .9); arena("presses", 3.2, M=Matrix.Translation((0, 28, 0)) @ TURN)
    P = V((-.55, 2.95, 4.42)); B = aimed(P, (-.10, .06, 1), 20, .78); b = bomb(12, heat=2.4, color="#FF5A12"); b.place(B); cradle(P, 1.02, 1, 34, pitch=-12); cradle(P, 1.02, -1, 34, pitch=-12)
    e = Avatar("blue", "shout", LIGHT); e.pose((2.9, 8.2, 4.9), (-10, 12, 190), legL=(62, 0, -10), kneeL=85, legR=(-28, 0, 12), kneeR=60, waist=(-8, 0, -8), neck=(12, 0, 8), head=1.36)
    held_at(e, hammer("corebreaker", CYAN), (-.35, 6.6, 7.25), (-.82, -.40, .40), (-.30, -.9, -.30), 1.12, (("R", .8), ("L", -.4)))
    cam = camera((0, -.9, 5.75), (0, 9, 5.1), 70, 2, (1, 8, 6), 2.2); rig(cam, (1.8, 9, 6), 9, 1100, 2000, 2000, CYAN, "#FFFFFF"); lamp((-1, -2.5, 9), (0, 3, 3.5), 420, 3, "#FFE9CF"); lamp((-5, 5, 5), (0, 3, 3.5), 380, 2, ORANGE); lamp((5, 5, 5), (0, 3, 3.5), 380, 2, CYAN)
    sp = B @ V((.59, 0, 2.68)); point(sp+V((0, -.4, .2)), 90, .2, "#FFC04A"); streaks(sp, 40, .25, 1.6, .014, "#FFD25A", 14, None, 180, 4); lamp((0, 26, 34), (0, 42, 0), 30000, 20, "#CFE2FF")
    where("spark", cam, sp); where("bomb", cam, B @ V((0, 0, 0))); where("enemy head/feet", cam, e.world(e.X["neck"] @ V((0, 0, 4.6))), e.world((0, 0, 0))); where("hammer head", cam, (-.35, 6.6, 7.25))

def s02():      # the dunk
    world("#9BE6FF", "#22A4F2", "#0A3C8A", 1.0); floor("#1668B4", 0, 300, .3)
    goal("blue", Matrix.Translation((.4, 8, -.6)) @ Matrix.Rotation(radians(-90), 4, "Z") @ Matrix.Diagonal((1.45,)*3+(1,)), 3.0)
    a = Avatar("orange", "shout", LIGHT); a.pose((.9, 0, 5.3), (-20, -14, 172), legL=(78, 0, -14), kneeL=100, footL=-10, legR=(-24, 0, 16), kneeR=70, footR=-25, waist=(4, 0, -22), neck=(16, 8, 16), head=1.36)
    P = a.root @ V((2.35, 1.35, 5.45)); B = aimed(P, (-.80, -.25, .62), 200, 1.1); b = bomb(12); b.place(B)
    a.reach("R", (1.72, .6, 4.45), (.5, .8, .1), pole=(1, -.6, -.2)); a.reach("L", (-2.55, .9, 4.1), (.1, .9, .3), pole=(-.3, -1, -.3))
    for x, y, r, f, sk in ((-5.9, 3.5, 165, "panic", BROWN), (6.2, 3.0, 198, "gulp", TAN)):
        q = Avatar("blue", f, sk, hero=0); q.pose((x, y, 2.7), (-14, 0, r), legL=(45, 0, -8), kneeL=60, legR=(-30, 0, 8), kneeR=40, neck=(20, 0, 0), head=1.3); q.reach("L", (-2.3, 1.2, 3.6), (0, .2, 1)); q.reach("R", (2.3, 1.2, 3.6), (0, .2, 1))
    cam = camera((0, -13.8, 3.6), (0, 0, 6.75), 54, -3, (0, 0, 6), 3.5); rig(cam, (0, 0, 6.5), 10, 1250, 2300, 2300, "#FFFFFF", "#FFFFFF"); streaks((0, 9, 9), 60, 6, 22, .06, "#E6FBFF", 5, (0, -.4, 0), 100); point((0, 5, 9), 2500, 1.5, "#8FE8FF")
    confetti((0, 3, 8), 90, (26, 8, 13), .34, (ORANGE, GOLD, WHITE, CYAN)); where("bomb", cam, B @ V((0, 0, 0)), B @ V((.59, 0, 2.68))); where("head", cam, a.world(a.X["neck"] @ V((0, 0, 4.6)))); where("feet", cam, a.world(a.X["footL"] @ V((-.5, 0, 0))), a.world(a.X["footR"] @ V((.5, 0, 0))))

def s03():      # huge Kiln Crown against a tiny carrier
    world("#FFF0A0", "#FFC62E", "#F08A12", 1.0)
    a = Avatar("blue", "grin", TAN); a.pose((3.3, 2.0, 3.0), (2, -6, 200), legL=(30, 0, -14), kneeL=25, legR=(-18, 0, 16), kneeR=20, waist=(0, 0, 26), neck=(-2, 0, -20), head=1.4); H = V((-2.2, .4, 7.95))
    held_at(a, hammer("kiln", CYAN), H, (-.80, -.10, .60), (-.55, -.45, -.72), 1.5, (("R", -.5), ("L", -1.4)))
    c = Avatar("orange", "panic", LIGHT, **WHO); c.pose((-2.15, -3.0, 1.95), (-10, 8, 172), .70, legL=(66, 0, 0), kneeL=80, legR=(-46, 0, 0), kneeR=74, waist=(4, 0, -8), neck=(12, 0, 8), head=1.6)
    b = bomb(12); b.place(aimed(c.root @ V((.30, 1.55, 2.85)), (-.62, -.35, .7), 200, .56)); c.reach("L", (-.95, 1.35, 2.6), (.2, .5, 1)); c.reach("R", (1.3, 1.35, 2.6), (-.2, .5, 1))
    floor("#F59A1E", 0, 300, .6); cam = camera((0, -13.8, 2.9), (0, 0, 4.85), 51, -3, (0, -1, 4), 4.5); rig(cam, (0, 0, 4.5), 12, 1250, 2000, 2000, "#FFFFFF", "#FFFFFF", 400); shards((-1.5, 4, .3), 22, 2, 7, .45, (flat("rock", "#D9641C", 0, .7, hero=0), flat("rock", "#FFF0C8", 0, .7, hero=0)), cone=(0, 0, 1), spread=75)
    where("hammer head", cam, H); where("hitter head/feet", cam, a.world(a.X["neck"] @ V((0, 0, 4.6))), a.world((0, 0, 0))); where("carrier head/feet", cam, c.world(c.X["neck"] @ V((0, 0, 4.6))), c.world((0, 0, 0)))

def s04():      # hammer meets hammer
    world("#8C7BFF", "#4A3AA0", "#140C30", .8); backdrop(12, (("#FF9A2E", "#C2260E"), ("#38C8FF", "#1030B8")), 2.2, .9); C = V((0, -1.2, 7.1))
    a = Avatar("orange", "grin", TAN); a.pose((-3.95, .2, 3.35), (-10, 10, -122), legL=(-34, 0, -8), kneeL=48, legR=(52, 0, 10), kneeR=74, waist=(-6, 0, -18), neck=(4, 0, -22), head=1.42)
    b = Avatar("blue", "shout", LIGHT); b.pose((3.95, .2, 3.35), (-10, -10, 122), legR=(-34, 0, 8), kneeR=48, legL=(52, 0, -10), kneeL=74, waist=(-6, 0, 18), neck=(4, 0, 22), head=1.42)
    held_at(a, hammer("corebreaker", ORANGE), C+V((-2.0, -.2, .1)), (-.06, -.12, 1), (1, 0, -.02), 1.12, (("L", 1.35), ("R", .45))); held_at(b, hammer("prism", CYAN), C+V((2.0, -.2, .1)), (.06, -.12, 1), (-1, 0, -.02), 1.12, (("R", 1.35), ("L", .45)))
    cam = camera((0, -14, 4.6), (0, 0, 5.35), 50, 0, (0, -1, 5), 6); streaks(C, 42, .5, 5.2, .06, "#FFF0B0", 12, (0, .1, 1), 100, 3); streaks(C, 16, .5, 3.4, .05, "#FFE08A", 12, (0, 0, -1), 60, 9); burst("corebreaker", C+V((0, .9, 0)), 9, cam, 5, cell=(1, 1)); point(C+V((0, -1.4, 0)), 500, .4, "#FFE2A0")
    rig(cam, (0, 0, 5), 11, 1100, 2400, 2400, "#FFB060", "#7FE0FF"); shards(C, 22, 1.6, 6, .3, (flat("steel", "#6B7892", .85, .28, hero=0), flat("spark", GOLD, 0, .4, emit=1.5, hero=0)), cone=(0, -.2, 1), spread=110)
    where("clash", cam, C); where("heads", cam, a.world(a.X["neck"] @ V((0, 0, 4.6))), b.world(b.X["neck"] @ V((0, 0, 4.6)))); where("feet", cam, a.world((0, 0, 0)), b.world((0, 0, 0)))

def s05():      # the seal
    world("#FFE3F6", "#8FD4FF", "#3D8BFF", 1.0); H = V((-1.85, -1.0, 4.12))
    a = Avatar("orange", "smug", LIGHT, **WHO); a.pose((1.75, 0, 1.75), (0, -4, 198), 1.3, waist=(0, 0, 10), neck=(0, 6, 0), head=1.3)
    held_at(a, hammer("skipper", CYAN), H, (-.34, -.10, 1), (.42, -1, -.02), 1.3, (("R", 1.35),)); a.reach("L", (-1.75, .95, 3.0), (.3, .3, 1), pole=(-1, -.3, -.5))
    cam = camera((0, -11.2, 4.5), (0, 0, 4.35), 45, 3, (0, -1, 4.5), 5); rig(cam, (0, -1, 4), 9, 1050, 1900, 1900, "#FFFFFF", "#FF9AD8", 450)
    rnd = random.Random(4); fl = tex_glow(os.path.join(FX, "p_flake.png"), "#FFFFFF", 1.7)
    for i in range(38): card(fl, (rnd.uniform(-11, 11), rnd.uniform(3, 9), rnd.uniform(-2, 11)), (rnd.uniform(.4, 1.5),)*2, cam.location, rnd.random()*90)
    where("seal", cam, H, H+V((0, 0, 1.5))); where("head", cam, a.world(a.X["neck"] @ V((0, 0, 4.6))))

def s06():      # doesn't look back
    world("#40306E", "#20174A", "#0C0820", .5); arena("presses", 2.2, M=Matrix.Translation((0, 34, 0)) @ TURN); blast((0, 24, 7.5), 11.5, 3, 34, 1.0); point((0, 12, 9), 9000, 3, "#FF8A2A")
    a = Avatar("orange", "smug", TAN); a.pose((.6, 0, 2.66), (3, 0, 184), legL=(26, 0, -3), kneeL=8, legR=(-20, 0, 3), kneeR=28, footR=-12, waist=(0, 0, -8), neck=(0, 5, 6), head=1.28)
    held(a, hammer("victorylap", ORANGE), (1.05, 1.0, 3.55), (.95, -.62, .72), (.75, .5, -.4), 1.12, (("R", -.9),)); a.reach("L", (-1.75, .35, 2.2), (.2, 1, .1), pole=(-1, -.6, 0))
    for x, y, z, r, f, t, sc in ((5.3, 7, 6.9, (-8, -30, 186), "dizzy", "blue", 1.1),):
        q = Avatar(t, f, LIGHT, hero=0); q.pose((x, y, z), r, sc, legL=(50, 0, -30), kneeL=30, legR=(-20, 0, 35), kneeR=50, armL=(-10, 75, 0), armR=(-10, -75, 0), elbowL=20, elbowR=25, head=1.4)
    lamp((4, -2, 8), (5.6, 7, 6.6), 1900, 3); cam = camera((0, -9.8, 3.0), (0, 0, 4.4), 50, 0, (0, 0, 4), 2.2); rig(cam, (0, 0, 4), 8.5, 1000, 3000, 3000, "#FF8A2A", "#FF6A1A", 260); shards((0, 17, 7), 60, 5, 17, .9, (flat("char", "#2A1A28", .2, .6, hero=0), flat("hot", "#FF7A1A", 0, .5, emit=2.5, hero=0), flat("steel", "#6B7892", .8, .3, hero=0)), cone=(0, -.9, .35), spread=95); streaks((0, 20, 7), 70, 7, 24, .09, "#FFC04A", 12, (0, -1, .2), 100)

def s07():      # everyone wants the bomb
    world("#7FA0FF", "#4654B8", "#1A1746", 1.0); arena("presses", 3.2, M=Matrix.Translation((0, 30, 0)) @ TURN)
    a = Avatar("orange", "panic", LIGHT, **WHO); a.pose((-.7, 0, 2.95), (-16, 8, 176), legL=(74, 0, 0), kneeL=88, footL=10, legR=(-46, 0, 0), kneeR=78, footR=-20, waist=(-2, 0, 14), neck=(16, 0, -10), head=1.36)
    b = bomb(12); b.place(aimed(a.root @ V((.45, 1.85, 3.0)), (-.55, -.25, .85), 190, .96)); a.reach("R", (1.72, 1.45, 2.7), (-.3, .6, 1)); a.reach("L", (-.8, 1.6, 2.6), (.4, .4, 1))
    for x, y, r, f, k, sk, zz, lg in ((-7.0, 6.2, 166, "grin", "team", BROWN, 2.9, 1), (6.2, 5.0, 200, "shout", "tempest", TAN, 3.6, -1), (-3.6, 11, 172, "shout", "prism", LIGHT, 4.6, -1), (3.4, 11.5, 188, "grin", "team", BROWN, 2.9, 1), (10.8, 13, 205, "shout", "team", LIGHT, 2.9, 1)):
        q = Avatar("blue", f, sk, hero=0); q.pose((x, y, zz), (-14, 0, r), legL=(62*lg if lg > 0 else -40, 0, 0), kneeL=72, legR=(-40 if lg > 0 else 62, 0, 0), kneeR=66, waist=(-4, 0, -10), neck=(14, 0, 6), head=1.26); held(q, hammer(k, CYAN, 0), (.8, .5, 4.9), (.55, -.3, 1), (.1, 1, .3), 1.35)
    lamp((-6, -3, 9), (-6, 7, 4), 2600, 4, "#E6F0FF"); lamp((7, -3, 9), (6, 7, 4), 2600, 4, "#E6F0FF"); cam = camera((.4, -9.2, 2.5), (0, 2, 4.95), 62, -4, (-.5, -.5, 4), 2.8); rig(cam, (0, 0, 4), 8.5, 1050, 2000, 2000, CYAN, "#FFFFFF"); lamp((0, 6, 22), (0, 9, 3), 9000, 14, "#DCE8FF"); lamp((0, 40, 34), (0, 50, 0), 60000, 30, "#BFD8FF"); lamp((0, 20, 5), (0, 60, 20), 45000, 20, "#6FA8FF")

def s08():      # the collection
    world("#C48BFF", "#6A34D8", "#26106A", .9)
    a = Avatar("orange", "grin", LIGHT, **WHO); a.pose((0, -5.2, 2.2), (0, 0, 180), neck=(3, 0, 0), head=1.42); a.reach("L", (-1.62, 1.0, 3.2), (1, .2, .2), pole=(-1, -.5, -.4)); a.reach("R", (1.62, 1.0, 3.2), (1, -.2, -.2), pole=(1, -.5, -.4)); cam = camera((0, -16.5, 4.6), (0, 0, 5.35), 50, 0, (0, -3, 5), 7)
    for i, k in enumerate(("prism", "skipper", "kiln", "corebreaker", "victorylap", "tempest", "binary")):
        t = radians(-86+28.7*i); H = V((5.9*sin(t), .15*abs(i-3), 3.55+4.0*cos(t))); d = (H-V((0, 0, 1.6))).normalized(); q = 1.0; side = V((d.z, 0, -d.x))*(1 if i >= 3 else -1); y = (side*.75+V((0, -1, 0))*.66).normalized(); y = (y-d*y.dot(d)).normalized(); R = Matrix((y.cross(d), y, d)).transposed().to_4x4()
        hammer(k, CYAN).place(Matrix.Translation(H-(R @ V((0, .1, 3.6)))*q) @ R @ Matrix.Diagonal((q,)*3+(1,))); where(k, cam, H)
    rig(cam, (0, -2, 5), 13, 1300, 2000, 2000, "#FF7AE0", CYAN, 420); burst("victorylap", (0, 8, 5), 36, cam, 1.5, "#FFD9FF", cell=(1, 1)); where("head", cam, a.world(a.X["neck"] @ V((0, 0, 4.6))))

def s09():      # the slam, seen from the floor
    world("#59B7FF", "#1F55E8", "#0A1A7A", 1.0); H = V((-2.0, -3.2, 5.3)); cam = camera((-.2, -9.5, 1.4), (.3, 0, 6.75), 61, 5, (0, -2, 6.5), 5)
    a = Avatar("orange", "shout", LIGHT); a.pose((2.6, 1.0, 7.0), (-26, 12, 172), legL=(66, 0, -14), kneeL=92, legR=(-14, 0, 18), kneeR=78, waist=(-10, 0, 12), neck=(24, 0, -14), head=1.45)
    held_at(a, hammer("tempest", ORANGE), H, (-.62, -.60, -.18), (-.10, -.62, -.62), 1.3, (("R", -.2), ("L", -1.2)))
    rig(cam, (.5, 0, 6.5), 10, 1250, 2400, 2400, GOLD, "#FFFFFF", 450); S = V((.5, 7, 8))
    for i, p in enumerate(((-13, 7, 15), (13, 7, 14), (-14, 7, 3), (14, 7, 5), (3, 7, 18), (-5, 7, 17))): bolt(S, p, .16, "#FFD23F", 9, i+2, .13)
    burst("tempest", S, 22, cam, 1.6, "#FFF2C0", cell=(1, 1)); shards((0, 6, 2), 26, 3, 9, .55, (flat("deck", "#2A3F8F", 0, .5, hero=0), flat("deck", "#4F7BE8", 0, .5, hero=0)), cone=(0, 0, 1), spread=100)
    where("hammer head", cam, H); where("head/feet", cam, a.world(a.X["neck"] @ V((0, 0, 4.6))), a.world(a.X["footR"] @ V((.5, 0, 0))))

def s10():      # one second left
    world("#7A2E7E", "#3A1250", "#12051C", .8); cam = camera((0, -10, 4.0), (0, 0, 4.0), 42, -3, (.8, -1, 4.2), 4)
    a = Avatar("orange", "gulp", LIGHT, **WHO); a.pose((1.75, 0, 1.55), (0, 4, 204), waist=(0, 0, 4), neck=(-2, 5, 2), head=1.75)
    B = Matrix.Translation((-1.95, -1.2, 3.2)) @ Euler((radians(4), radians(16), radians(20))).to_matrix().to_4x4() @ Matrix.Diagonal((.98,)*3+(1,)); b = bomb(12, heat=2.6, color="#FF3A12"); b.place(B); a.reach("R", (-.72, -.75, 2.2), (-.3, -1, .2), world=True)
    a.reach("L", (2.55, -1.2, 2.2), (0, -.2, 1), world=True); sp = B @ V((.59, 0, 2.68)); rig(cam, (0, 0, 4), 8, 640, 1700, 1700, "#FF4A2A", VIOLET, 230, "#FFD9B0"); point(sp+V((.3, -.5, 0)), 360, .25, "#FFB040"); lamp((-2.2, -3.5, 5.6), (1.7, -.5, 4.4), 330, 1, "#FF9A3A"); streaks(sp, 54, .35, 3.0, .026, "#FFD25A", 14, None, 180, 4)
    where("bomb/spark", cam, B @ V((0, 0, 0)), sp); where("head", cam, a.world(a.X["neck"] @ V((0, 0, 4.6))))

def args(): a = sys.argv[sys.argv.index("--")+1:]; g = lambda k, d: type(d)(a[a.index(k)+1]) if k in a else d; return [x for x in a if x.isdigit() and len(x) == 2 and a[a.index(x)-1] not in ("--pct", "--spp")], g("--pct", 100), g("--spp", 72), "--save" in a
if __name__ == "__main__":
    ids, pct, spp, sv = args()
    for i in ids:
        reset(); globals()["s"+i]()
        if sv: os.makedirs(os.path.join(OUT, "blend"), exist_ok=True); bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "blend", f"thumb_{i}.blend"), compress=True)
        render("t"+i+("b" if CASUAL else ""), spp, pct)
