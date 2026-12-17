"""The Barricade: a deployable steel blast wall (Config.Abilities.barricade). Local frame: centre of the
wall on the floor at the origin, width along X (Width = 22), thin along Y (the collision is Depth = 1),
up Z. It stands Height = 8 above the floor and runs Sunk = 2 below it, so it shows no gap on a ramp.
The server's invisible Part is the collision; this is display only (server/ArtAssets, Abilities).
Team colour: BR_Barricade_Hazard (paint) and *Glow parts (glow). Symmetric front and back.
Usage: blender -b -P barricade.py"""
import sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
from brlib import *
import bmesh

W, H, SUNK = 22.0, 8.0, 2.0   # Config.Abilities.barricade Width, Height, Sunk
POST_X = W / 2 - 0.7          # end-post centres
PANEL_W = 2 * POST_X - 1.2    # between the posts
FACE = 0.35                   # panel half-depth


def prism(pts, y0, y1):
    """A 2D polygon in the XZ plane extruded through y0..y1."""
    bm = bmesh.new()
    a = [bm.verts.new((x, y0, z)) for x, z in pts]
    b = [bm.verts.new((x, y1, z)) for x, z in pts]
    bm.faces.new(a[::-1]); bm.faces.new(b)
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((a[i], a[j], b[j], b[i]))
    return bm


def build(team="orange"):
    reset(); M = lib(); C = coll("Barricade_" + team)
    D = coll("Decor", C); G = coll("GameplayRef", C)
    paint, glow = M["paint_" + team], M["glow_" + team]
    plate = mat("BR_DiamondPlate", PAL["steel"], 0.7, 0.35)
    P = []
    # ---- main panel: riveted plate, sunk below the floor, with a dark skirt line at the floor
    P.append(finish(box((PANEL_W, 2 * FACE, H - 0.6 + SUNK), loc=(0, 0, (H - 0.6 - SUNK) / 2), bevel=0.05, seg=1),
                    "BR_Barricade_Plate", plate, D))
    band0 = H - 1.95                                    # the hazard band's bottom
    rib_z = [0.35 + k * (band0 - 0.6) / 3 for k in range(4)]   # horizontal ribs; the top one under the band
    bays = max(2, round(PANEL_W / 3.2))
    stiff_x = [-PANEL_W / 2 + PANEL_W * k / bays for k in range(1, bays)]
    ribs = []
    for s in (-1, 1):
        y = s * (FACE + 0.08)
        for z in rib_z:
            ribs.append(box((PANEL_W, 0.18, 0.32), loc=(0, y, z), bevel=0.05, seg=1))
        for x in stiff_x:   # vertical stiffeners
            ribs.append(box((0.4, 0.2, rib_z[-1] - rib_z[0]), loc=(x, y, (rib_z[0] + rib_z[-1]) / 2), bevel=0.06, seg=1))
    P.append(finish(merge(*ribs), "BR_Barricade_Ribs", M["dark"], D))
    # rivets beside each rib/stiffener crossing and at the panel ends
    riv = []
    for s in (-1, 1):
        for x in [-PANEL_W / 2 + 0.4] + [x + 0.32 for x in stiff_x] + [PANEL_W / 2 - 0.4]:
            for z in rib_z:
                riv.append(cyl(0.12, 0.12, loc=(x, s * (FACE + 0.22), z), rot=(math.pi / 2, 0, 0), verts=8))
    P.append(finish(merge(*riv), "BR_Barricade_Rivets", M["brushed"], D))
    # ---- hazard band near the top: dark backing with slanted team-colour stripes, both faces
    z0, z1 = band0, band0 + 0.9
    back = [box((PANEL_W, 0.14, z1 - z0), loc=(0, s * (FACE + 0.05), (z0 + z1) / 2)) for s in (-1, 1)]
    P.append(finish(merge(*back), "BR_Barricade_HazardBack", M["dark"], D))
    stripes = []
    sw, slant, step = 0.5, 0.5, 1.1
    x = -PANEL_W / 2 + 0.15
    while x + sw + slant <= PANEL_W / 2 - 0.1:
        pts = [(x, z0 + 0.06), (x + sw, z0 + 0.06), (x + sw + slant, z1 - 0.06), (x + slant, z1 - 0.06)]
        for s in (-1, 1):
            stripes.append(prism(pts, s * (FACE + 0.12) - 0.03, s * (FACE + 0.12) + 0.03))
        x += step
    P.append(finish(merge(*stripes), "BR_Barricade_Hazard", paint, D))
    # ---- top rail (warm-white cap) with a glow line along both faces
    P.append(finish(box((PANEL_W + 0.2, 2 * FACE + 0.35, 0.55), loc=(0, 0, H - 0.6 + 0.275), bevel=0.12, seg=2),
                    "BR_Barricade_TopRail", M["paint_white"], D))
    tg = [box((PANEL_W - 0.4, 0.06, 0.14), loc=(0, s * (FACE + 0.2), H - 0.6 + 0.12)) for s in (-1, 1)]
    P.append(finish(merge(*tg), "BR_Barricade_TopGlow", glow, D))
    # ---- end posts: hydraulic columns with caps, glow strips facing out front and back, and floor feet
    posts, caps, feet, pglow, rams = [], [], [], [], []
    for sx in (-1, 1):
        px = sx * POST_X
        posts.append(box((1.3, 1.3, H + SUNK + 0.1), loc=(px, 0, (H + 0.1 - SUNK) / 2), bevel=0.15, seg=2))
        caps.append(box((1.5, 1.5, 0.35), loc=(px, 0, H + 0.2), bevel=0.1, seg=2))
        feet.append(prism([(px - 0.75, 0), (px + 0.75, 0), (px + 0.75, 0.25), (px - 0.75, 0.55)], -1.05, 1.05))
        for s in (-1, 1):
            pglow.append(box((0.22, 0.06, H - 1.6), loc=(px, s * 0.68, (H - 1.6) / 2 + 0.7)))
            # piston rods on the outer face of each post
            rams.append(cyl(0.16, H - 0.9, loc=(px + sx * 0.72, s * 0.35, (H - 0.9) / 2 + 0.25), verts=10))
            rams.append(cyl(0.28, 1.1, loc=(px + sx * 0.72, s * 0.35, 0.6), verts=10, bevel=0.05, seg=1))
    P.append(finish(merge(*posts), "BR_Barricade_Posts", M["dark"], D))
    P.append(finish(merge(*caps), "BR_Barricade_PostCaps", M["steel"], D))
    P.append(finish(merge(*feet), "BR_Barricade_Feet", M["dark"], D))
    P.append(finish(merge(*pglow), "BR_Barricade_PostGlow", glow, D))
    P.append(finish(merge(*rams), "BR_Barricade_Rams", M["brushed"], D))
    # ---- gameplay reference: the server's collision box and the floor
    ref = finish(box((W, 1.0, H + SUNK), loc=(0, 0, (H - SUNK) / 2)), "REF_Collision", M["glass"], G)
    ref.display_type = 'WIRE'; ref.hide_render = True
    finish(box((40, 40, 0.2), loc=(0, 0, -0.1)), "REF_Floor", M["floor"], G)
    return P


def run():
    out = os.path.join(ROOT, "renders", "barricade"); os.makedirs(out, exist_ok=True)
    P = build("orange")
    dec = [o for o in bpy.data.collections["Decor"].all_objects if o.type == 'MESH']
    print("BARRICADE tris", stats(dec))
    world("#4A3A6A", "#141826", 0.8)
    sun((52, 0, 120), 2.5)
    area((10, -12, 12), (0, 0, 3), 5000, 14, (1, 0.92, 0.85), "Key")
    save(os.path.join(ROOT, "blender", "barricade.blend"))
    export_fbx(os.path.join(ROOT, "exports", "barricade", "BR_Barricade.fbx"), dec)
    shots = []
    for name, loc in (("front", (13, -24, 6.5)), ("side", (-20, -13, 4.5))):
        cam = camera(loc, (0, 0, 3.5), 45, "Cam_" + name)
        p = os.path.join(out, f"barricade_{name}.png"); render(p, cam, (960, 600), 32); shots.append(p)
    print("RENDERS", shots)


if __name__ == "__main__":
    run()
