"""Bomb Rush icons in the ForgeGUI cel style, drawn with PIL (no paid service).

Each icon is a stack of parts. A part is a mask plus three tones: the base colour, a light rim on the
upper-left and a dark band on the lower-right (cel shading from a top-left light), a thin navy line
round the part, and an optional gloss blob. A thick navy outline is drawn behind the union of all parts.
Drawn at 1024 px and downsampled to 512 for smooth edges.

Run: python art/ui/icons/replica/claude/make_icons.py
"""

import math
import os

from PIL import Image, ImageChops, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
N = 1024

NAVY = (21, 27, 37)
WHITE = (242, 235, 221)
BLUE = (56, 200, 255)
ORANGE = (255, 113, 56)
GOLD = (255, 210, 63)
GREEN = (183, 255, 67)
GUN = (37, 44, 56)
STEEL = (65, 75, 91)


def shade(c, k):
	"""k < 0 darkens towards navy, k > 0 lightens towards white."""
	t = NAVY if k < 0 else (255, 255, 255)
	k = abs(k)
	return tuple(round(a + (b - a) * k) for a, b in zip(c, t))


def mask(fn):
	m = Image.new("L", (N, N), 0)
	fn(ImageDraw.Draw(m))
	return m


def shift(m, dx, dy):
	out = Image.new("L", (N, N), 0)
	out.paste(m, (dx, dy))
	return out


def grow(m, r):
	"""Dilate (r > 0) or erode (r < 0) a mask by about r px using blur + threshold."""
	if r == 0:
		return m
	b = m.filter(ImageFilter.GaussianBlur(abs(r) / 1.6))
	cut = 18 if r > 0 else 237
	return b.point(lambda v: 255 if v > cut else 0)


class Icon:
	def __init__(self):
		self.parts = []

	def part(self, m, base, rim=26, light=0.35, dark=-0.28, line=10, gloss=None, grad=0.55):
		self.parts.append((m, base, rim, light, dark, line, gloss, grad))
		return m

	def render(self, outline=30):
		img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
		union = Image.new("L", (N, N), 0)
		for p in self.parts:
			union = ImageChops.lighter(union, p[0])
		img.paste(NAVY + (255,), (0, 0), grow(union, outline))
		for m, base, rim, light, dark, line, gloss, grad in self.parts:
			img.paste(base + (255,), (0, 0), m)
			bb = m.getbbox()
			if grad and bb:
				# Top-to-bottom tone: lighter at the top, darker towards the bottom of the part.
				h = max(1, bb[3] - bb[1])
				ramp = Image.linear_gradient("L").resize((N, h))
				g = Image.new("L", (N, N), 0)
				g.paste(ramp, (0, bb[1]))
				g = ImageChops.multiply(g, m).point(lambda v: int(v * grad))
				img.paste(shade(base, -0.45) + (255,), (0, 0), g)
				top = Image.new("L", (N, N), 0)
				top.paste(ImageChops.invert(ramp).point(lambda v: max(0, v - 150) * 2), (0, bb[1]))
				img.paste(shade(base, 0.35) + (255,), (0, 0), ImageChops.multiply(top, m))
			dk = ImageChops.subtract(m, shift(m, -rim, -rim))
			img.paste(shade(base, dark) + (255,), (0, 0), dk)
			lt = ImageChops.subtract(m, shift(m, rim // 2 + 4, rim // 2 + 4))
			img.paste(shade(base, light) + (255,), (0, 0), lt)
			if gloss:
				x, y, w, h = gloss
				g = mask(lambda d: d.ellipse((x, y, x + w, y + h), fill=210))
				g = ImageChops.multiply(g, m).filter(ImageFilter.GaussianBlur(2))
				img.paste((255, 255, 255, 255), (0, 0), g)
			if line:
				img.paste(NAVY + (255,), (0, 0), ImageChops.subtract(m, grow(m, -line)))
		return img.resize((512, 512), Image.LANCZOS)


def poly(pts):
	return mask(lambda d: d.polygon(pts, fill=255))


def hexagon(cx, cy, r, rot=0):
	return [(cx + r * math.cos(math.radians(60 * i + rot)), cy + r * math.sin(math.radians(60 * i + rot))) for i in range(6)]


# 1. Dash: two slanted chevrons with blue speed lines.
def dash():
	ic = Icon()
	for i, (x, y, w) in enumerate([(70, 360, 230), (40, 470, 270), (90, 580, 200)]):
		ic.part(mask(lambda d, x=x, y=y, w=w: d.rounded_rectangle((x, y, x + w, y + 52), 26, fill=255)), BLUE, rim=14, line=8)
	for ox in (330, 590):
		s = 70  # italic slant
		pts = [(ox, 210), (ox + 160, 210), (ox + 330 + s * 0, 512), (ox + 160, 814), (ox, 814), (ox + 170, 512)]
		pts = [(px + s * (512 - py) / 300, py) for px, py in pts]
		ic.part(poly(pts), WHITE, rim=30)
	return ic.render()


# 2. Lock: steel shackle, warm-white body, navy keyhole.
def lock():
	ic = Icon()
	shackle = mask(lambda d: d.rounded_rectangle((300, 130, 724, 620), 212, fill=255))
	hole = mask(lambda d: d.rounded_rectangle((390, 220, 634, 640), 122, fill=255))
	ic.part(ImageChops.subtract(shackle, hole), STEEL, rim=22, light=0.4)
	body = ic.part(mask(lambda d: d.rounded_rectangle((210, 440, 814, 900), 80, fill=255)), WHITE, rim=34, gloss=(250, 470, 200, 90))
	ic.part(mask(lambda d: d.rounded_rectangle((210, 610, 814, 660), 10, fill=255)), shade(WHITE, -0.15), rim=0, line=6)
	ic.part(mask(lambda d: (d.ellipse((462, 560, 562, 660), fill=255), d.polygon([(482, 630), (542, 630), (562, 790), (462, 790)], fill=255))), NAVY, rim=0, line=0)
	_ = body
	return ic.render()


# 3. Coin: tilted thick coin, rim, hexagon core emblem.
def coin():
	ic = Icon()
	ic.part(mask(lambda d: d.ellipse((250, 130, 830, 900), fill=255)), shade(GOLD, -0.35), rim=0, line=10)
	ic.part(mask(lambda d: d.ellipse((190, 120, 770, 890), fill=255)), GOLD, rim=34, light=0.45, gloss=(260, 190, 150, 230))
	ring = ImageChops.subtract(mask(lambda d: d.ellipse((270, 205, 690, 805), fill=255)), mask(lambda d: d.ellipse((310, 250, 650, 760), fill=255)))
	ic.part(ring, shade(GOLD, -0.2), rim=10, light=0.5, line=6)
	ic.part(poly(hexagon(480, 505, 140, 30)), shade(GOLD, -0.12), rim=22, light=0.55, line=9)
	ic.part(poly([(500, 410), (430, 520), (490, 520), (460, 610), (540, 490), (480, 490)]), WHITE, rim=0, line=7)
	return ic.render()


# 4. Goal: segmented gold ring, radial burst, blue chevron above.
def goal():
	ic = Icon()
	ring = mask(lambda d: d.ellipse((170, 260, 854, 944), fill=255))
	inner = mask(lambda d: d.ellipse((290, 380, 734, 824), fill=255))
	gaps = mask(lambda d: [d.pieslice((120, 210, 904, 994), a - 4, a + 4, fill=255) for a in range(0, 360, 45)])
	ic.part(ImageChops.subtract(ImageChops.subtract(ring, inner), gaps), GOLD, rim=22, light=0.45)
	ic.part(mask(lambda d: d.ellipse((290, 380, 734, 824), fill=255)), shade(GUN, -0.2), rim=0, line=0, grad=0)
	glow = mask(lambda d: d.ellipse((360, 450, 664, 754), fill=255)).filter(ImageFilter.GaussianBlur(40))
	ic.part(ImageChops.multiply(glow, inner), ORANGE, rim=0, line=0, grad=0)
	burst = []
	for i in range(16):
		a = math.radians(i * 22.5)
		r = 190 if i % 2 == 0 else 70
		burst.append((512 + r * math.cos(a), 602 + r * math.sin(a)))
	ic.part(poly(burst), GOLD, rim=12, light=0.6, line=6)
	ic.part(mask(lambda d: d.ellipse((462, 552, 562, 652), fill=255)), (255, 248, 220), rim=0, line=0)
	ic.part(poly([(330, 40), (440, 40), (512, 120), (584, 40), (694, 40), (512, 240)]), BLUE, rim=22, gloss=(350, 45, 80, 40))
	return ic.render()


# 5. Win: gold trophy with handles, hexagon emblem, gunmetal stepped base.
def win():
	ic = Icon()
	for x0 in (130, 700):
		outer = mask(lambda d, x0=x0: d.ellipse((x0, 210, x0 + 200, 470), fill=255))
		hole = mask(lambda d, x0=x0: d.ellipse((x0 + 50, 260, x0 + 150, 420), fill=255))
		ic.part(ImageChops.subtract(outer, hole), shade(GOLD, -0.1), rim=16)
	ic.part(mask(lambda d: (d.rectangle((230, 150, 794, 260), fill=255), d.chord((230, -60, 794, 640), 0, 180, fill=255))), GOLD, rim=36, light=0.45, gloss=(280, 190, 110, 200))
	ic.part(poly([(450, 620), (574, 620), (560, 760), (464, 760)]), shade(GOLD, -0.15), rim=16)
	ic.part(mask(lambda d: d.rounded_rectangle((330, 740, 694, 820), 16, fill=255)), STEEL, rim=16)
	ic.part(mask(lambda d: d.rounded_rectangle((260, 800, 764, 900), 20, fill=255)), GUN, rim=20, light=0.3)
	ic.part(poly(hexagon(512, 380, 90, 30)), shade(GOLD, -0.3), rim=16, light=0.8, line=8)
	ic.part(poly(hexagon(512, 380, 45, 30)), (255, 248, 220), rim=0, line=0)
	return ic.render()


def main():
	icons = {"dash": dash(), "lock": lock(), "coin": coin(), "goal": goal(), "win": win()}
	for name, im in icons.items():
		im.save(os.path.join(HERE, f"{name}.png"))
	S, pad = 256, 24
	sheet = Image.new("RGBA", (len(icons) * (S + pad) + pad, S + 140), GUN + (255,))
	for i, im in enumerate(icons.values()):
		x = pad + i * (S + pad)
		sheet.alpha_composite(im.resize((S, S), Image.LANCZOS), (x, 12))
		sheet.alpha_composite(im.resize((40, 40), Image.LANCZOS), (x + 40, S + 50))
		sheet.alpha_composite(im.resize((64, 64), Image.LANCZOS), (x + 120, S + 38))
	sheet.convert("RGB").save(os.path.join(HERE, "preview.png"))


if __name__ == "__main__":
	main()
