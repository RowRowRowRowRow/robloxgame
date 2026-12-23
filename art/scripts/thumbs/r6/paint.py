"""Hand-inked faces and painted R6 clothing for the second thumbnail set. System Python + Pillow.
python paint.py OUT_DIR        faces: 768 px, transparent. clothes: one strip per body part, faces F B R L U D at 160 px a stud."""
import sys, os, math, random
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageChops
OUT = sys.argv[1]; os.makedirs(OUT, exist_ok=True)
FONTS = os.environ.get("THUMB_FONTS", ""); SS = 2; N = 768*SS
INK = (22, 18, 20, 255)

def spline(P, n=26):
    Q = []
    for i in range(len(P)-1):
        a, b, c, d = P[max(i-1, 0)], P[i], P[i+1], P[min(i+2, len(P)-1)]
        for k in range(n):
            u = k/n; Q.append(tuple(.5*(2*b[j]+(c[j]-a[j])*u+(2*a[j]-5*b[j]+4*c[j]-d[j])*u*u+(3*b[j]-a[j]-3*c[j]+d[j])*u**3) for j in (0, 1)))
    return Q+[P[-1]]

class Face:
    """Units: 0..100 across the front of the head, y down."""
    def __init__(s, seed=1): s.im = Image.new("RGBA", (N, N), (0, 0, 0, 0)); s.d = ImageDraw.Draw(s.im); s.r = random.Random(seed)
    def k(s, p): return (p[0]*N/100, p[1]*N/100)
    def stroke(s, P, w=3.2, col=INK, taper=.45, closed=False):
        Q = spline([*P, P[0]] if closed else P); m = len(Q)-1; ph = s.r.random()*6
        for i in range(m):
            (x0, y0), (x1, y1) = Q[i], Q[i+1]
            for q in range(5):
                f = (i+q/5)/m; e = 1 if closed else taper+(1-taper)*min(1, math.sin(math.pi*min(max(f, .001), .999))*1.9)
                r = w/2*e*(1+.07*math.sin(f*9+ph)+.04*math.sin(f*23+ph*2)); x, y = s.k((x0+(x1-x0)*q/5, y0+(y1-y0)*q/5)); R = r*N/100; s.d.ellipse((x-R, y-R, x+R, y+R), fill=col)
    def fill(s, P, col, closed=True): s.d.polygon([s.k(p) for p in spline([*P, P[0]])], fill=col)
    def blob(s, c, rx, ry, col, wob=.02, rot=0):
        P = []
        for i in range(48):
            a = i/48*2*math.pi; k = 1+wob*math.sin(a*2+s.r.random()*.2+1)+wob*.6*math.sin(a*3+2); x, y = rx*math.cos(a)*k, ry*math.sin(a)*k; t = math.radians(rot); P.append(s.k((c[0]+x*math.cos(t)-y*math.sin(t), c[1]+x*math.sin(t)+y*math.cos(t))))
        s.d.polygon(P, fill=col)
    def dot(s, x, y, rx=4.6, ry=8.2, shine=True):                       # the classic oval eye
        s.blob((x, y), rx, ry, INK, .015)
        if shine: s.blob((x+rx*.25, y-ry*.42), rx*.34, ry*.24, (255, 255, 255, 255), 0)
    def eye(s, x, y, r=9, look=(0, 0), pup=.36, ry=None, lid=0, w=2.4):  # white eye with a pupil
        ry = ry or r; s.blob((x, y), r+w*.55, ry+w*.55, INK, .02); s.blob((x, y), r-w*.35, ry-w*.35, (255, 255, 255, 255), .015)
        px, py = x+look[0]*r*(1-pup-.12), y+look[1]*ry*(1-pup-.12); s.blob((px, py), r*pup, r*pup*1.08, INK, .01)
        if lid: s.lid(x, y, r, ry, lid, w)
    def lid(s, x, y, r, ry, f, w): s.lids = getattr(s, "lids", [])+[(x, y, r, ry, f, w)]
    def save(s, name): s.im.resize((768, 768), Image.LANCZOS).save(os.path.join(OUT, "face_"+name+".png"))

RED, TONGUE, WHITE, TEAR = (120, 22, 28, 255), (232, 92, 96, 255), (255, 255, 255, 255), (96, 190, 246, 255)
def mouth(f, P, inside=RED, teeth=None, tongue=None, w=3):
    """Closed mouth shape with optional teeth band / tongue, clipped to the shape."""
    m = Image.new("L", (N, N), 0); ImageDraw.Draw(m).polygon([f.k(p) for p in spline([*P, P[0]])], fill=255)
    lay = Image.new("RGBA", (N, N), inside); d = ImageDraw.Draw(lay)
    if tongue: x, y, rx, ry = tongue; d.ellipse((*f.k((x-rx, y-ry)), *f.k((x+rx, y+ry))), fill=TONGUE)
    if teeth: d.polygon([f.k(p) for p in teeth], fill=WHITE)
    f.im.paste(lay, (0, 0), m); f.d = ImageDraw.Draw(f.im); f.stroke(P, w, closed=True)

def faces():
    f = Face(1); f.dot(36, 38); f.dot(64, 38); f.stroke([(27, 57), (36, 67), (50, 71), (64, 67), (73, 57)], 3.4, taper=.7); f.save("smile")
    f = Face(2); f.dot(35, 37); f.dot(65, 37); mouth(f, [(26, 53), (50, 56), (74, 53), (68, 70), (50, 78), (32, 70)], teeth=[(20, 50), (80, 50), (80, 61), (20, 61)], tongue=(50, 78, 13, 8)); f.save("happy")
    f = Face(3); f.eye(34, 38, 10.5, (0, .15), .24); f.eye(66, 38, 10.5, (0, .15), .24); f.stroke([(20, 23), (28, 18), (38, 19)], 3); f.stroke([(62, 19), (72, 18), (80, 23)], 3)
    mouth(f, [(36, 63), (50, 58), (64, 63), (67, 78), (50, 86), (33, 78)], tongue=(50, 86, 12, 9)); f.save("scream")
    f = Face(4); f.eye(35, 40, 9.5, (-.9, 0), .38); f.eye(65, 40, 9.5, (-.9, 0), .38); f.stroke([(23, 26), (32, 22), (43, 25)], 2.8); f.stroke([(57, 22), (68, 20), (77, 25)], 2.8)
    f.stroke([(34, 69), (41, 65), (47, 70), (54, 65), (60, 70), (67, 66)], 3.2, taper=.7); f.save("nervous")
    f = Face(5); f.eye(35, 40, 9.5, (0, 0), .36); f.eye(65, 40, 9.5, (0, 0), .36); f.stroke([(37, 71), (50, 70), (63, 71)], 3.4, taper=.8); f.save("blank")
    f = Face(6); f.dot(36, 41, 4.6, 7); f.dot(64, 41, 4.6, 7); f.stroke([(24, 28), (35, 27), (45, 32)], 3.6); f.stroke([(55, 27), (66, 21), (77, 24)], 3.6); f.stroke([(35, 66), (50, 69), (64, 65), (73, 56)], 3.6, taper=.6); f.stroke([(70, 53), (75, 55), (77, 59)], 2.4); f.save("smirk")
    f = Face(7); f.dot(35, 42, 4.8, 7); f.dot(65, 42, 4.8, 7); f.stroke([(20, 26), (32, 30), (44, 37)], 4.4, taper=.6); f.stroke([(80, 26), (68, 30), (56, 37)], 4.4, taper=.6)
    P = [(24, 56), (50, 60), (76, 56), (69, 71), (50, 76), (31, 71)]; mouth(f, P, inside=WHITE); f.stroke([(27, 65), (50, 68), (73, 65)], 1.7)
    for x in (37, 46, 55, 64): f.stroke([(x, 58.5), (x+.3, 74 if 40 < x < 60 else 72)], 1.5)
    f.save("evil")
    f = Face(8); f.stroke([(27, 40), (35, 35), (44, 41)], 3.6); f.stroke([(56, 41), (65, 35), (73, 40)], 3.6); f.fill([(30, 45), (40, 45), (39, 70), (31, 70)], TEAR); f.fill([(60, 45), (70, 45), (69, 70), (61, 70)], TEAR)
    mouth(f, [(38, 76), (50, 62), (62, 76), (50, 74)], w=3); f.save("cry")
    f = Face(9)
    for x in (35, 65): f.stroke([(x-8, 31), (x+8, 47)], 3.8); f.stroke([(x+8, 31), (x-8, 47)], 3.8)
    f.stroke([(34, 66), (43, 63), (52, 67), (66, 63)], 3.2, taper=.7); f.fill([(52, 66), (62, 65), (63, 76), (57, 80), (52, 76)], TONGUE); f.stroke([(52, 66), (52, 76), (57, 80), (63, 76), (62, 65)], 2.4); f.save("ko")
    f = Face(10); f.eye(35, 36, 10, (0, -.95), .32); f.eye(65, 36, 10, (0, -.95), .32); f.stroke([(22, 20), (32, 15), (42, 18)], 2.8); f.stroke([(58, 18), (68, 15), (78, 20)], 2.8); mouth(f, [(43, 66), (50, 62), (57, 66), (57, 75), (50, 79), (43, 75)]); f.save("lookup")
    f = Face(11); f.dot(35, 43, 4.8, 7); f.dot(65, 43, 4.8, 7); f.stroke([(20, 27), (32, 30), (45, 37)], 4.6, taper=.6); f.stroke([(80, 27), (68, 30), (55, 37)], 4.6, taper=.6)
    mouth(f, [(30, 60), (50, 55), (70, 60), (68, 74), (50, 79), (32, 74)], teeth=[(20, 50), (80, 50), (80, 64), (20, 64)], tongue=(50, 80, 12, 8)); f.save("yell")
    f = Face(12); f.stroke([(27, 42), (35, 45), (43, 42)], 3.4); f.stroke([(57, 42), (65, 45), (73, 42)], 3.4); mouth(f, [(45, 65), (50, 62), (55, 65), (55, 72), (50, 75), (45, 72)], w=2.6); f.save("sleep")
    f = Face(13); f.stroke([(27, 42), (35, 34), (43, 42)], 3.8); f.stroke([(57, 42), (65, 34), (73, 42)], 3.8); mouth(f, [(28, 54), (50, 57), (72, 54), (66, 70), (50, 77), (34, 70)], teeth=[(20, 50), (80, 50), (80, 61), (20, 61)], tongue=(50, 78, 12, 7)); f.save("laugh")
    f = Face(14); f.eye(35, 40, 9.5, (.95, .1), .38); f.eye(65, 40, 9.5, (.95, .1), .38); f.stroke([(23, 24), (33, 22), (43, 26)], 2.8); f.stroke([(57, 26), (67, 22), (77, 24)], 2.8); f.stroke([(40, 70), (50, 67), (60, 70)], 3.2, taper=.7); f.save("side")
    f = Face(15); f.dot(35, 40, 4.6, 7.6); f.dot(65, 40, 4.6, 7.6); f.stroke([(22, 27), (34, 26), (44, 29)], 3.4); f.stroke([(56, 29), (66, 26), (78, 27)], 3.4); f.stroke([(36, 70), (50, 68), (64, 70)], 3.6, taper=.75); f.save("serious")
    f = Face(16); f.eye(35, 38, 10, (0, .1), .3); f.eye(65, 38, 10, (0, .1), .3); f.stroke([(21, 24), (32, 20), (43, 26)], 3); f.stroke([(57, 26), (68, 20), (79, 24)], 3)
    P = [(27, 62), (50, 59), (73, 62), (71, 75), (50, 77), (29, 75)]; mouth(f, P, inside=WHITE); f.stroke([(29, 68.5), (50, 68), (71, 68.5)], 1.7)
    for x in (38, 46, 54, 62): f.stroke([(x, 60.5), (x, 76)], 1.6)
    f.save("grit")

def eyes():
    f = Face(17); W = (255, 250, 235, 255)
    f.fill([(20, 33), (32, 37), (46, 46), (42, 52), (30, 51), (22, 44)], W); f.fill([(80, 33), (68, 37), (54, 46), (58, 52), (70, 51), (78, 44)], W); f.fill([(24, 62), (37, 67), (50, 68), (63, 67), (76, 62), (68, 75), (50, 80), (32, 75)], W); f.save("eyes")

def plan():
    """The whiteboard: a coach's plan in dry-wipe marker."""
    W, H = 2400, 1488; im = Image.new("RGB", (W, H), (249, 251, 252)); r = random.Random(8); sm = Image.new("L", (W, H), 0); d = ImageDraw.Draw(sm)
    for _ in range(16): x, y = r.uniform(0, W), r.uniform(0, H); d.line(spline([(x, y), (x+r.uniform(100, 420), y+r.uniform(-60, 60)), (x+r.uniform(300, 700), y+r.uniform(-90, 90))]), fill=int(r.uniform(10, 26)), width=int(r.uniform(50, 120)))
    im.paste((120, 140, 175), (0, 0), sm.filter(ImageFilter.GaussianBlur(16))); d = ImageDraw.Draw(im); K, R_, B_, O_ = (30, 34, 48), (214, 36, 40), (28, 96, 206), (238, 104, 20)
    def pen(P, c=K, w=15):
        Q = spline(P, 16); ph = r.random()*6
        for i in range(len(Q)-1):
            for q in range(4): x, y = (Q[i][k]+(Q[i+1][k]-Q[i][k])*q/4 for k in (0, 1)); t = w/2*(1+.12*math.sin(i*.35+ph)); d.ellipse((x-t, y-t, x+t, y+t), fill=c)
    def write(t, x, y, z, c=K, rot=3):
        F = font("PermanentMarker-Regular.ttf", z)
        for ch in t:
            if ch == " ": x += z*.36; continue
            g = Image.new("L", (z*2, z*2), 0); ImageDraw.Draw(g).text((z, z), ch, font=F, fill=255, anchor="mm"); g = g.rotate(r.uniform(-rot, rot), Image.BICUBIC); w = F.getlength(ch); im.paste(c, (int(x+w/2-z), int(y-z+r.uniform(-.03, .03)*z)), g); x += w*1.02
        return x
    def man(x, y, s, c, up=False, sad=False):
        pen([(x-26*s, y-60*s), (x+24*s, y-62*s), (x+27*s, y-14*s), (x-24*s, y-12*s), (x-26*s, y-61*s)], c, 13); pen([(x-34*s, y-8*s), (x+34*s, y-10*s), (x+32*s, y+68*s), (x-33*s, y+66*s), (x-34*s, y-8*s)], c, 13)
        for q in (-1, 1): pen([(x+q*20*s, y+68*s), (x+q*24*s, y+128*s)], c, 14); pen([(x+q*36*s, y+2*s), (x+q*62*s, y+(-58 if up else 52)*s)], c, 14); d.ellipse((x+q*10*s-5*s, y-46*s, x+q*10*s+5*s, y-34*s), fill=c)
        pen([(x-10*s, y-(20 if sad else 26)*s), (x, y-(27 if sad else 19)*s), (x+10*s, y-(20 if sad else 26)*s)], c, 7)
    def boom(x, y, s): d.ellipse((x-44*s, y-44*s, x+44*s, y+44*s), fill=K); pen([(x+8*s, y-44*s), (x+22*s, y-74*s), (x+50*s, y-76*s)], K, 10); [pen([(x+(58+4*math.cos(a))*s, y-78*s), (x+(58+30*math.cos(a))*s, y+(-78+30*math.sin(a))*s)], O_, 8) for a in (0, 1.2, 2.5, 3.9, 5.1)]
    write("THE PLAN", 90, 150, 210); pen([(90, 270), (420, 262), (800, 274), (1010, 262)], K, 16); pen([(120, 304), (500, 296), (960, 302)], K, 12)
    man(300, 640, 1.55, O_, True); boom(300, 455, 1.0)
    P = [(470, 690), (640, 590), (800, 760), (980, 850), (1130, 660), (1290, 560), (1450, 690), (1640, 720), (1800, 660)]; Q = spline(P, 30)
    for k in range(0, len(Q)-9, 15): pen([Q[k], Q[k+4], Q[k+8]], O_, 17)
    pen([(1740, 610), (1815, 655), (1760, 730)], O_, 18)
    for rx in (150, 86): pen([(2060+rx*math.cos(a/14*2*math.pi+.3), 660+rx*.62*math.sin(a/14*2*math.pi+.3)) for a in range(16)], B_, 17)
    write("GOAL", 1905, 480, 130, B_)
    for x, y in ((790, 560), (1110, 900), (1500, 500), (1360, 830)): pen([(x-46, y-46), (x+48, y+44)], B_, 20); pen([(x+46, y-48), (x-44, y+48)], B_, 20)
    x = write("1. GET BOMB", 110, 1060, 118); x = write("2. RUN", 110, 1210, 118); x = write("3. DON'T DIE", 110, 1360, 118, R_); pen([(100, 1430), (420, 1444), (900, 1426)], R_, 14); pen([(150, 1452), (520, 1460), (820, 1448)], R_, 10)
    man(1480, 1150, 1.25, K, True, True); pen([(1580, 1010), (1660, 960), (1760, 955)], K, 9); write("you", 1790, 940, 96); pen([(1290, 1005), (1330, 1065)], R_, 13); pen([(1250, 1110), (1318, 1130)], R_, 13); im.resize((1600, 992), Image.LANCZOS).save(os.path.join(OUT, "plan.png"))

# ------------------------------------------------------------------ clothes
S = 160
STRIP = dict(torso=[(2, 2), (2, 2), (1, 2), (1, 2), (2, 1), (2, 1)], arm=[(1, 2)]*4+[(1, 1)]*2, leg=[(1, 2)]*4+[(1, 1)]*2)
def font(n, z):
    try: return ImageFont.truetype(os.path.join(FONTS, n), z)
    except OSError: return ImageFont.truetype("arialbd.ttf", z)
def rgb(h, a=255): h = h.lstrip("#"); return (*[int(h[i:i+2], 16) for i in (0, 2, 4)], a)
def dark(c, k): return (*[int(x*k) for x in c[:3]], 255)

class Part:
    def __init__(s, kind): s.kind = kind; s.f = [Image.new("RGBA", (int(w*S), int(h*S)), (0, 0, 0, 0)) for w, h in STRIP[kind]]
    def each(s, fn, idx=(0, 1, 2, 3)):
        for i in idx: fn(ImageDraw.Draw(s.f[i]), *s.f[i].size, i)
    def shade(s, seed=3, k=.30):
        """Soft painted folds and edge shading, the way classic clothing templates are drawn."""
        r = random.Random(seed)
        for i, im in enumerate(s.f[:4]):
            W, H = im.size; m = Image.new("L", (W, H), 0); d = ImageDraw.Draw(m); d.rectangle((0, 0, W*.05, H), fill=150); d.rectangle((W*.95, 0, W, H), fill=150)
            for _ in range(5 if W > S else 3):
                y = r.uniform(.25, .95)*H; x = r.choice((0, W)); L = r.uniform(.25, .6)*W*(1 if x == 0 else -1); q = [(x, y), (x+L*.5, y-r.uniform(-.03, .06)*H), (x+L, y-r.uniform(.02, .12)*H)]; d.line(spline(q, 10), fill=int(r.uniform(90, 170)), width=int(S*.05))
            m = m.filter(ImageFilter.GaussianBlur(S*.045)).point(lambda v: int(v*k)); a = im.getchannel("A"); blk = Image.new("RGBA", (W, H), (20, 10, 30, 255)); out = Image.composite(blk, im, m); out.putalpha(a); s.f[i] = out
    def save(s, name):
        W = sum(i.width for i in s.f); o = Image.new("RGBA", (W, 2*S), (0, 0, 0, 0)); x = 0
        for i in s.f: o.paste(i, (x, 0)); x += i.width
        o.save(os.path.join(OUT, f"{name}_{s.kind}.png"))

def solid(p, c, y0=0, y1=1, caps=(4, 5)):
    p.each(lambda d, W, H, i: d.rectangle((0, y0*H, W, y1*H), fill=c)); p.each(lambda d, W, H, i: d.rectangle((0, 0, W, H), fill=c), caps)

def bombmark(d, x, y, r, c, ink):
    d.ellipse((x-r, y-r, x+r, y+r), fill=ink); d.rectangle((x-r*.3, y-r*1.3, x+r*.3, y-r*.8), fill=ink); d.line(spline([(x, y-r*1.2), (x+r*.4, y-r*1.75), (x+r*1.05, y-r*1.6)], 8), fill=ink, width=max(2, int(r*.22)))
    d.rectangle((x-r*.75, y-r*.28, x+r*.75, y-r*.02), fill=c); d.rectangle((x-r*.6, y+r*.25, x+r*.6, y+r*.5), fill=c)

def jersey(name, base, trim, num, ink):
    B, T = rgb(base), rgb(trim); t = Part("torso"); solid(t, B)
    def fr(d, W, H, i):
        d.polygon([(W*.34, 0), (W*.5, H*.17), (W*.66, 0)], fill=T); d.polygon([(W*.39, 0), (W*.5, H*.115), (W*.61, 0)], fill=(0, 0, 0, 0)) if i == 0 else None
        d.rectangle((0, H*.93, W, H), fill=T)
    t.each(fr, (0,)); t.each(lambda d, W, H, i: d.rectangle((0, H*.93, W, H), fill=T), (1, 2, 3)); t.each(lambda d, W, H, i: d.rectangle((W*.38, 0, W*.62, H*.88), fill=T), (2, 3))
    d = ImageDraw.Draw(t.f[0]); W, H = t.f[0].size; bombmark(d, W*.74, H*.29, S*.13, T, ink=rgb(ink)); d.text((W*.5, H*.60), num, font=font("BuilderExtended-Bold.otf", int(S*.82)), fill=T, anchor="mm", stroke_width=5, stroke_fill=rgb(ink))
    d = ImageDraw.Draw(t.f[1]); d.text((W*.5, H*.48), num, font=font("BuilderExtended-Bold.otf", int(S*1.2)), fill=T, anchor="mm", stroke_width=6, stroke_fill=rgb(ink)); t.shade(len(name)); t.save(name)
    a = Part("arm"); a.each(lambda d, W, H, i: (d.rectangle((0, 0, W, H*.47), fill=B), d.rectangle((0, H*.40, W, H*.47), fill=T))); a.each(lambda d, W, H, i: d.rectangle((0, 0, W, H), fill=B), (4,)); a.shade(5); a.save(name)

def shorts(name, base, trim, sock="#F4F4F4", shoe="#FFFFFF", sole="#D9D9DE"):
    B, T = rgb(base), rgb(trim); l = Part("leg")
    def g(d, W, H, i):
        d.rectangle((0, 0, W, H*.46), fill=B); d.rectangle((0, H*.42, W, H*.46), fill=T); d.rectangle((0, H*.70, W, H*.84), fill=rgb(sock)); d.rectangle((0, H*.73, W, H*.76), fill=T); d.rectangle((0, H*.83, W, H), fill=rgb(shoe)); d.rectangle((0, H*.95, W, H), fill=rgb(sole))
        if i == 0:
            for q in (0, 1): d.line((W*.3, H*(.855+q*.04), W*.7, H*(.855+q*.04)), fill=T, width=5)
        if i in (2, 3): d.polygon([(W*.3, H*.94), (W*.55, H*.94), (W*.72, H*.86), (W*.5, H*.86)], fill=T)
    l.each(g); l.each(lambda d, W, H, i: d.rectangle((0, 0, W, H), fill=B), (4,)); l.each(lambda d, W, H, i: d.rectangle((0, 0, W, H), fill=rgb(sole)), (5,)); l.shade(7); l.save(name)

def pants(name, base, shoe="#2B2B30", sole="#EDEDED", jeans=False):
    B = rgb(base); l = Part("leg"); solid(l, B)
    def g(d, W, H, i):
        d.rectangle((0, H*.84, W, H), fill=rgb(shoe)); d.rectangle((0, H*.95, W, H), fill=rgb(sole)); d.rectangle((0, H*.80, W, H*.845), fill=dark(B, .8))
        if jeans: d.line((W*.5, 0, W*.5, H*.8), fill=dark(B, .82), width=3) if i in (2, 3) else None; None
        if i == 0:
            for q in (0, 1): d.line((W*.3, H*(.865+q*.035), W*.7, H*(.865+q*.035)), fill=rgb(sole), width=5)
    l.each(g); l.each(lambda d, W, H, i: d.rectangle((0, 0, W, H), fill=rgb(sole)), (5,)); l.shade(9); l.save(name)

def hoodie(name, base, trim):
    B, T = rgb(base), rgb(trim); D = dark(B, .8); t = Part("torso"); solid(t, B); t.each(lambda d, W, H, i: d.rectangle((0, H*.91, W, H), fill=D)); d = ImageDraw.Draw(t.f[0]); W, H = t.f[0].size
    d.polygon([(W*.26, 0), (W*.36, H*.13), (W*.5, H*.17), (W*.64, H*.13), (W*.74, 0)], fill=D); d.polygon([(W*.27, H*.62), (W*.73, H*.62), (W*.82, H*.9), (W*.18, H*.9)], fill=D); d.polygon([(W*.285, H*.635), (W*.715, H*.635), (W*.80, H*.9), (W*.20, H*.9)], fill=B)
    for x in (.43, .57): d.line((W*x, H*.14, W*x+(x-.5)*20, H*.40), fill=T, width=8); d.ellipse((W*x+(x-.5)*20-6, H*.40-6, W*x+(x-.5)*20+6, H*.40+8), fill=T)
    d = ImageDraw.Draw(t.f[1]); d.pieslice((W*.2, -H*.3, W*.8, H*.32), 0, 180, fill=D); d.pieslice((W*.24, -H*.3, W*.76, H*.28), 0, 180, fill=B); t.shade(11, .36); t.save(name)
    a = Part("arm"); solid(a, B, 0, .90); a.each(lambda d, W, H, i: (d.rectangle((0, H*.80, W, H*.90), fill=D))); a.each(lambda d, W, H, i: d.rectangle((0, 0, W, H), fill=(0, 0, 0, 0)), (5,)); a.shade(13, .36); a.save(name)

def suit():
    B, W0 = rgb("#25283A"), rgb("#F6F6F4"); t = Part("torso"); solid(t, B); d = ImageDraw.Draw(t.f[0]); W, H = t.f[0].size; d.polygon([(W*.30, 0), (W*.70, 0), (W*.5, H*.62)], fill=W0); d.polygon([(W*.46, H*.05), (W*.54, H*.05), (W*.565, H*.40), (W*.5, H*.50), (W*.435, H*.40)], fill=rgb("#C8262C")); d.polygon([(W*.45, 0), (W*.55, 0), (W*.53, H*.07), (W*.47, H*.07)], fill=rgb("#A81D24"))
    for s in (-1, 1): d.polygon([(W*(.5+s*.20), 0), (W*(.5+s*.31), 0), (W*(.5+s*.30), H*.22), (W*(.5+s*.22), H*.22), (W*.5, H*.64)], fill=dark(B, 1.35))
    for y in (.70, .82): d.ellipse((W*.47, H*y, W*.51, H*(y+.03)), fill=(10, 10, 14, 255))
    d.rectangle((W*.70, H*.27, W*.84, H*.30), fill=W0); t.shade(17); t.save("suit"); a = Part("arm"); solid(a, B, 0, .86); a.each(lambda d, W, H, i: d.rectangle((0, H*.83, W, H*.88), fill=W0)); a.each(lambda d, W, H, i: d.rectangle((0, 0, W, H), fill=(0, 0, 0, 0)), (5,)); a.shade(19); a.save("suit")

def striped(name, c0, c1, n=6):
    t = Part("torso"); solid(t, rgb(c0)); t.each(lambda d, W, H, i: [d.rectangle((0, H*(2*k+1)/(2*n), W, H*(2*k+2)/(2*n)), fill=rgb(c1)) for k in range(n)]); t.shade(23); t.save(name)
    a = Part("arm"); solid(a, rgb(c0), 0, .9); a.each(lambda d, W, H, i: [d.rectangle((0, H*(2*k+1)/(2*n), W, H*(2*k+2)/(2*n)), fill=rgb(c1)) for k in range(n-1)]); a.each(lambda d, W, H, i: d.rectangle((0, 0, W, H), fill=(0, 0, 0, 0)), (5,)); a.shade(29); a.save(name)

def flannel(name, c0, c1, c2):
    def plaid(d, W, H, i, y1=1):
        d.rectangle((0, 0, W, H*y1), fill=rgb(c0)); lay = Image.new("RGBA", (W, H), (0, 0, 0, 0)); e = ImageDraw.Draw(lay); g = S*.36
        for k in range(int(W/g)+1): e.rectangle((k*g, 0, k*g+g*.42, H*y1), fill=rgb(c1, 120)); e.line((k*g+g*.7, 0, k*g+g*.7, H*y1), fill=rgb(c2, 200), width=4)
        lay2 = Image.new("RGBA", (W, H), (0, 0, 0, 0)); e = ImageDraw.Draw(lay2)
        for k in range(int(H*y1/g)+1): e.rectangle((0, k*g, W, min(k*g+g*.42, H*y1)), fill=rgb(c1, 120)); e.line((0, k*g+g*.7, W, k*g+g*.7), fill=rgb(c2, 200), width=4) if k*g+g*.7 < H*y1 else None
        im = d._image; im.alpha_composite(lay); im.alpha_composite(lay2)
    t = Part("torso"); t.each(plaid, range(6)); d = ImageDraw.Draw(t.f[0]); W, H = t.f[0].size; d.polygon([(W*.40, 0), (W*.60, 0), (W*.56, H), (W*.44, H)], fill=rgb("#F3F1EA")); t.shade(31); t.save(name)
    a = Part("arm"); a.each(lambda d, W, H, i: plaid(d, W, H, i, .55)); a.each(plaid, (4,)); a.shade(33); a.save(name)

if __name__ == "__main__":
    faces(); eyes(); plan()
    for n, num in (("orange1", "7"), ("orange2", "23"), ("orange3", "4"), ("orange4", "99")): jersey(n, "#F4661B", "#FFFFFF", num, "#4A1A08")
    for n, num in (("blue1", "10"), ("blue2", "3"), ("blue3", "88"), ("blue4", "1")): jersey(n, "#1C8FE8", "#FFFFFF", num, "#0B2350")
    shorts("shortsW", "#F2F2F2", "#F4661B", sock="#F4661B", shoe="#2B2D38"); shorts("shortsN", "#1E2A52", "#FFFFFF", sock="#1C8FE8"); shorts("shortsK", "#26272E", "#F4661B", sock="#FFFFFF", shoe="#E8402A")
    pants("jeans", "#3C5F9A", "#F3F3F3", "#CFCFD4", True); pants("black", "#2A2C35", "#EDEDED", "#C9C9CE"); pants("khaki", "#B79A6B", "#6B4326", "#3B2415"); pants("suitleg", "#25283A", "#14141A", "#0A0A0E")
    hoodie("hoodG", "#8C9099", "#F3F3F3"); hoodie("hoodP", "#7A4FC0", "#F3F3F3"); hoodie("hoodK", "#2A2C35", "#F3F3F3"); suit(); striped("stripes", "#F3F1EA", "#C8332E"); striped("ref", "#F5F5F5", "#1B1B20", 7); flannel("flannel", "#B5302B", "#3A1512", "#F0D9A0"); flannel("flannelG", "#3F7A46", "#17301B", "#EAD9A0")
    # one-stud floor tile: colour shading and height
    n = 256; c = Image.new("L", (n, n), 226); d = ImageDraw.Draw(c); d.rectangle((0, 0, n-1, n-1), outline=205, width=3); d.ellipse((58, 62, 206, 210), fill=176); c = c.filter(ImageFilter.GaussianBlur(7)); d = ImageDraw.Draw(c); d.ellipse((54, 54, 202, 202), fill=246); c.filter(ImageFilter.GaussianBlur(1.2)).convert("RGB").save(os.path.join(OUT, "stud.png"))
    h = Image.new("L", (n, n), 60); ImageDraw.Draw(h).ellipse((54, 54, 202, 202), fill=200); h.filter(ImageFilter.GaussianBlur(4)).save(os.path.join(OUT, "stud_h.png"))
