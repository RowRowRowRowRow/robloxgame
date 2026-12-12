"""Contact sheet with system Python + PIL:  python sheet.py out.jpg cols cellW cellH img1 img2 ..."""
import sys
from PIL import Image
out, cols, cw, ch = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), int(sys.argv[4]); ps = sys.argv[5:]
rows = (len(ps) + cols - 1) // cols
s = Image.new("RGB", (cols * cw, rows * ch), (12, 14, 20))
for i, p in enumerate(ps):
    im = Image.open(p).convert("RGB"); im.thumbnail((cw, ch)); s.paste(im, ((i % cols) * cw, (i // cols) * ch))
s.save(out, quality=85)
