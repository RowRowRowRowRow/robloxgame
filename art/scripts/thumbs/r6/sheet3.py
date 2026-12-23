"""python sheet3.py out.jpg folder cols tilewidth [ids...]: contact sheet of the wide pictures (or folder/square)"""
import sys, os; from PIL import Image
o, d, c, w = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]); fs = sorted(f for f in os.listdir(d) if f[0].isdigit() and (not sys.argv[5:] or f[:2] in sys.argv[5:])); im = [Image.open(os.path.join(d, f)).convert("RGB") for f in fs]; h = w*im[0].height//im[0].width; g = 8; s = Image.new("RGB", (c*(w+g)+g, ((len(im)+c-1)//c)*(h+g)+g), "#1b1d22")
for i, m in enumerate(im): s.paste(m.resize((w, h), Image.LANCZOS), (g+(i % c)*(w+g), g+(i//c)*(h+g)))
s.save(o, quality=88)
