"""Extra faces, clothes and floor tiles for the third set (drawn look). python paint3.py OUT_DIR"""
from paint import *
BLUSH = (255, 120, 130, 255)
def blush(f, y=56, dx=33, n=3):
    for s in (-1, 1):
        for k in range(n): x = 50+s*dx+(k-1)*4.4; f.stroke([(x+1.6, y-3), (x-1.6, y+3)], 1.9, BLUSH, .8)

def faces3():
    f = Face(31); f.eye(33, 37, 12.5, (.25, -.1), .20, w=3); f.stroke([(58, 30), (68, 38), (58, 46)], 4.4, taper=.7); f.stroke([(20, 18), (30, 13), (42, 17)], 3.4)                    # one eye popping, one squeezed shut
    P = [(28, 62), (50, 57), (73, 63), (69, 80), (50, 86), (32, 79)]; mouth(f, P, teeth=[(20, 50), (80, 50), (80, 65), (20, 65)], tongue=(54, 84, 14, 9)); f.save("bonk")
    f = Face(32); [f.stroke([(x-9, 45), (x-5, 36), (x, 33), (x+5, 36), (x+9, 45)], 4.0, taper=.6) for x in (33, 67)]; mouth(f, [(33, 57), (50, 59), (67, 57), (63, 73), (50, 80), (37, 73)], tongue=(50, 80, 12, 8)); blush(f, 55, 36); f.save("cute")
    f = Face(33); f.stroke([(24, 40), (34, 43), (44, 40)], 4); f.stroke([(56, 40), (66, 43), (76, 40)], 4); f.stroke([(22, 26), (33, 23), (44, 28)], 3); f.stroke([(56, 28), (67, 23), (78, 26)], 3); f.stroke([(36, 61), (44, 67), (50, 62), (56, 67), (64, 61)], 3.6, taper=.7); blush(f, 55, 34); f.save("snug")
    f = Face(34)                                                                          # lashes, brows down, open grin
    for s in (-1, 1): f.dot(50+s*16, 41, 5.4, 9); f.stroke([(50+s*8, 33), (50+s*17, 30), (50+s*25, 35)], 3.4); f.stroke([(50+s*24, 34), (50+s*29, 31)], 2.6); f.stroke([(50+s*7, 26), (50+s*17, 19), (50+s*28, 18)], 3.4)
    mouth(f, [(33, 58), (50, 61), (68, 56), (64, 71), (50, 77), (38, 72)], teeth=[(20, 50), (80, 50), (80, 64), (20, 64)], tongue=(50, 77, 11, 6)); blush(f, 56, 35); f.save("bold")
    f = Face(35); f.eye(33, 39, 12.5, (0, 0), .17, w=2.8); f.eye(67, 39, 12.5, (0, 0), .17, w=2.8); f.stroke([(17, 20), (28, 13), (40, 16)], 3.4); f.stroke([(60, 16), (72, 13), (83, 20)], 3.4)                 # full panic
    mouth(f, [(30, 63), (50, 57), (70, 63), (74, 82), (50, 92), (26, 82)], teeth=[(20, 50), (80, 50), (80, 64), (20, 64)], tongue=(50, 92, 16, 11)); f.save("panic")
    f = Face(36); f.stroke([(50, 0), (50, 100)], 1.1, (70, 72, 84, 255), 1); [f.d.rounded_rectangle((*f.k((50-w, 50-h)), *f.k((50+w, 50+h))), 26, fill=(52, 53, 62, 255)) for w, h in ((15, 5.4), (5.4, 15))]; f.save("plus")

def dummy():
    K, L = rgb("#34353E"), rgb("#5A5C68")
    def plus(d, x, y, r=.17): r *= S; w = r*.36; d.rounded_rectangle((x-r, y-w, x+r, y+w), w*.5, fill=K); d.rounded_rectangle((x-w, y-r, x+w, y+r), w*.5, fill=K)
    def seam(d, *p): d.line(p, fill=L, width=4)
    t = Part("torso"); solid(t, rgb("#AEAFB8"))
    def g(d, W, H, i):
        seam(d, W/2, 0, W/2, H); seam(d, 0, H/2, W, H/2)
        for x in ((.25, .75) if W > S*1.5 else (.5,)): plus(d, W*x, H*.27); plus(d, W*x, H*.76)
    t.each(g); t.save("dummy")
    for k in ("arm", "leg"):
        a = Part(k); solid(a, rgb("#AEAFB8"))
        a.each(lambda d, W, H, i: (seam(d, 0, H*.5, W, H*.5), seam(d, W*.5, 0, W*.5, H*.24), plus(d, W*.5, H*.27), plus(d, W*.5, H*.75))); a.each(lambda d, W, H, i: plus(d, W*.5, H*.5, .2), (4, 5)); a.save("dummy")

def santa():
    R_, W_, K = rgb("#D9232B"), rgb("#FFFFFF"), rgb("#1D1B22"); t = Part("torso"); solid(t, R_); t.each(lambda d, W, H, i: (d.rectangle((0, H*.88, W, H), fill=W_), d.rectangle((0, H*.60, W, H*.74), fill=K))); d = ImageDraw.Draw(t.f[0]); W, H = t.f[0].size
    d.rectangle((W*.44, 0, W*.56, H*.60), fill=W_); d.rectangle((W*.44, H*.74, W*.56, H), fill=W_); d.rounded_rectangle((W*.41, H*.57, W*.59, H*.77), 8, outline=rgb("#FFC72E"), width=13); t.each(lambda d, W, H, i: d.rectangle((0, 0, W, H*.08), fill=W_), (0, 1, 2, 3)); t.shade(41); t.save("santa")
    a = Part("arm"); solid(a, R_, 0, .84); a.each(lambda d, W, H, i: d.rectangle((0, H*.66, W, H*.82), fill=W_)); a.each(lambda d, W, H, i: d.rectangle((0, H*.82, W, H), fill=rgb("#2B2D38"))); a.each(lambda d, W, H, i: d.rectangle((0, 0, W, H), fill=rgb("#2B2D38")), (5,)); a.shade(43); a.save("santa")
    l = Part("leg"); solid(l, R_); l.each(lambda d, W, H, i: (d.rectangle((0, H*.66, W, H), fill=K), d.rectangle((0, H*.58, W, H*.70), fill=W_))); l.each(lambda d, W, H, i: d.rectangle((0, 0, W, H), fill=K), (5,)); l.shade(45); l.save("santa")
    # candy tights, for under a dress
    l = Part("leg"); solid(l, W_); l.each(lambda d, W, H, i: [d.rectangle((0, H*(k+.5)/6, W, H*(k+1)/6), fill=R_) for k in range(6)]); l.each(lambda d, W, H, i: d.rectangle((0, H*.86, W, H), fill=K)); l.each(lambda d, W, H, i: d.rectangle((0, 0, W, H), fill=K), (5,)); l.shade(47); l.save("candy")

def tiles():
    n = 1024; r = random.Random(4); im = Image.new("L", (n, n), 0); d = ImageDraw.Draw(im); q = n//2                                   # 2 x 2 plates, 4 squares a side
    for i in range(2):
        for j in range(2):
            v = 238 if (i+j) % 2 else 196; d.rectangle((i*q, j*q, i*q+q, j*q+q), fill=v)
            for k in range(1, 4): c = v-22; d.line((i*q+k*q//4, j*q, i*q+k*q//4, j*q+q), fill=c, width=5); d.line((i*q, j*q+k*q//4, i*q+q, j*q+k*q//4), fill=c, width=5)
    for k in range(3): d.line((k*q, 0, k*q, n), fill=255, width=9); d.line((0, k*q, n, k*q), fill=255, width=9)
    im.convert("RGB").save(os.path.join(OUT, "grid.png"))

if __name__ == "__main__": faces3(); dummy(); santa(); tiles()
