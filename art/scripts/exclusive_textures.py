"""Exclusive hammer VFX textures: Core Breaker, Rink Captain, Victory Lap.

Per hammer: two 1024 atlases of four 512px cells (cells 0-3 in <id>_a.png, 4-7 in <id>_b.png, row-major)
and one swing-trail strip (<id>_trail.png, 512x128, length along X). Colours are baked in.
Shares drawing helpers with finisher_textures.py. Output: art/textures/exclusive/

    python art/scripts/exclusive_textures.py
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(__file__))
from finisher_textures import N, blank, grid, hexc, mask, noise, over, px, rgba, smooth  # noqa: E402

OUT = os.path.join(os.path.dirname(__file__), "..", "textures", "exclusive")
rng = np.random.default_rng(21)

GOLD, HOT, CHAR, AMBER, WHITE = hexc("#ffc23a"), hexc("#fff6d6"), hexc("#1d1a20"), hexc("#ff9b1f"), np.ones(3)
SEAFOAM, PINK, ICE, DEEP = hexc("#76e9cc"), hexc("#ff8fc8"), hexc("#eafffb"), hexc("#3aa7a8")
CHAMP, PEARL, RED, BRONZE = hexc("#ffd996"), hexc("#fffbea"), hexc("#ff5a5f"), hexc("#b8791c")
GILT = hexc("#f6b946")


def glow_from(m, blur, strength=1.0):
    im = Image.fromarray((np.clip(m, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(blur))
    return np.asarray(im, dtype=np.float64) / 255 * strength


def lines_mask(segments, width):
    m = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(m)
    for a, b in segments:
        d.line([px(*a), px(*b)], fill=255, width=width)
    return np.asarray(m, dtype=np.float64) / 255


def star_mask(cx, cy, r, inner=0.45):
    """A five-point star centred at (cx, cy) in -1..1 units."""
    pts = []
    for i in range(10):
        a = -math.pi / 2 + i * math.pi / 5
        rr = r if i % 2 == 0 else r * inner
        pts.append(px(cx + math.cos(a) * rr, cy + math.sin(a) * rr))
    return mask(lambda d: d.polygon(pts, fill=255))


# --- Core Breaker: a captive bomb core breaks its cage ------------------------------------------
def cb_shard():
    """A curved plate of bomb shell, charcoal with a hot gold fracture edge."""
    pts = [(-0.55, -0.62), (0.2, -0.78), (0.66, -0.2), (0.48, 0.55), (-0.1, 0.74), (-0.62, 0.18)]
    body = mask(lambda d: d.polygon([px(*p) for p in pts], fill=255))
    inner = mask(lambda d: d.polygon([px(p[0] * 0.84, p[1] * 0.84) for p in pts], fill=255))
    x, y = grid()
    shade = 0.55 + 0.45 * smooth(0.8, -0.6, x + y)
    col = CHAR * (0.9 + 0.6 * shade)[..., None]
    rivets = mask(lambda d: [d.ellipse([px(cx - 0.05, cy - 0.05), px(cx + 0.05, cy + 0.05)], fill=255)
                             for cx, cy in ((-0.25, -0.35), (0.25, -0.38), (0.0, 0.3))])
    col = col * (1 - rivets[..., None]) + hexc("#6d6a75") * rivets[..., None]
    edge = body - inner
    cracks = lines_mask([((0.66, -0.2), (0.2, 0.0)), ((0.2, 0.0), (0.3, 0.35)), ((0.2, 0.0), (-0.15, -0.1))], 9) * body
    hot = np.clip(edge + cracks, 0, 1)
    col = col * (1 - hot[..., None]) + (GOLD * 0.6 + HOT * 0.4) * hot[..., None]
    halo = glow_from(hot, 18, 0.9) * (1 - body)
    return over(rgba(GOLD, halo), rgba(col, body))


def cb_core():
    x, y = grid()
    r = np.hypot(x, y)
    core = np.exp(-(r / 0.2) ** 2)
    body = np.exp(-(r / 0.42) ** 2)
    a = np.arctan2(y, x)
    rays = (0.5 + 0.5 * np.cos(a * 8)) ** 6 * np.exp(-r / 0.5) * 0.6
    col = AMBER * (1 - body)[..., None] + GOLD * body[..., None]
    col = col + (HOT - col) * core[..., None]
    return rgba(col, np.clip(core + body * 0.9 + rays + np.exp(-(r / 0.8) ** 2) * 0.25, 0, 1) * smooth(1, 0.9, r))


def cb_crack():
    m = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(m)
    c = N / 2
    for k in range(9):
        a = k / 9 * math.tau + rng.uniform(-0.2, 0.2)
        pts, rr = [(c, c)], 0.0
        while rr < N * 0.46:
            rr += rng.uniform(50, 100)
            a += rng.uniform(-0.3, 0.3)
            pts.append((c + math.cos(a) * rr, c + math.sin(a) * rr))
        for i in range(len(pts) - 1):
            w = int(18 * (1 - i / len(pts))) + 4
            d.line([pts[i], pts[i + 1]], fill=255, width=w)
    lines = np.asarray(m, dtype=np.float64) / 255
    glow = glow_from(lines, 16, 1.1)
    x, y = grid()
    r = np.hypot(x, y)
    col = GOLD * (1 - lines)[..., None] + HOT * lines[..., None]
    return rgba(col, np.clip(lines + glow * 0.8 + np.exp(-(r / 0.18) ** 2), 0, 1) * smooth(1, 0.9, r))


def cb_ring():
    x, y = grid()
    r = np.hypot(x, y)
    a = np.arctan2(y, x)
    band = np.exp(-((r - 0.8) / 0.045) ** 2)
    teeth = np.exp(-((r - 0.7) / 0.05) ** 2) * (np.cos(a * 16) > 0.3)
    haze = np.exp(-((r - 0.78) / 0.14) ** 2) * 0.4
    col = GOLD * (1 - band)[..., None] + HOT * band[..., None]
    return rgba(col, np.clip(band + teeth * 0.7 + haze, 0, 1))


def cb_scorch():
    x, y = grid()
    r = np.hypot(x, y) * (1 + 0.12 * (noise(5, 3, 4) - 0.5))
    blot = smooth(0.95, 0.55, r)
    col = CHAR * (0.8 + 0.4 * noise(12, 3, 8))[..., None]
    crack = cb_crack()
    lines = crack[..., 3] * smooth(0.9, 0.2, r)
    col = col * (1 - lines[..., None]) + crack[..., :3] * lines[..., None]
    return rgba(col, np.clip(blot * 0.85 + lines, 0, 1))


def cb_hexring():
    x, y = grid()
    a = np.arctan2(y, x)
    sector = math.pi / 3
    ang = (a + sector / 2) % sector - sector / 2
    rh = np.hypot(x, y) * np.cos(ang) / math.cos(math.pi / 6)
    band = np.exp(-((rh - 0.82) / 0.03) ** 2) + 0.6 * np.exp(-((rh - 0.7) / 0.018) ** 2)
    ticks = (np.abs(np.sin(a * 12)) < 0.15) * np.exp(-((rh - 0.76) / 0.05) ** 2)
    fill = smooth(0.82, 0.3, rh) * 0.12
    col = GOLD * (1 - band.clip(0, 1))[..., None] + HOT * band.clip(0, 1)[..., None]
    return rgba(col, np.clip(band + ticks + fill, 0, 1))


def cb_filament():
    """A curling energy filament (soft, rounded; deliberately not a jagged bolt)."""
    t = np.linspace(0, 1, 200)
    xs = -0.8 + 1.6 * t
    ys = 0.25 * np.sin(t * math.tau * 1.5) * (1 - t * 0.4)
    m = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(m)
    pts = [px(a, b) for a, b in zip(xs, ys)]
    d.line(pts, fill=255, width=14, joint="curve")
    core = np.asarray(m, dtype=np.float64) / 255
    glow = glow_from(core, 22, 1.2)
    col = GOLD * (1 - core)[..., None] + HOT * core[..., None]
    return rgba(col, np.clip(core + glow * 0.7, 0, 1))


def cb_smoke():
    x, y = grid()
    r = np.hypot(x, y) * (1 + 0.25 * (noise(4, 4, 13) - 0.5))
    puff = smooth(0.85, 0.2, r)
    rim = np.exp(-((r - 0.62) / 0.1) ** 2) * smooth(0.2, -0.6, y) * 0.8
    col = (CHAR * 2.2 + hexc('#5a4a3a') * 0.6) * (0.9 + 0.5 * noise(9, 3, 2))[..., None]
    col = col * (1 - rim[..., None]) + AMBER * rim[..., None]
    return rgba(col, np.clip(puff * 0.9, 0, 1))


def cb_trail():
    h, w = 256, 1024
    y, x = np.mgrid[0:h, 0:w].astype(np.float64)
    v = (y / h) * 2 - 1
    u = x / w
    body = smooth(1.0, 0.55, np.abs(v))
    core = np.exp(-(v / 0.25) ** 2)
    n = np.asarray(Image.fromarray((rng.random((16, 64)) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC), dtype=np.float64) / 255
    cracks = (np.abs(np.sin(u * 38 + n * 6)) < 0.08) * body
    col = AMBER * (1 - body)[..., None] + GOLD * body[..., None]
    col = col + (HOT - col) * np.clip(core + cracks, 0, 1)[..., None]
    a = np.clip(body * (0.75 + 0.25 * n) + cracks, 0, 1) * smooth(0.0, 0.06, u)
    return np.dstack([col, a])


# --- Rink Captain: the crowd taught it to clap ---------------------------------------------------
def rc_icecrack():
    m = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(m)
    for _ in range(14):
        a = rng.uniform(0, math.tau)
        x0, y0 = N / 2 + rng.uniform(-60, 60), N / 2 + rng.uniform(-60, 60)
        L = rng.uniform(200, 470)
        d.line([(x0, y0), (x0 + math.cos(a) * L, y0 + math.sin(a) * L)], fill=255, width=int(rng.uniform(4, 9)))
    lines = np.asarray(m, dtype=np.float64) / 255
    x, y = grid()
    frost = smooth(1.0, 0.2, np.hypot(x, y)) * 0.25
    return rgba(ICE, np.clip(lines + glow_from(lines, 6, 0.6) + frost, 0, 1))


def rc_spray():
    """A hockey-stop sheet of snow: a fan that thins to flecks."""
    x, y = grid()
    r = np.hypot(x + 0.8, y - 0.7)
    a = np.arctan2(-(y - 0.7), x + 0.8)
    fan = smooth(0.0, 0.25, a) * smooth(1.3, 0.9, a) * smooth(1.55, 0.6, r) * smooth(0.0, 0.25, r)
    grain = noise(30, 2, 5)
    flecks = (grain > 0.62) * smooth(1.8, 1.2, r) * smooth(1.0, 1.3, r)
    col = ICE * (1 - smooth(0.5, 1.2, r) * 0.35)[..., None] + SEAFOAM * (smooth(0.5, 1.2, r) * 0.35)[..., None]
    return rgba(col, np.clip(fan * (0.55 + 0.45 * grain) + flecks, 0, 1))


def rc_flake():
    m = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(m)
    c = N / 2
    for k in range(6):
        a = k / 6 * math.tau
        d.line([(c, c), (c + math.cos(a) * N * 0.42, c + math.sin(a) * N * 0.42)], fill=255, width=26)
        for f in (0.5, 0.75):
            bx, by = c + math.cos(a) * N * 0.42 * f, c + math.sin(a) * N * 0.42 * f
            for s in (-1, 1):
                b = a + s * 0.75
                d.line([(bx, by), (bx + math.cos(b) * N * 0.1, by + math.sin(b) * N * 0.1)], fill=255, width=18)
    lines = np.asarray(m, dtype=np.float64) / 255
    col = PINK * (1 - lines)[..., None] + ICE * lines[..., None]
    return rgba(col, np.clip(lines + glow_from(lines, 28, 0.9), 0, 1))


def spotlight(colour):
    x, y = grid()
    t = (y + 1) / 2
    width = 0.08 + 0.62 * t
    q = np.abs(x) / width
    beam = smooth(1.0, 0.45, q) * smooth(0.0, 0.15, t) * (0.5 + 0.5 * t)
    col = colour * smooth(0.0, 0.8, q)[..., None] + WHITE * (1 - smooth(0.0, 0.8, q))[..., None]
    return rgba(col, beam * 0.7)


def rc_rink():
    """Centre ice from above: frosted disc, faceoff circle, a centre line and two crease dots."""
    x, y = grid()
    r = np.hypot(x, y)
    disc = smooth(0.96, 0.88, r)
    frost = 0.75 + 0.25 * noise(18, 3, 7)
    col = ICE * frost[..., None]
    ring = np.exp(-((r - 0.6) / 0.018) ** 2)
    line = np.exp(-(x / 0.02) ** 2) * (r < 0.9)
    spot = smooth(0.1, 0.08, r)
    dots = smooth(0.07, 0.05, np.hypot(np.abs(x) - 0.35, y + 0.35)) + smooth(0.07, 0.05, np.hypot(np.abs(x) - 0.35, y - 0.35))
    marks = np.clip(ring + spot + dots, 0, 1)
    col = col * (1 - marks[..., None]) + DEEP * marks[..., None]
    col = col * (1 - line[..., None]) + PINK * line[..., None]
    edge = np.exp(-((r - 0.9) / 0.03) ** 2)
    col = col * (1 - edge[..., None]) + SEAFOAM * edge[..., None]
    return rgba(col, np.clip(disc * 0.7 + marks * 0.3 + line * 0.3 + edge, 0, 1))


def rc_chunk():
    pts = [(-0.3, -0.75), (0.45, -0.55), (0.6, 0.2), (0.15, 0.7), (-0.5, 0.45), (-0.6, -0.2)]
    body = mask(lambda d: d.polygon([px(*p) for p in pts], fill=255))
    facets = mask(lambda d: d.polygon([px(-0.3, -0.75), px(0.45, -0.55), px(0.05, -0.05)], fill=255))
    side = mask(lambda d: d.polygon([px(0.45, -0.55), px(0.6, 0.2), px(0.15, 0.7), px(0.05, -0.05)], fill=255))
    col = np.broadcast_to(SEAFOAM * 0.9, body.shape + (3,)).copy()
    col = col * (1 - facets[..., None]) + ICE * facets[..., None]
    col = col * (1 - side[..., None] * 0.4) + DEEP * side[..., None] * 0.4
    return over(rgba(SEAFOAM, glow_from(body, 20, 0.5) * (1 - body)), rgba(col, body * 0.9))


def rc_sparkle():
    x, y = grid()
    r = np.hypot(x, y)
    star = np.exp(-np.abs(x) / 0.04) * np.exp(-np.abs(y) / 0.5) + np.exp(-np.abs(y) / 0.04) * np.exp(-np.abs(x) / 0.5)
    core = np.exp(-(r / 0.15) ** 2)
    col = PINK * (1 - core)[..., None] + WHITE * core[..., None]
    return rgba(col, np.clip(star + core + np.exp(-(r / 0.5) ** 2) * 0.3, 0, 1) * smooth(1, 0.85, r))


def rc_glint():
    x, y = grid()
    r = np.hypot(x, y)
    core = np.exp(-(r / 0.12) ** 2)
    ring = np.exp(-((r - 0.45) / 0.05) ** 2) * 0.6
    col = SEAFOAM * (1 - core)[..., None] + WHITE * core[..., None]
    return rgba(col, np.clip(core + ring + np.exp(-(r / 0.4) ** 2) * 0.4, 0, 1) * smooth(1, 0.8, r))


def rc_trail():
    h, w = 256, 1024
    y, x = np.mgrid[0:h, 0:w].astype(np.float64)
    v = (y / h) * 2 - 1
    u = x / w
    grooves = np.exp(-((np.abs(v) - 0.45) / 0.06) ** 2)
    sheet = smooth(1.0, 0.5, np.abs(v)) * 0.35
    grain = np.asarray(Image.fromarray((rng.random((32, 128)) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC), dtype=np.float64) / 255
    sparkle = (grain > 0.8) * smooth(1.0, 0.3, np.abs(v))
    col = SEAFOAM * (1 - grooves)[..., None] + ICE * grooves[..., None]
    col = col * (1 - sparkle[..., None]) + PINK * sparkle[..., None]
    a = np.clip(grooves + sheet + sparkle, 0, 1) * smooth(0.0, 0.05, u)
    return np.dstack([col, a])


# --- Victory Lap: take the stands with you ------------------------------------------------------
def vl_trophy():
    img = blank()
    cup = mask(lambda d: d.polygon([px(-0.42, -0.62), px(0.42, -0.62), px(0.34, -0.2), px(0.14, 0.05),
                                     px(-0.14, 0.05), px(-0.34, -0.2)], fill=255))
    stem = mask(lambda d: d.polygon([px(-0.06, 0.05), px(0.06, 0.05), px(0.09, 0.4), px(-0.09, 0.4)], fill=255))
    base = mask(lambda d: (d.rectangle([px(-0.3, 0.4), px(0.3, 0.52)], fill=255), d.rectangle([px(-0.4, 0.52), px(0.4, 0.68)], fill=255)))
    handles = mask(lambda d: (d.arc([px(-0.66, -0.58), px(-0.26, -0.14)], 90, 270, fill=255, width=30),
                              d.arc([px(0.26, -0.58), px(0.66, -0.14)], 270, 90, fill=255, width=30)))
    body = np.clip(cup + stem + base + handles, 0, 1)
    x, y = grid()
    shine = smooth(0.3, -0.3, x) * 0.5 + np.exp(-((x + 0.18) / 0.05) ** 2) * cup * 0.8
    col = GILT * (0.75 + shine)[..., None]
    col = col + (PEARL - col) * np.clip(shine - 0.4, 0, 1)[..., None]
    plinth = mask(lambda d: d.rectangle([px(-0.4, 0.52), px(0.4, 0.68)], fill=255))
    col = col * (1 - plinth[..., None]) + hexc("#352972") * plinth[..., None]
    star = star_mask(0, -0.36, 0.14)
    col = col * (1 - star[..., None]) + PEARL * star[..., None]
    halo = glow_from(body, 40, 0.7) * (1 - body)
    return over(over(img, rgba(CHAMP, halo)), rgba(col, body))


def vl_firework():
    x, y = grid()
    r = np.hypot(x, y)
    a = np.arctan2(y, x)
    spokes = (np.cos(a * 18) * 0.5 + 0.5) ** 30
    trails = spokes * smooth(0.15, 0.4, r) * smooth(0.95, 0.7, r)
    tips = (np.cos(a * 18) * 0.5 + 0.5) ** 60 * np.exp(-((r - 0.82) / 0.06) ** 2) * 1.5
    alt = (np.cos(a * 9) > 0)
    col = np.where(alt[..., None], GILT, PEARL)
    col = col * (1 - smooth(0.5, 0.9, r))[..., None] + RED * smooth(0.5, 0.9, r)[..., None] * 0.4 + col * smooth(0.5, 0.9, r)[..., None] * 0.6
    core = np.exp(-(r / 0.1) ** 2)
    return rgba(col, np.clip(trails + tips + core, 0, 1))


def vl_medal():
    x, y = grid()
    r = np.hypot(x, y + 0.15)
    disc = smooth(0.62, 0.6, r)
    rim = disc * smooth(0.48, 0.52, r)
    col = GILT * (0.8 + 0.4 * smooth(0.4, -0.4, x + y))[..., None]
    col = col * (1 - rim[..., None]) + BRONZE * rim[..., None]
    star = star_mask(0, -0.15, 0.32)
    col = col * (1 - star[..., None]) + PEARL * star[..., None]
    ribbon = mask(lambda d: (d.polygon([px(-0.35, -0.98), px(-0.12, -0.98), px(0.05, -0.6), px(-0.15, -0.55)], fill=255),
                             d.polygon([px(0.35, -0.98), px(0.12, -0.98), px(-0.05, -0.6), px(0.15, -0.55)], fill=255)))
    img = rgba(np.where((x < 0)[..., None], RED, hexc("#352972")), ribbon * (1 - disc))
    return over(img, rgba(col, disc))


def vl_plaque():
    """Floor plaque: a gold star in a laurel ring, seen from above."""
    x, y = grid()
    r = np.hypot(x, y)
    a = np.arctan2(y, x)
    ring = np.exp(-((r - 0.85) / 0.03) ** 2)
    leaves = (np.abs(np.sin(a * 14)) > 0.55) * np.exp(-((r - 0.74) / 0.06) ** 2) * (np.abs(a - math.pi / 2) > 0.35)
    star = star_mask(0, 0, 0.6)
    disc = smooth(0.9, 0.85, r) * 0.35
    col = np.broadcast_to(hexc("#352972") * 0.8, r.shape + (3,)).copy()
    gold = np.clip(ring + leaves + star, 0, 1)
    col = col * (1 - gold[..., None]) + GILT * gold[..., None]
    col = col + (PEARL - col) * (star * smooth(0.25, 0.0, r))[..., None]
    return rgba(col, np.clip(disc + gold, 0, 1))


def vl_leaf():
    body = mask(lambda d: d.polygon([px(0, -0.8), px(0.32, -0.2), px(0.18, 0.5), px(0, 0.8), px(-0.18, 0.5), px(-0.32, -0.2)], fill=255), blur=3)
    vein = lines_mask([((0, -0.7), (0, 0.75))], 8)
    x, y = grid()
    col = GILT * (0.8 + 0.35 * smooth(0.3, -0.3, x))[..., None]
    col = col * (1 - vein[..., None] * 0.4) + BRONZE * vein[..., None] * 0.4
    return over(rgba(CHAMP, glow_from(body, 18, 0.5) * (1 - body)), rgba(col, body))


def vl_streamer():
    img = blank()
    for k, colr in enumerate((GILT, PEARL, RED, hexc("#352972"))):
        def draw(d, k=k):
            pts = [px(-0.85 + t * 1.7, -0.6 + k * 0.4 + 0.12 * math.sin(t * math.tau * 2 + k)) for t in np.linspace(0, 1, 50)]
            d.line(pts, fill=255, width=30)
        m = mask(draw)
        x, y = grid()
        img = over(img, rgba(np.broadcast_to(colr, m.shape + (3,)) * (0.8 + 0.2 * np.sin(x * 20 + k))[..., None], m))
    return img


def vl_glitter():
    x, y = grid()
    r = np.hypot(x, y)
    star4 = np.exp(-np.abs(x) / 0.03) * np.exp(-np.abs(y) / 0.6) + np.exp(-np.abs(y) / 0.03) * np.exp(-np.abs(x) / 0.6)
    diag = 0.5 * (np.exp(-np.abs(x - y) / 0.03) + np.exp(-np.abs(x + y) / 0.03)) * np.exp(-r / 0.3)
    core = np.exp(-(r / 0.12) ** 2)
    col = GILT * (1 - core)[..., None] + PEARL * core[..., None]
    return rgba(col, np.clip(star4 + diag + core + np.exp(-(r / 0.45) ** 2) * 0.3, 0, 1) * smooth(1, 0.85, r))


def vl_trail():
    h, w = 256, 1024
    y, x = np.mgrid[0:h, 0:w].astype(np.float64)
    v = (y / h) * 2 - 1
    u = x / w
    twist = np.cos(u * math.tau * 6)
    width = 0.35 + 0.55 * np.abs(twist)
    body = smooth(width, width * 0.8, np.abs(v))
    face = twist > 0
    col = np.where(face[..., None], GILT, PEARL)
    col = col * (0.75 + 0.25 * (1 - np.abs(v) / np.maximum(width, 1e-3)))[..., None]
    edge = np.exp(-((np.abs(v) - width * 0.9) / 0.04) ** 2) * body
    col = col * (1 - edge[..., None]) + BRONZE * edge[..., None]
    a = body * smooth(0.0, 0.05, u)
    return np.dstack([col, a])


SETS = {
    "corebreaker": ((cb_shard, cb_core, cb_crack, cb_ring), (cb_scorch, cb_hexring, cb_filament, cb_smoke), cb_trail),
    "skipper": ((rc_icecrack, rc_spray, rc_flake, lambda: spotlight(PINK)), (rc_rink, rc_chunk, rc_sparkle, rc_glint), rc_trail),
    "victorylap": ((vl_trophy, vl_firework, vl_medal, lambda: spotlight(CHAMP)), (vl_plaque, vl_leaf, vl_streamer, vl_glitter), vl_trail),
}


def save_sheet(cells, path):
    sheet = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    for i, fn in enumerate(cells):
        im = Image.fromarray((np.clip(fn(), 0, 1) * 255).astype(np.uint8), "RGBA").resize((512, 512), Image.LANCZOS)
        sheet.paste(im, ((i % 2) * 512, (i // 2) * 512))
    sheet.save(path)


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, (a, b, trail) in SETS.items():
        save_sheet(a, os.path.join(OUT, f"{name}_a.png"))
        save_sheet(b, os.path.join(OUT, f"{name}_b.png"))
        t = Image.fromarray((np.clip(trail(), 0, 1) * 255).astype(np.uint8), "RGBA").resize((512, 128), Image.LANCZOS)
        t.save(os.path.join(OUT, f"{name}_trail.png"))
        print(name)


if __name__ == "__main__":
    main()
