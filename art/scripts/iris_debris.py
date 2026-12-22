"""Debris for the "exposed" iris: a 4x4 sprite atlas (1024, 256 px cells, straight alpha, colour bled under the edges).
Row 1 gold bolt at four angles, row 2 ivory lip chips, row 3 torn shell chips, row 4 two shells with a snapped fuse, nut, curl.
Run: blender -b --factory-startup -P art/scripts/iris_debris.py [-- <samples> <work dir>]   -> art/exports/iris/debris.png"""
import bpy, bmesh, math, struct, sys, tempfile, zlib
import numpy as np
from pathlib import Path
from mathutils import Euler, Matrix, Vector

ART = Path(__file__).resolve().parents[1]
ARGS = sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
SAMPLES = int(ARGS[0]) if ARGS else 32
WORK = Path(ARGS[1]) if len(ARGS) > 1 else Path(tempfile.mkdtemp(prefix="iris_debris_"))
CELL, FILL = 256, 218                # px: the cell, and the longest side of what is in it
PPU = 120                            # height field samples per unit

def lin(h):
    c = np.array([int(h[i:i+2], 16)/255 for i in (1, 3, 5)]); return np.where(c > .04045, ((c+.055)/1.055)**2.4, c/12.92)
INK0, INK1, IVORY, GOLD, AMBER, WARM, VOID, STEEL = map(lin, ("#171930", "#363C66", "#F2EBDD", "#FFD23F", "#FFB020", "#FFF4D6", "#0E0F1C", "#C9C2B4"))

# ---------------------------------------------------------------- materials
def material(name, col=None, metal=0., rough=.4, emit=None):
    """col None: colour, metal, roughness and glow come from the mesh's own attributes."""
    m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; b = t.nodes["Principled BSDF"]
    b.inputs["Coat Weight"].default_value = .2; b.inputs["Coat Roughness"].default_value = .15; b.inputs["Emission Strength"].default_value = 1
    if col is not None:
        b.inputs["Base Color"].default_value = (*col, 1); b.inputs["Metallic"].default_value = metal; b.inputs["Roughness"].default_value = rough
        b.inputs["Emission Color"].default_value = (*(emit if emit is not None else (0, 0, 0)), 1)
        return m
    def at(n): a = t.nodes.new("ShaderNodeAttribute"); a.attribute_name = n; return a.outputs["Color"]
    s = t.nodes.new("ShaderNodeSeparateColor"); t.links.new(at("prm"), s.inputs[0]); t.links.new(at("col"), b.inputs["Base Color"])
    t.links.new(s.outputs[0], b.inputs["Metallic"]); t.links.new(s.outputs[1], b.inputs["Roughness"]); t.links.new(at("emi"), b.inputs["Emission Color"])
    return m

# ---------------------------------------------------------------- chips: a height field on a tagged outline
def jag(a, b, key, amp, n):
    """A tear from a to b: a few big teeth."""
    a, b = np.array(a, float), np.array(b, float); g = np.random.default_rng(key); t = np.linspace(0, 1, n+1)
    t[1:-1] += g.uniform(-.25, .25, n-1)/n; d = b-a; nrm = np.array([-d[1], d[0]])/np.hypot(*d)
    o = np.where(np.arange(n+1) % 2, 1, -1)*g.choice([.35, .8, 1.2], n+1)*amp; o[[0, -1]] = 0
    return a+d*t[:, None]+nrm*o[:, None]

def dist(X, Y, P):
    best = np.full(X.shape, 1e9)
    for a, b in zip(P, P[1:]):
        e = b-a; t = np.clip(((X-a[0])*e[0]+(Y-a[1])*e[1])/max(e@e, 1e-12), 0, 1); best = np.minimum(best, np.hypot(X-a[0]-t*e[0], Y-a[1]-t*e[1]))
    return best

def chip(edges, lip=.0, step=.0, hot=.1, bow=.12, groove=None, thick=.26):
    """edges: [(points, 'cut' | 'lip' | 'torn')], counter-clockwise. lip: width of the ivory rim along 'lip' edges.
    hot: how far the gold glow reaches in from a tear. groove: a channel (a, b, half width) for a fuse."""
    P = [(np.array(p, float), t) for p, t in edges]; poly = np.vstack([p for p, _ in P]); lo, hi = poly.min(0)-.03, poly.max(0)+.03; h = 1/PPU
    X, Y = np.meshgrid(np.arange(lo[0], hi[0]+h, h), np.arange(lo[1], hi[1]+h, h), indexing="ij"); d = {}
    for p, t in P: d[t] = np.minimum(d.get(t, 9.), dist(X, Y, p))
    ins = np.zeros(X.shape, bool)
    for a, b in zip(poly, np.roll(poly, -1, 0)): ins ^= ((a[1] > Y) != (b[1] > Y)) & (X < (b[0]-a[0])*(Y-a[1])/((b[1]-a[1]) or 1e-9)+a[0])
    s = np.where(ins, 1, -1); D = s*np.minimum(np.minimum(d.get("cut", 9.), d.get("lip", 9.)), d.get("torn", 9.)); far = np.full(X.shape, 9.)
    tear = d.get("torn", far)
    bevel = lambda x, w: np.sin(np.clip(x/w, 0, 1)*math.pi/2)
    z = .13*bevel(D, .1); ink = np.minimum(s*d["lip"]-lip, D) if lip and "lip" in d else (D if lip == 0 else -far)
    z += .12*bevel(ink, .09); g = np.clip((Y-lo[1])/(hi[1]-lo[1]), 0, 1)[..., None]
    paint = (ink > 0) | (lip == 0); col = np.where(paint[..., None], INK0*(1-g)+INK1*g, IVORY); rough = np.where(paint, .32, .42); metal = np.where(paint, .2, 0.)
    worn = (ink > 0) & (ink < .06); col[worn] = col[worn]*.5+INK1*1.5*.5          # the paint is worn pale on its edges
    if lip > 0:
        gap = np.abs(ink-.0) < .022; z[gap] -= .05; col[gap] = VOID
    if step:
        up = np.minimum(ink-step, tear-.12); z += .1*bevel(up, .08); e = (up > 0) & (up < .05); col[e] = col[e]*.5+INK1*1.5*.5
    if groove:
        a, b, w = np.array(groove[0]), np.array(groove[1]), groove[2]; c = w-dist(X, Y, np.stack([a, b])); z -= .16*bevel(c, .07)*(c > 0); m = c > 0; col[m] = VOID; rough[m] = .8
    emi = np.zeros(col.shape)
    if "torn" in d:                                                            # bare bright metal, then the heat in it
        m = (tear < .07) & (D > -h); col[m] = GOLD*.45 if hot else STEEL; metal[m] = 0; t = np.where(D > -h, np.clip(1-tear/max(hot, 1e-3), 0, 1), 0)[..., None] if hot else 0*z[..., None]
        emi = AMBER*t**1.1*.75+GOLD*t**3*.35
    bend = -bow*((X-X.mean())**2+(Y-Y.mean())**2)+.09*np.exp(-tear/.22)
    # Snap the staircase onto the outline, so the silhouette is clean, and drop a wall to a flat back.
    gx, gy = np.gradient(D, h); n = np.maximum(np.hypot(gx, gy), .3); keep = D > -.9*h; edge = keep & (D < .4*h); mv = np.where(edge, -D/n, 0); X, Y = X+gx*mv, Y+gy*mv
    back = bend-thick; z = np.where(edge, bend-.02, z+bend)
    q = keep[:-1, :-1] & keep[1:, :-1] & keep[1:, 1:] & keep[:-1, 1:]; used = np.zeros(X.shape, bool)
    for a in (slice(None, -1), slice(1, None)):
        for b in (slice(None, -1), slice(1, None)): used[a, b] |= q
    k = int(used.sum()); idx = np.full(X.shape, -1); idx[used] = np.arange(k); F = np.stack([idx[:-1, :-1][q], idx[1:, :-1][q], idx[1:, 1:][q], idx[:-1, 1:][q]], -1)
    V = np.stack([X[used], Y[used], z[used]], -1); B = np.stack([X[used], Y[used], back[used]], -1)
    count = {}
    for f in F:
        for a, b in zip(f, np.roll(f, -1)): count[(a, b)] = 1
    wall = [(b, a, a+k, b+k) for a, b in count if (b, a) not in count]
    F = np.vstack([F, F[:, ::-1]+k, np.array(wall)]); me = bpy.data.meshes.new("chip"); me.vertices.add(2*k); me.vertices.foreach_set("co", np.vstack([V, B]).astype(np.float32).ravel())
    me.loops.add(F.size); me.loops.foreach_set("vertex_index", F.astype(np.int32).ravel()); me.polygons.add(len(F)); me.polygons.foreach_set("loop_start", np.arange(0, F.size, 4, dtype=np.int32))
    me.update(calc_edges=True); me.polygons.foreach_set("use_smooth", np.r_[np.ones(len(F)-len(wall), bool), np.zeros(len(wall), bool)])
    def attr(name, a, under=1.):         # under: the same again for the back, so a broken edge cools towards it
        a = np.vstack([a[used], a[used]*under]); at = me.attributes.new(name, "FLOAT_COLOR", "POINT"); at.data.foreach_set("color", np.c_[a, np.ones(len(a))].astype(np.float32).ravel())
    attr("col", col, .8); attr("emi", emi, AMBER*.45); attr("prm", np.stack([metal, rough, 0*metal], -1)); me.materials.append(M["chip"]); return link(me)

# ---------------------------------------------------------------- hard parts
def link(me): o = bpy.data.objects.new(me.name, me); bpy.context.scene.collection.objects.link(o); return o
def solid(bm, name, mat, bev=.03):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); me.materials.append(M[mat]); o = link(me)
    for p in me.polygons: p.use_smooth = True
    b = o.modifiers.new("b", "BEVEL"); b.width = bev; b.segments = 4; b.limit_method = "ANGLE"; b.angle_limit = math.radians(40)
    o.modifiers.new("n", "WEIGHTED_NORMAL").keep_sharp = True; return [o]
def drum(bm, r, z0, z1, n, r2=None): bmesh.ops.create_cone(bm, cap_ends=True, segments=n, radius1=r, radius2=r2 or r, depth=z1-z0, matrix=Matrix.Translation((0, 0, (z0+z1)/2)))

def bolt():
    """The Blast Guard's bolt, stubbier: hex head, washer, four fat turns of thread."""
    bm = bmesh.new(); drum(bm, .42, 0, .1, 40); drum(bm, .31, .1, .36, 6, .29); drum(bm, .15, -.86, 0, 24)
    for i in range(4): drum(bm, .15, -.24-i*.18, -.15-i*.18, 24, .215); drum(bm, .215, -.15-i*.18, -.11-i*.18, 24, .16)
    return solid(bm, "bolt", "gold")
def nut():
    bm = bmesh.new(); ring = lambda r, z, n, off=0: [bm.verts.new((r*math.cos(2*math.pi*i/n+off), r*math.sin(2*math.pi*i/n+off), z)) for i in range(n)]
    n = 36; hexr = lambda i: .5*math.cos(math.pi/6)/math.cos((2*math.pi*i/n) % (math.pi/3)-math.pi/6)
    hexa = lambda z: [bm.verts.new((hexr(i)*math.cos(2*math.pi*i/n), hexr(i)*math.sin(2*math.pi*i/n), z)) for i in range(n)]
    loops = [hexa(-.17), hexa(.17), ring(.27, .17, n), ring(.23, .12, n), ring(.23, -.12, n), ring(.27, -.17, n)]
    for a, b in zip(loops, loops[1:]+loops[:1]):
        for i in range(n): bm.faces.new((a[i], a[(i+1) % n], b[(i+1) % n], b[i]))
    return solid(bm, "nut", "gold", .025)
def fuse(a, b, r=.17, key=1):
    """A bar of the fuse from a (rounded) to b (snapped), lying along the plate."""
    a, b = Vector(a), Vector(b); d = b-a; L = d.length; rot = d.to_track_quat("Z", "Y").to_matrix(); g = np.random.default_rng(key); n = 28; bm = bmesh.new(); rings = []
    prof = [(r*math.sin(t), r*(1-math.cos(t))) for t in np.linspace(.15, math.pi/2, 7)]+[(r, L*.5), (r, L-.1)]
    for q, z in prof: rings.append([bm.verts.new(a+rot @ Vector((q*math.cos(2*math.pi*i/n), q*math.sin(2*math.pi*i/n), z))) for i in range(n)])
    j = np.interp(np.arange(n), np.arange(0, n+1, 4), np.r_[(t := g.uniform(-.1, .16, 7)), t[0]])
    for q in (r, r*.55): rings.append([bm.verts.new(a+rot @ Vector((q*math.cos(2*math.pi*i/n), q*math.sin(2*math.pi*i/n), L+j[i]*(q/r)))) for i in range(n)])
    for x, y in zip(rings, rings[1:]):
        for i in range(n): bm.faces.new((x[i], x[(i+1) % n], y[(i+1) % n], y[i]))
    bm.faces.new(rings[0][::-1]); bm.faces.new(rings[-1]); return solid(bm, "fuse", "fuse", .012)
def curl():
    """A sliver of the casing, peeled off by the blow: painted outside, bare inside, still hot along its tear."""
    out = []; n = 60
    for mat, off, edge in (("shell", .0, 0), ("steel", -.07, 0), ("hot", -.035, 1)):
        bm = bmesh.new(); rows = []
        for i in range(n+1):
            t = i/n; a = 2.2-t*5.6; r = .62-.40*t; w = (.30*(1-t)**.7+.045)*(1+.10*math.sin(t*23)*(t < .9)); y = -.10+.32*t
            p = lambda rr, v: bm.verts.new(((rr)*math.cos(a), y+v, rr*math.sin(a)))
            rows.append((p(r+off+.035, w), p(r+off+.035, w+.05), p(r+off-.035, w+.05), p(r+off-.035, w)) if edge else (p(r+off, -w), p(r+off, w), p(r+off-.07, w), p(r+off-.07, -w)))
        for x, y in zip(rows, rows[1:]):
            for k in range(4): bm.faces.new((x[k], x[(k+1) % 4], y[(k+1) % 4], y[k]))
        bm.faces.new(rows[0]); bm.faces.new(rows[-1][::-1]); out += solid(bm, "curl", mat, .012)
    return out

# ---------------------------------------------------------------- the sixteen
def arc(r, a0, a1, n=18, c=(0, 0)): return [(c[0]+r*math.cos(math.radians(a)), c[1]+r*math.sin(math.radians(a))) for a in np.linspace(a0, a1, n)]
def lips():
    a, b = arc(2.6, 70, 110, c=(0, -2.2)), arc(1.95, 109, 72, c=(0, -2.2))      # a length of the rim, snapped at both ends
    yield [(a, "cut"), (jag(a[-1], b[0], 3, .10, 4), "torn"), (b, "cut"), (jag(b[-1], a[0], 5, .10, 4), "torn")], {}, (-24, 20, 18)
    yield [([(.7, -.55), (.75, .3), (.45, .62), (-.35, .62)], "cut"), (jag((-.35, .62), (-.72, -.18), 8, .12, 4), "torn"), (jag((-.72, -.18), (.7, -.55), 12, .13, 5), "torn")], {}, (22, 24, -12)
    yield [([(.85, -.2), (.8, .5), (-.55, .55)], "lip"), (jag((-.55, .55), (-.8, -.45), 21, .11, 4), "torn"), (jag((-.8, -.45), (.85, -.2), 14, .12, 5), "torn")], dict(lip=.42, hot=.07), (-20, -26, 24)
    yield [([(.42, -.75), (.42, .5)], "cut"), (jag((.42, .5), (-.1, .92), 31, .06, 3), "torn"), ([(-.1, .92), (-.36, .4), (-.36, -.45)], "cut"), (jag((-.36, -.45), (.42, -.75), 34, .1, 3), "torn")], {}, (24, -28, -34)
def shells():
    yield [([(.85, .1), (.62, .62), (-.45, .7)], "cut"), (jag((-.45, .7), (-.85, -.3), 41, .1, 3), "torn"), (jag((-.85, -.3), (.85, .1), 43, .13, 4), "torn")], dict(step=.26, hot=.16), (-22, 22, 10)
    yield [([(.8, -.55), (.86, .05)], "cut"), ([(.86, .05), (.1, .42), (.02, .8), (-.42, .3), (-.9, .12)], "torn"), ([(-.9, .12), (-.8, -.5), (.8, -.55)], "cut")], dict(step=.2, hot=.17), (-22, -18, -8)
    yield [([(.95, -.35), (.95, .3)], "cut"), (jag((.95, .3), (-.95, .45), 61, .12, 5), "torn"), (jag((-.95, .45), (-.6, -.5), 63, .1, 3), "torn"), ([(-.6, -.5), (.95, -.35)], "cut")], dict(step=.2, hot=.16), (-26, -20, 28)
    yield [([(.2, -.95), (.52, -.1), (.3, .12), (.42, .72), (.05, .95)], "torn"), ([(.05, .95), (-.42, .55), (-.42, -.3)], "cut"), ([(-.42, -.3), (-.12, -.42), (.2, -.95)], "torn")], dict(hot=.15), (18, 30, -24)
def fused():
    yield [([(-.95, -.55), (.3, -.62)], "lip"), (jag((.3, -.62), (.42, .62), 81, .13, 4), "torn"), ([(.42, .62), (-.7, .62), (-.95, .32)], "cut")], dict(lip=.24, hot=.15, groove=((-.66, .12), (1.2, .12), .23)), (-24, -16, 14), ((-.68, .12, .2), (.82, .14, .23))
    yield [([(-.2, .72), (-.85, .45), (-.85, -.5)], "cut"), ([(-.85, -.5), (-.3, -.72), (.1, -.52), (.5, -.62), (.42, -.2), (.62, .12), (.28, .3), (.22, .7), (-.2, .72)], "torn")], dict(hot=.14, groove=((-.55, -.12), (1.2, .1), .23)), (-24, -18, -26), ((-.56, -.12, .2), (.80, .06, .23))
def items():
    for a in ((78, 22, 35), (-62, 34, -30), (38, -38, 10), (-112, -28, 60)): yield bolt(), a
    for e, k, a in lips(): yield [chip(e, **{"lip": 9, "hot": .055, **k})], a
    for e, k, a in shells(): yield [chip(e, **k)], a
    for i, (e, k, a, (p, q)) in enumerate(fused()): yield [chip(e, **k)]+fuse(p, q, key=i+3), a
    yield nut(), (-38, 26, 12)
    yield curl(), (24, -26, 20)

# ---------------------------------------------------------------- render
def area(at, energy, size, col):
    l = bpy.data.lights.new("l", "AREA"); l.energy = energy; l.size = size; l.color = col; o = bpy.data.objects.new("l", l); o.location = at
    o.rotation_euler = (-Vector(at)).to_track_quat("-Z", "Y").to_euler(); bpy.context.scene.collection.objects.link(o)
def stage():
    bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam; cam.location = (0, 0, 20); cam.data.type = "ORTHO"; cam.data.ortho_scale = 2
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; t = w.node_tree      # cool sky above, warm floor below, for the metal to reflect
    c, s, m, r = (t.nodes.new("ShaderNode"+n) for n in ("TexCoord", "SeparateXYZ", "MapRange", "ValToRGB")); bg = t.nodes["Background"]; m.inputs[1].default_value = -1
    for a, b in ((c.outputs["Generated"], s.inputs[0]), (s.outputs["Y"], m.inputs[0]), (m.outputs[0], r.inputs[0]), (r.outputs[0], bg.inputs[0])): t.links.new(a, b)
    e = r.color_ramp.elements; e[0].color = (.55, .30, .09, 1); e[1].color = (.66, .76, 1, 1); e.new(.48).color = (.13, .13, .24, 1); bg.inputs[1].default_value = .7
    area((-1.5, 6, 6), 520, 4, (.80, .87, 1)); area((-6, -4.5, 3.2), 620, 2.2, (1, .72, .36)); area((5, 1, 5), 90, 3, (.85, .88, 1)); area((-2, 3, 11), 420, 5, (1, .97, .92))
    sc.render.engine = "CYCLES"; sc.cycles.samples = SAMPLES; sc.cycles.use_denoising = True; sc.cycles.max_bounces = 4; sc.render.film_transparent = True; sc.cycles.filter_width = 1.2
    sc.view_settings.view_transform = "Standard"; sc.render.resolution_x = sc.render.resolution_y = CELL*2; f = sc.render.image_settings; f.file_format = "PNG"; f.color_mode = "RGBA"
    return sc, dict(chip=material("chip"), gold=material("gold", GOLD, .72, .24, GOLD*.05), fuse=material("fuse", GOLD, 0, .35, AMBER*.42+GOLD*.2), shell=material("shell", INK1*.9, .2, .32),
                    steel=material("steel", STEEL, .5, .35), hot=material("hot", GOLD, 0, .4, AMBER*.5+GOLD*.35))

def fit(objs, turn):
    """Turn the object, then centre it and scale it to fill the cell."""
    R = Euler([math.radians(a) for a in turn]).to_matrix().to_4x4(); bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get(); P = []
    for o in objs:
        me = o.evaluated_get(dg).data; v = np.empty(len(me.vertices)*3); me.vertices.foreach_get("co", v); P.append(v.reshape(-1, 3) @ np.array(R.to_3x3()).T)
    P = np.vstack(P); lo, hi = P.min(0), P.max(0); k = 2*FILL/CELL/max((hi-lo)[:2]); M4 = Matrix.Scale(k, 4) @ Matrix.Translation(-Vector((lo+hi)/2)) @ R
    for o in objs: o.matrix_world = M4

def half(a):                         # 2x down, colour weighted by alpha
    p = np.concatenate([a[..., :3]*a[..., 3:], a[..., 3:]], -1); p = (p[::2, ::2]+p[1::2, ::2]+p[::2, 1::2]+p[1::2, 1::2])/4
    return np.concatenate([p[..., :3]/np.maximum(p[..., 3:], 1e-4), p[..., 3:]], -1)
def bleed(a, turns=24):              # carry the edge colour out under the clear pixels, so filtering finds no black
    c, k = a[..., :3]*(a[..., 3:] > .02), (a[..., 3:] > .02).astype(float)
    for _ in range(turns):
        s, n = np.zeros_like(c), np.zeros_like(k); C, K = np.pad(c, ((1, 1), (1, 1), (0, 0))), np.pad(k, ((1, 1), (1, 1), (0, 0))); H, W = k.shape[:2]
        for y in (0, 1, 2):
            for x in (0, 1, 2): s += C[y:y+H, x:x+W]; n += K[y:y+H, x:x+W]
        new = (k == 0) & (n > 0); c = np.where(new, s/np.maximum(n, 1), c); k = np.where(new, 1, k)
    c = np.where(k > 0, c, a[..., :3][a[..., 3] > .9].mean(0)); return np.concatenate([c, a[..., 3:]], -1)
def save(path, a):                   # our own writer: Blender's would drop the colour under clear pixels
    a = (np.clip(a, 0, 1)*255+.5).astype(np.uint8); raw = b"".join(b"\0"+r.tobytes() for r in a); ch = lambda t, d: struct.pack(">I", len(d))+t+d+struct.pack(">I", zlib.crc32(t+d))
    path.write_bytes(b"\x89PNG\r\n\x1a\n"+ch(b"IHDR", struct.pack(">IIBBBBB", a.shape[1], a.shape[0], 8, 6, 0, 0, 0))+ch(b"IDAT", zlib.compress(raw, 9))+ch(b"IEND", b""))

def main():
    global M
    sc, M = stage(); atlas = np.zeros((CELL*4, CELL*4, 4)); WORK.mkdir(parents=True, exist_ok=True)
    for i, (objs, turn) in enumerate(items()):
        fit(objs, turn); sc.render.filepath = str(WORK/f"cell_{i:02}.png"); bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load(sc.render.filepath); im.colorspace_settings.name = "Non-Color"; im.alpha_mode = "CHANNEL_PACKED"
        a = np.empty(len(im.pixels), np.float32); im.pixels.foreach_get(a); a = half(a.reshape(CELL*2, CELL*2, 4)[::-1].astype(float))
        a[..., 3] = np.where(a[..., 3] < .012, 0, a[..., 3]); y, x = np.nonzero(a[..., 3]); y0, x0 = divmod(i, 4)
        print(f"CELL {i:02} clear px: left {x.min()} right {CELL-1-x.max()} top {y.min()} bottom {CELL-1-y.max()}", flush=True)
        atlas[y0*CELL:(y0+1)*CELL, x0*CELL:(x0+1)*CELL] = bleed(a)
        for o in objs: bpy.data.objects.remove(o)
    out = ART/"exports/iris/debris.png"; out.parent.mkdir(parents=True, exist_ok=True); save(out, atlas); print("SAVED", out)

main()
