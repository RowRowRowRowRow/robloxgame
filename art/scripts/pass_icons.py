"""Game pass icons: Instant Spin and 2x Coins. Flat, in the game palette (docs/art-direction.md).

Run: python art/scripts/pass_icons.py  ->  art/ui/passes/*.png (512x512)
"""
import math
import os

from PIL import Image, ImageDraw, ImageFilter, ImageFont

S = 4  # supersample
N = 512
W = N * S
OUT = os.path.join(os.path.dirname(__file__), "..", "ui", "passes")
FONT = "C:/Windows/Fonts/ariblk.ttf"

GUN = (37, 44, 56)
NAVY = (20, 26, 38)
GOLD = (255, 210, 63)
GOLD_DK = (214, 150, 20)
GOLD_LT = (255, 236, 150)
BLUE = (56, 200, 255)
BLUE_DK = (22, 108, 168)
ORANGE = (255, 113, 56)
WHITE = (242, 235, 221)


def p(x, y):
    return (x * S, y * S)


def badge(inner, outer):
    """A round badge: dark ring, radial glow inside."""
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([p(8, 8), p(504, 504)], fill=NAVY)
    steps = 60
    for i in range(steps):
        t = i / (steps - 1)
        r = 228 - t * 200
        c = tuple(int(outer[k] + (inner[k] - outer[k]) * t) for k in range(3))
        d.ellipse([p(256 - r, 256 - r), p(256 + r, 256 + r)], fill=c)
    # Rays.
    rays = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    rd = ImageDraw.Draw(rays)
    for i in range(12):
        a0 = math.radians(i * 30)
        a1 = a0 + math.radians(11)
        rd.polygon([p(256, 256), p(256 + 260 * math.cos(a0), 256 + 260 * math.sin(a0)),
                    p(256 + 260 * math.cos(a1), 256 + 260 * math.sin(a1))], fill=(255, 255, 255, 26))
    mask = Image.new("L", (W, W), 0)
    ImageDraw.Draw(mask).ellipse([p(28, 28), p(484, 484)], fill=255)
    img.paste(rays, (0, 0), Image.composite(rays, Image.new("RGBA", (W, W)), mask))
    d = ImageDraw.Draw(img)
    d.ellipse([p(20, 20), p(492, 492)], outline=GOLD, width=10 * S)
    return img


def shadow(img, shape_fn, off=(0, 10), blur=10):
    sh = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    shape_fn(ImageDraw.Draw(sh), (0, 0, 0, 120), off)
    sh = sh.filter(ImageFilter.GaussianBlur(blur * S))
    img.alpha_composite(sh)


def sparkle(d, x, y, r):
    d.polygon([p(x, y - r), p(x + r * 0.22, y - r * 0.22), p(x + r, y), p(x + r * 0.22, y + r * 0.22),
               p(x, y + r), p(x - r * 0.22, y + r * 0.22), p(x - r, y), p(x - r * 0.22, y - r * 0.22)], fill=(255, 255, 255))


def finish(img, name):
    os.makedirs(OUT, exist_ok=True)
    img.resize((N, N), Image.LANCZOS).save(os.path.join(OUT, name))


def instant_spin():
    img = badge(BLUE, BLUE_DK)

    def case(d, fill, off=(0, 0)):
        ox, oy = off
        d.rounded_rectangle([p(120 + ox, 250 + oy), p(392 + ox, 400 + oy)], radius=18 * S, fill=fill)

    shadow(img, case)
    d = ImageDraw.Draw(img)
    # The case: body, lid, seam, corners, latch.
    d.rounded_rectangle([p(120, 250), p(392, 400)], radius=18 * S, fill=GUN, outline=NAVY, width=6 * S)
    d.rounded_rectangle([p(110, 224), p(402, 266)], radius=12 * S, fill=(62, 74, 94), outline=NAVY, width=6 * S)
    d.rectangle([p(124, 268), p(388, 278)], fill=BLUE)
    for x in (138, 354):
        d.rounded_rectangle([p(x, 228), p(x + 20, 396)], radius=6 * S, fill=WHITE)
    d.rounded_rectangle([p(236, 262), p(276, 312)], radius=8 * S, fill=WHITE, outline=NAVY, width=4 * S)
    d.rectangle([p(248, 278), p(264, 296)], fill=BLUE)

    # A big gold bolt through it.
    bolt = [(300, 70), (196, 262), (262, 262), (214, 444), (340, 216), (270, 216), (322, 70)]

    def boltshape(dd, fill, off=(0, 0)):
        dd.polygon([p(x + off[0], y + off[1]) for x, y in bolt], fill=fill)

    shadow(img, boltshape, off=(6, 10), blur=8)
    d = ImageDraw.Draw(img)
    d.polygon([p(x, y) for x, y in bolt], fill=GOLD, outline=NAVY, width=8 * S)
    d.polygon([p(x, y) for x, y in [(298, 92), (222, 244), (246, 244), (310, 92)]], fill=GOLD_LT)
    sparkle(d, 380, 140, 30)
    sparkle(d, 140, 170, 18)
    finish(img, "instant_spin.png")


def double_coins():
    img = badge(ORANGE, (150, 52, 20))

    def coin(d, cx, cy, r):
        d.ellipse([p(cx - r, cy - r + 18), p(cx + r, cy + r + 18)], fill=GOLD_DK, outline=NAVY, width=7 * S)
        d.ellipse([p(cx - r, cy - r), p(cx + r, cy + r)], fill=GOLD, outline=NAVY, width=7 * S)
        d.ellipse([p(cx - r * 0.7, cy - r * 0.7), p(cx + r * 0.7, cy + r * 0.7)], outline=GOLD_DK, width=6 * S)
        d.arc([p(cx - r * 0.82, cy - r * 0.82), p(cx + r * 0.82, cy + r * 0.82)], 200, 290, fill=GOLD_LT, width=8 * S)

    def coins_shadow(d, fill, off=(0, 0)):
        for cx, cy, r in ((196, 300, 96), (312, 228, 96)):
            d.ellipse([p(cx - r + off[0], cy - r + off[1]), p(cx + r + off[0], cy + r + 18 + off[1])], fill=fill)

    shadow(img, coins_shadow, off=(0, 12), blur=10)
    d = ImageDraw.Draw(img)
    coin(d, 312, 228, 96)
    coin(d, 196, 300, 96)

    # "2x" on a tilted plate.
    font = ImageFont.truetype(FONT, 132 * S)
    tag = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    td = ImageDraw.Draw(tag)
    td.text(p(256, 256), "2x", font=font, anchor="mm", fill=WHITE, stroke_width=14 * S, stroke_fill=NAVY)
    tag = tag.rotate(-10, resample=Image.BICUBIC, center=p(256, 256))
    img.alpha_composite(tag, (int(78 * S), int(108 * S)))
    d = ImageDraw.Draw(img)
    sparkle(d, 120, 150, 26)
    sparkle(d, 400, 330, 18)
    finish(img, "double_coins.png")


if __name__ == "__main__":
    instant_spin()
    double_coins()
