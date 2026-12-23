"""Daylight plates for a supplied avatar picture. Each scene renders in two layers, behind the avatar (bg) and in front of it (fg);
drop_in.py puts a cut-out screenshot between them.
blender -b --factory-startup -P day.py -- 07 [--fg] [--pct 25 --spp 6]     plates d07 / d07f (07 08 10 17)
blender -b --factory-startup -P day.py -- shot run|up|head|stand           our own stand-in player on green, to test with"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from thumblib import *
from cast import ball
FG = "--fg" in sys.argv; TURN = Matrix.Rotation(radians(90), 4, "Z"); LIGHT, TAN, BROWN = "#F7C7A0", "#E0A070", "#9A6038"

def layer(front, fn):
    """Build something and keep it only if it belongs to the layer being rendered."""
    old = set(bpy.data.objects); r = fn()
    if front != FG:
        for o in set(bpy.data.objects)-old:
            if o.type != "LIGHT": o.hide_render = True
    return r

def cloud(loc, s, seed):
    rnd = random.Random(seed); bm = bmesh.new()
    for i in range(9):
        x = (i-4)*.42; q = ball((.62-.10*abs(i-4)+rnd.uniform(-.05, .1))*s, V((x*s, rnd.uniform(-.2, .2)*s, rnd.uniform(0, .28)*s)), 4); me = bpy.data.meshes.new("c"); q.to_mesh(me); q.free(); bm.from_mesh(me); bpy.data.meshes.remove(me)
    for v in bm.verts: v.co.z = max(v.co.z, -.22*s)
    o = obj("cloud", bm, flat("cloud", "#FFFFFF", 0, .9, emit=.45, hero=0), True, 180); o.location = loc; o.visible_shadow = False

def sky(sun=(38, 8, -28), court=True, dist=30):
    world("#0F6BFF", "#6CCBFF", "#CDEFFF", 1.0)
    d = bpy.data.lights.new("Sun", "SUN"); d.energy = 4.2; d.angle = radians(2); d.color = lin("#FFF3D8")[:3]; o = link(bpy.data.objects.new("Sun", d)); o.rotation_euler = [radians(a) for a in sun]
    def back():
        if court: arena("presses", 1.4, hide=("Wall", "Pylon", "Flood", "Trim"), skip_colls=("RectHallReference", "Gantry", "Surround"), M=Matrix.Translation((0, dist, 0)) @ TURN, look_over={"BR_Floor_Orange": ("#FF9A5C", 0, .6), "BR_Floor_Blue": ("#4FB8F0", 0, .6), "BR_DarkStructural": ("#3B4A78", .1, .5), "BR_SteelGrey": ("#7F93BE", .1, .5)})
        floor("#8ADBC0", -2.4, 900, .9)
        for i, (x, y, z, s) in enumerate(((-62, 150, 34, 15), (48, 160, 44, 18), (4, 190, 62, 14), (-120, 190, 56, 20), (118, 190, 30, 17), (-22, 170, 26, 9))): cloud((x, y, z), s, i+3)
    layer(False, back)

def d07():      # the chase: bomb in front of the avatar, hitters behind
    sky(); cam = camera((.4, -9.2, 2.5), (0, 2, 4.95), 62, -4, (-.5, 1, 4), 5)
    def foes():
        for x, y, r, f, k, sk, z, lg in ((-7.0, 6.2, 166, "grin", "team", BROWN, 2.9, 1), (6.2, 5.0, 200, "shout", "tempest", TAN, 3.6, -1), (-3.4, 12, 172, "shout", "prism", LIGHT, 4.4, -1), (3.4, 11.5, 188, "grin", "team", BROWN, 2.9, 1), (10.8, 13, 205, "shout", "team", LIGHT, 2.9, 1)):
            q = Avatar("blue", f, sk); q.pose((x, y, z), (-14, 0, r), legL=(62 if lg > 0 else -40, 0, 0), kneeL=72, legR=(-40 if lg > 0 else 62, 0, 0), kneeR=66, waist=(-4, 0, -10), neck=(14, 0, 6), head=1.26); held(q, hammer(k, CYAN), (.8, .5, 4.9), (.55, -.3, 1), (.1, 1, .3), 1.35)
    layer(False, foes); P = V((-1.05, -2.7, 2.95)); B = aimed(P, (-.60, -.25, .85), 10, .95); layer(True, lambda: bomb(12).place(B)); rig(cam, (0, 0, 4), 9, 420, 700, 700, "#FFFFFF", "#FFFFFF", 160)
    where("bomb", cam, P)

def d08():      # the collection behind the avatar
    sky(court=False); cam = camera((0, -16.5, 4.6), (0, 0, 5.35), 50, 0, (0, -1, 5), 7)
    def fan():
        for i, k in enumerate(("prism", "skipper", "kiln", "corebreaker", "victorylap", "tempest", "binary")):
            t = radians(-86+28.7*i); H = V((5.9*sin(t), .15*abs(i-3), 3.55+4.0*cos(t))); d = (H-V((0, 0, 1.6))).normalized(); side = V((d.z, 0, -d.x))*(1 if i >= 3 else -1); y = (side*.75+V((0, -1, 0))*.66).normalized(); y = (y-d*y.dot(d)).normalized(); R = Matrix((y.cross(d), y, d)).transposed().to_4x4()
            hammer(k, CYAN).place(Matrix.Translation(H-(R @ V((0, .1, 3.6)))) @ R)
    layer(False, fan); layer(True, lambda: confetti((0, -6, 5), 26, (13, 3, 8), .22, (ORANGE, GOLD, WHITE, CYAN), hero=1)); rig(cam, (0, -2, 5), 13, 520, 800, 800, "#FFFFFF", "#FFFFFF", 200)

def d10():      # close-up beside the bomb
    sky(dist=26); cam = camera((0, -10, 4.0), (0, 0, 4.0), 42, -3, (0, -1, 4), 2.6); B = aimed((-2.05, -1.2, 2.95), (.34, -.05, 1), 20, 1.05)
    def front(): bomb(12, heat=2.4, color="#FF4A12").place(B); streaks(B @ V((.59, 0, 2.68)), 46, .3, 2.6, .028, "#FFD25A", 9, None, 180, 4, hero=1)
    layer(True, front); rig(cam, (0, 0, 4), 8, 330, 560, 560, "#FFFFFF", "#FFFFFF", 130, "#FFE9CF"); where("bomb/spark", cam, B @ V((0, 0, 0)), B @ V((.59, 0, 2.68)))

def d17():      # the giant bomb overhead
    sky(); cam = camera((.1, -15.4, 3.3), (-.2, 0, 5.5), 50, 0, (0, -1, 5), 7); P = V((.35, .3, 7.5)); B = aimed(P, (-.92, -.15, .30), 200, 1.72)
    def back(): bomb(12, heat=2.0).place(B); streaks(B @ V((.59, 0, 2.68)), 44, .5, 3.4, .035, "#FFC83A", 9, None, 180, 4, hero=1)
    layer(False, back); rig(cam, (0, 0, 5), 12, 480, 800, 800, "#FFFFFF", "#FFFFFF", 180); where("bomb", cam, P)

def shot(kind):  # what a Studio screenshot on a green part looks like, with our own player
    world("#B8C4D8", "#A8B0C0", "#8890A0", .9); d = bpy.data.lights.new("Sun", "SUN"); d.energy = 2.6; o = link(bpy.data.objects.new("Sun", d)); o.rotation_euler = (radians(35), 0, radians(-25))
    bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=200); o = obj("green", bm, glow("#00FF00", 1.0)); o.rotation_euler = (radians(90), 0, 0); o.location = (0, 14, 0)
    a = Avatar("orange", dict(run="panic", up="gulp", head="gulp", stand="grin")[kind], LIGHT, kit="casual")
    if kind == "run": a.pose((0, 0, 2.95), (-14, 0, 182), legL=(74, 0, 0), kneeL=88, legR=(-46, 0, 0), kneeR=78, waist=(-2, 0, 0), neck=(14, 0, 0), head=1.3); a.reach("L", (-1.05, 1.5, 2.9), (0, .3, 1)); a.reach("R", (1.05, 1.5, 2.9), (0, .3, 1)); camera((.2, -11.5, 2.6), (0, 0, 3.25), 52)
    elif kind == "up": a.pose((0, 0, 2.6), (0, 0, 180), legL=(24, 0, -14), kneeL=30, legR=(24, 0, 14), kneeR=30, head=1.3); a.reach("L", (-1.7, .3, 5.1), (0, 1, .1), pole=(-1, .1, 0)); a.reach("R", (1.7, .3, 5.1), (0, 1, .1), pole=(1, .1, 0)); camera((0, -13, 2.8), (0, 0, 3.3), 52)
    elif kind == "head": a.pose((0, 0, 2.6), (0, 0, 204), neck=(0, 4, 0), head=1.4); camera((0, -9, 4.5), (0, 0, 4.85), 42)
    else: a.pose((0, 0, 2.6), (0, 0, 180), head=1.3); camera((0, -13, 3.2), (0, 0, 3.2), 50)

if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--")+1:]; g = lambda k, d: type(d)(a[a.index(k)+1]) if k in a else d; reset()
    if a[0] == "shot": shot(a[1]); render("shot_"+a[1], g("--spp", 24), g("--pct", 60))
    else: globals()["d"+a[0]](); render("d"+a[0]+("f" if FG else ""), g("--spp", 48), g("--pct", 100), mist=(20, 200))
