"""Third set: more hats, ground, snow, a wrapped bomb, solid figures, and the passes the drawn finish needs (object ids, plain colour, marked points)."""
import sys, os, json; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from r6lib import *
import r6lib as R
from bpy_extras.object_utils import world_to_camera_view
ACT, MARK = [], {}
INKED = {"on": True}
def start(inked=True):
    """inked: no metal and no gloss, so the plain colour pass is complete."""
    reset(); T._ONCE.clear(); ACT.clear(); MARK.clear(); INKED["on"] = inked; T.CLASS.update(paint=(0, .5, .0), metal=(0, .5, 0), soft=(0, .7, 0), ice=(0, .5, 0), leather=(0, .7, 0)) if inked else T.CLASS.update(paint=(0, .3, .35), metal=(.6, .3, .1), soft=(0, .6, 0), ice=(0, .2, .3), leather=(0, .6, .1))
def flat3(name, col, metal=0, rough=.4, coat=0, emit=0, hero=1, spec=.5, sheen=0):
    if INKED["on"]: return R._flat(name, col, 0, .6, 0, emit, hero, .2, sheen)
    return R._flat(name, col, metal*.7, max(rough, .28), min(coat, .3), emit, hero, .45, sheen)
T.flat = R.flat = flat = flat3
def actor(objs): ACT.append(list(objs)); return objs
def mark(n, p): MARK[n] = V(p)

# ---- registered versions of the kit's makers
_place = T.Prop.place
def hammer(kind="team", team=ORANGE, hero=1): h = T.hammer(kind, team, hero); ACT.append([o for o, _ in h.objs]); return h
class Bomb:
    def __init__(s, lit=9, name="fuse", color=None, heat=.55):
        s.b = T.bomb(lit, 1, heat, color); s.name = name; seg = [o for o, _ in s.b.objs if o.name.startswith("seg")]; s.sp = next(((o, r) for o, r in s.b.objs if o.name.startswith("spark")), None); ACT.append([o for o, _ in s.b.objs if o not in seg and not o.name.startswith("spark")]+[seg])
    def place(s, M):
        s.b.place(M); s.M = M
        if s.sp: o, r = s.sp; bb = sum((V(c) for c in o.bound_box), V())/8; mark(s.name, (M @ r) @ bb); o.hide_render = True
        mark(s.name+"_c", M @ V((0, 0, 0))); return s
def fur(bm, c, r, seed, amp=.26, n=3):
    k = bmesh.new(); bmesh.ops.create_icosphere(k, subdivisions=n, radius=1)
    for v in k.verts: q = v.co*2.1+V((seed*3.1, seed*1.7, 0)); v.co *= r*(1+amp*(abs(noise.noise(q))*1.6-.25)+amp*.35*noise.noise(q*2.7))
    me = bpy.data.meshes.new("t"); k.to_mesh(me); me.transform(Matrix.Translation(V(c))); bm.from_mesh(me); bpy.data.meshes.remove(me); k.free()
def sweep(P, rad, n=26, sq=1.0):
    bm = bmesh.new(); rings = []; up = V((0, 1, 0))
    for i, p in enumerate(P):
        d = (V(P[min(i+1, len(P)-1)])-V(P[max(i-1, 0)])).normalized(); x = d.cross(up).normalized(); y = x.cross(d); rings.append([bm.verts.new(V(p)+(x*cos(2*pi*k/n)+y*sin(2*pi*k/n)*sq)*rad[i]) for k in range(n)])
    for a, b in zip(rings, rings[1:]):
        for k in range(n): bm.faces.new((a[k], a[(k+1) % n], b[(k+1) % n], b[k]))
    bm.faces.new(rings[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); return bm
def catmull(P, n=8):
    Q = []
    for i in range(len(P)-1):
        a, b, c, d = (V(P[k]) for k in (max(i-1, 0), i, i+1, min(i+2, len(P)-1))); Q += [.5*(2*b+(c-a)*u+(2*a-5*b+4*c-d)*u*u+(3*b-a-3*c+d)*u**3) for u in (k/n for k in range(n))]
    return Q+[V(P[-1])]
_hats = R.hatparts
def hatparts3(kind, col="#D9232B", col2="#FFFFFF", side=1):
    if kind == "santa":
        red, wh = flat("santa", col, 0, .7), flat("fur", col2, 0, .85); C = catmull([(0, 0, .40), (0, .0, .66), (side*.06, -.06, .94), (side*.32, -.10, 1.16), (side*.66, -.10, 1.10), (side*.92, -.06, .80)]); n = len(C); o1 = obj("cone", sweep(C, [.60*(1-(i/(n-1))**1.15)+.10 for i in range(n)]), red, True, 60)
        b = bmesh.new(); m = 20
        for k in range(m):
            a = 2*pi*k/m; fur(b, (cos(a)*.56, sin(a)*.56, .46), .185, k, .30)
        o2 = obj("trim", b, wh, True, 80); b = bmesh.new(); fur(b, (side*.96, -.05, .68), .255, 50, .34, 4); return [o1, o2, obj("pom", b, wh, True, 80)]
    return _hats(kind, col, col2)
R.hatparts = hatparts3
class R6(R.R6):
    def __init__(s, *a, **k):
        super().__init__(*a, **k); s.slot = [[], [], [], [], [], [], []]; ACT.append(s)
    def ids(s): return [[s.o[k]] for k in ("torso", "armL", "armR", "legL", "legR") if k in s.o]+[[o] for o, _ in s.headO]
def solidman(col, rim=.5, bev=.17, rough=.34):
    """One glossy colour from head to toe, with a pale rim, like a toy."""
    a = R6(skin=col, face=None); m = rimmat(col, rim, rough); a.solid = m; return a
def rimmat(col, rim=.5, rough=.34, edge="#FFFFFF"):
    def b(m, nt, p):
        N, L = nt.nodes, nt.links; p.inputs["Base Color"].default_value = lin(col); p.inputs["Roughness"].default_value = rough; p.inputs["Coat Weight"].default_value = .25; p.inputs["Coat Roughness"].default_value = .2
        lw = N.new("ShaderNodeLayerWeight"); lw.inputs[0].default_value = .32; pw = N.new("ShaderNodeMath"); pw.operation = "POWER"; pw.inputs[1].default_value = 2.6; L.new(lw.outputs["Facing"], pw.inputs[0]); mu = N.new("ShaderNodeMath"); mu.operation = "MULTIPLY"; mu.inputs[1].default_value = rim; L.new(pw.outputs[0], mu.inputs[0]); p.inputs["Emission Color"].default_value = lin(edge); L.new(mu.outputs[0], p.inputs["Emission Strength"]); T.hero_aov(nt, 1)
    return material(f"rim_{col}_{rim}_{rough}", b)
def repaint(av, bev=None):
    """Give a posed solidman its toy finish."""
    for o in list(av.o.values())+[av.headO[0][0]]:
        o.data.materials.clear(); o.data.materials.append(av.solid)
        if bev: mo = o.modifiers.new("b", "BEVEL"); mo.width = bev; mo.segments = 5; mo.limit_method = "ANGLE"; mo.angle_limit = radians(40)

# ---- grounds
def grid(col, z=0, size=600, plate=4.0, rot=0, loc=(0, 0)):
    def b(m, nt, p):
        N, L = nt.nodes, nt.links; tc = N.new("ShaderNodeTexCoord"); mp = N.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (1/(2*plate),)*3; L.new(tc.outputs["Object"], mp.inputs[0]); im = N.new("ShaderNodeTexImage"); im.image = img(os.path.join(TEX, "grid.png")); L.new(mp.outputs[0], im.inputs[0])
        mx = N.new("ShaderNodeMix"); mx.data_type = "RGBA"; mx.blend_type = "MULTIPLY"; mx.inputs[0].default_value = 1; mx.inputs[6].default_value = lin(col); L.new(im.outputs[0], mx.inputs[7]); L.new(mx.outputs[2], p.inputs["Base Color"]); p.inputs["Roughness"].default_value = .45; p.inputs["Specular IOR Level"].default_value = .3; T.hero_aov(nt, 0)
    bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=size/2); o = obj("grid", bm, material(f"grid_{col}_{plate}", b), False); o.location = (*loc, z); o.rotation_euler.z = radians(rot); return o
def plate(col, x=(-14, 14), y=(-8, 26), z=0, pitch=1.0, r=.30, h=.17, dark=None):
    """A baseplate with real studs near the lens; the flat colour carries on behind them."""
    m = flat("plate", col, 0, .6, hero=0); bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=400); o = obj("plate", bm, m, False); o.location.z = z; bm = bmesh.new(); n = 14
    for i in range(int((x[1]-x[0])/pitch)):
        for j in range(int((y[1]-y[0])/pitch)):
            cx, cy = x[0]+(i+.5)*pitch, y[0]+(j+.5)*pitch; A = [[bm.verts.new((cx+cos(2*pi*k/n)*q, cy+sin(2*pi*k/n)*q, w)) for k in range(n)] for q, w in ((r, 0), (r, h*.75), (r*.88, h))]
            for a, b in zip(A, A[1:]): [bm.faces.new((a[k], a[(k+1) % n], b[(k+1) % n], b[k])) for k in range(n)]
            bm.faces.new(A[-1])
    o = obj("studs3", bm, m, True, 40); o.location.z = z; return o
def snow(z=0, amp=.55, size=130, seed=0, col="#F4F9FF", near=60):
    bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=260, y_segments=260, size=size/2)
    for v in bm.verts: q = V((v.co.x*.16, v.co.y*.16, seed)); v.co.z = amp*(noise.noise(q)*1.3+.45*noise.noise(q*2.6)+.10*noise.noise(q*9))
    o = obj("snow", bm, flat("snow", col, 0, .75, hero=0), True, 180); o.location.z = z; return o
def tree(x, y, h, z=0, seed=1):
    """A fir with a ragged layer of snow on each skirt."""
    g, w = flat("fir", "#2C7A62", 0, .8, hero=0), flat("cap", "#F4F9FF", 0, .8, hero=0); q = random.Random(seed)
    for k in range(5):
        r = h*.29*(1-k*.175); b = z+h*(.10+.165*k); n = 22; o = obj("t", lathe([(r, b), (r*.55, b+h*.13), (r*.14, b+h*.30)], n), g, True, 30); bm = bmesh.new(); top = bm.verts.new((0, 0, b+h*.315)); m = 44; ring = []
        for i in range(m): t = q.uniform(.12, .30) if i % 2 else q.uniform(.42, .80); rr = r*(1-t)*1.05+.02*h; a = 2*pi*i/m; ring.append(bm.verts.new((cos(a)*rr, sin(a)*rr, b+h*.30*t**.85+.012*h)))
        for i in range(m): bm.faces.new((ring[i], ring[(i+1) % m], top))
        c = obj("c", bm, w, True, 60)
        for p in (o, c): p.location = (x, y, 0); p.rotation_euler.z = seed*1.3+k
def cone(P0, P1, r, mat, n=16): d = V(P1)-V(P0); bm = lathe([(r, 0), (r*.75, d.length*.4), (.02, d.length)], n); o = obj("cone", bm, mat, True, 60); o.matrix_world = Matrix.Translation(V(P0)) @ basis(d, V((0, 0, 1)) if abs(d.normalized().z) < .9 else V((0, 1, 0))).to_4x4(); return o
def ball(c, r, mat, sub=4, sq=(1, 1, 1)):
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r); o = obj("ball", bm, mat, True, 180); o.location = c; o.scale = sq; return o
def box(size, M, mat, bev=.05): o = obj("box", rbox(size, bev, 3), mat, True, 40); o.matrix_world = M; return o

def render3(name, spp=24, pct=100, size=(1920, 1080), bounces=4):
    cam = bpy.context.scene.camera; bpy.context.view_layer.update()
    for i, a in enumerate(ACT):
        P = a.ids() if isinstance(a, R6) else [x if isinstance(x, list) else [x] for x in a]
        for j, g in enumerate(P):
            for o in g: o.pass_index = (i+1)*64+min(j, 63)
    sc = bpy.context.scene; sc.render.resolution_x, sc.render.resolution_y = size; pts = {}
    for n, p in MARK.items(): q = world_to_camera_view(sc, cam, p); pts[n] = (q.x, 1-q.y, q.z)
    json.dump(pts, open(os.path.join(os.environ["THUMB_WORK"], name+".json"), "w"))
    vl = bpy.context.view_layer; vl.use_pass_normal = vl.use_pass_z = vl.use_pass_object_index = vl.use_pass_diffuse_color = True; T.render(name, spp, pct, (8, 90), bounces, size)
