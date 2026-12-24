"""Finishes the fourth set. python finish4.py OUT_DIR 01 02 ... [--quick]   Same drawn look as finish3.py; every picture gets its own background."""
import finish3 as F3; from finish3 import *
F3.NAMES.clear(); F3.NAMES.update({"01": "01-face-off", "02": "02-nope", "03": "03-slam-zone", "04": "04-do-not-sneeze", "05": "05-that-one", "06": "06-plunger-to-crown", "07": "07-bomb-bash", "08": "08-off-the-wall", "09": "09-limbo", "10": "10-right-behind-me"})
F3.SQ.clear(); F3.SQ.update({"02": 720, "03": 520, "06": 420, "08": 420, "09": 330, "10": 380})
def ramp(*cols, a=0, b=H, x=None): t = np.clip(((YY if x is None else x)-a)/(b-a), 0, 1)*(len(cols)-1); C = np.stack([hexf(c) for c in cols]); i = np.clip(t.astype(int), 0, len(cols)-2); f = (t-i)[..., None]; return C[i]*(1-f)+C[i+1]*f
def sunburst(bg, at, n, col, k=.5, seed=1, soft=.06, r0=0):
    """Hand-cut rays: uneven wedges that start a little way out."""
    r = random.Random(seed); an = np.arctan2(YY-at[1], XX-at[0])/(2*math.pi)*n; w = np.array([r.uniform(-.13, .13) for _ in range(n+1)], np.float32); q = an % 1; i = np.floor(an).astype(int) % n; m = st(.25+w[i]*.6-np.abs(q-.5), -soft, soft); d = np.hypot(XX-at[0], YY-at[1]); return mix(bg, hexf(col), m*k*st(d, r0, r0+240))
def halo(c, at, R, col, k, mask=None):
    """A soft glow. Dark ink and pupils keep most of their black."""
    d = np.hypot(XX-at[0], YY-at[1])/R; return mix(c, hexf(col), np.exp(-d*d*2.2)*k*(.18+.82*st(c @ LW, .10, .42))*(1 if mask is None else mask))
def ground(p, bg, lo=.62):
    """Keep the render's cast shadows on a repainted floor."""
    f = (~p.sky) & (p.hero < .5); s = fblur(np.where(f, st(p.t, .30, .62), 1).astype(np.float32), 2.0); return bg*(lo+(1-lo)*s)[..., None]
def brush(bg, k=.10, ang=-32, seed=5): q = rnd(46, seed, ang, 7)*.6+rnd(18, seed+1, ang, 8)*.4; return bg*(1-k+2*k*q)[..., None]
def base(n, wob=1.6, **k): p = Pic(n, wob); return p, p.painted(**k)
def comp(p, c, bg, edge=0, col="#FFFFFF"):
    c = mix(bg, c, fblur(p.hero, .6))
    if edge: c = mix(c, hexf(col), edge_white(c, p, edge)*(1-p.hero))
    return c
def star4(d, x, y, r, col="#FFFFFF", ink=INK, w=4):
    for g, c in ((w, ink), (0, col)): R_ = r+g*2.4; q = r*.20+g*.9; d.polygon([((x+a)*2, (y+b)*2) for a, b in ((0, -R_), (q, -q), (R_, 0), (q, q), (0, R_), (-q, q), (-R_, 0), (-q, -q))], fill=c)
def swoosh(c, P, w0, w1, col="#FFFFFF", k=.9, mask=None, seed=3, n=6):
    """A tapering motion trail along screen points, split into brush strands."""
    l = layer(); d = ImageDraw.Draw(l); r = random.Random(seed); Q = np.array(P, np.float32); t = np.linspace(0, 1, 60); m = len(Q)-1
    B = sum(np.outer(math.comb(m, i)*t**i*(1-t)**(m-i), Q[i]) for i in range(m+1)); T_ = np.gradient(B, axis=0); T_ /= np.linalg.norm(T_, axis=1, keepdims=True); N_ = np.stack([-T_[:, 1], T_[:, 0]], 1); W_ = w0+(w1-w0)*t
    for j in range(n): u = (j+.5)/n*2-1; a0 = int(r.uniform(0, 16)); h = W_/n*r.uniform(.45, 1.05)*np.sin(np.clip((t-t[a0])/(1-t[a0]), 0, 1)*math.pi*.5)**.7; M = B+N_*(W_*u)[:, None]; X = np.concatenate([(M+N_*h[:, None])[a0:], (M-N_*h[:, None])[a0:][::-1]]); d.polygon([(float(x)*2, float(y)*2) for x, y in X], fill=col)
    return over(c, l, k, mask)

def f01():
    p, c = base("01"); s = p.P["fuse"]; mid = np.interp(YY, (0, 110, 175, 300, 370, 520, 1080), (1075, 985, 1050, 930, 985, 900, 860)).astype(np.float32); L = st(mid-XX, -2, 2); bg = mix(ramp("#0A56D6", "#1E93FF", "#6CCBFF"), ramp("#E8470C", "#FF7A1F", "#FFB347"), L); bg = brush(bg, .07, -52); bg = speed(bg, (960, 430), 80, 330, 4, (4, 24), .55, asp=.9); bg = mix(bg, np.ones(3, np.float32), 1-st(np.abs(XX-mid), 12, 16))
    c = p.inked(comp(p, c, bg, 9)); l, d = pen(); fuse(d, s, 74); c = halo(c, s, 330, "#FFE9A0", .55, 1-p.hero*.72); save(speed(over(c, l), (960, 430), 12, 760, 9, (4, 18), .7), "01")
def f02():
    p, c = base("02"); h = p.P["hit"]; bg = ramp("#FFB20F", "#FFC93A", "#FFE68A", b=820); bg = np.where((~p.sky)[..., None], ramp("#F7A81A", "#E88F0C", a=560), bg); bg = ground(p, brush(bg, .06, -52), .70); bg = sunburst(bg, h, 26, "#FFF3C4", .55, 3, r0=120); bg = speed(bg, h, 54, 260, 5, (4, 22), .95, asp=.9); l, d = pen()
    for R_, w, col in ((470, 34, "#FFFFFF"), (345, 18, "#FFFFFF")): d.ellipse([v*2 for v in (h[0]-R_*.42, h[1]-R_, h[0]+R_*.42, h[1]+R_)], outline=INK, width=int(w*2+16)); d.ellipse([v*2 for v in (h[0]-R_*.42+4, h[1]-R_+4, h[0]+R_*.42-4, h[1]+R_-4)], outline=col, width=int(w*2))
    burst(d, h[0], h[1], 250, 12, 4, ("#FFFFFF", "#FFF3B8", "#FFFFFF"), .5, .2, 8, (1, .66, .3)); bg = over(bg, l); c = p.inked(comp(p, c, bg)); l, d = pen(); [sparks(d, h[0], h[1], 190, 360, 7, 7+k, "#FFFFFF", 24, A_) for k, A_ in enumerate(((-112, -68), (62, 100)))]; save(speed(over(c, l), h, 16, 700, 9, (5, 24), .85), "02")
def f03():
    p, c = base("03", tone=(.26, .56), hatch=.18); v = p.P["fuse_c"]; at = (v[0]-150, v[1]-120); c = np.where((p.hero < .5)[..., None], brush(c, .05, -52), c); c = speed(c, at, 60, 470, 5, (4, 20), .62, mask=1-p.hero, asp=1); c = mix(c, hexf("#FFFFFF"), edge_white(c, p, 5)*(1-p.hero)); c = p.inked(c, (11, 6, 3.2)); l, d = pen(); fuse(d, p.P["fuse"], 40)
    save(speed(over(c, l), at, 16, 760, 9, (5, 24), .75, asp=1), "03", vig=.16)
def f04():
    p, c = base("04"); s = p.P["fuse"]; bg = brush(ramp("#3A129E", "#6A2BE0", "#9B5BFF"), .07); bg = sunburst(bg, s, 22, "#B98CFF", .42, 4, r0=260); bg = speed(bg, s, 46, 620, 6, (4, 20), .75, asp=.8); c = halo(c, s, 420, "#FFB53A", .42, p.hero); c = p.inked(comp(p, c, bg, 8), (13, 8, 4)); l, d = pen(); fuse(d, s, 96, w=9)
    for x, y, r, a in ((560, 250, 30, -28), (470, 420, 22, -50), (1395, 270, 26, 30), (1470, 450, 20, 55)): drop(d, x, y, r, a, 7)
    save(halo(over(c, l), s, 300, "#FFF1B0", .35, 1-p.hero*.85), "04")
def f05():
    p, c = base("05"); s = p.P["star"]; dull = (p.act >= 1) & (p.act <= 6); g = (c @ LW)[..., None]; c = np.where(dull[..., None], g*np.array([.62, .50, .60], np.float32)+np.array([.10, .05, .10], np.float32), c); c = np.where(((p.hero < .5) & ~p.sky)[..., None], hexf("#A8322F"), c)
    bg = brush(ramp("#F2453D", "#FF6B4A", "#FF9A63"), .06); bg = sunburst(bg, s, 24, "#FFC68A", .60, 6, r0=60); bg = halo(bg, s, 620, "#FFF2C2", .85); hero = (p.act >= 7).astype(np.float32); c = mix(bg, c, fblur(((p.hero > .5) | ~p.sky).astype(np.float32), .6)); c = halo(c, s, 640, "#FFE2A0", .45, 1-hero); c = p.inked(c, (11, 6, 3.2)); e = fblur(hero, 9); c = mix(c, np.ones(3, np.float32), np.clip((e-.10)/.05, 0, 1)*(1-fblur(hero, 3.6) > .62)*(1-hero)); l, d = pen()
    for x, y, r in ((520, 190, 54), (1420, 250, 66), (600, 640, 34), (1370, 640, 40), (1180, 90, 30)): star4(d, x, y, r)
    save(speed(over(c, l), s, 14, 760, 9, (4, 16), .6), "05")
def f06():
    p, c = base("06"); b = p.P["burst"]; mid = 878+(YY-540)*-.20; cut = (p.act > 0) & (p.act < 3) & (XX > mid); p.I[cut] = 0; p.act = p.I//64; p.hero = np.where(cut, 0, p.hero); p.t = np.where(cut, 1, p.t); L = st(mid-XX, -1.5, 1.5); fl = (~p.sky).astype(np.float32); lb = mix(ramp("#7D8596", "#A9B0BD", b=700), hexf("#6A7180"), fl); r = speed(lb, (700, -2600), 130, 2300, 3, (2, 5), .45, "#DDE6F2", r1=900, asp=1); rb = mix(ramp("#B3126F", "#F0317F", "#FF8A3C", b=760), ramp("#8E1470", "#6E0F66", a=600), fl); rb = sunburst(rb, b, 24, "#FFD34A", .72, 5, r0=80); rb = halo(rb, b, 640, "#FFF0A8", .75); bg = ground(p, brush(mix(rb, r, L), .05)); c = comp(p, c, bg)
    g = (c @ LW)[..., None]; k_ = np.where(p.act == 2, .78, .16)[..., None]; c = mix(c, np.clip((g*(1-k_)+c*k_)*np.where(p.act == 2, 1.12, .92)[..., None], 0, 1), L*p.hero*(p.act < 3)); c = p.inked(c); w = np.where(fblur((p.act == 3).astype(np.float32), 2.5) > .12, 99, np.abs(XX-mid)); c = mix(c, np.array(INK, np.float32)/255, 1-st(w, 21, 24)); c = mix(c, np.ones(3, np.float32), 1-st(w, 13, 16)); l, d = pen(); q = random.Random(4)
    for _ in range(26): x, y = q.uniform(980, W), q.uniform(-10, 900); z = q.uniform(8, 22); d.polygon([((x+a*z)*2, (y+b_*z)*2) for a, b_ in ((0, -1.4), (.8, 0), (0, 1.3), (-.8, 0))], fill=q.choice(("#FFE27A", "#FFFFFF", "#FFC21F")))
    save(over(c, l, mask=1-p.hero), "06")
def f07():
    p, c = base("07"); h = p.P["hit"]; bg = np.where((~p.sky)[..., None], ramp("#E0408F", "#B01F74", a=560), ramp("#FF2F92", "#FF6DB3", "#FFC4E0", b=760)); bg = ground(p, brush(bg, .06, -52)); bg = sunburst(bg, h, 24, "#FFD9EC", .5, 6, r0=200); bg = speed(bg, h, 60, 420, 5, (5, 24), .95, asp=.8); l, d = pen(); burst(d, h[0]+20, h[1]-60, 520, 13, 4, ("#FFC928", "#FFF3B8", "#FFFFFF"), .60, .2, 10, (1, .78, .4)); bg = over(bg, l); c = p.inked(comp(p, c, bg), (12, 7, 3.4)); l, d = pen(); fuse(d, p.P["fuse"], 66)
    for x, y, R_, s in ((430, 250, 54, 3), (1530, 180, 62, 5), (1640, 520, 40, 8)): burst(d, x, y, R_, 5, s, ("#FFD23A", "#FFF3B0", "#FFF3B0"), .48, -.94, 6, (1, .5, .1))
    save(speed(over(c, l), h, 18, 780, 9, (5, 26), .85), "07")
def f08():
    p, c = base("08"); k, m = p.P["kick"], p.P["smash"]; c = paintsky(p, c, "#FFB300", "#FFCB2E", "#FFF1A6", 900, .55, -24, 3); wall = (p.hero < .5) & ~p.sky; c = np.where(wall[..., None], brush(c, .06, -60), c); c = speed(c, k, 60, 330, 5, (4, 22), .85, mask=1-p.hero, asp=.9, arc=(-75, 60)); l, d = pen(); chips(d, m[0], m[1], 40, 260, 16, 3, ("#8E6BF0", "#5A38C0", "#C9B8FF"), (10, 34)); burst(d, k[0], k[1], 170, 10, 4, ("#FFFFFF", "#FFE27A", "#FFFFFF"), .55, .2, 8, (1, .66, .3)); c = over(c, l, mask=1-p.hero)
    c = mix(c, np.ones(3, np.float32), edge_white(c, p, 5)*(1-p.hero)); c = p.inked(c); l, d = pen(); fuse(d, p.P["fuse"], 56); [puff(d, k[0]+x, k[1]+y, r, s) for x, y, r, s in ((-70, 60, 58, 3), (-20, 120, 44, 5))]; save(speed(over(c, l), k, 14, 900, 9, (5, 22), .8, arc=(-60, 45)), "08")
def f09():
    p, c = base("09"); h, k = p.P["ham"], p.P["knee"]; bg = np.where((~p.sky)[..., None], ramp("#14B8AE", "#0B8E8C", a=540), ramp("#0A9FA6", "#2AD0C4", "#C6FFF0", b=700)); ln = (p.hero < .5) & ~p.sky & ((p.A @ LW) > .7); bg = np.where(ln[..., None], 1.0, bg).astype(np.float32); bg = ground(p, brush(bg, .06, -20)); bg = speed(bg, (h[0]+900, h[1]+120), 60, 520, 5, (4, 20), .7, asp=.35); bg = swoosh(bg, [(W+80, h[1]+260), (1500, h[1]-330), (h[0]+60, h[1]-30)], 40, 120, k=.92, seed=4); c = p.inked(comp(p, c, bg, 5)); l, d = pen(); fuse(d, p.P["fuse"], 54)
    [puff(d, k[0]+x, k[1]+y, r, s) for x, y, r, s in ((-40, 130, 56, 3), (-150, 150, 70, 5), (-270, 165, 50, 8))]
    save(speed(over(c, l), (h[0]+900, h[1]+120), 16, 900, 9, (5, 20), .7, asp=.3), "09")
def f10():
    p, c = base("10"); s, hd = p.P["fuse"], p.P["head"]; G_ = p.act == 3; H_ = p.act == 4; hero = (p.act == 1) | (p.act == 2); bg = ramp("#12071F", "#4A0F3F", "#B01E3E", b=980); bg = brush(bg, .10); bg = halo(bg, hd, 760, "#FF3B4E", .80); bg = sunburst(bg, hd, 20, "#FF7A5A", .22, 5, r0=200)
    al = p.A @ LW; white = G_ & (al > .35); n = p.N/np.maximum(np.linalg.norm(p.N, axis=-1, keepdims=True), 1e-4); rim = st(n[..., 2]*.55+n[..., 0]*.6, .35, .75); dk = mix(np.broadcast_to(hexf("#150A22"), (H, W, 3)), hexf("#5A1848"), rim*.8); c = np.where(G_[..., None], dk, c); ring_ = H_ & p.em; c = np.where((H_ & ~p.em)[..., None], c*np.array([.34, .24, .42], np.float32), c); c = np.where(ring_[..., None], hexf("#6DF0FF"), c); d0 = np.hypot(XX-s[0], YY-s[1]); lit = np.exp(-(d0/620)**2); hc = c*(np.array([.62, .52, .78], np.float32)+np.array([.62, .52, .22], np.float32)*lit[..., None]); c = np.where(hero[..., None], np.clip(hc, 0, 1), c)
    c = comp(p, c, bg); c = p.inked(c, (10, 6, 3), glint=.25); far = fblur((G_ | H_).astype(np.float32), 1); w = fblur(white.astype(np.float32), .8); c = mix(c, hexf("#FFF6D8"), w); gl = fblur(white.astype(np.float32), 16)+fblur(ring_.astype(np.float32), 12)*.0; c = np.clip(c+np.array([1, .35, .25], np.float32)*(gl*.55)[..., None]*(1-hero)[..., None], 0, 1); gl = fblur(ring_.astype(np.float32), 14); c = np.clip(c+np.array([.1, .75, .9], np.float32)*(gl*.9)[..., None]*(1-hero)[..., None], 0, 1)
    c = mix(c, hexf("#FFD98A"), edge_white(c, p, 5, hero.astype(np.float32))*(~hero)*.95*np.clip(lit*1.4, .25, 1)); c = halo(c, s, 420, "#FFB53A", .50, 1-hero*.60); l, d = pen(); fuse(d, s, 80); save(over(c, l), "10", vig=.22)

if __name__ == "__main__":
    for n in [a for a in sys.argv[2:] if a[:2] != "--"]:
        try: globals()["f"+n]()
        except Exception as e: import traceback; print("!!", n, traceback.format_exc()[-900:])
