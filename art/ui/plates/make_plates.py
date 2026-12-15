"""Core Plate slanted plate textures (docs: art/ui/mockup, src/client/CoreKit.luau).

For each height class H (design px, the plate face including its 3 px outline) this writes three
PNGs at 2x, all on the same canvas so they line up as stacked ImageLabels:
  slant<H>_ink.png  deep navy: the face plus a 5 px lip below (outline and shadow, never tinted)
  slant<H>_fill.png white face inset by the outline (tinted with ImageColor3)
  slant<H>_hi.png   white top 44% of the inset face (the highlight band, drawn semi-transparent)
Faces lean right ("/") at 14 degrees. Use them 9-sliced horizontally: SliceCenter spans the full
height, so width stretches and height must stay PAD + H + LIP (see CoreKit).
Run: python art/ui/plates/make_plates.py
"""
import math
import os

from PIL import Image, ImageChops, ImageDraw, ImageFilter

HEIGHTS = [26, 44, 52, 92]
INK, LIP, ANGLE, CENTER, PAD = 3, 5, 14, 8, 2  # PAD: empty rows above the face so its top corners round
SCALE, SS = 2, 4  # output scale, supersample factor on top of it
NAVY = (21, 27, 37, 255)
OUT = os.path.dirname(os.path.abspath(__file__))


def caps(h):
    return math.ceil(h * math.tan(math.radians(ANGLE))) + 10


def mask_poly(size, pts, radius):
    m = Image.new("L", size, 0)
    ImageDraw.Draw(m).polygon(pts, fill=255)
    if radius > 0:  # round the corners: blur, then threshold
        m = m.filter(ImageFilter.GaussianBlur(radius)).point(lambda v: 255 if v >= 128 else 0)
    return m


def make(h):
    run = h * math.tan(math.radians(ANGLE))
    cap = caps(h)
    w = 2 * cap + CENTER
    k = SCALE * SS
    cw, ch = w * k, (h + LIP + PAD) * k
    x0 = (cap - run) / 2  # centre the parallelogram's ends inside the caps
    t, b = PAD * k, (PAD + h) * k
    face = [((x0 + run) * k, t), ((w - x0) * k, t), ((w - x0 - run) * k, b), (x0 * k, b)]
    dx = INK / math.cos(math.radians(ANGLE)) * k
    tn = INK * math.tan(math.radians(ANGLE)) * k
    inset = [(face[0][0] + dx - tn, t + INK * k), (face[1][0] - dx - tn, t + INK * k),
             (face[2][0] - dx + tn, b - INK * k), (face[3][0] + dx + tn, b - INK * k)]
    r = 2.2 * k
    m_face = mask_poly((cw, ch), face, r)
    m_lip = Image.new("L", (cw, ch), 0)
    m_lip.paste(m_face.crop((0, 0, cw, ch - LIP * k)), (0, LIP * k))
    m_ink = ImageChops.lighter(m_face, m_lip)
    m_fill = mask_poly((cw, ch), inset, 1.4 * k)
    band = Image.new("L", (cw, ch), 0)
    ImageDraw.Draw(band).rectangle([0, 0, cw, t + round(h * 0.44 * k)], fill=255)
    m_hi = ImageChops.multiply(m_fill, band)
    for name, m, color in (("ink", m_ink, NAVY), ("fill", m_fill, (255, 255, 255, 255)), ("hi", m_hi, (255, 255, 255, 255))):
        img = Image.new("RGBA", (cw, ch), color[:3] + (0,))
        solid = Image.new("RGBA", (cw, ch), color)
        img.paste(solid, (0, 0), m)
        img = img.resize((w * SCALE, (h + LIP + PAD) * SCALE), Image.LANCZOS)
        img.save(os.path.join(OUT, f"slant{h}_{name}.png"))
    return w, cap


if __name__ == "__main__":
    for h in HEIGHTS:
        w, cap = make(h)
        print(f"slant{h}: canvas {w}x{h + LIP + PAD} design px, caps {cap}")
