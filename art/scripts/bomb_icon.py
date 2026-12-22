"""The HUD's bomb icon (Icons "core"): the bomb v3 model with a shorter tail and a bigger spark, lit for small sizes, with
the icon set's navy outline (art/ui/icons/ICONS.md). Run: python art/scripts/bomb_icon.py
It renders through Blender, then writes art/ui/icons/final/core.png (256 px) and replica/codex/bomb.png (1024 px), the bomb in the Bash and Steal icons:
run `render.ps1 -Bomb` after it."""
import sys, subprocess, tempfile
from pathlib import Path
HERE = Path(__file__).resolve(); RAW = Path(tempfile.gettempdir())/"bomb_icon_raw.png"
BLENDER = "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe"

def render():
    sys.path.insert(0, str(HERE.parent)); import bomb_v3 as b; from hammer_v2_kit import bpy, br, Rig, Vector, Matrix
    b.TAIL[:] = [(0, 0, 1.4), (0, 0, 1.52), (.1, 0, 1.68), (.32, 0, 1.74), (.56, 0, 1.68), (.78, 0, 1.72)]
    rope = b.rope; b.rope = lambda P: rope(P, .14, .12, 1.4)
    sc = br.reset(); r = Rig("icon"); b.bomb(r); glb = RAW.with_suffix(".glb"); r.build(glb); glb.unlink(); b.shade()
    nt = bpy.data.materials["glow"].node_tree
    next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED").inputs["Emission Strength"].default_value = .55
    s = next(o for o in bpy.data.objects if o.name.startswith("spark_"))
    c = sum((v.co for v in s.data.vertices), Vector())/len(s.data.vertices)
    for v in s.data.vertices: v.co = c+(v.co-c)*1.45
    br.world("#93A4E8", "#2C2F66", .45); t = Vector((0, 0, .2))
    br.area((4, 6, 6), t, 420, 2.5); br.area((-6, 3, 1), t, 300, 3, (.55, .7, 1)); br.area((5, -2, -2), t, 260, 3, (1, .7, .4))
    sc.render.engine = "CYCLES"; sc.cycles.samples = 32; sc.cycles.use_denoising = True; sc.render.film_transparent = True
    sc.view_settings.view_transform = "Standard"; sc.render.resolution_x = sc.render.resolution_y = 1100; sc.render.image_settings.color_mode = "RGBA"
    sc.camera = br.camera((-.6, 9, 1.9), (.15, 0, .55), 28); sc.render.filepath = str(RAW); bpy.ops.render.render(write_still=True)

def finish():
    from PIL import Image, ImageFilter, ImageEnhance
    art = Image.open(RAW).convert("RGBA"); art = art.crop(art.getbbox()); k = 700/max(art.size)
    art = art.resize((round(art.width*k), round(art.height*k)), Image.LANCZOS); im = Image.new("RGBA", (800, 800)); im.alpha_composite(art, ((800-art.width)//2, (800-art.height)//2))
    a = im.getchannel("A"); im = ImageEnhance.Contrast(ImageEnhance.Color(im.convert("RGB")).enhance(1.3)).enhance(1.15); im.putalpha(a)
    g = a.point(lambda v: 255 if v > 100 else 0)
    for _ in range(4): g = g.filter(ImageFilter.MaxFilter(11))
    g = g.filter(ImageFilter.GaussianBlur(5)).point(lambda v: max(0, min(255, (v-100)*5)))
    out = Image.new("RGBA", im.size, "#0B1020"); out.putalpha(g); out.alpha_composite(im); out = out.crop(out.getbbox())
    for name, size in (("final/core", 256), ("replica/codex/bomb", 1024)):   # bomb.png: the Bash and Steal icons (render.ps1 -Bomb)
        k = size*.96/max(out.size); o = out.resize((round(out.width*k), round(out.height*k)), Image.LANCZOS)
        im = Image.new("RGBA", (size, size)); im.alpha_composite(o, ((size-o.width)//2, (size-o.height)//2)); im.save(HERE.parents[1]/f"ui/icons/{name}.png")

if "bpy" in sys.modules or "blender" in Path(sys.executable).name.lower() or "--in-blender" in sys.argv: render()
else:
    subprocess.run([BLENDER, "-b", "--factory-startup", "-P", str(HERE), "--", "--in-blender"], check=True, stdout=subprocess.DEVNULL); finish()
