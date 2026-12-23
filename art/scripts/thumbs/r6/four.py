import sys, os; from PIL import Image
out, d, w = sys.argv[1], sys.argv[2], int(sys.argv[3]); ids = sys.argv[4:]; fs = sorted(os.listdir(d)); P = [next(f for f in fs if f.startswith(i+"-")) for i in ids]; h = w*9//16; o = Image.new("RGB", (w*2, h*((len(P)+1)//2)))
for i, f in enumerate(P): o.paste(Image.open(os.path.join(d, f)).convert("RGB").resize((w, h), Image.LANCZOS), ((i%2)*w, (i//2)*h))
o.save(out, quality=88)
