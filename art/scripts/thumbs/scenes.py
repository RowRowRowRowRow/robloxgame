"""The Bomb Rush ad thumbnails: 01-10 (add --casual for the everyday cast) and 11-20. The camera looks along +Y, so +X is picture-right; an avatar turned rot z=180 faces the lens.
blender -b --factory-startup -P scenes.py -- 01 05 [--pct 33 --spp 12]"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from thumblib import *
TURN = Matrix.Rotation(radians(90), 4, "Z")      # blue half ahead of the camera
CASUAL = "--casual" in sys.argv                # the everyday player instead of the armoured one, in 03 05 07 08 10
WHO = dict(kit="casual") if CASUAL else {}
EV = lambda look: dict(kit="casual", look=look)
FOE = lambda look: EV(look) if CASUAL else {}
LIGHT, TAN, BROWN, DEEP = "#F7C7A0", "#E0A070", "#9A6038", "#6B3F28"

def pov_arm(hand, elbow, team=ORANGE, sk=LIGHT, shaft=None):
    """A first-person arm: bare fist at `hand`, hoodie sleeve running back to `elbow`."""
    h, e = V(hand), V(elbow); R = basis(h-e, V((0, 0, 1))).to_4x4(); L = (h-e).length
    for size, bev, z, m in (((.78, .74, .82), .2, 0, flat("cl", sk, 0, .42, .15)), ((.96, .92, L), .22, -.45-L/2, flat("cl", team, 0, .62, .08)), ((1.02, .98, .22), .08, -.50, flat("cl", "#D9480F" if team == ORANGE else "#1184D0", 0, .62, .08)), ((1.0, .96, .10), .03, -.86, flat("cl", WHITE, 0, .4, .3))):
        o = obj("arm", rbox(size, bev), m, angle=60); o.matrix_world = Matrix.Translation(h) @ R @ Matrix.Translation((0, 0, z))

def ice(center, size):
    """A clear block with bright bevels: tinted glass you can see a face through."""
    def b(m, nt, p):
        N, L = nt.nodes, nt.links; N.remove(p); t = N.new("ShaderNodeBsdfTransparent"); t.inputs[0].default_value = lin("#BFEAFF"); g = N.new("ShaderNodeBsdfGlossy"); g.inputs["Roughness"].default_value = .08; g.inputs[0].default_value = lin("#EAFBFF")
        e = N.new("ShaderNodeEmission"); e.inputs[0].default_value = lin("#7FD8FF"); e.inputs[1].default_value = .55; ns = N.new("ShaderNodeTexNoise"); ns.inputs["Scale"].default_value = 1.1; ns.inputs["Detail"].default_value = 6; tc = N.new("ShaderNodeTexCoord"); L.new(tc.outputs["Object"], ns.inputs["Vector"])
        rp = N.new("ShaderNodeMapRange"); rp.inputs[1].default_value = .52; rp.inputs[2].default_value = .78; rp.inputs[3].default_value = .10; rp.inputs[4].default_value = .62; L.new(ns.outputs[0], rp.inputs[0]); a = N.new("ShaderNodeMixShader"); L.new(rp.outputs[0], a.inputs[0]); L.new(t.outputs[0], a.inputs[1]); L.new(e.outputs[0], a.inputs[2])
        lw = N.new("ShaderNodeFresnel"); lw.inputs[0].default_value = 1.32; mx = N.new("ShaderNodeMixShader"); L.new(lw.outputs[0], mx.inputs[0]); L.new(a.outputs[0], mx.inputs[1]); L.new(g.outputs[0], mx.inputs[2]); L.new(mx.outputs[0], N["Material Output"].inputs[0]); hero_aov(nt, 1)
    bm = rbox(size, .22, 2)
    for v in bm.verts: v.co += V([noise.noise(v.co*.6+V((q*9, 3, 1)))*.22 for q in (0, 1, 2)])
    o = obj("ice", bm, material("ice", b), False); o.location = center; o.visible_shadow = False
    s = V(size)/2; bm = bmesh.new(); E = [(V((x, y, -s.z)), V((x, y, s.z))) for x in (-s.x, s.x) for y in (-s.y, s.y)]+[(V((x, -s.y, z)), V((x, s.y, z))) for x in (-s.x, s.x) for z in (-s.z, s.z)]+[(V((-s.x, y, z)), V((s.x, y, z))) for y in (-s.y, s.y) for z in (-s.z, s.z)]
    for a, b_ in E:
        pts = [a*.955+(b_-a)*.955*k/6 for k in range(7)]; pts = [p+V([noise.noise(p*.6+V((q*9, 3, 1)))*.22 for q in (0, 1, 2)]) for p in pts]; prev = None
        for p in pts:
            B = basis(b_-a, V((.3, .5, .8))); ring = [bm.verts.new(p+B @ V((cos(j*pi/3)*.07, sin(j*pi/3)*.07, 0))) for j in range(6)]
            if prev: [bm.faces.new((prev[j], prev[(j+1) % 6], ring[(j+1) % 6], ring[j])) for j in range(6)]
            prev = ring
    o = obj("frost", bm, flat("frost", "#F2FCFF", 0, .5, emit=.7), True, 180); o.location = center

def barricade(M, team=ORANGE):
    with bpy.data.libraries.load(os.path.join(ART, "blender", "barricade.blend")) as (src, dst): dst.objects = [n for n in src.objects if n.startswith("BR_Barricade")]
    for o in dst.objects:
        link(o); W = o.matrix_world.copy(); o.parent = None; n = o.data.materials[0].name.split(".")[0]; o.matrix_world = M @ W
        o.data.materials[0] = glow(team, 3, 0) if "Emissive" in n else flat("A", team, 0, .35, hero=0) if "Orange" in n else flat("A", WHITE, 0, .4, hero=0) if "White" in n else flat("A", "#8C9AB8", .8, .3, hero=0) if "Brushed" in n else flat("A", "#46536F" if "Dark" not in n else "#232B45", .4, .4, hero=0)

def head_of(av): return av.world(av.X["neck"] @ V((0, 0, 4.6)))

def trail(tex, path, w, normal, tint="#FFFFFF", s=5): return ribbon(path, w, normal, tex_glow(os.path.join(FX, tex+"_trail.png"), tint, s))
def burst(kind, loc, size, cam, s=6, tint="#FFFFFF", roll=0, cell=(1, 1)):       # cell in the 2x2 atlas, (column, row from the bottom)
    return card(tex_glow(os.path.join(FX, kind+"_fx.png"), tint, s, (cell[0]*.5, cell[1]*.5, cell[0]*.5+.5, cell[1]*.5+.5)), loc, (size, size), cam.location, roll)

def s01():      # first person: the bomb is in YOUR hands and they're coming
    world("#6C8BFF", "#38408F", "#15123A", .9); arena("presses", 3.2, M=Matrix.Translation((0, 28, 0)) @ TURN)
    P = V((-.55, 2.95, 4.42)); B = aimed(P, (-.10, .06, 1), 20, .78); b = bomb(12, heat=2.4, color="#FF5A12"); b.place(B); 
    if CASUAL: pov_arm(P+V((1.16, -.05, -.18)), P+V((2.0, -2.3, -2.3))); pov_arm(P+V((-1.16, -.05, -.18)), P+V((-2.0, -2.3, -2.3)))
    else: cradle(P, 1.02, 1, 34, pitch=-12); cradle(P, 1.02, -1, 34, pitch=-12)
    e = Avatar("blue", "shout", LIGHT, **FOE("spiky")); e.pose((2.9, 8.2, 4.9), (-10, 12, 190), legL=(62, 0, -10), kneeL=85, legR=(-28, 0, 12), kneeR=60, waist=(-8, 0, -8), neck=(12, 0, 8), head=1.36)
    held_at(e, hammer("corebreaker", CYAN), (-.35, 6.6, 7.25), (-.82, -.40, .40), (-.30, -.9, -.30), 1.12, (("R", .8), ("L", -.4)))
    cam = camera((0, -.9, 5.75), (0, 9, 5.1), 70, 2, (1, 8, 6), 2.2); rig(cam, (1.8, 9, 6), 9, 1100, 2000, 2000, CYAN, "#FFFFFF"); lamp((-1, -2.5, 9), (0, 3, 3.5), 420, 3, "#FFE9CF"); lamp((-5, 5, 5), (0, 3, 3.5), 380, 2, ORANGE); lamp((5, 5, 5), (0, 3, 3.5), 380, 2, CYAN)
    sp = B @ V((.59, 0, 2.68)); point(sp+V((0, -.4, .2)), 90, .2, "#FFC04A"); streaks(sp, 40, .25, 1.6, .014, "#FFD25A", 14, None, 180, 4); lamp((0, 26, 34), (0, 42, 0), 30000, 20, "#CFE2FF")
    where("spark", cam, sp); where("bomb", cam, B @ V((0, 0, 0))); where("enemy head/feet", cam, e.world(e.X["neck"] @ V((0, 0, 4.6))), e.world((0, 0, 0))); where("hammer head", cam, (-.35, 6.6, 7.25))

def s02():      # the dunk
    world("#9BE6FF", "#22A4F2", "#0A3C8A", 1.0); floor("#1668B4", 0, 300, .3)
    goal("blue", Matrix.Translation((.4, 8, -.6)) @ Matrix.Rotation(radians(-90), 4, "Z") @ Matrix.Diagonal((1.45,)*3+(1,)), 3.0)
    a = Avatar("orange", "shout", LIGHT, **WHO); a.pose((.9, 0, 5.3), (-20, -14, 172), legL=(78, 0, -14), kneeL=100, footL=-10, legR=(-24, 0, 16), kneeR=70, footR=-25, waist=(4, 0, -22), neck=(16, 8, 16), head=1.36)
    P = a.root @ V((2.35, 1.35, 5.45)); B = aimed(P, (-.80, -.25, .62), 200, 1.1); b = bomb(12); b.place(B)
    a.reach("R", (1.72, .6, 4.45), (.5, .8, .1), pole=(1, -.6, -.2)); a.reach("L", (-2.55, .9, 4.1), (.1, .9, .3), pole=(-.3, -1, -.3))
    for x, y, r, f, sk in ((-5.9, 3.5, 165, "panic", BROWN), (6.2, 3.0, 198, "gulp", TAN)):
        q = Avatar("blue", f, sk, hero=0, **FOE("puffs" if x < 0 else "beanie")); q.pose((x, y, 2.7), (-14, 0, r), legL=(45, 0, -8), kneeL=60, legR=(-30, 0, 8), kneeR=40, neck=(20, 0, 0), head=1.3); q.reach("L", (-2.3, 1.2, 3.6), (0, .2, 1)); q.reach("R", (2.3, 1.2, 3.6), (0, .2, 1))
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
    a = Avatar("orange", "grin", LIGHT if CASUAL else TAN, **WHO); a.pose((-3.95, .2, 3.35), (-10, 10, -122), legL=(-34, 0, -8), kneeL=48, legR=(52, 0, 10), kneeR=74, waist=(-6, 0, -18), neck=(4, 0, -22), head=1.42)
    b = Avatar("blue", "shout", TAN if CASUAL else LIGHT, **FOE("spiky")); b.pose((3.95, .2, 3.35), (-10, -10, 122), legR=(-34, 0, 8), kneeR=48, legL=(52, 0, -10), kneeL=74, waist=(-6, 0, 18), neck=(4, 0, 22), head=1.42)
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
    a = Avatar("orange", "smug", LIGHT if CASUAL else TAN, **WHO); a.pose((.6, 0, 2.66), (3, 0, 184), legL=(26, 0, -3), kneeL=8, legR=(-20, 0, 3), kneeR=28, footR=-12, waist=(0, 0, -8), neck=(0, 5, 6), head=1.28)
    held(a, hammer("victorylap", ORANGE), (1.05, 1.0, 3.55), (.95, -.62, .72), (.75, .5, -.4), 1.12, (("R", -.9),)); a.reach("L", (-1.75, .35, 2.2), (.2, 1, .1), pole=(-1, -.6, 0))
    for x, y, z, r, f, t, sc in ((5.3, 7, 6.9, (-8, -30, 186), "dizzy", "blue", 1.1),):
        q = Avatar(t, f, LIGHT, hero=0, **FOE("spiky")); q.pose((x, y, z), r, sc, legL=(50, 0, -30), kneeL=30, legR=(-20, 0, 35), kneeR=50, armL=(-10, 75, 0), armR=(-10, -75, 0), elbowL=20, elbowR=25, head=1.4)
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
    a = Avatar("orange", "shout", LIGHT, **WHO); a.pose((2.6, 1.0, 7.0), (-26, 12, 172), legL=(66, 0, -14), kneeL=92, legR=(-14, 0, 18), kneeR=78, waist=(-10, 0, 12), neck=(24, 0, -14), head=1.45)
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

def s11():      # goal!
    world("#FF8AD0", "#C73BD8", "#4A1690", 1.0); cam = camera((0, -13, 3.4), (0, 0, 4.75), 50, -2, (0, -1, 5), 6)
    a = Avatar("orange", "cheer", BROWN, **EV("puffs")); a.pose((.2, -1.2, 2.9), (0, 4, 178), legL=(55, 0, -16), kneeL=85, legR=(-10, 0, 14), kneeR=50, waist=(0, 0, 4), neck=(6, 0, -4), head=1.42)
    H = V((-2.45, -1.6, 6.85)); held_at(a, hammer("victorylap", ORANGE), H, (-.30, -.10, 1), (-.75, -.7, .1), 1.08, (("R", 1.25),)); a.reach("L", (-2.15, .55, 5.25), (0, .2, 1), pole=(-1, -.2, -.3))
    for x, y, r, f, sk, lk in ((-4.9, 2.4, 168, "cheer", LIGHT, "swept"), (4.7, 2.0, 194, "cheer", TAN, "curly")):
        q = Avatar("orange", f, sk, **EV(lk)); q.pose((x, y, 2.75), (0, 0, r), legL=(20, 0, -8), kneeL=30, legR=(-14, 0, 8), kneeR=20, neck=(6, 0, 0), head=1.38); q.reach("L", (-1.95, .5, 5.2), (0, .2, 1), pole=(-1, -.2, -.3)); q.reach("R", (1.95, .5, 5.2), (0, .2, 1), pole=(1, -.2, -.3)); where(lk, cam, head_of(q))
    rig(cam, (0, 0, 4.5), 11, 1300, 2300, 2300, "#FFE08A", "#8FE8FF", 420); burst("victorylap", (0, 9, 6), 34, cam, 1.5, "#FFE9FF", cell=(1, 1)); confetti((0, 0, 6), 150, (22, 9, 13), .36, (ORANGE, GOLD, WHITE, CYAN, "#B7FF43")); where("hero", cam, head_of(a)); where("hammer", cam, H)

def s12():      # one against four
    world("#6C8BFF", "#38408F", "#15123A", 1.0); arena("presses", 3.2, M=Matrix.Translation((0, 30, 0)) @ TURN); cam = camera((.4, -10.2, 4.3), (.6, 4, 4.35), 58, 0, (0, 2, 4), 2.6)
    a = Avatar("orange", "shout", LIGHT, **EV("tail")); a.pose((-1.95, -3.0, 2.62), (0, 0, -14), legL=(16, 0, -10), kneeL=10, legR=(-12, 0, 12), kneeR=6, waist=(0, 0, -8), neck=(-3, 0, -6), head=1.3); H = V((.50, -2.0, 6.45)); held_at(a, hammer("corebreaker", ORANGE), H, (.27, -.05, 1), (.80, .60, 0), .86, (("R", .1),)); a.reach("L", (-1.95, .25, 2.1), (.2, 1, 0), pole=(-1, -.5, 0))
    for x, y, r, f, k, sk, z in ((1.7, 10.5, 178, "grin", "team", BROWN, 2.7), (5.2, 13.5, 184, "shout", "team", LIGHT, 2.7), (6.3, 8.0, 194, "grin", "tempest", TAN, 2.7), (10.9, 11.5, 202, "shout", "team", BROWN, 2.7)):
        q = Avatar("blue", f, sk); q.pose((x, y, z), (-6, 0, r), 1.12, legL=(26, 0, -8), kneeL=30, legR=(-20, 0, 8), kneeR=22, neck=(6, 0, 0), head=1.36); held(q, hammer(k, CYAN), (1.15, .8, 4.2), (.50, -.25, 1), (.1, 1, .2), 1.0, (("R", -.3), ("L", -1.4))); where(f, cam, head_of(q))
    rig(cam, (0, 2, 4), 11, 700, 1500, 1500, CYAN, ORANGE); lamp((-3, -8, 9), (-2, -3, 4), 900, 3, "#FFE9CF"); lamp((3, -2, 10), (3, 8, 4), 3600, 5, "#E6F0FF"); lamp((0, 40, 34), (0, 50, 0), 60000, 30, "#BFD8FF"); lamp((0, 20, 5), (0, 60, 20), 45000, 20, "#6FA8FF"); where("hero/hammer", cam, head_of(a), H)

def s13():      # loose bomb
    world("#E6FF7A", "#9BE22E", "#2F9A3A", 1.0); cam = camera((0, -13, 4.6), (0, 0, 4.75), 50, 0, (0, -1, 5), 6); P = V((0, -1.6, 4.55)); b = bomb(12); b.place(aimed(P, (.55, -.12, 1), 200, 1.02))
    for sx, tm, f, sk, lk in ((-1, "orange", "shout", LIGHT, "swept"), (1, "blue", "grin", LIGHT, "tail")):
        q = Avatar(tm, f, sk, **EV(lk)); q.pose((sx*4.15, .2, 3.75), (-20, sx*-20, 180-sx*24), 1.12, legL=(40 if sx < 0 else -30, 0, -14), kneeL=70, legR=(-30 if sx < 0 else 40, 0, 14), kneeR=70, waist=(-4, 0, 0), neck=(16, 0, sx*4), head=1.42, armR=(-50, -40, 0), armL=(-50, 40, 0), elbowL=30, elbowR=30)
        q.reach("L" if sx < 0 else "R", P+V((sx*1.55, -.15, .15)), (0, -1, .2), pole=(0, -1, -.4), world=True); where(lk, cam, head_of(q))
    rig(cam, (0, 0, 4.8), 11, 1300, 2300, 2300, "#FFFFFF", "#FFFFFF", 450); streaks(P, 22, 2.2, 6, .05, "#FFFDE0", 7, (0, .2, 1), 38, 4); streaks(P, 22, 2.0, 6, .05, "#FFFDE0", 7, (0, .2, -1), 45, 6); burst("corebreaker", P+V((0, 2.5, 0)), 15, cam, 3, "#FFF6C8", cell=(1, 1)); where("bomb", cam, P)

def s14():      # frozen solid
    world("#7FA8FF", "#3A3FD0", "#16124E", .9); floor("#3E63D8", 0, 300, .12); cam = camera((0, -13, 4.1), (0, 0, 4.05), 48, 2, (0, -1, 4), 6)
    v = Avatar("blue", "panic", LIGHT, **EV("spiky")); v.pose((-3.0, .6, 2.75), (-4, 4, 172), legL=(50, 0, -8), kneeL=70, legR=(-24, 0, 8), kneeR=40, neck=(8, 0, -6), head=1.42); v.reach("L", (-1.75, 1.0, 4.5), (.2, .2, 1), pole=(-1, -.3, -.3)); v.reach("R", (1.75, 1.0, 4.5), (-.2, .2, 1), pole=(1, -.3, -.3)); ice((-3.05, .45, 3.3), (5.7, 3.6, 6.7))
    a = Avatar("orange", "smug", LIGHT, **EV("beanie")); a.pose((2.25, -1.0, 2.62), (0, -3, 188), legL=(10, 0, -8), legR=(-8, 0, 8), waist=(0, 0, 8), neck=(0, 5, 6), head=1.42); H = V((4.35, -1.7, 5.75)); held_at(a, hammer("skipper", ORANGE), H, (.36, -.10, 1), (-.35, -1, 0), 1.08, (("L", 1.2),)); a.reach("R", (1.9, 1.0, 3.5), (1, .3, .2), pole=(1, -.5, -.4))
    rig(cam, (0, 0, 4), 11, 1150, 2200, 2200, "#9FE8FF", "#FF9AD8", 420); point((-2.75, 1.6, 3.4), 420, .8, "#8FE8FF"); fl = tex_glow(os.path.join(FX, "p_flake.png"), "#E8FAFF", 1.7); rnd = random.Random(5)
    for i in range(34): card(fl, (rnd.uniform(-12, 12), rnd.uniform(4, 10), rnd.uniform(0, 11)), (rnd.uniform(.4, 1.3),)*2, cam.location, rnd.random()*90)
    shards((-3.0, -.6, -.7), 26, 2.9, 4.4, .7, (flat("icec", "#CFF3FF", 0, .15, .8, emit=.35, hero=0), flat("icec", "#7FD0FF", 0, .15, .8, emit=.25, hero=0)), cone=(0, 1, .1), spread=75); where("frozen/hero/hammer", cam, head_of(v), head_of(a), H)

def s15():      # look up: you're about to land the slam
    world("#8FA8FF", "#4A5AC8", "#1A1F5A", .9); floor("#2B3F9A", 0, 200, .5); cam = camera((0, -4.6, 13.6), (.1, 2.0, 2.2), 60, 0, (0, 1, 4), 6)
    for r, w, s in ((5.0, .20, 6), (3.6, .07, 3)):
        bm = bmesh.new(); n = 96; A = [[bm.verts.new((q*cos(2*pi*i/n), q*sin(2*pi*i/n), 0)) for i in range(n)] for q in (r-w, r+w)]; [bm.faces.new((A[0][i], A[1][i], A[1][(i+1) % n], A[0][(i+1) % n])) for i in range(n)]; o = obj("ring", bm, glow(RED, s, 0)); o.location = (-.7, 1.2, .05)
    bm = bmesh.new(); bmesh.ops.create_circle(bm, cap_ends=True, segments=96, radius=4.8); o = obj("disc", bm, flat("disc", "#B3202A", 0, .6, emit=.25, hero=0)); o.location = (-.7, 1.2, .03)
    for i in range(9): o = obj("seam", rbox((.10, 60, .02), .005), flat("seam", "#1D2C74", 0, .6, hero=0)); o.location = (-20+i*5, 0, .015); o = obj("seam", rbox((60, .10, .02), .005), flat("seam", "#1D2C74", 0, .6, hero=0)); o.location = (0, -20+i*5, .015)
    a = Avatar("orange", "panic", LIGHT, **EV("curly")); a.pose((-1.0, 1.6, 2.6), (24, 0, 178), legL=(18, 0, -10), kneeL=20, legR=(-16, 0, 12), kneeR=20, waist=(8, 0, 0), neck=(34, 0, 4), head=1.6); B = aimed(a.world((.35, 2.0, 2.7)), (-.55, -.5, .5), 200, .92); b = bomb(12); b.place(B); a.reach("L", (-1.0, 1.6, 2.6), (.3, .5, 1)); a.reach("R", (1.65, 1.6, 2.6), (-.3, .5, 1))
    H = V((2.35, 1.7, 6.6)); z = V((-.40, .80, -.42)).normalized(); y = V((-.75, -.1, -.8)); y = (y-z*y.dot(z)).normalized(); R = Matrix((y.cross(z), y, z)).transposed(); k = 1.0; h = hammer("kiln", CYAN); M = Matrix.Translation(H-(R @ V((0, .2, 3.6)))*k) @ R.to_4x4() @ Matrix.Diagonal((k,)*3+(1,)); h.place(M)
    for hz, off in ((1.45, V((2.0, -2.2, .9))), (.35, V((1.7, -2.4, 1.2)))): g = M @ V((0, 0, hz)); pov_arm(g, g+off, CYAN, TAN)
    rig(cam, (0, 1, 4), 11, 1200, 1500, 1500, "#8FB4FF", "#FFFFFF", 450); where("victim", cam, head_of(a)); where("bomb", cam, B @ V((0, 0, 0))); where("hammer/grip", cam, H, M @ V((0, 0, 1.45)), M @ V((0, 0, .35)))

def s16():      # hot dog hammer
    world("#B8FFF0", "#2FD8C4", "#0C7E9A", 1.0); H = V((-2.0, -1.4, 4.95)); cam = camera((0, -11.4, 4.3), (0, 0, 4.35), 46, -3, (0, -1, 4.5), 5)
    a = Avatar("orange", "grin", TAN, **EV("curly")); a.pose((2.15, 0, 1.75), (0, -4, 200), 1.28, waist=(0, 0, 10), neck=(0, 5, -2), head=1.3); held_at(a, hammer("hotdog", CYAN), H, (-.42, -.10, 1), (.90, -.62, .30), 1.62, (("R", 1.1),)); a.reach("L", (-1.75, .95, 3.0), (.3, .3, 1), pole=(-1, -.3, -.5))
    rig(cam, (0, -1, 4), 9, 1100, 1900, 1900, "#FFFFFF", "#FFD27A", 450); where("hammer/head", cam, H, head_of(a))

def s17():      # that's a big bomb
    world("#FFF2EA", "#C9B8D8", "#5A4A78", .9); backdrop(12, (("#FF8A5A", "#D4203E"), ("#FF8A5A", "#D4203E")), 0, 1.0); cam = camera((.1, -15.4, 3.7), (-.2, 0, 5.5), 50, 0, (0, -1, 5), 7); P = V((.65, .2, 7.35)); b = bomb(12, heat=2.4); B = aimed(P, (-.92, -.15, .30), 200, 1.72); b.place(B)
    a = Avatar("blue", "gulp", LIGHT, **EV("beanie")); a.pose((0, -.6, 2.0), (6, 0, 180), 1.12, legL=(38, 0, -22), kneeL=62, footL=20, legR=(38, 0, 22), kneeR=62, footR=20, waist=(-6, 0, 0), neck=(-4, 0, 0), head=1.5); a.reach("L", (-1.75, .3, 5.0), (0, 1, .1), pole=(-1, .1, 0)); a.reach("R", (1.75, .3, 5.0), (0, 1, .1), pole=(1, .1, 0))
    rig(cam, (0, 0, 5), 12, 1400, 2400, 2400, "#FFD08A", "#FFFFFF", 500); sp = B @ V((.59, 0, 2.68)); streaks(sp, 44, .5, 3.6, .035, "#FFE27A", 12, None, 180, 4); where("head", cam, head_of(a)); where("bomb/spark", cam, P, sp); shards((0, .5, .2), 16, 2.2, 5.5, .4, (flat("rock", "#B02028", 0, .7, hero=0), flat("rock", "#FF8A6A", 0, .7, hero=0)), cone=(0, 0, 1), spread=85)

def s18():      # food fight
    world("#FFF6E0", "#D8C8C0", "#6A5870", .9); backdrop(12, (("#FFD84A", "#FF8A1E"), ("#FFD84A", "#FF8A1E")), 0, 1.0); cam = camera((0, -13.2, 2.9), (0, 0, 4.95), 52, 0, (0, -1, 5), 7)
    for x, y, r, f, sk, lk, k, H, sh, fc, hd, sc in ((-.1, -2.2, 178, "grin", LIGHT, "tail", "piepress", (1.75, -2.7, 7.05), (.34, -.1, 1), (.95, -.35, 0), "L", 1.05), (-3.75, .2, 172, "shout", TAN, "spiky", "melon", (-5.75, -.5, 7.1), (-.40, -.1, 1), (-.95, -.35, 0), "R", 1.12), (3.85, .2, 188, "cheer", BROWN, "puffs", "sucker", (5.75, -.5, 6.9), (.40, -.1, 1), (.95, -.30, 0), "L", 1.12)):
        a = Avatar("blue", f, sk, **EV(lk)); a.pose((x, y, 2.62), (0, 0, r), legL=(8, 0, -10), legR=(-6, 0, 10), waist=(0, 0, 6 if hd == "R" else -6), head=1.46); held_at(a, hammer(k, CYAN), H, sh, fc, sc, ((hd, 1.1),)); o = "L" if hd == "R" else "R"; q = -1 if o == "L" else 1; a.reach(o, (q*1.85, .35, 2.25), (0, 1, .1), pole=(q, -.6, 0)); where(lk, cam, head_of(a), H)
    rig(cam, (0, 0, 4.6), 12, 1350, 2300, 2300, "#FFFFFF", "#FFFFFF", 480)

def s19():      # shh
    world("#5AA0FF", "#2B4FD8", "#0F1A6E", .8); floor("#2440B8", 0, 300, .35); cam = camera((0, -12, 3.6), (0, 0, 3.95), 50, 0, (0, -1, 3.5), 4); barricade(Matrix.Translation((0, 1.6, 0)) @ Matrix.Diagonal((.50, .8, .43, 1)))
    a = Avatar("orange", "sneak", LIGHT, **EV("tail")); a.pose((.1, -1.1, 1.75), (8, 0, 180), 1.12, legL=(78, 0, -14), kneeL=112, footL=12, legR=(78, 0, 14), kneeR=112, footR=12, waist=(-10, 0, 0), neck=(4, 0, 0), head=1.5); b = bomb(12); b.place(aimed(a.world((.55, 1.75, 2.75)), (-.55, -.3, .8), 200, .86)); a.reach("L", (-.75, 1.4, 2.6), (.3, .5, 1)); a.reach("R", (1.75, 1.4, 2.6), (-.3, .5, 1))
    for x, r, f, k, sk in ((-4.0, 156, "grin", "team", BROWN), (4.2, 206, "shout", "team", LIGHT)):
        q = Avatar("blue", f, sk); q.pose((x, 4.6, 3.55), (-14, 0, r), 1.3, neck=(4, 0, 0), head=1.4); s_ = 1 if x < 0 else -1; held(q, hammer(k, CYAN), (s_*1.75, .7, 4.7), (s_*.70, -.2, 1), (.1, 1, .2), 1.25, (("R", -1.0), ("L", -2.0))); where(f, cam, head_of(q))
    rig(cam, (0, 0, 3.5), 10, 850, 1700, 1700, CYAN, CYAN, 260); lamp((0, -3, 11), (0, 5, 5), 2400, 4, "#CFE2FF"); where("hero", cam, head_of(a))

def s20():      # launch pad
    world("#8FB4FF", "#4A62D0", "#1A1F5A", 1.0); arena("presses", 3.0, hide=("Gantry", "roof", "Lamp"), M=Matrix.Translation((0, 6, 0)) @ TURN); cam = camera((0, -8.4, 30.5), (.2, 3.9, 19.9), 68, -6, (0, 1.5, 21), 3)
    a = Avatar("orange", "cheer", BROWN, **EV("puffs")); a.pose((.6, 1.2, 21.6), (26, 6, 176), legL=(40, 0, -20), kneeL=70, legR=(-10, 0, 18), kneeR=60, waist=(4, 0, 0), neck=(16, 0, 0), head=1.45); B = aimed(a.world((2.25, 1.1, 4.7)), (.55, -.35, .75), 200, 1.0); b = bomb(12); b.place(B); a.reach("R", (1.75, .5, 3.7), (.4, .9, .2), pole=(1, -.5, -.2)); a.reach("L", (-2.6, .8, 4.6), (0, .8, .4), pole=(-.4, -1, -.3))
    G = V((.4, 7.6, 0))
    for i, (r, s) in enumerate(((3.6, 7), (2.6, 5), (1.6, 5))): bm = bmesh.new(); n = 72; A = [[bm.verts.new((q*cos(2*pi*j/n), q*sin(2*pi*j/n), 0)) for j in range(n)] for q in (r-.22, r+.22)]; [bm.faces.new((A[0][j], A[1][j], A[1][(j+1) % n], A[0][(j+1) % n])) for j in range(n)]; o = obj("pad", bm, glow("#B7FF43", s, 0)); o.location = G+V((0, 0, .3+i*.25))
    d = a.world((0, 0, .6))-G
    for i in range(16): t_ = 2*pi*i/16; c = G+V((cos(t_), sin(t_), 0))*2.4; o = ribbon([c+d*(k/12)*(.30+.5*((i*7) % 5)/5)+V((0, 0, 1)) for k in range(13)], .34, (0, -1, .4), glow("#D8FF8A", 3, 0))
    for x, y, r, f, lk in ((-8, 11, 200, "gulp", "team"), (9, 9, 150, "shout", "team"), (-5, 18, 180, "shout", "team"), (8, 19, 170, "gulp", "team")): q = Avatar("blue", f, TAN, hero=0); q.pose((x, y, 2.7), (22, 0, r), 1.15, neck=(38, 0, 0), head=1.4); held(q, hammer(lk, CYAN, 0), (1.0, .7, 4.2), (.6, -.2, 1), (.1, 1, .2), 1.2)
    rig(cam, (0, 1.5, 21), 10, 900, 2000, 2000, "#FFFFFF", "#D8FF8A"); lamp((0, 4, 44), (0, 10, 0), 42000, 26, "#E0EAFF"); where("hero", cam, head_of(a)); where("bomb", cam, B @ V((0, 0, 0))); point(cam.location+V((0, 1.5, -1)), 200, 1.0, "#FFF1DE"); where("pad", cam, G)

def args(): a = sys.argv[sys.argv.index("--")+1:]; g = lambda k, d: type(d)(a[a.index(k)+1]) if k in a else d; return [x for x in a if x.isdigit() and len(x) == 2 and a[a.index(x)-1] not in ("--pct", "--spp")], g("--pct", 100), g("--spp", 72), "--save" in a
if __name__ == "__main__":
    ids, pct, spp, sv = args()
    for i in ids:
        reset(); globals()["s"+i]()
        if sv: os.makedirs(os.path.join(OUT, "blend"), exist_ok=True); bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "blend", f"thumb_{i}.blend"), compress=True)
        render("t"+i+("b" if CASUAL else ""), spp, pct)
