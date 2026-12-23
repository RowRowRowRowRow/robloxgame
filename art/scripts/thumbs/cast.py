"""The everyday cast: our own blocky players for the ads (nothing from the Roblox catalogue). A look = hairstyle + outfit."""
from thumblib import *
LOOKS = dict(                                       # hair colour, highlight, outfit, legs, extra
    swept=dict(hair="#6E3B1E", hi="#8F5228", top="hoodie", legs="#2B3768"),
    spiky=dict(hair="#20222E", hi="#2E3348", top="tee", legs="#3A3F52"),
    puffs=dict(hair="#2A1712", hi="#3A2119", top="hoodie", legs="#E9E2D4"),
    tail=dict(hair="#E0559A", hi="#F27DB6", top="tee", legs="#2B2F55"),
    curly=dict(hair="#C9762B", hi="#DE9242", top="hoodie", legs="#34406E"),
    beanie=dict(hair="#E8C15A", hi="#F3D67C", top="hoodie", legs="#4A3B66"))

def tube(P, w, t, up, n=10, tip=True):              # chunky tapered lock, or an even cord with tip=False
    P = [V(p) for p in P]; Q = []
    for i in range(len(P)-1):
        a, b, c, d = P[max(i-1, 0)], P[i], P[i+1], P[min(i+2, len(P)-1)]
        for k in range(7): u = k/7; Q.append(.5*(2*b+(c-a)*u+(2*a-5*b+4*c-d)*u*u+(3*b-a-3*c+d)*u**3))
    Q.append(P[-1]); bm = bmesh.new(); prev = None; m = len(Q)-1
    for i, q in enumerate(Q):
        f = i/m; k = (.72+.28*sin(min(f/.35, 1)*pi/2))*((1-max(0, (f-.4)/.6)**1.9)**.8 if tip else 1) if f < 1 else (.02 if tip else 1); d = (Q[min(i+1, m)]-Q[max(i-1, 0)]).normalized(); o = V(up)-d*V(up).dot(d)
        if o.length < 1e-3: o = V((.3, .9, .2))-d*V((.3, .9, .2)).dot(d)
        o.normalize(); x = d.cross(o); ring = [bm.verts.new(q+x*(w*k*cos(2*pi*j/n))+o*(t*k*(sin(2*pi*j/n) if sin(2*pi*j/n) > 0 else .5*sin(2*pi*j/n)))) for j in range(n)]
        if prev:
            for j in range(n): bm.faces.new((prev[j], prev[(j+1) % n], ring[(j+1) % n], ring[j]))
        else: bm.faces.new(ring[::-1])
        prev = ring
    bm.faces.new(prev); bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); return bm

def ball(r, c, sub=3):
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r); bmesh.ops.translate(bm, vec=V(c), verts=bm.verts); return bm

def scalp(front=.40, side=.02, back=-.3, k=1.0):    # cap of hair, cut high over the face
    bm = lathe([(.625*k, -.3), (.64*k, -.1), (.65*k, .2), (.645*k, .42), (.60*k, .58), (.48*k, .68), (.25*k, .73), (.02, .74)], 48)
    for v in bm.verts:
        lo = front if v.co.y > .22 else side if v.co.y > -.12 else back
        if math.hypot(v.co.x, v.co.y) > .5 and v.co.z < lo: v.co.z = lo
    return bm

SIDE = [((.52, .10, .50), (.68, .14, .34), (.70, .18, .10), (.66, .24, -.10), (.68, .30, -.16)), ((-.52, .10, .50), (-.68, .14, .34), (-.71, .18, .12), (-.67, .24, -.06), (-.70, .30, -.12)), ((.50, -.12, .50), (.70, -.14, .28), (.70, -.12, -.02), (.66, -.08, -.26), (.74, -.04, -.34)), ((-.50, -.12, .50), (-.71, -.14, .28), (-.71, -.12, -.02), (-.67, -.08, -.24), (-.76, -.04, -.32))]
BACK = [((-.40, -.30, .52), (-.50, -.54, .30), (-.46, -.60, -.02), (-.40, -.58, -.34), (-.44, -.66, -.44)), ((0, -.38, .56), (.02, -.68, .30), (.02, -.70, -.04), (0, -.64, -.38), (.04, -.74, -.48)), ((.40, -.30, .52), (.50, -.54, .30), (.46, -.60, -.02), (.40, -.58, -.34), (.46, -.66, -.44))]

def hair(style, tc):
    """-> [(bmesh, 'hair' | 'hi' | 'tie' | 'knit')] around the head's centre."""
    out = [(scalp(), "hair")]; rnd = random.Random(11); lock = lambda P, w=.20, t=.13, m="hair", up=None: out.append((tube(P, w, t, up or sum((V(p) for p in P), V())/len(P)-V((0, 0, .1))), m))
    if style == "swept":
        L = [((-.34, .30, .62), (-.30, .60, .58), (-.12, .74, .46), (.12, .76, .40), (.22, .78, .44)), ((-.10, .30, .66), (-.02, .62, .62), (.18, .75, .50), (.40, .70, .42), (.50, .68, .47)), ((-.48, .16, .56), (-.52, .46, .54), (-.42, .62, .42), (-.26, .70, .33), (-.17, .73, .34)), ((.16, .28, .64), (.30, .54, .60), (.48, .58, .46), (.62, .44, .34), (.72, .38, .38)),
             ((-.30, .20, .62), (-.22, .42, .88), (.02, .52, 1.02), (.28, .50, 1.00), (.42, .46, .92)), ((-.05, .10, .66), (.06, .22, .96), (.30, .26, 1.08), (.54, .22, 1.02), (.64, .20, .92)), ((-.36, -.02, .62), (-.36, .10, .92), (-.18, .16, 1.10), (.06, .14, 1.16), (.20, .12, 1.10)), ((.14, -.16, .62), (.30, -.12, .88), (.52, -.12, .92), (.74, -.10, .80), (.82, -.08, .70)), ((-.20, -.26, .60), (-.16, -.30, .86), (.04, -.34, .98), (.30, -.36, .92), (.42, -.36, .82))]
        for i, P in enumerate(L):
            q = 4 <= i <= 8; P = [(x, y, z if z < .66 or not q else .66+(z-.66)*.52) for x, y, z in P]; lock(P, .25 if q else .20, .20 if q else .13, "hi" if i in (1, 4, 7) else "hair", (0, .75, .65) if i < 4 else None)
        for P in SIDE+BACK: lock(P)
    elif style == "spiky":
        for lat, n, ln in ((82, 1, .55), (58, 7, .58), (32, 10, .50)):
            for i in range(n):
                a = 2*pi*(i+(.5 if n == 10 else .15))/n; e = radians(lat); d = V((cos(e)*cos(a), cos(e)*sin(a), sin(e))); b = V((d.x*.60, d.y*.60, .12+d.z*.52)); front = d.y > .45 and lat < 40
                if front: b.z = .50; d = V((d.x*.7, .75, .42))
                g = (d+V((.10, -.05 if not front else 0, .45))).normalized(); l = ln*(.85+.3*rnd.random()); lock([b-d*.12, b+g*l*.35, b+g*l*.75+V((.03, 0, .02)), b+g*l], .23, .20, "hi" if (i+n) % 3 == 0 else "hair", d)
        for P in SIDE[:2]: lock([V(p)*1.0 if k < 3 else V(p)+V((0, 0, .08)) for k, p in enumerate(P)], .15, .10)
        for P in BACK: lock(P, .22, .12)
    elif style == "puffs":
        for sx in (-1, 1):
            c = V((sx*.60, -.08, .70)); out.append((ball(.36, c), "hair"))
            for i in range(44):
                z = 1-2*(i+.5)/44; a = i*2.39996; r = math.sqrt(1-z*z); out.append((ball(.125, c+V((r*cos(a), r*sin(a), z))*.33, 2), "hi" if i % 5 == 0 else "hair"))
            out.append((tube([V((sx*.44, -.06, .52))+V((cos(a), sin(a), 0))*.17+V((sx*.04*cos(a), 0, -sx*.10*cos(a))) for a in [2*pi*k/12 for k in range(13)]], .06, .06, (0, 0, 1), tip=False), "tie"))
        for i in range(9): x = -.44+.11*i; lock([(x, .36, .64), (x*1.05, .58, .54), (x*1.08, .64, .42)], .09, .07, "hair", (0, .8, .5))
    elif style == "tail":
        for sx in (-1, 1):
            lock([(sx*.02, .30, .68), (sx*.16, .62, .60), (sx*.38, .70, .44), (sx*.56, .56, .22), (sx*.64, .44, .02)], .19, .12, "hair" if sx < 0 else "hi", (0, .8, .5)); lock([(sx*.10, .22, .68), (sx*.38, .46, .62), (sx*.62, .40, .38), (sx*.72, .26, .05), (sx*.70, .22, -.30), (sx*.66, .26, -.46)], .18, .12)
        for P in SIDE[2:]: lock(P, .20, .12)
        out.append((ball(.20, (0, -.52, .66)), "tie"))
        for i, (x, w) in enumerate(((0, .30), (-.20, .24), (.20, .24), (.06, .22))): lock([(x*.3, -.50, .70), (x*.8, -.86, .98), (x*1.3, -1.22, .80), (x*1.7+.05, -1.38, .28), (x*1.6+.12, -1.30, -.26), (x*1.2+.22, -1.42, -.62)], w, .20, "hi" if i == 1 else "hair", (0, -1, .4))
        for P in BACK: lock(P[:4], .22, .10)
    elif style == "curly":
        for i in range(150):
            z = 1-1.55*(i+.5)/150; a = i*2.39996; r = math.sqrt(max(0, 1-z*z)); d = V((r*cos(a), r*sin(a), z)); c = V((d.x*.66, d.y*.66, .24+d.z*.62))
            if c.y > .24 and c.z < .52 or abs(c.x) < .45 and c.y > .2 and c.z < .54: continue
            if c.y > -.1 and c.z < -.12: continue
            out.append((ball(.165+.05*rnd.random(), c+V([rnd.uniform(-.03, .03) for _ in range(3)]), 2), "hi" if rnd.random() < .22 else "hair"))
    elif style == "beanie":
        for x in (-.40, -.24, -.08, .10, .28, .43): lock([(x, .40, .56), (x*1.05+.03, .63, .44), (x*1.1+.09, .70, .27), (x*1.1+.13, .69, .20)], .125, .09, "hi" if x in (-.24, .28) else "hair", (0, .9, .3))
        for P in SIDE: lock([V(p)-V((0, 0, .06)) for p in P], .17, .11)
        for P in BACK: lock(P, .22, .11)
        bm = lathe([(.70, .34), (.73, .50), (.72, .70), (.64, .90), (.46, 1.05), (.22, 1.12), (.02, 1.13)], 60)
        for v in bm.verts:
            a = math.atan2(v.co.y, v.co.x); r = math.hypot(v.co.x, v.co.y)
            if r > .1: k = 1+.022*cos(a*20); v.co.x *= k; v.co.y *= k
        out.append((bm, "knit")); bm = lathe([(.70, .36), (.76, .37), (.785, .44), (.785, .58), (.76, .65), (.70, .66)], 60)
        for v in bm.verts:
            a = math.atan2(v.co.y, v.co.x); k = 1+.018*cos(a*20); v.co.x *= k; v.co.y *= k
        out.append((bm, "fold")); c = V((0, 0, 1.26))
        for i in range(30): z = 1-2*(i+.5)/30; a = i*2.39996; r = math.sqrt(1-z*z); out.append((ball(.10, c+V((r*cos(a), r*sin(a), z))*.15, 2), "fold"))
    return out

def dress(s, skin_col, face, look):
    K = LOOKS[look]; H = s.hero; tc = s.color; orange = s.team == "orange"; f = lambda c, r=.62, co=.08, e=0, n="cl": flat(n, c, 0, r, co, emit=e, hero=H)
    top, trim, wh, leg, ink, hand, shoe = f(tc), f("#D9480F" if orange else "#1184D0"), f(WHITE, .4, .3), f(K["legs"], .7, 0), f("#171C33", .5, .2), f(skin_col, .42, .15), f("#F4F0EA", .4, .3)
    HM = dict(hair=f(K["hair"], .5, .1), hi=f(K["hi"], .5, .1), tie=f(GOLD, .4, .2), knit=f("#27336B" if orange else "#FFC53A", .8, 0), fold=f("#F3EBDD", .8, 0)); C = (0, 0, 4.60)
    def part(j, bm, m, c=(0, 0, 0), angle=60): s.parts.append((j, obj("C_"+j, bm, m, angle=angle), Matrix.Translation(c)))
    part("neck", lathe([(.30, -.6), (.46, -.592), (.535, -.56), (.58, -.50), (.598, -.42), (.6, -.3), (.6, .3), (.598, .42), (.58, .50), (.535, .56), (.46, .592), (.30, .6)]), skin(skin_col, face, H), C)
    by = {}
    for bm, m in hair(look, tc):                    # one mesh per colour keeps the scene light
        me = bpy.data.meshes.new("h"); bm.to_mesh(me); bm.free(); by.setdefault(m, bmesh.new()).from_mesh(me); bpy.data.meshes.remove(me)
    for m, bm in by.items(): part("neck", bm, HM[m], C, 180)
    part("waist", rbox((1.96, 1.0, 1.62), .16), top, (0, 0, 3.22)); part("hip", rbox((1.94, .985, .74), .12), leg, (0, 0, 2.10)); rot = lambda bm: (bmesh.ops.rotate(bm, matrix=Matrix.Rotation(radians(-90), 3, "X"), verts=bm.verts), bm)[1]
    def badge(x, z, k):                             # a little bomb
        part("waist", rot(lathe([(.02, 0), (.21*k, 0), (.23*k, .02), (.21*k, .06), (.02, .06)], 28)), ink, (x, .49, z))
        for dz, w in ((.07, .30), (-.06, .32)): part("waist", rbox((w*k, .04, .065*k), .018), f(GOLD, .4, 0, .4, "badge"), (x, .56, z+dz*k))
        part("waist", tube([(x, .53, z+.20*k), (x-.02*k, .53, z+.30*k), (x-.10*k, .53, z+.34*k)], .028*k, .028*k, (0, 1, 0), 8, False), wh, angle=180)
    if K["top"] == "hoodie":
        part("waist", rbox((1.99, 1.03, .22), .07), trim, (0, 0, 2.52)); part("waist", rbox((1.16, .12, .50), .05), trim, (0, .50, 2.88)); badge(-.58, 3.42, 1)
        part("waist", tube([(-.62, .30, 4.02), (-.72, -.10, 4.12), (-.45, -.55, 4.06), (0, -.68, 4.0), (.45, -.55, 4.06), (.72, -.10, 4.12), (.62, .30, 4.02)], .20, .20, (0, 0, 1), tip=False), top, angle=180); part("waist", tube([(-.62, .30, 4.0), (-.34, .54, 3.90), (0, .60, 3.82), (.34, .54, 3.90), (.62, .30, 4.0)], .11, .11, (0, 0, 1), tip=False), trim, angle=180)
        hoodback = ball(.46, (0, 0, 0)); bmesh.ops.scale(hoodback, vec=V((1.25, .55, .85)), verts=hoodback.verts); part("waist", hoodback, trim, (0, -.55, 3.72), 180)
        for q in (-1, 1): part("waist", tube([(q*.24, .60, 3.84), (q*.27, .60, 3.62), (q*.25, .57, 3.40)], .035, .035, (0, 1, 0), 8, False), wh, angle=180)
    else:                                           # sports tee: white sleeves and hem, big badge
        part("waist", rbox((1.98, 1.02, .14), .05), wh, (0, 0, 2.47)); part("waist", rbox((1.985, 1.025, .20), .05), trim, (0, 0, 2.72)); badge(0, 3.36, 1.75); part("waist", tube([(.44*cos(a), .44*sin(a), 4.03) for a in [2*pi*k/16 for k in range(17)]], .10, .10, (0, 0, 1), tip=False), wh, angle=180)
    for q, n in ((-1, "L"), (1, "R")):
        if K["top"] == "hoodie":
            part("arm"+n, rbox((.99, .99, 1.32), .18), top, (q*1.5, 0, 3.36)); part("fore"+n, rbox((.98, .98, 1.0), .18), top, (q*1.5, 0, 2.86)); part("fore"+n, rbox((1.01, 1.01, .20), .07), trim, (q*1.5, 0, 2.42)); part("fore"+n, rbox((1.0, 1.0, .10), .03), wh, (q*1.5, 0, 2.70))
        else:
            part("arm"+n, rbox((.99, .99, 1.0), .18), top, (q*1.5, 0, 3.52)); part("arm"+n, rbox((1.02, 1.02, .20), .07), wh, (q*1.5, 0, 3.08)); part("arm"+n, rbox((.92, .92, 1.0), .16), hand, (q*1.5, 0, 3.10)); part("fore"+n, rbox((.92, .92, 1.1), .16), hand, (q*1.5, 0, 2.78)); part("fore"+n, rbox((.98, .98, .20), .07), trim, (q*1.5, 0, 2.48))
        part("hand"+n, rbox((.90, .92, .62), .17), hand, (q*1.5, 0, 2.06)); part("leg"+n, rbox((.98, .96, 1.36), .14), leg, (q*.5, 0, 1.59)); part("shin"+n, rbox((.96, .94, 1.1), .14), leg, (q*.5, 0, .90))
        for j, zc, h in (("shin", .92, 1.0), ("leg", 1.6, 1.2)): part(j+n, rbox((.04, .34, h), .015), wh if K["legs"] != "#E9E2D4" else trim, (q*(.985 if j == "shin" else .995), 0, zc))
        part("foot"+n, rbox((1.04, 1.34, .44), .15), shoe if look != "puffs" else top, (q*.5, .14, .30)); part("foot"+n, rbox((1.08, 1.42, .18), .07), wh, (q*.5, .14, .10)); part("foot"+n, rbox((.56, .10, .10), .03), wh, (q*.5, .62, .50))
