"""python view.py name [width]   quick look at a render pass file"""
import sys, os; sys.path[:0] = [os.path.dirname(os.path.dirname(os.path.abspath(__file__)))]
import numpy as np, grade as G
from PIL import Image
for n in sys.argv[2:]:
    e = G.read_exr(os.path.join(G.WORK, n+".exr")); f = lambda end: next(v for k, v in e.items() if k.endswith(end)); x = np.stack([f("Combined."+c) for c in "RGB"], -1)
    im = Image.fromarray((G.to_srgb(x)*255).astype(np.uint8)); w = int(sys.argv[1]); im.resize((w, w*im.height//im.width), Image.LANCZOS).save(os.path.join(G.WORK, n+".jpg"), quality=90)
