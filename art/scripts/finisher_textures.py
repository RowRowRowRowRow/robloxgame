"""K.O. finisher texture atlases, one per Legendary/Exclusive hammer (Cloud Nine keeps its own mist).

Each atlas is 1024x1024 with four 512px cells in a 2x2 grid (cell index 0..3, row-major). Colours are
baked in, so a finisher reads as its hammer even untinted. Output: art/textures/finishers/<id>.png

    python art/scripts/finisher_textures.py
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), "..", "textures", "finishers")
N = 1024  # cells are drawn at 2x and downsampled
rng = np.random.default_rng(7)


def hexc(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])


def grid():
    y, x = np.mgrid[0:N, 0:N].astype(np.float64)
    return (x + 0.5) / N * 2 - 1, (y + 0.5) / N * 2 - 1


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def rgba(col, alpha):
    """col: HxWx3 or 3-vector; alpha: HxW."""
    col = np.broadcast_to(col, alpha.shape + (3,)) if np.ndim(col) == 1 else col
    return np.dstack([np.clip(col, 0, 1), np.clip(alpha, 0, 1)])


def over(dst, src):
    a = src[..., 3:4]
    out = dst.copy()
    out[..., 3:4] = a + dst[..., 3:4] * (1 - a)
    safe = np.maximum(out[..., 3:4], 1e-6)
    out[..., :3] = (src[..., :3] * a + dst[..., :3] * dst[..., 3:4] * (1 - a)) / safe
    return out


def blank():
    return np.zeros((N, N, 4))


def mask(draw_fn, blur=0):
    """Antialiased mask from PIL drawing in pixel coords (0..N)."""
    m = Image.new("L", (N, N), 0)
    draw_fn(ImageDraw.Draw(m))
    if blur:
        m = m.filter(ImageFilter.GaussianBlur(blur))
    return np.asarray(m, dtype=np.float64) / 255


def px(u, v):
    return ((u + 1) / 2 * N, (v + 1) / 2 * N)


def noise(scale, octaves=4, seed=0):
    r = np.random.default_rng(seed)
    acc = np.zeros((N, N))
    amp, total = 1.0, 0.0
    for o in range(octaves):
        size = max(2, int(scale * 2 ** o))
        small = r.random((size, size))
        big = np.asarray(Image.fromarray((small * 255).astype(np.uint8)).resize((N, N), Image.BICUBIC), dtype=np.float64) / 255
        acc += big * amp
        total += amp
        amp *= 0.5
    return acc / total


# --- Split Orbit: lilac / ivory, two moons, one swing --------------------------------------------
LILAC, IVORY, GRAPHITE, NIGHT = hexc("#b49cff"), hexc("#fff4dc"), hexc("#3a3646"), hexc("#14101f")


def orbit_crescent():
    x, y = grid()
    r = np.hypot(x, y)
    disc = smooth(0.80, 0.78, r)
    bite = smooth(0.70, 0.72, np.hypot(x - 0.36, y + 0.12))
    body = disc * bite
    craters = noise(6, 3, 11)
    shade = 0.82 + 0.18 * smooth(0.35, 0.7, craters) - 0.25 * smooth(0.3, 0.8, -x)
    col = IVORY * shade[..., None]
    rim = smooth(0.5, 0.79, r) * body
    col = col * (1 - rim[..., None] * 0.5) + LILAC * rim[..., None] * 0.5
    glow = np.exp(-((r - 0.8) / 0.09) ** 2) * bite * 0.55
    img = rgba(LILAC, glow)
    return over(img, rgba(col, body))


def orbit_corona():
    x, y = grid()
    r = np.hypot(x, y)
    a = np.arctan2(y, x)
    streamers = 0.55 + 0.45 * np.cos(a * 7 + 0.6) * np.cos(a * 3)
    corona = np.exp(-np.maximum(r - 0.42, 0) / (0.12 + 0.2 * streamers)) * smooth(0.40, 0.44, r)
    col = IVORY * (smooth(0.75, 0.42, r))[..., None] + LILAC * (1 - smooth(0.75, 0.42, r))[..., None]
    img = rgba(col, corona * 0.95 * smooth(1.0, 0.78, r))  # fade before the cell edge
    ring = np.exp(-((r - 0.435) / 0.018) ** 2)
    img = over(img, rgba(np.ones(3), ring))
    disc = smooth(0.43, 0.42, r)
    return over(img, rgba(NIGHT + LILAC * 0.06 * (1 - r)[..., None], disc))


def orbit_star():
    x, y = grid()
    r = np.hypot(x, y)
    arms = np.exp(-np.abs(x) / 0.035) * np.exp(-np.abs(y) / 0.45) + np.exp(-np.abs(y) / 0.035) * np.exp(-np.abs(x) / 0.45)
    d = (np.abs(x) + np.abs(y))
    diag = 0.45 * np.exp(-np.abs(np.abs(x) - np.abs(y)) / 0.03) * np.exp(-d / 0.35)
    core = np.exp(-(r / 0.12) ** 2)
    glow = np.exp(-(r / 0.45) ** 2) * 0.35
    a = np.clip(arms + diag + core + glow, 0, 1) * smooth(1.0, 0.85, r)
    col = IVORY * core[..., None] + LILAC * (1 - core)[..., None]
    col = col + (1 - col) * np.clip(arms + core, 0, 1)[..., None] * 0.6
    return rgba(col, a)


def orbit_ring():
    x, y = grid()
    r = np.hypot(x, y)
    a = np.arctan2(y, x)
    band = np.exp(-((r - 0.82) / 0.035) ** 2) + 0.5 * np.exp(-((r - 0.74) / 0.08) ** 2) * (0.6 + 0.4 * np.sin(a * 9))
    col = LILAC * (1 - np.exp(-((r - 0.82) / 0.03) ** 2))[..., None] + np.exp(-((r - 0.82) / 0.03) ** 2)[..., None]
    return rgba(col, np.clip(band, 0, 1))


# --- Kiln Crown: amber / pearl, ceramic furnace -------------------------------------------------
AMBER, PEARL, EMBER, CLAY, COPPER = hexc("#ff9a2e"), hexc("#fff1e0"), hexc("#ff4a14"), hexc("#4a2c22"), hexc("#c8743c")


def kiln_grate():
    x, y = grid()
    a = np.arctan2(y, x)
    sector = math.pi / 4
    ang = (a + sector / 2) % sector - sector / 2
    r_oct = np.hypot(x, y) * np.cos(ang) / math.cos(math.pi / 8)  # octagon distance
    rim = smooth(0.92, 0.88, r_oct) * smooth(0.70, 0.74, r_oct)
    mouth = smooth(0.70, 0.66, r_oct)
    heat = noise(5, 4, 3)
    vents = (np.abs(np.sin(a * 8)) < 0.42) & (r_oct > 0.26) & (r_oct < 0.62)
    vents = np.asarray(Image.fromarray((vents * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(5)), dtype=np.float64) / 255
    core = smooth(0.62, 0.0, r_oct)
    glow = np.clip(core * 0.85 + vents * 0.9, 0, 1) * (0.75 + 0.35 * heat)
    col = EMBER * (1 - glow)[..., None] + AMBER * glow[..., None]
    col = col + (PEARL - col) * smooth(0.25, 0.0, r_oct)[..., None]
    bars = mouth * (1 - np.clip(vents + core * 1.4, 0, 1)) * smooth(0.2, 0.3, r_oct)
    col = col * (1 - bars[..., None]) + CLAY * bars[..., None]
    img = rgba(col, mouth)
    rimcol = CLAY * (0.8 + 0.4 * heat)[..., None] + COPPER * (0.35 * smooth(0.8, 0.9, r_oct))[..., None]
    img = over(img, rgba(rimcol, rim))
    outer = np.exp(-np.maximum(r_oct - 0.9, 0) / 0.05) * smooth(0.88, 0.92, r_oct) * 0.6
    return over(rgba(AMBER, outer), img)


def kiln_flame():
    """A forked tongue of kiln fire: pearl-white root, amber body, ember tips."""
    x, y = grid()
    v = (1 - y) / 2  # 0 bottom .. 1 top
    sway = 0.12 * np.sin(v * 5.0) * v
    width = 0.42 * (1 - v) ** 0.8 * smooth(0.0, 0.12, v) + 0.02
    d = np.abs(x - sway) / width
    lick = noise(6, 4, 5)
    tongue = smooth(1.0, 0.7, d + (lick - 0.5) * 0.5 * v) * smooth(0.0, 0.06, v)
    for off, h in ((-0.2, 0.62), (0.22, 0.55)):
        side = np.abs(x - off - sway * 1.4) / (0.16 * np.clip(1 - v / h, 0, 1) + 0.005)
        tongue = np.maximum(tongue, smooth(1.0, 0.6, side) * smooth(0.0, 0.08, v) * (v < h))
    heat = smooth(0.75, 0.0, v) * smooth(0.8, 0.0, d)
    col = EMBER * (1 - smooth(0.2, 0.7, 1 - v))[..., None] + AMBER * smooth(0.2, 0.7, 1 - v)[..., None]
    col = col + (PEARL - col) * heat[..., None]
    return rgba(col, np.clip(tongue, 0, 1))


def kiln_shard():
    pts = [(0.0, -0.86), (0.52, -0.3), (0.38, 0.62), (-0.18, 0.84), (-0.58, 0.1), (-0.34, -0.5)]
    body = mask(lambda d: d.polygon([px(*p) for p in pts], fill=255))
    edge = body - mask(lambda d: d.polygon([px(p[0] * 0.82, p[1] * 0.82) for p in pts], fill=255))
    x, y = grid()
    glaze = 0.85 + 0.15 * smooth(0.6, -0.6, x + y)
    col = PEARL * glaze[..., None]
    crackle = mask(lambda d: [d.line([px(*rng.uniform(-0.7, 0.7, 2)), px(*rng.uniform(-0.7, 0.7, 2))], fill=255, width=5) for _ in range(9)])
    col = col * (1 - crackle[..., None] * 0.6) + AMBER * crackle[..., None] * 0.6
    sheen = np.exp(-((x - y * 0.4 + 0.15) / 0.08) ** 2) * 0.5
    col = col + (1 - col) * sheen[..., None]
    col = col * (1 - edge[..., None]) + AMBER * edge[..., None]
    glow = mask(lambda d: d.polygon([px(*p) for p in pts], fill=255), blur=28) * 0.7
    return over(rgba(EMBER, glow), rgba(col, body))


def kiln_ember():
    x, y = grid()
    r = np.hypot(x * 1.0, y * 1.25)
    core = np.exp(-(r / 0.22) ** 2)
    glow = np.exp(-(r / 0.55) ** 2)
    col = AMBER * (1 - core)[..., None] + PEARL * core[..., None]
    return rgba(col, np.clip(core + glow * 0.75, 0, 1) * smooth(1.0, 0.8, r))


# --- Sky Fold: glacier / lavender kite canopy, catches the last light ---------------------------
GLACIER, LAVENDER, DUSK, SPINE = hexc("#9fe6ff"), hexc("#c6a8ff"), hexc("#ffb48a"), hexc("#2b2f48")


def fold_facet():
    top, right, bottom, left = (0, -0.92), (0.58, -0.1), (0, 0.92), (-0.58, -0.1)
    body = mask(lambda d: d.polygon([px(*top), px(*right), px(*bottom), px(*left)], fill=255))
    x, y = grid()
    t = (y + 1) / 2
    col = GLACIER * (1 - t)[..., None] + LAVENDER * t[..., None]
    col = col + (DUSK - col) * smooth(0.55, 1.0, t)[..., None] * 0.55
    frost = noise(10, 3, 4)
    col = col * (0.9 + 0.15 * frost)[..., None]
    lit = (x > 0) ^ (y > -0.1)
    col = col * np.where(lit, 1.0, 0.82)[..., None]
    lines = mask(lambda d: (d.line([px(*top), px(*bottom)], fill=255, width=7), d.line([px(*left), px(*right)], fill=255, width=7)))
    outline = body - mask(lambda d: d.polygon([px(0, -0.84), px(0.51, -0.1), px(0, 0.84), px(-0.51, -0.1)], fill=255))
    col = col + (1 - col) * np.clip(lines * 0.7 + outline, 0, 1)[..., None]
    alpha = body * (0.78 + 0.22 * np.clip(lines + outline, 0, 1))
    return rgba(col, alpha)


def fold_beam():
    """Light through the diamond window: a bright core with soft pastel fringes."""
    x, y = grid()
    t = (y + 1) / 2
    w = 0.14 + 0.2 * t
    core = np.exp(-(x / w) ** 2)
    edge = np.clip(np.abs(x) / (w * 2.6), 0, 1)
    tint = GLACIER * (x < 0)[..., None] + LAVENDER * (x >= 0)[..., None]
    tint = tint * (1 - smooth(0.6, 1.0, edge))[..., None] + DUSK * smooth(0.6, 1.0, edge)[..., None]
    col = tint * (1 - core)[..., None] + core[..., None]
    a = np.clip(core + np.exp(-(x / (w * 2.4)) ** 2) * 0.5, 0, 1) * smooth(0.0, 0.2, t) * smooth(1.0, 0.75, t)
    return rgba(col, a)


def fold_kite():
    top, right, bottom, left = (0, -0.8), (0.36, -0.32), (0, 0.28), (-0.36, -0.32)
    body = mask(lambda d: d.polygon([px(*top), px(*right), px(*bottom), px(*left)], fill=255))
    x, y = grid()
    left_half = x < 0
    upper = y < -0.32
    col = np.where((left_half ^ upper)[..., None], GLACIER, LAVENDER)
    spars = mask(lambda d: (d.line([px(*top), px(*bottom)], fill=255, width=8), d.line([px(*left), px(*right)], fill=255, width=8)))
    col = col * (1 - spars[..., None]) + SPINE * spars[..., None]
    img = rgba(col, body)

    def tail(d):
        pts = [px(0.0 + 0.09 * math.sin(i * 0.9), 0.28 + i * 0.05) for i in range(14)]
        d.line(pts, fill=255, width=6)
    img = over(img, rgba(np.ones(3) * 0.95, mask(tail)))
    for i, cy in enumerate((0.5, 0.72)):
        bow = mask(lambda d: (d.polygon([px(-0.1, cy - 0.04), px(0, cy), px(-0.1, cy + 0.04)], fill=255),
                              d.polygon([px(0.1, cy - 0.04), px(0, cy), px(0.1, cy + 0.04)], fill=255)))
        img = over(img, rgba(DUSK if i == 0 else LAVENDER, bow))
    return img


def fold_flare():
    x, y = grid()
    r = np.hypot(x, y)
    a = np.arctan2(y, x)
    rays = np.clip(np.cos(a * 3) ** 40 + np.cos(a * 3 + math.pi / 3) ** 40 * 0.5, 0, 1) * np.exp(-r / 0.35)
    core = np.exp(-(r / 0.1) ** 2)
    halo = np.exp(-((r - 0.5) / 0.04) ** 2) * 0.35
    col = (GLACIER * (np.cos(a) * 0.5 + 0.5)[..., None] + LAVENDER * (0.5 - np.cos(a) * 0.5)[..., None])
    col = col + (1 - col) * np.clip(core + rays, 0, 1)[..., None]
    return rgba(col, np.clip(core + rays + halo + np.exp(-(r / 0.4) ** 2) * 0.25, 0, 1) * smooth(1, 0.85, r))


# --- Rink Captain: seafoam / pink, the crowd taught it to clap ----------------------------------
SEAFOAM, PINK, RINK, DEEP = hexc("#7ff2d6"), hexc("#ff8fc8"), hexc("#eafffb"), hexc("#2a8f9a")


def rink_crack():
    m = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(m)
    c = N / 2
    for k in range(11):
        ang = k / 11 * math.tau + rng.uniform(-0.2, 0.2)
        pts, rr, a = [(c, c)], 0.0, ang
        while rr < N * 0.47:
            rr += rng.uniform(70, 130)
            a += rng.uniform(-0.08, 0.08)
            pts.append((c + math.cos(a) * rr, c + math.sin(a) * rr))
            if rng.random() < 0.18:
                b = a + rng.choice([-1, 1]) * rng.uniform(0.5, 0.9)
                L = rng.uniform(40, 110)
                d.line([pts[-1], (pts[-1][0] + math.cos(b) * L, pts[-1][1] + math.sin(b) * L)], fill=200, width=5)
        d.line(pts, fill=255, width=9)
    for ring in (0.14, 0.27, 0.4):
        pts = []
        for i in range(12):
            a = i / 11 * math.tau
            rr = N * ring * (1 + rng.uniform(-0.04, 0.04))
            pts.append((c + math.cos(a) * rr, c + math.sin(a) * rr))
        d.line(pts, fill=150, width=5)
    lines = np.asarray(m, dtype=np.float64) / 255
    glow = np.asarray(m.filter(ImageFilter.GaussianBlur(10)), dtype=np.float64) / 255
    x, y = grid()
    r = np.hypot(x, y)
    frost = smooth(0.5, 0.0, r) * 0.35 * (0.6 + 0.4 * noise(8, 3, 9))
    col = SEAFOAM * (1 - lines)[..., None] + RINK * lines[..., None]
    a = np.clip(lines + glow * 1.2 + frost, 0, 1) * smooth(1.0, 0.9, r)
    return rgba(col, a)


def rink_crystal():
    img = blank()
    for (cx, h, w, tilt, shade) in ((0.0, 0.9, 0.2, 0.0, 1.0), (-0.28, 0.6, 0.15, -0.35, 0.85), (0.3, 0.55, 0.14, 0.4, 0.9), (0.12, 0.38, 0.11, 0.15, 0.8)):
        ca, sa = math.cos(tilt), math.sin(tilt)

        def rot(u, v):
            return (cx + u * ca - v * sa, 0.7 + u * sa + v * ca)
        poly = [rot(-w, 0), rot(-w, -h * 0.75), rot(0, -h), rot(w, -h * 0.75), rot(w, 0)]
        body = mask(lambda d: d.polygon([px(*p) for p in poly], fill=255))
        halfm = mask(lambda d: d.polygon([px(*p) for p in [rot(0, 0), rot(0, -h), rot(w, -h * 0.75), rot(w, 0)]], fill=255))
        col = (RINK * shade) * (1 - halfm)[..., None] + (SEAFOAM * shade) * halfm[..., None]
        x, y = grid()
        col = col * (0.85 + 0.15 * (1 - (y + 1) / 2))[..., None]
        edge = body - mask(lambda d: d.polygon([px(cx + (p[0] - cx) * 0.8, 0.7 + (p[1] - 0.7) * 0.92) for p in poly], fill=255))
        col = col + (1 - col) * edge[..., None] * 0.8
        img = over(img, rgba(col, body * 0.92))
    glow = mask(lambda d: d.ellipse([px(-0.55, 0.2), px(0.55, 0.95)], fill=255), blur=40) * 0.45
    return over(rgba(SEAFOAM, glow), img)


def rink_flake():
    m = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(m)
    c = N / 2
    for k in range(6):
        a = k / 6 * math.tau
        end = (c + math.cos(a) * N * 0.44, c + math.sin(a) * N * 0.44)
        d.line([(c, c), end], fill=255, width=22)
        for f in (0.45, 0.7):
            base = (c + math.cos(a) * N * 0.44 * f, c + math.sin(a) * N * 0.44 * f)
            for s in (-1, 1):
                b = a + s * 0.7
                L = N * 0.13 * (1.1 - f * 0.6)
                d.line([base, (base[0] + math.cos(b) * L, base[1] + math.sin(b) * L)], fill=255, width=16)
    d.regular_polygon((c, c, N * 0.08), 6, fill=255)
    lines = np.asarray(m, dtype=np.float64) / 255
    glow = np.asarray(m.filter(ImageFilter.GaussianBlur(26)), dtype=np.float64) / 255
    col = SEAFOAM * (1 - lines)[..., None] + RINK * lines[..., None]
    return rgba(col, np.clip(lines + glow * 0.8, 0, 1))


def rink_cheer():
    """A ring of pink and seafoam 'clap' bursts: the crowd wave seen from above."""
    x, y = grid()
    r = np.hypot(x, y)
    a = np.arctan2(y, x)
    beats = 12
    seg = (a / math.tau * beats) % 1
    burst = np.exp(-((seg - 0.5) / 0.18) ** 2) * np.exp(-((r - 0.78) / 0.12) ** 2)
    idx = np.floor((a / math.tau + 0.5) * beats).astype(int) % 2
    col = np.where(idx[..., None] == 0, PINK, SEAFOAM)
    band = np.exp(-((r - 0.78) / 0.025) ** 2) * 0.7
    col = col + (1 - col) * band[..., None]
    return rgba(col, np.clip(burst + band, 0, 1))


# --- Victory Lap: champagne / pearl trophy, take the stands with you -----------------------------
GOLD, CHAMPAGNE, LEAF, RIBBON, DEEPGOLD = hexc("#ffcc4d"), hexc("#fbe7b5"), hexc("#d9a72b"), hexc("#ff5a5f"), hexc("#a06a12")


def lap_laurel():
    img = blank()
    for side in (-1, 1):
        for i in range(8):
            t = i / 7
            a = math.pi / 2 + side * (0.3 + t * 2.35)
            cx, cy = math.cos(a) * 0.68, math.sin(a) * 0.68
            tang = a + side * math.pi / 2
            for out in (-1, 1):
                la = tang + out * 0.55 * side
                L, W = 0.27 * (1 - t * 0.35), 0.085 * (1 - t * 0.3)
                ox, oy = cx + math.cos(a) * out * 0.02, cy + math.sin(a) * out * 0.02
                tip = (ox + math.cos(la) * L, oy + math.sin(la) * L)
                n = (-math.sin(la) * W, math.cos(la) * W)
                mid = (ox + math.cos(la) * L * 0.45, oy + math.sin(la) * L * 0.45)
                poly = [(ox, oy), (mid[0] + n[0], mid[1] + n[1]), tip, (mid[0] - n[0], mid[1] - n[1])]
                leaf = mask(lambda d: d.polygon([px(*p) for p in poly], fill=255))
                shade = 0.75 + 0.35 * ((i + out) % 3) / 2
                col = GOLD * shade
                vein = mask(lambda d: d.line([px(ox, oy), px(*tip)], fill=255, width=4))
                c3 = np.broadcast_to(col, leaf.shape + (3,)) * (1 - vein * 0.35)[..., None]
                img = over(img, rgba(c3, leaf))
        stem = mask(lambda d: d.arc([px(-0.68, -0.68), px(0.68, 0.68)], start=90 + (8 if side > 0 else -158), end=90 + (158 if side > 0 else -8), fill=255, width=10))
        img = over(rgba(DEEPGOLD, stem), img)
    bow = mask(lambda d: (d.polygon([px(0, 0.7), px(-0.17, 0.6), px(-0.17, 0.8)], fill=255),
                          d.polygon([px(0, 0.7), px(0.17, 0.6), px(0.17, 0.8)], fill=255),
                          d.polygon([px(-0.03, 0.7), px(-0.12, 0.97), px(-0.05, 0.93)], fill=255),
                          d.polygon([px(0.03, 0.7), px(0.12, 0.97), px(0.05, 0.93)], fill=255)))
    img = over(img, rgba(RIBBON, bow))
    sheen = mask(lambda d: d.ellipse([px(-0.05, 0.65), px(0.05, 0.75)], fill=255))
    img = over(img, rgba(CHAMPAGNE, sheen))
    glow = mask(lambda d: d.ellipse([px(-0.82, -0.82), px(0.82, 0.82)], outline=255, width=60), blur=30) * 0.35
    return over(rgba(GOLD, glow), img)


def lap_bubble():
    x, y = grid()
    r = np.hypot(x, y)
    shell = np.exp(-((r - 0.72) / 0.06) ** 2) * 0.85 + smooth(0.75, 0.0, r) * 0.12
    hi = np.exp(-(np.hypot(x + 0.3, y + 0.32) / 0.13) ** 2)
    col = CHAMPAGNE * (1 - hi)[..., None] + hi[..., None]
    return rgba(col, np.clip(shell + hi, 0, 1) * smooth(0.85, 0.78, r))


def lap_spot():
    """A warm podium spotlight, narrow at the rig and pooling at the floor."""
    x, y = grid()
    t = (y + 1) / 2
    width = 0.1 + 0.72 * t
    q = np.abs(x) / width
    beam = smooth(1.0, 0.55, q) * smooth(0.0, 0.2, t) * (0.55 + 0.45 * t)
    pool = np.exp(-((y - 0.86) / 0.07) ** 2) * smooth(1.0, 0.5, np.abs(x) / 0.85)
    col = GOLD * smooth(0.0, 0.9, q)[..., None] + CHAMPAGNE * (1 - smooth(0.0, 0.9, q))[..., None]
    col = col + (1 - col) * smooth(0.45, 0.0, q)[..., None] * 0.6
    return rgba(col, np.clip(beam * 0.62 + pool * 0.8, 0, 1))


def lap_ribbon():
    img = blank()
    for k, colr in enumerate((GOLD, CHAMPAGNE, RIBBON)):
        def strip(d, k=k):
            pts = []
            for i in range(40):
                t = i / 39
                pts.append(px(-0.8 + t * 1.6, -0.5 + k * 0.5 + 0.18 * math.sin(t * math.tau * 1.5 + k)))
            d.line(pts, fill=255, width=34)
        m = mask(strip)
        x, y = grid()
        twist = 0.75 + 0.25 * np.sin(x * 14 + k)
        img = over(img, rgba(np.broadcast_to(colr, m.shape + (3,)) * twist[..., None], m))
    return img


ATLASES = {
    "binary": (orbit_crescent, orbit_corona, orbit_star, orbit_ring),
    "kiln": (kiln_grate, kiln_flame, kiln_shard, kiln_ember),
    "prism": (fold_facet, fold_beam, fold_kite, fold_flare),
    "skipper": (rink_crack, rink_crystal, rink_flake, rink_cheer),
    "victorylap": (lap_laurel, lap_bubble, lap_spot, lap_ribbon),
}


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, cells in ATLASES.items():
        sheet = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
        for i, fn in enumerate(cells):
            arr = fn()
            # Premultiply-safe: keep colour under transparent pixels so mip edges don't go dark.
            im = Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8), "RGBA").resize((512, 512), Image.LANCZOS)
            sheet.paste(im, ((i % 2) * 512, (i // 2) * 512))
        path = os.path.join(OUT, f"{name}.png")
        sheet.save(path)
        print(path)


if __name__ == "__main__":
    main()
