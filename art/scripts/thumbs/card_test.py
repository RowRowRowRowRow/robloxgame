"""Shows the finished thumbnails the way players meet them: small rounded 16:9 cards on Roblox's light and dark pages.
python art/scripts/thumbs/card_test.py  -> art/thumbnails/card_test.png"""
import glob, os
from PIL import Image, ImageDraw
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "thumbnails"); F = sorted(glob.glob(os.path.join(D, "[0-9][0-9]*-*.png")))
def row(w, bg, cols=5, s=2):
    h = w*9//16; g = 14; R = (len(F)+cols-1)//cols; im = Image.new("RGB", ((w+g)*cols+g, (h+34)*R+g), bg)
    for k, p in enumerate(F):
        t = Image.open(p).convert("RGB").resize((w, h), Image.LANCZOS); m = Image.new("L", (w*4, h*4)); ImageDraw.Draw(m).rounded_rectangle([0, 0, w*4-1, h*4-1], 32, fill=255)
        x, y = g+(k % cols)*(w+g), g+(k//cols)*(h+34); im.paste(t, (x, y), m.resize((w, h), Image.LANCZOS)); c = (90, 92, 100); d = ImageDraw.Draw(im); d.rounded_rectangle([x, y+h+7, x+w*.62, y+h+14], 3, fill=c)
    return im
a, b = row(238, (255, 255, 255)), row(150, (18, 18, 21)); W = max(a.width, b.width); s = Image.new("RGB", (W, a.height+b.height), (18, 18, 21)); s.paste(a, (0, 0)); s.paste(b, ((W-b.width)//2, a.height)); s.save(os.path.join(D, "card_test.png"))
