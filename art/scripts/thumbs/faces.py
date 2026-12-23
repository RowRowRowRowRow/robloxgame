"""Expressive avatar faces for the ad thumbnails -> art/thumbnails/faces/*.png (transparent, projected on the head's front).
Canvas: head front view, x -0.65..0.65 studs, z 3.95..5.25 studs.   python art/scripts/thumbs/faces.py"""
import math, os
from PIL import Image, ImageDraw
S = 4096; OUT = os.path.join(os.path.dirname(__file__), "..", "..", "thumbnails", "faces")
INK = (26, 16, 24, 255); WHITE = (255, 255, 255, 255)
px = lambda x, z: ((x+.65)/1.3*S, (5.25-z)/1.3*S)
U = S/1.3

def smooth(pts, k=14, closed=True):
    n = len(pts); out = []
    for i in range(n if closed else n-1):
        g = (lambda j: pts[j % n]) if closed else (lambda j: pts[min(max(j, 0), n-1)])
        a, b, c, d = g(i-1), g(i), g(i+1), g(i+2)
        for j in range(k):
            t = j/k
            out.append(tuple(.5*(2*b[q]+(c[q]-a[q])*t+(2*a[q]-5*b[q]+4*c[q]-d[q])*t*t+(3*b[q]-a[q]-3*c[q]+d[q])*t**3) for q in (0, 1)))
    if not closed: out.append(tuple(pts[-1]))
    return out

class Face:
    def __init__(s): s.im = Image.new("RGBA", (S, S), (0, 0, 0, 0)); s.d = ImageDraw.Draw(s.im)
    def poly(s, pts, fill, sm=True): s.d.polygon([px(*p) for p in (smooth(pts) if sm else pts)], fill=fill)
    def ell(s, x, z, rx, rz, fill): a, b = px(x-rx, z+rz); c, e = px(x+rx, z-rz); s.d.ellipse([a, b, c, e], fill=fill)
    def line(s, pts, w, fill=INK, sm=True, taper=False):
        P = smooth(pts, 24, False) if sm else pts; n = len(P)
        for i, p in enumerate(P):
            r = w/2*(math.sin(math.pi*min(max(i/(n-1), .0), 1))**.5*.85+.15 if taper else 1); s.ell(p[0], p[1], r, r, fill)
        if not taper:
            s.d.line([px(*p) for p in P], fill=fill, width=int(w*U), joint="curve")
    def clip(s, pts, draw, sm=True):
        """Run draw(face) and keep only what falls inside pts."""
        t = Face(); draw(t); m = Image.new("L", (S, S), 0)
        ImageDraw.Draw(m).polygon([px(*p) for p in (smooth(pts) if sm else pts)], fill=255)
        s.im.paste(t.im, (0, 0), Image.composite(t.im.getchannel("A"), Image.new("L", (S, S), 0), m)); s.d = ImageDraw.Draw(s.im)
    def save(s, name): os.makedirs(OUT, exist_ok=True); s.im.resize((1536, 1536), Image.LANCZOS).save(os.path.join(OUT, name+".png"))

def eye(f, cx, cz, rx, rz, iris, look=(0, 0), ir=.6, lid=None, side=1, out=.022):
    """Outlined eye. lid=(inner z, outer z) cuts the top with a slanted lid."""
    f.ell(cx, cz, rx+out, rz+out, INK)
    ring = [(cx+rx*math.cos(a), cz+rz*math.sin(a)) for a in [2*math.pi*i/40 for i in range(40)]]
    def inner(t):
        t.ell(cx, cz, rx, rz, WHITE)
        t.d.rectangle([*px(cx-rx, cz+rz), *px(cx+rx, cz+rz*.6)], fill=(206, 214, 238, 255))
        ix, iz = cx+look[0], cz+look[1]; q = rx*ir
        t.ell(ix, iz, q*1.12, q*1.32, INK); t.ell(ix, iz, q, q*1.2, iris)
        t.ell(ix, iz-q*.35, q*.72, q*.62, tuple(min(255, int(c*1.45+35)) for c in iris[:3])+(255,))
        t.ell(ix, iz+q*.08, q*.52, q*.66, INK)
        t.ell(ix+q*.36, iz+q*.52, q*.34, q*.38, WHITE); t.ell(ix-q*.38, iz-q*.5, q*.16, q*.18, WHITE)
    f.clip(ring, inner, False)
    if lid:
        zi, zo = lid; a, b = cx-side*(rx+out*1.4), cx+side*(rx+out*1.4)     # inner end, outer end
        f.d.polygon([px(a, zi), px(b, zo), px(b, cz+rz+.09), px(a, cz+rz+.09)], fill=(0, 0, 0, 0))
        f.line([(a, zi), (b, zo)], .038, sm=False)

def brow(f, side, inner, outer, w=.07, bend=.02, col=(48, 26, 20, 255)):
    a, b = inner, outer; m = ((a[0]+b[0])/2, (a[1]+b[1])/2+bend)
    top = [(side*a[0], a[1]+w*.5), (side*m[0], m[1]+w*.62), (side*b[0], b[1]+w*.12)]
    bot = [(side*b[0], b[1]-w*.18), (side*m[0], m[1]-w*.42), (side*a[0], a[1]-w*.5)]
    f.poly(smooth(top, 10, False)+smooth(bot, 10, False), col, False)

def mouth(f, pts, teeth_top=None, teeth_bot=None, tongue=None, out=.026, inside=(92, 16, 34, 255), gaps=0):
    P = smooth(pts); f.d.polygon([px(*p) for p in P], fill=INK)
    f.d.line([px(*p) for p in P+P[:2]], fill=INK, width=int(out*2*U), joint="curve")
    for p in P: f.ell(p[0], p[1], out, out, INK)
    xs = [p[0] for p in P]; lo, hi = min(xs), max(xs); zs = [p[1] for p in P]; zl, zh = min(zs), max(zs)
    def inner(t):
        t.d.rectangle([0, 0, S, S], fill=inside)
        if tongue: t.ell(*tongue, (240, 92, 108, 255)); t.ell(tongue[0], tongue[1]+tongue[3]*.25, tongue[2]*.08, tongue[3]*.6, (205, 62, 84, 255))
        if teeth_top: t.d.polygon([px(*p) for p in smooth(teeth_top, 14, False)]+[px(hi, zh+.1), px(lo, zh+.1)], fill=(255, 253, 246, 255))
        if teeth_bot: t.d.polygon([px(*p) for p in smooth(teeth_bot, 14, False)]+[px(hi, zl-.1), px(lo, zl-.1)], fill=(236, 232, 232, 255))
        for i in range(1, gaps):
            x = lo+(hi-lo)*i/gaps; t.d.line([px(x, zl-.1), px(x*.94, zh+.1)], fill=(120, 96, 110, 255), width=int(.011*U))
    f.clip(P, inner, False)

def drop(f, x, z, s, ang=0):
    P = [(0, 1.5), (.45, .45), (.72, -.25), (.5, -.85), (0, -1.05), (-.5, -.85), (-.72, -.25), (-.45, .45)]; c, q = math.cos(ang), math.sin(ang)
    T = lambda k: [(x+s*k*(a*c-b*q), z+s*k*(a*q+b*c)) for a, b in P]
    f.poly(T(1.28), INK); f.poly(T(1), (120, 214, 255, 255)); f.ell(x-s*.2, z-s*.2, s*.2, s*.34, WHITE)

BLUE, GREEN, AMBER, BROWN = (28, 120, 230, 255), (40, 170, 90, 255), (240, 140, 20, 255), (110, 62, 34, 255)

def grin(iris=AMBER):                                   # angry, toothy, about to swing
    f = Face()
    for s in (-1, 1):
        eye(f, s*.225, 4.665, .135, .125, iris, (-s*.03, -.015), .56, (4.665, 4.765), s)
        brow(f, s, (.07, 4.695), (.40, 4.845), .095, .012)
    mouth(f, [(-.33, 4.44), (-.17, 4.405), (0, 4.395), (.17, 4.405), (.33, 4.46), (.30, 4.30), (.17, 4.185), (0, 4.15), (-.17, 4.175), (-.29, 4.28)],
          [(-.4, 4.30), (0, 4.275), (.4, 4.31)], [(-.4, 4.285), (0, 4.262), (.4, 4.295)], gaps=8)
    f.line([(-.375, 4.475), (-.345, 4.44), (-.335, 4.40)], .026); f.line([(.375, 4.495), (.345, 4.46), (.335, 4.42)], .026); return f

def shout(iris=BLUE):                                   # battle cry
    f = Face()
    for s in (-1, 1):
        eye(f, s*.23, 4.69, .13, .125, iris, (-s*.025, -.02), .55, (4.685, 4.80), s)
        brow(f, s, (.075, 4.72), (.41, 4.875), .1, .01)
    mouth(f, [(-.27, 4.50), (-.13, 4.515), (0, 4.505), (.13, 4.515), (.27, 4.50), (.285, 4.34), (.22, 4.13), (0, 4.06), (-.22, 4.13), (-.285, 4.34)],
          [(-.4, 4.43), (0, 4.405), (.4, 4.43)], [(-.4, 4.13), (0, 4.115), (.4, 4.13)], (0, 4.13, .17, .13)); return f

def panic(iris=BLUE):                                   # it's about to blow
    f = Face()
    for s in (-1, 1):
        eye(f, s*.215, 4.645, .165, .19, iris, (s*.012, -.005), .3)
        brow(f, s, (.12, 4.93), (.37, 4.86), .055, .02)
    mouth(f, [(-.2, 4.375), (-.09, 4.40), (0, 4.385), (.09, 4.40), (.2, 4.375), (.255, 4.2), (.19, 4.045), (0, 4.0), (-.19, 4.045), (-.255, 4.2)],
          [(-.4, 4.325), (0, 4.305), (.4, 4.325)], None, (0, 4.05, .155, .11))
    drop(f, .47, 4.80, .055, -.25); drop(f, -.50, 4.50, .04, .25); return f

def smug(iris=GREEN):                                   # look at my hammer
    f = Face()
    for s in (-1, 1):
        eye(f, s*.225, 4.64, .14, .135, iris, (.03, -.02), .6, (4.69, 4.705) if s > 0 else (4.675, 4.69), s)
    brow(f, 1, (.09, 4.80), (.39, 4.895), .07, .05); brow(f, -1, (.09, 4.76), (.39, 4.78), .07, .015)
    mouth(f, [(-.17, 4.33), (-.02, 4.305), (.14, 4.335), (.30, 4.435), (.27, 4.30), (.15, 4.205), (0, 4.19), (-.12, 4.235)],
          [(-.4, 4.24), (0, 4.232), (.4, 4.32)], [(-.4, 4.23), (0, 4.222), (.4, 4.31)], gaps=6)
    f.line([(.335, 4.475), (.312, 4.445), (.306, 4.40)], .024); return f

def dizzy():                                            # K.O.
    f = Face()
    for s in (-1, 1):
        f.ell(s*.22, 4.645, .172, .172, INK); f.ell(s*.22, 4.645, .15, .15, WHITE)
        f.line([(s*.22+s*(.008+.0205*t)*math.cos(t*1.0+.4), 4.645+(.008+.0205*t)*math.sin(t*1.0+.4)) for t in [i*.35 for i in range(19)]], .026)
        brow(f, s, (.10, 4.885), (.36, 4.835), .055, .03)
    mouth(f, [(-.2, 4.33), (-.1, 4.375), (0, 4.34), (.1, 4.375), (.2, 4.33), (.19, 4.17), (.08, 4.09), (-.08, 4.09), (-.19, 4.17)],
          [(-.4, 4.30), (0, 4.29), (.4, 4.30)], None, (.03, 4.12, .12, .09)); return f

def gulp(iris=BROWN):                                   # clenched, looking sideways
    f = Face()
    for s in (-1, 1):
        eye(f, s*.22, 4.65, .155, .17, iris, (.082, -.012), .36); brow(f, s, (.11, 4.915), (.37, 4.845), .06, .02)
    mouth(f, [(-.25, 4.34), (-.12, 4.365), (0, 4.34), (.12, 4.365), (.25, 4.34), (.25, 4.20), (.12, 4.17), (0, 4.195), (-.12, 4.17), (-.25, 4.20)],
          [(-.4, 4.275), (0, 4.27), (.4, 4.275)], [(-.4, 4.262), (0, 4.257), (.4, 4.262)], gaps=8)
    drop(f, .49, 4.77, .055, -.25); return f

def cheer():                                            # we scored
    f = Face()
    for s in (-1, 1):
        f.line([(s*.345, 4.605), (s*.30, 4.70), (s*.215, 4.74), (s*.13, 4.70), (s*.085, 4.605)], .048); brow(f, s, (.12, 4.885), (.36, 4.86), .055, .03)
        f.ell(s*.40, 4.47, .075, .045, (255, 120, 120, 120))
    mouth(f, [(-.27, 4.49), (-.13, 4.47), (0, 4.465), (.13, 4.47), (.27, 4.49), (.245, 4.28), (.14, 4.13), (0, 4.085), (-.14, 4.13), (-.245, 4.28)], [(-.4, 4.385), (0, 4.365), (.4, 4.385)], None, (0, 4.12, .15, .11)); return f

def sneak(iris=BROWN):                                  # shh, looking back over a shoulder
    f = Face()
    for s in (-1, 1):
        eye(f, s*.22, 4.655, .15, .155, iris, (-.085, .02), .42); brow(f, s, (.10, 4.875 if s > 0 else 4.90), (.37, 4.855 if s > 0 else 4.835), .06, .025)
    mouth(f, [(-.13, 4.315), (-.05, 4.33), (.04, 4.315), (.13, 4.335), (.14, 4.265), (.05, 4.235), (-.05, 4.25), (-.13, 4.235)], [(-.4, 4.284), (0, 4.28), (.4, 4.288)], [(-.4, 4.274), (0, 4.27), (.4, 4.278)], gaps=5); drop(f, .47, 4.80, .055, -.25); return f

ALL = dict(grin=grin, shout=shout, panic=panic, smug=smug, dizzy=dizzy, gulp=gulp, cheer=cheer, sneak=sneak)
if __name__ == "__main__":
    sheet = Image.new("RGB", (len(ALL)*420, 420), (238, 190, 140))
    for i, (k, fn) in enumerate(ALL.items()):
        f = fn(); f.save(k); im = f.im.resize((420, 420), Image.LANCZOS); sheet.paste(im, (i*420, 0), im)
    sheet.save(os.path.join(os.environ.get("TEMP", "."), "faces.png"))
