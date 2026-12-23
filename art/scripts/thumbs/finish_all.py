"""Grade the rendered passes into the final 1920x1080 thumbnails.   python finish_all.py [ids] [--out dir] [--w 1920]"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.dont_write_bytecode = True
import grade; from concurrent.futures import ProcessPoolExecutor
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "thumbnails")
RAY = lambda c, col, n=70, r0=.30, seed=1, a=.5: dict(c=c, n=n, r0=r0, col=col, seed=seed, a=a)
CFG = {
 "01": ("last-second", dict(halo="#7FD8FF", halo_a=.35, haze="#2B62E8", haze_a=.62, lines=[RAY((.55, .42), "#BFE8FF", 60, .40, 3, .28)], sat=1.2, contrast=1.14)),
 "02": ("dunk", dict(halo="#FFFFFF", halo_a=.35, outline="#FFFFFF", outline_w=5, bg_gain=.98, sat=1.2, contrast=1.16)),
 "03": ("big-hammer", dict(halo="#FFFFFF", halo_a=.3, outline="#FFFFFF", outline_w=6, lines=[RAY((.42, .45), "#FFF6C8", 64, .30, 5, .75)], sat=1.2, contrast=1.12, vig=.06, bg_gain=1.25)),
 "04": ("parry", dict(halo="#FFFFFF", halo_a=.2, outline="#FFFFFF", outline_w=5, lines=[RAY((.5, .26), "#FFE9B0", 80, .34, 8, .28)], sat=1.18, contrast=1.14, texts=[dict(body="PARRY!", xy=(.5, .81), px=200, fill=("#FFFFFF", "#FFD23F"), rot=4)])),
 "05": ("seal-hammer", dict(halo="#FFFFFF", halo_a=.35, outline="#FFFFFF", outline_w=6, lines=[RAY((.32, .5), "#FFFFFF", 54, .34, 2, .42)], sat=1.24, contrast=1.14, vig=.06, bg_sat=1.35)),
 "06": ("explosion", dict(exposure=.95, halo="#FFB040", halo_a=.12, bg_gain=.92, bloom=.38, sat=1.14, contrast=1.16)),
 "07": ("chase", dict(halo="#9FE0FF", halo_a=.35, haze="#2F6BFF", haze_a=.75, lines=[RAY((.42, .45), "#BFE0FF", 64, .42, 4, .25)], sat=1.2, contrast=1.12)),
 "08": ("collection", dict(halo="#FFFFFF", halo_a=.25, outline="#FFFFFF", outline_w=5, sat=1.16, contrast=1.14)),
 "09": ("thunder-slam", dict(halo="#FFFFFF", halo_a=.3, outline="#FFFFFF", outline_w=5, lines=[RAY((.38, .5), "#DDF0FF", 60, .36, 6, .4)], sat=1.18, contrast=1.14)),
 "11": ("goal", dict(halo="#FFFFFF", halo_a=.3, outline="#FFFFFF", outline_w=5, sat=1.16, contrast=1.14, vig=.12, texts=[dict(body="GOAL!", xy=(.5, .81), px=230, fill=("#FFFFFF", "#FFD23F"), rot=4)])),
 "12": ("one-against-four", dict(halo="#7FD8FF", halo_a=.25, haze="#2B62E8", haze_a=.55, sat=1.18, contrast=1.14)),
 "13": ("loose-bomb", dict(halo="#FFFFFF", halo_a=.3, outline="#FFFFFF", outline_w=6, lines=[RAY((.5, .5), "#F4FFD0", 64, .40, 5, .4)], sat=1.14, contrast=1.12, vig=.08)),
 "14": ("frozen", dict(halo="#BFEFFF", halo_a=.3, outline="#FFFFFF", outline_w=4, lines=[RAY((.42, .5), "#CFE8FF", 50, .42, 2, .25)], sat=1.18, contrast=1.14, vig=.12)),
 "15": ("look-up", dict(halo="#FFFFFF", halo_a=.3, outline="#FFFFFF", outline_w=5, lines=[RAY((.42, .42), "#FFFFFF", 60, .38, 3, .30)], sat=1.18, contrast=1.14)),
 "16": ("hot-dog-hammer", dict(halo="#FFFFFF", halo_a=.35, outline="#FFFFFF", outline_w=6, lines=[RAY((.4, .5), "#FFFFFF", 60, .34, 7, .5)], sat=1.18, contrast=1.13, vig=.06)),
 "17": ("too-big-a-bomb", dict(halo="#FFD9A0", halo_a=.4, outline="#FFFFFF", outline_w=5, lines=[RAY((.5, .42), "#FFD08A", 64, .32, 4, .45)], sat=1.16, contrast=1.13, vig=.12)),
 "18": ("food-fight", dict(halo="#FFFFFF", halo_a=.3, outline="#FFFFFF", outline_w=6, lines=[RAY((.5, .5), "#FFF6C8", 64, .36, 9, .6)], sat=1.16, contrast=1.13, vig=.06)),
 "19": ("shh", dict(halo="#7FD8FF", halo_a=.25, sat=1.18, contrast=1.14)),
 "20": ("launch-pad", dict(halo="#E8FFC0", halo_a=.3, lines=[RAY((.5, .40), "#DFF0FF", 60, .36, 6, .30)], sat=1.18, contrast=1.14)),
 "10": ("one-second-left", dict(halo="#FF7A3A", halo_a=.4, lines=[RAY((.40, .16), "#FF7A3A", 60, .30, 9, .22)], sat=1.16, contrast=1.14)),
}
def one(a):
    i, out, w = a; n, c = CFG[i[:2]]; n += "-everyday" if i.endswith("b") else ""; p = os.path.join(out, f"{i}-{n}.png"); im = grade.finish("t"+i, size=(w, w*9//16), **c); im.save(p, optimize=True); return p
if __name__ == "__main__":
    a = sys.argv[1:]; g = lambda k, d: a[a.index(k)+1] if k in a else d; out = g("--out", OUT); w = int(g("--w", 1920)); ids = [x for x in a if x[:2] in CFG and x[2:] in ("", "b")] or list(CFG); os.makedirs(out, exist_ok=True)
    with ProcessPoolExecutor(4) as ex: print(*ex.map(one, [(i, out, w) for i in ids]), sep="\n")
