"""The 15 thumbnails of the second set. blender -b --factory-startup -t 4 -P set2.py -- 01 05 [--pct 30 --spp 6]
The camera looks along +Y, +X is picture-right, a player turned z=180 faces the lens."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from r6lib import *
WHO = {  # one roster, reused so the same players turn up again and again
    "noobO": dict(skin=YELLOW, torso="#F4661B", legs=NOOBLEG), "noobB": dict(skin=YELLOW, torso="#1C8FE8", legs=NOOBLEG),
    "o1": dict(skin=PALE, shirt="orange1", pants="shortsW", hair="brown"), "o2": dict(skin=BROWN, shirt="orange2", pants="shortsK", hair="bun", tint="#2A1C18"),
    "o3": dict(skin=TAN, shirt="orange3", pants="jeans", hats=(("beanie", "#2B2D38", "#F4661B"),)), "o4": dict(skin=PEACH, shirt="orange4", pants="shortsW", hair="girl", tint="#8A4B2A"),
    "o5": dict(skin=GREY, shirt="orange2", pants="black", hats=(("phones", "#222226", "#F2F2F2"),)),
    "b1": dict(skin=PEACH, shirt="blue1", pants="shortsN", hair="brown", tint="#E3B04B"), "b2": dict(skin=DARK, shirt="blue2", pants="shortsN", hats=(("band", "#F2F2F2"),)),
    "b3": dict(skin=PALE, shirt="blue3", pants="jeans", hair="bun", tint="#B8452A"), "b4": dict(skin=TAN, shirt="blue4", pants="black", hats=(("capback", "#1B3F8F"),)),
    "b5": dict(skin=BROWN, shirt="blue1", pants="khaki", hair="brown", tint="#1E1A1C"), "b6": dict(skin=GREY, shirt="blue2", pants="shortsN", hats=(("phones", "#222226", "#E8402A"),)),
    "b7": dict(skin=PALE, shirt="blue3", pants="shortsN", hair="girl", tint="#2A2024"), "suit": dict(skin=PALE, shirt="suit", pants="suitleg", hair="brown", tint="#3A2A22")}
def P(who, face, **k): return R6(face=face, **{**WHO[who], **k})
RUN = lambda s=1, a=1: dict(legL=(62*a if s > 0 else -46*a, 0, 0), legR=(-46*a if s > 0 else 62*a, 0, 0), bLL=38 if s > 0 else 62, bLR=62 if s > 0 else 38)

def carry(av, up=1.12, fwd=.12, scale=.92, lit=9, tilt=(0, -.12, 1), spin=20):
    """Bomb held over the head, a block hand on each side."""
    c = V((0, fwd, 5.35+up)); B = av.root @ c; z = av.root.to_3x3() @ V(tilt); b = bomb(lit); b.place(aimed(B, z, spin, scale*av.root.to_scale().x))
    for n, s in (("L", -1), ("R", 1)): av.reach(n, c+V((s*1.06*scale, 0, -.62*scale)), pole=(s*1, -.3, -.3), maxs=1.45)
    return b

def raised(av, kind, team, at=(1.95, .35, 4.75), shaft=(.10, -.42, 1), face=(0, 1, .4), s=1.0, left=(70, 6, 0)):
    """Winding up one-handed, so the face stays clear; the other arm reaches for you."""
    M = grip(av, hammer(kind, team), at, shaft, face, s, hands=(("R", -.2),), poles={"R": (1, -.4, -.2)}); k = "armL"; p = PIV[k]; E = Euler([radians(a) for a in left], "XYZ").to_matrix().to_4x4(); av.put(k, "arm", av.root @ Matrix.Translation(p) @ E @ Matrix.Translation(CEN[k]-p), 24); return M

def povarm(hand, back, skin=YELLOW, tex=None, k=1.0):
    d = V(hand)-V(back); R = basis(-d, V((0, 0, 1))).to_4x4(); o = obj("pov", block("arm", stretch=max(1, d.length/2)), cloth(skin, tex), True, 40); st = max(1, d.length/2)
    o.matrix_world = Matrix.Translation(V(hand)) @ R @ Matrix.Diagonal((k, k, 1, 1)) @ Matrix.Translation((0, 0, 2*st-1)); return o

def number(txt, loc, size, col="#FFFFFF", cam=None): return None

def s01():      # the whole blue team is after you
    sky(clouds=.75, seed=2); sun((46, 0, -28), 3.9); court(26); cam = camera((-1.9, -12.0, 2.1), (.6, 2, 6.25), 70, 5)
    a = P("noobO", "scream"); a.pose((-1.2, -1.4, 3.35), (-10, -5, 172), **RUN(1), neck=(8, 0, 0)); carry(a, lit=5, spin=200)
    for w, f, x, y, z, r, h, s in (("b1", "evil", 3.6, 3.4, 3.5, 196, "team", 1), ("b2", "yell", -5.9, 4.6, 3.9, 166, "sucker", -1), ("b3", "yell", 8.2, 7.0, 4.6, 205, "tempest", 1), ("b4", "evil", 1.6, 9.2, 3.4, 182, "melon", -1), ("noobB", "happy", -10.8, 9.6, 3.5, 160, "team", 1), ("b7", "evil", -3.6, 12.5, 5.6, 172, "kiln", 1), ("b5", "yell", 12.6, 14, 3.4, 204, "dogbone", -1), ("b6", "blank", 6.2, 15.5, 3.4, 190, "team", 1)):
        q = P(w, f); q.pose((x, y, z), (-14, 0, r), **RUN(s), neck=(12, 0, 0)); raised(q, h, CYAN, s=1.12)
    return cam

def s02():      # your hands, a dying fuse, and friends who suddenly have somewhere to be
    sky(clouds=.6, seed=5); sun((52, 0, 30), 3.7); court(34); cam = camera((0, -1.2, 5.35), (0, 6, 3.95), 72)
    b = bomb(7, color=RED); b.place(aimed((0, 1.85, 3.52), (-.10, .10, 1), 250, .76)); povarm((-.86, 1.62, 3.45), (-2.5, -.9, 2.5)); povarm((.86, 1.62, 3.45), (2.5, -.9, 2.5))
    a = P("o1", "scream"); a.pose((-3.7, 7.2, 3.05), (14, 0, 200), armL=(150, 24, 0), armR=(140, -30, 0), bAL=30, bAR=20, legL=(30, 0, 0), legR=(-22, 0, 0), bLR=20)
    a = P("o2", "nervous"); a.pose((1.75, 10.0, 3), (9, 0, 184), armL=(82, -18, 0), armR=(82, 18, 0), legL=(-20, 0, 0), legR=(18, 0, 0))
    a = P("o3", "scream"); a.pose((5.2, 7.4, 3.6), (-14, 0, -62), armL=(-60, 10, 0), armR=(110, 0, 0), bAR=40, **RUN(-1), neck=(0, 0, 74))
    a = P("o5", "blank"); a.pose((-8.4, 13, 3), (0, 0, 192)); a = P("o4", "cry"); a.pose((8.4, 13.5, 3.3), (-12, 0, -25), armL=(120, 0, 0), armR=(-50, 0, 0), **RUN(1), neck=(0, 0, -60))
    return cam

def s03():      # only the hammer's shadow is in the picture
    sky(clouds=0); sun((9, -7, 0), 4.6, soft=.35); studs("#F2A648", 0, 300, 1.25); cam = camera((0, -20.5, 22), (.7, -.4, .6), 47)
    a = P("o1", "lookup"); a.pose((.35, -2.3, 3), (10, 0, 184), legL=(8, 0, 0), legR=(-10, 0, 0), neck=(26, 0, 0)); c = V((0, 1.12, 2.95)); b = bomb(4); b.place(aimed(a.root @ c, (.3, -.1, 1), 160, .86))
    for n, s in (("L", -1), ("R", 1)): a.reach(n, c+V((s*.92, -.1, -.2)), pole=(s, -.6, -.3), maxs=1.4)
    k = flat("shade", "#222222"); hd = obj("mh", lathe([(2.5, -4.1), (3.0, -3.8), (3.0, -2.5), (2.45, -2.3), (2.45, 2.3), (3.0, 2.5), (3.0, 3.8), (2.5, 4.1)], 48), k); st = obj("ms", lathe([(.62, -17), (.62, -2)], 24), k); q = Matrix.Translation((-1.0, -3.6, 24)) @ Matrix.Rotation(radians(38), 4, "Z") @ Matrix.Diagonal((1.42, 1.42, 1.42, 1))
    hd.matrix_world = q @ Matrix.Rotation(radians(90), 4, "Y"); st.matrix_world = q @ Matrix.Rotation(radians(-90), 4, "X")
    for o in (hd, st): o.visible_camera = o.visible_diffuse = o.visible_glossy = False
    return cam

def s04a():     # ME
    sky(clouds=.7, seed=8); sun((48, 0, -25), 3.8); court(30); cam = camera((0, -9.4, 2.6), (.1, 2, 4.55), 54, -4)
    a = P("noobO", "cry"); a.pose((.1, -.6, 3.2), (-8, 4, 184), **RUN(-1), neck=(4, 0, 4)); carry(a, lit=3, scale=.86, spin=200)
    for w, f, x, y, z, r, h, s in (("b1", "evil", -3.6, 3.4, 3.4, 166, "team", 1), ("b2", "yell", 3.7, 3.0, 3.9, 194, "hotdog", -1), ("b4", "yell", .2, 7.2, 5.3, 180, "kiln", 1), ("b6", "evil", 6.4, 8, 3.4, 200, "team", -1), ("b3", "yell", -6.6, 8, 3.4, 160, "team", -1)):
        q = P(w, f); q.pose((x, y, z), (-14, 0, r), **RUN(s), neck=(12, 0, 0)); raised(q, h, CYAN)
    return cam
def s04b():     # MY TEAM
    sky(clouds=.7, seed=3); sun((48, 0, 25), 3.8); court(30); cam = camera((.1, -9.6, 4.3), (.1, 2, 2.05), 54, 3)
    a = P("o3", "sleep"); a.pose((-.3, -.5, .56), (90, 0, 97), armL=(0, 38, 0), armR=(165, 0, 0), bAR=60, legL=(6, 6, 0), legR=(-4, -8, 0), neck=(0, 8, 0))
    a = P("o2", "laugh"); a.pose((-2.4, 4.4, 3.15), (0, 9, 172), armL=(165, 20, 0), armR=(40, -62, 0), bAL=25, bAR=70, legL=(18, 14, 0), legR=(-8, -14, 0), bLL=26, neck=(0, -12, 0))
    a = P("o1", "smile"); a.pose((2.5, 4.2, 3.15), (0, -9, 188), armL=(40, 62, 0), armR=(165, -20, 0), bAR=25, bAL=70, legL=(-8, 14, 0), legR=(18, -14, 0), bLR=26, neck=(0, 12, 0))
    return cam

def s05():      # everyone leans in to look at the bomb. You are the bomb.
    sky("#2272DE", "#4E9DEB", "#8CC6F5", clouds=.95, seed=11, scale=.8); sun((38, 20, 0), 3.4); world_fill = lamp((0, 0, -1.2), (0, 0, 6), 260, 6, "#FFE2B8"); cam = camera((0, 0, .1), (0, .001, 6), 92)
    L = [("noobO", "blank"), ("b1", "nervous"), ("o2", "grit"), ("b4", "smirk"), ("o4", "scream"), ("b2", "blank"), ("b3", "nervous")]
    for i, (w, f) in enumerate(L):
        t = radians(90+360*i/len(L)+(3 if i % 2 else -4)); r = 3.3+(.2 if i % 2 else 0); x, y = cos(t)*r*1.34, sin(t)*r*.80
        a = P(w, f); a.pose((x, y, 2.95+(.12 if i % 3 else 0)), (-34, 0, math.degrees(t)+90), neck=(-30, 0, (-7, 5, 9, -8, 4, -5, 8)[i]), armL=(-26, 6, 0), armR=(-26, -6, 0))
    return cam

def s06():      # two swings meet (inked in finishing)
    sky(clouds=0, top="#FFFFFF", mid="#FFFFFF", low="#FFFFFF", s=.8); sun((42, 0, -40), 3.4, "#FFFFFF"); cam = camera((0, -13.6, 2.7), (.1, 0, 4.75), 56, -3)
    a = P("o1", "yell"); a.pose((-4.1, 0, 3.2), (-8, 10, -118), legL=(50, 0, 0), legR=(-42, 0, 0), bLL=46, bLR=22, neck=(6, 0, -26)); q = P("b2", "evil"); q.pose((4.2, .2, 3.4), (-8, -10, 118), legL=(-42, 0, 0), legR=(52, 0, 0), bLL=22, bLR=46, neck=(6, 0, 26))
    grip(a, hammer("kiln", ORANGE), (-3.75, -1.15, 3.1), (.60, -.06, .80), (.80, 0, -.60), 1.12, world=True, hands=(("R", 0), ("L", -1.2))); grip(q, hammer("binary", CYAN), (3.85, -1.15, 3.1), (-.60, -.06, .80), (-.80, 0, -.60), 1.12, world=True, hands=(("R", -1.2), ("L", 0)))
    return cam

def s07():      # one step from the ring
    sky(clouds=.7, seed=6); sun((50, 0, 32), 3.9); court(46); cam = camera((2.4, -9.0, 1.3), (-.2, 1.5, 4.35), 80, -4)
    goal("blue", Matrix.Translation((.2, -2.4, 0)) @ Matrix.Rotation(radians(90), 4, "Z"), 2.4)
    a = P("o1", "happy"); a.pose((-.6, .7, 3.95), (10, 0, 170), legR=(66, 4, 0), bLR=6, legL=(-38, 0, 0), bLL=62, neck=(-12, 0, -4)); carry(a, lit=2, spin=200)
    for w, f, x, y, z, r, t in (("b1", "scream", 5.3, 4.4, 2.4, 206, -60), ("b7", "grit", -6.2, 5.0, 2.0, 158, -66), ("noobB", "cry", 1.9, 11.5, 2.8, 184, -48)):
        q = P(w, f); q.pose((x, y, z), (t, 0, r), armL=(168, 12, 0), armR=(160, -12, 0), legL=(-14, 0, 0), legR=(16, 0, 0), bLL=30, neck=(50, 0, 0))
    return cam

def s08():      # five steps, five rarities
    sky(clouds=.55, seed=9); sun((44, 0, -32), 3.8); cam = camera((.35, -30, 5.6), (.35, 0, 6.75), 49, 0); studs("#5DBB4F", -1.2, 500)
    R = [("noobO", "blank", "rivet", "#D8DCE4", .95, 190), ("b4", "smile", "hotdog", "#54D6A0", 1.08, 186), ("o2", "happy", "piepress", "#8C8CFF", 1.2, 182), ("b3", "smirk", "tempest", "#FFC93C", 1.24, 178), ("suit", "evil", "victorylap", "#E77BE6", 1.36, 172)]
    for i, (w, f, h, c, s, r) in enumerate(R):
        x = (i-2)*4.55; top = .55+i*1.12; studs(c, top/2-1.2/2, dims=(4.5, 5.2, top+1.2), loc=(x, 0)); av = P(w, f, **({"hats": (("crown",),), "hair": None} if i == 4 else {})); av.pose((x-.35, 0, top+3), (0, 0, r), legL=(6, 4, 0), legR=(-6, -4, 0), armL=(0, 10, 0)); raised_h = hammer(h, ORANGE)
        grip(av, raised_h, (-1.55, .55, 3.1), (-.10, .10, 1), (.55, 1, 0), s, hands=(("L", 0),), poles={"L": (-.3, -1, -.2)})
    return cam

def scorch(c, r):
    def b(m, nt, p):
        N, L = nt.nodes, nt.links; tc = N.new("ShaderNodeTexCoord"); ln = N.new("ShaderNodeVectorMath"); ln.operation = "LENGTH"; L.new(tc.outputs["Object"], ln.inputs[0]); ns = N.new("ShaderNodeTexNoise"); ns.inputs["Scale"].default_value = .9; ns.inputs["Detail"].default_value = 8; L.new(tc.outputs["Object"], ns.inputs["Vector"])
        ad = N.new("ShaderNodeMath"); ad.operation = "MULTIPLY_ADD"; L.new(ns.outputs[0], ad.inputs[0]); ad.inputs[1].default_value = -r*.9; L.new(ln.outputs["Value"], ad.inputs[2]); mr = N.new("ShaderNodeMapRange"); mr.interpolation_type = "SMOOTHSTEP"; L.new(ad.outputs[0], mr.inputs[0]); mr.inputs[1].default_value = r*.02; mr.inputs[2].default_value = r*.52; mr.inputs[3].default_value = .96; mr.inputs[4].default_value = 0
        t = N.new("ShaderNodeBsdfTransparent"); mx = N.new("ShaderNodeMixShader"); p.inputs["Base Color"].default_value = lin("#1C181C"); p.inputs["Roughness"].default_value = .9; L.new(mr.outputs[0], mx.inputs[0]); L.new(t.outputs[0], mx.inputs[1]); L.new(p.outputs[0], mx.inputs[2]); L.new(mx.outputs[0], N["Material Output"].inputs[0])
    bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=r*1.3); o = obj("scorch", bm, material("scorch", b), False); o.location = (c[0], c[1], .03)

def s09():      # a moment after the fuse ran out
    sky(clouds=.6, seed=4); sun((48, 0, -30), 3.9); studs("#C3CAD6", 0, 400, 2.0); cam = camera((0, -12.4, 4.6), (0, 0, 3.25), 46); scorch((0, .3), 9.5)
    a = P("o1", "blank", burnt=1.0, tint="#1C1A1E"); a.pose((0, 0, 3), (0, 0, 180), armL=(4, 7, 0), armR=(4, -7, 0), legL=(0, 5, 0), legR=(0, -5, 0))
    import cast; rope = cast.tube([(1.62, -.45, 1.9), (1.7, -.6, 1.4), (1.95, -.62, 1.0), (1.85, -.5, .55)], .10, .10, (0, 1, 0), 8, False); obj("rope", rope, flat("rope", "#4A3A30", 0, .9)); 
    shards((0, .5, .1), 26, 2.2, 6.5, .55, [flat("deb", "#2B3350"), flat("deb", "#3A3A42"), flat("deb", "#C7922C")], 9, .5, (0, 0, 1), 91)
    for o in bpy.data.objects:
        if o.name.startswith("shard"): o.location.z = .12
    a = P("o3", "side"); a.pose((-6.2, 5.2, 3), (4, 0, 200), armL=(0, 6, 0), armR=(0, -6, 0), neck=(0, 0, -30)); a = P("o2", "scream"); a.pose((6.3, 5.0, 3), (6, 0, 160), armL=(150, -28, 0), armR=(150, 28, 0), bAL=60, bAR=60, neck=(0, 0, 14)); a = P("noobB", "happy"); a.pose((10.8, 10, 3), (0, 0, 150), armL=(0, 0, 0), armR=(95, 0, 0))
    return cam

def s10():      # lights out: one fuse, a lot of eyes
    sky("#05060C", "#070912", "#0A0D18", clouds=0, s=.25); floor("#1A1E2B", 0, 200, .5); cam = camera((.3, -9.6, 3.5), (1.5, 0, 4.2), 60)
    a = P("o1", "nervous"); a.pose((-1.0, 0, 3), (-6, 0, 170), neck=(-6, 0, -10), legL=(6, 0, 0), legR=(-6, 0, 0)); c = V((0, 1.2, 2.55)); W = a.root @ c; b = bomb(4, heat=1.1); b.place(aimed(W, (.36, -.12, 1), 150, .92)); [a.reach(n, c+V((s*1.0, .05, -.15)), pole=(s, -.6, -.4), maxs=1.4) for n, s in (("L", -1), ("R", 1))]
    tip = W+V((.62, -.35, 2.35)); point(tip+V((0, -.35, .15)), 330, .12, "#FFB054"); lamp((-3, -9, 2.5), W, 60, 2, "#FF9A4A"); lamp((-7, 6, 7), (0, 0, 3), 200, 3, "#5B86FF"); rnd = random.Random(4)
    for i, (x, y, w, h) in enumerate(((-8.2, 7, "b1", "team"), (-5.2, 9.5, "b2", "melon"), (4.6, 6.4, "b4", "team"), (8.2, 8.6, "b3", "kiln"), (1.2, 10.5, "noobB", "team"), (-10.5, 12, "b6", "team"), (12.4, 13, "b5", "tempest"), (5.4, 13.5, "b7", "team"), (-1.8, 14, "b1", "team"))):
        q = P(w, "eyes", eyes=1.5); q.pose((x, y, 3+rnd.uniform(-.2, .25)), (-6, 0, 180-math.degrees(math.atan2(x, 9))*-.7), neck=(0, 0, 0)); raised(q, h, CYAN)
    return cam

def s11():      # full stretch at the ring, last second
    sky("#3B84DE", "#8CC4F2", "#CFE6F6", clouds=.5, seed=7); sun((50, 0, -30), 3.9); court(27, Matrix.Identity(4)); cam = camera((.4, -20.5, 3.4), (.5, 0, 4.0), 45, 2.5)
    goal("blue", Matrix.Translation((5.2, -4.4, 0)) @ Matrix.Rotation(radians(180), 4, "Z"), 2)
    a = P("o1", "grit"); a.pose((.2, 0, 4.0), (0, -68, 188), armL=(0, 28, 0), legL=(8, 6, 0), legR=(-16, -10, 0), bLL=20, bLR=48, neck=(0, 34, -4)); c = V((.95, .1, 6.7)); b = bomb(2); b.place(aimed(a.root @ c, (-.35, 0, 1), 200, .92))
    a.reach("R", c+V((.15, 0, -1.05)), pole=(1, 0, 0), maxs=1.5); a.reach("L", c+V((-1.0, .2, -.35)), pole=(-1, -.3, 0), maxs=1.55)
    q = P("b1", "yell"); q.pose((-6.0, .8, 3.0), (0, -56, 192), armR=(176, -10, 0), armL=(165, 18, 0), legL=(26, 6, 0), legR=(-20, -8, 0), bLL=40, bLR=30, neck=(0, 28, -8))
    q = P("b4", "scream"); q.pose((-10.6, 6, 3.1), (-20, 0, -110), **RUN(1), armL=(70, 0, 0), armR=(-40, 0, 0), bAL=60, neck=(0, 0, -40))
    return cam

def s12():      # the team talk
    sky("#C9D3E6", "#C9D3E6", "#C9D3E6", clouds=0, s=.42); cam = camera((.9, -10.6, 6.6), (.7, 6, 5.75), 56); floor("#7C8AA5", 0, 90, .55); W = flat("wall", "#DDE3EC", 0, .9, hero=0)
    o = obj("wall", rbox((60, .5, 24), .02, 1), W, False); o.location = (0, 9.6, 12); lk = flat("lock", "#F0803C", 0, .6, hero=0); lk2 = flat("lock", "#2F3B5C", 0, .7, hero=0)
    for i in list(range(-7, -2))+list(range(4, 9)):
        o = obj("locker", rbox((1.9, 1.2, 8.4), .05, 2), lk, True, 30); o.location = (i*1.98+.6, 8.7, 4.2)
        for z in (6.9, 7.25, 7.6): o = obj("vent", rbox((1.0, .04, .12), .01, 1), lk2, False); o.location = (i*1.98+.6, 8.08, z)
        o = obj("hnd", rbox((.12, .14, .6), .02, 1), lk2, False); o.location = (i*1.98+1.2, 8.05, 4.4)
    fr = obj("frame", rbox((10.4, .2, 6.6), .06, 2), flat("fr", "#A9B2C2", .4, .4, hero=0), True, 30); fr.location = (.2, 8.55, 7.9)
    def b(m, nt, p): im = nt.nodes.new("ShaderNodeTexImage"); im.image = img(os.path.join(TEX, "plan.png")); uv = nt.nodes.new("ShaderNodeUVMap"); nt.links.new(uv.outputs[0], im.inputs[0]); nt.links.new(im.outputs[0], p.inputs["Base Color"]); p.inputs["Roughness"].default_value = .35
    card(material("plan", b), (.2, 8.42, 7.9), (10.0, 6.2), rot=(90, 0, 0)); lamp((-2, -2, 14), (0, 5, 3), 1500, 7, "#FFF2DD"); lamp((9, -8, 9), (0, 4, 3), 700, 5, "#E8F0FF")
    a = P("suit", "yell"); a.pose((7.6, 6.2, 4.3), (0, 0, 156), legL=(4, 4, 0), legR=(-4, -4, 0), neck=(0, 0, 18), armL=(20, 12, 0), bAL=60); h = hammer("team", ORANGE); grip(a, h, (6.1, 5.9, 5.6), (-.88, .12, .46), (0, 1, .3), .7, hands=(("R", -.6),), world=True)
    for x, w, r, f in ((-3.9, "o3", 0, "blank"), (-1.3, "o2", 4, "smile"), (1.35, "noobO", 180, "nervous"), (4.0, "o1", -3, "smile")):
        q = P(w, f); turned = r == 180; q.pose((x, 1.2, 2.62), (0, 0, 0 if turned else r), legL=(86, 0, 0), legR=(86, 0, 0), bLL=84, bLR=84, armL=(24, 0, 0), armR=(24, 0, 0), neck=(0, 0, 152) if turned else (8, 0, r))
    o = obj("bench", rbox((12, 1.5, .3), .06, 2), flat("bench", "#C58A4E", 0, .6), True, 30); o.location = (0, 1.1, 1.45); 
    for x in (-5, 5): o = obj("bl", rbox((.4, 1.2, 1.4), .04, 1), lk2, False); o.location = (x, 1.1, .7)
    return cam

def s13():      # you, a hammer, and someone who has just noticed
    sky(clouds=.75, seed=12); sun((50, 0, 34), 3.9); court(20); cam = camera((0, -7.5, 5.6), (0, 3, 4.15), 74, 2); goal("orange", Matrix.Translation((-1.5, 44, 0)) @ Matrix.Rotation(radians(-90), 4, "Z"), 2)
    h = hammer("tempest", CYAN); z = V((.10, .30, .95)).normalized(); y = V((-.75, .62, -.1)); y = (y-z*y.dot(z)).normalized(); M = Matrix.Translation((1.72, -3.75, 4.02)) @ Matrix((y.cross(z), y, z)).transposed().to_4x4() @ Matrix.Diagonal((.47, .47, .47, 1)); h.place(M)
    povarm(M @ V((0, .1, -.1)), (3.3, -6.6, 2.9), BROWN, "blue1_arm", .62); povarm(M @ V((0, .1, -1.5)), (-.3, -6.4, 2.2), BROWN, "blue1_arm", .62)
    a = P("noobO", "scream"); c = V((2.05, .35, 3.35)); a.pose((-1.9, 2.5, 3.6), (-14, 0, 14), **RUN(1, .95), neck=(2, 0, -172), armL=(95, 40, 0), bAL=30); b = bomb(8); b.place(aimed(a.root @ c, (.1, .1, 1), 200, .9)); a.reach("R", c+V((-.1, .15, -.95)), pole=(.6, -1, -.2), maxs=1.4)
    for w, f, x, y, z, s, h in (("o2", "scream", 6.6, 15, 3.4, -1, "team"), ("o3", "nervous", -9.5, 14, 3.4, 1, "team")): q = P(w, f); q.pose((x, y, z), (-10, 0, 180), **RUN(s)); raised(q, h, ORANGE)
    return cam
def s14():      # Stadium Frank, seen from the wrong end
    sky("#2AA7A0", "#5CCFC2", "#C6F2E4", clouds=0); sun((46, 0, -34), 4.0); studs("#F6C445", 0, 400, 2.0); cam = camera((.2, -15.4, 3.3), (.3, 0, 5.65), 56, 3)
    a = P("suit", "smirk"); a.pose((-3.3, 0, 3), (0, 0, 164), legL=(4, 4, 0), legR=(-4, -4, 0), armL=(0, 10, 0), neck=(0, 0, -6)); c = V((1.95, .55, 2.6)); b = bomb(8); b.place(aimed(a.root @ c, (-.12, 0, 1), 150, .72)); a.reach("R", c+V((.1, .1, -.72)), pole=(.6, -1, -.2), maxs=1.3)
    q = P("noobO", "evil"); q.pose((4.2, 1.6, 5.0), (-12, -14, 128), legL=(58, 0, 0), legR=(-30, 0, 0), bLL=70, bLR=60, neck=(-4, 0, 26)); grip(q, hammer("hotdog", ORANGE), (2.75, -.3, 4.75), (-.74, -.08, .62), (-.62, 0, -.74), 1.6, world=True, hands=(("R", -.7), ("L", -1.8)))
    return cam

def s15():      # the pile
    sky(clouds=.7, seed=14); sun((46, 0, -32), 3.9); court(26); cam = camera((-.2, -17.4, 3.0), (1.0, 0, 5.75), 62); rnd = random.Random(21)
    L = [("b1", "grit", -4.7, -1.6, .75, -80, 196), ("o2", "ko", 3.9, -1.7, .75, -82, 166), ("b4", "yell", -.5, -2.1, .75, -80, 184), ("o3", "ko", -6.4, .9, .8, -86, 100), ("b5", "ko", 6.0, .6, .8, 88, 80), ("b2", "scream", -2.9, -.9, 2.05, -72, 205), ("o4", "cry", 2.1, -.9, 2.1, -72, 160), ("b3", "ko", -.3, .6, 2.6, 92, 262), ("noobB", "scream", -1.6, -.3, 3.6, -64, 190), ("o5", "blank", 1.7, -.1, 3.5, -70, 172), ("b6", "yell", .1, .5, 4.9, -66, 184)]
    for w, f, x, y, z, t, r in L:
        a = P(w, f); j = lambda k: rnd.uniform(-k, k); a.pose((x, y, z), (t+j(5), j(16), r+j(8)), armL=(95+j(55), 20+j(25), 0), armR=(95+j(55), -20+j(25), 0), legL=(j(35), 8, 0), legR=(j(35), -8, 0), bAL=rnd.uniform(0, 70), bAR=rnd.uniform(0, 70), bLL=rnd.uniform(0, 70), bLR=rnd.uniform(0, 60), neck=(62 if t < 0 else -20, 0, j(18)))
    povarm((.75, -.1, 7.9), (.45, .3, 5.0), YELLOW); b = bomb(6); b.place(aimed((.82, -.15, 9.0), (.16, -.1, 1), 200, .92))
    a = P("o1", "smile"); a.pose((8.7, -1.0, 3), (0, 0, 196), armR=(0, -8, 0), legL=(3, 3, 0), legR=(-3, -3, 0)); grip(a, hammer("team", ORANGE), (1.8, .5, 2.9), (.36, .1, 1), (-.5, 1, 0), .74, hands=(("R", 0),), poles={"R": (.4, -1, -.2)})
    return cam

SIZE = {"04a": (1000, 1080), "04b": (1000, 1080)}
if __name__ == "__main__":
    for n in [a for a in sys.argv[sys.argv.index("--")+1:] if ("s"+a) in globals()]:
        reset(); T._ONCE.clear(); globals()["s"+n](); shot("n"+n, arg("--spp", 48), arg("--pct", 100), normals=n == "06", size=SIZE.get(n, (1920, 1080)))
