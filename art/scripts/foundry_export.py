"""Export the Foundry decor for Roblox, one FBX per collection (art/exports/foundry/BR_Foundry_<Collection>.fbx).
Rebuilds the scene with foundry.build(), converts the "THE FOUNDRY" sign text to meshes, drops the floor graphics the
code-built pitch already draws (halfway line, centre ring), and names every object "<name>__<look>" so
src/server/ArtAssets.luau can restore its colour and material (the Roblox importer drops materials).
Usage: blender -b -P foundry_export.py"""
import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from brlib import *
import foundry

COLLECTIONS = ("Decor_Floor", "Decor_Walls", "Decor_Machinery", "Landmark_CrucibleCore")
SKIP = {"DF_Halfway", "DF_SpawnRing"}  # World.luau already draws these (Halfway, CentreRing)

def look_of(material_name, M):
    for k, m in M.items():
        if m.name == material_name:
            return k
    raise RuntimeError("no look for material " + material_name)

def text_to_mesh(o):
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
    me.name = o.name
    n = bpy.data.objects.new(o.name, me); n.matrix_world = o.matrix_world.copy()
    for c in o.users_collection:
        c.objects.link(n)
    bpy.data.objects.remove(o)
    # bake the transform into the mesh so the object frame is like the rest (location only)
    loc = n.matrix_world.to_translation()
    me.transform(n.matrix_world); me.transform(Matrix.Translation(-loc))
    n.matrix_world = Matrix.Translation(loc)
    return n

def run():
    M, _ = foundry.build()
    for o in list(bpy.data.objects):
        if o.type == 'FONT':
            text_to_mesh(o)
    out = os.path.join(ROOT, "exports", "foundry")
    total = 0
    for cname in COLLECTIONS:
        objs = []
        for o in list(bpy.data.collections[cname].all_objects):
            if o.type != 'MESH':
                continue
            if o.name in SKIP:
                bpy.data.objects.remove(o); continue
            o.name = o.name + "__" + look_of(o.data.materials[0].name, M)
            objs.append(o)
        tris = stats(objs); total += tris
        lo = Vector((1e9,) * 3); hi = Vector((-1e9,) * 3)
        for o in objs:
            for v in o.data.vertices:
                w = o.matrix_world @ v.co
                lo = Vector(map(min, lo, w)); hi = Vector(map(max, hi, w))
        c = (lo + hi) / 2; sz = hi - lo
        # Roblox axes: (x, z, -y)
        print(f"BOUNDS {cname}: centre=Vector3.new({c.x:.3f}, {c.z:.3f}, {-c.y:.3f}) size=Vector3.new({sz.x:.3f}, {sz.z:.3f}, {sz.y:.3f}) minZ={lo.z:.2f}")
        p = os.path.join(out, f"BR_Foundry_{cname}.fbx")
        export_fbx(p, objs)
        print(f"EXPORT {cname}: {len(objs)} objects, {tris} tris -> {p}")
    print("EXPORT total tris", total)
    save(os.path.join(ROOT, "blender", "foundry_export.blend"))

if __name__ == "__main__":
    run()
