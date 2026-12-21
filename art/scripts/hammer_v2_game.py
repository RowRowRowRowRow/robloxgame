"""Roblox build of the v2 hammers: HV_GAME=1 blender -b --factory-startup -P art/scripts/hammer_v2_game.py -- <ids...>
Writes art/exports/hammer/v2/<id>.glb (one mesh per pivot and material, named <pivot>_<material>, corner colours baked)
and <id>.json, the part and pivot table that art/scripts/hammer_v2_rigs.py turns into src/shared/HammerRigs.luau.
Everything is in Roblox axes there: shaft +Y, striking face -Z, origin at the shaft's centre."""
import os, sys, json
os.environ["HV_GAME"] = "1"
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from hammer_v2 import HAMMERS
from hammer_v2_kit import *
def extras(r):
    """Origami bird for Sky Fold's K.O.: faces the strike direction, wings hinged on its back."""
    r.shaft(); r.off = Vector((0, 0, 0)); C = ["#35e0ff", "#4f8dff", "#9a6bff", "#ff66c4", "#ffa98a"]
    def paper(where, tris, cols):
        for i, t in enumerate(tris):
            P = [Vector((z, x, y)) for x, y, z in t]; n = (P[1]-P[0]).cross(P[2]-P[0]).normalized()*.012
            for s in SIDES:
                bm = bmesh.new(); bm.faces.new([bm.verts.new(p+n*s) for p in (P if s > 0 else P[::-1])]); r.add(where, "paper", cols[i % 5], bm)
    a, b, bt, l, q = (.7, 0, 0), (-.6, 0, 0), (.05, -.5, 0), (0, .12, .28), (0, .12, -.28)
    r.pivot("body", (0, 0, 0)); r.pivot("wingL", (0, 0, 0)); r.pivot("wingR", (0, 0, 0))
    paper("body", [(a, l, bt), (b, bt, l), (a, bt, q), (b, q, bt), (a, q, l), (b, l, q), (a, (1.55, 1.05, 0), (.45, .1, .1)), (a, (1.55, 1.05, 0), (.45, .1, -.1)), ((1.55, 1.05, 0), (1.4, .85, 0), (2.05, .72, 0)), (b, (-1.75, .95, 0), (-.4, .1, .12)), (b, (-1.75, .95, 0), (-.4, .1, -.12))], C)
    for n, s in (("wingR", 1), ("wingL", -1)):
        paper(n, [((.5, 0, 0), (.05, .12, 1.25*s), (-.1, .1, 0)), ((-.5, 0, 0), (-.1, .1, 0), (.05, .12, 1.25*s)), ((.05, .12, 1.25*s), (.5, 0, 0), (-.35, -.02, 2.6*s)), ((-.5, 0, 0), (.05, .12, 1.25*s), (-.35, -.02, 2.6*s))], C if s > 0 else C[::-1])
HAMMERS["extras"] = extras
OUT = Path(__file__).resolve().parents[1]/"exports/hammer/v2"; OUT.mkdir(parents=True, exist_ok=True)
rb = lambda v: [round(v.x, 4), round(v.z, 4), round(-v.y, 4)]
for k in sys.argv[sys.argv.index("--")+1:]:
    br.reset(); bpy.data.orphans_purge(); r = Rig(k); HAMMERS[k](r); st = r.build(OUT/f"{k}.glb"); parts = []
    for o in bpy.context.scene.objects:
        if o.type != "MESH": continue
        o.data.calc_loop_triangles(); w = [o.matrix_world @ v.co for v in o.data.vertices]
        lo = Vector([min(p[i] for p in w) for i in range(3)]); hi = Vector([max(p[i] for p in w) for i in range(3)]); s = hi-lo
        col = Vector((0, 0, 0)); c = o.data.color_attributes["Col"].data
        for l in c: col += Vector(l.color[:3])
        parts.append(dict(name=o.name, tris=len(o.data.loop_triangles), at=rb((lo+hi)/2), size=[round(s.x, 4), round(s.z, 4), round(s.y, 4)], lin=[round(x/len(c), 4) for x in col]))
    piv = {n: dict(at=rb(loc), parent=parent) for n, (loc, parent, rot) in r.piv.items()}
    (OUT/f"{k}.json").write_text(json.dumps(dict(parts=sorted(parts, key=lambda p: p["name"]), pivots=piv, tris=st["tris"]), indent=1))
    print("GAME", k, st["tris"], len(parts), max(p["tris"] for p in parts))
