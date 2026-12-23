"""Finishes the third set. python finish3.py OUT_DIR 01 02 ...   writes the wide picture, and the square tile next to it (SQ sets where the square is cut)."""
from ink3 import *
OUT = sys.argv[1]
NAMES = {"01": "01-behind-you", "02": "02-last-thing-you-see", "03": "03-bonk", "04": "04-home-run", "05": "05-loose-ball", "06": "06-inside-the-goal", "07": "07-exclusive", "08": "08-batter-up", "09": "09-all-mine", "10": "10-sweet-tooth", "11": "11-special-delivery", "12": "12-found-you", "13": "13-bombman", "14": "14-high-noon", "15": "15-crash-test"}
SQ = {"01": 370, "02": 440, "04": 335, "05": 400, "07": 230, "08": 340, "09": 620, "12": 500, "13": 490, "14": 235, "15": 490}; QUICK = "--quick" in sys.argv
def save(c, n, **k):
    im = finish(c, seed=int(n), **k); x = SQ.get(n, 420); sq = im.crop((x, 0, x+1080, 1080)); d = os.path.join(OUT, "square"); os.makedirs(d, exist_ok=True)
    if QUICK: im.resize((960, 540), Image.LANCZOS).save(os.path.join(OUT, NAMES[n]+".jpg"), quality=88); sq.resize((512, 512), Image.LANCZOS).save(os.path.join(d, NAMES[n]+".jpg"), quality=88); return
    im.save(os.path.join(OUT, NAMES[n]+".png"), compress_level=7); sq.resize((1024, 1024), Image.LANCZOS).save(os.path.join(d, NAMES[n]+".png"), compress_level=7); print(NAMES[n], os.path.getsize(os.path.join(OUT, NAMES[n]+".png"))//1024, "KB")
def pen(): l = layer(); return l, ImageDraw.Draw(l)
BLUE = ("#1E7BE8", "#4DB4F8", "#C9F0FF")

# ---- drawn
def drawn(n, vp, hz, seed=2, n0=46, r0=330, wob=1.8, **k): p = Pic(n, wob); c = p.painted(**k); c = paintsky(p, c, *BLUE, hz, seed=seed); c = speed(c, vp, n0, r0, seed+1, mask=1-p.hero); return p, p.inked(c)
def f01():
    p, c = drawn("01", (1060, 400), 760); l, d = pen(); fuse(d, p.P["fuse"], 60)
    for x, y, r, a in ((760, 250, 17, -30), (715, 330, 13, -55), (1000, 300, 13, 25)): drop(d, x, y, r, a)
    c = over(c, l); save(speed(c, (1060, 400), 20, 640, 9, (4, 22), .9), "01")
def f02():
    p, c = drawn("02", (720, 470), 900, 4, 60, 430); save(speed(c, (720, 470), 34, 600, 9, (5, 30), .92), "02")
def f03():
    p, c = drawn("03", (930, 400), 700, 6, 40, 420); l, d = pen(); sparks(d, 930, 330, 330, 520, 16, 4, "#FFE14A", 26, (185, 355)); fuse(d, p.P["fuse"], 46)
    for x, y, R_, s in ((560, 330, 58, 3), (1660, 250, 46, 5), (700, 160, 30, 8)): burst(d, x, y, R_, 5, s, ("#FFD23A", "#FFF3B0", "#FFF3B0"), .48, -.94, 6, (1, .5, .1))
    save(speed(over(c, l), (930, 420), 18, 700, 9, (4, 20), .85), "03")
def f04():
    p = Pic("04"); c = p.painted(); c = paintsky(p, c, *BLUE, 760, seed=8); h = p.P["hit"]; c = speed(c, h[:2], 60, 200, 5, mask=1-p.hero); l, d = pen(); burst(d, h[0], h[1], 190, 11, 4, ("#FFC928", "#FFF6CF", "#FFFFFF"), .5, .2, 8, (1, .66, .3)); c = over(c, l, mask=1-p.hero); c = p.inked(c); l, d = pen(); fuse(d, p.P["fuse"], 38)
    for x, y, r, a in ((420, 130, 18, 120), (380, 230, 14, 100), (860, 70, 15, 160)): drop(d, x, y, r, a)
    save(speed(over(c, l), h[:2], 26, 620, 9, (5, 26), .9), "04")

# ---- painted
def f05():
    p = Pic("05"); c = p.painted(.16, tone=(.26, .56), sh=("#A79AE0", "#6A58B0"), hatch=.30, cellk=1.2); w = np.clip(edge_white(c, p, 5), 0, 1)*(1-p.hero); c = p.inked(c, (8, 5, 3)); c = mix(c, np.ones(3, np.float32), w*(fblur(1-p.hero, 1)>.9)*.9); l, d = pen(); fuse(d, p.P["fuse"], 50); c = over(c, l)
    g = (1-p.hero)*(rnd(26, 71, -52, 7) > .60)*.10; c = mix(c, np.ones(3, np.float32), g); b = p.P["fuse_c"]; save(speed(speed(c, b[:2], 34, 360, 3, (3, 12), .8, mask=1-p.hero, asp=1), b[:2], 12, 620, 8, (4, 16), .8, asp=1), "05")
def f06():
    p = Pic("06"); c = p.painted(.16, tone=(.26, .56), sh=("#A79AE0", "#6A58B0"), hatch=.28, cellk=1.2); g = np.clip(YY/760, 0, 1); bg = mix(np.broadcast_to(hexf("#2B2F9E"), (H, W, 3)), hexf("#8F8BFF"), st(g, 0, 1)); q = rnd(90, 5, -52, 5); bg = bg*(.92+.16*q)[..., None]
    for x, w, a in ((180, 260, .3), (760, 200, .24), (1230, 220, .28), (1790, 280, .3)): u = np.abs((XX-960)*.55+960-(x+(YY-0)*.0)-(x-960)*-.2)/(w*(.3+YY/900)); bg = mix(bg, np.ones(3, np.float32), np.clip(1-u, 0, 1)**1.5*a*(1-YY/1300))
    c = mix(c, bg, fblur(p.sky.astype(np.float32), .8)); c = speed(c, (960, 520), 44, 300, 3, (3, 14), .75, mask=1-p.hero, asp=1); cy = (p.em & (p.A[..., 0] < .1)) | (p.em & (c[..., 2] > .8) & (c[..., 0] < .4)); q = np.hypot(XX-960, YY-540); c = mix(c, np.clip(c*.55+np.array([.35, .5, .5]), 0, 1), cy*st(rnd(60, 3, -52, 4), .45, .6)*.55); c = p.inked(c, (9, 5.5, 3), noc=1); l, d = pen(); fuse(d, p.P["fuse"], 54); c = over(c, l); save(speed(c, (960, 520), 14, 560, 8, (4, 18), .8, asp=1), "06")
def f07():
    p = Pic("07"); c = p.painted(.17, tone=(.28, .60), sh=("#B08AD0", "#6A3F98"), hatch=.30, cellk=1.25); g = np.clip(YY/800, 0, 1); bg = np.where((g < .5)[..., None], mix(np.broadcast_to(hexf("#5A2A8E"), (H, W, 3)), hexf("#D9466E"), st(g, 0, .5)), mix(np.broadcast_to(hexf("#D9466E"), (H, W, 3)), hexf("#FFB04A"), st(g, .5, 1))); q = rnd(46, 5, -32, 7)*.6+rnd(18, 6, -32, 8)*.4; bg = bg*(.80+.40*q)[..., None]; c = mix(c, bg, fblur(p.sky.astype(np.float32), .8))
    w = np.clip(edge_white(c, p, 6), 0, 1); c = mix(c, hexf("#FFE9B8"), w*(1-p.hero)*.95); c = p.inked(c, (9, 5.5, 3)); l, d = pen(); r = random.Random(5); F, D = pen(); fuse(D, p.P["fuse"], 44); c = over(c, F)
    for _ in range(60): x, y = r.uniform(0, W), r.uniform(-40, H); z = r.uniform(3, 11)*(1.6 if r.random() < .1 else 1); d.polygon([((x+a*z)*2, (y+b*z)*2) for a, b in ((0, -1.5), (.8, 0), (0, 1.3), (-.8, 0))], fill=r.choice(("#FFD25A", "#FF9A3A", "#FFF0B8")))
    save(over(c, l, mask=np.clip(1-p.hero*.75, 0, 1)), "07")

# ---- sticker
def sticker(n, sky, hz, vp=None, seed=2, clouds=0, ev=0, w=(12, 5, 0), white=10, haze=1.1, tint=None, lines=40, r0=420, k=.55, asp=.75):
    p = Pic(n, .6); c = grade3(p.C, ev); c = c if tint is None else mix(c, sat(np.clip(c*np.array(tint, np.float32), 0, 1), 1.25), (p.hero < .5) & ~p.sky); c = paintsky(p, c, *sky, hz, clouds, seed=seed); p.t, p.em = p.light(); f = fblur(p.sky.astype(np.float32), 26)*(1-p.hero)*(~p.sky); c = mix(c, hexf(sky[2]), np.clip(f*haze, 0, .7))
    if vp: c = speed(c, vp, lines, r0, seed, (3, 14), k, mask=1-p.hero, asp=asp)
    o, q, cr, far = p.edges(); L = p.line(o, w[0], 0, .2); hb = p.hero > .5; out = edge_white(c, p, white+w[0]*.5)*(1-p.hero); c = mix(c, np.ones(3, np.float32), out); c = mix(c, np.array(INK, np.float32)/255, np.maximum(L, p.line(q | far, w[1], 1, .2)*.85)); return p, c
def shine(c, x, y, r, a=0): l, d = pen(); d.ellipse([v*2 for v in (x-r, y-r*.55, x+r, y+r*.55)], fill="#FFFFFF"); d.ellipse([v*2 for v in (x+r*1.35, y+r*.55, x+r*1.75, y+r*.85)], fill="#FFFFFF"); l = l.rotate(a, Image.BICUBIC, center=(x*2, y*2)); return over(c, l, .92)
def f08():
    p, c = sticker("08", ("#2C8BF0", "#6FC4FA", "#E4F8FF"), 560, (700, 480), ev=.10, haze=.5, tint=(1.12, 1.10, .62)); l, d = pen(); fuse(d, p.P["fuse"], 60); save(over(c, l), "08")
def f09():
    p, c = sticker("09", ("#2C8BF0", "#6FC4FA", "#E4F8FF"), 520, ev=.10, haze=.5, tint=(1.12, 1.10, .62)); l, d = pen(); fuse(d, p.P["fuse"], 60); save(over(c, l), "09")
def flakes(c, n, seed, mask=None):
    l, d = pen(); r = random.Random(seed)
    for _ in range(n): x, y, z = r.uniform(0, W), r.uniform(0, H), r.choice((3, 4, 5, 7, 11, 16)); d.ellipse([v*2 for v in (x-z, y-z, x+z, y+z)], fill=(255, 255, 255, 255 if z < 9 else 205))
    return over(c, l, 1, mask)
ICE = ("#2F7DEB", "#7CC3FA", "#EAF7FF")
def f10():
    p, c = sticker("10", ICE, 620, (700, 420), k=.8); save(flakes(c, 60, 4, np.clip(1-p.hero*.8, 0, 1)), "10")
def f11():
    p, c = sticker("11", ICE, 480, (960, 560), k=.8, r0=520); l, d = pen(); fuse(d, p.P["fuse"], 62); save(flakes(over(c, l), 50, 7, np.clip(1-p.hero*.8, 0, 1)), "11")

# ---- glossy
def gloss(n, hz, vp, seed=3): p = Pic(n, 0); p.t, p.em = p.light(); c = grade3(p.C, .05, .28, 1.2, .3); c = paintsky(p, c, "#0B4FD8", "#2E8BF7", "#BFE6FF", hz, 0); far = (p.Z > 28) & ~p.sky; c = mix(c, hexf("#BFE0FB"), fblur((far & (p.hero < 1)).astype(np.float32), 2)*.35); c = speed(c, vp, 44, 560, seed, (3, 15), .9, mask=p.sky.astype(np.float32), asp=.8, arc=(180, 360)); o, q, cr, f = p.edges(); return p, mix(c, np.array((14, 18, 44), np.float32)/255, p.line(o, 3.2, 0, .2)*.75)
def mirror():
    global W, H
    import ink3; ink3.W = ink3.H = 1080; ink3.YY, ink3.XX = np.mgrid[0:1080, 0:1080].astype(np.float32); p = Pic("12a", 0); c = grade3(p.C, .1, .28, 1.2, .2); c = paintsky(p, c, "#0B4FD8", "#2E8BF7", "#BFE6FF", 560, 0); c = c*(1-.55*st(np.hypot(ink3.XX-540, ink3.YY-540)/540, .72, 1.0))[..., None]; im = Image.fromarray((np.clip(c, 0, 1)*255).astype(np.uint8)); l = Image.new("RGBA", (2160, 2160), (0, 0, 0, 0)); d = ImageDraw.Draw(l); fuse(d, p.P["fuse"], 50); l = l.resize((1080, 1080), Image.LANCZOS); im.paste(l, (0, 0), l); im.save(os.path.join(os.environ["R6_WORK"], "mirror.png"))
def f12(): p, c = gloss("12", 600, (900, 430)); save(flakes(c, 26, 4, np.clip(1-p.hero, 0, 1)), "12", vig=.15)
def f13():
    p, c = gloss("13", 600, (820, 430)); l, d = pen(); fuse(d, p.P["fuse"], 52, w=4); save(flakes(over(c, l), 30, 9, np.clip(1-p.hero, 0, 1)), "13", vig=.15)

# ---- dummies
def mist(n, seed=2):
    p = Pic(n, 0); c = grade3(p.C, .1, .16, 1.05, 0); q = rnd(210, seed, 12, 1.8)*.5+rnd(90, seed+1, -20, 2.4)*.3+rnd(38, seed+2, 24, 3)*.2; g = mix(np.broadcast_to(hexf("#FFFFFF"), (H, W, 3)), hexf("#8E9BE6"), st(YY/H, .30, 1.25)*st(q, .30, .72)); g = mix(g, hexf("#DAD6F4"), st(1-YY/H, .35, 1.2)*.75); sh = np.clip((p.C @ LW)/np.maximum((p.A @ LW)*1.0, .05), 0, 2); ref = np.median(sh[(p.hero < .5) & ~p.sky]); s = np.clip(sh/ref, 0, 1); s = fblur(np.where(p.sky, 1, s), 1.5); return p, c, g, s
def f14():
    p, c, g, s = mist("14"); red = np.isin(p.act, p.act[(p.A[..., 0] > .5) & (p.A[..., 1] < .06)]) & (p.A[..., 0] > .4) & (p.A[..., 1] < .1); bg = g*(.45+.55*s)[..., None]; c = mix(bg, c, p.hero); c = mix(c, hexf("#EE1B1B"), red*.72); o, q, cr, f = p.edges(); c = mix(c, hexf("#7A0A10"), p.line((o | q) & (fblur(red.astype(np.float32), 2) > .2), 3, 0, .2)*.8); c = mix(c, hexf("#2A2B38"), p.line(o & ~(fblur(red.astype(np.float32), 2) > .2), 2.4, 0, .1)*.6); l, d = pen(); fuse(d, p.P["fuse"], 26, w=3); save(over(c, l), "14", vig=.05)
def f15():
    p, c, g, s = mist("15", 9); red = (p.A[..., 0] > .4) & (p.A[..., 1] < .1) & (p.hero > 0); bg = g*(.45+.55*s)[..., None]; h = p.P["hit"]; bg = speed(bg, h[:2], 44, 240, 4, (4, 22), .5, "#6E7BD6"); l, d = pen(); burst(d, h[0], h[1], 340, 12, 4, ("#FFFFFF", "#FFE27A", "#FFFFFF"), .5, .2, 6, (1, .62, .3)); bg = over(bg, l); c = mix(bg, c, p.hero); c = mix(c, hexf("#EE1B1B"), red*.72); o, q, cr, f = p.edges(); c = mix(c, hexf("#2A2B38"), p.line(o, 3, 0, .1)*.7); l, d = pen(); chips(d, h[0], h[1], 230, 620, 26, 3, ("#B9BAC4", "#8E909C", "#DCDDE6"), (8, 26), w=3); save(over(c, l), "15", vig=.05)

if __name__ == "__main__":
    for n in [a for a in sys.argv[2:] if a[:2] != "--"]:
        try: globals()["f"+n]() if n != "mirror" else mirror()
        except Exception as e: import traceback; print("!!", n, traceback.format_exc()[-700:])
