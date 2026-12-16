"""Blender 5.3 -b --factory-startup -P art/scripts/hammer_sheets.py
Reopen the twenty finished props at a shared scale. Optional -- silhouette or lineup.
"""
import sys
from pathlib import Path
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy
from math import radians
from mathutils import Matrix
import brlib as br
import hammer_core_breaker as cb
from hammer_catalogue import CAT, OUT, P

TIERS = {"Common":"F2EBDD","Rare":"4FECCB","Epic":"A1A1FF","Legendary":"FFD23F","Exclusive":"FF78CD"}


def sheet(sil):
    sc = br.reset()
    name = "silhouette" if sil else "lineup"
    camera = br.camera((0,-54,0),(0,0,0))
    camera.data.type = 'ORTHO'
    camera.data.ortho_scale = 45
    # Square print, one row per tier. Plates and type cannot cast shadows on the props.
    cb.setup_render(camera,(2160,2160),6 if sil else 5)
    sc.cycles.max_bounces = 1
    sc.cycles.use_denoising = not sil
    sc.view_settings.exposure = 0
    if sil:
        sc.view_settings.view_transform = "Standard"
        sc.render.filter_size = .72
        sc.render.dither_intensity = 0
    br.world("#E9ECF1" if sil else "#7786A3","#E9ECF1" if sil else "#445272",.72)
    ink = cb.flat("Ink","172135" if sil else "F2EBDD")
    black = cb.flat("Black","000000")
    rowmat = cb.flat("Field","FFFFFF" if sil else "27354B")
    back = cb.flat("Ground","EEF0F3" if sil else "121B29")
    collection = br.coll("Board")

    def panel(mat,x,z,w,h,y=3):
        ob=br.finish(br.box((w,.04,h),(x,y,z)),"Panel",mat,collection)
        ob.visible_shadow = ob.visible_diffuse = ob.visible_glossy = False

    panel(back,0,0,46,46,4)
    cb.label("CRUCIBLE WORKS    /    HAMMER SERIES", -10.6,20.72,.945,ink)
    cb.label("SILHOUETTES     /     20" if sil else "BOMB RUSH     /     20",16.4,20.72,.69,ink)
    for row,(tier,hue) in enumerate(TIERS.items()):
        ids = [key for key,spec in CAT.items() if spec[1]==tier]
        z = 15.21-row*8.21
        accent = ink if sil else cb.flat(tier,hue)
        panel(rowmat,3.6,z,36.2,8.03)
        panel(accent,-14.56,z,.101,8.03)
        cb.label(tier.upper(),-18.44,z+.08,.786,accent)
        for k in range(row+1):
            panel(accent,-18.44+(k-row/2)*.53,z+.97,.309,.28)
        for i,key in enumerate(ids):
            x=3.6+(i-(len(ids)-1)/2)*7.04
            models=cb.append("hammer_"+key+".blend",P)
            assert len(models)>=10,(key,len(models))
            yaw,pitch,roll = -112,12,-18
            if key in ("hotdog","piepress"):
                pitch = 38
            if key=="skipper":
                yaw=-139
            if sil:
                yaw,pitch,roll = -90,0,0
            pose = (Matrix.Translation((x,0,z+.32)) @ Matrix.Rotation(radians(roll),4,'Y')
                    @ Matrix.Rotation(radians(pitch),4,'X') @ Matrix.Rotation(radians(yaw),4,'Z')
                    @ Matrix.Scale(.94,4) @ Matrix.Translation((0,0,-.67)))
            for ob in models:
                ob.matrix_world=pose
                if sil:
                    ob.data.materials[0]=black
            cb.label(CAT[key][0],x,z-3.352,.623,ink)
    if not sil:
        for z in (18,1,-15):
            br.area((-7,-14,z+8),(0,0,z),5400,19,(1,.904,.825))
            br.area((8,-10,z),(0,0,z),2350,16,(.63,.78,1))
            br.area((1,8,z+4),(0,0,z),6900,12,(.52,.72,1))
    sc.render.filepath=str(OUT/(name+".png"))
    bpy.ops.render.render(write_still=True)


if __name__=="__main__":
    args=sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
    if not args or "silhouette" in args:
        sheet(True)
    if not args or "lineup" in args:
        sheet(False)
