import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from thumblib import *
reset(); world(s=.8); floor("#3A4A9A")
a=Avatar("orange","grin","#F2B98A"); a.pose((-2.6,0,2.6),(0,0,0),waist=(0,0,10),legL=(25,0,0),legR=(-20,0,0),kneeL=20,kneeR=30)
h=hammer("kiln",ORANGE); held(a,h,(1.0,1.2,3.4),(.35,-.25,1),(0,1,0),1.0)
b=Avatar("blue","panic","#8A5434"); b.pose((2.8,0,2.6),(0,0,0)); bo=bomb(3); bo.place(b.root@Matrix.Translation((0,1.75,3.1)))
b.reach("L",(-1.2,1.75,2.9),(0,.3,1)); b.reach("R",(1.2,1.75,2.9),(0,.3,1))
cam=camera((0,14,5),(0,0,3.4),38); rig(cam,(0,0,3),12,cL=CYAN,cR=ORANGE)
render("test",32,50)
