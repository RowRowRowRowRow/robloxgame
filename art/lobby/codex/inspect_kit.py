"""Check the two saved files independently and render the kit sheet."""
from pathlib import Path
import bpy
D=Path(__file__).resolve().parent
bpy.ops.wm.open_mainfile(filepath=str(D/'RushTerminal.blend'),load_ui=False)
assert len([o for o in bpy.context.scene.objects if o.type=='CAMERA'])==12
assert len(bpy.data.collections['Anchors'].objects)==7
bpy.ops.wm.open_mainfile(filepath=str(D/'TerminalKit.blend'),load_ui=False)
sc=bpy.context.scene
print(sc.name,sc.camera,flush=True)
mods=[ob.instance_collection for ob in sc.objects if ob.instance_collection]
assert len(mods)>=15 and all(m.asset_data and len(m.objects) for m in mods)
(D/'modules.txt').write_text('\n'.join(sorted(m.name for m in mods)))
from mathutils import Vector
cam=sc.camera
cam.location=(15,-160,75)
cam.rotation_euler=(-cam.location).to_track_quat('-Z','Y').to_euler()
cam.data.ortho_scale=137
bpy.context.view_layer.update()
for i,ob in enumerate(sorted([o for o in sc.objects if o.instance_collection],key=lambda o:o.name)):
    vs=[cam.matrix_world.inverted().to_3x3() @ (o.matrix_world @ Vector(corner)) for o in ob.instance_collection.objects for corner in o.bound_box]
    middle=Vector([(min(v[j] for v in vs)+max(v[j] for v in vs))/2 for j in range(3)])
    col=i%5-2 if i<15 else i-16
    target=Vector((col*26,(i//5-1.5)*24,0))
    ob.location=cam.matrix_world.to_3x3()@(target-middle)
sc.render.engine='CYCLES'
sc.cycles.samples=3;sc.cycles.max_bounces=1;sc.cycles.use_denoising=True
sc.render.resolution_percentage=100;sc.render.resolution_x=1200;sc.render.resolution_y=900
sc.render.filepath=str(D/'renders'/'Kit.png')
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=='VIEW_3D':
            sp=area.spaces.active;sp.overlay.show_overlays=False;sp.shading.color_type='MATERIAL';sp.region_3d.view_perspective='CAMERA'
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(D/'TerminalKit.blend'))
bpy.ops.render.render(write_still=True)
