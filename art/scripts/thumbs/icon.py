"""Square game icons.  blender -b --factory-startup -P icon.py -- hug|bomb|seal [--pct 40 --spp 8] [--frame], then python icon_finish.py"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from thumblib import *
LIGHT = "#F7C7A0"
def head_of(a): return a.world(a.X["neck"] @ V((0, 0, 4.6)))

def hug():       # scared player hugging the lit bomb
    cam = camera((0, -10, 4.3), (0, 0, 4.05), 35, -4)
    a = Avatar("orange", "panic", LIGHT, kit="casual"); a.pose((.62, 0, 2.15), (-4, 3, 184), neck=(4, 0, 0), head=1.85)
    B = aimed((-.55, -1.95, 2.35), (-.42, -.05, 1), 170, .98); bomb(12).place(B); a.reach("R", (-1.75, -1.5, 1.9), (0, -.4, 1), world=True); a.reach("L", (.75, -1.75, 1.75), (0, -.4, 1), world=True)
    sp = B @ V((.59, 0, 2.68)); streaks(sp, 40, .25, 1.6, .024, "#FFC83A", 9, None, 180, 4, hero=1); rig(cam, (0, 0, 4), 8, 1050, 1900, 1900, "#FFFFFF", "#FFFFFF", 380); point(sp+V((0, -.6, 0)), 90, .2, "#FFC04A"); where("head/bomb/spark", cam, head_of(a), B @ V((0, 0, 0)), sp)

def bomb_only():
    cam = camera((0, -10, .6), (0, 0, .85), 32); B = aimed((.35, 0, .05), (-.42, -.22, 1), 185, 1.16); bomb(12, heat=2.4).place(B); sp = B @ V((.59, 0, 2.68)); streaks(sp, 46, .3, 2.2, .03, "#FFC83A", 9, None, 180, 4, hero=1)
    rig(cam, (0, 0, .5), 8, 1000, 2100, 2100, "#FFFFFF", "#FFFFFF", 380); point(sp+V((0, -.6, 0)), 120, .2, "#FFC04A"); where("bomb/spark", cam, B @ V((0, 0, 0)), sp)

def seal():      # smug player with the seal hammer
    cam = camera((0, -10, 4.4), (-.12, 0, 4.35), 31, 3); H = V((-1.25, -1.3, 4.05))
    a = Avatar("orange", "smug", LIGHT, kit="casual"); a.pose((1.05, 0, 1.9), (0, -5, 198), waist=(0, 0, 8), neck=(0, 6, 0), head=1.65); held_at(a, hammer("skipper", CYAN), H, (-.20, -.10, 1), (.45, -1, -.02), 1.02, (("R", 1.2),))
    rig(cam, (0, 0, 4), 8, 1050, 1900, 1900, "#FFFFFF", "#FFFFFF", 400); where("head/seal", cam, head_of(a), H, H+V((0, 0, 1.75)))

if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--")+1:]; g = lambda k, d: type(d)(a[a.index(k)+1]) if k in a else d; reset(); world("#FFFFFF", "#C4CCE8", "#6A70A0", .8)
    dict(hug=hug, bomb=bomb_only, seal=seal)[a[0]](); render("icon_"+a[0], g("--spp", 48), g("--pct", 100), size=(1080, 1080))
