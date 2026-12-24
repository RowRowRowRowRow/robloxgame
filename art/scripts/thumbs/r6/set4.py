"""The 10 thumbnails of the fourth set. blender -b --factory-startup -t 4 -P set4.py -- 01 05 [--pct 30 --spp 6]
Same conventions as set3.py. Each picture has its own background colour, so the ten don't look like one idea."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from set3 import *
R.HAIR["pal"] = 63690008
WHO["bacon"] = dict(skin="#F4F4F6", shirt="bacon", pants="bacon", hair="pal")

def euler(up, fwd):
    """Rotation for pose(): the body's length runs along `up`, the chest faces `fwd`."""
    z = V(up).normalized(); y = V(fwd); y = (y-z*y.dot(z)).normalized(); return [math.degrees(a) for a in Matrix((y.cross(z), y, z)).transposed().to_euler("XYZ")]
def hide(*O): [setattr(o, "hide_render", True) for o in O]
def ring(c, r0, r1, col, emit=0, z=.03, n=96):
    bm = bmesh.new(); C = [[bm.verts.new((cos(2*pi*k/n)*r, sin(2*pi*k/n)*r, 0)) for k in range(n)] for r in (r0, r1)]; [bm.faces.new((C[0][k], C[1][k], C[1][(k+1) % n], C[0][(k+1) % n])) for k in range(n)]; o = obj("ringf", bm, flat(f"ring{col}", col, 0, .7, hero=0), False); o.location = (*c, z); return o
def day(rot=(44, 0, -36), p=4.0): start(); sky(clouds=0); return sun(rot, p)
def big(col, z=0): return quad([(-90, -60), (90, -60), (90, 120), (-90, 120)], col, z)

def k01():      # nobody blinks
    day((66, 0, -6)); cam = camera((0, -7.2, 3.55), (0, 0, 4.0), 54, -3)
    b = Bomb(6); C = V((.02, -1.0, 2.25)); b.place(aimed(C, (0, .12, 1), 292, .80))
    for who, s, f, h in (("noobO", -1, "grit", "team"), ("b1", 1, "evil", "team")):
        a = P(who, f); a.pose((s*1.50, .30, 2.95), (-20, 0, s*124), legL=(20, 0, 0), legR=(-20, 0, 0), neck=(4, 0, 0)); near, far = ("R", "L") if s < 0 else ("L", "R")
        a.reach(near, C+V((s*.92, -.12, -.10)), pole=(0, -.4, -1), world=True, maxs=1.5); swing(a, hammer(h, ORANGE if s < 0 else CYAN), (s*3.15, .9, 5.35), (s*.42, .12, .90), (s*.9, -.5, -.4), 1.05, ((far, .5),), {far: (s, 0, -.6)})
    return cam

def k02():      # parry
    day((44, 0, -30)); big("#F2A81D"); cam = camera((0, -9.8, 2.3), (.2, 0, 4.35), 62, 5)
    a = P("bacon", "nope"); a.pose((3.25, -.3, 3.0), (2, 0, 142), legL=(10, 10, 0), legR=(-8, -10, 0), neck=(0, 0, 12)); a.reach("R", V((1.55, -.55, 4.0)), pole=(0, 0, -1), world=True, maxs=1.5); limb(a, "armL", (-14, 12, 0), 0)
    q = P("noobB", "yell"); q.pose((-3.4, 3.4, 6.25), (-34, 16, 206), scale=1.25, legL=(-30, 12, 0), legR=(24, -12, 0), bLL=60, bLR=40, neck=(26, 0, -6)); swing(q, hammer("team", CYAN), (-1.35, -1.0, 3.95), (.40, -.80, -.44), (1, .10, .02), 1.8, (("R", .1), ("L", -.8)), {"R": (0, 0, -1), "L": (0, 0, -1)}); mark("hit", (1.15, -.6, 4.15)); return cam

def k03():      # you, from above
    day((26, 0, -40), 3.8); big("#4A48C8"); cam = camera((0, -6.2, 21), (.1, .35, 0), 46, 4); v = (3.05, -.35); t = .22
    for y in (-9, 6.4): quad([(-60, y-t), (60, y-t), (60, y+t), (-60, y+t)], "#FFFFFF", .02)
    ring(v, 0, 3.15, "#C41F2C", z=.04); ring(v, 3.15, 3.65, "#FF3B30", z=.05); ring(v, 1.9, 2.05, "#FF6A5E", z=.06)
    q = P("noobB", "panic"); q.pose((v[0], v[1]+.2, 2.9), (24, 0, 176), scale=1.08, legL=(24, 16, 0), legR=(-6, -16, 0), neck=(48, 0, 0), head=1.15); b = Bomb(4); C = V((v[0]+1.75, v[1]-1.7, 2.3)); b.place(aimed(C, (.6, -.2, 1), 120, .72)); q.reach("L", C+V((-.7, .2, .1)), pole=(0, 0, -1), world=True, maxs=1.4); limb(q, "armR", (96, -72, 0), 30)
    a = P("noobO", "evil"); a.pose((-2.55, -3.55, 6.2), euler((.62, .30, .72), (.74, .08, -.66)), legL=(-44, 14, 0), legR=(26, -14, 0), bLL=60, bLR=74, neck=(10, 0, 0)); swing(a, hammer("kiln", ORANGE), (-2.15, -2.25, 11.4), (-.09, .22, .97), (1, .02, .10), .95, (("L", .2),), {"L": (-.3, -1, 0)}); limb(a, "armR", (-52, -30, 0), 20); return cam

def k04():      # do not sneeze
    day((48, 0, -24)); cam = camera((0, -6.6, 4.35), (0, 0, 4.40), 29.5, -4); a = P("noobO", "cross"); a.pose((0, 0, 3.0), (-3, 0, 180), neck=(3, 0, 0), head=1.0)
    b = Bomb(3); b.place(aimed((.30, -1.62, 3.03), (.0, .02, 1), 20, .54)); [a.reach(n, V((.3+s*.70, -1.5, 2.95)), pole=(s, .2, -.3), world=True, maxs=1.4) for n, s in (("L", 1), ("R", -1))]; return cam

def k05():      # that one
    day((50, 0, -26)); cam = camera((0, -9, 4.5), (0, 0, 4.60), 62, -4); w = flat("rail", "#8A3A36", 0, .7, hero=0)
    box((60, .35, .6), Matrix.Translation((0, 4.4, 2.0)), w, .04)
    for x, k in ((-9.4, "rivet"), (-6.3, "ladle"), (-3.2, "dogbone"), (3.2, "rivet"), (6.3, "stopper"), (9.4, "ladle")): h = hammer(k, ORANGE); h.place(Matrix.Translation((x, 3.7, 1.7)) @ Euler((0, radians(4 if x > 0 else -4), radians(200 if k != "rivet" else 236))).to_matrix().to_4x4() @ Matrix.Diagonal((1.3,)*3+(1,)))
    a = P("bacon", None); a.pose((-.30, -6.35, 1.95), (0, 0, 0)); h = trimmed("skipper", ORANGE, -.2); grip(a, h, (.16, -4.35, 2.28), (-.08, -.04, 1), (.63, -.78, 0), .66, hands=(("R", 1.72),), world=True, poles={"R": (.6, 0, -1)}); hide(a.o["torso"], a.o["armL"], a.o["legL"], a.o["legR"], *[o for o, _ in a.headO]); mark("star", (0, -4.35, 4.85)); return cam

def k06():      # day one, day whatever
    day((44, 0, -34)); big("#8A8FA0"); cam = camera((0, -10.4, 2.9), (0, 0, 4.0), 58, 0)
    a = P("noobO", "sad"); a.pose((-2.25, .2, 2.42), (-8, 0, 170), scale=.80, legL=(3, 4, 0), legR=(-3, -4, 0), neck=(-10, 0, 0)); grip(a, hammer("stopper", ORANGE), (1.62, .9, 1.15), (.16, .05, 1), (.5, 1, 0), .95, hands=(("R", 1.0),), poles={"R": (.6, -.7, -.5)}); limb(a, "armL", (6, 4, 0), 0)
    q = P("noobO", "grin", hats=("crown",)); q.pose((1.55, -1.4, 3.05), (4, -5, 186), scale=1.10, legL=(12, 14, 0), legR=(-6, -14, 0), neck=(-2, 4, 0)); grip(q, hammer("kiln", ORANGE), (-2.02, .55, 1.55), (-.12, -.06, 1), (-.8, .75, 0), .98, hands=(("L", 1.6),), poles={"L": (-1, -.3, -.4)}); q.reach("R", V((1.42, .62, 2.25)), pole=(1, -.2, .3)); mark("burst", (1.6, 2, 4.6)); return cam

def k07():      # bomb bash
    day((40, 0, -28)); big("#D13C8C"); cam = camera((0, -9.0, 4.25), (.05, 0, 4.30), 66, -7); C = V((-.12, -5.45, 3.02)); b = Bomb(8); b.place(aimed(C, (-.50, -.30, 1), 40, .80))
    a = P("bacon", None); a.pose((0, -8.35, 1.75), (-4, 0, 0)); [a.reach(n, C+V((s*.98, -.42, -.22)), pole=(s, 0, -.5), world=True, maxs=1.7) for n, s in (("L", -1), ("R", 1))]; hide(a.o["torso"], a.o["legL"], a.o["legR"], *[o for o, _ in a.headO])
    q = P("noobB", "ouch"); q.pose((.35, -2.9, 3.62), (12, 8, 184), armL=(92, 50, 0), armR=(98, -54, 0), bAL=14, bAR=10, legL=(74, 20, 0), legR=(60, -24, 0), bLL=30, bLR=20, neck=(-12, 0, 4), head=1.3); squash(q, 1.22, 1.0, .90); mark("hit", (.1, -4.1, 4.4)); return cam

def k08():      # off the wall
    day((64, 0, 20)); cam = camera((.5, -9.8, 3.2), (.5, 0, 4.42), 71, 12); X = -3.35
    def wall(y0, y1, z0, z1, col, dx=0): bm = bmesh.new(); bm.faces.new([bm.verts.new((X+dx, y, z)) for y, z in ((y0, z0), (y1, z0), (y1, z1), (y0, z1))]); return obj("wall", bm, flat("wall"+col, col, 0, .7, hero=0), False)
    wall(-40, 90, -30, 40, "#6B46D8"); wall(-40, 90, 8.6, 9.1, "#FFFFFF", .03); wall(-40, 90, -.6, .2, "#FF7138", .03); [wall(y, y+.16, -30, 40, "#4C2FA8", .02) for y in range(-12, 60, 6)]
    up = V((.80, -.30, .42)).normalized(); a = P("o1", "bold"); a.pose((-.45, -1.0, 4.15), euler(up, (.10, -.93, -.12)), scale=1.05, legL=(-6, 10, 0), legR=(66, -10, 0), bLL=0, bLR=92, neck=(10, 0, 16)); C = V((.25, .55, 6.85)); b = Bomb(8); b.place(aimed(a.root @ C, (.2, -.2, 1), 200, .86)); [a.reach(n, C+V((s*.95, -.15, -.35)), pole=(s, -.4, 0), maxs=1.5) for n, s in (("L", -1), ("R", 1))]; mark("kick", a.root @ V((-.8, .1, -.1)))
    q = P("noobB", "yell"); q.pose((2.1, 4.6, .9), (-18, -10, 150), legL=(40, 6, 0), legR=(-34, -6, 0), bLL=50, bLR=50, neck=(16, 0, 0)); swing(q, hammer("team", CYAN), (-1.7, 2.4, 1.0), (-.86, -.46, .06), (-.5, .2, -.9), 1.15, (("R", 0), ("L", -1.3))); mark("smash", (-3.3, 2.2, .9)); return cam

def k09():      # under it
    day((60, 0, -16)); big("#12A8A0"); cam = camera((.1, -9.6, 3.1), (.1, 0, 3.05), 62, -5); t = .2; quad([(-60, 3.6-t), (60, 3.6-t), (60, 3.6+t), (-60, 3.6+t)], "#FFFFFF", .02)
    a = P("noobO", "panic"); a.pose((-.75, -.9, 1.75), euler((-.84, -.16, .50), (.42, -.66, .62)), legL=(26, 8, 0), legR=(48, -8, 0), bLL=96, bLR=104, neck=(-4, 0, -46)); C = V((.0, 1.3, 1.75)); b = Bomb(7); b.place(aimed(a.root @ C, (.7, -.4, .6), 200, .78)); a.reach("L", C+V((-.95, -.1, .10)), pole=(-1, -.2, .2), maxs=1.5); limb(a, "armR", (-48, -34, 0), 0)
    q = P("b1", "yell"); q.pose((3.7, 3.0, 4.35), (-24, 14, 150), legL=(-26, 10, 0), legR=(40, -10, 0), bLL=60, bLR=50, neck=(24, 0, 0)); swing(q, hammer("team", CYAN), (-1.55, -.75, 4.7), (-.88, -.46, .06), (.46, -.88, -.1), 1.35, (("R", -.2), ("L", -1.4)), {"R": (0, 0, -1), "L": (0, 0, -1)}); mark("ham", (-1.55, -.75, 4.75)); mark("knee", a.root @ V((0, 1.2, .6))); return cam

def k10():      # he heard something
    day((50, 0, -20)); cam = camera((0, -9.6, 2.6), (0, 0, 4.35), 56, 3); a = P("bacon", "gulp"); a.pose((-.35, -.9, 2.2), (0, 0, 176), legL=(3, 5, 0), legR=(-3, -5, 0), neck=(0, 0, -10)); carry(a, (0, 1.32, 2.35), (.35, .1, 1), 200, .74, 5)
    q = R6(skin="#241533", face="dark", torso="#241533", legs="#241533"); q.pose((.75, 5.4, 4.7), (-24, -8, 186), scale=2.0, legL=(6, 10, 0), legR=(-6, -10, 0), neck=(14, 0, 4), head=1.25); grip(q, hammer("team", CYAN), (2.25, .5, 1.35), (.10, -.10, 1), (-.35, 1, .1), 1.0, hands=(("R", 1.7),), poles={"R": (1, -.3, -.3)}); limb(q, "armL", (100, 26, 0), 40); mark("head", q.H @ V((0, 0, 0))); return cam

if __name__ == "__main__":
    arg = R.arg
    for n in [a for a in sys.argv[sys.argv.index("--")+1:] if a.isdigit() and ("k"+a) in globals() and int(a) < 11]: globals()["k"+n](); render3("k"+n, arg("--spp", 24), arg("--pct", 100))
