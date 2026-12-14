"""Three cheap top-down layout concepts for The Rush Terminal (PIL only, 1 px = 0.5 stud).
Usage: python concepts.py  -> ../concepts/concepts.png"""
import os
from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(__file__), "..", "concepts")
S = 2.0  # px per stud
COL = dict(plaza="#E8E1D2", spawn="#F2EBDD", match="#FFD23F", train="#B7FF43", legend="#A77BFF", wall="#252C38",
           core="#FFD23F", path="#9AA3B0", bg="#3B4660")

def panel(title, shapes, notes):
    im = Image.new("RGB", (400, 460), COL["bg"]); d = ImageDraw.Draw(im)
    c = (200, 220)
    def P(x, y): return (c[0] + x * S, c[1] - y * S)
    for kind, col, pts in shapes:
        if kind == "poly": d.polygon([P(*p) for p in pts], fill=COL[col], outline=COL["wall"])
        elif kind == "circle":
            (x, y), r = pts; d.ellipse([P(x - r, y + r), P(x + r, y - r)], fill=COL[col], outline=COL["wall"], width=2)
        elif kind == "line": d.line([P(*p) for p in pts], fill=COL[col], width=4)
    d.text((10, 8), title, fill="white")
    for i, n in enumerate(notes): d.text((10, 400 + i * 14), n, fill="white")
    return im

def rect(x0, y0, x1, y1): return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]

A = panel("A  Hub and spokes (chosen)", [
    ("poly", "spawn", rect(-16, -54, 16, -26)), ("poly", "match", rect(-22, 26, 22, 70)),
    ("poly", "train", rect(-74, -22, -26, 22)), ("poly", "legend", rect(26, -22, 70, 22)),
    ("circle", "plaza", ((0, 0), 32)), ("circle", "core", ((0, 0), 6))],
    ["Octagon plaza under the core; four short wings.", "Spawn faces the core; every wing mouth", "is visible from the plaza. Max walk ~11 s."])
B = panel("B  Main street", [
    ("poly", "plaza", rect(-14, -80, 14, 80)), ("poly", "spawn", rect(-14, -80, 14, -60)),
    ("poly", "train", rect(-50, -50, -14, -10)), ("poly", "legend", rect(14, -50, 50, -10)),
    ("poly", "match", rect(-30, 40, 30, 80)), ("circle", "core", ((0, 10), 6))],
    ["Linear concourse from spawn to arena gate.", "Strong axis, but long walks (~14 s) and", "side areas hide behind the street walls."])
C = panel("C  Stacked ring", [
    ("circle", "plaza", ((0, 0), 60)), ("circle", "bg", ((0, 0), 34)), ("circle", "core", ((0, 0), 8)),
    ("poly", "match", rect(-14, 34, 14, 60)), ("poly", "train", rect(-60, -14, -34, 14)),
    ("poly", "legend", rect(34, -14, 60, 14)), ("poly", "spawn", rect(-14, -60, 14, -34))],
    ["Ring concourse round a sunken atrium; mezzanine", "above. Striking, but stairs and drops fight", "movement and split a small server."])
sheet = Image.new("RGB", (1200, 460)); [sheet.paste(im, (i * 400, 0)) for i, im in enumerate((A, B, C))]
os.makedirs(OUT, exist_ok=True); sheet.save(os.path.join(OUT, "concepts.png")); print("ok")
