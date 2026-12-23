"""Quick look at the whole cast, front and back.  blender -b --factory-startup -P test_rig.py"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from thumblib import *
reset(); world(s=.8); floor("#3A4A9A"); S = ("#F7C7A0", "#E0A070", "#8A5434", "#F7C7A0", "#C98A5A", "#F7C7A0")
for i, (k, f) in enumerate(zip(("swept", "spiky", "puffs", "tail", "curly", "beanie"), ("smug", "shout", "cheer", "cheer", "sneak", "grin"))):
    for row, r in ((0, 168), (1, 20)): Avatar("orange" if i % 2 == 0 else "blue", f, S[i], kit="casual", look=k).pose(((i-2.5)*4.3, row*7, 2.6+row*5.6), (0, 0, r), head=1.3)
cam = camera((0, -26, 7), (0, 0, 5.4), 52); rig(cam, (0, 0, 4), 16, cL=CYAN, cR="#FFFFFF"); render("test", 10, 60)
