"""Second thumbnail set: classic blocky R6 players (Studio's own head mesh, Roblox hair, painted clothing) in the game's real arena, lit like a sunny place.
1 unit = 1 stud, Z up, players face +Y. Extends ../thumblib.py (props, arena, camera)."""
import sys, os, json, struct; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.dirname(HERE)]
import thumblib as T
from thumblib import *
TEX = os.environ["R6_TEX"]; AV = os.environ["R6_AVATAR"]; HEADMESH = os.environ["R6_HEAD"]
YELLOW, PALE, PEACH, TAN, BROWN, DARK, GREY = "#F5CD30", "#F6D7B8", "#EAB892", "#C98F62", "#8A5A3C", "#5A3A28", "#A3A2A5"
NOOBLEG, NOOBBLUE = "#4B974B", "#0D69AC"

# ---- flatter plastic than the first set: no clear coat, no glow halo
_flat = T.flat
def flat(name, col, metal=0, rough=.4, coat=0, emit=0, hero=1, spec=.5, sheen=0): return _flat(name, col, metal*.55, max(rough, .42), min(coat, .06), emit, hero, .35, sheen)
T.flat = flat
T.CLASS.update(paint=(0, .45, .06), metal=(.55, .36, .05), soft=(0, .7, 0), ice=(0, .2, .3), leather=(0, .7, 0))

def img(path, colour=True):
    i = bpy.data.images.load(path, check_existing=True)
    if not colour: i.colorspace_settings.name = "Non-Color"
    return i

def soot(nt, p, src, amount):
    """Blotchy scorch over a finished colour."""
    N, L = nt.nodes, nt.links; tc = N.new("ShaderNodeTexCoord"); ns = N.new("ShaderNodeTexNoise"); ns.inputs["Scale"].default_value = 2.3; ns.inputs["Detail"].default_value = 7; L.new(tc.outputs["Object"], ns.inputs["Vector"])
    mr = N.new("ShaderNodeMapRange"); mr.inputs[1].default_value = .62-amount*.42; mr.inputs[2].default_value = .78-amount*.36; L.new(ns.outputs[0], mr.inputs[0]); mr.inputs[3].default_value = .55*amount; mr.inputs[4].default_value = .96
    mx = N.new("ShaderNodeMix"); mx.data_type = "RGBA"; L.new(mr.outputs[0], mx.inputs[0]); L.new(src, mx.inputs[6]); mx.inputs[7].default_value = lin("#17141A"); return mx.outputs[2]

def cloth(col, tex, burnt=0):
    """Skin or brick colour with a clothing strip over it."""
    def b(m, nt, p):
        N, L = nt.nodes, nt.links; c = N.new("ShaderNodeRGB"); c.outputs[0].default_value = lin(col); src = c.outputs[0]
        if tex:
            im = N.new("ShaderNodeTexImage"); im.image = img(os.path.join(TEX, tex+".png")); im.extension = "EXTEND"; uv = N.new("ShaderNodeUVMap"); uv.uv_map = "UVMap"; L.new(uv.outputs[0], im.inputs[0])
            mx = N.new("ShaderNodeMix"); mx.data_type = "RGBA"; L.new(im.outputs[1], mx.inputs[0]); L.new(src, mx.inputs[6]); L.new(im.outputs[0], mx.inputs[7]); src = mx.outputs[2]
        if burnt: src = soot(nt, p, src, burnt)
        L.new(src, p.inputs["Base Color"]); p.inputs["Roughness"].default_value = .62; p.inputs["Specular IOR Level"].default_value = .28; T.hero_aov(nt, 1)
    return material(f"cloth_{col}_{tex}_{burnt}", b)

def headmat(col, face, burnt=0, eyes=0):
    def b(m, nt, p):
        N, L = nt.nodes, nt.links; c = N.new("ShaderNodeRGB"); c.outputs[0].default_value = lin(col); src = c.outputs[0]
        if burnt: src = soot(nt, p, src, burnt)
        if face:
            tc = N.new("ShaderNodeTexCoord"); sp = N.new("ShaderNodeSeparateXYZ"); L.new(tc.outputs["Object"], sp.inputs[0]); cb = N.new("ShaderNodeCombineXYZ")
            for i, (o, a, z) in enumerate((("X", .62, -.62), ("Z", -.62, .62))):
                mr = N.new("ShaderNodeMapRange"); mr.clamp = False; mr.inputs[1].default_value = a; mr.inputs[2].default_value = z; L.new(sp.outputs[o], mr.inputs[0]); L.new(mr.outputs[0], cb.inputs[i])
            im = N.new("ShaderNodeTexImage"); im.image = img(os.path.join(TEX, f"face_{face}.png")); im.extension = "CLIP"; im.interpolation = "Cubic"; L.new(cb.outputs[0], im.inputs[0])
            gt = N.new("ShaderNodeMath"); gt.operation = "GREATER_THAN"; gt.inputs[1].default_value = .03; L.new(sp.outputs["Y"], gt.inputs[0]); mu = N.new("ShaderNodeMath"); mu.operation = "MULTIPLY"; L.new(gt.outputs[0], mu.inputs[0]); L.new(im.outputs[1], mu.inputs[1])
            mx = N.new("ShaderNodeMix"); mx.data_type = "RGBA"; L.new(mu.outputs[0], mx.inputs[0]); L.new(src, mx.inputs[6]); L.new(im.outputs[0], mx.inputs[7]); src = mx.outputs[2]
        if eyes: L.new(im.outputs[0], p.inputs["Emission Color"]); em = N.new("ShaderNodeMath"); em.operation = "MULTIPLY"; em.inputs[1].default_value = eyes; L.new(mu.outputs[0], em.inputs[0]); L.new(em.outputs[0], p.inputs["Emission Strength"])
        L.new(src, p.inputs["Base Color"]); p.inputs["Roughness"].default_value = .55; p.inputs["Specular IOR Level"].default_value = .3; T.hero_aov(nt, 1)
    return material(f"head_{col}_{face}_{burnt}_{eyes}", b)

def hairmat(i, tint, burnt=0):
    def b(m, nt, p):
        N, L = nt.nodes, nt.links; im = N.new("ShaderNodeTexImage"); im.image = img(os.path.join(AV, f"{i}.png")); uv = N.new("ShaderNodeUVMap"); uv.uv_map = "UVMap"; L.new(uv.outputs[0], im.inputs[0]); src = im.outputs[0]
        if tint:
            px = im.image.pixels[:]; k = sum(.3*px[q]+.59*px[q+1]+.11*px[q+2] for q in range(0, len(px), 4*37))/len(range(0, len(px), 4*37)); bw = N.new("ShaderNodeRGBToBW"); L.new(src, bw.inputs[0]); dv = N.new("ShaderNodeMath"); dv.operation = "DIVIDE"; dv.inputs[1].default_value = max(.02, k**2.2); L.new(bw.outputs[0], dv.inputs[0])
            pw = N.new("ShaderNodeMath"); pw.operation = "POWER"; pw.inputs[1].default_value = .8; L.new(dv.outputs[0], pw.inputs[0]); vm = N.new("ShaderNodeVectorMath"); vm.operation = "SCALE"; vm.inputs[0].default_value = lin(tint)[:3]; L.new(pw.outputs[0], vm.inputs["Scale"]); src = vm.outputs[0]
        if burnt: src = soot(nt, p, src, burnt)
        L.new(src, p.inputs["Base Color"]); p.inputs["Roughness"].default_value = .55; p.inputs["Specular IOR Level"].default_value = .3; T.hero_aov(nt, 1)
    return material(f"hair_{i}_{tint}_{burnt}", b)

# ---- geometry
_HEAD = None
def headbm():
    global _HEAD
    if _HEAD is None:
        b = open(HEADMESH, "rb").read(); i = b.index(b"\n")+1; hs, vs, fs, nv, nf = struct.unpack("<HBBII", b[i:i+12]); o = i+hs; q = o+nv*vs
        _HEAD = ([struct.unpack("<3f", b[o+k*vs:o+k*vs+12]) for k in range(nv)], [struct.unpack("<3I", b[q+k*fs:q+k*fs+12]) for k in range(nf)])
    bm = bmesh.new(); vs = [bm.verts.new((x, -z, y)) for x, y, z in _HEAD[0]]
    for f in _HEAD[1]:
        try: bm.faces.new([vs[k] for k in f])
        except ValueError: pass
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-4); return bm

SIZES = dict(torso=[(2, 2), (2, 2), (1, 2), (1, 2), (2, 1), (2, 1)], arm=[(1, 2)]*4+[(1, 1)]*2, leg=[(1, 2)]*4+[(1, 1)]*2)
def block(kind, bend=0, axis=1, stretch=1.0, bev=.07):
    """A 1- or 2-stud wide body part centred on its joint-free rest place, with strip UVs, optionally folded at the middle."""
    w, h = SIZES[kind][0]; bm = rbox((w, 1, h), bev, 3)
    if kind != "torso":
        for k in range(1, 14): bmesh.ops.bisect_plane(bm, geom=bm.verts[:]+bm.edges[:]+bm.faces[:], plane_co=(0, 0, 1-k/7), plane_no=(0, 0, 1))
    uv = bm.loops.layers.uv.new("UVMap"); W = sum(a for a, _ in SIZES[kind]); off = [sum(a for a, _ in SIZES[kind][:k]) for k in range(6)]; bm.normal_update()
    for f in bm.faces:
        n = f.normal; ax = max(range(3), key=lambda k: abs(n[k])); side = {(1, 1): 0, (1, -1): 1, (0, 1): 2, (0, -1): 3, (2, 1): 4, (2, -1): 5}[(ax, 1 if n[ax] > 0 else -1)]; fw, fh = SIZES[kind][side]
        for l in f.loops:
            x, y, z = l.vert.co; u, v = {0: (.5-x/w, z/h+.5), 1: (x/w+.5, z/h+.5), 2: (y+.5, z/h+.5), 3: (.5-y, z/h+.5), 4: (.5-x/w, y+.5), 5: (.5-x/w, y+.5)}[side]
            e = .004; l[uv].uv = ((off[side]+min(max(u, e), 1-e)*fw)/W, 1-(1-min(max(v, e), 1-e))*fh/2)
    if stretch != 1:
        for v in bm.verts: v.co.z = 1-(1-v.co.z)*stretch
    if bend:
        mid = 1-stretch; r = .34
        for v in bm.verts:
            z = v.co.z-mid; s = min(max((r-z)/(2*r), 0), 1); s = s*s*(3-2*s); a = radians(bend)*s; y = v.co.y; v.co.y = y*cos(a)-z*sin(a); v.co.z = mid+y*sin(a)+z*cos(a)
    return bm

HAIR = {"brown": 62234425, "bun": 62724852, "girl": 48474294}
def hairobj(kind, tint=None, burnt=0):
    m = json.load(open(os.path.join(AV, f"{HAIR[kind]}.json"))); sc, of, c = m["scale"], m["offset"], m["cf"]; bm = bmesh.new()
    # Head * HairAttachment(0, .6, 0) * inverse(handle attachment)
    R = Matrix(((c[3], c[4], c[5], c[0]), (c[6], c[7], c[8], c[1]), (c[9], c[10], c[11], c[2]), (0, 0, 0, 1))); M = Matrix.Translation((0, .6, 0)) @ R.inverted(); vs = []
    for p in m["v"]: q = M @ V([p[k]*sc[k]+of[k] for k in range(3)]); vs.append(bm.verts.new((q.x, -q.z, q.y)))
    uv = bm.loops.layers.uv.new("UVMap"); i = m["i"]
    for k in range(0, len(i), 6):
        try: f = bm.faces.new((vs[i[k]], vs[i[k+2]], vs[i[k+4]]))
        except ValueError: continue
        for l, t in zip(f.loops, (i[k+1], i[k+3], i[k+5])): u = m["u"][t]; l[uv].uv = (u[0], 1-u[1])
    return obj("hair", bm, hairmat(HAIR[kind], tint, burnt), True, 50)

def hatparts(kind, col="#C8332E", col2="#FFFFFF"):
    """Simple original headwear, in head space (head centre at the origin, radius .6)."""
    m, m2, out = flat("hat", col, 0, .6), flat("hat", col2, 0, .6), []
    if kind in ("cap", "capback"):
        s = 1 if kind == "cap" else -1; n = 28; prof = [(.645, .10), (.655, .28), (.60, .50), (.46, .66), (.24, .745), (.03, .76)]; out.append(obj("cap", lathe(prof, n), m, True, 60)); bm = bmesh.new(); top, bot = [], []
        for k in range(15):
            a = radians(-62+124*k/14); r0 = .60; r1 = 1.18-.16*abs(k-7)/7
            for rr, L in ((r0, top), (r1, top)): L.append(V((sin(a)*rr*(1 if rr == r0 else .86), s*cos(a)*rr, .16-(.10 if rr == r1 else 0)-.05*(sin(a)**2))))
        vt = [bm.verts.new(p) for p in top]; vb = [bm.verts.new(p-V((0, 0, .05))) for p in top]
        for k in range(14):
            q = 2*k
            for A, fl in ((vt, 0), (vb, 1)): f = [A[q], A[q+2], A[q+3], A[q+1]]; bm.faces.new(f[::-1] if fl else f)
            bm.faces.new((vt[q+1], vt[q+3], vb[q+3], vb[q+1]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); out.append(obj("brim", bm, m2 if col2 != "#FFFFFF" else m, True, 40)); b = lathe([(.02, .75), (.07, .755), (.07, .79), (.02, .80)], 12); out.append(obj("btn", b, m2))
    if kind == "beanie": out += [obj("bn", lathe([(.655, .02), (.69, .05), (.69, .27), (.655, .30)], 36), m2, True, 40), obj("bt", lathe([(.65, .28), (.645, .44), (.56, .64), (.38, .78), (.16, .85), (.02, .86)], 36), m, True, 60)]
    if kind == "band": out.append(obj("bd", lathe([(.612, .20), (.632, .22), (.632, .40), (.612, .42)], 36), m, True, 40))
    if kind == "phones":
        bm = bmesh.new(); P = arc_pts((0, 0, .02), (1, 0, 0), (0, 0, 1), .72, 8, 172, 20); prev = None
        for p in P:
            d = V((p.x, 0, p.z-.02)).normalized(); ring = [bm.verts.new(p+d*a+V((0, b, 0))) for a, b in ((-.045, -.11), (.045, -.11), (.045, .11), (-.045, .11))]
            if prev: [bm.faces.new((prev[j], prev[(j+1) % 4], ring[(j+1) % 4], ring[j])) for j in range(4)]
            prev = ring
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); out.append(obj("arc", bm, m, True, 40))
        for s in (-1, 1): b = lathe([(.05, 0), (.27, .01), (.30, .05), (.30, .16), (.24, .22), (.03, .23)], 24); o = obj("cup", b, m2 if s else m, True, 40); o.matrix_world = Matrix.Translation((s*.59, 0, .02)) @ Matrix.Rotation(radians(90*s), 4, "Y"); out.append(o)
    if kind == "crown":
        g = flat("gold", "#F7B718", .7, .35); bm = bmesh.new(); n = 40; A = []; 
        for k in range(n): a = 2*pi*k/n; h = .86 if k % 8 == 4 else .56+.0*k; h = .56+.32*max(0, 1-abs((k % 8)-4)/4); A.append([bm.verts.new((cos(a)*r, sin(a)*r, z)) for r, z in ((.56, .34), (.58, h), (.52, h), (.50, .34))])
        for k in range(n):
            for j in range(4): bm.faces.new((A[k][j], A[(k+1) % n][j], A[(k+1) % n][(j+1) % 4], A[k][(j+1) % 4]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); out.append(obj("crown", bm, g, True, 30))
        for k in range(5): a = 2*pi*(8*k+4)/40; bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=2, radius=.07); o = obj("gem", bm, flat("gem", RED, 0, .3)); o.location = (cos(a)*.56, sin(a)*.56, .92); out.append(o)
    if kind == "tophat": out += [obj("th", lathe([(.95, .36), (.97, .38), (.95, .42), (.56, .43), (.55, .60)], 40), m, True, 30), obj("tb", lathe([(.56, .42), (.565, .58)], 40), m2, True, 30), obj("tt", lathe([(.55, .57), (.58, 1.28), (.57, 1.30), (.02, 1.30)], 40), m, True, 30)]
    if kind == "box":
        k = flat("card", "#B98A56", 0, .85); o = obj("bx", rbox((1.42, 1.42, 1.36), .02, 1), k, False); out.append(o)
    return out

PIV = dict(armL=V((-1.22, 0, 3.55)), armR=V((1.22, 0, 3.55)), legL=V((-.5, 0, 2)), legR=V((.5, 0, 2)), neck=V((0, 0, 4.0)))
CEN = dict(armL=V((-1.5, 0, 3)), armR=V((1.5, 0, 3)), legL=V((-.5, 0, 1)), legR=V((.5, 0, 1)))
class R6:
    """skin colour, face, shirt/pants strips (or solid part colours for a noob), hair or hat."""
    def __init__(s, skin=YELLOW, face="smile", shirt=None, pants=None, hair=None, tint=None, hats=(), torso=None, legs=None, burnt=0, eyes=0):
        s.skin, s.burnt = skin, burnt; s.C = dict(torso=(torso or skin, shirt and shirt+"_torso"), arm=(skin, shirt and shirt+"_arm"), leg=(legs or skin, pants and pants+"_leg")); s.face = face; s.o = {}; s.headO = []
        s.root = Matrix(); s.G = {}; h = obj("head", headbm(), headmat(skin, face, burnt, eyes), True, 60); s.headO.append((h, Matrix()))
        if hair: o = hairobj(hair, tint, burnt); s.headO.append((o, Matrix.Translation((0, -.05, .17)) if hair == "bun" else Matrix()))
        for k in hats:
            k = (k,) if isinstance(k, str) else k
            up = {"cap": Matrix.Translation((0, 0, .27)) @ Matrix.Rotation(radians(5), 4, "X") @ Matrix.Diagonal((1.02, 1.02, .62, 1)), "capback": Matrix.Translation((0, 0, .24)) @ Matrix.Diagonal((1.02, 1.02, .66, 1)), "beanie": Matrix.Translation((0, 0, .27)) @ Matrix.Diagonal((1, 1, .74, 1)), "band": Matrix.Translation((0, 0, .08))}.get(k[0], Matrix())
            for o in hatparts(*k): s.headO.append((o, up @ (o.matrix_world.copy() if o.matrix_world != Matrix() else Matrix.LocRotScale(o.location, o.rotation_euler, None))))
    def pose(s, loc=(0, 0, 0), rot=(0, 0, 0), scale=1.0, neck=(0, 0, 0), armL=(0, 0, 0), armR=(0, 0, 0), legL=(0, 0, 0), legR=(0, 0, 0), bAL=0, bAR=0, bLL=0, bLR=0, head=1.0, piv=(0, 0, 3)):
        """Degrees about the rest axes (+X right, +Y forward, +Z up). Positive arm/leg X swings it forward. bXX folds elbow (forward) / knee (back). loc = where `piv` goes."""
        E = lambda r: Euler([radians(a) for a in r], "XYZ").to_matrix().to_4x4()
        s.root = Matrix.Translation(V(loc)) @ E(rot) @ Matrix.Diagonal((scale,)*3+(1,)) @ Matrix.Translation(-V(piv)); s.put("torso", "torso", s.root @ Matrix.Translation((0, 0, 3)))
        for k, r, b in (("armL", armL, bAL), ("armR", armR, bAR), ("legL", legL, -bLL), ("legR", legR, -bLR)): p = PIV[k]; s.put(k, k[:3], s.root @ Matrix.Translation(p) @ E(r) @ Matrix.Translation(CEN[k]-p), b)
        p = PIV["neck"]; s.H = s.root @ Matrix.Translation(p) @ E(neck) @ Matrix.Diagonal((head,)*3+(1,)) @ Matrix.Translation((0, 0, .58))
        for o, r in s.headO: o.matrix_world = s.H @ r
        return s
    def put(s, key, kind, M, bend=0, stretch=1.0):
        old = s.o.pop(key, None)
        if old: bpy.data.objects.remove(old)
        c, t = s.C[kind]; o = obj("R6_"+key, block(kind, bend, stretch=stretch), cloth(c, t, s.burnt), True, 40); o.matrix_world = M; s.o[key] = o; return o
    def reach(s, n, target, pole=(0, -.2, -1), world=False, maxs=1.35, grip=.12):
        """Bend arm n so the end of its block sits on target (avatar space unless world). pole = where the elbow points."""
        t = s.root.inverted() @ V(target) if world else V(target); k = "arm"+n; S = PIV[k]; c = CEN[k]; d = t-S; L = max(d.length, .3); st = 1.0
        def tip(b, st):                                        # block tip in rest space, for elbow fold b
            mid = V((c.x, 0, c.z+1-st)); q = V((0, 0, -(st-grip))); a = radians(b); return mid+V((0, -q.z*sin(a), q.z*cos(a)))
        if L >= (tip(0, 1)-S).length: st = min(maxs, L/(tip(0, 1)-S).length); b = 0
        else:
            lo, hi = 0, 140
            for _ in range(24):
                m = (lo+hi)/2
                if (tip(m, 1)-S).length > L: lo = m
                else: hi = m
            b = (lo+hi)/2
        g = tip(b, st)-S; e = V((c.x, 0, c.z+1-st))-S; d.normalize(); w = V(pole); w = w-d*w.dot(d); w = w.normalized() if w.length > 1e-4 else V((0, -1, 0)); g0 = g.normalized()
        e0 = V((0, -1, 0)); e0 = (e0-g0*e0.dot(g0)).normalized(); A = Matrix((e0.cross(g0), e0, g0)).transposed(); B = Matrix((w.cross(d), w, d)).transposed(); R = (B @ A.transposed()).to_4x4()
        s.put(k, "arm", s.root @ Matrix.Translation(S) @ R @ Matrix.Translation(c-S), b, st); return s
    def world(s, p): return s.root @ V(p)

def grip(av, h, at, shaft, face, scale=1.0, hands=(("R", 0), ("L", -1.3)), world=False, poles={}):
    """Hammer h with shaft z=0 at `at`; shaft and face are directions. hands = (side, z along the shaft)."""
    z = V(shaft).normalized(); y = V(face); y = (y-z*y.dot(z)).normalized(); R = Matrix((y.cross(z), y, z)).transposed().to_4x4(); M = Matrix.Translation(V(at)) @ R @ Matrix.Diagonal((scale,)*3+(1,))
    if not world: M = av.root @ M
    h.place(M)
    for n, hz in hands: av.reach(n, M @ V((0, 0, hz)), world=True, **({"pole": poles[n]} if n in poles else {}))
    return M

_bomb = T.bomb
def bomb(lit=12, hero=1, heat=1.5, color=None):
    """The v3 bomb with a warm spark that keeps its colour."""
    b = _bomb(lit, hero, heat, color)
    for o, _ in b.objs:
        if o.name.startswith("spark"): o.data.materials[0] = glow("#FFC426", 1.6, hero)
    return b

# ---- places and light
def sky(top="#2C7BE5", mid="#7FC0F5", low="#DDF0FB", clouds=.55, s=1.0, seed=0, scale=1.0):
    """Blue gradient with soft noise clouds, seen by the camera; plain gradient for lighting."""
    w = bpy.data.worlds.new("Sky"); bpy.context.scene.world = w; w.use_nodes = True; N, L = w.node_tree.nodes, w.node_tree.links; N.clear(); tc = N.new("ShaderNodeTexCoord"); sp = N.new("ShaderNodeSeparateXYZ"); L.new(tc.outputs["Generated"], sp.inputs[0])
    rp = N.new("ShaderNodeValToRGB"); L.new(sp.outputs["Z"], rp.inputs[0]); R = rp.color_ramp; R.elements[0].position = 0; R.elements[0].color = lin(low); R.elements[1].position = .62; R.elements[1].color = lin(top); e = R.elements.new(.16); e.color = lin(mid); src = rp.outputs[0]
    if clouds:
        dv = N.new("ShaderNodeMath"); dv.operation = "ADD"; dv.inputs[1].default_value = .18; L.new(sp.outputs["Z"], dv.inputs[0]); cb = N.new("ShaderNodeCombineXYZ")
        for i, a in enumerate("XY"): q = N.new("ShaderNodeMath"); q.operation = "DIVIDE"; L.new(sp.outputs[a], q.inputs[0]); L.new(dv.outputs[0], q.inputs[1]); L.new(q.outputs[0], cb.inputs[i])
        cb.inputs[2].default_value = seed*3.7; ns = N.new("ShaderNodeTexNoise"); ns.inputs["Scale"].default_value = 1.15*scale; ns.inputs["Detail"].default_value = 8; ns.inputs["Roughness"].default_value = .52; L.new(cb.outputs[0], ns.inputs["Vector"])
        mr = N.new("ShaderNodeMapRange"); mr.interpolation_type = "SMOOTHSTEP"; mr.inputs[1].default_value = .66-clouds*.2; mr.inputs[2].default_value = .80-clouds*.2; L.new(ns.outputs[0], mr.inputs[0]); mx = N.new("ShaderNodeMix"); mx.data_type = "RGBA"; L.new(mr.outputs[0], mx.inputs[0]); L.new(src, mx.inputs[6]); mx.inputs[7].default_value = lin("#FFFFFF"); src = mx.outputs[2]
    b = N.new("ShaderNodeBackground"); b.inputs[1].default_value = s; L.new(src, b.inputs[0]); o = N.new("ShaderNodeOutputWorld"); L.new(b.outputs[0], o.inputs[0]); return w

def sun(rot=(48, 0, -35), power=3.6, col="#FFF1D6", soft=1.2):
    d = bpy.data.lights.new("Sun", "SUN"); d.energy = power; d.angle = radians(soft); d.color = lin(col)[:3]; o = link(bpy.data.objects.new("Sun", d)); o.rotation_euler = [radians(a) for a in rot]; return o

def studs(col, z=0, size=400, tile=1.0, loc=(0, 0), rot=None, dims=None, tint2=None):
    """Classic studded plate: bump + baked shading from a one-stud tile, slight colour change from plate to plate."""
    def b(m, nt, p):
        N, L = nt.nodes, nt.links; tc = N.new("ShaderNodeTexCoord"); mp = N.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (1/tile,)*3; L.new(tc.outputs["Object"], mp.inputs[0]); im = N.new("ShaderNodeTexImage"); im.image = img(os.path.join(TEX, "stud.png")); im.projection = "BOX"; L.new(mp.outputs[0], im.inputs[0])
        h = N.new("ShaderNodeTexImage"); h.image = img(os.path.join(TEX, "stud_h.png"), False); h.projection = "BOX"; L.new(mp.outputs[0], h.inputs[0]); bp = N.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = .55; bp.inputs["Distance"].default_value = .12*tile; L.new(h.outputs[0], bp.inputs["Height"]); L.new(bp.outputs[0], p.inputs["Normal"])
        mx = N.new("ShaderNodeMix"); mx.data_type = "RGBA"; mx.blend_type = "MULTIPLY"; mx.inputs[0].default_value = 1; mx.inputs[6].default_value = lin(col); L.new(im.outputs[0], mx.inputs[7]); L.new(mx.outputs[2], p.inputs["Base Color"]); p.inputs["Roughness"].default_value = .6; p.inputs["Specular IOR Level"].default_value = .3; T.hero_aov(nt, 0)
    bm = bmesh.new()
    if dims: bmesh.ops.create_cube(bm, size=1); [setattr(v, "co", V((v.co.x*dims[0], v.co.y*dims[1], v.co.z*dims[2]))) for v in bm.verts]
    else: bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=size/2)
    o = obj("studs", bm, material(f"studs_{col}_{tile}", b), False); o.location = (*loc, z)
    if rot: o.rotation_euler = [radians(a) for a in rot]
    return o

DAY = {"BR_Floor_Orange": ("#F08A4B", 0, .6), "BR_Floor_Blue": ("#4AA6EA", 0, .6), "BR_ArenaFloor": ("#8791A8", 0, .6), "BR_DarkStructural": ("#5A6784", 0, .5), "BR_SteelGrey": ("#A9B4C9", 0, .5), "BR_PaintedMetal_WarmWhite": ("#F4F1E8", 0, .5)}
TURN = Matrix.Rotation(radians(90), 4, "Z")                      # blue half ahead of the camera
def court(dist=0, turn=TURN, glow_s=1.2, full=False, hide=(), look=None):
    return arena("presses", glow_s, hide=tuple(hide) if full else ("Wall", "Pylon", "Flood", "Trim", *hide), skip_colls=("RectHallReference",) if full else ("RectHallReference", "Gantry", "Surround"), M=Matrix.Translation((0, dist, 0)) @ turn, look_over=look or DAY)

def shot(name, spp=48, pct=100, mist=(8, 90), bounces=4, normals=False, size=(1920, 1080)):
    if "--frame" in sys.argv: return
    vl = bpy.context.view_layer; vl.use_pass_normal = normals; vl.use_pass_z = normals; T.render(name, spp, pct, mist, bounces, size)

def arg(n, d, t=int): return t(sys.argv[sys.argv.index(n)+1]) if n in sys.argv else d
