"""Drawn finishing for the third set. Works from the render's plain colour, light, normals, depth and object ids.
drawn():  flat colour + cel shadows with brush texture + tapered ink.   sticker(): soft 3D shading, bold black outline, white sticker edge.
Everything is laid out at 1920 x 1080; small previews are scaled up first."""
import sys, os, math, random, json; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [os.path.dirname(HERE)]
import numpy as np, grade as G
from PIL import Image, ImageDraw, ImageFont, ImageFilter
W, H = 1920, 1080; LW = np.array([.3, .59, .11], np.float32); INK = (16, 12, 20)
YY, XX = np.mgrid[0:H, 0:W].astype(np.float32)

def _good(n):
    while True:
        m = n
        for q in (2, 3, 5):
            while m % q == 0: m //= q
        if m == 1: return n
        n += 1
def fblur(a, s):
    """Gaussian blur by FFT with edge padding. Large blurs run at a reduced size."""
    if a.ndim == 3: return np.stack([fblur(a[..., c], s) for c in range(a.shape[2])], -1)
    a = a.astype(np.float32)
    if s > 10: h, w = a.shape; z = int(s//4); t = Image.fromarray(a).resize((w//z, h//z), Image.BOX); return np.asarray(Image.fromarray(fblur(np.asarray(t), s/z)).resize((w, h), Image.BICUBIC))
    p = int(s*3)+2; h, w = a.shape; H2, W2 = _good(h+2*p), _good(w+2*p); x = np.pad(a, ((p, H2-h-p), (p, W2-w-p)), "edge"); fy, fx = np.fft.fftfreq(H2)[:, None], np.fft.rfftfreq(W2)[None]
    return np.fft.irfft2(np.fft.rfft2(x)*np.exp(-2*(np.pi*s)**2*(fy*fy+fx*fx)).astype(np.float32), s=(H2, W2))[p:p+h, p:p+w].astype(np.float32)
def up(a, near=False): return a if a.shape[:2] == (H, W) else np.asarray(Image.fromarray(a.astype(np.float32)).resize((W, H), Image.NEAREST if near else Image.BICUBIC))
_R = {}
def rnd(*a, **k):
    q = (a, tuple(k.items()), W)
    if q not in _R: _R[q] = _rnd(*a, **k)
    return _R[q]
def _rnd(cell, seed, ang=0, ratio=1.0):
    """Smooth noise 0..1; ratio stretches it along ang, for brush strokes."""
    t = math.radians(ang); u, v = XX*math.cos(t)+YY*math.sin(t), -XX*math.sin(t)+YY*math.cos(t); u = (u/(cell*ratio)+500).astype(np.float32); v = (v/cell+500).astype(np.float32); r = np.random.default_rng(seed).random((256, 256)).astype(np.float32); iu, iv = np.floor(u).astype(np.int32), np.floor(v).astype(np.int32); fu, fv = (u-iu).astype(np.float32), (v-iv).astype(np.float32); fu, fv = fu*fu*(3-2*fu), fv*fv*(3-2*fv); g = lambda a, b: r[b % 256, a % 256]
    return (g(iu, iv)*(1-fu)+g(iu+1, iv)*fu)*(1-fv)+(g(iu, iv+1)*(1-fu)+g(iu+1, iv+1)*fu)*fv
def st(x, a, b): t = np.clip((x-a)/(b-a), 0, 1); return t*t*(3-2*t)
def hexf(h): h = h.lstrip("#"); return np.array([int(h[i:i+2], 16)/255 for i in (0, 2, 4)], np.float32)
def mix(a, b, m): m = m.astype(np.float32); m = m[..., None] if m.ndim == 2 else m; return a*(1-m)+b*m
def sat(c, k): l = (c @ LW)[..., None]; return np.clip(l+(c-l)*k, 0, 1)

class Pic:
    def __init__(s, n, wob=1.8):
        e = G.read_exr(os.path.join(G.WORK, "k"+n+".exr")); f = lambda *E: next(v for k, v in e.items() if any(k.endswith(q) for q in E)); s.n = n; s.P = json.load(open(os.path.join(G.WORK, "k"+n+".json"))); s.P = {k: (v[0]*W, v[1]*H, v[2]) for k, v in s.P.items()}
        dx = ((rnd(150, 1)-.5)*2*wob*1.6).astype(np.float32); dy = ((rnd(150, 2)-.5)*2*wob*1.6).astype(np.float32); ix, iy = np.clip(np.rint(XX+dx), 0, W-1).astype(int), np.clip(np.rint(YY+dy), 0, H-1).astype(int); w = lambda a: a[iy, ix]
        s.C = np.stack([w(up(f("Combined."+c))) for c in "RGB"], -1); s.A = np.stack([w(up(f("Diffuse Color."+c, "DiffCol."+c))) for c in "RGB"], -1); s.N = np.stack([w(up(f("Normal."+c))) for c in "XYZ"], -1); s.Z = w(up(f("Depth.V", "Depth.Z"), True)); s.I = w(up(f("Object Index.V", "IndexOB.X", "Object Index.X"), True)).round().astype(int)
        s.hero = (s.I > 0).astype(np.float32); s.sky = s.Z > 5e3; s.act = s.I//64
    # -------- light
    def light(s, lo=.18, hi=1.35):
        a, c = s.A @ LW, np.clip(s.C, 0, 4) @ LW; em = a < .012; L = np.where(em, 1.4, c/np.maximum(a, .012)); return np.clip((L-lo)/(hi-lo), 0, 1.25), em
    def edges(s, crease=.80, zk=.05):
        d = lambda a: np.pad(a[1:] != a[:-1], ((0, 1), (0, 0))) | np.pad(a[:, 1:] != a[:, :-1], ((0, 0), (0, 1))); out, part = d(s.act), d(s.I); n = s.N/np.maximum(np.linalg.norm(s.N, axis=-1, keepdims=True), 1e-4); k = 2; cr = np.zeros((H, W), bool); cr[k:] |= (n[k:]*n[:-k]).sum(-1) < crease; cr[:, k:] |= (n[:, k:]*n[:, :-k]).sum(-1) < crease; h = s.I > 0; far = np.zeros((H, W), bool); z = np.minimum(s.Z, 1e4)
        far[1:-1] |= np.abs(z[2:]+z[:-2]-2*z[1:-1])/z[1:-1] > zk; far[:, 1:-1] |= np.abs(z[:, 2:]+z[:, :-2]-2*z[:, 1:-1])/z[:, 1:-1] > zk; near = fblur((out | part).astype(np.float32), 3) > .05; cr, far = cr & h & ~near, far & h & ~near; tidy = lambda e, lo: e & (lambda q: (q > lo) & (q < .30))(fblur(e.astype(np.float32), 9.5)); return out, part & ~out, tidy(cr, .07), tidy(far, .06)          # no stray specks, no blots where a fold pinches
    def line(s, e, w, seed=0, vary=.35, wm=None):
        """Even-width line from an edge map, swelling and thinning a little like a pen."""
        sg = w/2.35; v = fblur(e.astype(np.float32), sg)*sg*2.5066; th = .5+vary*(rnd(60, 11+seed)-.5)+(0 if wm is None else wm); return np.clip((v-th)/(.55/max(w, 2))+.5, 0, 1)
    def painted(s, brush=.13, ang=-52, tone=(.30, .62), sh=("#8F7FC4", "#5B4A9A"), hatch=0, keep=.35, satk=1.14, cellk=1.0):
        """The colouring: local colour, two shadow steps with a brushy edge, a warm lift in the light."""
        t, em = s.light(); t = fblur(t, 1.2); b = rnd(9*cellk, 5, ang, 9)*.6+rnd(24*cellk, 6, ang, 5)*.4; tt = t+(b-.5)*2*brush; a = sat(np.clip(G.to_srgb(np.where(em[..., None], np.minimum(s.C, 1), s.A)), 0, 1), satk); m1, m2 = 1-st(tt, tone[1]-.07, tone[1]+.07), 1-st(tt, tone[0]-.06, tone[0]+.06)
        c1, c2 = sat(a*(.42+.58*hexf(sh[0])), 1.12), sat(a*(.22+.60*hexf(sh[1])), 1.15); lit = np.clip(a*(1+.10*st(t, .75, 1.15)[..., None])+.045*st(t, .8, 1.2)[..., None], 0, 1); c = mix(mix(lit, c1, m1), c2, m2*.85); c = c*(1-keep*.35+keep*.38*np.clip(t, 0, 1.1)[..., None])
        if hatch:
            u = (-XX*math.sin(math.radians(ang))+YY*math.cos(math.radians(ang)))/11; l = np.abs((u+rnd(130, 9)*1.6) % 1-.5)*2; hm = (l > .70+.30*rnd(46, 8, ang, 3)) & (m1 > .4) & (s.hero > 0); c = mix(c, c*.55, fblur(hm.astype(np.float32), .7)*hatch); u2 = (-XX*math.sin(math.radians(ang+8))+YY*math.cos(math.radians(ang+8)))/19; l = np.abs((u2+rnd(150, 19)*1.7) % 1-.5)*2; hl = (l > .82+.3*rnd(60, 18, ang, 3)) & (m1 < .3) & (s.hero > 0) & ~em; c = mix(c, np.clip(c*1.1+.16, 0, 1), fblur(hl.astype(np.float32), .8)*hatch*.8)
        s.t, s.em = t, em; return np.where(em[..., None], np.clip(a*1.05, 0, 1), c)
    def inked(s, c, w=(10, 6, 3.2), glint=.55, wm=None, ink=INK, crease=.80, noc=-1):
        """Outer contour, part lines, creases, and the pale brush line that runs along lit edges."""
        o, p, cr, far = s.edges(crease); cr &= s.act != noc; s.o = o; k = (st(s.t, .2, .9)-.5)*-.16; L = np.maximum.reduce([s.line(o, w[0], 0, wm=k), s.line(p | far, w[1], 1, wm=k), s.line(cr, w[2], 2, .5)*.9])
        if glint: g = np.clip(s.line(p | cr | o, w[1]*2.6, 3, .9)-s.line(p | cr | o, w[1]*1.5, 3, .3), 0, 1)*st(s.t, .55, .95)*(rnd(70, 31) > .36)*s.hero*(~s.em); c = mix(c, np.clip(c*.45+.60, 0, 1), g*glint)
        return mix(c, np.array(ink, np.float32)/255, L)

def grade3(x, ev=0, con=.25, satk=1.15, bloom=.15):
    x = x*2**ev; x = x+bloom*fblur(np.clip(x-1.05, 0, 3), 14); m = x.max(-1, keepdims=True); over = np.clip(m-1, 0, None); x = x/np.maximum(m, 1)+(over/(over+6))*.22; s = G.to_srgb(x); s = s*(1-con)+con*(s*s*(3-2*s)); return sat(s, satk)

# -------- brush effects
def layer(): return Image.new("RGBA", (W*2, H*2), (0, 0, 0, 0))
def down(l): a = np.asarray(l.resize((W, H), Image.LANCZOS), np.float32)/255; return a[..., :3], a[..., 3]
def over(c, l, k=1.0, mask=None):
    rgb, a = down(l); return mix(c, rgb, np.clip(a*k, 0, 1)*(1 if mask is None else mask))
def speed(c, at, n, r0, seed=1, w=(3, 16), k=.85, col="#FFFFFF", mask=None, asp=.75, arc=None, r1=2400, clump=.35):
    """White tapered streaks aimed at a point. They come in uneven clumps."""
    r = random.Random(seed); m = Image.new("L", (W*2, H*2), 0); d = ImageDraw.Draw(m); a0, a1 = arc or (0, 360); cl = [r.uniform(a0, a1) for _ in range(max(3, n//6))]
    for i in range(n):
        a = math.radians(r.gauss(r.choice(cl), (a1-a0)*.035) if r.random() < clump else r.uniform(a0, a1)); q = r0*r.uniform(.82, 1.55); hw = r.uniform(*w)*(1.6 if r.random() < .15 else 1); L = r.uniform(.35, 1)*r1; ca, sa = math.cos(a), math.sin(a)*asp; p0 = (at[0]+ca*q, at[1]+sa*q); p2 = (at[0]+ca*(q+L), at[1]+sa*(q+L)); f = .62; p1 = (p0[0]+(p2[0]-p0[0])*f, p0[1]+(p2[1]-p0[1])*f); nx, ny = -sa, ca; z = math.hypot(nx, ny); nx, ny = nx/z*hw/2, ny/z*hw/2
        d.polygon([(x*2, y*2) for x, y in (p0, (p1[0]+nx, p1[1]+ny), p2, (p1[0]-nx, p1[1]-ny))], fill=int(255*r.uniform(.55, 1)))
    a = np.asarray(m.resize((W, H), Image.LANCZOS), np.float32)/255; a = np.clip(a+.35*fblur(a, 5), 0, 1); return mix(c, hexf(col), a*k*(1 if mask is None else mask))
def blobpoly(x, y, r, n, seed, k=.12): q = random.Random(seed); P = [(x+math.cos(2*math.pi*i/n)*r*q.uniform(1-k, 1+k), y+math.sin(2*math.pi*i/n)*r*q.uniform(1-k, 1+k)) for i in range(n)]; return P
def drop(d, x, y, r, ang=0, w=5, col="#7FD4FF"):
    """A sweat drop: tail points along ang (degrees, 0 = up)."""
    def P(s): return [((x+(px*math.cos(t)-py*math.sin(t))*s)*2, (y+(px*math.sin(t)+py*math.cos(t))*s)*2) for px, py in Q]
    t = math.radians(ang); Q = [(0, -2.3*r)]+[(math.sin(a)*r*(1 if abs(a) > .9 else .9), -math.cos(a)*r) for a in (math.radians(q) for q in range(38, 323, 12))]; Q2 = Q; d.polygon(P(1), fill=INK); e = P(1); d.line(e+[e[0], e[1]], fill=INK, width=int(w*2), joint="curve"); d.polygon(e, fill=col); hx, hy = -.35*r, .15*r; hx, hy = x+hx*math.cos(t)-hy*math.sin(t), y+hx*math.sin(t)+hy*math.cos(t); q = r*.24; d.ellipse(((hx-q)*2, (hy-q*1.5)*2, (hx+q)*2, (hy+q*1.5)*2), fill="#FFFFFF")
def burst(d, x, y, R, n=9, seed=1, cols=("#FF7A1A", "#FFC928", "#FFF6CF"), k=.46, rot=.2, w=7, sc=(1, .70, .40), ink=INK):
    """Jagged hand-cut star, ink first."""
    for j, (c, s) in enumerate(zip((ink, *cols), (1, *sc))):
        r = random.Random(seed); P = [(x+math.cos(math.pi*i/n+rot)*(R*s*(1 if i % 2 == 0 else k)*r.uniform(.80, 1.20)+(w if j == 0 else 0)), y+math.sin(math.pi*i/n+rot)*(R*s*(1 if i % 2 == 0 else k)*r.uniform(.80, 1.20)+(w if j == 0 else 0))) for i in range(2*n)]; d.polygon([(a*2, b*2) for a, b in P], fill=c)
        if j == 0: d.line([(a*2, b*2) for a, b in P+[P[0], P[1]]], fill=c, width=int(w*1.6), joint="curve")
def sparks(d, x, y, r0, r1, n, seed=1, col="#FFC928", w=8, arc=(0, 360), ink=INK):
    q = random.Random(seed)
    for i in range(n):
        a = math.radians(q.uniform(*arc)); b = q.uniform(r0, r1); L = q.uniform(.22, .5)*(r1-r0); h = w*q.uniform(.5, 1.1)
        for g, c in ((5, ink), (0, col)): ca, sa = math.cos(a), math.sin(a); d.polygon([((x+ca*u-sa*v)*2, (y+sa*u+ca*v)*2) for u, v in ((b-g*1.6, 0), (b+L*.6, h/2+g), (b+L+g*1.8, 0), (b+L*.6, -h/2-g))], fill=c)
def fuse(d, p, R, seed=3, ink=INK, w=7): burst(d, p[0], p[1], R, 8, seed, w=w, ink=ink); sparks(d, p[0], p[1], R*1.12, R*2.0, 9, seed+1, w=R*.16, ink=ink)
def puff(d, x, y, R, seed=1, col="#FFFFFF", shade="#C9D8EE", w=6, n=6):
    q = random.Random(seed); B = [(x+math.cos(2*math.pi*i/n+q.random())*R*.62*q.uniform(.7, 1.1), y+math.sin(2*math.pi*i/n+q.random())*R*.44*q.uniform(.7, 1.1), R*q.uniform(.36, .60)) for i in range(n)]+[(x, y, R*.6)]
    for g, c, o in ((w, INK, 0), (0, shade, 0), (-R*.05, col, -R*.09)): [d.ellipse(((a-r-g)*2, (b-r-g+o)*2, (a+r+g)*2, (b+r+g+o)*2), fill=c) for a, b, r in B]
def chips(d, x, y, r0, r1, n, seed, cols, size=(10, 34), arc=(0, 360), w=5):
    q = random.Random(seed)
    for i in range(n):
        a = math.radians(q.uniform(*arc)); b = q.uniform(r0, r1); z = q.uniform(*size)*(.6+.8*(b-r0)/max(r1-r0, 1)); P = [((x+math.cos(a)*b+px)*2, (y+math.sin(a)*b+py)*2) for px, py in blobpoly(0, 0, z, q.choice((4, 5)), seed*50+i, .35)]; d.polygon(P, fill=q.choice(cols)); d.line(P+[P[0], P[1]], fill=INK, width=w*2, joint="curve")
def ring_at(p, r): return p[0], p[1], r
def paintsky(pic, c, top, mid, low, hz=None, clouds=.8, ang=-14, seed=1):
    """Hand-painted sky: a gradient, then broken white strokes for cloud."""
    y = YY/(hz or H); g = np.where((y < .55)[..., None], mix(np.broadcast_to(hexf(top), (H, W, 3)), hexf(mid), st(y, 0, .55)), mix(np.broadcast_to(hexf(mid), (H, W, 3)), hexf(low), st(y, .55, 1.0)))
    if clouds: q = rnd(120, 41+seed, ang, 4.5)*.62+rnd(38, 42+seed, ang, 5)*.26+rnd(13, 43+seed, ang, 6)*.12; g = mix(g, np.ones(3, np.float32), st(q, .60, .70)*clouds*(.55+.45*st(y, 0, .7)))
    return mix(c, g, fblur(pic.sky.astype(np.float32), .8))
def edge_white(c, pic, w=9, mask=None, col="#FFFFFF"):
    """White sticker edge outside the ink."""
    v = fblur(pic.hero if mask is None else mask, w*.75); return np.clip((v-.10)/.05, 0, 1)
def finish(c, vig=.10, grain=.004, sharp=60, seed=1):
    r = np.hypot((XX-W/2)/(W/2), (YY-H/2)/(H/2)); c = c*(1-vig*st(r, .75, 1.45))[..., None]; c = c+(np.random.default_rng(seed).normal(0, grain, (H, W, 1))).astype(np.float32); im = Image.fromarray((np.clip(c, 0, 1)*255+.5).astype(np.uint8)); return im.filter(ImageFilter.UnsharpMask(1.4, sharp, 2)) if sharp else im
