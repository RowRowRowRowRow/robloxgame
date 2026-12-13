"""Reimport each FBX in isolation and check the Roblox mesh contract."""
from pathlib import Path
import bpy
root=Path(__file__).resolve().parents[1]
files=sorted((root/'exports').glob('*.fbx'))
assert len(files)==7
for f in files:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(f))
    objects=list(bpy.context.scene.objects)
    screens=[o for o in objects if 'Screen' in o.name]
    assert len(screens)==int(f.stem in ('Wall','Stand'))
    if f.stem.startswith('Podium'):
        assert sum(o.name.startswith(f.stem+'_Top__') for o in objects)==1
    tris=0
    bpy.context.view_layer.update()
    for o in objects:
        assert o.name.startswith(f.stem+'_') and o.name.split('__')[-1] in 'dark steel brushed paint_white paint_orange paint_blue glow_orange glow_blue glow_white glow_gold rubber void'.split()
        tris+=len(o.data.loop_triangles)
    assert tris<10000
    points=[o.matrix_world@v.co for o in objects for v in o.data.vertices]
    print('CHECK',f.stem,len(objects),tris,[(round(min(t),3),round(max(t),3)) for t in zip(*points)])
    for o in screens:
        print('PANEL',o.name,tuple(round(a,3) for a in o.dimensions))
        assert all(abs(a-b)<.001 for a,b in zip(o.dimensions,(31,.12,9)))
