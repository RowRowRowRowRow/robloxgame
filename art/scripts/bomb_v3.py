"""Bomb v3 "Slowburn" (docs/handoff/bomb-v3.md). An ink ball, 2.6 studs across and centred on the origin, with one fat
fuse wound round it: 12 separate segments the game darkens as the fuse burns.
Stills: blender -b --factory-startup -P art/scripts/bomb_v3.py            -> art/renders/bomb_v3/*.png
Game:   HV_GAME=1 blender -b --factory-startup -P art/scripts/bomb_v3.py  -> art/exports/bomb/v3/bomb.glb + bomb.json"""
import sys, json
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from hammer_v2_kit import *
ART = Path(__file__).resolve().parents[1]
R, TURNS, SEGS = 1.3, 2.5, 12
LAT0, LAT1 = -66, 66                 # the band of latitude the winding covers
PITCH = (LAT1-LAT0)/(TURNS+1)
TILT = Matrix.Rotation(radians(-15), 4, "Y")   # the winding, collar and tail lean together

def on(lat, phi, r=R):
    a, b = radians(lat), radians(phi); return Vector((r*cos(a)*cos(b), r*cos(a)*sin(b), r*sin(a)))

def lean(bm): bmesh.ops.transform(bm, matrix=TILT, verts=bm.verts); return bm

def spline(P, k=7):
    P = [Vector(p) for p in P]; out = []
    for i in range(len(P)-1):
        a, b, c, d = P[max(i-1, 0)], P[i], P[i+1], P[min(i+2, len(P)-1)]
        for j in range(k):
            t = j/k; out.append(.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    return out+[P[-1]]

# ---------------------------------------------------------------- pieces
def shell(half=8.5, depth=.24):
    """The ball, meshed along the winding so the channel's edges stay crisp. half: channel half width in degrees."""
    n = 36 if GAME else 72; N = int(n*TURNS); bm = bmesh.new(); lay = edge_layer(bm); m = PITCH/2
    # (degrees across one pitch, share of the depth, is a bevel)
    row = [(0, 0), (m-half-3, 0), (m-half-1.2, .1), (m-half, .38), (m-half+1.8, .85), (m-half+4.5, 1), (m+half-4.5, 1), (m+half-1.8, .85), (m+half, .38), (m+half+1.2, .1), (m+half+3, 0), (PITCH, 0)]
    grid = []
    for i in range(N+1):
        phi = 360*i/n; base = LAT0+PITCH*phi/360
        ends = min(1, min(i, N-i)/(n*.06))
        grid.append([bm.verts.new(on(base+s, phi, R-depth*k*ends)) for s, k in row])
    for a, b in zip(grid, grid[1:]):
        for j in range(len(row)-1):
            f = bm.faces.new((a[j], b[j], b[j+1], a[j+1])); f[lay] = 1 if j in (1, 2, 8, 9) else 0
    for top in (False, True):        # caps, from the winding's last edge to the pole
        steps = 5; cols = []
        for i in range(n+1):
            phi = 360*i/n+(360*(TURNS-1) if top else 0); e = LAT0+PITCH*phi/360+(PITCH if top else 0); pole = 89.5 if top else -89.5
            cols.append([bm.verts.new(on(e+(pole-e)*j/steps, phi)) for j in range(steps+1)])
        for a, b in zip(cols, cols[1:]):
            for j in range(steps): bm.faces.new((a[j], b[j], b[j+1], a[j+1]))
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-4)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges[:], dist=1e-4)
    for f in bm.faces:
        f.normal_update()
        if f.normal.dot(f.calc_center_median()) < 0: f.normal_flip()
    return lean(bm)

def segments(thick=.135, gap=.09):
    """Equal lengths of fuse, first = top (the end that burns first)."""
    k = 720; path = []
    for i in range(k+1):
        t = 1-i/k; t = .025+t*.95; phi = 360*TURNS*t
        path.append(on(LAT0+PITCH*phi/360+PITCH/2, phi, R-.1))
    d = [0]
    for a, b in zip(path, path[1:]): d.append(d[-1]+(b-a).length)
    def at(s):
        lo = max(0, min(k-1, next((i for i in range(k) if d[i+1] >= s), k-1))); return path[lo].lerp(path[lo+1], (s-d[lo])/(d[lo+1]-d[lo]))
    L = d[-1]/SEGS; out = []
    for i in range(SEGS):
        a, b = i*L+gap/2, (i+1)*L-gap/2; n = max(5, int((b-a)/(.2 if GAME else .08)))
        s = [a, a+.03, a+.09]+[a+.09+(b-a-.18)*j/n for j in range(1, n)]+[b-.09, b-.03, b]
        w = [.55, .86, 1]+[1]*(n-1)+[1, .86, .55]
        P = [at(x) for x in s]; f = lambda t, w=w: thick*w[int(round(t*(len(w)-1)))]
        out.append((at((a+b)/2), lean(tube(P, f, 10, up=P[len(P)//2]))))
    return out

TAIL = [(0, 0, 1.4), (0, 0, 1.66), (.05, .02, 1.92), (.26, .05, 2.14), (.56, .06, 2.16), (.82, .03, 2.06), (1.08, 0, 2.14), (1.2, 0, 2.32)]

def rope(P, r=.085, off=.078, twist=3.2, strands=3):
    out = []
    for s in range(strands):
        Q = []
        for i, p in enumerate(P):
            d = (P[min(i+1, len(P)-1)]-P[max(i-1, 0)]).normalized(); a = Vector((0, 1, 0)); a = (a-d*a.dot(d)).normalized(); b = d.cross(a)
            t = 2*pi*(s/strands+twist*i/(len(P)-1)); Q.append(p+(a*cos(t)+b*sin(t))*off)
        out.append(lean(tube(Q, r, 7, up=(0, 1, 0))))
    return out

def bomb(r):
    r.off = Vector((0, 0, 0))
    r.add(None, "paint", ("#171930", "#363C66"), shell(), edge=1.9)
    # Collar: a stepped gold crown nut, sitting on the ball where the winding ends.
    r.add(None, "metal", GOLD, lean(lathe(fillet([(0, 1.02), (.62, 1.02), (.66, 1.2), (.56, 1.3), (.46, 1.33), (.46, 1.5), (.38, 1.58), (.2, 1.58), (.2, 1.46), (0, 1.46)], [0, 0, .05, .05, .04, .05, .05, .03, 0, 0], 2), 32)))
    r.add(None, "paint", INK, lean(torus(.47, .035, (0, 0, 1.345), major=30)))
    for i in range(6):
        a = radians(60*i+30); r.add(None, "metal", GOLD, lean(aim(drum(.07, .07, .02, 6), (.565*cos(a), .565*sin(a), 1.285), (cos(a)*.5, sin(a)*.5, 1))))
    r.add(None, "soft", ("#D9BF98", "#FFF3DC"), *rope(spline(TAIL, 3 if GAME else 6)))
    # Grips: rubber-edged ivory pads that strap the fuse down where the hands go.
    for s in SIDES:
        n = Vector((s, 0, 0))
        r.add(None, "rubber", "#1B1D29", aim(lathe(fillet([(0, 0), (.5, 0), (.5, .16), (.42, .24), (0, .24)], [0, 0, .06, .04, 0], 2), 30), n*1.12, n))
        r.add(None, "paint", IVORY, aim(lathe(fillet([(0, .1), (.43, .1), (.43, .25), (.34, .31), (0, .33)], [0, 0, .06, .08, 0], 2), 30), n*1.12, n))
        for z, w in ((-.17, .42), (0, .56), (.17, .42)):   # finger ribs, so the pad reads as a grip and not an eye
            r.add(None, "rubber", "#2A2D45", box((.09, w, .075), (s*1.45, 0, z), bev=.03, seg=2))
    r.add(None, "paint", IVORY, lathe(fillet([(.3, -1.18), (.3, -1.3), (.52, -1.3), (.6, -1.1), (.5, -1.1)], [0, .03, .05, .03, 0], 2), 32))
    for i, (c, bm) in enumerate(segments()):
        w = r.pivot(f"seg{i+1:02d}", TILT @ c); r.add(w, "glow", ("#FF9E1A", "#FFC83D"), bm)
    tip = TILT @ (Vector(TAIL[-1])+Vector((.06, 0, .12))); r.pivot("spark", tip)
    r.add("spark", "glow", "#FFD66B", star(4, .4, .15, .26, tip), xf(star(4, .27, .12, .2, turn=45), tip))

# ---------------------------------------------------------------- output
def game():
    out = ART/"exports/bomb/v3"; out.mkdir(parents=True, exist_ok=True)
    br.reset(); r = Rig("bomb"); bomb(r); st = r.build(out/"bomb.glb"); parts = []
    rb = lambda v: [round(v.x, 4), round(v.z, 4), round(-v.y, 4)]
    for o in bpy.context.scene.objects:
        if o.type != "MESH": continue
        w = [o.matrix_world @ v.co for v in o.data.vertices]; o.data.calc_loop_triangles()
        lo = Vector([min(p[i] for p in w) for i in range(3)]); hi = Vector([max(p[i] for p in w) for i in range(3)]); s = hi-lo
        parts.append(dict(name=o.name, tris=len(o.data.loop_triangles), at=rb((lo+hi)/2), size=[round(s.x, 4), round(s.z, 4), round(s.y, 4)]))
    piv = {n: dict(at=rb(l)) for n, (l, _, _) in r.piv.items()}
    (out/"bomb.json").write_text(json.dumps(dict(parts=sorted(parts, key=lambda p: p["name"]), pivots=piv, tris=st["tris"]), indent=1))
    v = lambda a: "v(" + ", ".join(f"{x:.4g}" if x else "0" for x in a) + ")"
    L = ["--!strict", "-- Generated by art/scripts/bomb_v3.py: do not edit. Where every part of the bomb sits, from the ball's centre (studs,",
         "-- 2.6-stud ball, front -Z). seg01 to seg12 are the fuse, in the order they burn.", "local v = Vector3.new", "",
         "local rig: { parts: { [string]: { at: Vector3, size: Vector3 } } } = {", "\tparts = {"]
    L += [f"\t\t{p['name']} = {{ at = {v(p['at'])}, size = {v(p['size'])} }}," for p in sorted(parts, key=lambda p: p["name"])]
    (ART.parent/"src/shared/BombRig.luau").write_bytes("\r\n".join(L+["\t},", "}", "", "return rig", ""]).encode())
    print("GAME", st, len(parts))

LOOK = dict(metal=(1, .25), paint=(.05, .32), soft=(0, .75), rubber=(0, .7))
def shade():
    for name in ("metal", "paint", "soft", "rubber", "glow", "burnt"):
        m = bpy.data.materials.get(name) or bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear()
        b = nt.nodes.new("ShaderNodeBsdfPrincipled"); o = nt.nodes.new("ShaderNodeOutputMaterial"); nt.links.new(b.outputs[0], o.inputs[0])
        if name == "burnt": b.inputs["Base Color"].default_value = br.hexc("#3A3550"); b.inputs["Roughness"].default_value = .8; continue
        a = nt.nodes.new("ShaderNodeVertexColor"); a.layer_name = "Col"; nt.links.new(a.outputs[0], b.inputs["Base Color"])
        if name == "glow":
            nt.links.new(a.outputs[0], b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = .75
        else: b.inputs["Metallic"].default_value, b.inputs["Roughness"].default_value = LOOK[name]

def stills():
    out = ART/"renders/bomb_v3"; out.mkdir(parents=True, exist_ok=True)
    sc = br.reset(); r = Rig("bomb"); bomb(r); print("STILLS", r.build(out/"bomb.glb")); (out/"bomb.glb").unlink(); shade()
    bpy.ops.mesh.primitive_plane_add(size=400, location=(0, 0, -1.3)); g = bpy.data.materials.new("ground"); g.use_nodes = True
    g.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = br.hexc("#5C6AA8"); bpy.context.object.data.materials.append(g)
    br.world("#A9BBF2", "#4A4384", .7); t = Vector((0, 0, .3))
    br.area((5, 4, 7), t, 520, 4); br.area((-6, 3, 3), t, 260, 3, (.75, .8, 1)); br.area((-3, -6, 5), t, 380, 3, (1, .75, .85)); br.area((5, -5, 4), t, 260, 3)
    sc.render.engine = "CYCLES"; sc.cycles.samples = 32; sc.cycles.use_denoising = True; sc.view_settings.view_transform = "Standard"
    segs = sorted((o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith("seg")), key=lambda o: o.name)
    def shot(name, pos, size=520, burnt=0, fov=34):
        for i, o in enumerate(segs): o.data.materials[0] = bpy.data.materials["burnt" if i < burnt else "glow"]
        sc.render.resolution_x = sc.render.resolution_y = size; sc.camera = br.camera(pos, (0, 0, .72), fov)
        sc.render.filepath = str(out/f"{name}.png"); bpy.ops.render.render(write_still=True)
    shot("front", (0, 8.6, 2.2)); shot("side", (8.6, .6, 2.2)); shot("back", (0, -8.6, 2.2)); shot("top", (.5, 4.2, 8))
    shot("hero", (4.6, 6.8, 3.4), 900); shot("half", (4.6, 6.8, 3.4), 520, 7); shot("thumb", (3, 8, 3), 40)

if __name__ == "__main__": (game if GAME else stills)()
