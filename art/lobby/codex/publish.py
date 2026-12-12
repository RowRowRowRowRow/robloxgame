"""Material-batch the decoration. Keep editable district objects in the source scene."""
from collections import defaultdict
out=D/'exports'
out.mkdir(exist_ok=True)
bpy.context.view_layer.update()
modules=set()
for name,items in kit.items():
    c=bpy.data.collections.new('RT_'+name)
    c.asset_mark()
    modules.add(c)
    for ob,mx in items:
        cp=ob.copy();cp.matrix_world=mx;c.objects.link(cp)
gallery=bpy.data.scenes.new("Terminal Kit")
gallery.world=sc.world
for i,c in enumerate(sorted(modules,key=lambda x:x.name)):
    proxy=bpy.data.objects.new(c.name,None)
    proxy.instance_type='COLLECTION';proxy.instance_collection=c
    proxy.location=((i%5-2)*24,(i//5-1.5)*29,0)
    gallery.collection.objects.link(proxy)
for ob in sc.objects:
    if ob.type=='LIGHT':gallery.collection.objects.link(ob)
view=bpy.data.objects.new("Module View",bpy.data.cameras.new("Kit lens"));gallery.collection.objects.link(view)
view.location=(27,-155,94);b.look_at(view,(0,0,6));view.data.type='ORTHO';view.data.ortho_scale=154
gallery.camera=view
bpy.data.libraries.write(str(D/'TerminalKit.blend'),modules|{gallery},fake_user=True,compress=True)
bpy.data.scenes.remove(gallery)
report={}
def send(name,groups,origin):
    obj=[]
    batch=defaultdict(list)
    for g in groups:
        for ob in b.coll(g).objects:
            batch[ob.active_material].append(ob)
    allv=[]
    for mat,obs in batch.items():
        verts=[];faces=[]
        for ob in obs:
            mx=T(-Vector(origin))@ob.matrix_world
            me=ob.data;offset=len(verts)
            verts.extend(mx@v.co for v in me.vertices)
            me.calc_loop_triangles()
            faces.extend(tuple(i+offset for i in tri.vertices) for tri in me.loop_triangles if tri.area>1e-9)
        assert 0<len(faces)<20000,(name,mat,len(faces))
        allv.extend(verts)
        me=bpy.data.meshes.new(name+'_'+mat.name)
        me.from_pydata(verts,[],faces);me.update();me.materials.append(mat)
        assert not me.validate(),me.name
        ob=bpy.data.objects.new(me.name,me);sc.collection.objects.link(ob);obj.append(ob)
    lo=[min(v[i] for v in allv) for i in range(3)]
    hi=[max(v[i] for v in allv) for i in range(3)]
    report[name]=dict(studs=[round(hi[i]-lo[i],3) for i in (0,2,1)],minXYZ=lo,maxXYZ=hi,triangles=b.stats(obj),parts={o.name:len(o.data.polygons) for o in obj})
    print('CHECK',name,report[name]['studs'],report[name]['triangles'],len(obj),max(report[name]['parts'].values()))
    bpy.ops.object.select_all(action='DESELECT')
    for ob in obj:ob.select_set(True)
    bpy.context.view_layer.objects.active=obj[0]
    bpy.ops.export_scene.fbx(filepath=str(out/(name+'.fbx')),use_selection=True,global_scale=.01,apply_unit_scale=True,apply_scale_options='FBX_SCALE_NONE',axis_forward='-Z',axis_up='Y',object_types={'MESH'},bake_anim=False,mesh_smooth_type='EDGE',bake_space_transform=True)
    for ob in obj:bpy.data.objects.remove(ob,do_unlink=True)
for name in 'Core Crown Plaza Arena Vote Portal Legends Club Stadium Gallery Skyline Training'.split():
    send(name,[name],(-250,0,0) if name=='Training' else (0,0,0))
(D/'audit.json').write_text(json.dumps(report,indent=2))
def rgb(m):
    return ''.join('%02X'%round(255*max(0,min(1,12.92*v if v<=.0031308 else 1.055*v**(1/2.4)-.055))) for v in m.diffuse_color[:3])
(D/'palette.csv').write_text('Material,Hex,RobloxMaterial\n'+'\n'.join(m.name+',#'+rgb(m)+','+('Neon' if 'Emissive' in m.name else 'Metal' if k in (B,S,K,A,'cup') else 'SmoothPlastic') for k,m in M.items() if any(m.name in p for data in report.values() for p in data['parts'])))
bpy.ops.object.select_all(action='DESELECT')
sc.render.resolution_x=1280;sc.render.resolution_y=720
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=='VIEW_3D':
            sp=area.spaces.active;sp.overlay.show_overlays=False;sp.shading.color_type='MATERIAL';sp.region_3d.view_perspective='CAMERA'
b.save(str(D/'RushTerminal.blend'))
