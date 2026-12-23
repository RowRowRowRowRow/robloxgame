"""Put a supplied avatar picture into a daylight plate.
python drop_in.py 07 screenshot.png out.png [--x .42 --top .08 --h 1.02 --rot -4 --flip --w 1920]
The picture needs a plain background of one strong colour (green is best), or real transparency."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.dont_write_bytecode = True
import numpy as np, grade; from PIL import Image, ImageFilter
RAY = lambda c, n=60, r0=.36, seed=1, a=.5: dict(c=c, n=n, r0=r0, col="#FFFFFF", seed=seed, a=a)
# where the avatar goes: centre x, top y and height as shares of the picture; stroke in px at 1920 wide
SLOT = {"07": dict(x=.42, top=.05, h=1.08, rot=4, lines=(.42, .42), shadow=None), "08": dict(x=.5, top=.335, h=1.12, rot=0, lines=(.5, .5), shadow=None), "10": dict(x=.70, top=.07, h=1.02, rot=-3, lines=(.42, .2), shadow=None), "17": dict(x=.525, top=.385, h=.86, rot=0, lines=(.5, .4), shadow=(.5, 1.03, .16, .035))}

def smooth(x, a, b): t = np.clip((x-a)/(b-a), 0, 1); return t*t*(3-2*t)
def cut(path):
    """-> RGBA float cut-out, trimmed. Keys whatever plain colour fills the border."""
    im = Image.open(path); a = np.asarray(im.convert("RGBA"), np.float32)/255
    if im.mode in ("RGBA", "LA") and a[..., 3].min() < .1: rgb, al = a[..., :3], a[..., 3]
    else:
        rgb = a[..., :3]; H, W = rgb.shape[:2]; m = max(3, min(H, W)//60); edge = np.concatenate([rgb[:m].reshape(-1, 3), rgb[:H//2, :m].reshape(-1, 3), rgb[:H//2, -m:].reshape(-1, 3)]); key = np.median(edge, 0); off = float(np.mean(np.abs(edge-key).max(1) > .2))
        if off > .15: print(f"  !! the background isn't one plain colour ({off:.0%} of the border differs): the cut-out may be rough")
        n = lambda v: v/(v.sum(-1, keepdims=True)+.12); d = np.linalg.norm(n(rgb)-n(key[None, None]), axis=-1)                 # colour only, so shadows on the wall still go
        al = smooth(d, .13, .30); k = int(np.argmax(key)); o = [c for c in range(3) if c != k]
        if key[k] > max(key[o])*1.25: lim = np.maximum(rgb[..., o[0]], rgb[..., o[1]]); f = rgb.copy(); f[..., k] = np.minimum(rgb[..., k], lim+.02); rgb = f                    # take the wall's colour cast off the edges
        al = np.asarray(Image.fromarray((al*255).astype(np.uint8)).filter(ImageFilter.MedianFilter(5)).filter(ImageFilter.GaussianBlur(.7)), np.float32)/255; al = smooth(al, .25, .9)
        if k == 1:                                                                                              # green bounce just inside the edge
            r = max(4, H//90); core = np.asarray(Image.fromarray((al*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r)), np.float32)/255; band = (1-smooth(core, .80, .995))[..., None]
            cap = .35*np.maximum(rgb[..., 0], rgb[..., 2])+.65*(rgb[..., 0]+rgb[..., 2])/2; fix = rgb.copy(); fix[..., 1] = np.minimum(rgb[..., 1], cap*1.02); rgb = rgb*(1-band)+fix*band
    ys, xs = np.where(al > .5); return np.dstack([rgb, al])[ys.min():ys.max()+1, xs.min():xs.max()+1]

def place(c, W, H, x, top, h, rot=0, flip=False):
    im = Image.fromarray((np.clip(c, 0, 1)*255).astype(np.uint8), "RGBA"); hh = int(h*H); im = im.resize((max(1, int(im.width*hh/im.height)), hh), Image.LANCZOS)
    if flip: im = im.transpose(Image.FLIP_LEFT_RIGHT)
    w0 = im.width; im = im.rotate(rot, Image.BICUBIC, expand=True); L = Image.new("RGBA", (W, H)); L.paste(im, (int(x*W-im.width/2), int(top*H-(im.height-hh)/2))); return np.asarray(L, np.float32)/255

def stroke(al, px): return np.clip((np.clip(grade.blur(al, px*.62)*3.4, 0, 1)-.5)*4, 0, 1)
def screen(a, b): return 1-(1-a)*(1-b)
def over(a, b, m): return a*(1-m[..., None])+b*m[..., None]

def build(sc, shot, W=1920, **kw):
    H = W*9//16; k = W/1920; S = {**SLOT[sc], **{q: v for q, v in kw.items() if v is not None}}; ln = S["lines"]; f = lambda n, **q: np.asarray(grade.finish(n, size=(W, H), **q), np.float32)/255
    bg = f("d"+sc, haze="#A8DEFF", haze_a=.32, halo="#FFFFFF", halo_a=.15, outline="#1B1F3A", outline_w=4, lines=[RAY(ln)], sat=1.32, contrast=1.16, vig=0, bloom=.3, sharpen=.4)
    fg = f("d"+sc+"f", sat=1.2, contrast=1.08, vig=0, bloom=.4, sharpen=.4) if S.get("fg", True) and os.path.exists(os.path.join(grade.WORK, "d"+sc+"f.exr")) else None
    out = bg
    if S["shadow"]: cx, cy, rx, ry = S["shadow"]; yy, xx = np.mgrid[0:H, 0:W]; out = out*(1-.55*np.exp(-(((xx/W-cx)/rx)**2+((yy/H-cy)/ry)**2)*1.2))[..., None]
    if shot:
        A = place(cut(shot), W, H, S["x"], S["top"], S["h"], S["rot"], kw.get("flip", False)); rgb, al = A[..., :3], A[..., 3]
        lift = np.clip(rgb, 0, 1)**.92; g = lift.mean(-1, keepdims=True); rgb = np.clip(g+(lift-g)*1.18, 0, 1)                                                              # match the plate's brighter, richer colour
        m = int(40*k); pad = np.pad(grade.blur(al, 7*k), m, "edge"); s = lambda dx, dy: pad[m-int(dy*k):m-int(dy*k)+H, m-int(dx*k):m-int(dx*k)+W]; rim = np.clip(al-s(-13, 15), 0, 1)*al; low = np.clip(al-s(5, -26), 0, 1)*al
        rgb = screen(rgb, rim[..., None]*np.array([1, .97, .86])*.75); rgb = rgb*(1-low[..., None]*np.array([.42, .34, .18]))                                                # sun from the upper right, cool shade below
        glow = np.clip(grade.blur(np.clip(stroke(al, 12*k), 0, 1), 26*k), 0, 1); out = screen(out, glow[..., None]*.55); out = over(out, np.array([1, 1, 1.]), stroke(al, 13*k)); out = over(out, np.array([.075, .075, .15]), stroke(al, 8*k)); out = over(out, rgb, al)
    if fg is not None:
        e = grade.read_exr(os.path.join(grade.WORK, "d"+sc+"f.exr")); a = np.clip(next(v for n, v in e.items() if n.endswith("Combined.A") and "Noisy" not in n), 0, 1); a = np.asarray(Image.fromarray(a, "F").resize((W, H), Image.LANCZOS)).clip(0, 1)
        solid = np.clip(a*1.02, 0, 1)
        if shot and sc != "08": sh = np.roll(grade.blur(solid, 16*k), int(10*k), 0)*al*(1-solid); out = out*(1-.45*sh)[..., None]                                            # the prop's soft shadow on the avatar
        if sc != "08": out = over(out, np.array([.075, .075, .15]), stroke(solid, 7*k)*(1-solid))
        out = screen(out*(1-solid)[..., None], fg)
    return Image.fromarray((np.clip(out, 0, 1)*255+.5).astype(np.uint8))

if __name__ == "__main__":
    a = sys.argv[1:]; g = lambda k: float(a[a.index(k)+1]) if k in a else None
    im = build(a[0], None if a[1] == "none" else a[1], int(g("--w") or 1920), x=g("--x"), top=g("--top"), h=g("--h"), rot=g("--rot"), flip="--flip" in a); im.save(a[2], optimize=True); print(a[2])
