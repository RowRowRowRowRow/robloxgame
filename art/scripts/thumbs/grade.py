"""Finishing for the ad thumbnails: reads thumblib's EXR passes, adds bloom, coloured haze, hero pop, speed lines, tone curve, type.
Uses numpy + Pillow only."""
import numpy as np, struct, os, math, random
from PIL import Image, ImageDraw, ImageFont, ImageFilter
WORK = os.environ.get("THUMB_WORK", "."); FONTS = os.environ.get("THUMB_FONTS", ".")

def read_exr(path):
    """Uncompressed multi-part EXR (what Blender 5.3 writes) -> {channel: float32 array}."""
    b = open(path, "rb").read(); i = 8; heads = []; out = {}
    def s(i): j = b.index(b"\0", i); return b[i:j].decode("latin1"), j+1
    while b[i]:
        at = {}
        while b[i]:
            n, i = s(i); t, i = s(i); z = struct.unpack_from("<i", b, i)[0]; i += 4; at[n] = b[i:i+z]; i += z
        i += 1; heads.append(at)
    i += 1
    for at in heads:
        assert at["compression"][0] == 0, "EXR must be uncompressed"
        ch = []; c = at["channels"]; j = 0
        while c[j]:
            k = c.index(b"\0", j); ch.append((c[j:k].decode(), struct.unpack_from("<i", c, k+1)[0])); j = k+17
        x0, y0, x1, y1 = struct.unpack("<4i", at["dataWindow"]); W, H = x1-x0+1, y1-y0+1; off = np.frombuffer(b, "<u8", H, i); i += 8*H
        sz = lambda t: W*(2 if t == 1 else 4); buf = np.stack([np.frombuffer(b, np.uint8, sum(sz(t) for _, t in ch), int(o)+12) for o in off]); p = 0
        for n, t in ch: out[n] = np.frombuffer(buf[:, p:p+sz(t)].tobytes(), "<f2" if t == 1 else "<f4" if t == 2 else "<u4").reshape(H, W).astype(np.float32); p += sz(t)
    return out

def lin(h): h = h.lstrip("#"); c = np.array([int(h[i:i+2], 16)/255 for i in (0, 2, 4)], np.float32); return np.where(c > .04045, ((c+.055)/1.055)**2.4, c/12.92)
def to_srgb(x): x = np.clip(x, 0, 1); return np.where(x > .0031308, 1.055*x**(1/2.4)-.055, 12.92*x)
def lum(x): return x @ np.array([.2126, .7152, .0722], np.float32)
def blur(a, r):
    """Gaussian blur at reduced size: fast and smooth for big radii."""
    H, W = a.shape[:2]; k = max(1, int(r/3)); w, h = max(2, W//k), max(2, H//k); ch = a[..., None] if a.ndim == 2 else a; out = []
    for c in range(ch.shape[2]):
        im = Image.fromarray(ch[..., c].astype(np.float32), "F").resize((w, h), Image.BOX); x = np.asarray(im); s = r/k; n = int(s*3)+1; g = np.exp(-.5*(np.arange(-n, n+1)/s)**2); g /= g.sum()
        x = np.pad(x, n, "edge"); x = np.apply_along_axis(lambda v: np.convolve(v, g, "valid"), 0, x); x = np.apply_along_axis(lambda v: np.convolve(v, g, "valid"), 1, x)
        out.append(np.asarray(Image.fromarray(x.astype(np.float32), "F").resize((W, H), Image.BICUBIC)))
    r = np.stack(out, -1); return r[..., 0] if a.ndim == 2 else r

def load(name):
    e = read_exr(os.path.join(WORK, name+".exr")); f = lambda end: next(v for k, v in e.items() if k.endswith(end))
    rgb = np.stack([f("Combined."+c) for c in "RGB"], -1); hero = np.clip(next(v for k, v in e.items() if "hero" in k), 0, 1); return np.nan_to_num(rgb), np.clip(f("Mist.Z"), 0, 1), hero

def speedlines(W, H, c, n, r0, col, seed=1, w=(.002, .010), a=.8):
    """Radial comic lines, transparent near the centre c (0..1). Returns premultiplied rgb, alpha."""
    s = 2; im = Image.new("L", (W*s, H*s)); d = ImageDraw.Draw(im); rnd = random.Random(seed); cx, cy = c[0]*W*s, c[1]*H*s; R = W*s*1.3
    for i in range(n):
        t = 2*math.pi*(i+rnd.random())/n; q = r0*(.75+rnd.random()*.7)*W*s; ww = rnd.uniform(*w)*2*math.pi
        d.polygon([(cx+q*math.cos(t), cy+q*math.sin(t)), (cx+R*math.cos(t-ww), cy+R*math.sin(t-ww)), (cx+R*math.cos(t+ww), cy+R*math.sin(t+ww))], fill=int(255*a*rnd.uniform(.4, 1)))
    m = np.asarray(im.resize((W, H), Image.LANCZOS), np.float32)/255; return lin(col)*m[..., None], m

def finish(name, out=None, exposure=1.0, bloom=.5, thresh=1.0, haze=None, haze_a=0, hero_gain=1.0, bg_gain=1.0, bg_sat=1.0, halo=None, halo_a=0, halo_r=40, lines=None, outline=None, outline_w=0,
           sat=1.15, contrast=1.12, vig=.25, sharpen=.5, tint=None, texts=(), size=(1920, 1080)):
    rgb, mist, hero = load(name); H, W = hero.shape; k = W/1920; h = hero[..., None]; rgb = rgb*exposure
    if haze is not None: m = (mist*haze_a)[..., None]*(1-h); rgb = rgb*(1-m)+lin(haze)*m
    g = lum(rgb)[..., None]; rgb = (g+(rgb-g)*(bg_sat*(1-h)+h))*(bg_gain*(1-h)+hero_gain*h)
    if lines:
        for L in lines: p, m = speedlines(W, H, **L); m = m[..., None]*(1-h); rgb = rgb*(1-m)+p*(1-h)*L.get("gain", 1) if "gain" in L else rgb*(1-m)+p*(1-h)
    if halo: gl = np.clip(blur(hero, halo_r*k)*1.6, 0, 1)*(1-hero); rgb = rgb+lin(halo)*(gl*halo_a)[..., None]
    if outline and outline_w:
        mk = Image.fromarray((hero*255).astype(np.uint8)); r = max(1, int(round(outline_w*k))); dil = np.clip(blur(hero, r*.75)*3.2, 0, 1); dil = np.where(dil > .5, np.clip((dil-.5)*4, 0, 1), 0); o = (dil*(1-hero))[..., None]; rgb = rgb*(1-o)+lin(outline)*o
    br = np.clip(rgb-thresh, 0, 12); br = sum(blur(br, r*k)*w for r, w in ((6, .5), (22, .32), (70, .22), (170, .12))); rgb = rgb+br*bloom
    x = rgb; pk = x.max(-1, keepdims=True)+1e-6                                  # soft shoulder on the peak keeps hue, a little per-channel burn keeps highlights hot
    f = lambda v: np.where(v < .7, v, .7+.3*(1-np.exp(-(v-.7)/.55))); keep = x/pk*f(pk); burn = f(x); x = keep*.6+burn*.4
    s = to_srgb(x); s = np.clip((s-.5)*contrast+.5+.0, 0, 1) if contrast == 1 else np.clip(s+(contrast-1)*np.sin((s-.5)*2*np.pi)*.22*1.0, 0, 1)
    g = lum(s)[..., None]; s = np.clip(g+(s-g)*sat, 0, 1)
    if tint is not None: s = np.clip(s*(1-.12)+.12*np.array(tint), 0, 1)
    yy, xx = np.mgrid[0:H, 0:W]; r = np.sqrt(((xx/W-.5)*1.15)**2+((yy/H-.5)*1.05)**2); s = s*(1-vig*np.clip((r-.32)/.45, 0, 1)**1.6*(1-hero*.6))[..., None]
    im = Image.fromarray((s*255+.5).astype(np.uint8)).resize(size, Image.LANCZOS)
    if sharpen: im = im.filter(ImageFilter.UnsharpMask(1.6, int(sharpen*100), 2)); im = im.filter(ImageFilter.UnsharpMask(26, int(sharpen*28), 0))
    for t in texts: im = type_on(im, **t)
    if out: im.save(out, quality=95, subsampling=0) if out.endswith("jpg") else im.save(out, optimize=True)
    return im

def type_on(im, body, xy, px, fill=("#FFFFFF", "#FFE27A"), font="LuckiestGuy-Regular.ttf", stroke=.11, ink="#14101F", rot=0, shadow=.07, anchor="mm", skew=0, outer=None):
    """Chunky display type: gradient fill, thick ink stroke, hard drop shadow, optional outer rim."""
    s = 2; W, H = im.size; px = int(px*W/1920); F = ImageFont.truetype(os.path.join(FONTS, font), px*s); sw = int(px*s*stroke); L = Image.new("RGBA", (W*s, H*s)); d = ImageDraw.Draw(L); c = (W*s//2, H*s//2); sh = int(px*s*shadow)
    if outer: d.text((c[0], c[1]+sh), body, font=F, fill=outer, stroke_width=int(sw*1.75), stroke_fill=outer, anchor=anchor)
    for q in range(sh, -1, -2): d.text((c[0], c[1]+q), body, font=F, fill=ink, stroke_width=sw, stroke_fill=ink, anchor=anchor)
    m = Image.new("L", L.size); ImageDraw.Draw(m).text(c, body, font=F, fill=255, anchor=anchor); x0, y0, x1, y1 = m.getbbox(); a, b = [np.array([int(f[i:i+2], 16) for i in (1, 3, 5)], np.float32) for f in fill]
    t = np.clip((np.arange(H*s)-y0)/max(1, y1-y0), 0, 1)[:, None, None]; gr = np.broadcast_to(a+(b-a)*t, (H*s, W*s, 3)).astype(np.uint8); L.paste(Image.fromarray(gr), (0, 0), m)
    if skew: L = L.transform(L.size, Image.AFFINE, (1, skew, -skew*c[1], 0, 1, 0), Image.BICUBIC)
    L = L.rotate(rot, Image.BICUBIC, center=c).resize((W, H), Image.LANCZOS); base = im.convert("RGBA"); lay = Image.new("RGBA", im.size); lay.paste(L, (int(xy[0]*W-W/2), int(xy[1]*H-H/2))); return Image.alpha_composite(base, lay).convert("RGB")
