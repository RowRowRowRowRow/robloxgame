# The upper deck wraps the four corners with open clerestories.
group('Gallery')
def deck():
    for z,y,w,h,d,m in [(12.5,2,22,1,6,K),(13.1,2,22,.45,6,W),(15.3,3,21,4,2,'glassblue'),(17.6,1,23,1.1,7,W),(17.07,-2.2,21,.17,.22,L),(18.26,1,21,.24,6,S)]:
        box(m,(0,y,z),(w,d,h),.18)
    for i in [-2,-1,0,1,2]:
        box(K,(i*5,1.75,15.25),(.38,.8,4))
        if abs(i)==2:bar(S,(i*5,3,7),(i*5,-1,12.5),.63)
    for i in range(9):box(B,((i-4)*2.5,-.68,14.27),(.11,.11,2.3))
    box(K,(0,-.68,15.32),(21,.23,.21))
for s in [-1,1]:
    for j in [-1,1]:
        with at(42*s,20*j,0,-s*X):record('Skybox',deck)
        with at(28*s,j*32,0,0 if j>0 else pi):record('Skybox',deck)
        bar(K,(s*28,j*27,21),(s*28,j*32,17.6),.36)
        for k in [0,1,2]:
            box(W,(s*(19+k*1.62),29.46*j,3.28),(.85,.22,1.68),0,(0,-s*j*.41,0))
        with at(30*s,j*26,0,0 if j>0 else pi):
            bar(B,(0,0,0),(0,0,21.6),.27)
# Hall of Fame
group('Legends')
def cup():
    for z,r,d,m,r2 in [(.3,1.7,.6,K,None),(.72,1.44,.27,A,None),(1.35,1.1,1.1,'cup',.46),(2,.57,.44,A,None),(3.22,.67,2.15,'cup',2.07),(4.38,2.2,.29,A,None),(4.56,1.94,.13,'ink',None)]:
        disc(m,(0,0,z),r,d,12,.058,r2)
    for s in [-1,1]:
        ring('cup',(s*1.85,0,3.18),1.08,.31,.37,12,(X,0,0))
    crest(0,-1.88,3.63,.62,W)
    disc('cup',(0,0,4.8),.55,.57)
    add(W,b.sphere(.87,(0,0,5.72),12,6),'Prize')
    ring(A,(0,0,5.72),1.11,.25,.34,12,(.29,.25,0))
with at(-39,0,0,X):
    box('ink',(0,2,8.75),(36,5,17.5),.65)
    box(A,(0,-.6,14.48),(34,.7,5.2),.3)
    box('ink',(0,-1,14.48),(33.5,.48,4.9),.2)
    label('RUSH LEGENDS',0,-1.31,14.5,23,3.18,L)
    for s,title,values in [(-1,'WINS',[128,112,96]),(1,'GOALS',[384,325,287])]:
        with at(s*10.7,-1):
            box(W,(0,0,6.8),(10.25,1,9.4),.34)
            box(Dk,(0,-.48,6.8),(9.7,.47,8.87),.18)
            label(title,0,-.76,10,6,1.26,'cup')
            for i,name in enumerate(['JET','NOVA','ECHO']):
                z=8-i*2
                box('ink',(0,-.74,z),(9,.13,1.75))
                label(str(i+1),-3.74,-.85,z,.63,.94,'cup')
                label(name,-.99,-.85,z,2.95,1,W)
                label(str(values[i]),2.9,-.85,z,2.26,1,L)
    for r,m in [(5.47,A),(4.96,W),(4.56,'ink')]:
        ring(m,(0,-.68,6.61),r,.26,.25,24,(X,0,0))
    disc(K,(0,-3,1.35),3.65,2.7,8,.28)
    with at(0,-3,2.7):record('LeagueCup',cup)
    for i,(rank,m,h) in enumerate([(2,B,1.45),(1,'cup',2.13),(3,'wood',1.06)]):
        x=(i-1)*6.1
        disc(K,(x,-8,h/2),3.14,h,8,.14)
        disc(m,(x,-8,h),3.16,.32,8,.09)
        label(str(rank),x,-10.93,h/2,.73,h*.62,L)
        if i!=1:
            with at(x*2.23,-3.3,.03):
                F=F@Matrix.Scale(.49,4)
                record('LeagueCup',cup)
# Training hall, native Blender axes, with the room centre 250 studs left of the lobby
F=T((-250,0,0))
ref(120,70,12)
box(V,(-48,-5,1.5),(2,2,3),.15)
def borrowed(asset,prefix,pos,team=False):
    with bpy.data.libraries.load(str(D.parents[1]/'blender'/(asset+'.blend'))) as (src,dest):
        dest.objects=[n for n in src.objects if n.startswith(prefix) and 'Collision' not in n]
    for ob in dest.objects:
        if ob.type!='MESH':continue
        mx=ob.matrix_basis.copy();par=ob.parent
        while par:mx=par.matrix_basis@mx;par=par.parent
        ob.parent=None;ob.matrix_world=F@T(pos)@mx
        b.coll('Ref').objects.link(ob)
        if team:
            for slot in ob.material_slots:
                if 'Orange' in slot.name:slot.material=M['glow_violet' if 'Emissive' in slot.name else V]
                if 'Vortex' in slot.name:slot.material=M['turf']
borrowed('goal','BR_Goal_',(-51,16,0),True)
borrowed('bomb','BR_Bomb_',(2,0,1.5))
def player(color,num):
    for s in [-1,1]:
        box('ink',(s*.51,0,1.08),(.89,1,2.1),.12)
        box(W,(s*.51,-.18,.35),(.98,1.32,.65),.12)
        box(color,(s*1.47,0,3.08),(.85,.99,1.93),.16,(s*.2,0,s*.09))
        box(K,(s*1.47,-s*.22,2.28),(.89,1.01,.73),.12)
    box(color,(0,0,3),(2.01,1.12,2.04),.22)
    label(num,0,-.57,3.12,1.25,1.15,W)
    box(W,(0,0,4.81),(1.68,1.49,1.61),.31)
    box('ink',(0,-.64,4.85),(1.58,.38,.69),.18)
    box(color,(0,0,5.51),(1.66,1.49,.32),.14)
with at(-48,0,0,X):player(V,'00')
group('Training')
box('turf',(0,0,.008),(120,70,.016))
for i in range(-5,6):box(S,(10*i,0,.019),(.08,70,.005))
for j in range(-3,4):box(S,(0,j*10,.022),(120,.09,.005))
for s in [-1,1]:
    for x,y,a,w in [(0,s*35,0 if s==1 else pi,120),(s*60,0,-s*X,70)]:
        with at(x,y,0,a):
            for z,d,m in [(2,4,'ink'),(7,5.9,W),(10.83,1.69,V),(11.8,.22,'glow_violet')]:
                box(m,(0,-.08,z),(w,.19,d))
            for i in range(-w//2+5,w//2,10):
                box(S,(i,-.21,6),(.27,.16,11.98))
            box(V,(0,-1.25,.032),(w-2,.51,.012))
    for j in [-1,1]:
        with at(63*s,38*j,0,-s*X+s*j*.76):record('FloodTower',pylon)
        with at(34*s,37*j,0,0 if j==1 else pi):record('Skybox',deck)
        with at(s*21,j*34,0,0 if j==1 else pi):record('Flag'+V,lambda:flag(V))
    bar(K,(-63,s*38,25),(63,s*38,25),.73)
    for j in range(-5,6):
        bar(S,(j*10-5,s*38,25),(j*10,s*38,21),.35)
        bar(S,(j*10,s*38,21),(j*10+5,s*38,25),.35)
    bar(K,(-63,s*38,21),(63,s*38,21),.64)
    bar(K,(s*63,-38,25),(s*63,38,25),.72)
    with at(0,s*34,0,0 if s==1 else pi):
        box(K,(0,0,8),(32,1,6),.47)
        label('PRACTICE',0,-.54,8,22,4,L)
        for j in [-1,1]:crest(33*j,-.1,7,2.24,V)
with at(59.1,-12,0,-X):record('ReturnGate',lambda:gate('LOBBY'))
box(W,(0,0,.036),(.41,68,.01))
disc('ink',(0,0,.048),12,.01,48)
ring(W,(0,0,.061),12,.66,.012,48)
ring(G,(2,0,.07),3.5,.35,.012)
for r,w,m in [(9,.4,W),(8.3,.17,V),(4,.5,V)]:ring(m,(-48,0,.039),r,w,.012)
for j in [-1,1]:
    box(W,(0,23*j,.041),(96,.26,.009))
    for i in range(-9,10):box(W,(5*i,24*j,.041),(.23,2 if i%2 else 1,.01))
    for i in range(5):arrow(V,32-i*12,18*j,2,X)
with at(-59,0,0,X):
    for x,txt in [(16,'SCORE'),(0,'SPAR'),(-19,'DASH')]:
        box('ink',(x,0,14.9),(15.5,2,5.8),.5)
        label(txt,x,-1.1,14.9,12,3.64,L)
# Preview contestants are excluded from exports.
F=R(pi)
group('Cast')
for x,y,a,m,n in [(-22,12,-.22,O,'17'),(-20,8,2.14,C,'04'),(16,5,-1.24,H,'09'),(22,5,-2.4,V,'23'),(-24,-1,.38,O,'03')]:
    with at(x,y,0,a):player(m,n)


F=T((-250,0,0))
group('Training')
for s in [-1,1]:
    box('ink',(0,28*s,.028),(104,9,.006))
    for j in range(-4,5):
        box(V,(j*10,29*s,.043),(4.5,1.6,.01),0,(0,0,-s*.48))
    for x in [-21,21]:
        bar(K,(x,34*s,21),(x,38*s,21),.36)
    for i in range(-5,6):
        with at(i*10,34.6*s,0,0 if s>0 else pi):
            box(V,(0,0,2.1),(9.7,.2,1.1))
            for j in range(3):box('ink',(j-3.9,-.15,2.1),(.52,.15,1.16),0,(0,.44,0))
for i in range(4):
    for j in range(2):
        box(W if (i+j)%2 else 'ink',(-43+j*1.6,-21+i*1.6,.055),(1.59,1.59,.01))
with at(-59,0,0,X):
    for i in [-30,-10,9,27]:
        for j in range(3):box(V,(i+j,-.65,6.88),(.7,.3,5.86),0,(0,.31,0))
    for i in range(3):box('glow_violet',(-19,-1,3+i*.67),(8-i*1.2,.17,.22))
    label('PARRY',0,-.7,7,8,1.75,'ink')

# Vary the upper city silhouette, with trackside light bars.
F=R(pi)
group('Skyline')
rng=random.Random(32)
for i in range(32):
    with at(0,0,0,i*tau/32):
        y=rng.uniform(76,106);h=rng.uniform(14,46);w=rng.uniform(9,16)
        if i%3:
            box('court',(-w*.36,y-6.68,h*.5),(w*.13,.46,h))
            box('ice',(0,y-6.7,h-11),(w,.46,1.2))
        if i%4==1:
            disc(S,(0,y,h+5),2.6,7,8)
            disc(W,(0,y,h+8.5),2.9,1,8)
            bar(K,(0,y,h+9),(0,y,h+16),.54)
group('Gallery')
for j in [-1,1]:
    for s in [-1,1]:
        with at(42*s,20*j,0,-s*X):
            for i in [-1,1]:box(S,(i*10,3,5.7),(1.5,1.7,13),.2)
        with at(28*s,j*32,0,0 if j>0 else pi):
            for i in [-1,1]:box(S,(i*10,3,5.7),(1.5,1.7,13),.2)
group('Club')
with at(0,-28,0,pi):
    box('ink',(0,-.7,5.3),(32,.18,3.5),.08)
    label('GRAB THE BOMB    /    STAND ON THE ENEMY RING',0,-.83,5.31,29.6,1.32,L)
    for s in [-1,1]:
        box(W,(s*16,-.67,10),(.24,.26,4))
        for j in range(3):box('ink',(s*(12.45+j*1.27),-.61,3),(.75,.2,.81),0,(0,-.46,0))



F=Matrix.Identity(4)
group('Anchors')
for name,p,d in [('Entry',(-39,0,3.75),(3,10,7.5)),('Exit',(-190.9,-12,3.75),(3,10,7.5)),('Score',(-301,16,.3),(8,8,.6))]:
    ob=box(V,p,d) if name!='Score' else disc(V,p,4,.6,32)
    ob.name=name;ob.hide_render=True;ob.display_type='WIRE'
b.coll('Anchors').hide_viewport=True
for name,p in [('LobbySpawn',(0,18,3.5)),('PracticeSpawn',(-202,0,3)),('Dummy',(-298,0,3)),('Bomb',(-248,0,1.5))]:
    b.empty(name,p,b.coll('Anchors'),'ARROWS',2)
