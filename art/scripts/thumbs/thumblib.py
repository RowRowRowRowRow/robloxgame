"""Bomb Rush ad thumbnails: scene library. Poses the game's own models (armour kit, v2 hammers, v3 bomb, arena, goal, FX
textures) and renders them in Cycles. 1 unit = 1 stud, Z up, avatars face +Y.
Passes go to an uncompressed multilayer EXR (Combined, Mist, hero AOV) that grade.py finishes."""
import bpy, bmesh, math, os, random, sys
from math import sin, cos, pi, radians
from mathutils import Vector, Matrix, Euler, Quaternion, noise
sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__)); ART = os.path.abspath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(ART, "thumbnails"); FX = os.path.join(ART, "exports", "hammer", "v2", "fx"); IRIS = os.path.join(ART, "exports", "iris")
FONTS = os.environ.get("THUMB_FONTS", "")
ORANGE, CYAN, GOLD, RED, VIOLET, WHITE = "#FF6A2B", "#1FB4FF", "#FFC21F", "#FF2A1F", "#8C5BFF", "#FFF6E8"
V = Vector

def lin(h, a=1.0):
    if not isinstance(h, str): return tuple(h) if len(h) == 4 else (*h, a)
    h = h.lstrip("#"); f = lambda c: ((c+.055)/1.055)**2.4 if c > .04045 else c/12.92
    return (*[f(int(h[i:i+2], 16)/255) for i in (0, 2, 4)], a)

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True); random.seed(7)
    return bpy.context.scene

def link(o): bpy.context.scene.collection.objects.link(o); return o

# ---------------------------------------------------------------- materials
_ONCE = {}
def material(name, build):
    m = bpy.data.materials.get(name)
    if not m: m = bpy.data.materials.new(name); m.use_nodes = True; build(m, m.node_tree, m.node_tree.nodes.get("Principled BSDF"))
    return m

def hero_aov(nt, v):
    a = nt.nodes.new("ShaderNodeOutputAOV"); a.aov_name = "hero"; a.inputs["Value"].default_value = v

def flat(name, col, metal=0, rough=.4, coat=0, emit=0, hero=1, spec=.5, sheen=0):
    def b(m, nt, p):
        p.inputs["Base Color"].default_value = lin(col); p.inputs["Metallic"].default_value = metal; p.inputs["Roughness"].default_value = rough
        p.inputs["Coat Weight"].default_value = coat; p.inputs["Coat Roughness"].default_value = .12; p.inputs["Specular IOR Level"].default_value = spec
        if emit: p.inputs["Emission Color"].default_value = lin(col); p.inputs["Emission Strength"].default_value = emit
        hero_aov(nt, hero)
    return material(f"{name}_{col}_{emit}_{hero}", b)

def glow(col, s=6, hero=0):
    def b(m, nt, p):
        nt.nodes.remove(p); e = nt.nodes.new("ShaderNodeEmission"); e.inputs[0].default_value = lin(col); e.inputs[1].default_value = s
        nt.links.new(e.outputs[0], nt.nodes["Material Output"].inputs[0]); hero_aov(nt, hero)
    return material(f"glow_{col}_{s}_{hero}", b)

CLASS = dict(paint=(0, .34, .55), metal=(.85, .24, .2), soft=(0, .6, 0), ice=(0, .1, .9), leather=(0, .6, .1), rubber=(0, .7, 0), teamcloth=(0, .6, 0))
def vcol(kind, team, hero, emit=0, val=1.12):
    """The hammers' and bomb's baked corner colours, with a proper gloss per material class."""
    def b(m, nt, p):
        a = nt.nodes.new("ShaderNodeVertexColor"); a.layer_name = "Color"
        if kind in CLASS:
            me, ro, co = CLASS[kind]; src = a.outputs[0]
            if kind == "teamcloth":
                mx = nt.nodes.new("ShaderNodeMix"); mx.data_type = "RGBA"; mx.blend_type = "MULTIPLY"; mx.inputs[0].default_value = 1
                nt.links.new(src, mx.inputs[6]); mx.inputs[7].default_value = lin(team); src = mx.outputs[2]
            hs = nt.nodes.new("ShaderNodeHueSaturation"); hs.inputs["Saturation"].default_value = 1.12 if val >= 1 else 1.7; hs.inputs["Value"].default_value = val; hs.inputs["Hue"].default_value = .5 if val >= 1 else .462
            nt.links.new(src, hs.inputs["Color"]); nt.links.new(hs.outputs[0], p.inputs["Base Color"])
            p.inputs["Metallic"].default_value = me; p.inputs["Roughness"].default_value = ro
            p.inputs["Coat Weight"].default_value = co if val >= 1 else .12; p.inputs["Coat Roughness"].default_value = .1; p.inputs["Specular IOR Level"].default_value = .5 if val >= 1 else .25
            if emit: nt.links.new(hs.outputs[0], p.inputs["Emission Color"]); p.inputs["Emission Strength"].default_value = emit
        else:
            nt.nodes.remove(p); e = nt.nodes.new("ShaderNodeEmission"); nt.links.new(e.outputs[0], nt.nodes["Material Output"].inputs[0])
            if kind == "team": e.inputs[0].default_value = lin(team); e.inputs[1].default_value = 5
            else: nt.links.new(a.outputs[0], e.inputs[0]); e.inputs[1].default_value = 3.2
        hero_aov(nt, hero)
    return material(f"v_{kind}_{team}_{hero}_{emit}_{val}", b)

def skin(col, face, hero):
    def b(m, nt, p):
        N, L = nt.nodes, nt.links
        tc = N.new("ShaderNodeTexCoord"); sp = N.new("ShaderNodeSeparateXYZ"); L.new(tc.outputs["Object"], sp.inputs[0])
        cb = N.new("ShaderNodeCombineXYZ")
        for i, (o, lo) in enumerate((("X", -.65), ("Z", -.65))):
            mr = N.new("ShaderNodeMapRange"); mr.clamp = False; mr.inputs[1].default_value = lo; mr.inputs[2].default_value = lo+1.3; L.new(sp.outputs[o], mr.inputs[0]); L.new(mr.outputs[0], cb.inputs[i])
        im = N.new("ShaderNodeTexImage"); im.image = bpy.data.images.load(os.path.join(OUT, "faces", face+".png"), check_existing=True); im.extension = "CLIP"; im.interpolation = "Cubic"
        L.new(cb.outputs[0], im.inputs[0])
        gt = N.new("ShaderNodeMath"); gt.operation = "GREATER_THAN"; gt.inputs[1].default_value = .05; L.new(sp.outputs["Y"], gt.inputs[0])
        mu = N.new("ShaderNodeMath"); mu.operation = "MULTIPLY"; L.new(gt.outputs[0], mu.inputs[0]); L.new(im.outputs[1], mu.inputs[1])
        mx = N.new("ShaderNodeMix"); mx.data_type = "RGBA"; L.new(mu.outputs[0], mx.inputs[0]); mx.inputs[6].default_value = lin(col); L.new(im.outputs[0], mx.inputs[7])
        L.new(mx.outputs[2], p.inputs["Base Color"]); L.new(mx.outputs[2], p.inputs["Emission Color"]); p.inputs["Emission Strength"].default_value = .10
        p.inputs["Roughness"].default_value = .42; p.inputs["Subsurface Weight"].default_value = 0; p.inputs["Coat Weight"].default_value = .15
        hero_aov(nt, hero)
    return material(f"skin_{col}_{face}_{hero}", b)

# ---------------------------------------------------------------- meshes
def obj(name, bm, mat=None, smooth=True, angle=35):
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); o = link(bpy.data.objects.new(name, me))
    if mat: me.materials.append(mat)
    for f in me.polygons: f.use_smooth = smooth
    if smooth and angle < 180:
        me.set_sharp_from_angle(angle=radians(angle))
    return o

def rbox(size, bev, seg=4):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts: v.co = V((v.co.x*size[0], v.co.y*size[1], v.co.z*size[2]))
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bev, segments=seg, profile=.5, affect="EDGES", clamp_overlap=True); return bm

def lathe(profile, n=64):
    bm = bmesh.new(); rings = []
    for r, z in profile: rings.append([bm.verts.new((r*cos(2*pi*i/n), r*sin(2*pi*i/n), z)) for i in range(n)])
    for a, b in zip(rings, rings[1:]):
        for i in range(n): bm.faces.new((a[i], a[(i+1) % n], b[(i+1) % n], b[i]))
    bm.faces.new(rings[0][::-1]); bm.faces.new(rings[-1]); return bm

def basis(d, up):
    """Rotation whose Z is d and whose Y is `up` made square to it."""
    z = d.normalized(); y = (up-z*up.dot(z))
    if y.length < 1e-4: y = V((0, 1, 0)) if abs(z.y) < .9 else V((1, 0, 0)); y = y-z*y.dot(z)
    y.normalize(); x = y.cross(z); return Matrix((x, y, z)).transposed()

# ---------------------------------------------------------------- the player: R15 parts + the game's armour kit
JOINT = dict(hip=(0, 0, 2.3), waist=(0, 0, 2.55), neck=(0, 0, 4.05))
for s, n in ((-1, "L"), (1, "R")):
    JOINT.update({"arm"+n: (s*1.3, 0, 3.72), "fore"+n: (s*1.5, 0, 3.04), "hand"+n: (s*1.5, 0, 2.3), "leg"+n: (s*.5, 0, 2.2), "shin"+n: (s*.5, 0, 1.2), "foot"+n: (s*.5, 0, .3)})
JOINT = {k: V(v) for k, v in JOINT.items()}
GRIP = {n: V((s*1.5, .02, 1.98)) for s, n in ((-1, "L"), (1, "R"))}
HOST = dict(Helmet="neck", Chest="waist", Pack="waist", Torso="waist", Belt="hip")
for n in "LR": HOST.update({"Pad"+n: "arm"+n, "Sleeve"+n: "arm"+n, "Forearm"+n: "fore"+n, "Glove"+n: "hand"+n, "Thigh"+n: "leg"+n, "Shorts"+n: "leg"+n, "Shin"+n: "shin"+n, "Knee"+n: "shin"+n, "Boot"+n: "foot"+n})

def s_shoe(hero, tc): return flat("shoe", "#FFFFFF" if tc is None else "#F4F0EA", 0, .4, .3, hero=hero)
class Avatar:
    def __init__(s, team="orange", face="grin", skin_col="#F2B98A", hero=1, solid=None, hair="#6E3B1E", kit="armor"):
        s.team, s.hero, s.solid = team, hero, solid; tc = ORANGE if team == "orange" else CYAN; s.color = tc
        cloth = "#20242F" if not solid else solid
        M = dict(Team=flat("team", tc, 0, .26, .7, hero=hero), White=flat("white", WHITE, 0, .3, .5, hero=hero), dark=flat("dark", "#1B2030", .35, .38, .25, hero=hero),
                 steel=flat("steel", "#6B7892", .85, .28, hero=hero), rubber=flat("rubber", "#0E1118", 0, .6, hero=hero))
        if solid: M = {k: flat("solid", solid, 0, .3, .5, emit=.18, hero=hero) for k in M}
        s.parts = []                                                            # (joint, object, rest matrix)
        if kit == "casual": s.casual(skin_col, face, hair); return
        with bpy.data.libraries.load(os.path.join(ART, "blender", "characters", "BR_Armor_orange.blend")) as (src, dst):
            dst.objects = [n for n in src.objects if n.startswith("BR_Armor_") and "_Fit_" not in n]
        for o in dst.objects:
            _, _, piece, fin = o.name.split(".")[0].split("_"); link(o); o.data.materials.clear(); o.data.materials.append(M[fin]); o.parent = None
            rest = Matrix.Translation(o.location)
            if piece == "Helmet": rest = Matrix.Translation((0, -.035, 5.31)) @ Matrix.Rotation(radians(7), 4, "X") @ Matrix.Diagonal((1.04, 1.04, 1.04, 1))
            if piece.startswith("Pad") and fin == "dark":                       # rounding thins the shell over it: tuck the under-layer in
                c = sum((v.co for v in o.data.vertices), V())/len(o.data.vertices)
                for v in o.data.vertices: v.co = c+(v.co-c)*.955
            bv = o.modifiers.new("b", "BEVEL"); bv.width = .022; bv.segments = 2; bv.limit_method = "ANGLE"; bv.angle_limit = radians(28); bv.harden_normals = True
            for f in o.data.polygons: f.use_smooth = True
            o.data.set_sharp_from_angle(angle=radians(32)); s.parts.append((HOST[piece], o, rest))
        sk = skin(skin_col, face, hero) if not solid else M["Team"]; cl = flat("cloth", cloth, 0, .7, hero=hero) if not solid else M["Team"]
        def part(j, bm, m, c): s.parts.append((j, obj("P_"+j, bm, m, angle=60), Matrix.Translation(c)))
        part("neck", lathe([(.30, -.6), (.46, -.592), (.535, -.56), (.58, -.50), (.598, -.42), (.6, -.3), (.6, .3), (.598, .42), (.58, .50), (.535, .56), (.46, .592), (.30, .6)]), sk, (0, 0, 4.60))
        part("waist", rbox((1.94, .98, 1.62), .14), cl, (0, 0, 3.22)); part("hip", rbox((1.96, .98, .46), .12), cl, (0, 0, 2.22))
        for q, n in ((-1, "L"), (1, "R")):
            part("arm"+n, rbox((.98, .98, 1.3), .16), cl, (q*1.5, 0, 3.36)); part("fore"+n, rbox((.96, .96, 1.12), .16), cl, (q*1.5, 0, 2.78))
            part("hand"+n, rbox((.95, .95, .5), .14), sk if not solid else M["Team"], (q*1.5, 0, 2.1))
            part("leg"+n, rbox((.98, .96, 1.36), .14), cl, (q*.5, 0, 1.59)); part("shin"+n, rbox((.97, .95, 1.3), .14), cl, (q*.5, 0, .81)); part("foot"+n, rbox((.98, .98, .3), .08), cl, (q*.5, 0, .16))
        s.X = {}; s.root = Matrix(); s.head = 1.0
    def casual(s, skin_col, face, hair):
        """An everyday player, our own design: swept-up messy hair, team-colour hoodie, joggers, trainers."""
        H = s.hero; tc = s.color; hood = flat("hoodie", tc, 0, .62, .08, hero=H); hd = flat("hoodie", "#D9480F" if s.team == "orange" else "#1184D0", 0, .65, hero=H); wh = flat("white", WHITE, 0, .4, .3, hero=H)
        jog = flat("jog", "#2B3768", 0, .7, hero=H); ink = flat("ink", "#171C33", 0, .5, .2, hero=H); sk = skin(skin_col, face, H); hr = flat("hair", hair, 0, .5, .1, hero=H); hl = flat("hair", "#8F5228", 0, .5, .1, hero=H)
        def part(j, bm, m, c, angle=60): s.parts.append((j, obj("C_"+j, bm, m, angle=angle), Matrix.Translation(c)))
        def tube(P, w, t, up, n=10, tip=True):                                  # chunky tapered lock or cord along P
            P = [V(p) for p in P]; Q = []
            for i in range(len(P)-1):
                a, b, c, d = P[max(i-1, 0)], P[i], P[i+1], P[min(i+2, len(P)-1)]
                for k in range(7): u = k/7; Q.append(.5*(2*b+(c-a)*u+(2*a-5*b+4*c-d)*u*u+(3*b-a-3*c+d)*u**3))
            Q.append(P[-1]); bm = bmesh.new(); prev = None; m = len(Q)-1
            for i, q in enumerate(Q):
                f = i/m; k = (.72+.28*sin(min(f/.35, 1)*pi/2))*((1-max(0, (f-.4)/.6)**1.9)**.8 if tip else 1) if f < 1 else (.02 if tip else 1); d = (Q[min(i+1, m)]-Q[max(i-1, 0)]).normalized(); o = (V(up)-d*V(up).dot(d)).normalized(); x = d.cross(o)
                ring = [bm.verts.new(q+x*(w*k*cos(2*pi*j/n))+o*(t*k*(sin(2*pi*j/n) if sin(2*pi*j/n) > 0 else .5*sin(2*pi*j/n)))) for j in range(n)]
                if prev:
                    for j in range(n): bm.faces.new((prev[j], prev[(j+1) % n], ring[(j+1) % n], ring[j]))
                else: bm.faces.new(ring[::-1])
                prev = ring
            bm.faces.new(prev); bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); return bm
        C = (0, 0, 4.60); part("neck", lathe([(.30, -.6), (.46, -.592), (.535, -.56), (.58, -.50), (.598, -.42), (.6, -.3), (.6, .3), (.598, .42), (.58, .50), (.535, .56), (.46, .592), (.30, .6)]), sk, C)
        cap = lathe([(.625, -.3), (.64, -.1), (.65, .2), (.645, .42), (.60, .58), (.48, .68), (.25, .73), (.02, .74)], 48)   # scalp, cut high over the face
        for v in cap.verts:
            r = math.hypot(v.co.x, v.co.y); lo = .40 if v.co.y > .22 else .02 if v.co.y > -.12 else -.3
            if r > .5 and v.co.z < lo: v.co.z = lo
        part("neck", cap, hr, C)
        L = [((-.34, .30, .62), (-.30, .60, .58), (-.12, .74, .46), (.12, .76, .40), (.22, .78, .44)), ((-.10, .30, .66), (-.02, .62, .62), (.18, .75, .50), (.40, .70, .42), (.50, .68, .47)), ((-.48, .16, .56), (-.52, .46, .54), (-.42, .62, .42), (-.26, .70, .33), (-.17, .73, .34)), ((.16, .28, .64), (.30, .54, .60), (.48, .58, .46), (.62, .44, .34), (.72, .38, .38)),
             ((-.30, .20, .62), (-.22, .42, .88), (.02, .52, 1.02), (.28, .50, 1.00), (.42, .46, .92)), ((-.05, .10, .66), (.06, .22, .96), (.30, .26, 1.08), (.54, .22, 1.02), (.64, .20, .92)), ((-.36, -.02, .62), (-.36, .10, .92), (-.18, .16, 1.10), (.06, .14, 1.16), (.20, .12, 1.10)), ((.14, -.16, .62), (.30, -.12, .88), (.52, -.12, .92), (.74, -.10, .80), (.82, -.08, .70)), ((-.20, -.26, .60), (-.16, -.30, .86), (.04, -.34, .98), (.30, -.36, .92), (.42, -.36, .82)),
             ((.52, .10, .50), (.68, .14, .34), (.70, .18, .10), (.66, .24, -.10), (.68, .30, -.16)), ((-.52, .10, .50), (-.68, .14, .34), (-.71, .18, .12), (-.67, .24, -.06), (-.70, .30, -.12)), ((.50, -.12, .50), (.70, -.14, .28), (.70, -.12, -.02), (.66, -.08, -.26), (.74, -.04, -.34)), ((-.50, -.12, .50), (-.71, -.14, .28), (-.71, -.12, -.02), (-.67, -.08, -.24), (-.76, -.04, -.32)),
             ((-.40, -.30, .52), (-.50, -.54, .30), (-.46, -.60, -.02), (-.40, -.58, -.34), (-.44, -.66, -.44)), ((0, -.38, .56), (.02, -.68, .30), (.02, -.70, -.04), (0, -.64, -.38), (.04, -.74, -.48)), ((.40, -.30, .52), (.50, -.54, .30), (.46, -.60, -.02), (.40, -.58, -.34), (.46, -.66, -.44))]
        for i, P in enumerate(L):
            if 4 <= i <= 8: P = [(x, y, z if z < .66 else .66+(z-.66)*.52) for x, y, z in P]      # keep the quiff sitting on the scalp
            m = sum((V(p) for p in P), V())/len(P); part("neck", tube(P, .25 if 4 <= i <= 8 else .20, .20 if 4 <= i <= 8 else .13, m-V((0, 0, .1)) if i > 3 else (0, .75, .65)), hl if i in (1, 4, 7) else hr, C, 180)
        part("waist", rbox((1.96, 1.0, 1.62), .16), hood, (0, 0, 3.22)); part("hip", rbox((1.94, .985, .74), .12), jog, (0, 0, 2.10)); part("waist", rbox((1.99, 1.03, .22), .07), hd, (0, 0, 2.52))
        part("waist", rbox((1.16, .12, .50), .05), hd, (0, .50, 2.88)); part("waist", tube([(-.62, .30, 4.02), (-.72, -.10, 4.12), (-.45, -.55, 4.06), (0, -.68, 4.0), (.45, -.55, 4.06), (.72, -.10, 4.12), (.62, .30, 4.02)], .20, .20, (0, 0, 1), tip=False), hood, (0, 0, 0), 180); part("waist", tube([(-.62, .30, 4.0), (-.34, .54, 3.90), (0, .60, 3.82), (.34, .54, 3.90), (.62, .30, 4.0)], .11, .11, (0, 0, 1), tip=False), hd, (0, 0, 0), 180)
        for q in (-1, 1): part("waist", tube([(q*.24, .60, 3.84), (q*.27, .60, 3.62), (q*.25, .57, 3.40)], .035, .035, (0, 1, 0), 8, False), wh, (0, 0, 0), 180)
        em = lathe([(.02, 0), (.21, 0), (.23, .02), (.21, .06), (.02, .06)], 28); bmesh.ops.rotate(em, matrix=Matrix.Rotation(radians(-90), 3, "X"), verts=em.verts); part("waist", em, ink, (-.58, .49, 3.42))
        for dz, w in ((.07, .30), (-.06, .32)): part("waist", rbox((w, .04, .065), .018), flat("badge", GOLD, 0, .4, emit=.4, hero=H), (-.58, .56, 3.42+dz))
        part("waist", tube([(-.58, .53, 3.62), (-.60, .53, 3.72), (-.68, .53, 3.76)], .028, .028, (0, 1, 0), 8, False), wh, (0, 0, 0), 180)
        for q, n in ((-1, "L"), (1, "R")):
            part("arm"+n, rbox((.99, .99, 1.32), .18), hood, (q*1.5, 0, 3.36)); part("fore"+n, rbox((.98, .98, 1.0), .18), hood, (q*1.5, 0, 2.86)); part("fore"+n, rbox((1.01, 1.01, .20), .07), hd, (q*1.5, 0, 2.42)); part("fore"+n, rbox((1.0, 1.0, .10), .03), wh, (q*1.5, 0, 2.70))
            part("hand"+n, rbox((.90, .92, .62), .17), sk if False else flat("hand", skin_col, 0, .42, .15, hero=H), (q*1.5, 0, 2.06))
            part("leg"+n, rbox((.98, .96, 1.36), .14), jog, (q*.5, 0, 1.59)); part("shin"+n, rbox((.96, .94, 1.1), .14), jog, (q*.5, 0, .90)); part("shin"+n, rbox((.04, .34, 1.0), .015), wh, (q*.985, 0, .92)); part("leg"+n, rbox((.04, .34, 1.2), .015), wh, (q*.995, 0, 1.6))
            part("foot"+n, rbox((1.04, 1.34, .44), .15), s_shoe(H, tc), (q*.5, .14, .30)); part("foot"+n, rbox((1.08, 1.42, .18), .07), wh, (q*.5, .14, .10)); part("foot"+n, rbox((.56, .10, .10), .03), wh, (q*.5, .62, .50))
        s.X = {}; s.root = Matrix(); s.head = 1.0
    # ---- posing. All angles in degrees, XYZ about the joint's rest axes (+X right, +Y forward, +Z up).
    def pose(s, loc=(0, 0, 0), rot=(0, 0, 0), scale=1.0, hip=(0, 0, 0), waist=(0, 0, 0), neck=(0, 0, 0), legL=(0, 0, 0), legR=(0, 0, 0), kneeL=0, kneeR=0, footL=0, footR=0,
             armL=(0, 0, 0), armR=(0, 0, 0), elbowL=0, elbowR=0, head=1.12):
        E = lambda r: Euler([radians(a) for a in r], "XYZ").to_matrix().to_4x4(); s.head = head
        piv = V((0, 0, 2.6)); s.root = Matrix.Translation(V(loc)) @ E(rot) @ Matrix.Diagonal((scale,)*3+(1,)) @ Matrix.Translation(-piv)
        def at(parent, j, R): p = JOINT[j]; return parent @ Matrix.Translation(p) @ R @ Matrix.Translation(-p)
        X = s.X; X["hip"] = at(Matrix(), "hip", E(hip)); X["waist"] = at(X["hip"], "waist", E(waist)); X["neck"] = at(X["waist"], "neck", E(neck) @ Matrix.Diagonal((head,)*3+(1,)))
        for n, a, e, l, k, f in (("L", armL, elbowL, legL, kneeL, footL), ("R", armR, elbowR, legR, kneeR, footR)):
            X["arm"+n] = at(X["waist"], "arm"+n, E(a)); X["fore"+n] = at(X["arm"+n], "fore"+n, E((e, 0, 0))); X["hand"+n] = X["fore"+n].copy()
            X["leg"+n] = at(X["hip"], "leg"+n, E(l)); X["shin"+n] = at(X["leg"+n], "shin"+n, E((-k, 0, 0))); X["foot"+n] = at(X["shin"+n], "foot"+n, E((f, 0, 0)))
        s.apply(); return s
    def reach(s, n, target, shaft=None, pole=(0, -.4, -1), world=False):
        """Two-bone IK: put hand n's grip on target (avatar space unless world), its fist along `shaft`."""
        inv = s.root.inverted(); t = inv @ V(target) if world else V(target)
        ax = None if shaft is None else (inv.to_3x3() @ V(shaft) if world else V(shaft)).normalized()
        S0, E0, G0 = JOINT["arm"+n], JOINT["fore"+n], GRIP[n]; S = s.X["waist"] @ S0
        a, b = (E0-S0).length, (G0-E0).length; d = t-S; L = d.length; k = max(1, L/(a+b)*1.002); a, b = a*k, b*k
        if k > 1.3: print(f"  !! reach {n}: arm stretched x{k:.2f}")
        u = d.normalized(); q = (a*a-b*b+L*L)/(2*L); h = math.sqrt(max(0, a*a-q*q)); w = s.X["waist"].to_3x3() @ V(pole); w = (w-u*w.dot(u)); w = w.normalized() if w.length > 1e-4 else V((0, 0, -1))
        E = S+u*q+w*h
        def seg(A0, B0, A, B, yref, y0=V((0, 1, 0)), st=1.0):
            R = basis(B-A, yref) @ basis(B0-A0, y0).transposed(); return Matrix.Translation(A) @ R.to_4x4() @ Matrix.Translation(-A0)
        fwd = -w if ax is None else ax
        up = seg(S0, E0, S, E, fwd if abs(fwd.dot((E-S).normalized())) < .95 else w); lo = seg(E0, G0, E, t, fwd)
        hand = lo.copy()
        if ax is not None:                                                     # wrist: fist exactly along the shaft
            y = ax; z = (E-t); z = (z-y*z.dot(y))
            if z.length > .15: z.normalize(); x = y.cross(z); R = Matrix((x, y, z)).transposed(); hand = Matrix.Translation(t) @ R.to_4x4() @ Matrix.Translation(-G0)
        s.X["arm"+n], s.X["fore"+n], s.X["hand"+n] = up, lo, hand; s.apply(); return s
    def apply(s):
        for j, o, rest in s.parts: o.matrix_world = s.root @ s.X[j] @ rest
    def world(s, p): return s.root @ V(p)
    def hide(s, joints):
        for j, o, r in s.parts:
            if j in joints: o.hide_render = True

# ---------------------------------------------------------------- props
class Prop:
    def __init__(s, objs, rests): s.objs = list(zip(objs, rests))
    def place(s, M):
        s.M = M
        for o, r in s.objs: o.matrix_world = M @ r
        return s
    def at(s, loc, rot=(0, 0, 0), scale=1.0): return s.place(Matrix.Translation(V(loc)) @ Euler([radians(a) for a in rot]).to_matrix().to_4x4() @ Matrix.Diagonal((scale,)*3+(1,)))

def _glb(path):
    old = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=path); new = [o for o in bpy.data.objects if o not in old]
    bpy.context.view_layer.update(); W = {o: o.matrix_world.copy() for o in new}; keep = []
    for o in new:
        if o.type == "MESH": o.parent = None; o.matrix_world = W[o]; keep.append(o)
    for o in new:
        if o.type != "MESH": bpy.data.objects.remove(o)
    return keep

def hammer(kind="kiln", team=ORANGE, hero=1):
    """shaft along +Z (-2.85..2.5), head centre near z 3.6, striking face +Y."""
    if kind == "team":
        f = os.path.join(ART, "blender", "hammer_blue.blend" if team == CYAN else "hammer.blend")
        with bpy.data.libraries.load(f) as (src, dst): dst.objects = [n for n in src.objects if n.startswith("BR_Hammer")]
        O = [o for o in dst.objects if o and o.type == "MESH" and "ollision" not in o.name]
        look = dict(BR_PaintedMetal_Orange=flat("team", team, 0, .26, .7, hero=hero), BR_PaintedMetal_Blue=flat("team", team, 0, .26, .7, hero=hero), BR_PaintedMetal_WarmWhite=flat("white", WHITE, 0, .3, .5, hero=hero),
                    BR_DarkStructural=flat("dark", "#1B2030", .35, .38, .25, hero=hero), BR_SteelGrey=flat("steel", "#6B7892", .85, .28, hero=hero), BR_BrushedAccent=flat("brushed", "#B9C4D8", .9, .25, hero=hero),
                    BR_Rubberized=flat("rubber", "#0E1118", 0, .6, hero=hero))
        for o in O:
            link(o); o.parent = None; n = o.data.materials[0].name.split(".")[0]; o.data.materials[0] = look.get(n) or glow(team, 5, hero)
            bv = o.modifiers.new("b", "BEVEL"); bv.width = .02; bv.segments = 2; bv.limit_method = "ANGLE"; bv.angle_limit = radians(28)
        bpy.context.view_layer.update(); return Prop(O, [o.matrix_world.copy() for o in O])
    O = _glb(os.path.join(ART, "hammer_v2", "preview", "models", kind+".glb"))
    for o in O: k = o.data.materials[0].name.split(".")[0]; o.data.materials[0] = vcol(k, team, hero)
    return Prop(O, [o.matrix_world.copy() for o in O])

def held(av, h, grip, shaft, face, scale=1.0, hands=(("R", .1), ("L", -1.5)), poles=None):
    """Put hammer h in avatar space: `grip` = where shaft z=0 sits, shaft and face directions. hands = (side, z on shaft)."""
    z = V(shaft).normalized(); y = V(face); y = (y-z*y.dot(z)).normalized(); R = Matrix((y.cross(z), y, z)).transposed().to_4x4()
    M = Matrix.Translation(V(grip)) @ R @ Matrix.Diagonal((scale,)*3+(1,)); h.place(av.root @ M)
    for n, hz in hands: av.reach(n, M @ V((0, 0, hz)), z, *([poles[n]] if poles and n in poles else []))
    return h

def held_at(av, h, head, shaft, face, scale=1.0, hands=(("R", .1), ("L", -1.5)), poles=None):
    """As held(), but in world space and placed by the middle of the hammer's head."""
    z = V(shaft).normalized(); y = V(face); y = (y-z*y.dot(z)).normalized(); R = Matrix((y.cross(z), y, z)).transposed().to_4x4()
    M = Matrix.Translation(V(head)-(R @ V((0, .2, 3.6)))*scale) @ R @ Matrix.Diagonal((scale,)*3+(1,)); h.place(M)
    for n, hz in hands: av.reach(n, M @ V((0, 0, hz)), R @ V((0, 0, 1)) if False else z, *([poles[n]] if poles and n in poles else []), world=True)
    return h

def aimed(loc, up, spin=0, scale=1.0):
    """Matrix for a bomb whose fuse points along `up`."""
    return Matrix.Translation(V(loc)) @ (V(up).to_track_quat("Z", "Y") @ Quaternion((0, 0, 1), radians(spin))).to_matrix().to_4x4() @ Matrix.Diagonal((scale,)*3+(1,))

def cradle(center, radius, side, turn, team=ORANGE, pitch=0, hero=1):
    """The game's first-person cradle gauntlet, palm against a ball. side 1 = right, -1 = left (mirrored)."""
    with bpy.data.libraries.load(os.path.join(ART, "blender", "characters", "BR_Gauntlet_CradleR_orange.blend")) as (src, dst): dst.objects = [n for n in src.objects if n.startswith("BR_Gauntlet")]
    look = dict(BR_PaintedMetal_Orange=flat("team", team, 0, .26, .7, hero=hero), BR_PaintedMetal_WarmWhite=flat("white", WHITE, 0, .3, .5, hero=hero), BR_DarkStructural=flat("dark", "#1B2030", .35, .38, .25, hero=hero), BR_SteelGrey=flat("steel", "#6B7892", .85, .28, hero=hero), BR_Rubberized=flat("rubber", "#0E1118", 0, .6, hero=hero))
    O = [o for o in dst.objects if o and o.type == "MESH"]; [link(o) for o in O]; bpy.context.view_layer.update(); k = radius/.95
    M = Matrix.Translation(V(center)) @ Euler((radians(pitch), radians(turn*side), 0), "YXZ").to_matrix().to_4x4() @ Matrix.Diagonal((k*side, k, k, 1)) @ Matrix.Translation(V((.398, -.485, -.924)))
    for o in O:
        W = o.matrix_world.copy(); o.parent = None; n = o.data.materials[0].name.split(".")[0]; o.data.materials[0] = look.get(n) or flat("team", team, 0, .26, .7, hero=hero); o.matrix_world = M @ W
        bv = o.modifiers.new("b", "BEVEL"); bv.width = .015; bv.segments = 2; bv.limit_method = "ANGLE"; bv.angle_limit = radians(28)
    return O

def where(label, cam, *pts):
    """Print picture positions (x from the left, y from the top, 0..1) for framing without a render."""
    from bpy_extras.object_utils import world_to_camera_view as f
    bpy.context.view_layer.update(); print("   @", label, *["(%.2f, %.2f)" % (q.x, 1-q.y) for q in (f(bpy.context.scene, cam, V(p)) for p in pts)])

def bomb(lit=12, hero=1, heat=2.2, color=None):
    """v3 bomb, radius 1.3. lit = fuse segments still burning (the last ones go red)."""
    O = _glb(os.path.join(ART, "exports", "bomb", "v3", "bomb.glb"))
    for o in O:
        k = o.data.materials[0].name.split(".")[0]
        if o.name.startswith("seg"):
            i = int(o.name[3:5]); on = i > 12-lit
            o.data.materials[0] = flat("fuse", color or ("#FF9E12" if lit > 6 else RED), 0, .5, emit=heat, hero=hero) if on else flat("burnt", "#2A1512", 0, .8, hero=hero)
        elif o.name.startswith("spark"): o.data.materials[0] = glow("#FFD25A", 14, hero)
        else: o.data.materials[0] = vcol(k, ORANGE, hero, val=.42 if k == "paint" else 1.1)
        for f in o.data.polygons: f.use_smooth = True
        o.data.set_sharp_from_angle(angle=radians(40))
    return Prop(O, [o.matrix_world.copy() for o in O])

def arena(kind="presses", glow_s=3.0, hide=(), M=None):
    """The real court, minus its cameras, lamps and collision boxes. Orange half is -X, blue half +X (before M)."""
    f, skip = {"presses": ("presses.blend", ("Collision",)), "foundry": ("foundry.blend", ()), "hall": ("halls.blend", ("Hall_Lobby", "Hall_Plus", "Hall_Practice"))}[kind]
    with bpy.data.libraries.load(os.path.join(ART, "blender", f)) as (src, dst): dst.collections = [c for c in src.collections if c not in skip]
    keep = []
    for o in {o for c in dst.collections if c for o in c.objects}:
        if o.type not in ("MESH", "FONT") or o.name.startswith(("Core", "Flood", "REF_", "Scale_")) or any(h in o.name for h in hide): continue
        link(o); keep.append(o)
    bpy.context.view_layer.update()
    if M:
        W = {o: o.matrix_world.copy() for o in keep}
        for o in keep: o.parent = None; o.matrix_world = M @ W[o]
    look = {"BR_Floor_Orange": ("#7A3418", .1, .42), "BR_Floor_Blue": ("#14507C", .1, .42), "BR_ArenaFloor": ("#26304A", .2, .4), "BR_DarkStructural": ("#232B45", .3, .45), "BR_SteelGrey": ("#46536F", .5, .4),
            "BR_PaintedMetal_Orange": (ORANGE, 0, .35), "BR_PaintedMetal_Blue": (CYAN, 0, .35), "BR_PaintedMetal_WarmWhite": (WHITE, 0, .4), "BR_HallConcrete": ("#2A3150", 0, .8), "BR_HallPanel": ("#303A60", .1, .6), "BR_HallRoof": ("#1C2240", .1, .7)}
    for o in keep:
        for i, m in enumerate(o.data.materials):
            n = (m.name if m else "").split(".")[0]
            if n in look: c, me, r = look[n]; o.data.materials[i] = flat("A", c, me, r, hero=0)
            elif "Emissive" in n: o.data.materials[i] = glow({"Orange": ORANGE, "Blue": CYAN, "Gold": GOLD, "White": WHITE, "Violet": VIOLET, "Red": RED}.get(n.split("_")[-1], WHITE), glow_s, 0)
    return keep

def goal(team="blue", M=None, glow_s=3.0):
    with bpy.data.libraries.load(os.path.join(ART, "blender", "goal_blue.blend" if team == "blue" else "goal.blend")) as (src, dst):
        dst.objects = [n for n in src.objects if n.startswith(("BR_Goal", "Attach"))]
    O = [o for o in dst.objects if o]; [link(o) for o in O]; bpy.context.view_layer.update(); W = {o: o.matrix_world.copy() for o in O}; out = []; c = CYAN if team == "blue" else ORANGE
    for o in O:
        if o.type != "MESH": continue
        o.parent = None; n = o.data.materials[0].name
        o.data.materials[0] = glow(c, glow_s, 0) if "Emissive" in n or "Vortex" in n and False else flat("gv", c, 0, .3, emit=.9, hero=0) if "Vortex" in n else flat("A", c, 0, .3, hero=0) if "Painted" in n and "White" not in n else flat("A", WHITE, 0, .4, hero=0) if "White" in n else flat("A", "#232B45", .3, .45, hero=0)
        o.matrix_world = (M or Matrix()) @ W[o]; out.append(o)
    return out

# ---------------------------------------------------------------- effects
def tex_glow(path, tint, strength, crop=None, hero=0, alpha_from="alpha"):
    """Additive card material from one of the game's effect textures. crop = (u0, v0, u1, v1)."""
    def b(m, nt, p):
        N, L = nt.nodes, nt.links; N.remove(p); im = N.new("ShaderNodeTexImage"); im.image = bpy.data.images.load(path, check_existing=True); im.extension = "CLIP"
        uv = N.new("ShaderNodeUVMap"); mp = N.new("ShaderNodeMapping"); L.new(uv.outputs[0], mp.inputs[0]); L.new(mp.outputs[0], im.inputs[0])
        if crop: mp.inputs["Location"].default_value = (crop[0], crop[1], 0); mp.inputs["Scale"].default_value = (crop[2]-crop[0], crop[3]-crop[1], 1)
        e = N.new("ShaderNodeEmission"); e.inputs[1].default_value = strength; t = N.new("ShaderNodeBsdfTransparent"); mx = N.new("ShaderNodeMixShader")
        c = N.new("ShaderNodeMix"); c.data_type = "RGBA"; c.blend_type = "MULTIPLY"; c.inputs[0].default_value = 1; L.new(im.outputs[0], c.inputs[6]); c.inputs[7].default_value = lin(tint); L.new(c.outputs[2], e.inputs[0])
        L.new(im.outputs[1], mx.inputs[0]); L.new(t.outputs[0], mx.inputs[1]); L.new(e.outputs[0], mx.inputs[2]); L.new(mx.outputs[0], N["Material Output"].inputs[0]); hero_aov(nt, hero)
    return material(f"tex_{os.path.basename(path)}_{tint}_{strength}_{crop}", b)

def card(mat, loc, size, face_to=None, roll=0, rot=None):
    bm = bmesh.new(); vs = [bm.verts.new((x*size[0]/2, y*size[1]/2, 0)) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; f = bm.faces.new(vs); uv = bm.loops.layers.uv.new("UVMap")
    for l, c in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))): l[uv].uv = c
    o = obj("card", bm, mat, False); o.location = loc
    if face_to is not None: o.rotation_euler = ((V(face_to)-V(loc)).to_track_quat("Z", "Y") @ Quaternion((0, 0, 1), radians(roll))).to_euler()
    if rot: o.rotation_euler = [radians(a) for a in rot]
    o.visible_shadow = False; return o

def ribbon(path, widths, normal, mat):
    """Swept strip along path; u runs 0..1 from its bright end, v across."""
    bm = bmesh.new(); uv = bm.loops.layers.uv.new("UVMap"); n = len(path); rows = []
    for i, p in enumerate(path):
        t = (V(path[min(i+1, n-1)])-V(path[max(i-1, 0)])).normalized(); nn = V(normal(i/(n-1)) if callable(normal) else normal); s = t.cross(nn).normalized(); w = widths(i/(n-1)) if callable(widths) else widths
        rows.append([bm.verts.new(V(p)+s*w*k) for k in (-.5, .5)])
    for i in range(n-1):
        f = bm.faces.new((rows[i][0], rows[i+1][0], rows[i+1][1], rows[i][1]))
        for l, c in zip(f.loops, ((i/(n-1), 0), ((i+1)/(n-1), 0), ((i+1)/(n-1), 1), (i/(n-1), 1))): l[uv].uv = c
    o = obj("ribbon", bm, mat, True, 180); o.visible_shadow = False; return o

def arc_pts(c, u, v, r, a0, a1, n=48):
    c, u, v = V(c), V(u).normalized(), V(v).normalized(); return [c+(u*cos(radians(a0+(a1-a0)*i/n))+v*sin(radians(a0+(a1-a0)*i/n)))*(r(i/n) if callable(r) else r) for i in range(n+1)]

def streaks(center, n, r0, r1, w, col, s=12, cone=None, spread=180, seed=1, hero=0):
    """Tapered light streaks flying out of a point."""
    rnd = random.Random(seed); bm = bmesh.new(); c = V(center)
    for _ in range(n):
        while True:
            d = V((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0, 1))).normalized()
            if cone is None or d.angle(V(cone)) < radians(spread): break
        a = r0+(r1-r0)*rnd.random()**1.5*.7; l = (r1-r0)*(.12+.35*rnd.random()); B = basis(d, V((.3, .5, .8))); ww = w*(.4+rnd.random()); ring = []
        for t, k in ((0, 0), (.65, 1), (1, 0)):
            q = c+d*(a+l*t); ring.append([bm.verts.new(q+B @ V((cos(j*pi/2)*ww*k, sin(j*pi/2)*ww*k, 0))) for j in range(4)] if k else [bm.verts.new(q)])
        for j in range(4): bm.faces.new((ring[0][0], ring[1][(j+1) % 4], ring[1][j])); bm.faces.new((ring[1][j], ring[1][(j+1) % 4], ring[2][0]))
    o = obj("streaks", bm, glow(col, s, hero)); o.visible_shadow = False; return o

def blast(center, r, seed=3, puffs=26, core=1.0, smoke="#3A1B2A"):
    """Stylised fireball: lumpy puffs, white-hot inside, orange skins, dark smoke at the rim."""
    rnd = random.Random(seed); c = V(center)
    def b(m, nt, p):
        N, L = nt.nodes, nt.links; N.remove(p); geo = N.new("ShaderNodeNewGeometry"); lw = N.new("ShaderNodeLayerWeight"); lw.inputs[0].default_value = .42
        tc = N.new("ShaderNodeTexCoord"); ns = N.new("ShaderNodeTexNoise"); ns.inputs["Scale"].default_value = .55; ns.inputs["Detail"].default_value = 3; L.new(tc.outputs["Object"], ns.inputs["Vector"])
        at = N.new("ShaderNodeAttribute"); at.attribute_name = "heat"; ad = N.new("ShaderNodeMath"); ad.operation = "ADD"; L.new(at.outputs["Fac"], ad.inputs[0])
        mm = N.new("ShaderNodeMath"); mm.operation = "MULTIPLY_ADD"; L.new(ns.outputs[0], mm.inputs[0]); mm.inputs[1].default_value = .85; mm.inputs[2].default_value = -.42; L.new(mm.outputs[0], ad.inputs[1])
        sb = N.new("ShaderNodeMath"); sb.operation = "MULTIPLY_ADD"; L.new(lw.outputs["Facing"], sb.inputs[0]); sb.inputs[1].default_value = -.55; L.new(ad.outputs[0], sb.inputs[2])
        rp = N.new("ShaderNodeValToRGB"); L.new(sb.outputs[0], rp.inputs[0]); R = rp.color_ramp; R.elements[0].position = 0; R.elements[0].color = lin(smoke); R.elements[1].position = 1; R.elements[1].color = lin("#FFFBE0")
        for q, h in ((.16, "#7A1A1A"), (.32, "#FF3A0A"), (.52, "#FF8A10"), (.72, "#FFCE2E")): e = R.elements.new(q); e.color = lin(h)
        st = N.new("ShaderNodeMapRange"); st.inputs[1].default_value = .1; st.inputs[2].default_value = .95; st.inputs[3].default_value = .35; st.inputs[4].default_value = 5.5*core; L.new(sb.outputs[0], st.inputs[0])
        e = N.new("ShaderNodeEmission"); L.new(rp.outputs[0], e.inputs[0]); L.new(st.outputs[0], e.inputs[1]); L.new(e.outputs[0], N["Material Output"].inputs[0]); hero_aov(nt, 0)
    m = material(f"blast_{smoke}_{core}", b); bm = bmesh.new(); heat = bm.verts.layers.float.new("heat")
    for i in range(puffs):
        t = i/puffs; d = V((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0, 1)*.85)).normalized(); rr = r*(.12+.72*t**.6); q = r*(.42-.2*t)*(.75+.5*rnd.random()); cc = c+d*rr
        tmp = bmesh.new(); bmesh.ops.create_icosphere(tmp, subdivisions=5 if q > r*.2 else 4, radius=q); off = V((rnd.random()*50, rnd.random()*50, 0)); hv = max(.18, 1.02-.62*t+rnd.uniform(-.14, .14)); vs = []
        for v in tmp.verts:
            n = v.co.normalized(); k = noise.noise(n*1.6+off)*.22+abs(noise.noise(n*3.1+off))*.20+noise.noise(n*6+off)*.03; vs.append((cc+v.co*(1+k), hv+k*1.0))
        tmp.verts.index_update(); nv = [bm.verts.new(p) for p, _ in vs]
        for v, (_, h) in zip(nv, vs): v[heat] = h
        for f in tmp.faces: bm.faces.new([nv[v.index] for v in f.verts])
        tmp.free()
    return obj("blast", bm, m, True, 180)

def shards(center, n, r0, r1, size, mats, seed=5, flat_=.35, cone=None, spread=180, flatk=1):
    rnd = random.Random(seed); c = V(center)
    for i in range(n):
        while True:
            d = V((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0, 1))).normalized()
            if cone is None or d.angle(V(cone)) < radians(spread): break
        q = size*(.35+rnd.random()**2*1.1); bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
        for v in bm.verts: v.co = V((v.co.x*q*(1+rnd.uniform(-.3, .3)), v.co.y*q*(.8+rnd.uniform(-.3, .3)), v.co.z*q*flat_*(1+rnd.uniform(-.3, .3))))
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=q*.05, segments=1, affect="EDGES"); o = obj("shard", bm, mats[i % len(mats)], False)
        o.location = c+d*(r0+(r1-r0)*rnd.random()); o.rotation_euler = (rnd.random()*6, rnd.random()*6, rnd.random()*6)

def confetti(center, n, box_, size, cols, seed=2, hero=0):
    rnd = random.Random(seed); c = V(center)
    for i in range(n):
        bm = bmesh.new(); w, h = size*(.5+rnd.random()), size*(.3+rnd.random()*.5); k = rnd.uniform(.2, .9)
        rows = [[bm.verts.new((x*w/2, h*(j/4-.5), k*w*.5*sin(j/4*pi))) for x in (-1, 1)] for j in range(5)]
        for a, b in zip(rows, rows[1:]): bm.faces.new((a[0], a[1], b[1], b[0]))
        o = obj("conf", bm, flat("conf", cols[i % len(cols)], 0, .4, emit=.35, hero=hero), True, 180); o.location = c+V([rnd.uniform(-b/2, b/2) for b in box_]); o.rotation_euler = [rnd.random()*6 for _ in range(3)]

def bolt(a, b, w, col, s=18, seed=1, jag=.16, forks=3, hero=0):
    rnd = random.Random(seed); bm = bmesh.new()
    def run(a, b, w, n):
        a, b = V(a), V(b); d = b-a; B = basis(d, V((.2, .4, .9))); P = [a+d*(i/n)+(B @ V((rnd.uniform(-1, 1), rnd.uniform(-1, 1), 0)))*d.length*jag*(sin(pi*i/n)**.5) for i in range(n+1)]; prev = None
        for i, p in enumerate(P):
            k = w*(1-.65*i/n); ring = [bm.verts.new(p+B @ V((cos(j*pi/2)*k, sin(j*pi/2)*k, 0))) for j in range(4)]
            if prev:
                for j in range(4): bm.faces.new((prev[j], prev[(j+1) % 4], ring[(j+1) % 4], ring[j]))
            prev = ring
        return P
    P = run(a, b, w, 11)
    for _ in range(forks): i = rnd.randrange(2, 9); d = (V(b)-V(a))*.3; run(P[i], P[i]+d+V((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1)))*d.length*.9, w*.5, 5)
    o = obj("bolt", bm, glow(col, s, hero), False); o.visible_shadow = False; return o

def floor(col, z=0, size=400, rough=.35, metal=0):
    bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=size/2); o = obj("floor", bm, flat("floor", col, metal, rough, hero=0)); o.location.z = z; return o

def backdrop(y, cols, tilt=2.5, s=1.0, size=60):
    """Two flat colour fields meeting on a slanted seam behind the action, each fading outwards."""
    for k, (c0, c1) in zip((-1, 1), cols):
        bm = bmesh.new(); vs = [bm.verts.new(p) for p in ((0+tilt, 0, size), (k*size, 0, size), (k*size, 0, -size), (0-tilt*3, 0, -size))]; bm.faces.new(vs)
        def b(m, nt, p, c0=c0, c1=c1, k=k):
            N, L = nt.nodes, nt.links; N.remove(p); tc = N.new("ShaderNodeTexCoord"); sp = N.new("ShaderNodeSeparateXYZ"); L.new(tc.outputs["Object"], sp.inputs[0]); mr = N.new("ShaderNodeMapRange"); mr.inputs[1].default_value = 0; mr.inputs[2].default_value = k*13; L.new(sp.outputs[0], mr.inputs[0])
            mx = N.new("ShaderNodeMix"); mx.data_type = "RGBA"; L.new(mr.outputs[0], mx.inputs[0]); mx.inputs[6].default_value = lin(c0); mx.inputs[7].default_value = lin(c1); e = N.new("ShaderNodeEmission"); e.inputs[1].default_value = s; L.new(mx.outputs[2], e.inputs[0]); L.new(e.outputs[0], N["Material Output"].inputs[0]); hero_aov(nt, 0)
        o = obj("backdrop", bm, material(f"back_{c0}_{c1}", b), False); o.location = (0, y, 5); o.visible_diffuse = False; o.visible_glossy = False

def text3d(body, font, loc, rot, size, col, depth=.18, bevel=.03, emit=.25, hero=1, back=None):
    cu = bpy.data.curves.new("t", "FONT"); cu.body = body; cu.font = bpy.data.fonts.load(os.path.join(FONTS, font), check_existing=True); cu.size = size; cu.extrude = depth; cu.bevel_depth = bevel; cu.bevel_resolution = 4; cu.align_x = "CENTER"; cu.align_y = "CENTER"
    o = link(bpy.data.objects.new("text", cu)); cu.materials.append(flat("text", col, 0, .25, .6, emit=emit, hero=hero)); o.location = loc; o.rotation_euler = [radians(a) for a in rot]; return o

# ---------------------------------------------------------------- light, camera, render
def world(top="#5A7CFF", mid="#2A2F6E", low="#120E2A", s=1.0, bg=None):
    w = bpy.data.worlds.new("W"); bpy.context.scene.world = w; w.use_nodes = True; N, L = w.node_tree.nodes, w.node_tree.links; N.clear()
    tc = N.new("ShaderNodeTexCoord"); sp = N.new("ShaderNodeSeparateXYZ"); mr = N.new("ShaderNodeMapRange"); mr.inputs[1].default_value = -1; rp = N.new("ShaderNodeValToRGB"); b = N.new("ShaderNodeBackground"); o = N.new("ShaderNodeOutputWorld")
    L.new(tc.outputs["Generated"], sp.inputs[0]); L.new(sp.outputs["Z"], mr.inputs[0]); L.new(mr.outputs[0], rp.inputs[0]); R = rp.color_ramp; R.elements[0].position = .35; R.elements[0].color = lin(low); R.elements[1].position = .85; R.elements[1].color = lin(top); e = R.elements.new(.52); e.color = lin(mid)
    L.new(rp.outputs[0], b.inputs[0]); b.inputs[1].default_value = s; L.new(b.outputs[0], o.inputs[0])

def lamp(loc, target, power, size=4, col="#FFFFFF", spec=1.0):
    d = bpy.data.lights.new("L", "AREA"); d.energy = power; d.size = size; d.color = lin(col)[:3]; d.specular_factor = spec; o = link(bpy.data.objects.new("L", d)); o.location = loc; o.rotation_euler = (V(target)-V(loc)).to_track_quat("-Z", "Y").to_euler(); return o

def point(loc, power, r=.3, col="#FFFFFF"):
    d = bpy.data.lights.new("P", "POINT"); d.energy = power; d.shadow_soft_size = r; d.color = lin(col)[:3]; o = link(bpy.data.objects.new("P", d)); o.location = loc; return o

def camera(loc, target, fov=50, roll=0, focus=None, fstop=None):
    c = bpy.data.cameras.new("Cam"); c.lens_unit = "FOV"; c.angle = radians(fov); c.clip_end = 3000; c.clip_start = .02; o = link(bpy.data.objects.new("Cam", c)); o.location = loc
    o.rotation_euler = ((V(target)-V(loc)).to_track_quat("-Z", "Y") @ Quaternion((0, 0, 1), radians(roll))).to_euler(); bpy.context.scene.camera = o
    if focus is not None: c.dof.use_dof = True; c.dof.focus_distance = (V(focus)-V(loc)).length; c.dof.aperture_fstop = fstop or 1.0
    bpy.context.view_layer.update(); return o

def rig(cam, target, dist=9, key=900, rimL=1500, rimR=1500, cL="#FFFFFF", cR="#FFFFFF", fill=250, keycol="#FFF1DE", up=.9, side=-.55):
    """Camera-relative portrait light: big warm key above the lens, two hard rims behind the subject, soft fill."""
    M = cam.matrix_world.to_3x3(); R, U, B = M @ V((1, 0, 0)), M @ V((0, 1, 0)), M @ V((0, 0, 1)); t = V(target); k = (dist/9)**2
    lamp(t+(B*.9+U*up+R*side).normalized()*dist, t, key*k, dist*.42, keycol)
    lamp(t+(B*.8-U*.25-R*side*1.4).normalized()*dist, t, fill*k, dist*.7, "#BFD4FF", .4)
    lamp(t+(-B*.75+U*.45-R*1.0).normalized()*dist, t, rimL*k, dist*.22, cL); lamp(t+(-B*.75+U*.45+R*1.0).normalized()*dist, t, rimR*k, dist*.22, cR)

FRAME_ONLY = "--frame" in sys.argv
def render(name, samples=96, pct=100, mist=(8, 90), bounces=5):
    if FRAME_ONLY: return
    sc = bpy.context.scene; r = sc.render; r.engine = "CYCLES"; r.resolution_x, r.resolution_y = 1920, 1080; r.resolution_percentage = pct; c = sc.cycles
    c.device = "CPU"; c.samples = samples; c.use_adaptive_sampling = True; c.adaptive_threshold = .03; c.use_denoising = True; c.max_bounces = bounces; c.diffuse_bounces = 3; c.glossy_bounces = 3; c.transparent_max_bounces = 24; c.sample_clamp_indirect = 6; c.caustics_reflective = c.caustics_refractive = False
    vl = bpy.context.view_layer; vl.use_pass_mist = True; a = vl.aovs.add(); a.name = "hero"; a.type = "VALUE"
    sc.world.mist_settings.start, sc.world.mist_settings.depth, sc.world.mist_settings.falloff = mist[0], mist[1]-mist[0], "LINEAR"
    s = r.image_settings
    try: s.media_type = "MULTI_LAYER_IMAGE"
    except Exception: pass
    s.file_format = "OPEN_EXR_MULTILAYER"; s.color_depth = "32"; s.exr_codec = "NONE"; r.use_persistent_data = False
    p = os.path.join(os.environ.get("THUMB_WORK", OUT), name+".exr"); r.filepath = p; bpy.ops.render.render(write_still=True); print("RENDERED", p)
