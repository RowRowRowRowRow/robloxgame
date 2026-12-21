"""The other six v2 hammers. Frames: r.head() z from the shaft top, r.shaft() z from the pommel; y is the strike direction."""
from hammer_v2_kit import *

def mix(stops, t):
    t = max(0, min(.9999, t))*(len(stops)-1); i = int(t); return rgb(stops[i]).lerp(rgb(stops[i+1]), t-i)

def facet(bm):
    """Split every edge so each face shades flat, like cut stone or folded paper."""
    bmesh.ops.split_edges(bm, edges=bm.edges[:]); return bm

def crown(R, th, z0, base, tip, points, flare, loc=(0, 0, 0), per=6):
    bm = bmesh.new(); edge_layer(bm); n = points*per; rows = []
    for i in range(n):
        a = 2*pi*i/n; w = abs(((i/per) % 1)-.5)*2; h = base+tip*w**1.25; k = flare*h/(base+tip)
        rows.append([bm.verts.new((q*cos(a), q*sin(a), z)) for q, z in ((R, z0), (R+k, z0+h), (R+k-th, z0+h), (R-th, z0))])
    for i in range(n):
        A, B = rows[i], rows[(i+1) % n]
        for j in range(4): bm.faces.new((A[j], B[j], B[(j+1) % 4], A[(j+1) % 4]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); return xf(bm, loc)

def spiral(R, turns, r0=.1, a0=0, n=30):
    return [((r0+(R-r0)*i/n)*cos(a0+2*pi*turns*i/n), (r0+(R-r0)*i/n)*sin(a0+2*pi*turns*i/n)) for i in range(n+1)]

def core(r, col, rad=.13, z0=.2, z1=5.3, mat="metal", n=16):
    r.add(None, mat, col, lathe(fillet([(0, z0), (rad, z0), (rad, z1), (0, z1)], .02, 1), n))

def ring(z, rad, h=.12, cut=.1):
    return lathe(fillet([(cut, z-h/2), (rad*.86, z-h/2), (rad, z), (rad*.86, z+h/2), (cut, z+h/2)], .03, 1), 22)

# ================================================================ Kiln Crown
def kiln(r):
    r.head(); cz = .84; IRON = ("#1E1A24", "#4A3F50"); PLUM = ("#3A1730", "#7C3357")
    BR = [("#A83A1E", "#F0713A"), ("#B8481F", "#FF8B4A"), ("#8E2B22", "#D9553A"), ("#E0C39A", "#FFF3DA"), ("#5A2147", "#A8457A"), ("#C4531F", "#FFA052")]
    collar(r, IRON)
    r.add(None, "lava", "#FF8A2A", drum(.6, 2.06, .04, 28, "y", (0, 0, cz)))
    for i in range(4):
        y = -.735+i*.49; r.pivot(f"course{i}", (0, y, cz))
        for k in range(10):
            a = k*36+(18 if i % 2 else 0); c = BR[(k*3+i*4+(k*i) % 3) % 6]
            r.add(f"course{i}", "paint", c, sector(.56, .81+.025*((k*7+i*5) % 3-1), .43, a+2.2, a+33.8, "y", (0, y, cz), .045, 3))
    for y in (-1.02, 1.02):
        r.add(None, "metal", IRON, drum(.88, .13, .035, 36, "y", (0, y, cz), inner=.5))
        r.add(None, "metal", GOLD, *[ball(.05, (.8*cos(a), y+.07*(1 if y > 0 else -1), cz+.8*sin(a)), u=8, v=5) for a in [2*pi*j/12 for j in range(12)]])
    r.add(None, "metal", IRON, lathe(fillet([(0, 1.0), (.8, 1.0), (.62, 1.26), (.62, 1.4), (0, 1.4)], .04), 32, "y", (0, 0, cz)))
    for s in SIDES:
        r.add(None, "metal", IRON, plate(fillet([(-1.06, cz+.1), (1.06, cz+.1), (1.06, cz-.1), (-1.06, cz-.1)], .04), .09, s*.86, .025))
        r.add(None, "metal", GOLD, *[drum(.075, .07, .02, 12, "x", (s*.92, y, cz)) for y in (-.98, -.49, 0, .49, .98)])
    strike(r, 1.72, .72, cz, IRON)
    r.add(None, "lava", "#FF8A2A", ball((.47, .1, .47), (0, 1.68, cz), u=28, v=10))
    # Kiln-door grate over the molten face
    r.add(None, "metal", GOLD, torus(.24, .03, (0, 1.77, cz), AX["y"], 28), *[box((.055, .05, .27), (.345*sin(a), 1.755, cz+.345*cos(a)), (0, a, 0), .015) for a in [pi*j/4 for j in range(8)]])
    # Chimney and lifting crown
    r.add(None, "metal", IRON, ring(cz+.84, .5, .16, .1))
    r.add(None, "lava", "#FF8A2A", drum(.24, .56, .03, 18, "z", (0, 0, cz+1.08)))
    for j in range(2):
        for k in range(7): r.add(None, "paint", BR[(k*2+j*3) % 6], sector(.22, .38-.02*j, .185, k*360/7+j*25+2.5, k*360/7+j*25+49, "z", (0, 0, cz+1.0+j*.205), .03, 2))
    r.pivot("crown", (0, 0, cz+1.32))
    r.add("crown", "metal", GOLD, crown(.4, .07, cz+1.3, .16, .3, 8, .13), torus(.41, .045, (0, 0, cz+1.32), major=32), torus(.425, .03, (0, 0, cz+1.44), major=32))
    r.add("crown", "metal", ("#FFC247", "#FFF0B0"), *[ball(.055, (.53*cos(a), .53*sin(a), cz+1.78), u=10, v=7) for a in [2*pi*j/8 for j in range(8)]])
    r.add("crown", "glow", "#FF5C3A", *[ball((.04, .04, .055), (.45*cos(a), .45*sin(a), cz+1.52), u=8, v=6) for a in [2*pi*(j+.5)/8 for j in range(8)]])
    # Bellows
    r.pivot("bellows", (0, -1.08, cz)); p = [(0, -1.08)]
    for j in range(5): p += [(.4, -1.09-j*.1), (.6-.025*j, -1.14-j*.1)]
    r.add("bellows", "leather", lambda q: rgb("#4A1B20").lerp(rgb("#C2553A"), min(1, max(0, (sqrt(q.x**2+(q.z-cz)**2)-.38)/.2))), lathe(p+[(.4, -1.58), (0, -1.58)], 28, "y", (0, 0, cz)))
    r.add("bellows", "metal", GOLD, lathe(fillet([(0, -1.74), (.2, -1.74), (.46, -1.66), (.5, -1.56), (0, -1.56)], .04, 2), 28, "y", (0, 0, cz)))
    r.add("bellows", "team", "#FFFFFF", torus(.33, .03, (0, -1.71, cz), AX["y"], 26))
    r.shaft()
    r.add(None, "lava", "#FF8A2A", drum(.115, 2.6, .01, 12, "z", (0, 0, 4.0)))
    for j in range(3): r.add(None, "metal", IRON, helix(.14, 2.72, 5.28, 1.25, .06, j*2*pi/3, 6, 20, 1.5))
    for j, z in enumerate((3.25, 4.0, 4.75)):
        r.add(None, "metal", GOLD, ring(z-.13, .235, .07), ring(z+.13, .235, .07))
        for k in range(5): r.add(None, "paint", BR[(k+j*2) % 6], sector(.1, .235, .19, k*72+3, k*72+69, "z", (0, 0, z), .025, 2))
    grip(r, ("#4A1A1C", "#A3452F"), ribs=10)
    r.add(None, "metal", IRON, lathe(fillet([(0, -.12), (.17, -.12), (.31, .08), (.31, .24), (.2, .44), (0, .44)], .05, 2), 24))
    r.add(None, "lava", "#FF8A2A", *[ball((.05, .05, .085), (.29*cos(a), .29*sin(a), .15), u=8, v=6) for a in [2*pi*j/6 for j in range(6)]])
    r.add(None, "metal", GOLD, torus(.31, .03, (0, 0, .03), major=26)); r.add(None, "team", "#FFFFFF", torus(.29, .03, (0, 0, .33), major=24))

# ================================================================ Sky Fold
SKY = ["#35E0FF", "#4F8DFF", "#9A6BFF", "#FF66C4", "#FFA98A"]
def blade(L, W, x, s, ang, hinge, k=.09):
    """One folded-paper feather with a raised spine, in the yz plane at x."""
    bm = bmesh.new(); edge_layer(bm); d = Vector((0, cos(ang), sin(ang))); q = Vector((0, -sin(ang), cos(ang))); h = Vector((x*s, *hinge)); X = Vector((s, 0, 0))
    P = lambda u, w, e: bm.verts.new(h+d*u*L+q*w*W+X*e)
    root, tip, a, b, c, e = P(.04, 0, 0), P(1, .1, 0), P(.62, .5, -.01), P(.5, -.42, -.01), P(.9, .34, 0), P(.24, .3, 0)
    for up in (1, -1):
        m = P(.55, .06, k if up > 0 else k-.05); rim = [root, b, tip, c, a, e]
        for i in range(6): bm.faces.new((m, rim[i], rim[(i+1) % 6]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); return facet(bm)

def prism(r):
    r.head(); cz = .86; NAVY = ("#22306E", "#4C6FE0"); W = ("#C9D8FF", "#FFFFFF")
    collar(r, NAVY, trim=("#8FB4FF", "#FFFFFF"))
    T, B, F, K = Vector((0, .1, 1.98)), Vector((0, .1, -.12)), Vector((0, 1.3, cz)), Vector((0, -1.12, cz))
    sweep = lambda p: mix(SKY, .5+atan2(p.z-cz, p.y-.1)/(2*pi)*1.0)
    for a, b in ((T, F), (F, B), (B, K), (K, T)):
        d = (b-a).normalized(); a2, b2 = a+d*.1, b-d*.1
        r.add(None, "crystal", sweep, facet(tube([a2+(b2-a2)*t for t in (0, .06, .5, .94, 1)], lambda t: .06 if t < .01 or t > .99 else .135-.03*(1-abs(2*t-1)), 6, 1.25)))
        for s in SIDES: r.add(None, "glow", "#EAF6FF", tube([a2+d*.12+Vector((s*.135, 0, 0)), (a2+b2)/2+Vector((s*.118, 0, 0)), b2-d*.12+Vector((s*.135, 0, 0))], .016, 4))
    for p, q in ((T, .2), (B, .24), (F, .22), (K, .2)):
        r.add(None, "metal", W, facet(xf(lathe([(0, -1), (.86, -.3), (.86, .3), (0, 1)], 6, "x"), p, (0, 0, 0), (q*1.25, q, q))))
    r.add(None, "crystal", sweep, facet(xf(lathe([(0, 0), (.12, .08), (.07, .3), (0, .42)], 6), T-Vector((0, 0, .02)))))
    r.pivot("gem", (0, .1, cz))
    r.add("gem", "crystal", lambda p: mix(["#3ED6FF", "#7FA0FF", "#F08BFF", "#FFFFFF"], (p.z-cz+.6)/1.1), facet(lathe([(0, -.62), (.27, -.27), (.52, .06), (.52, .13), (.4, .3), (.26, .4), (0, .42)], 8, "z", (0, .1, cz-.02))))
    r.add("gem", "metal", W, torus(.55, .022, (0, .1, cz+.075), major=32, minor=5), torus(.55, .022, (0, .1, cz+.075), (0, 0, 0), 32, 5))
    hinge = (-.62, .5)
    r.add(None, "metal", W, drum(.13, 1.02, .04, 16, "x", (0, *hinge)), box((.2, .5, .16), (0, -.4, .3), (-.7, 0, 0), .04))
    r.add(None, "glow", "#EAF6FF", *[drum(.07, .05, .015, 12, "x", (s*.52, *hinge)) for s in SIDES])
    for i in range(5):
        a = radians(78+i*29); r.pivot(f"blade{i}", (0, *hinge)); L = (1.38, 1.36, 1.3, 1.2, 1.02)[i]; c = [mix(SKY, (i+j)/5.4) for j in (0, 1)]
        d = Vector((0, cos(a), sin(a)))
        for s in SIDES:
            r.add(f"blade{i}", "paper", lambda p, c=c, d=d, L=L: c[0].lerp(c[1], min(1, max(0, (p-Vector((p.x, *hinge))).dot(d)/L)))*1.0+Vector((.08,)*3), blade(L, .72, .3+.03*i, s, a, hinge))
            x = s*(.3+.03*i+.1); h = Vector((x, *hinge)); q = Vector((0, -sin(a), cos(a)))
            r.add(f"blade{i}", "glow", "#FFFFFF", tube([h+d*L*.1-Vector((s*.07, 0, 0)), h+d*L*.55+q*.045, h+d*L*.97+q*.07-Vector((s*.09, 0, 0))], .012, 4))
    r.add(None, "metal", NAVY, lathe(fillet([(0, 1.24), (.3, 1.24), (.56, 1.44), (0, 1.44)], .04), 8, "y", (0, 0, cz)))
    strike(r, 1.74, .68, cz, NAVY, W)
    r.add(None, "crystal", lambda p: mix(SKY, .5+atan2(p.z-cz, p.x)/(2*pi)), facet(lathe([(.46, 1.62), (.44, 1.68), (.27, 1.76), (.12, 1.785), (0, 1.785)], 8, "y", (0, 0, cz))))
    r.shaft(); core(r, NAVY, .1)
    z = [2.76+i*.085 for i in range(30)]; tw = lathe([(0, z[0])]+[(.165+.012*sin(i*.9), q) for i, q in enumerate(z)]+[(0, z[-1])], 5)
    for v in tw.verts: v.co = Matrix.Rotation((v.co.z-2.7)*1.7, 3, "Z") @ v.co
    r.add(None, "crystal", lambda p: mix(SKY[::-1], (p.z-2.7)/2.6), tw)
    for z in (3.6, 4.45): r.add(None, "metal", W, ring(z, .245, .12))
    grip(r, ("#27357C", "#6D8BFF"), trim=W, ribs=10)
    r.add(None, "crystal", lambda p: mix(SKY, p.z*1.6+.3), facet(lathe([(0, -.3), (.27, .08), (.27, .16), (.15, .34), (0, .34)], 8)))
    r.add(None, "team", "#FFFFFF", torus(.24, .035, (0, 0, .37), major=24))

# ================================================================ Cloud Nine
def tempest(r):
    r.head(); cz = .84; BLUE = ("#2A7BE0", "#7CCBFF"); W = ("#BFE4FF", "#FFFFFF")
    collar(r, BLUE)
    sky = lambda p: mix(["#3FA2FF", "#8ED2FF", "#E6F6FF", "#FFFFFF", "#FFFDF3"], (p.z+.12)/1.75)
    body = [((.62, .95, .56), (0, -.02, cz-.12), (0, 0, 0)), ((.5, .5, .5), (0, .62, cz+.12), (0, 0, 0)), ((.55, .52, .55), (0, -.1, cz+.42), (0, 0, 0)),
            ((.46, .46, .44), (0, -.78, cz+.1), (0, 0, 0)), ((.3, .34, .3), (.42, .32, cz-.22), (0, 0, 0)), ((.3, .34, .3), (-.42, .32, cz-.22), (0, 0, 0)),
            ((.3, .34, .28), (.42, -.45, cz-.24), (0, 0, 0)), ((.3, .34, .28), (-.42, -.45, cz-.24), (0, 0, 0)), ((.3, .3, .28), (0, -1.12, cz-.12), (0, 0, 0))]
    b = blob(body, .075, 5); r.add(None, "soft", sky, b)
    for i, (q, p) in enumerate(((.46, (.16, .36, cz+.52)), (.5, (-.14, -.2, cz+.72)), (.38, (.2, -.72, cz+.42)), (.3, (-.24, .72, cz+.36)), (.3, (-.2, -1.1, cz+.18)), (.26, (.3, .02, cz+.62)))):
        r.pivot(f"puff{i}", p); r.add(f"puff{i}", "soft", sky, ball(q, p, u=28, v=18))
    for s in SIDES:  # carved curls
        for y, z, R, a0, t in ((.52, .1, .24, 2.6, 1.3), (-.62, .12, .22, .4, -1.3), (-.02, -.28, .17, 1, 1.2)):
            pts = [r.hit(b, (s*3, y+u, cz+z+w), (-s, 0, 0), .006)[0] for u, w in spiral(R, t, .03, a0, 24)]
            r.add(None, "soft", "#58B4FF", tube(pts, lambda t: .034*sin(pi*min(max(t, .04), .97))**.5, 5, .7))
        # Three-layer bolts that slide out along x
        n = "boltL" if s < 0 else "boltR"; r.pivot(n, (s*.62, 0, cz))
        o = [(.1, 1.5), (-.46, .74), (-.12, .8), (-.36, .1), (.42, .98), (.08, .94), (.46, 1.5)]
        grow = lambda k: [((y-.02)*k+.04, (z-.84)*k+cz) for y, z in o]
        r.add(n, "metal", ("#D9861C", "#FFD35C"), plate(fillet(grow(1.12), .03, 1), .16, s*.7, .04))
        r.add(n, "paint", ("#FFB52E", "#FFF1A6"), plate(fillet(grow(.88), .02, 1), .1, s*.77, .025))
        r.add(n, "glow", "#FFF3B0", plate(grow(.56), .08, s*.81, .015))
        r.add(n, "metal", GOLD, drum(.1, .5, .02, 12, "x", (s*.45, .02, cz)))
    r.pivot("sun", (0, 1.28, cz))
    r.add("sun", "metal", ("#FF9E2C", "#FFE27A"), facet(star(14, .96, .7, .26, (0, 1.28, cz))))
    r.add("sun", "glow", "#FFE68A", *[ball(.04, (.8*sin(a), 1.4, cz+.8*cos(a)), u=8, v=6) for a in [2*pi*j/14 for j in range(14)]])
    r.add(None, "metal", GOLD, drum(.42, .5, .04, 24, "y", (0, 1.12, cz)))
    strike(r, 1.72, .7, cz, BLUE)
    r.add(None, "paint", ("#FF9A1F", "#FFE36E"), ball((.45, .13, .45), (0, 1.62, cz), u=28, v=12))
    sp = [(u, 1.62+.13*sqrt(max(0, 1-(u*u+w*w)/.2025))+.004, cz+w) for u, w in spiral(.33, 1.75, .02, 0, 40)]
    r.add(None, "glow", "#FFF6C8", tube(sp, lambda t: .034*sin(pi*min(max(t, .05), .97))**.5, 6, 1, up=(0, 1, 0)))
    sc = [(0, -1.36+u, cz+.02+w) for u, w in spiral(.4, 1.5, .05, 1.2, 40)]
    for s in SIDES: r.add(None, "metal", GOLD, tube([(s*.17, y, z) for x, y, z in sc], lambda t: .035+.045*t*(1-t)*3, 8, 1.5))
    r.add(None, "team", "#FFFFFF", drum(.1, .46, .02, 16, "x", (0, -1.36, cz+.02)))
    r.shaft(); core(r, ("#4AA4F5", "#F4FBFF"), .15, mat="paint")
    bolt = [(.0, z) for z in (2.8, 5.25)]
    for ph in (0, pi):
        pts = []
        for i in range(19):
            z = 2.8+i*.135; a = ph+i*.36+(.3 if i % 2 else -.3); pts.append((.17*cos(a), .17*sin(a), z))
        r.add(None, "metal", ("#FFB52E", "#FFE27A"), tube(pts, .042, 4, 1.2, up=(0, 0, 1)))
    for a, z, q in ((0, 5.02, .2), (2.1, 5.06, .22), (4.2, 5.0, .19), (1, 4.88, .15), (3.3, 4.86, .14)):
        r.add(None, "soft", lambda p: mix(["#7CC8FF", "#FFFFFF"], (p.z-4.75)/.4), ball(q, (.17*cos(a), .17*sin(a), z), u=16, v=10))
    grip(r, ("#1F62C4", "#6CC0FF"), ribs=10)
    r.add(None, "metal", ("#FF9E2C", "#FFE27A"), facet(xf(star(10, .36, .25, .22, axis="z"), (0, 0, .16))))
    r.add(None, "paint", ("#FFB52E", "#FFF1A6"), ball(.22, (0, 0, .12), u=18, v=12)); r.add(None, "team", "#FFFFFF", torus(.24, .035, (0, 0, .36), major=24))

# ================================================================ Core Breaker
def shell(center, corners, C, R=.74, th=.12):
    """Pentagonal armour plate wrapped on a sphere: bevelled rim, solid back."""
    bm = bmesh.new(); edge_layer(bm); c = center.normalized(); m = 4; ring = []
    for i in range(5):
        a, b = corners[i], corners[(i+1) % 5]
        ring += [a.lerp(b, j/m).normalized() for j in range(m)]
    lay = bm.faces.layers.int["edge"]; n = len(ring); C = Vector(C)
    rows = [[bm.verts.new(C+c.lerp(d, s).normalized()*q) for d in ring] for s, q in ((.4, R+.012), (.8, R+.004), (.89, R-.028), (.89, R-th))]
    top = bm.verts.new(C+c*(R+.015)); bot = bm.verts.new(C+c*(R-th))
    for i in range(n):
        k = (i+1) % n; bm.faces.new((top, rows[0][i], rows[0][k])); bm.faces.new((bot, rows[3][k], rows[3][i]))
        for j in range(3):
            f = bm.faces.new((rows[j][i], rows[j+1][i], rows[j+1][k], rows[j][k])); f[lay] = int(j == 1)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); return bm

def corebreaker(r):
    r.head(); cz = .84; C = Vector((0, -.05, cz)); ARM = ("#20264A", "#56659E"); DK = ("#14172A", "#363F66"); CR = ("#D9B98C", "#FFF4DE"); YEL = ("#E88A12", "#FFD23F")
    collar(r, DK, trim=YEL)
    r.pivot("core", C); r.add("core", "plasma", "#FFC93C", ball(.52, C, u=28, v=18))
    g = (1+sqrt(5))/2; ico = [Vector(v).normalized() for s in SIDES for t in SIDES for v in ((0, s, t*g), (s, t*g, 0), (t*g, 0, s))]
    q = max(ico, key=lambda v: v.y).rotation_difference(Vector((0, 1, 0))).to_matrix(); ico = [q @ v for v in ico]
    spin = Matrix.Rotation(-atan2(*[(v.x, v.z) for v in ico if .3 < v.y < .6][0])+pi/5*0, 3, "Y"); ico = sorted([spin @ v for v in ico], key=lambda v: (-round(v.y, 2), atan2(v.x, v.z)))
    k = 0
    for v in ico:
        if abs(v.y) > .9: continue
        near = sorted([w for w in ico if .1 < v.angle(w) < 1.3], key=lambda w, t=v.orthogonal().normalized(), v=v: atan2(w.dot(v.cross(t)), w.dot(t)))
        cs = [(v+near[i]+near[(i+1) % 5]).normalized() for i in range(5)]; pc = C+v*.7
        r.pivot(f"plate{k}", pc); cream = k in (1, 4, 6, 8)
        r.add(f"plate{k}", "paint", CR if cream else ARM, shell(v, cs, C))
        inner = [v.lerp(c, .5) for c in cs]
        r.add(f"plate{k}", "metal", YEL if cream else DK, shell(v, inner, C, .77, .05))
        r.add(f"plate{k}", "glow", "#FFD34A", aim(lathe([(0, .02), (.1, .02), (.085, .05), (0, .05)], 6), C+v*.755, v))
        r.add(f"plate{k}", "metal", DK, *[aim(lathe([(0, 0), (.032, 0), (.024, .025), (0, .025)], 6), C+v.lerp(c, .72).normalized()*.742, v.lerp(c, .72)) for c in cs])
        k += 1
    # Bulkheads, roll cage and thrusters
    r.add(None, "metal", DK, drum(.6, .16, .04, 8, "y", (0, .78, cz)), drum(.6, .16, .04, 8, "y", (0, -.88, cz)))
    r.add(None, "metal", YEL, torus(.52, .035, (0, .87, cz), AX["y"], 28), torus(.52, .035, (0, -.97, cz), AX["y"], 28))
    for s in SIDES:
        r.add(None, "metal", DK, tube([(s*.17, .8, cz+.42), (s*.17, .72, cz+.76), (s*.17, .4, cz+.93), (s*.17, -.5, cz+.93), (s*.17, -.82, cz+.76), (s*.17, -.9, cz+.42)], .06, 8))
    r.add(None, "paint", YEL, box((.5, .42, .1), (0, -.05, cz+.95), bev=.04)); r.add(None, "glow", "#FFD34A", *[box((.34, .045, .05), (0, -.05+y, cz+.995), bev=.01) for y in (-.12, 0, .12)])
    for a in (90, 210, 330):
        x, z = .3*cos(radians(a)), .3*sin(radians(a))
        r.add(None, "metal", DK, lathe([(.12, -.95), (.2, -1.0), (.2, -1.2), (.17, -1.25), (.25, -1.66), (.225, -1.68), (.15, -1.3), (.05, -1.28)], 18, "y", (x, 0, cz+z)))
        r.add(None, "metal", YEL, torus(.24, .025, (x, -1.65, cz+z), AX["y"], 20)); r.add(None, "plasma", "#FFC93C", drum(.17, .04, .01, 16, "y", (x, -1.4, cz+z)))
    # Team clamps
    for n, a0, a1, s in (("clampA", -58, 58, 1), ("clampB", 122, 238, -1)):
        r.pivot(n, (s*.86, -.05, cz))
        r.add(n, "paint", ARM, sector(.79, .94, .34, a0, a1, "y", (0, -.05, cz), .05, 14))
        r.add(n, "team", "#FFFFFF", sector(.9, .965, .1, a0+7, a1-7, "y", (0, -.05, cz), .02, 14))
        for a in (a0+4, a1-4): r.add(n, "metal", YEL, drum(.09, .42, .03, 10, "y", (.86*cos(radians(a)), -.05, cz-.86*sin(radians(a)))))
        r.add(n, "metal", ("#8E97B8", "#F2F5FF"), *[drum(.055, .5, .01, 10, "y", (s*.8, y, cz)) for y in (.42, -.52)])
    # Recoiling face on pistons
    r.add(None, "metal", DK, *[drum(.12, .3, .03, 14, "y", (.34*cos(a), .98, cz+.34*sin(a))) for a in (pi/4, 3*pi/4, 5*pi/4, 7*pi/4)], drum(.2, .3, .03, 14, "y", (0, .98, cz)))
    r.pivot("face", (0, 1.4, cz))
    r.add("face", "metal", ("#8E97B8", "#F2F5FF"), *[drum(.07, .62, .01, 12, "y", (.34*cos(a), 1.14, cz+.34*sin(a))) for a in (pi/4, 3*pi/4, 5*pi/4, 7*pi/4)])
    strike(r, 1.72, .78, cz, ARM, YEL, "face", .4, 8)
    r.add("face", "paint", YEL, *[aim(xf(box((.15, .2, .05), (0, .665, 0), bev=.015)), (0, 1.72, cz), (0, 1, 0), pi/4*(i+.5)) for i in range(8)])
    r.add("face", "plasma", "#FFC93C", ball((.3, .06, .3), (0, 1.72, cz), u=24, v=8))
    r.add("face", "metal", DK, drum(.46, .08, .02, 8, "y", (0, 1.75, cz), inner=.3), *[box((.05, .05, .3), (.2*cos(a+.6), 1.785, cz+.2*sin(a+.6)), (0, -a, 0), .012) for a in [2*pi*i/6 for i in range(6)]])
    r.shaft(); core(r, ("#8E97B8", "#F2F5FF"), .12)
    r.add(None, "paint", ARM, *[lathe(fillet([(0, z), (.2, z), (.23, z+.1), (.23, z+.42), (.2, z+.52), (0, z+.52)], .03, 1), 8) for z in (2.85, 4.6)])
    r.add(None, "metal", YEL, ring(3.42, .22, .1), ring(4.55, .22, .1)); r.add(None, "glow", "#FFD34A", *[torus(.236, .02, (0, 0, z), major=20) for z in (3.11, 4.86)])
    r.add(None, "rubber", ("#23273F", "#3D4569"), helix(.19, 3.0, 5.2, 1.5, .042, 0, 7, 18)); r.add(None, "paint", YEL, helix(.19, 3.0, 5.2, 1.5, .034, pi, 7, 18))
    grip(r, ("#171A2C", "#454E7A"), trim=YEL, ribs=10)
    r.add(None, "paint", ARM, lathe(fillet([(0, -.14), (.2, -.14), (.31, 0), (.31, .24), (.22, .42), (0, .42)], .04, 1), 8)); r.add(None, "team", "#FFFFFF", torus(.3, .032, (0, 0, .13), major=24)); r.add(None, "plasma", "#FFC93C", ball((.14, .14, .06), (0, 0, -.14), u=16, v=8))

# ================================================================ Rink Captain
def skipper(r):
    r.head(); cz = .84; NAVY = ("#17265E", "#3D62C4"); H = Vector((0, .5, cz+.9)); FUR = ["#FFF3E0", "#FFF3E0", "#7FB6EA", "#3F7FD0", "#2F62B8"]
    collar(r, NAVY)
    # Ice floe the seal rides on, in a gold cradle
    r.add(None, "ice", ("#6CCBFF", "#F2FDFF"), facet(lathe([(0, .02), (.3, .02), (.5, .3), (.44, .52), (0, .52)], 9)))
    r.add(None, "metal", GOLD, torus(.33, .05, (0, 0, .1), major=28), *[tube([(.3*cos(a), .3*sin(a), .08), (.5*cos(a), .5*sin(a), .22), (.56*cos(a), .56*sin(a), .42)], .045, 7) for a in (pi/4, 3*pi/4, 5*pi/4, 7*pi/4)])
    fur = lambda p: mix(FUR, (p.z-(cz-.5))/.95) if p.z < cz+.42 or p.y < 0 else mix(FUR, .28+max(0, (p.z-H.z+.18)/.55-max(0, p.y-H.y-.1)*1.1))
    b = blob([((.52, .92, .47), (0, -.15, cz-.04), (.12, 0, 0)), ((.5, .48, .56), (0, .5, cz+.12), (0, 0, 0)), ((.49, .47, .45), H, (0, 0, 0)), ((.34, .5, .3), (0, -.95, cz+.04), (.2, 0, 0)),
              ((.2, .2, .15), (.13, .93, cz+.78), (0, 0, 0)), ((.2, .2, .15), (-.13, .93, cz+.78), (0, 0, 0)), ((.14, .14, .1), (0, .9, cz+.64), (0, 0, 0))], .06, 4)
    r.add(None, "soft", fur, b)
    r.add(None, "paint", ("#0D1020", "#2E3558"), ball((.09, .07, .065), (0, 1.12, cz+.87), u=14, v=9))
    for s in SIDES:
        e = Vector((s*.25, .885, cz+.99)); r.add(None, "paint", "#0E1022", ball((.1, .075, .125), e, (0, 0, -s*.35), 18, 12))
        r.add(None, "glow", "#FFFFFF", ball(.034, e+Vector((s*.0-.02, .07, .045)), u=8, v=6), ball(.016, e+Vector((.03, .072, -.04)), u=8, v=6))
        r.add(None, "soft", "#FF9FB0", ball((.075, .03, .05), (s*.36, .87, cz+.8), (0, 0, -s*.75), 12, 7))
        for j in range(3): r.add(None, "leather", "#1B2444", tube([(s*.22, 1.07, cz+.79-j*.05), (s*.42, 1.11, cz+.8-j*.08), (s*.58, 1.06, cz+.83-j*.12)], .009, 4))
        for y, z, q in ((-.1, .22, .1), (-.42, .15, .075), (-.68, .24, .06), (.12, .02, .055), (-.3, .32, .05)):
            p, n = r.hit(b, (s*2, y, cz+z), (-s, 0, 0), .001); r.add(None, "soft", "#2A55A6", aim(lathe([(0, .012), (q*.8, .008), (q, -.008)], 12), p, n))
        n = "flipL" if s < 0 else "flipR"; r.pivot(n, (s*.46, .55, cz+.1))
        fl = xf(ball((.09, .5, .2), (0, .42, 0), u=16, v=12), (s*.5, .55, cz+.1), (-.18, 0, -s*.28)); r.add(n, "soft", lambda p: mix(["#3F7FD0", "#2A55A6", "#1E3F86"], (p.y-.5)/.9), fl)
        r.add(n, "soft", "#1E3F86", *[xf(ball((.03, .1, .035), (0, .86, j*.09), u=8, v=6), (s*.5, .55, cz+.1), (-.18, 0, -s*.28)) for j in (-1, 0, 1)])
    r.pivot("lids", (0, .88, cz+.99)); r.add("lids", "soft", "#5B97DC", *[ball((.112, .09, .14), (s*.25, .885, cz+.99), (0, 0, -s*.35), 18, 12) for s in SIDES])
    r.pivot("tail", (0, -1.2, cz+.1))
    r.add("tail", "soft", lambda p: mix(["#3F7FD0", "#1E3F86"], (-p.y-1.2)/.55), *[xf(ball((.15, .34, .06), (0, -.28, 0), u=14, v=9), (s*.04, -1.22, cz+.12), (-.25, 0, s*.5)) for s in SIDES])
    # Captain's cap
    r.pivot("cap", (0, .42, cz+1.24)); T = (0, .42, cz+1.24); tl = (-.16, .1, 0)
    r.add("cap", "paint", NAVY, xf(lathe(fillet([(0, 0), (.37, 0), (.4, .17), (0, .17)], [0, .03, .03, 0]), 28), T, tl))
    r.add("cap", "soft", ("#D7DFF5", "#FFFFFF"), xf(lathe(fillet([(0, .16), (.4, .16), (.56, .3), (.5, .4), (0, .45)], [0, .03, .07, .1, 0], 3), 32), T, tl))
    r.add("cap", "metal", GOLD, xf(torus(.405, .022, (0, 0, .15), major=30), T, tl), xf(torus(.38, .026, (0, 0, .035), major=30), T, tl), xf(torus(.545, .014, (0, 0, .3), major=32, minor=5), T, tl), xf(star(5, .125, .055, .07, (0, .43, .2)), T, tl), xf(drum(.135, .03, .01, 20, "y", (0, .405, .2)), T, tl))
    vis = lathe([(.3, 0), (.62, -.06), (.62, -.025), (.3, .045), (.3, 0)], 16, a0=35, a1=145); r.add("cap", "paint", ("#0B0E1E", "#2C3560"), xf(vis, T, tl))
    # Scarf
    r.add(None, "teamcloth", "#FFFFFF", xf(torus(.45, .105, major=30, minor=8, squash=1), (0, .42, cz+.52), (.32, 0, 0)), *[box((.2, .07, .5), (.42+.05*j, .06-.15*j, cz+.3-.05*j), (.3+.2*j, .3, .5), .03) for j in (0, 1)])
    r.add(None, "soft", "#FFFFFF", *[box((.21, .075, .06), (.46+.05*j, .03-.17*j, cz+.18-.06*j), (.3+.2*j, .3, .5), .02) for j in (0, 1)])
    # Ice striking face
    fz = cz-.08; r.add(None, "metal", NAVY, drum(.5, .5, .05, 28, "y", (0, 1.12, fz)))
    r.add(None, "ice", ("#7FD8FF", "#E9FBFF"), drum(.76, .38, .07, 36, "y", (0, 1.53, fz)))
    r.add(None, "metal", GOLD, torus(.77, .035, (0, 1.4, fz), AX["y"], 40, 6)); r.add(None, "team", "#FFFFFF", drum(.64, .05, .015, 36, "y", (0, 1.735, fz), inner=.55))
    r.add(None, "paint", ("#131A3A", "#33447F"), drum(.3, .09, .03, 28, "y", (0, 1.75, fz))); r.add(None, "metal", GOLD, star(5, .22, .095, .1, (0, 1.79, fz)))
    for k in range(9):
        a = pi*(1.12+.095*k); L = .16+.12*((k*5) % 3)/2; r.add(None, "ice", ("#8FE0FF", "#F2FDFF"), facet(lathe([(0, -L), (.05, -.02), (.05, .06), (0, .06)], 6, "z", (.73*cos(a), 1.5+.06*((k % 3)-1), fz+.73*sin(a)))))
    r.shaft(); WOOD = ("#B8641F", "#F2B357"); r.add(None, "paint", WOOD, box((.25, .3, 2.65), (0, 0, 4.0), bev=.06, seg=2))
    r.add(None, "paint", NAVY, *[box((.27, .32, .34), (0, 0, z), bev=.06, seg=2) for z in (3.05, 5.0)]); r.add(None, "soft", "#FFFFFF", *[box((.275, .325, .05), (0, 0, z), bev=.02) for z in (2.95, 3.15, 4.9, 5.1)])
    r.add(None, "metal", GOLD, *[star(5, .13, .055, .37, (0, 0, 4.0+d), axis="y") for d in (-.36, 0, .36)])
    grip(r, ("#C7D3EE", "#FFFFFF"), ribs=13); r.add(None, "paint", ("#C22A3E", "#FF6A6A"), helix(.215, .62, 2.55, 3, .03, 0, 5, 18, 2.2))
    r.add(None, "rubber", ("#12172E", "#35406E"), drum(.32, .34, .05, 28, loc=(0, 0, .16))); r.add(None, "team", "#FFFFFF", torus(.32, .035, (0, 0, .16), major=28)); r.add(None, "metal", GOLD, xf(star(5, .2, .085, .07, axis="z"), (0, 0, -.01)))

# ================================================================ Victory Lap
def feather(p0, d, L, w, bend, flat):
    d = Vector(d).normalized(); b = Vector(bend); return tube([Vector(p0)+d*L*t+b*t*t for t in [i/8 for i in range(9)]], lambda t: w*(.45+.55*min(1, t*2.2))*(1-max(0, (t-.72)/.28)**2.2*.93), 8, flat)

def victorylap(r):
    r.head(); cz = .84; NAVY = ("#14205A", "#3557C8"); G2 = ("#E09A28", "#FFE798"); IV = ("#FFE3B0", "#FFFDF4")
    collar(r, NAVY)
    # Fluted cup
    cup = [(0, -.05), (.3, -.05), (.3, .03), (.16, .1), (.13, .2), (.2, .28), (.4, .38), (.56, .6), (.63, .86), (.65, 1.1), (.64, 1.28), (.7, 1.38), (.7, 1.43), (.63, 1.43), (.57, 1.3), (.55, 1.16), (0, 1.12)]
    fl = lambda a, q, h: q*(1+.045*cos(16*a)*max(0, 1-abs((h-.72)/.42))) if q > .2 else q
    r.add(None, "metal", G2, lathe(cup, 80, mod=fl)); r.add(None, "metal", GOLD, torus(.665, .04, (0, 0, 1.16), major=44), torus(.18, .05, (0, 0, .2), major=24))
    r.add(None, "glow", "#FFE27A", drum(.555, .04, .01, 32, loc=(0, 0, 1.2)))
    r.add(None, "metal", IV, *[ball(.03, (.7*cos(a), .7*sin(a), 1.16), u=8, v=6) for a in [2*pi*i/24 for i in range(24)]])
    # Medal faces on a navy barrel
    for s in SIDES:
        L = 1 if s > 0 else .84; ax = lambda pr: xf(lathe(pr, 32, "y"), (0, 0, cz-.1), (0, 0, 0 if s > 0 else pi))
        r.add(None, "paint", NAVY, ax(fillet([(0, .4), (.4, .4), (.44, .9*L), (.6, 1.34*L), (0, 1.34*L)], .03, 1))); r.add(None, "metal", GOLD, xf(torus(.44, .04, (0, s*.9*L, cz-.1), AX["y"], 30)))
    fz = cz-.1; strike(r, 1.72, .72, fz, NAVY)
    r.add(None, "metal", G2, lathe(fillet([(0, 1.6), (.46, 1.6), (.46, 1.75), (.39, 1.75), (.37, 1.71), (0, 1.71)], .015, 1), 36, "y", (0, 0, fz)), star(5, .33, .14, .2, (0, 1.73, fz)))
    r.add(None, "metal", GOLD, drum(.62, .12, .04, 32, "y", (0, -1.16, fz))); r.add(None, "team", "#FFFFFF", torus(.5, .04, (0, -1.23, fz), AX["y"], 32)); r.add(None, "metal", G2, star(5, .4, .17, .26, (0, -1.24, fz)))
    for s in SIDES:  # laurel round the face
        for k in range(8):
            a = -pi/2+s*(.35+k*.31); c = Vector((.8*cos(a), 1.42, fz+.8*sin(a))); t = Vector((-sin(a)*s, .25, cos(a)*s))
            for o in (-.35, .55):
                d = (t+Vector((cos(a), 0, sin(a)))*o).normalized(); r.add(None, "metal", ("#E8A62C", "#FFEFA8"), tube([c+d*.24*j/5 for j in range(6)], lambda t: .055*sin(pi*min(max(t, .05), .97))**.8, 6, .45, up=(0, 1, 0)))
    # Winged star
    r.pivot("star", (0, 0, cz+1.12)); r.add("star", "metal", ("#FFB52E", "#FFF2B0"), facet(star(5, .5, .22, .3, (0, 0, cz+1.12)))); r.add("star", "glow", "#FFF6C8", torus(.56, .022, (0, 0, cz+1.12), AX["y"], 40, 5))
    # Wings: long primaries, two rows of coverts
    for s in SIDES:
        a, b = ("wingL", "wingL2") if s < 0 else ("wingR", "wingR2"); S = Vector((s*.6, .12, cz+.12)); E = S+Vector((s*.1, -.42, .42))
        r.pivot(a, S); r.pivot(b, E, a)
        tip = lambda p, S=S: mix([IV[1], IV[1], "#FFE9B8", "#FFC247", "#F29A2E"], (p-S).length/1.75)
        cov = lambda p, E=E: mix(["#FFFFFF", "#CFE0FF", "#6E9BFF"], (p-E).length/.75)
        for k in range(5):
            t = k/4; g = radians(200-t*22); r.add(a, "soft", tip, feather(S.lerp(E, t*.8), (s*.16, cos(g), sin(g)), .72+.3*t, .12, (0, -.05, .1), .32))
        for k in range(6):
            t = k/5; g = radians(174-t*62); r.add(b, "soft", tip, feather(E+Vector((s*.01*k, .02, .02)), (s*.2, cos(g), sin(g)), 1.12-.2*abs(t-.35), .13, (0, -.12+.1*t, .12), .32))
        for k in range(5):
            t = k/4; g = radians(176-t*60); r.add(b, "soft", cov, feather(E+Vector((s*.07, .03, 0)), (s*.2, cos(g), sin(g)), .6, .12, (0, -.05, .06), .32))
        for k in range(4):
            t = k/3; g = radians(196-t*20); r.add(a, "soft", cov, feather(S.lerp(E, t*.8)+Vector((s*.06, .02, .02)), (s*.12, cos(g), sin(g)), .45, .11, (0, -.03, .05), .32))
        r.add(a, "metal", GOLD, tube([S+Vector((s*.03, .12, -.12)), S+Vector((s*.09, 0, .08)), S.lerp(E, .5)+Vector((s*.1, .1, .04)), E+Vector((s*.05, .02, .02))], lambda t: .1-.03*t, 8, .8), drum(.16, .12, .03, 18, "x", S+Vector((s*.02, 0, 0))))
        r.add(a, "team", "#FFFFFF", drum(.085, .06, .015, 16, "x", S+Vector((s*.09, 0, 0)))); r.add(b, "metal", GOLD, ball((.09, .11, .11), E+Vector((s*.05, 0, 0)), u=14, v=9))
    r.shaft(); r.add(None, "paint", NAVY, lathe([(0, 2.6), (.17, 2.6), (.155, 4.0), (.17, 5.3), (0, 5.3)], 48, mod=lambda a, q, h: q*(1+.1*cos(8*a))))
    r.add(None, "metal", GOLD, ring(4.02, .27, .2), ring(3.0, .24, .1), ring(5.1, .24, .1)); r.add(None, "paint", IV, helix(.175, 3.05, 5.05, 1.25, .05, 0, 6, 20, 1.6))
    grip(r, ("#C98A4A", "#FFF0D2"), ribs=10)
    r.add(None, "metal", G2, lathe(fillet([(0, -.1), (.33, -.1), (.33, .02), (.27, .06), (.27, .16), (.2, .2), (.18, .42), (0, .42)], .02, 1), 28)); r.add(None, "team", "#FFFFFF", torus(.27, .03, (0, 0, .11), major=26))

HAMMERS = dict(kiln=kiln, prism=prism, tempest=tempest, corebreaker=corebreaker, skipper=skipper, victorylap=victorylap)
