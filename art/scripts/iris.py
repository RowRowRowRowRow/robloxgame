"""The exposed bomb carrier's iris: one leaf cut from the bomb's casing (used eight times by rotation) and its light.
Run:   python art/scripts/iris.py [out folder]        -> art/exports/iris/*.png   (numpy and Pillow, no Blender)
Leaf space: x = s along the edge, y = n outwards (image top), 100 px a unit; the edge is n = -s*s/52. The leaf is shaded
as a height field, lit only from overhead and from its own edge, so it may be turned to any angle. Left half: s -8.49..1.75,
right half: 1.75..11.99, both n -2.40..5.28 (1024 x 768). Above n 4.4 the body is flat FLAT. Straight alpha."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

OUT = Path(sys.argv[1]) if len(sys.argv) > 1 and __name__ == "__main__" else Path(__file__).resolve().parents[1]/"exports/iris"
PX, SS, S0, N1, SEAM, WIDE, TALL = 100, 2, -8.49, 5.28, 1.75, 2048, 768
CURVE = 26
FLAT = "#171930"
CELLS = [(-9.4, -7.2), (-6.9, -4.1), (-3.8, -1.2), (-.9, 1.6), (1.9, 4.6), (4.9, 7.0), (7.3, 9.6), (9.9, 10.8), (11.1, 11.95)]
CELL_N, CELL_R, SLOT_R = .80, .135, .215
BOLTS = [-7, -3.6, -.2, 3.2, 6.6, 10]
VENTS = [(s+.3, s+2) for s in (-6.4, -3, .4, 3.8, 7.2)]
f32 = np.float32

def lin(h):
    c = np.array([int(h[i:i+2], 16)/255 for i in (1, 3, 5)]); return np.where(c > .04045, ((c+.055)/1.055)**2.4, c/12.92).astype(f32)
def srgb(c): c = np.clip(c, 0, 1); return np.where(c > .0031308, 1.055*np.maximum(c, 1e-9)**(1/2.4)-.055, c*12.92)
def sm(a, b, x): t = np.clip((x-a)/(b-a), 0, 1); return t*t*(3-2*t)
def mix(a, b, t): return a+(b-a)*t[..., None]
def blur(a, r):
    """Gaussian, r in pixels, edges held."""
    k = np.exp(-.5*(np.arange(-int(3*r)-1, int(3*r)+2)/r)**2); k = (k/k.sum()).astype(f32); p = len(k)//2
    for ax in (0, 1):
        q = np.pad(a, [(p, p) if i == ax else (0, 0) for i in (0, 1)], mode="edge"); n = a.shape[ax]
        a = sum(w*(q[i:i+n] if ax == 0 else q[:, i:i+n]) for i, w in enumerate(k))
    return a
def half(a): return (a[::2, ::2]+a[1::2, ::2]+a[::2, 1::2]+a[1::2, 1::2])/4

U = PX*SS
N, S = np.mgrid[0:TALL*SS, 0:WIDE*SS].astype(f32); N = N1-(N+.5)/U; S = S0+(S+.5)/U
E = N+S*S/(2*CURVE)          # distance out from the leaf's edge
AA = .6/U
def inside(d): return sm(-AA, AA, d)
def capsule(s0, s1, n, r): return np.hypot(np.maximum(np.maximum(s0+r-S, S-(s1-r)), 0), E-n)   # distance from its spine

def height():
    """How high the leaf stands at every pixel, and masks for what it is made of."""
    def slab(a, b, z, bev, crown=0):
        d = np.minimum(E-a, b-E); up = np.sin(np.clip(d/bev, 0, 1)*np.pi/2)**.8; x = np.clip((E-(a+b)/2)/((b-a)/2), -1, 1)
        return np.where(d > 0, z*up+crown*(1-x*x), 0)
    lip = slab(.02, .185, .10, .045); a = slab(.25, 1.42, .14, .075, .035); b = slab(1.53, 3.28, .19, .085, .045)
    c = np.where(E > 3.39, .24*np.sin(np.clip((E-3.39)/.1, 0, 1)*np.pi/2)**.8, 0)
    h = np.maximum.reduce([lip, a, b, c]).astype(f32); m = dict(lip=inside(E-.02)*inside(.185-E), shell=np.maximum.reduce([inside(E-.25)*inside(1.42-E), inside(E-1.53)*inside(3.28-E), inside(E-3.39)]))
    slot = np.full_like(h, 9); cell = slot.copy(); vent = slot.copy(); bolt = slot.copy()
    for s0, s1 in CELLS: slot = np.minimum(slot, capsule(s0-.09, s1+.09, CELL_N, SLOT_R)); cell = np.minimum(cell, capsule(s0, s1, CELL_N, CELL_R))
    for s0, s1 in VENTS:
        for n in (2.12, 2.40, 2.68): vent = np.minimum(vent, capsule(s0, s1, n, .075))
    for s in BOLTS: bolt = np.minimum(bolt, np.hypot(S-s, N-(2.4-s*s/(2*CURVE))))
    h = np.where(slot < SLOT_R, h-.13*sm(0, .055, SLOT_R-slot), h); h = np.where(vent < .075, h-.09*sm(0, .05, .075-vent), h)
    h = np.where(cell < CELL_R, .03+.13*np.sqrt(np.maximum(0, 1-(cell/CELL_R)**2)), h)
    seat = sm(.24, .19, bolt); h = h-.05*seat*(bolt > .165); top = .20+.13*np.sin(np.clip((.165-bolt)/.05, 0, 1)*np.pi/2); hexd = np.where(bolt < .07, -.05*sm(.07, .055, bolt), 0)
    h = np.where(bolt < .165, top+hexd, h)
    m.update(slot=inside(SLOT_R-slot), cell=inside(CELL_R-cell), vent=inside(.075-vent), bolt=inside(.165-bolt), seat=seat, celld=cell); return h.astype(f32), m

def body(h, m):
    gy, gx = np.gradient(h*U); gy = -gy                                  # up the image is +n
    nz = 1/np.sqrt(1+gx*gx+gy*gy); ny = -gy*nz
    # Overhead key, a little fill from the edge side, and the dark that gathers beside anything taller.
    key = .80*nz+.20*np.clip(.55*-ny+.83*nz, 0, 1)/.83
    ao = 1.0
    for r, k in ((5, 3.2), (16, 2.4), (44, 1.3)): ao = ao*np.exp(-k*np.maximum(blur(h, r)-h, 0)/(.12))**.55
    ao = np.clip(ao, .34, 1)
    t = sm(.2, 4.1, E); col = mix(lin("#363C66"), lin(FLAT), t); rub = lin("#121426")
    out = np.broadcast_to(rub, h.shape+(3,)).copy(); out = mix(out, col, m["shell"]); out = mix(out, lin("#F2EBDD"), m["lip"])
    out = mix(out, lin("#111324"), np.maximum(m["slot"], m["vent"])); out = mix(out, lin("#D9962A")*.8, m["bolt"])
    cz = np.sqrt(np.maximum(0, 1-(m["celld"]/CELL_R)**2)); out = mix(out, lin("#4A2A10"), m["cell"])*1
    lit = out*(key*ao)[..., None]
    # Soft-box reflections: a cool sheen on the crowns, a tight line on every bevel that faces the edge, a faint one behind.
    paint = m["shell"]*(1-m["slot"])*(1-m["vent"])*(1-m["bolt"]); sky = lin("#AEB9F2")
    face = np.exp(-((ny+.62)/.26)**2); back = np.exp(-((ny-.55)/.22)**2); crown = np.exp(-((ny+.045)/.05)**2)*sm(4.1, 2.6, E)
    lit += (paint*(.20*face+.045*back+.016*crown)*ao)[..., None]*sky
    lit += (m["lip"]*.12*face*ao)[..., None]; lit += (m["bolt"]*(.55*face+.18*back)*ao)[..., None]*lin("#FFE2A0")
    lit += (m["cell"]*(.05*np.exp(-((ny+.35)/.2)**2)+.02*cz))[..., None]*lin("#FFC98A")
    flat = sm(3.62, 4.15, E)[..., None]; lit = lit*(1-flat)+lin(FLAT)*flat     # nothing but the flat colour from here up
    a = inside(E+.05); d = np.maximum(-.05-E, 0); sh = .45*(1-sm(0, .35, d))**1.25*sm(-2.40, -2.20, N)
    dark = lin("#070812"); al = a+sh*(1-a); rgb = (lit*a[..., None]+dark*(sh*(1-a))[..., None])/np.maximum(al, 1e-6)[..., None]
    return srgb(np.where(al[..., None] > 1e-5, rgb, dark)), al

def spill(h, m):
    """The bomb's light: a lamp just past the edge and a little above the leaf, with the shadows its relief throws."""
    ly, lz = -.32, .50; gy, gx = np.gradient(h*U); gy = -gy; nz = 1/np.sqrt(1+gx*gx+gy*gy); ny, nx = -gy*nz, -gx*nz
    dy, dz = ly-E, lz-h; L = np.hypot(dy, dz); ndl = np.maximum(ny*dy+nz*dz, 0)/L
    vis = np.ones_like(h)
    for i in range(1, 61):                                                # march back towards the lamp
        k = int(round(i**1.35*1.2)); 
        if k >= h.shape[0]: break
        q = np.concatenate([h[k:], np.repeat(h[-1:], k, 0)]); step = k/U; f = step/np.maximum(E-ly, 1e-3); ray = h+dz*f
        vis = np.minimum(vis, np.where(f < 1, 1-sm(-.004, .02, q-ray), 1))
    fall = 1/(1+(np.maximum(E, 0)/1.25)**1.8)*sm(3.1, 1.6, E); hv = np.zeros_like(h)+vis
    r = blur(ndl*blur(hv, 2.2)*fall, 1.2)
    glint = np.exp(-((ny+.75)/.3)**2)*fall*blur(hv, 1.5)*(1-m["cell"])
    on = 1.5*r**2.1*(1-.45*m["lip"])*(1-.6*m["cell"])+.85*glint*m["shell"]*(1-m["bolt"])+1.5*glint*m["bolt"]+.25*glint*m["lip"]
    on = np.where(E > -.05, on, 0)*inside(E+.05)
    d = np.maximum(np.abs(E+.016)-.022, 0); line = np.exp(-(d/.017)**2)     # the hot line itself
    out = np.maximum(-.02-E, 0); halo = (.52*np.exp(-out/.085)+.24*np.exp(-out/.32))*(1-sm(.75, 1.15, out)); inn = .30*np.exp(-np.maximum(E, 0)/.07)
    a = 1-(1-line)*(1-np.clip(on, 0, .92))*(1-np.where(E < -.02, halo, inn)*.95)
    return a*sm(-2.40, -2.12, N)

def fuse(m):
    d = m["celld"]; x = np.clip(d/CELL_R, 0, 1); core = inside(CELL_R-d); o = np.maximum(d-CELL_R, 0)
    halo = (.40*np.exp(-o/.05)+.27*np.exp(-o/.20))*(1-sm(.16, .42, o))
    t = sm(.30, 1, x)[..., None]*core[..., None]+(1-core[..., None])      # white core, amber rim: under a tint the rim goes a step deeper
    return 1-t*np.array([0, .20, .42], f32), np.maximum(core, halo)

def save(name, rgb, a, seed=1, tile=True):
    """Halve, dither (never over flat or empty areas) and write; a wide leaf picture is cut at the seam."""
    rng = np.random.default_rng(seed)
    if rgb is None: rgb = np.ones(a.shape+(3,), f32)
    al = half(a); p = np.stack([half(rgb[..., i]*a)/np.maximum(al, 1e-6) for i in range(3)], -1); raw = np.stack([half(rgb[..., i]) for i in range(3)], -1)
    p = np.where(al[..., None] > 1e-4, p, raw); im = np.concatenate([p, al[..., None]], -1)*255
    if tile: k = SEAM_X; im[:, k-1] = im[:, k] = (im[:, k-1]+im[:, k])/2
    tri = rng.random(im.shape)-rng.random(im.shape); near = np.abs(im-np.round(im)) > .02; edge = (im > .3) & (im < 254.6)
    im = np.round(im+tri*.5*(near & edge)); 
    if tile: im[:, SEAM_X] = im[:, SEAM_X-1]
    im = im.clip(0, 255).astype("uint8")
    for tag, q in ((("_l", im[:, :SEAM_X]), ("_r", im[:, SEAM_X:])) if tile else (("", im),)): Image.fromarray(q, "RGBA").save(OUT/f"{name}{tag}.png")
SEAM_X = int(round((SEAM-S0)*PX))

def polar(n):
    y, x = np.mgrid[0:n*SS, 0:n*SS].astype(f32); x = (x+.5)/SS-n/2; y = n/2-(y+.5)/SS; return x, y, np.hypot(x, y)
def star():
    """A bare light seen through eight leaves: a spike square to each leaf's edge."""
    x, y, r = polar(1024); a = np.zeros_like(r); lens = [1, .72, .64, .95, .92, .54, .58, 1.0]
    for ang, k in zip((44, 71, 109, 136, 224, 251, 289, 316), lens):
        for off, long, wide, power in ((0, 1, 4.2, 1), (4.2, .60, 1.7, .55), (-4.2, .52, 1.7, .55)):
            t = np.radians(ang+off); u, v = x*np.cos(t)+y*np.sin(t), -x*np.sin(t)+y*np.cos(t); q = np.clip(u/(505*k*long), 0, 1); w = wide*(1-q)**.8+.5
            a = np.maximum(a, np.where(u > 0, (np.exp(-(v/w)**2)+(.20*np.exp(-np.abs(v)/(w*3.2)) if not off else 0))*(1-q)**1.15*power, 0))
    a = 1-(1-np.clip(a, 0, 1))*(1-np.clip(1.15*np.exp(-(r/36)**2), 0, 1))*(1-.55*np.exp(-r/52))
    return a*sm(507, 440, r)
def glow(): r = polar(256)[2]/124; t = np.clip(1-r*r, 0, 1); return t**2*(.35+.65*np.exp(-3.2*r*r))
def ember():
    x, y, r = polar(128); th = np.arctan2(y, x); d = np.zeros_like(r)-99
    for k, (long, wide) in enumerate(((50, 11), (29, 9.5))):               # four long points, four short, like the bomb's own spark
        for j in range(4):
            t = np.pi/2*j+np.pi/4*k; u, v = x*np.cos(t)+y*np.sin(t), -x*np.sin(t)+y*np.cos(t); d = np.maximum(d, np.where(u > -2, wide*(1-u/long)-np.abs(v), -99))
    d = np.maximum(d, 13-r); body_ = sm(-.7, .7, d); hot = sm(1, 10, d+4*np.exp(-(r/16)**2)); col = mix(np.broadcast_to(lin("#FFB420"), r.shape+(3,)), lin("#FFD23F"), sm(0, 3.5, d)); col = mix(col, lin("#FFFBEA"), hot)
    halo = .55*np.exp(-np.maximum(r-9, 0)/11)*sm(61, 34, r); a = np.maximum(body_, halo); return srgb(col), a*sm(62.5, 58, r)

if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True); h, m = height()
    save("leaf_body", *body(h, m)); save("leaf_spill", None, spill(h, m)); save("leaf_fuse", *fuse(m))
    save("star", None, star(), tile=False); save("glow", None, glow(), tile=False); save("ember", *ember(), tile=False)
    print("flat", FLAT, "cells", CELLS)
