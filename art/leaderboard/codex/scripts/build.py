"""Bomb Rush | Headless builder. Pass concepts, proof, or final after --."""
from pathlib import Path
import sys, math
sys.dont_write_bytecode = True
root = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(root.parents[1] / 'scripts'))
import brlib as br
import bpy, bmesh
from mathutils import Vector
mode = sys.argv[-1]
sc = br.reset()
M = br.lib()
for d in ['renders','exports']:
    (root/d).mkdir(exist_ok=True)

def slab(points, y, depth, bevel=0, axis=1):
    bm = bmesh.new()
    layers = []
    for v in (y-depth/2,y+depth/2):
        row = []
        for x,z in points:
            row.append(bm.verts.new(((v,x,z),(x,v,z),(x,z,v))[axis]))
        layers.append(row)
        bm.faces.new(row)
    a,b = layers
    for i in range(len(a)):
        bm.faces.new([a[i-1],b[i-1],b[i],a[i]])
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
    br._bevel(bm,bevel,1)
    return bm

def shot(name,loc,target,width,res,samples=4,lens=48):
    cam = br.camera(loc,target,lens=lens,name=name)
    cam.data.lens=lens
    if width:
        cam.data.type='ORTHO'
        cam.data.ortho_scale=width
    br.render(str(root/'renders'/(name+'.png')),cam,res,samples)

def concepts():
    br.world('#e3ebf5','#e3ebf5')
    for i,name in enumerate(['01_Mast','02_SplitWing','03_Gantry']):
        c=br.coll(name)
        def silhouette(p,y=0,d=2,key='dark'):
            br.finish(slab(p,y,d),name,M[key],c)
        silhouette([(-16,6),(16,6),(16,16),(-16,16)])
        silhouette([(-15.5,6.5),(15.5,6.5),(15.5,15.5),(-15.5,15.5)],-1,.2,'steel')
        if i==0:
            silhouette([(-6,0),(6,0),(6,1),(3,3),(3,18),(-3,18),(-3,3),(-6,1)])
            br.finish(br.cyl(4,1,(0,0,16),(math.pi/2,0,0),32),name,M['dark'],c)
        if i==1:
            silhouette([(-12,15),(12,15),(9,19),(-9,19)])
        for s in [-1,1]:
            def wing(p): silhouette([(s*x,z) for x,z in p])
            if i==0:
                wing([(2,2),(11,6),(6,6),(2,4)])
            if i==1:
                wing([(8,0),(14,0),(14,1),(12,1.5),(16,6),(15,13),(19,17.5),(21,17.5),(18,7),(15,4),(13,4),(9,1)])
                wing([(0,5.5),(12,4),(17,6),(0,7)])
            if i==2:
                wing([(14,0),(21,0),(21,2),(19,3),(19,18),(17,20),(15,20),(15,17),(7,17),(7,15),(16,15),(16,3)])
                wing([(10,0),(12,0),(16,6),(14,6)])
        shot(name,(0,-60,10),(0,0,10),48,(768,376),2)
        c.hide_render=True

if mode=='concepts':
    concepts()
    sys.exit(0)

# All modules share the assembled coordinate system until export.
modules={}
def start(name):
    global pieces,mod
    mod=name
    pieces={}
def part(look,bm,label='Body'):
    pieces.setdefault((label,look),[]).append(bm)
def panel(k,p,y,d,b=.055,axis=1):
    part(k,slab(p,y,d,b,axis))
def box(k,x,y,z,w,d,h,b=.04,label='Body'):
    part(k,br.box((w,d,h),(x,y,z),bevel=b,seg=1),label)
def disc(k,x,y,z,r,d,n=12,side=False):
    part(k,br.cyl(r,d,(x,y,z),(0,math.pi/2,0) if side else (math.pi/2,0,0),n))
def finish(offset=(0,0,0)):
    c=br.coll(mod)
    for (label,k),bits in pieces.items():
        bm=br.merge(*bits)
        bmesh.ops.translate(bm,vec=-Vector(offset),verts=bm.verts)
        ob=br.finish(bm,mod+'_'+label+'__'+k,M[k],c,weld=False,sharp_deg=25)
        for f in ob.data.polygons: f.use_smooth=False
    modules[mod]=c
    print(mod,br.stats(c.objects),flush=True)
    if mode=='final':
        br.export_fbx(str(root/'exports'/(mod+'.fbx')),list(c.objects))
    for o in c.objects: o.location=offset

font=bpy.data.fonts.load('C:/Windows/Fonts/impact.ttf')
def letters(word,x,y,z,w,h,k):
    curve=bpy.data.curves.new('type','FONT')
    curve.body=word
    curve.font=font
    curve.space_character=1.08
    curve.resolution_u=3
    curve.extrude=.025
    obj=bpy.data.objects.new('type',curve)
    sc.collection.objects.link(obj)
    dg=bpy.context.evaluated_depsgraph_get()
    bm=bmesh.new()
    ev=obj.evaluated_get(dg)
    bm.from_mesh(ev.to_mesh())
    ev.to_mesh_clear()
    bpy.data.objects.remove(obj,do_unlink=True)
    bpy.data.curves.remove(curve)
    bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=.00001)
    bmesh.ops.dissolve_limit(bm,angle_limit=.032,verts=bm.verts[:],edges=bm.edges[:])
    def midspan(i):
        a=[v.co[i] for v in bm.verts]
        return (max(a)+min(a))/2,max(a)-min(a)
    mx,sx=midspan(0)
    my,sy=midspan(1)
    for v in bm.verts:
        a,b,c=v.co
        dz=(b-my)*h/sy
        v.co=(x+(a-mx)*w/sx+.19*dz,y-3.6*c,z+dz)
    part(k,bm,'Type')

def teams():
    for s,col in [(-1,'orange'),(1,'blue')]:
        def mirrored(k,p,y,d,b=.055,s=s):
            panel(k,[(s*x,z) for x,z in p],y,d,b)
        yield s,'paint_'+col,'glow_'+col,mirrored

def display(wall):
    start('Wall' if wall else 'Stand')
    box('dark',0,.22,12.5,33.3,2.1,10.9,.29)
    box('steel',0,-.84,12.5,32.1,.34,10,.14)
    box('rubber',0,-1,12.5,31.65,.24,9.62,.1)
    box('void',0,-1.13,12.5,31,.12,9,0,'Screen')
    for z in (7.5,17.5):
        box('dark',0,-1.13,z,32.6,.92,.74,.12)
        box('brushed',0,-1.59,z,30,.08,.09,.015)
    for s,p,g,wing in teams():
        X=s*16.6
        wing('steel',[(0,7.3),(16,7.3),(16,6.7),(13,5.55),(4,6.55)],0,2.55,.12)
        wing('paint_white',[(3,7.12),(15.9,7.12),(13,5.93),(4,6.6)],-1.39,.39)
        wing(p,[(9,6.38),(12.9,5.98),(14,6.43),(9.5,6.84)],-1.6,.09,.025)
        # Outboard forks and the cutout between the fork and the display
        wing('dark',[(15.8,6.4),(18.1,8.1),(20.7,18.85),(19,18.85),(16,13.3)],0,2.85,.15)
        wing('steel',[(15.68,7),(17.59,8.3),(17.59,16.95),(16.65,18.15),(15.68,18.15)],-.68,2,.1)
        wing('paint_white',[(15.83,10.4),(17.36,12.2),(17.36,16.86),(16.55,17.92),(15.83,17.92)],-1.7,.46,.085)
        wing(p,[(15.83,8.18),(17.36,8.85),(17.36,11.77),(15.83,10)],-1.7,.47)
        wing(p,[(17.7,12.76),(19.25,18.55),(20.45,18.55),(18.13,9.04),(17.7,9.5)],-.21,2.87,.09)
        wing('rubber',[(18,12.45),(19.38,17.8),(20,17.8),(18.54,11.9)],-1.66,.17,.035)
        wing(g,[(18.29,12.84),(19.45,17.48),(19.78,17.48),(18.53,12.53)],-1.77,.1,.02)
        for i in range(4):
            z=12.56+i*.48
            wing('rubber',[(16.13,z),(17.07,z+.34),(17.07,z+.57),(16.13,z+.23)],-1.94,.08,.02)
        for z in (15.75,17.08):
            disc('brushed',s*16.45,-1.97,z,.145,.105,6)
            disc('dark',s*16.45,-2.03,z,.072,.045,6)
        for r,y,k in [(1.22,-1.59,'rubber'),(1,-1.86,'brushed'),(.82,-2.03,'dark'),(.53,-2.19,p),(.29,-2.35,g)]:
            disc(k,X,y,7.52,r,.32,12)
        for j in range(5):
            # Cooling slots across the outboard edge of the fin
            z=13.5+j*.73
            x=18.1+(z-8.1)*2.6/10.75
            part('rubber',br.box((.16,2.14,.37),(x*s,0,z),(0,s*.237,0),.04,1))
            part(g if j==4 else 'steel',br.box((.1,1.79,.13),((x+.08)*s,0,z),(0,s*.237,0),.02,1))
        if wall:
            for z in (9,16):
                box('steel',s*11,1.82,z,3,1.2,2,.15)
                box('dark',s*11,2.52,z,4,.3,3,.1)
            continue
        wing('dark',[(8.2,.6),(12.45,.6),(17.62,6.89),(15.7,8.3)],0,2.97,.16)
        wing('steel',[(9.2,1.25),(12.22,1.25),(16.84,6.93),(15.53,7.76)],-1.48,.54,.12)
        wing('paint_white',[(10.44,1.66),(12.08,1.66),(15.87,6.17),(14.93,6.65)],-1.81,.35,.07)
        wing(p,[(11.34,1.7),(12.06,1.7),(15.76,6.13),(15.25,6.31)],-2,.1,.025)
        box('dark',s*11.25,.45,3.69,1.74,1.91,5.36,.15)
        for a in (1,):
            panel('dark',[(a*.14,5.25),(a*1.36,5.25),(a*3.27,1),(a*.14,1)],s*11.25,1.95,.12,0)
            panel('steel',[(a*.55,4.9),(a*1.18,4.9),(a*2.83,1.25),(a*.55,1.25)],s*12.26,.2,.06,0)
        # Axle cover on the exposed outer face of the diagonal shoe
        for r,xx,k in [(.91,13.55,'rubber'),(.73,13.68,'steel'),(.51,13.79,p),(.3,13.9,'dark')]:
            # Align cap normal with the inclined leg before raising the body
            t=xx-13.55
            part(k,br.cyl(r,.23,(s*(14.53+.78*t),0,3.29-.63*t),(0,s*2.24,0),12))
        for j in range(3):
            box('steel',s*11.25,-.56,3.58+j*.48,1.45,.24,.24)
        for j in range(3):
            box('rubber',s*13.49,j*.79-2.43,.84,.1,.52,.31)
        box('rubber',s*11,0,.22,5.25,7.8,.44,.13)
        box('steel',s*11,0,.82,4.98,7.44,.92,.18)
        box(p,s*11,0,1.32,4.44,6.95,.26,.085)
        box('dark',s*11,-3.72,.84,3.55,.16,.58)
        box(g,s*11,-3.82,.85,2.65,.09,.19)
    if not wall:
        # Lift the lower screen edge above a champion standing on the highest deck.
        for bits in pieces.values():
            for bm in bits:
                for v in bm.verts:
                    v.co.z+=1.8*min(1,max(0,(v.co.z-1.55)/4))
    finish((0,0,12.5) if wall else (0,0,0))

display(False)
display(True)
modules['Wall'].hide_render=True


start('Header')
panel('steel',[(-10,17.42),(10,17.42),(8.25,19.86),(-8.25,19.86)],-.37,2.4,.11)
panel('void',[(-9.48,17.58),(9.48,17.58),(8.03,19.68),(-8.03,19.68)],-1.61,.32,.065)
letters('TOTAL WINS',0,-1.85,18.62,10.5,1.41,'glow_white')
for s,p,g,wing in teams():
    for i in range(3):
        x=5.8+i*.83
        wing(g,[(x,17.99),(x+.46,17.99),(x+1.21,19.25),(x+.75,19.25)],-1.82,.13,.022)
finish((0,0,17.42))

start('Legends')
panel('dark',[(-10.8,19.6),(10.8,19.6),(13.48,23.54),(12.84,24.18),(-12.84,24.18),(-13.48,23.54)],0,2.24,.17)
panel('steel',[(-10.62,19.84),(10.62,19.84),(13.06,23.5),(12.71,23.88),(-12.71,23.88),(-13.06,23.5)],-1.13,.34,.07)
panel('dark',[(-10.41,20.09),(10.41,20.09),(12.66,23.58),(-12.66,23.58)],-1.34,.24)
letters('RUSH',-7.24,-1.53,21.88,5.96,2.53,'paint_white')
letters('LEGENDS',4.98,-1.53,21.88,10.39,2.53,'paint_white')
part('brushed',br.band(1.46,1.22,.24,(-2.26,-1.55,21.86),(math.pi/2,0,0),16))
panel('glow_gold',[(-2.55,23.49),(-1.29,23.49),(-2.12,22.18),(-1.25,22.18),(-2.89,20.17),(-2.48,21.55),(-3.17,21.55)],-1.71,.22,.022)
for s,p,g,wing in teams():
    wing('steel',[(7,17.75),(16.3,17.75),(16.3,18.87),(10.4,22.2)],.14,1.59,.09)
    wing('paint_white',[(8.88,19.2),(14.97,19.2),(16.88,21.91),(11,21.91)],-.74,.61,.07)
    wing(p,[(10.39,19.43),(14.78,19.43),(16.24,21.6),(11.86,21.6)],-1.08,.19)
    for i in range(2):
        x=11.9+i*1.25
        wing('dark',[(x,19.4),(x+.47,19.4),(x+1.96,21.64),(x+1.49,21.64)],-1.19,.08,.012)
    box('steel',s*12.6,-.69,18.46,5.76,.36,.46)
    box(g,s*12.6,-.93,18.46,5.5,.23,.18)
    box('dark',s*6,.24,18.87,1.1,1.48,2.68,.11)
finish((0,0,17.75))

def podium(i,x,h):
    start('Podium'+str(i))
    k=['','glow_gold','glow_white','glow_orange'][i]
    def deck(w,d,z,t,m,label='Body'):
        a,b=w/2,d/2
        r=.77
        pts=[(-a+r,-b),(a-r,-b),(a,-b+r),(a,b-r),(a-r,b),(-a+r,b),(-a,b-r),(-a,-b+r)]
        part(m,slab(pts,z,t,.05,2),label)
    deck(5.55,5,.2,.4,'rubber')
    deck(5.31,4.77,.48,.22,'steel')
    deck(4.48,4.02,h/2,h-.49,'dark')
    deck(5.66,5,h-.51,.48,'steel')
    deck(5.53,4.88,h-.29,.16,k)
    deck(5.68,5,h-.105,.21,'rubber','Top')
    for s,p,g,wing in teams():
        wing('paint_white',[(1,.47),(1.78,.47),(2.96,h-.45),(1.24,h-.45)],0,3.75,.08)
        wing('brushed',[(1.13,.55),(1.62,.55),(2.52,h-.61),(1.48,h-.61)],-1.91,.21)
        wing(k,[(1.35,.66),(1.55,.66),(2.28,h-.69),(2.04,h-.69)],-2.05,.1,.018)
    panel('steel',[(-.92,.13),(.92,.13),(1.68,h-.23),(-1.68,h-.23)],-2.31,.61,.07)
    panel('void',[(-.78,.28),(.78,.28),(1.45,h-.35),(-1.45,h-.35)],-2.64,.18,.05)
    letters(str(i),0,-2.82,h*.5,.98,min(1.8,h-.92),k)
    finish()
    for o in modules[mod].objects: o.location=(x,-6.55,0)
podium(1,0,3.35)
podium(2,-6.14,2.77)
podium(3,6.14,2.25)

for name in ('Header','Legends'):
    for o in modules[name].objects: o.location.z+=1.8

stage=br.coll('Studio')
br.finish(br.box((3200,3200,.2),(0,0,-.1)),'Floor',M['floor'],stage)
br.world('#70829c','#9aafca',.76)
br.area((-16,-19,33),(0,0,10),10500,18,(1,.92,.8))
br.area((25,-16,20),(0,0,10),6800,14,(.64,.83,1))
br.area((0,11,31),(0,0,9),15500,16,(.72,.85,1))
if mode=='proof':
    shot('Proof',(28,-74,20),(0,0,12.8),0,(1000,620),4,57)

if mode=='final':
    bpy.context.preferences.filepaths.save_version=0
    stage.hide_render=True
    shot('Front',(0,-72,13),(0,0,13),48,(1440,900),6)
    shot('Side',(80,-2.75,13),(0,-2.75,13),31,(720,900),6)
    stage.hide_render=False
    shot('ThreeQuarter',(39,-68,23),(0,-1,12.5),0,(1440,960),7,56)
    # Shoulder framing and a 5 stud scale proxy, excluded from all assets.
    proxy=br.coll('Scale')
    for x,z,w,h,k in [(0,4.46,1.14,1.08,'steel'),(0,2.98,2,1.94,'paint_white'),
                       (-1.37,2.96,.72,1.86,'steel'),(1.37,2.96,.72,1.86,'steel'),
                       (-.51,1,.96,2,'dark'),(.51,1,.96,2,'dark')]:
        br.finish(br.box((w,1,h),(x-2.25,-14,z),bevel=.09),'Scale',M[k],proxy)
    shot('Player',(0,-24,5.5),(0,0,11.5),0,(1440,810),6,36*9/16/(2*math.tan(math.radians(35))))
    for o in list(proxy.objects): bpy.data.objects.remove(o,do_unlink=True)
    bpy.data.collections.remove(proxy)
    # Exploded inventory
    modules['Wall'].hide_render=False
    home={o:o.location.copy() for c in modules.values() for o in c.objects}
    for n,c in modules.items():
        for o in c.objects:
            if n=='Wall': o.location=(22,0,9)
            elif n=='Header': o.location=(22,0,17)
            elif n=='Legends': o.location=(22,0,22)
            elif n=='Stand': o.location=(-22,0,0)
            else: o.location=(o.location.x*1.35,-10,0)
    shot('Kit',(10,-100,41),(0,0,12),94,(1800,720),6)
    for o,loc in home.items(): o.location=loc
    modules['Wall'].hide_render=True
    modules['Wall'].hide_viewport=True
    sc.camera=bpy.data.objects['ThreeQuarter']
    sc.render.resolution_x,sc.render.resolution_y=1440,960
    sc.render.filepath='//renders/ThreeQuarter.png'
    bpy.ops.object.select_all(action='DESELECT')
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            area.spaces.active.region_3d.view_perspective='CAMERA'
            area.spaces.active.shading.color_type='MATERIAL'
            area.spaces.active.overlay.show_overlays=False
    br.save(str(root/'SplitWing.blend'))
