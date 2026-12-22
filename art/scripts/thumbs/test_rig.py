"""Quick look at the two player kits side by side.  blender -b --factory-startup -P test_rig.py"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from thumblib import *
reset(); world(s=.8); floor("#3A4A9A")
for x, r, f in ((-4.2, 180, "smug"), (0, 145, "panic"), (4.2, 0, "grin")): Avatar("orange", f, "#F7C7A0", kit="casual").pose((x, 0, 2.6), (0, 0, r), head=1.25, armL=(0, 0, 0))
cam = camera((0, -15, 4.6), (0, 0, 3.0), 42); rig(cam, (0, 0, 3), 12, cL=CYAN, cR="#FFFFFF"); render("test", 12, 50)
