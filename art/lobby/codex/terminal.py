"""Rush Terminal / run from Blender 5.3 with -- draft or -- final."""
import sys, os, json, random
from pathlib import Path
from math import *
from contextlib import contextmanager
sys.dont_write_bytecode=True
D=Path(__file__).resolve().parent
sys.path.insert(0,str(D.parents[1]/'scripts'))
import brlib as b
import bpy,bmesh,bomb
from mathutils import Matrix,Vector,Euler
sc=b.reset()
bpy.context.preferences.filepaths.save_version=0
args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else ['draft']
final='final' in args
M=b.lib()
W,S,K,B,Dk,A,G,L,V,O,C,H='paint_white steel dark brushed void brass glow_gold glow_white paint_violet paint_orange paint_blue paint_green'.split()
teams=[O,C,H,V]
for c in ['orange','blue','green','violet','white','gold']: b.set_emit(M['glow_'+c],b.PAL[c],1.15 if c!='gold' else 2.8)
for k,h,m in [('court','8292A4',.18),('ice','CAD9DB',.14),('ink','192943',.18),('glassblue','245575',.38),('turf','534576',.12),('leaf','269580',0),('lime','86D56A',0),('wood','D67B45',.1),('cup','F5AE36',.55)]:
    M[k]=b.mat('RT_'+k,h,m,.42)
rng=random.Random(32)
T=Matrix.Translation
R=lambda a:Matrix.Rotation(a,4,'Z')
X=pi/2
F=R(pi)
zone='Ref'
kit={}
cache={}
@contextmanager
def at(x,y,z=0,a=0,tilt=0):
    global F
    save=F
    F=F@T((x,y,z))@R(a)@Matrix.Rotation(tilt,4,'X')
    yield
    F=save
def group(k):
    global zone
    zone=k
def add(m,mesh,n):
    ob=b.finish(mesh,n,M[m],b.coll(zone),weld=False)
    ob.matrix_world=F
    return ob
def box(m,p,d,e=0,r=(0,0,0)):
    key=(m,d,e)
    if key not in cache:
        ob=add(m,b.box(d,bevel=e,seg=1),'Panel')
        cache[key]=ob.data
    else:
        ob=bpy.data.objects.new('Panel',cache[key]); b.coll(zone).objects.link(ob)
    ob.matrix_world=F@T(p)@Euler(r).to_matrix().to_4x4()
    return ob
def disc(m,p,r,h,n=8,e=0,top=None,rot=(0,0,pi/8)):
    return add(m,b.cyl(r,h,p,rot,n,top,e,1),'Hub')
def ring(m,p,r,w,h,n=32,rot=(0,0,0),start=0,end=tau,e=0):
    return add(m,b.band(r,r-w,h,p,rot,n,start,end,e,1),'Band')
def bar(m,p,q,w,d=None,e=0):
    u,v=Vector(p),Vector(q)
    box(m,(u+v)/2,(w,d or w,(v-u).length),e,(v-u).to_track_quat('Z','Y').to_euler())
def shape(m,pts,y,t=.06,flat=False):
    bm=bmesh.new()
    rows=[[bm.verts.new((x,z,j) if flat else (x,j,z)) for x,z in pts] for j in (y,y+t)]
    for row in rows: bm.faces.new(row)
    a,c=rows
    for i in range(len(a)):bm.faces.new([a[i-1],a[i],c[i],c[i-1]])
    add(m,bm,'Inlay')
font=bpy.data.fonts.load('C:/Windows/Fonts/impact.ttf')
def label(s,x,y,z,w,h,m=W,flat=False,slant=.13):
    cu=bpy.data.curves.new(s,'FONT');cu.font=font;cu.body=s;cu.shear=slant;cu.space_character=1.06;cu.resolution_u=2
    ob=bpy.data.objects.new(s,cu);b.coll(zone).objects.link(ob)
    mesh=bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(ob,do_unlink=True);bpy.data.curves.remove(cu)
    vs=[v.co for v in mesh.vertices]
    for i,size in enumerate((w,h)):
        lo=min(v[i] for v in vs);hi=max(v[i] for v in vs)
        for v in vs:v[i]=(v[i]-(lo+hi)/2)*size/(hi-lo)
    mesh.update();mesh.materials.append(M[m])
    ob=bpy.data.objects.new(s,mesh);b.coll(zone).objects.link(ob)
    ob.matrix_world=F@T((x,y,z))@Matrix.Rotation(0 if flat else X,4,'X')
def crest(x,y,z,r,m,flat=False):
    with at(x,y,z,0,0 if flat else X):
        for a in (.25,pi+.25):ring(m,(0,0,0),r,.21*r,.05,28,start=a,end=a+pi-.5)
        shape(m,[(i*r,j*r) for i,j in [(.43,1.23),(-.66,-.12),(-.11,-.12),(-.41,-1.23),(.68,.16),(.13,.16)]],.03,.04,True)
def arrow(m,x,y,s=1,a=0):
    with at(x,y,.079,a):shape(m,[(u*s,v*s) for u,v in [(-1,-.55),(0,0),(1,-.55),(1,.05),(0,.6),(-1,.05)]],0,.01,True)
def ref(w,d,h):
    group('Ref')
    box(K,(0,0,-1),(w,d,2))
    for s in [-1,1]:
        box(K,(0,s*(d/2+1),h/2),(w+(4 if h==12 else 0),2,h))
        box(K,(s*(w/2+1),0,h/2),(2,d,h))
ref(80,60,6)
box(W,(0,-18,.5),(10,10,1))
def record(name,fn):
    if name in kit:
        for ob,mx in kit[name]:
            cp=ob.copy();b.coll(zone).objects.link(cp);cp.matrix_world=F@mx
    else:
        col=b.coll(zone);i=len(col.objects);fn()
        kit[name]=[(o,F.inverted()@o.matrix_world) for o in list(col.objects)[i:]]
def gate(title):
    for s in [-1,1]:
        x=6.3*s
        box(K,(x,0,5),(2.6,2.5,10),.42)
        box(W,(x,-1,4.1),(2.3,1.4,8.2),.32)
        box(V,(x,-1.74,4.4),(1.3,.18,5.8),.08)
        box('glow_violet',(5.13*s,-1.65,4),(.25,.3,7.9))
        for i in range(3):box(W,(x,-1.87,2.8+i*.66),(.94,.09,.24),0,(0,.32*s,0))
    box(K,(0,0,9.7),(16,3.5,4.4),.65)
    box(V,(0,-1.65,9.9),(15.2,.7,3.6),.28)
    label(title,0,-2.04,9.93,11,2.35,L)
    box('glow_violet',(0,-1.45,7.65),(10,.4,.3))
    box('turf',(0,.19,3.75),(10,.14,7.5))
    crest(0,.02,4,2.25,'glow_violet')
    for j in range(3):arrow(V,0,-2.6-1.37*j,1.6)
group('Portal')
with at(39,0,0,-X):record('PracticeGate',lambda:gate('PRACTICE'))
# Court graphics and running track
group('Plaza')
box('court',(0,0,.009),(80,60,.018))
for i in range(-4,5):box(S,(i*8,0,.021),(.065,60,.005))
for i in range(-3,4):box(S,(0,i*8,.024),(80,.065,.005))
for s in [-1,1]:
    for r,w,m,h in [(22,4,'ink',.03),(22,.23,W,.04),(18.3,.3,W,.04),(20.1,.11,'court',.042)]:
        ring(m,(s*11,0,h),r,w,.009,64,start=-s*X,end=-s*X+pi) if s==1 else ring(m,(-11,0,h),r,w,.009,64,start=X,end=3*X)
        box(m,(0,s*(r-w/2),h),(22,w,.009))
    for j in [-3,-2,-1,1,2,3]:
        a=j*.38
        with at(s*(11+20*cos(a)),20*sin(a),0,-s*a):
            for off in [-.72,.72]:arrow(W,0,off,1.05)
    for j in [-1,1]:
        for k in range(3):box(S,(s*(12+k*1.25),j*12,.047),(.76,4,.01),0,(0,0,-j*s*.36))
disc('ice',(0,1,.034),13,.022,48)
for r,w,m,z in [(13,.35,'ink',.05),(11.65,1.55,'ink',.052),(10.35,.23,G,.064),(7.65,.16,S,.055)]:
    ring(m,(0,1,z),r,w,.012,64)
for i in range(48):
    with at(0,1,0,i*tau/48):box(W,(0,11,.067),(.55 if i%6==0 else .15,.78 if i%6==0 else .4,.012))
crest(0,1,.085,5.6,'ink',True)
ring(G,(0,-18,.066),7.5,.26,.02,48)
label('RUSH',0,-18,1.016,8,3.25,'ink',True)
for s in [-1,1]:
    for j in range(3):arrow('ink',s*7,-13+j*1.5)
# Suspension ball: use the same six cube-sphere shells as Bomb
group('Core')
with at(0,1,17.75,1.00,-.34):
    add(G,b.sphere(3.48,segs=24,rings=12),'Heart')
    for axis in range(3):
        for s in [-1,1]:
            if hasattr(bomb,'cube_patch'):
                bm=bomb.cube_patch(axis,s,.90,1.02,4)
                cut=[f for f in bm.faces if all(abs(f.calc_center_median()[i])<.34 for i in range(3) if i!=axis)]
                assert len(cut)==4
                bmesh.ops.delete(bm,geom=cut,context='FACES')
                bmesh.ops.solidify(bm,geom=bm.faces[:],thickness=-.14)
                b._bevel(bm,.03,1)
            else:
                bm=bomb.panel(axis,s,k=.90,thick=.14)
            bm.transform(Matrix.Scale(4.08,4))
            add(K if axis==2 else W,bm,'Shell')
            p=[0,0,0];p[axis]=4.04*s
            rot=[(0,X,0),(X,0,0),(0,0,0)][axis]
            ring(A,p,1.98,.54,.42,20,rot)
            p[axis]=4.28*s
            ring(K,p,1.64,.28,.19,20,rot)
    for z in [-.45,.45]:ring(K,(0,0,z),5.15,.64,.38,32,e=.07)
    ring(G,(0,0,0),5,.35,.55)
    for i in range(4):
        with at(0,0,0,pi/4+i*X):box(A,(4.93,0,0),(1,.83,1.55),.17)
    for a in [.24,pi+.24]:ring(W,(0,0,0),5.6,.42,.76,32,(0,X,0),a,a+pi-.48)
group('Crown')
for z,r,w,h,m in [(23,8,1.8,1.5,K),(23.7,8.35,1.2,.95,W),(22.23,7.6,.39,.14,G),(24.5,6.6,.5,.65,A)]:
    ring(m,(0,1,z),r,w,h,16,e=.05)
for i in range(4):
    s=1 if i%2 else -1;t=1 if i<2 else -1
    bar(K,(s*5,1+t*5,23),(s*35,t*26,28),1.15,1.5,.18)
    bar(A,(s*5,1+t*5,22.23),(s*35,t*26,27.23),.22)
    bar(B,(s*4.6,1+t*4.6,23),(s*2,1+t*2,20),.15)

def pylon():
    disc(K,(0,0,13),2.3,26,8,.3,1.47)
    for z,r,h,m in [(5,2.52,10,W),(11,2.5,2,K),(12.2,2.39,.4,L),(19.8,2.08,14,W),(26,2.65,2,K),(27.3,2.45,.5,L),(28.1,2.5,1.2,S)]:
        disc(m,(0,0,z),r,h,8,.15)
    box(K,(0,0,29.55),(6.9,2,3.2),.42)
    for j in [-1,1]:
        for i in range(-2,3):box(L,(i*1.19,-1,29.55+j*.62),(.9,.15,.92),.06)
def stand(m):
    for i in range(3):
        box(S,(0,2*i,6+i*1.6),(12,2,1.7))
        for j in [-2,-1,0,1,2]:
            box(m if (i+j)%3 else W,(2.26*j,2*i,7+i*1.6),(2,1.75,.4))
            box(m,(2.26*j,2*i+.75,7.85+i*1.6),(2,.36,1.75),.09,(-.18,0,0))
    box(K,(0,2,3),(12,6,6))
def bench():
    box('ink',(0,0,.78),(9,2.6,1.55),.35)
    for j in [-1,0,1]:box('wood',(0,.75*j,1.65),(9.2,.66,.33),.105)
    for s in [-1,1]:box(W,(4.5*s,0,1.15),(.55,2.9,2.3),.18)
def planter():
    disc(W,(0,0,1.28),1.65,2.56,8,.16,2.16)
    disc(K,(0,0,2.54),2.2,.35,8,.07)
    for i in range(13):
        with at(0,0,2.5,i*2.4):
            h=2.1+(i%4)*.68
            shape('leaf' if i%3 else 'lime',[(0,0),(1.5,h*.4),(2.8-i%4*.52,h),(.27,h*.59)],0,.14)
def flag(m):
    shape(m,[(-3,21),(3,21),(3,10),(0,8),(-3,10)],0,.22)
    box(K,(0,0,21.1),(7,.6,.65),.12)
    crest(0,-.08,15.8,2.26,W)
    for i in [0,1]:box(W,(0,-.08,11+i*.6),(6,.12,.21))
group('Stadium')
for s in [-1,1]:
    for j in [-1,1]:
        with at(35*s,j*26,0,-s*X+j*s*.65):record('FloodTower',pylon)
        with at(24*s,32*j,0,0 if j==1 else pi):record('Stand'+(O if s<0 else C),lambda:stand(O if s<0 else C))
        with at(42*s,19*j,0,-s*X):record('Stand'+(H if j<0 else V),lambda:stand(H if j<0 else V))
        with at(s*28,j*27,0,-s*X+j*s*.85):record('Flag'+teams[(s+1)+(j+1)//2],lambda:flag(teams[(s+1)+(j+1)//2]))
        with at(s*30,j*20,0,-s*X+j*s*.63):record('Bench',bench)
        with at(s*34,j*16):record('Planter',planter)
        with at(s*26,j*23):record('Planter',planter)
    for x,y,r,l in [(0,30*s,0 if s>0 else pi,80),(40*s,0,-s*X,60)]:
        with at(x,y,0,r):
            box(S,(0,-.1,2.9),(l,.35,5.8))
            box(W,(0,-.3,5.37),(l,.3,1.27),.13)
            box('ink',(0,-.3,1),(l,.3,2))
            for i in range(-int(l/10),int(l/10)+1):
                box(K,(i*5,-.37,3.55),(.15,.18,5))
            box(K,(0,.75,6.1),(l,2,.32))
            box(L,(0,-.32,4.44),(l,.22,.15))
# gate house with a segmented arena shutter
group('Arena')
box('ink',(0,31,10),(40,4,20),.85)
for s in [-1,1]:
    box(W,(s*14,28.95,8),(9,2,16),.65)
    box([O,C][int(s>0)],(s*14,27.8,8),(7,.7,14),.33)
    crest(s*14,27.35,9,2.6,W)
    bar(K,(s*11,26,0),(s*8,26,13),2,3,.3)
    bar(L,(s*10,24.42,1),(s*7.4,24.42,12),.22)
for j in range(11):box(S,(0,27.6,.5+j),(19,.6,.9),.13)
label('ARENA',0,27.2,8.45,12,2.35,L)
for i in range(3):arrow(W,0,22+i*1.4)
box(K,(0,26,14.2),(34,4,7.8),.75)
box(Dk,(0,23.94,14.2),(32,.45,6.7),.21)
label('03:00',0,23.64,14.65,10,3.55,L)
label('FIRST TO 3',0,23.6,11.93,7,.81,W)
for s,m in [(-1,O),(1,C)]:
    shape(m,[(s*x,z) for x,z in [(6,11.3),(14.9,11.3),(14.9,17),(8,17)]],23.55,.15)
    label('00',s*11,23.51,14.15,5.5,4.32,W)
box(W,(0,28,18.85),(37,7,1.6),.52)
label('BOMB RUSH',0,24.38,18.9,12,1.17,'ink')
def terminal(name,colors):
    disc(K,(0,0,.052),4.5,.035,32)
    for i,m in enumerate(colors):
        a=tau/len(colors)
        ring(m,(0,0,.082),4.15,.78,.02,32,start=i*a+.02,end=(i+1)*a-.02)
    box(K,(0,3,2.5),(1.5,1.4,5.1),.25)
    box(W,(0,3,4.22),(10,1.65,4),.51)
    box('ink',(0,2.2,4.22),(9.6,.48,3.65),.23)
    label(name,0,1.9,3.99,8.25,1.7,L)
    for i,m in enumerate(colors):
        w=8/len(colors)
        box(m,((i+.5)*w-4,1.86,5.46),(w-.13,.2,.58),.07)
    box(S,(0,2.05,1.58),(5,1.55,.64),.21,(.3,0,0))
    for i,m in enumerate(colors):box(m,((i+.5)*3.7/len(colors)-1.85,1.95,1.91),(3.7/len(colors)-.035,1,.12),0,(.3,0,0))
group('Vote')
for i,(n,cs) in enumerate([('FREE FOR ALL',[W]),('2 TEAMS',[O,C]),('4 TEAMS',teams)]):
    with at((i-1)*12,16.5 if i==1 else 15,0,(i-1)*-.16):record('Terminal'+str(i),lambda:terminal(n,cs))
group('Club')
with at(0,-28,0,pi):
    box(K,(0,3,8),(39,5,16),.69)
    box(W,(0,0,8),(34,1,12),.46)
    label('RUSH TERMINAL',0,-.58,10,28,4.5,'ink')
    label('CRUCIBLE WORKS    /    LEAGUE HQ',0,-.58,5.3,22,1.43,S)
    for s in [-1,1]:
        with at(21*s,0):record('Planter',planter)
        with at(15*s,-3):record('Bench',bench)
# city blocks
group('Skyline')
for i in range(32):
    with at(0,0,0,i*tau/32):
        y=rng.uniform(76,106);h=rng.uniform(14,46);w=rng.uniform(9,16)
        box('glassblue',(0,y,h/2-6),(w,13,h+12),.57)
        box('ice',(0,y,h),(w+.4,13.5,1),.27)
        box('court',(0,y,h+1),(w*.65,8,3))
        for j in range(4):box('court',(0,y-6.54,h-2-j*2),(w-.6,.23,.51))

exec((D/'districts.py').read_text())
# LIGHT
b.world('#298BFE','#D9ECFF',.93)
sc.world.node_tree.nodes.get("Map Range").inputs[2].default_value=.72
b.sun((-30,36,8),3.1,(1,.81,.63)).data.angle=.095
b.area((0,0,20),(0,0,0),6700,30,(1,.92,.84))
sc.render.engine='CYCLES'
sc.cycles.samples=6 if final else 3
sc.cycles.max_bounces=2;sc.cycles.use_denoising=True
sc.view_settings.view_transform='AgX'
sc.view_settings.look='AgX - Medium High Contrast'
sc.view_settings.exposure=.12
sc.render.resolution_percentage=100
def shot(name,eye,point,fov=80,ortho=0,room=False):
    def pos(p):return (p[0]-250,p[1],p[2]) if room else (-p[0],-p[1],p[2])
    cam=b.camera(pos(eye),pos(point),fov,name)
    if ortho:cam.data.type='ORTHO';cam.data.ortho_scale=ortho
    return cam
cams=[shot('Spawn',(0,-18,6),(0,4,11.8),102.45),shot('Hero',(-19,-23,8),(1,3,10.8),91),shot('Match',(0,-2.5,5.5),(0,21,7),98),shot('PracticeGate',(15,-9,5.5),(39,0,6),78),shot('Legends',(-15,3,5.5),(-38,0,6.4),88),shot('Layout',(0,-.001,110),(0,0,0),80,112),shot('Home',(10,-2,6),(0,-28,6),86)]
cams.extend([shot('Training',(46,-14,7),(-14,3,4),80,0,True),shot('Spar',(-18,-11,5.5),(-48,6,6),81,0,True),shot('RoomPlan',(0,-.001,130),(0,0,0),80,153,True)])
cams.extend([shot('Terrace',(21,-24,9),(-5,3,9),85),shot('Return',(31,0,5.5),(59,-12,6),76,0,True)])
sc.camera=cams[1]
if final or 'export' in args:exec((D/'publish.py').read_text())
for cam in cams:
    name=cam.name
    if len(args)>1 and name not in args:continue
    sc.camera=cam
    b.coll('Cast').hide_render=name in ['Layout','Legends','Match','PracticeGate','Spawn']
    sc.render.resolution_x=1280 if final else 768
    sc.render.resolution_y=int(sc.render.resolution_x*(.76 if name=='Layout' else .5625))
    for k in ['Core','Crown']:b.coll(k).hide_render=name=='Layout'
    sc.render.filepath=str(D/('renders' if final else 'draft')/(name+'.png'))
    bpy.ops.render.render(write_still=True)
