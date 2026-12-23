import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from r6lib import *
reset(); sky(); sun()
studs("#5DBB4F")
L = [R6(torso="#F4661B", legs=NOOBLEG, face="smile"), R6(PALE, "grit", "orange1", "shortsW", "brown"), R6(BROWN, "laugh", "blue1", "shortsN", "bun", "#2A1C18"), R6(PEACH, "smirk", "flannel", "jeans", hats=("cap",)), R6(TAN, "evil", "hoodK", "khaki", hats=(("beanie", "#2F6FDE", "#F2F2F2"),)), R6(PALE, "scream", "suit", "suitleg", "girl", "#F0C95A"), R6(GREY, "blank", "stripes", "black", hats=(("phones", "#222226", "#E8402A"),))]
for i, a in enumerate(L):
    a.pose(((i-3)*3.0, 0, 3), (0, 0, 180+(-3+i)*-6), armL=(-20, 0, 0), armR=(25, 0, 0), legL=(15, 0, 0), legR=(-15, 0, 0), bAR=40 if i % 2 else 0)
h = hammer("kiln"); grip(L[1], h, (.9, .9, 3.4), (.35, .1, 1), (-.3, 1, 0), .9)
b = bomb(9); b.at((6.2, -3.2, 1.35), (0, 0, 30))
cam = camera((0, -17, 5.2), (0, 0, 3.0), 60)
shot("test", arg("--spp", 12), arg("--pct", 60))
