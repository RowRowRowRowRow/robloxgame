"""Grade the square icons onto a bright burst -> art/thumbnails/icons/*.png (512 x 512).   python icon_finish.py [out dir]"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.dont_write_bytecode = True
import numpy as np, grade
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "thumbnails", "icons"); raw = grade.load
BG = dict(blue=("#8FE6FF", "#0A62F0", "#C8F4FF"), yellow=("#FFF07A", "#FF9A0A", "#FFFBC8"), red=("#FF9A5A", "#C8102E", "#FFC08A"))
def burst(rgb, mist, hero, col, cx, cy, n=22):
    H, W = hero.shape; y, x = np.mgrid[0:H, 0:W]/np.float32(H); r = np.hypot(x-cx, y-cy); a, b, ray = map(grade.lin, BG[col]); k = np.clip(r/.80, 0, 1)[..., None]; bg = a*(1-k)+b*k
    w = np.clip(np.sin(np.arctan2(y-cy, x-cx)*n/1)*6+.5, 0, 1)*np.clip((r-.12)/.3, 0, 1)*.38; bg = bg*(1-w[..., None])+ray*w[..., None]; return rgb*hero[..., None]+bg*(1-hero[..., None]), mist, hero
for name, col, cx, cy in (("hug", "blue", .5, .42), ("hug", "yellow", .5, .42), ("bomb", "red", .5, .5), ("bomb", "yellow", .5, .5), ("seal", "yellow", .5, .45)):
    if not os.path.exists(os.path.join(grade.WORK, f"icon_{name}.exr")): continue
    grade.load = lambda n: burst(*raw(n), col, cx, cy); im = grade.finish("icon_"+name, size=(512, 512), halo="#FFFFFF", halo_a=.45, halo_r=60, outline="#FFFFFF", outline_w=20, sat=1.2, contrast=1.14, vig=0, bloom=.4, sharpen=.5); os.makedirs(OUT, exist_ok=True); im.save(os.path.join(OUT, f"icon-{name}-{col}.png"), optimize=True)
