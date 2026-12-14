import bpy,json
from pathlib import Path
D=Path(__file__).resolve().parent
report=json.loads((D/'audit.json').read_text())
lines=[]
for name,d in report.items():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(D/'exports'/(name+'.fbx')),global_scale=100,use_custom_normals=False)
    objs=[o for o in bpy.context.scene.objects if o.type=='MESH']
    vs=[o.matrix_world@v.co for o in objs for v in o.data.vertices]
    error=max(abs(f(v[i] for v in vs)-d[key][i]) for i in range(3) for f,key in [(min,'minXYZ'),(max,'maxXYZ')])
    faces=sum(len(o.data.polygons) for o in objs)
    line=f'{name} {len(objs)} meshes {faces} tris {error:.6f} max error'
    lines.append(line);print(line,flush=True)
    assert error<.001 and faces==d['triangles'] and all(len(o.data.polygons)==d['parts'][o.name] for o in objs)
(D/'roundtrip.txt').write_text('\n'.join(lines))
