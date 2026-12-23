"""Finishing for the second set: light grade, then whatever each picture needs (ink, scoreboard, smoke, captions). python finish2.py OUT_DIR 01 02 ..."""
import sys, os, math, random; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [os.path.dirname(HERE)]
import numpy as np, grade as G
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageChops
OUT = sys.argv[1]; F = os.environ["THUMB_FONTS"]; W, H = 1920, 1080

def load(n):
    e = G.read_exr(os.path.join(G.WORK, "n"+n+".exr")); f = lambda end: next(v for k, v in e.items() if k.endswith(end)); return e, np.stack([f("Combined."+c) for c in "RGB"], -1), f

def grade(x, ev=0, con=.22, sat=1.10, bloom=.22, sharp=70, lift=0, warm=0):
    x = x*2**ev; k = x.shape[1]/1920
    if bloom: b = np.clip(x-1.05, 0, 3); x = x+bloom*(G.blur(b, 9*k)+.6*G.blur(b, 34*k))
    m = x.max(-1, keepdims=True); over = np.clip(m-1, 0, None); x = x/np.maximum(m, 1)+(over/(over+6))*.22                 # bright colours keep their hue
    s = G.to_srgb(x); s = s*(1-con)+con*(s*s*(3-2*s)); l = (s @ np.array([.3, .59, .11], np.float32))[..., None]; s = l+(s-l)*sat
    if warm: s = s*np.array([1+warm, 1, 1-warm], np.float32)
    im = Image.fromarray((np.clip(s+lift, 0, 1)*255+.5).astype(np.uint8))
    if im.size[1] != H: im = im.resize((round(im.width*H/im.height), H), Image.LANCZOS)
    return im.filter(ImageFilter.UnsharpMask(1.6, sharp, 2)) if sharp else im

def font(n, z): return ImageFont.truetype(os.path.join(F, n), z)
def text(im, t, xy, z, fill="#FFFFFF", edge="#101014", w=10, f="FredokaOne-Regular.ttf", rot=0, drop=0, anchor="mm", grad=None, space=0):
    """Outlined type, optionally tilted; drop = a solid offset under it."""
    ft = font(f, z); L = Image.new("L", (int(ft.getlength(t))+space*len(t)+z*2, z*3), 0); S = L.copy(); c = (L.width//2, L.height//2); x = c[0]-(ft.getlength(t)+space*(len(t)-1))/2
    for ch in ([t] if not space else t): ImageDraw.Draw(L).text((x, c[1]), ch, font=ft, fill=255, anchor="lm"); ImageDraw.Draw(S).text((x, c[1]), ch, font=ft, fill=255, anchor="lm", stroke_width=w); x += ft.getlength(ch)+space
    lay = Image.new("RGBA", L.size, (0, 0, 0, 0)); e = Image.new("RGBA", L.size, edge)
    for k in range(drop, -1, -2): lay.paste(e, (0, k), S)
    face = Image.new("RGBA", L.size, fill)
    if grad: a = np.linspace(0, 1, L.height)[:, None, None]; y0, y1 = c[1]-z*.36, c[1]+z*.36; a = np.clip((np.arange(L.height)-y0)/(y1-y0), 0, 1)[:, None, None]; p, q = (np.array(Image.new("RGB", (1, 1), h).getpixel((0, 0)), float) for h in grad); face = Image.fromarray(np.broadcast_to(p*(1-a)+q*a, (L.height, L.width, 3)).astype(np.uint8)).convert("RGBA")
    lay.paste(face, (0, 0), L); lay = lay.rotate(rot, Image.BICUBIC, expand=True); px = xy[0]-lay.width//2 if anchor == "mm" else xy[0]-z; im.paste(lay, (int(px), int(xy[1]-lay.height//2)), lay); return im

def save(im, n): im = im.convert("RGB").crop((0, 0, W, H)); im.save(os.path.join(OUT, NAMES[n]+".png"), optimize=True); print(NAMES[n], im.size, os.path.getsize(os.path.join(OUT, NAMES[n]+".png"))//1024, "KB")
NAMES = {"01": "01-everyone-wants-it", "02": "02-hold-this", "03": "03-look-up", "04": "04-me-vs-my-team", "05": "05-you-are-the-bomb", "06": "06-clang", "07": "07-one-step", "08": "08-common-to-exclusive", "09": "09-zero-seconds", "10": "10-lights-out", "11": "11-photo-finish", "12": "12-the-plan", "13": "13-get-back-here", "14": "14-stadium-frank", "15": "15-dog-pile"}

def noise(w, h, z, seed, oct_=4):
    r = np.random.default_rng(seed); a = np.zeros((h, w), np.float32); k = 1; t = 0
    for _ in range(oct_): g = r.random((max(2, int(h/z))+2, max(2, int(w/z))+2)).astype(np.float32); a += np.asarray(Image.fromarray(g).resize((w, h), Image.BICUBIC))*k; t += k; k *= .5; z = max(2, z/2)
    return a/t

def plain(n, **k): save(grade(load(n)[1], **k), n)

def f02():
    im = grade(load("02")[1]); text(im, "0:01", (540, 118), 165, "#FF3B30", "#FFFFFF", 13, "BuilderExtended-Bold.otf", 2); save(im, "02")

def f03():
    e, x, f = load("03"); h = f("hero.V") if any(k.endswith("hero.V") for k in e) else f("hero.X"); h = np.clip(h, 0, 1)[..., None]; save(grade(x*(1+h*np.array([1.35, 1.2, .9], np.float32)), ev=-.28, con=.3), "03")

def f04():
    a, b = (grade(load("04"+k)[1]) for k in "ab"); b = b.resize((1046, 1130), Image.LANCZOS).crop((0, 25, 1046, 1105)); im = Image.new("RGB", (W, H)); im.paste(b, (W-b.width, 0)); m = Image.new("L", (W*2, H*2), 0); ImageDraw.Draw(m).polygon([(0, 0), (1988, 0), (1788, H*2), (0, H*2)], fill=255); im.paste(a.crop((0, 0, 1010, H)), (0, 0), m.resize((W, H), Image.LANCZOS).crop((0, 0, 1010, H)))
    l = Image.new("L", (W*2, H*2), 0); ImageDraw.Draw(l).line([(1992, -20), (1784, H*2+20)], fill=255, width=30); im.paste((255, 255, 255), (0, 0), l.resize((W, H), Image.LANCZOS))
    text(im, "ME", (455, 985), 165, w=14, f="Montserrat-Black.ttf"); text(im, "MY TEAM", (1430, 985), 165, w=14, f="Montserrat-Black.ttf")
    for i, (x, y, z) in enumerate(ZZZ): text(im, "z", (x, y), z, w=7, f="FredokaOne-Regular.ttf", rot=-12+i*9)
    save(im, "04")
ZZZ = ((1652, 640, 70), (1714, 560, 92), (1792, 465, 118))

def rope_fuse(im, P, w=26, tip=True):
    """A drawn fuse coming up from the bottom of the frame: that's you."""
    s = 2; lay = Image.new("RGBA", (W*s, H*s), (0, 0, 0, 0)); d = ImageDraw.Draw(lay); Q = []
    for i in range(len(P)-1):
        a, b, c, e = P[max(i-1, 0)], P[i], P[i+1], P[min(i+2, len(P)-1)]
        for k in range(40): u = k/40; Q.append(tuple(.5*(2*b[j]+(c[j]-a[j])*u+(2*a[j]-5*b[j]+4*c[j]-e[j])*u*u+(3*b[j]-a[j]-3*c[j]+e[j])*u**3) for j in (0, 1)))
    n = len(Q); wd = lambda i: w*(1.75-.95*i/n)
    for i, (x, y) in enumerate(Q): r = (wd(i)+7)*s/2; d.ellipse((x*s-r, y*s-r, x*s+r, y*s+r), fill="#2A1D16")
    for i, (x, y) in enumerate(Q): r = wd(i)*s/2; d.ellipse((x*s-r, y*s-r, x*s+r, y*s+r), fill="#C9B391")
    acc = 0
    for i in range(1, n):
        acc += math.dist(Q[i], Q[i-1])
        if acc > wd(i)*.62: acc = 0; x, y = Q[i]; t = math.atan2(Q[i][1]-Q[i-1][1], Q[i][0]-Q[i-1][0]); r = wd(i)*.5; p = [(x+math.cos(t+q)*r*k, y+math.sin(t+q)*r*k) for q, k in ((math.pi/2+.55, 1.02), (0, .1), (-math.pi/2+.55, 1.02))]; d.line([(a*s, b*s) for a, b in p], fill="#7E6A50", width=int(wd(i)*.17*s))
    x, y = Q[-1]; r = random.Random(3)
    for R, c in ((76, "#FF8A1F"), (52, "#FFD23A"), (28, "#FFFBE6")):
        k = 9; pts = [(x*s+math.cos(math.pi*i/k+.2)*R*s*(1 if i % 2 == 0 else .46)*r.uniform(.86, 1.12), y*s+math.sin(math.pi*i/k+.2)*R*s*(1 if i % 2 == 0 else .46)*r.uniform(.86, 1.12)) for i in range(2*k)]; d.polygon(pts, fill=c)
    for i in range(7): a = r.uniform(0, 6.28); q = r.uniform(92, 150); d.line([((x+math.cos(a)*q)*s, (y+math.sin(a)*q)*s), ((x+math.cos(a)*(q+r.uniform(16, 38)))*s, (y+math.sin(a)*(q+22))*s)], fill="#FFC02E", width=9*s//2)
    lay = lay.resize((W, H), Image.LANCZOS); im.paste(lay, (0, 0), lay); return im

def f05():
    im = grade(load("05")[1], ev=.12); rope_fuse(im, [(905, 1120), (890, 960), (955, 800), (1000, 690), (955, 590)], 40); text(im, "POV: you're the bomb", (955, 395), 78, w=8, f="Arimo-Bold.ttf"); save(im, "05")

def f06():
    """Ink: contour lines from normals and depth, flat colour, dot shadows, a hand-cut background."""
    e, x, f = load("06"); hero = f("hero.V") if any(k.endswith("hero.V") for k in e) else f("hero.X"); k = x.shape[1]/W; big = lambda a: np.asarray(Image.fromarray(a.astype(np.float32)).resize((W, H), Image.BICUBIC)); hero = big(hero); N = np.stack([big(f("Normal."+c)) for c in "XYZ"], -1); X = np.stack([big(x[..., c]) for c in range(3)], -1)
    dif = lambda a, r=2: np.maximum(np.abs(a-np.roll(a, r, 0)), np.abs(a-np.roll(a, r, 1))); c = np.clip(G.to_srgb(X), 0, 1); l = c @ np.array([.3, .59, .11]); sat = c.max(-1)-c.min(-1); hue = c/np.maximum(c.max(-1, keepdims=True), .05)
    edge = np.zeros((H, W), bool); edge[8:-8, 8:-8] = True; en = (dif(N).sum(-1) > .75) & edge; ec = (dif(hue, 2).max(-1) > .20) & (hero > .5); eh = (dif(hero, 5) > .4) & edge; ln = Image.fromarray(((en & (hero > .3)) | ec).astype(np.uint8)*255).filter(ImageFilter.MaxFilter(3)); sil = Image.fromarray(eh.astype(np.uint8)*255).filter(ImageFilter.MaxFilter(7)); ink = ImageChops.lighter(ln, sil).filter(ImageFilter.GaussianBlur(1.5)).point(lambda v: 255 if v > 150 else 0 if v < 70 else int((v-70)*3.2))
    c2 = np.clip(hue*np.clip(np.ceil(l*4)/4*.55+.55, 0, 1)[..., None], 0, 1); g = (c2 @ np.array([.3, .59, .11]))[..., None]; c2 = np.clip(g+(c2-g)*1.25, 0, 1)
    yy, xx = np.mgrid[0:H, 0:W]; t = math.radians(38); u, v = xx*math.cos(t)+yy*math.sin(t), -xx*math.sin(t)+yy*math.cos(t); p = 11; dot = np.hypot((u % p)-p/2, (v % p)-p/2); sh = np.clip((.50-l)/.42, 0, 1); c2 = c2*(1-.62*((dot < sh*p*.66) & (l < .5))[..., None]); bk = np.clip((.30-c.max(-1))/.08, 0, 1)[..., None]; c2 = c2*(1-bk)+np.array([.08, .075, .10])*bk
    s = 2; bg = Image.new("RGB", (W*s, H*s), "#FF7A2E"); d = ImageDraw.Draw(bg); cx, cy = 925, 285; zig = [(1010, -10), (900, 170), (1030, 300), (880, 470), (1040, 640), (905, 800), (1010, 960), (930, 1100)]; d.polygon([(a*s, b*s) for a, b in zig+[(W+10, 1100), (W+10, -10)]], fill="#2F9BEA"); r = random.Random(12)
    for i in range(74):
        a = i/74*2*math.pi+r.uniform(-.03, .03); q0 = r.uniform(520, 900); w = r.uniform(.008, .026); P = [(cx+math.cos(a)*q0, cy+math.sin(a)*q0*.8), (cx+math.cos(a-w)*2300, cy+math.sin(a-w)*2300), (cx+math.cos(a+w)*2300, cy+math.sin(a+w)*2300)]; d.polygon([(m*s, n_*s) for m, n_ in P], fill="#15131A")
    def star(R, col, n, seed, k=.55):
        q = random.Random(seed); d.polygon([((cx+math.cos(math.pi*i/n)*R*(1 if i % 2 == 0 else k)*q.uniform(.8, 1.18))*s, (cy+math.sin(math.pi*i/n)*R*.86*(1 if i % 2 == 0 else k)*q.uniform(.8, 1.18))*s) for i in range(2*n)], fill=col)
    star(545, "#15131A", 15, 5); star(515, "#FFFDF4", 15, 5); star(335, "#FFD83A", 13, 8); bg = bg.resize((W, H), Image.LANCZOS); g = np.asarray(bg, float)/255; dots = (dot < 3.0) & (g[..., 2] < .35) & (g[..., 0] > .9) & (g[..., 1] < .6); g = np.where(dots[..., None], g*np.array([.86, .72, .7]), g)
    m = Image.fromarray((np.clip(hero, 0, 1)*255).astype(np.uint8)); rim = m.filter(ImageFilter.MaxFilter(17)).filter(ImageFilter.GaussianBlur(1.2)); im = Image.fromarray((g*255).astype(np.uint8)); im.paste((255, 253, 244), (0, 0), rim); im.paste(Image.fromarray((c2*255).astype(np.uint8)), (0, 0), m); im.paste((21, 19, 26), (0, 0), ink)
    x0 = 655
    for i, ch in enumerate("CLANG!"): text(im, ch, (x0-35+i*132, 895+(-14, 8, -6, 12, -10, 2)[i]), (272, 244, 255, 244, 260, 284)[i], "#FFE14A", "#15131A", 15, "Bangers-Regular.ttf", (9, -4, 5, -6, 4, -9)[i], drop=14)
    save(im, "06")

def f08():
    im = grade(load("08")[1])
    for t, c, (x, y), z in RAR: text(im, t, (x, y), z, c[0], w=9, f="FredokaOne-Regular.ttf", grad=c)
    save(im, "08")
RAR = [("COMMON", ("#FFFFFF", "#C9D0DC"), (222, 1036), 54), ("RARE", ("#B6FFE0", "#2FD598"), (584, 1002), 66), ("EPIC", ("#D9D6FF", "#8A7CFF"), (934, 962), 74), ("LEGENDARY", ("#FFF2A8", "#FFB31F"), (1284, 905), 53), ("EXCLUSIVE", ("#FFD9FB", "#F05BE0"), (1634, 860), 56)]

def f09():
    im = grade(load("09")[1]); A = np.zeros((H, W), np.float32); r = random.Random(6); yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    for x, y, z, n in SMOKE:
        for i in range(n): t = i/n; q = z*(.35+1.5*t); cx = x+math.sin(t*5+x)*42*t+r.uniform(-12, 12)*(1+t); cy = y-t*z*8.5; A = np.maximum(A, np.exp(-(((xx-cx)**2+(yy-cy)**2)/(2*q*q)))*(1-t)**.8*.95)
    A *= np.clip((noise(W, H, 90, 5)-.22)*3.4, 0, 1); sh = .30+.35*noise(W, H, 60, 9); im = Image.composite(Image.fromarray((np.stack([sh, sh*.98, sh*1.04], -1)*255).astype(np.uint8)), im, Image.fromarray((np.clip(A, 0, .88)*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(2)))
    text(im, "0:00", (1300, 150), 120, "#FF3B30", "#FFFFFF", 11, "BuilderExtended-Bold.otf", -3) if False else None; save(im, "09")
SMOKE = [(965, 170, 34, 34), (640, 392, 24, 26), (1270, 392, 24, 26)]

def f11():
    e, x, f = load("11"); hero = f("hero.V") if any(k.endswith("hero.V") for k in e) else f("hero.X"); k = x.shape[1]/W; w = 1-np.clip(hero, 0, 1); n = max(3, int(74*k)); acc = np.zeros_like(x); wt = np.zeros_like(w); X = np.minimum(x, 1.6)
    for i in range(-n//2, n//2+1, max(1, int(2*k))): c = np.clip(np.arange(x.shape[1])-i, 0, x.shape[1]-1); acc += (X*w[..., None])[:, c]; wt += w[:, c]
    b = acc/np.maximum(wt, 1e-3)[..., None]; h = np.clip(hero, 0, 1)[..., None]; im = grade(b*(1-h)+x*h, sharp=60); s = 2
    lay = Image.new("RGBA", (760*s, 110*s), (0, 0, 0, 0)); d = ImageDraw.Draw(lay); B = lambda z: font("BuilderExtended-Bold.otf", z*s); R = lambda a, c: d.rectangle([v*s for v in a], fill=c)
    R((0, 0, 560, 74), "#14161F"); R((0, 0, 12, 74), "#F4661B"); R((548, 0, 560, 74), "#1C8FE8"); R((206, 0, 354, 74), "#F5F5F2"); R((572, 0, 716, 74), "#E3262E"); T_ = lambda t, x, z, c: d.text((x*s, 38*s), t, font=B(z), fill=c, anchor="mm"); T_("ORANGE", 109, 30, "#FFFFFF"); T_("BLUE", 451, 30, "#FFFFFF"); T_("4", 243, 48, "#14161F"); T_("4", 317, 48, "#14161F"); R((278, 34, 282, 40), "#14161F"); T_("0:01", 644, 40, "#FFFFFF"); lay = lay.resize((760, 110), Image.LANCZOS); im.paste(lay, (70, 62), lay); save(im, "11")

def f15():
    im = grade(load("15")[1]); s = 2; x, y, a, b, tail = BUB; l = Image.new("RGBA", (W*s, H*s), (0, 0, 0, 0)); d = ImageDraw.Draw(l)
    for g, c in ((9, "#15131A"), (0, "#FFFFFF")): d.ellipse([v*s for v in (x-a-g, y-b-g, x+a+g, y+b+g)], fill=c); d.polygon([(p*s, q*s) for p, q in ((tail[0]+g*1.6*(1 if tail[0] > x else -1), tail[1]+g*1.4), (x+(50+g)*(1 if tail[0] > x else -1)+30, y+b*.55), (x+(50-g)*(1 if tail[0] > x else -1)-30-g, y+b*.8))], fill=c)
    l = l.resize((W, H), Image.LANCZOS); im.paste(l, (0, 0), l); ImageDraw.Draw(im).text((x, y+4), "MINE!!", font=font("Bangers-Regular.ttf", 112), fill="#15131A", anchor="mm"); save(im, "15")
BUB = (560, 330, 190, 98, (800, 505))

KW = {"03": dict(ev=.05), "10": dict(ev=.4, con=.1, bloom=.4), "12": dict(ev=.05), "14": dict()}
if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for n in sys.argv[2:]: globals()["f"+n]() if "f"+n in globals() else plain(n, **KW.get(n, {}))
