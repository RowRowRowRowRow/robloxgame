"""Crucible Works contestant kit. Run with Blender 5.3 -- concepts, draft, final or export."""
import sys, os, math
sys.dont_write_bytecode=True
sys.path.insert(0,os.path.dirname(os.path.dirname(__file__)))
from brlib import *
from showcase import append
from math import pi,sin,cos,radians
from collections import defaultdict
mode=sys.argv[-1]
rev=mode not in ('draft','redraft')
out=os.path.join(ROOT,'renders','characters')
V=Vector
X=pi/2
zero=(0,0,0)
# v3: built against the default blocky R15 body (arm centres +-1.5, leg centres +-0.5, 1.0-stud limbs)
XA,LX=1.5,.5
def start(team='orange'):
    global sc,M,parts,pivots
    sc=reset()
    bpy.context.preferences.filepaths.save_version=0
    M=lib()
    M.update(Team=M['paint_'+team] if team!='neutral' else mat('BR_Tint_Neutral','#FFFFFF',.15,.42,coat=.4),
             White=M['paint_white'],Skin=mat('Fit_Skin','#C77C51'),Cloth=mat('Fit_Cloth','#353F55'))
    parts=defaultdict(list)
    pivots={}
def piece(name,p):
    global group
    group=name
    pivots[name]=p
def add(m,b):
    parts[group,m].append(b)
def B(m,p,size,b=.04,r=zero,n=1):
    add(m,box(size,p,r,b,n))
def D(m,p,r,h,rot=zero,k=12,b=.015):
    add(m,cyl(r,h,p,rot,k,bevel=b,seg=1))
def loft(m,rows,p=zero,rot=zero,cut=.57):
    # Stations are height, width, depth, optional centre offsets
    bm=bmesh.new()
    xy=[(cut,1),(-cut,1),(-1,cut),(-1,-cut),(-cut,-1),(cut,-1),(1,-cut),(1,cut)]
    prev=None
    for z,w,d,*offset in rows:
        a,b=(offset+[0,0])[:2]
        ring=[bm.verts.new((a+x*w/2,b+y*d/2,z)) for x,y in xy]
        if prev:
            for i in range(8):
                bm.faces.new((prev[i-1],prev[i],ring[i],ring[i-1]))
        else: bm.faces.new(ring[::-1])
        prev=ring
    bm.faces.new(prev)
    import brlib
    add(m,brlib._xf(bm,p,rot))
def bake(prefix):
    objs=[]
    for (g,m),bits in parts.items():
        bm=merge(*bits)
        bmesh.ops.triangulate(bm,faces=bm.faces[:])
        assert all(e.is_manifold for e in bm.edges)
        o=finish(bm,prefix+g+'_'+m,M[m],coll(g),pivots[g],sharp_deg=40,weld=False)
        if g!='Fit': objs.append(o)
    bpy.context.view_layer.update()
    return objs
def ortho(w,z=2.7):
    c=camera((0,22,z),(0,0,z))
    c.data.type='ORTHO'
    c.data.ortho_scale=w
    return c
def concepts():
    start()
    piece('Study',zero)
    for i,x in enumerate([5,0,-5]):
        def block(dx,z,w,h,tilt=0):
            B('void',(x+dx,0,z),(w,.5,h),.10,(0,tilt,0))
        block(0,3.05,1.63,1.95)
        block(0,4.62,1.29,1.24)
        block(0,5.05,[1.4,1.66,1.92][i],[.54,.32,.7][i])
        for s in [-1,1]:
            block(s*.54,1.22,.83,2.2,-s*.07)
            block(s*.61,.32,1,.58)
            block(s*1.39,3,.69,1.98,-s*.12)
            block(s*1.54,2,.82,.78)
            block(s*1.22,3.77,[.71,1.13,1.52][i],[.56,.71,1.12][i],s*[0,.32,-.18][i])
        block(-1.11,-1,.91,.92)
        block(-1.2,-.55,.66,.29)
        block(.41,-1,2.35,[.56,.74,1.02][i])
        block(-.46,-1,.29,[.8,1,1.34][i])
        if i: block(.43,-.64,1.46,.24,-.13)
    bake('Study_')
    world('#BBCBE0','#BBCBE0')
    render(out+'/concepts/silhouettes.png',ortho(15,1.9),(900,450),2)
if mode=='concepts': concepts()

def armour():
    piece('Fit',zero)
    # Fit only (v3): the default blocky R15 body at its real part sizes, as players' avatars are.
    B('Cloth',(0,0,3.206),(1.943,1.004,1.698),.05)
    B('Cloth',(0,0,2.206),(1.991,1.004,.401),.04)
    B('Skin',(0,0,4.592),(1.159,1.161,1.182),.29,n=3)
    for s in (-1,1):
        B('Cloth',(s*XA,0,3.375),(1.0,1.0,1.242),.04)
        B('Cloth',(s*XA,0,2.782),(1.0,1.0,1.118),.04)
        B('Skin',(s*XA,0,2.156),(.984,1.028,.316),.04)
        B('Cloth',(s*LX,0,1.585),(.993,.973,1.363),.04)
        B('Cloth',(s*LX,0,.805),(.993,.973,1.301),.04)
        B('Cloth',(s*LX,0,.156),(1.009,1.0,.312),.04)
        B('void',(s*.235,.582,4.62),(.083,.034,.18),.016,n=2)
        B('void',(s*.11,.585,4.347),(.14,.024,.032),.008,(0,-s*.37,0))
    B('void',(0,.585,4.325),(.13,.025,.032),.009)
    # v3 cover: a dark suit shell over the avatar's torso, with the team collar (was Fit-only in v2)
    piece('Torso',(0,0,3.206))
    loft('dark',[(2.36,2.0,1.06),(2.42,2.08,1.12),(3.86,2.08,1.12),(4.0,1.78,.98)],cut=.5)
    D('Team',(0,0,4.02),.5,.1,k=12)
    piece('Helmet',(0,0,5.2))
    loft('dark',[(4.74,1.42,1.38),(4.86,1.48,1.467),(5.12,1.19,1.2),(5.24,1.07,1.01)])
    loft('Team',[(4.84,1.56,1.57),(4.98,1.54,1.52),(5.22,1.31,1.33),(5.33,.97,1.06),(5.36,.73,.82)])
    # Swept open race brow, overhead spine and octagonal ear bearings.
    loft('dark',[(4.746,1.18,.34,0,.672),(4.806,1.48,.45,0,.663),
                 (4.874,1.51,.44,0,.651)],cut=.69)
    loft('Team',[(4.798,1.47,.46,0,.68),(4.85,1.558,.52,0,.68),
                 (4.927,1.49,.39,0,.647)],cut=.66)
    loft('White',[(4.87,.29,1.68),(5.04,.32,1.57),(5.26,.35,1.36),
                  (5.376,.33,1.06),(5.404,.265,.83)],cut=.8)
    D('dark',(0,.804,5.079),.213,.153,(X,pi/8,0),8,.025)
    D('Team',(0,.885,5.079),.161,.066,(X,pi/8,0),8)
    D('White',(0,.924,5.079),.086,.044,(X,0,0),12)
    for s in (-1,1):
        B('Team',(s*.645,-.291,4.768),(.195,.706,.42),.085,(-.42,0,0))
        D('rubber',(s*.661,-.033,4.62),.316,.194,(0,X,0),12,.033)
        D('dark',(s*.752,-.033,4.62),.321,.12,(pi/8,X,0),8,.028)
        D('Team',(s*.81,-.033,4.62),.254,.079,(pi/8,X,0),8,.02)
        add('White',band(.198,.135,.042,(s*.85,-.033,4.62),(0,X,0),16))
        D('dark',(s*.858,-.033,4.62),.109,.052,(pi/8,X,0),8)
    piece('Chest',(0,.5,3.2))
    loft('dark',[(2.79,.92,.21),(2.9,1.37,.28),(3.68,1.98,.36),(3.91,1.77,.26)],(0,.457,0))
    loft('Team',[(2.89,.76,.16),(3.05,1.37,.272),(3.65,1.976,.34),
                 (3.775,1.946,.325),(3.88,1.64,.223)],(0,.547,0))
    D('dark',(0,.719,3.46),.311,.115,(X,pi/8,0),8,.025)
    D('White',(0,.78,3.46),.229,.05,(X,0,0))
    D('dark',(0,.81,3.46),.147,.04,(X,0,0),8)
    piece('Pack',(0,-.5,3.2))
    B('dark',(0,-.527,3.39),(1.62,.51,1.29),.18)
    B('Team',(0,-.773,3.4),(1.44,.27,1.12),.12)
    D('dark',(0,-.92,3.41),.49,.18,(X,pi/8,0),8,.042)
    add('White',band(.38,.29,.07,(0,-1.01,3.41),(X,0,0),16))
    D('Team',(0,-1.015,3.41),.217,.093,(X,pi/8,0),8)
    piece('Belt',(0,0,2.47))
    B('rubber',(0,0,2.47),(1.92,1.096,.302),.098)
    B('steel',(0,.562,2.47),(.6,.119,.36),.055)
    B('Team',(0,.627,2.47),(.38,.065,.18),.025)
    for s,L in [(1,'R'),(-1,'L')]:
        x=s*XA
        u=LX*s
        # v3 cover: shorts (Fit-only in v2) and dark suit shells over the avatar's own limbs
        piece('Shorts'+L,(u,0,1.585))
        loft('rubber',[(1.62,1.08,1.06),(1.75,1.12,1.1),(2.09,1.16,1.12,-.06*s),
                       (2.28,1.1,1.08,-.08*s)],(u,0,0))
        loft('Team',[(1.63,1.12,1.1),(1.72,1.15,1.13)],(u,0,0))
        B('Team',(u+.57*s,0,1.94),(.08,.42,.46),.03)
        piece('Thigh'+L,(u,0,1.585))
        loft('dark',[(1.12,1.04,1.02),(1.18,1.09,1.07),(1.68,1.09,1.07)],(u,0,0),cut=.62)
        piece('Shin'+L,(u,0,.805))
        loft('dark',[(.6,1.04,1.02),(.66,1.09,1.07),(1.16,1.07,1.05),(1.2,1.02,1.0)],(u,0,0),cut=.62)
        B('Team',(u,.55,.95),(.42,.05,.16),.02)
        piece('Sleeve'+L,(x,0,3.375))
        loft('dark',[(2.8,1.06,1.06),(2.86,1.11,1.11),(3.52,1.11,1.11)],(x,0,0),cut=.62)
        loft('Team',[(2.97,1.13,1.13),(3.07,1.13,1.13)],(x,0,0),cut=.62)
        piece('Forearm'+L,(x,0,2.782))
        loft('dark',[(2.34,1.06,1.06),(2.4,1.11,1.11),(2.74,1.09,1.09),(2.8,1.04,1.04)],(x,0,0),cut=.62)
        B('White',(x,.566,2.6),(.46,.05,.08),.02)
        piece('Pad'+L,(x,0,3.99))
        rot=(0,s*.266,0)
        p=(x,0,3.74)
        loft('dark',[(-.37,.991,1.04),(-.29,1.14,1.18),(.18,1.02,1.1)],p,rot)
        loft('Team',[(-.206,1.22,1.24),(.07,1.21,1.24),(.294,.94,1.07),(.35,.74,.84)],p,rot)
        piece('Glove'+L,(x,0,2.019))
        B('rubber',(x,0,2.031),(.835,.925,.73),.181,n=2)
        B('rubber',(x-s*.282,.388,2.05),(.346,.334,.45),.128,(.3,0,0))
        B('Team',(x+s*.333,0,2.076),(.25,.833,.485),.115)
        B('Team',(x,0,2.47),(.899,.939,.253),.11)
        piece('Knee'+L,(u,.414,1.18))
        B('dark',(u,.436,1.184),(.837,.321,.695),.132)
        loft('Team',[(-.276,.427,.12),(-.108,.675,.195),(.19,.701,.189),(.255,.55,.108)],(u,.577,1.187))
        piece('Boot'+L,(u,0,.08))
        B('rubber',(u,.179,.118),(.983,1.465,.226),.107)
        loft('dark',[(.16,.972,1.441,0,.18),(.37,.97,1.404,0,.18),(.553,.917,1.052,0,.033),(.793,.923,.99)],(u,0,0))
        B('Team',(u,.581,.353),(.966,.717,.302),.132,(-.12,0,0))
        B('Team',(u,-.109,.653),(.982,.897,.26),.116)
    if rev: details()
    # Size each rigid assembly around its socket without moving that socket.
    for (name,m),bits in parts.items():
        # v3: sized to enclose the blocky R15 parts (v2 shrank them for the slim fit model)
        scale={'Belt':(1.08,1.0,.9),'Glove':(1.24,1.16,1.0),
               'Knee':(1.1,1.0,1.0),'Boot':(1.08,1.0,1.0),'Pack':(1.0,.95,.95)}
        key=name.rstrip('RL')
        if key not in scale: continue
        pivot=V(pivots[name])
        for bm in bits:
            for v in bm.verts:
                v.co=pivot+Matrix.Diagonal(V(scale[key]))@(v.co-pivot)
                if key=='Knee': v.co.y+=.03
    return bake('BR_Armor_')

def stage():
    studio(50,key=(5,8,9),tgt=(0,0,2.8),floor_color='#303C53')
    for o in sc.objects:
        if o.type=='LIGHT': o.data.energy*=.54
    area((-5,5,4),(0,0,3),530,6,(.79,.88,1))
    world('#A2B5D2','#647187',.58)
def turn(team):
    start(team)
    objs=armour()
    print('Armor',stats(objs))
    # Four linked views in the same orthographic exposure
    originals=list(sc.objects)
    for i,a in enumerate([0,-36,-90,180]):
        t=Matrix.Translation((6.4-i*4.35,0,0)) @ Matrix.Rotation(radians(a),4,'Z')
        for o in originals:
            cp=o.copy()
            sc.collection.objects.link(cp)
            cp.matrix_world=t @ o.matrix_world
    for o in originals:o.hide_render=True
    stage()
    for o in sc.objects:
        if o.type=='LIGHT':o.hide_render=True
    for x in (-8,0,8):
        area((x+2,6,8),(x,0,3),720,7,(1,.91,.84))
        area((x-2,-4,6),(x,0,3),540 if rev else 840,5,(.65,.8,1))
    c=ortho(18.58 if rev else 17.64)
    c.location.z=3.96
    look_at(c,(0,0,2.66))
    shot('turn_'+team,c,(2240,800))
def shot(name,c,size):
    folder='final' if mode in ('final','hands') else 'iterations'
    full=folder=='final'
    render(out+'/'+folder+'/'+('' if full else 'v2_'+mode+'_')+name+'.png',c,size if full else tuple(i//2 for i in size),16 if full else 5)
if mode=='draft':turn('orange')

def link(m,a,b,w,d=None):
    a,b=V(a),V(b)
    v=b-a
    B(m,(a+b)/2,(w,d or w,v.length+w*.54),w*.267,v.to_track_quat('Z','Y').to_euler(),2)
def digit(a,b,w,normal,paint,tip=False):
    # Flexible underlayer, then a shorter, chamfered floating scale on its back.
    a,b=V(a),V(b)
    axis=(b-a).normalized()
    across=V(normal).cross(axis).normalized()
    up=axis.cross(across)
    rot=Matrix((across,up,axis)).transposed().to_euler()
    length=(b-a).length
    mid=(a+b)*.5
    B('rubber',mid,(w,w,length+w*.5),w*.33,rot)
    h=length*.45
    taper=.66 if tip else .86
    loft(paint,[(-h,w*.72,w*.24),(-h+w*.17,w*.96,w*.46),
                (h-w*.18,w*taper,w*.42),(h,w*taper*.8,w*.2)],
         mid+up*(w*.52),rot,.64)

def paddle(a,b,width,thick,normal,m):
    # v3 carry hand: one wide curved plate per knuckle row instead of four separate fingers.
    a,b=V(a),V(b)
    axis=(b-a).normalized()
    across=V(normal).cross(axis).normalized()
    up=axis.cross(across)
    rot=Matrix((across,up,axis)).transposed().to_euler()
    L=(b-a).length
    B('rubber',(a+b)*.5,(width,thick,L+thick*.6),thick*.3,rot)
    B(m,(a+b)*.5+up*(thick*.42),(width*.9,thick*.5,L*1.12),thick*.2,rot)

def cuff(m,y,rad,h,b):
    d=2*rad
    a=y-h/2
    c=y+h/2
    loft(m,[(a,d-2*b,d-2*b-.035),(a+b,d,d-.035),
            (c-b,d,d-.035),(c,d-2*b,d-2*b-.035)],zero,(-X,0,0))
def gauntlet(side,carry=False):
    s=1 if side=='R' else -1
    piece('Cradle' if carry else 'Grip'+side,zero)
    # Forearm longitudinal stations, elbow to wrist
    r=(-X,0,0)
    loft('rubber',[(-1.76,.623,.6),(-1.68,.698,.648),(-.84,.614,.587),(-.19,.511,.48),(.09,.481,.46)],zero,r)
    loft('Team',[(-1.42,.705,.682),(-1.35,.782,.724),(-.89,.764,.693),(-.267,.59,.553)],zero,r)
    for y,rad,h,m in [(-.245,.351,.14,'dark'),(-.14,.33,.091,'White'),(-.065,.312,.089,'dark')]:
        if rev: cuff(m,y,rad,h,.014)
        else: D(m,(0,y,0),rad,h,r,8,.019)
    if carry:
        B('rubber',(-.187,.302,-.006),(.77,.685,.287),.135,(0,.18,.09),2)
        # v3: one mitten paddle curling under the ball (v2's four white fingertips read as teeth)
        pts=[(-.409-.93*dx,.328,z) for dx,z in [(0,.032),(.362,.125),(.672,.313),(.881,.528)]]
        for j in range(3):
            paddle(pts[j],pts[j+1],.64,.16,(-.45,0,-1),'Team')
        link('rubber',(.052,.263,.049),(.328,.342,.286),.216)
        link('Team',(.328,.342,.286),(.44,.449,.544),.199)
        B('Team',(-.205,.275,-.132),(.586,.549,.154),.069,(0,.18,.09),2)
    else:
        # Fist wraps about the local Z shaft through c
        c=-s*.23
        B('rubber',(s*.102,.35,0),(.259,.681,.728),.121,(0,0,-s*.07),2)
        B('Team',(s*.217,.355,0),(.163,.531,.61),.074,(0,0,-s*.07),2)
        # v3: a mitten wrap round the shaft plus one knuckle guard, in place of v2's 20 finger
        # scales (they read as keyboard keys). Wrap arc from the palm side over the top to the thumb.
        a0,a1=(-.12,3.9) if s>0 else (pi-3.9,pi+.12)
        k0,k1=(.55,2.0) if s>0 else (pi-2.0,pi-.55)
        add('rubber',band(.36,.2,.7,(c,.43,0),zero,24,a0,a1))
        add('Team',band(.395,.33,.62,(c,.43,0),zero,24,a0+.1,a1-.1))
        add('dark',band(.44,.38,.44,(c,.43,0),zero,16,k0,k1))
        link('rubber',(s*.045,.087,.176),(c-s*.183,.111,.263),.235)
        link('Team',(c-s*.183,.111,.263),(c-s*.353,.292,.185),.222)
    if rev:
        glove_details(s,carry)
        if not carry and side=='R':
            for bits in parts.values():
                for bm in bits:
                    for v in bm.verts:
                        x,y,z=v.co
                        if y>0:
                            k=.278*min(y/.18,1)
                            v.co.x=x-k*(x+.23)
                            v.co.y=y-k*(y-.43)
    # Reduce the sleeve with a continuous transition into the original palm.
    for bits in parts.values():
        for bm in bits:
            for v in bm.verts:
                x,y,z=v.co
                k=min(1,max(0,-y/.36))
                v.co=(x*(1-.34*k),y*.68 if y<0 else y,z*(1-.34*k))
    return bake('BR_Gauntlet_')
def fp(carry):
    start()
    groups=[]
    if carry:
        height=2*3.2*math.tan(radians(35))
        p=V(((8/9-.34)*height,3.2,(.30-.5)*height))   # v3: Config.Carry BallDepth 3.2, BallFromRight .34, BallFromBottom .30
        obj,_=append('bomb.blend','BR_Bomb','Ball',p)
        obj.scale=(1.9/2.6,)*3
        obj.rotation_euler=(.99,0,-.68)
        groups.append(('R',Matrix.Translation(p) @ Matrix.Rotation(.89,4,'Y') @ Matrix.Rotation(-.23,4,'X') @ Matrix.Rotation(.24,4,'Z') @ Matrix.Translation((.398,-.485,-.924))))
    else:
        # Config.ViewModel.ArtPoses.Idle and ViewModel.poseCFrame, in Blender axes
        butt=V((-2.4,2.09,-1.76))
        axis=(V((3.6,2,.35))-butt).normalized()
        lateral=(V((1,0,0))-axis*axis.x).normalized()
        basis=Matrix((lateral,axis.cross(lateral),axis)).transposed().to_4x4()
        obj,meshes=append('hammer.blend','BR_Hammer','Mallet')
        bpy.context.view_layer.update()
        bottom=min((o.matrix_world@V(v)).z for o in meshes if 'Collision' not in o.name for v in o.bound_box)
        t=Matrix.Translation(butt-axis*bottom) @ basis
        obj.matrix_world=t
        for side,z,a,s in [('L',-1.08,.22,-1),('R',.21,1.07,1)]:
            groups.append((side,t @ Matrix.Translation((0,0,z)) @ Matrix.Rotation(a,4,'Z') @ Matrix.Translation((s*.23,-.43,0))))
    for side,t in groups:
        parts.clear()
        obs=gauntlet(side,carry)
        print(side,stats(obs))
        for o in obs:o.matrix_world=t
    for o in sc.objects:
        if 'Collision' in o.name:o.hide_render=True
    world('#647397','#30394D',.79)
    area((-3,-1,4),(0,2,0),430,5)
    area((3,5,3),(0,2,0),530,4,(.62,.78,1))
    area((3,-1,-1),(0,2,0),135,4,(1,.82,.69))
    c=camera(zero,(0,1,0),70,sensor_fit_vertical=True)
    c.data.lens=c.data.sensor_height/(2*math.tan(radians(35)))
    shot('carry' if carry else 'hammer',c,(1600,900))
if mode=='draft':
    fp(False)
    fp(True)

def details():
    # Relay kit. The split V repeats on the boots and wrist skids.
    piece('Helmet',(0,0,5.2))
    B('dark',(0,-.724,4.883),(.818,.198,.175),.068)
    for s in (-1,1):
        B('White',(s*.19,-.821,4.886),(.247,.046,.075),.017)
        B('dark',(s*.34,.084,5.308),(.094,.651,.092),.036)
    piece('Chest',(0,.5,3.2))
    for s in (-1,1):
        B('White',(s*.486,.715,3.534),(.585,.066,.144),.027,(0,-s*.399,-s*.115))
        B('dark',(s*.61,.675,3.361),(.279,.103,.06),.02,(0,-s*.399,-s*.2))
        B('dark',(s*.659,.025,3.904),(.285,1.158,.178),.077)
        B('White',(s*.66,.322,3.985),(.235,.199,.062),.024)
    B('Team',(0,.842,3.46),(.079,.055,.192),.016,(0,.31,0))
    piece('Pack',(0,-.5,3.2))
    for s in (-1,1):
        B('dark',(s*.721,-.758,3.41),(.22,.324,.889),.099)
        B('White',(s*.724,-.813,3.59),(.235,.271,.17),.056)
    for i in range(3):
        B('dark',(0,-1.062,3.41+(i-1)*.085),(.234,.026,.036),.008)
    for s,L in [(1,'R'),(-1,'L')]:
        x=s*XA
        u=LX*s
        piece('Pad'+L,(x,0,3.99))
        for y in [-1,1]:
            B('White',(x+s*.037,y*.608,3.75),(.182,.078,.37),.028,(0,-s*.344,0))
        D('dark',(s*(2.057+XA-1.47),0,3.582),.239,.077,(0,X+.266*s,0),8)
        D('White',(s*(2.095+XA-1.47),0,3.572),.145,.058,(0,X+.266*s,0),8)
        piece('Glove'+L,(x,0,2.019))
        for j in range(4):
            B('steel',(x+s*.342,.289-j*.192,1.877),(.224,.176,.306),.064)
        B('Team',(x+s*.433,0,2.166),(.114,.678,.294),.053)
        B('rubber',(x,0,2.593),(.859,.871,.114),.05)
        piece('Knee'+L,(u,.414,1.18))
        B('dark',(u,.671,1.252),(.357,.045,.062),.012)
        piece('Boot'+L,(u,0,.08))
        B('White',(u,.204,.178),(.99,1.438,.104),.046)
        B('White',(u,-.551,.442),(.32,.117,.462),.048)
        B('dark',(u,.527,.532),(.482,.428,.141),.064,(-.432,0,0))
        for j in range(2):
            B('White',(u,.524+j*.121,.617-j*.058),(.389,.064,.045),.015,(-.432,0,0))
        B('Team',(s*(.97+LX-.517),-.004,.403),(.081,.672,.141),.038,(.413,0,0))
        piece('Belt',(0,0,2.47))
        B('steel',(s*.721,-.51,2.48),(.28,.18,.361),.066)
def glove_details(s,carry):
    r=(-X,0,0)
    cuff('dark',-1.397,.427,.151,.023)
    cuff('White',-1.294,.414,.077,.01)
    # Raised dorsal slider with recessed white index and octagonal socket
    B('dark',(0,-.773,.309),(.392,.979,.106),.052,(-.084,0,0),2)
    B('steel',(0,-.778,.366),(.312,.872,.068),.032,(-.084,0,0))
    D('dark',(0,-.545,.387),.186,.091,(-.084,0,.393),8)
    add('White',band(.135,.093,.043,(0,-.544,.429),(-.084,0,0),16))
    D('Team',(0,-.544,.439),.072,.039,(-.084,0,0),8)
    for i in range(2):
        B('White',(0,-.863-i*.149,.415+i*.013),(.224,.061,.031),.013,(-.084,0,0))
    for a in [-1,1]:
        B('dark',(.371*a,-.797,0),(.092,.78,.24),.038,(0,0,.091*a))
        B('White',(.419*a,-.802,0),(.04,.377,.069),.017,(0,0,.091*a))
    if not carry:
        D('dark',(s*.296,.37,0),.209,.047,(0,X,-s*.07),8)
        D('White',(s*.319,.368,0),.137,.043,(0,X,-s*.07),8)
if mode=='check':
    turn('orange')
    fp(False)
    fp(True)

def display(pos,a,team):
    parts.clear()
    M['Team']=M['paint_'+team]
    previous=set(sc.objects)
    armour()
    t=Matrix.Translation(pos) @ Matrix.Rotation(radians(a),4,'Z')
    for o in set(sc.objects)-previous:o.matrix_world=t @ o.matrix_world
def lineup():
    start()
    display((-.35,-3.5,0),151,'orange')
    append('goal.blend','BR_Goal','Goal',(-11,-2,0),-X)
    append('bomb.blend','BR_Bomb','Bomb',(3.55,-3.5,1.32))
    append('hammer.blend','BR_Hammer','Hammer',(7,-3,2.9),-1.2)
    for o in sc.objects:
        if 'Collision' in o.name:o.hide_render=True
    studio(floor_r=44,key=(7,-12,11),tgt=(0,-3,3))
    area((-2,-7,7),(0,-3,3),510,6,(.8,.89,1))
    shot('lineup',camera((-3.25,-45,8),(-3.25,0,5.74),38),(1920,960))
def distance():
    start()
    with bpy.data.libraries.load(os.path.join(ROOT,'blender','showcase.blend')) as (src,dst):
        dst.scenes=src.scenes
    other=dst.scenes[0]
    sc.collection.children.link(other.collection.children['Gameplay'])
    for co in other.collection.children:
        if co.name.startswith(('Decor','Landmark','Goal','Bomb')):sc.collection.children.link(co)
    for o in other.collection.objects:
        if o.type=='LIGHT':sc.collection.objects.link(o)
    sc.world=other.world
    for x,y,a,team in [(-20,-12,68,'orange'),(-16,7,-67,'blue'),(2,25,148,'orange'),(8,-34,40,'blue'),(22,-6,94,'orange'),(33,6,-46,'blue')]:
        display((x,y,.065),a,team)
    c=camera((-51,-2,5.5),(40,0,12),70,sensor_fit_vertical=True)
    c.data.lens=c.data.sensor_height/(2*math.tan(radians(35)))
    shot('distance',c,(1920,1080))
if mode in ('proof','final'):
    distance()
    lineup()
    fp(True)
    if mode=='final':
        fp(False)
        turn('orange')
        turn('blue')

def bounds(objects):
    pts=[o.matrix_world@V(x) for o in objects for x in o.bound_box]
    return [fn(v) for v in zip(*pts) for fn in (min,max)]
def write_asset(kind,team):
    start(team)
    if kind=='Armor':
        obs=armour()
        stage()
        sc.camera=camera((6,12,5),(0,0,2.67),33)
    else:
        obs=gauntlet(kind[-1],kind=='CradleR')
        world()
        sc.camera=camera((3,2,4),(0,-.52,0),36)
        area((2,-1,4),zero,350,4)
        area((-4,1,1),zero,250,4)
    filename='BR_'+('' if kind=='Armor' else 'Gauntlet_')+kind+'_'+team
    sc.view_settings.view_transform='Standard'
    bpy.context.view_layer.update()
    assert all(o.name.endswith(('_Team','_White','_rubber','_steel','_dark')) for o in obs)
    assert max(stats([o]) for o in obs)<2000
    before=bounds(obs)
    sizes={o.name:stats([o]) for o in obs}
    assert all(o.scale==V((1,1,1)) and len(o.data.materials)==1 and not o.data.validate() for o in obs)
    for o in obs:
        assert all(t.area>1e-9 for t in o.data.loop_triangles), o.name
    print(filename,len(obs),sum(sizes.values()),max(sizes.values()),[round(f,3) for f in before],flush=True)
    if team=='orange':
        print({g:stats([o for o in obs if o.name.split('_')[2]==g]) for g in pivots},flush=True)
    save(os.path.join(ROOT,'blender','characters',filename+'.blend'))
    path=os.path.join(ROOT,'exports','characters',filename+'.fbx')
    # Compensate for the observed Roblox import yaw on armour only.
    # Rotate geometry and socket positions together, preserving identity transforms.
    if kind=='Armor':
        yaw=Matrix.Rotation(pi,4,'Z')
        for o in obs:
            o.data.transform(yaw)
            o.location=yaw@o.location
        bpy.context.view_layer.update()
        before=bounds(obs)
    # brlib applies scene units to the file. Centimetre scene cancels its x100.
    sc.unit_settings.scale_length=.01
    export_fbx(path,obs)
    start()
    sc.unit_settings.scale_length=.01
    bpy.ops.import_scene.fbx(filepath=path)
    imported=[o for o in sc.objects if o.type=='MESH']
    assert sizes=={o.name:stats([o]) for o in imported}
    assert max(abs(x-y) for x,y in zip(before,bounds(imported)))<.001,(before,bounds(imported))
    assert all(len(o.data.materials)==1 for o in imported)
    if kind=='Armor':
        assert all(o.location.y<-.49 for o in imported if '_Chest_' in o.name)
        assert all(o.location.x<0 for o in imported if '_PadR_' in o.name)
    print('Round trip OK',filename,flush=True)
if mode=='export':
    for team in ['orange','blue','neutral']:
        for kind in ['Armor','GripL','GripR','CradleR']:
            write_asset(kind,team)
if mode=='ball':fp(True)

def connections():
    from mathutils.bvhtree import BVHTree
    for g in pivots:
        if g=='Fit':continue
        solids=[]
        for (name,m),bits in parts.items():
            if name==g:
                for b in bits:
                    b.normal_update()
                    solids.append((m,BVHTree.FromBMesh(b),sum((v.co for v in b.verts),V(zero))/len(b.verts)))
        remaining=set(range(len(solids)))
        clusters=[]
        while remaining:
            cluster=[remaining.pop()]
            for i in cluster:
                for j in remaining.copy():
                    if solids[i][1].overlap(solids[j][1]):
                        remaining.remove(j)
                        cluster.append(j)
            clusters.append(cluster)
        for cluster in sorted(clusters,key=len,reverse=True)[1:]:
            print('Isolated',g,[(solids[i][0],tuple(round(x,3) for x in solids[i][2])) for i in cluster])
if mode=='inspect':
    def bake(prefix):connections()
    start()
    armour()
    for side,carry in [('L',False),('R',False),('R',True)]:
        start()
        gauntlet(side,carry)

if mode=='hands':
    fp(False)
    fp(True)
if mode in ('gloves','hands'):
    start()
    for i,(s,carry,team) in enumerate([('L',False,'blue'),('R',False,'orange'),('R',True,'neutral')]):
        parts.clear()
        M['Team']=M['paint_'+team] if i!=2 else mat('BR_Tint_Neutral','#FFFFFF',.15,.42,coat=.4)
        obs=gauntlet(s,carry)
        for o in obs:
            o.matrix_world=Matrix.Translation(((i-1)*2.29+.25*i,0,0)) @ Matrix.Rotation(.28,4,'Z') @ Matrix.Rotation([.87,.94,-.63][i],4,'Y')
    studio(25,-1.25,key=(4,-4,7),tgt=(0,0,0))
    for o in sc.objects:
        if o.type=='LIGHT':o.data.energy*=.27
    c=camera((.27,-4,12),(.27,-.15,0))
    c.data.type='ORTHO'
    c.data.ortho_scale=7.65
    render(out+'/final/gauntlets.png',c,(1440,720),12)
