"""Flat hammer icons for the locker tiles: art/exports/skins/<id>.png (384 px, transparent).
Each hammer lies on the diagonal, head at upper left, in flat colour with two-tone shading, a thin ink line and a soft
light outline, so a tile shows a picture instead of a live 3D view. The shaft is drawn shorter and thicker than the model's.

Run: python art/scripts/skin_icons.py [ids...]   (three Blenders at a time, then the finish and sheet.png)
Upload the PNGs as Image and put the ids in src/client/Icons.luau (Icons.skins)."""
import os, subprocess, sys, tempfile
from pathlib import Path
HERE = Path(__file__).resolve(); ART = HERE.parents[1]; OUT = ART/"exports/skins"; RAW = Path(tempfile.gettempdir())/"br_skin_icons"
BLENDER = "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe"
V2 = ("binary", "kiln", "prism", "tempest", "skipper", "victorylap", "corebreaker")     # art/exports/hammer/v2/<id>.glb
IDS = ("classic", "rivet", "dogbone", "ladle", "stopper", "hotdog", "melon", "sucker", "topiary", "floodlight", "piepress",
       "coil", "sundial", "sprout", "sonar") + V2
TEAM = "#F2EBDD"                                                                        # team lights: neutral, as in the locker
GLOW = dict(planet="#FFB347", lava="#FF7A1C", plasma="#FFC93C", glow="#FFD98A")
VIEW = dict(hotdog=(-108, 38), piepress=(-108, 38), skipper=(-134, -10), corebreaker=(-122, 12), victorylap=(-122, 12))   # yaw, pitch
NECK, SHORT, THICK = 1.5, .52, 1.8                                                     # the shaft below NECK studs
SIZE = 768


def render(ids):
    sys.path.insert(0, str(HERE.parent)); sys.dont_write_bytecode = True
    import bpy, brlib as br
    from math import radians
    from mathutils import Matrix, Vector
    for k in ids:
        sc = br.reset()
        if k in V2: bpy.ops.import_scene.gltf(filepath=str(ART/f"exports/hammer/v2/{k}.glb"))
        else:
            with bpy.data.libraries.load(str(ART/"blender"/("hammer.blend" if k == "classic" else f"hammer_{k}.blend"))) as (src, dst):
                dst.objects = [n for n in src.objects if n.startswith("BR_Hammer") and "Collision" not in n]
            for o in dst.objects: sc.collection.objects.link(o)
        bpy.context.view_layer.update()
        yaw, pitch = VIEW.get(k, (-112, 10))
        pose = Matrix.Rotation(radians(-45), 4, 'Y') @ Matrix.Rotation(radians(pitch), 4, 'X') @ Matrix.Rotation(radians(yaw), 4, 'Z')
        lo, hi = Vector((9e9,)*3), Vector((-9e9,)*3); meshes = [o for o in sc.objects if o.type == "MESH" and not o.name.startswith("lids")]
        for o in [o for o in sc.objects if o.name.startswith("lids")]: bpy.data.objects.remove(o)
        for o in meshes:
            me = o.data = o.data.copy(); w = o.matrix_world.copy(); o.parent = None; o.matrix_world = Matrix()
            for v in me.vertices:
                p = w @ v.co
                if p.z < NECK:
                    t = min(1, (NECK-p.z)/.5); p.x *= 1+(THICK-1)*t; p.y *= 1+(THICK-1)*t; p.z = NECK+(p.z-NECK)*SHORT
                v.co = p = pose @ p
                lo = Vector(map(min, lo, p)); hi = Vector(map(max, hi, p))
            me.update()
        sc.camera = br.camera(((lo.x+hi.x)/2, -40, (lo.z+hi.z)/2), ((lo.x+hi.x)/2, 0, (lo.z+hi.z)/2))
        sc.camera.data.type = 'ORTHO'; sc.camera.data.ortho_scale = max(hi.x-lo.x, hi.z-lo.z)*1.04
        r = sc.render; r.engine = "CYCLES"; r.film_transparent = True; r.resolution_x = r.resolution_y = SIZE
        r.image_settings.color_mode = "RGBA"; sc.view_settings.view_transform = "Standard"; sc.cycles.use_denoising = False
        mats = {m for o in meshes for m in o.data.materials if m}

        def flat(m):
            """The material's own colour, unlit."""
            nt = m.node_tree; n = m.name.split(".")[0]; out = next(x for x in nt.nodes if x.type == "OUTPUT_MATERIAL")
            em = nt.nodes.new("ShaderNodeEmission"); b = next((x for x in nt.nodes if x.type == "BSDF_PRINCIPLED"), None)
            at = next((o.data.color_attributes[0].name for o in meshes if o.data.color_attributes and m.name in o.data.materials), None)
            if k in V2: n = next(o.name for o in meshes if m.name in o.data.materials).split(".")[0].split("_")[-1]
            fixed = GLOW.get(n) or (TEAM if n in ("team", "teamcloth") or n in ("BR_Emissive_Blue", "BR_Emissive_Orange") else None)
            if k == "classic" and n == "BR_PaintedMetal_Orange": fixed = "#46536A"
            if fixed: em.inputs[0].default_value = br.hexc(fixed)
            elif at and k in V2:
                a = nt.nodes.new("ShaderNodeVertexColor"); a.layer_name = at; nt.links.new(a.outputs[0], em.inputs[0])
            elif b.inputs["Base Color"].is_linked: nt.links.new(b.inputs["Base Color"].links[0].from_socket, em.inputs[0])
            else: em.inputs[0].default_value = b.inputs["Base Color"].default_value
            nt.links.new(em.outputs[0], out.inputs[0])

        def shot(name, samples):
            sc.cycles.samples = samples; r.filepath = str(RAW/f"{k}_{name}.png"); bpy.ops.render.render(write_still=True)
        for m in mats: m.use_nodes = True; flat(m)
        shot("flat", 8)
        nm = bpy.data.materials.new("normal"); nm.use_nodes = True; nt = nm.node_tree; bpy.context.view_layer.material_override = nm
        nt.nodes.clear(); g, o, e, s, a = (nt.nodes.new(x) for x in ("ShaderNodeNewGeometry", "ShaderNodeOutputMaterial", "ShaderNodeEmission", "ShaderNodeVectorMath", "ShaderNodeVectorMath"))
        s.operation = 'SCALE'; s.inputs["Scale"].default_value = .5; a.operation = 'ADD'; a.inputs[1].default_value = (.5, .5, .5)
        nt.links.new(g.outputs["Normal"], s.inputs[0]); nt.links.new(s.outputs[0], a.inputs[0]); nt.links.new(a.outputs[0], e.inputs[0]); nt.links.new(e.outputs[0], o.inputs[0])
        sc.view_settings.view_transform = "Raw"; shot("normal", 6)


PUNCH = dict.fromkeys(V2, (1.36, 1.2))                                                 # colour, contrast: their baked shading is soft


def finish(k):
    import numpy as np
    from PIL import Image, ImageFilter
    get = lambda n: np.asarray(Image.open(RAW/f"{k}_{n}.png").convert("RGBA")).astype(np.float32)/255
    flat, nrm = get("flat"), get("normal")[..., :3]; a = flat[..., 3]
    key = np.array([-.42, -.62, .66]); light = ((nrm*2-1)*key).sum(-1)/np.linalg.norm(key)     # from the upper left, towards us
    step = lambda x, lo, hi: np.clip((x-lo)/(hi-lo), 0, 1)
    tone = .68+.32*step(light, .24, .32); hot = step(light, .93, .965)                   # shade, base, a little highlight
    c = flat[..., :3]; grey = c.mean(-1, keepdims=True); sat, con = PUNCH.get(k, (1.18, 1)); c = grey+(c-grey)*sat
    c = np.clip(.5+(c-.5)*con, 0, 1); c = .07+.93*c
    c = c*tone[..., None]*np.array([.98, .99, 1.04]); c = c+(1-c)*(hot*.22)[..., None]
    edge = np.zeros_like(a)                                                             # creases: thin ink inside the shape
    for ax in (0, 1):
        for d in (-1, 1): edge = np.maximum(edge, np.abs(nrm-np.roll(nrm, d*2, ax)).sum(-1))
    c = c*(1-.62*step(edge, .45, .9)[..., None])
    im = Image.fromarray((np.dstack([np.clip(c, 0, 1), a])*255).astype(np.uint8), "RGBA")
    box = im.getbbox(); im = im.crop(box); n = 650; s = n/max(im.size); im = im.resize((round(im.width*s), round(im.height*s)), Image.LANCZOS)
    big = Image.new("RGBA", (720, 720)); big.paste(im, ((720-im.width)//2, (720-im.height)//2)); A = big.getchannel("A")
    solid = A.point(lambda v: 255 if v > 90 else 0)
    def grow(mask, px, blur):
        for _ in range(px//4): mask = mask.filter(ImageFilter.MaxFilter(9))
        return mask.filter(ImageFilter.GaussianBlur(blur))
    out = Image.new("RGBA", big.size, "#FFFFFF"); out.putalpha(grow(solid, 12, 12).point(lambda v: int(v*.6)))   # soft halo
    ring = Image.new("RGBA", big.size, "#FFFFFF"); ring.putalpha(grow(solid, 8, 1.6)); out.alpha_composite(ring)      # crisp outline
    out.alpha_composite(big); OUT.mkdir(parents=True, exist_ok=True); out.resize((384, 384), Image.LANCZOS).save(OUT/f"{k}.png", optimize=True)


def sheet():
    from PIL import Image
    ids = [k for k in IDS if (OUT/f"{k}.png").exists()]; im = Image.new("RGB", (6*270, -(-len(ids)//6)*270), "#0B3F86")
    for i, k in enumerate(ids): p = Image.open(OUT/f"{k}.png").resize((256, 256), Image.LANCZOS); im.paste(p, (i % 6*270+7, i//6*270+7), p)
    im.save(OUT/"sheet.png")


if "--in-blender" in sys.argv: render(sys.argv[sys.argv.index("--in-blender")+1:])
elif __name__ == "__main__":
    ids = sys.argv[1:] or list(IDS); RAW.mkdir(exist_ok=True)
    if os.environ.get("FINISH_ONLY") != "1":
        jobs = [subprocess.Popen([BLENDER, "-b", "--factory-startup", "-P", str(HERE), "--", "--in-blender", *ids[i::3]],
                                 stdout=open(RAW/f"log{i}.txt", "w"), stderr=subprocess.STDOUT) for i in range(3) if ids[i::3]]
        for j in jobs: j.wait()
    for k in ids: finish(k)
    sheet()
