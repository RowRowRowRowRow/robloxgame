"""Crucible Works hammer collection. Blender 5.3 -b --factory-startup -P art/scripts/hammer_catalogue.py
After -- supply skin ids and/or check (geometry only), asset (no render), or draft (render only).
Use hammer_sheets.py to render both comparison sheets from saved files.
Coordinates for head tools are relative to shaft top, +Y toward impact.
"""
import json
import sys
from pathlib import Path
from math import sin, cos, pi, radians, sqrt, tan
from collections import defaultdict
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy
import bmesh
from mathutils import Vector, Matrix
import hammer
import brlib as br
import hammer_core_breaker as cb

ROOT = Path(br.ROOT)
OUT = ROOT / "renders/hammers"
H = hammer.TOP
X, Y, Z = (0, pi/2, 0), (pi/2, 0, 0), (0, 0, 0)
P = cb.PREFIX
SIDES = (-1, 1)
ROLES = dict(ShaftCore="steel", Grip="rubber", Pommel="dark", Hardware="brushed",
             HeadGlow="glow_blue", FaceGlow="glow_blue", Frame="dark", Steel="steel",
             HeadShell="shell", Enamel="shell", Inlay="inlay", Ivory="paint_white",
             Bumper="rubber", Core="glow_gold", Mustard="mustard")
parts = defaultdict(list)


def add(role, *meshes):
    parts[role].extend(meshes)


def center(x, y, z):
    return x, y, z + H


def box(role, size, pos, bevel=.04, angle=0):
    add(role, br.box(size, center(*pos), (angle, 0, 0), bevel, 1))


def cyl(role, r, depth, pos, axis=Y, n=12, bevel=.0, end=None):
    add(role, br.cyl(r, depth, center(*pos), axis, n, r2=end, bevel=bevel, seg=1))


def ring(role, r, inside, depth, pos, axis=Y, n=20, start=0, stop=360):
    add(role, br.band(r, inside, depth, center(*pos), axis, n, radians(start), radians(stop)))


def ball(role, half, pos, n=12, rows=7, angle=0):
    add(role, br._xf(br.sphere(1, segs=n, rings=rows), center(*pos), (angle, 0, 0), half))


def side(role, points, width, x=0, bevel=.035):
    add(role, cb.cheek(points, width, x, bevel))


def tube(role, path, radius, n=8):
    # A continuous bevelled stroke, with rings perpendicular to the path.
    path = [Vector(center(*p)) for p in path]
    rings = []
    for i, p in enumerate(path):
        tangent = (path[min(i+1,len(path)-1)] - path[max(i-1,0)]).normalized()
        if not i:
            u = tangent.orthogonal().normalized()
        v = tangent.cross(u).normalized()
        u = v.cross(tangent).normalized()
        rings.append([p + radius*(u*cos(2*pi*j/n)+v*sin(2*pi*j/n)) for j in range(n)])
    add(role, cb.loft(rings))


def capsule(role, pos, radii, straight, n=16):
    x,y,z = pos
    rx,ry,rz = radii
    rows = []
    for s in SIDES:
        for a in ([-83,-60,-34,0] if s < 0 else [0,34,60,83]):
            t = radians(a)
            rows.append([(x+rx*cos(t)*cos(2*pi*i/n), y+s*straight+ry*sin(t),
                          H+z+rz*cos(t)*sin(2*pi*i/n)) for i in range(n)])
    add(role, cb.loft(rows))


def lathe(role, profile, n=12):
    # A turned solid around the shaft from (height above butt, radius) rows.
    bm = cb.loft([[(r*cos(2*pi*i/n), r*sin(2*pi*i/n), H+zb-hammer.L) for i in range(n)]
                  for zb, r in profile])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    add(role, bm)


def helix(role, r, z0, z1, turns, radius, phase=0, n=6):
    steps = max(2, round(turns*14))
    tube(role, [(r*cos(phase+2*pi*turns*t/steps), r*sin(phase+2*pi*turns*t/steps),
                 z0+(z1-z0)*t/steps-hammer.L) for t in range(steps+1)], radius, n)


def band(role, r, depth, zb, n=12, bevel=.02):
    cyl(role, r, depth, (0, 0, zb-hammer.L), cb.UP, n, bevel)


# Grip and pommel per skin (heights in studs above the butt; the hands sit near 1.2 and 2.6).
# grip, pommel, grip paint, accent paint, pommel paint
HANDLES = {
    "rivet": ("ribs","oct","Grip","Steel","Frame"),
    "dogbone": ("bone","ball","Ivory","Ivory","Ivory"),
    "ladle": ("turned","ball","Inlay","Frame","Inlay"),
    "stopper": ("stripes","cap","Grip","Inlay","Frame"),
    "hotdog": ("tape","flare","Grip","Mustard","Frame"),
    "melon": ("stripes","ball","Ivory","Inlay","Inlay"),
    "sucker": ("tape","ball","Ivory","Enamel","Enamel"),
    "topiary": ("tape","flare","Frame","Inlay","Frame"),
    "floodlight": ("taper","cap","Frame","Core","Frame"),
    "piepress": ("turned","ball","Ivory","Inlay","Ivory"),
    "coil": ("coil","flare","Grip","Inlay","Frame"),
    "sundial": ("taper","spike","Frame","Core","Steel"),
    "sprout": ("tape","ball","Grip","Enamel","Enamel"),
    "sonar": ("ribs","cap","Grip","HeadGlow","Frame"),
    "binary": ("twin","oct","Grip","Enamel","Frame"),
    "kiln": ("turned","flare","Inlay","Frame","Frame"),
    "prism": ("taper","spike","Enamel","Inlay","Frame"),
    "tempest": ("tape","ball","Grip","Inlay","Frame"),
    "skipper": ("tape","cap","Grip","Ivory","Frame"),
    "victorylap": ("ribs","oct","Grip","Inlay","Frame"),
}


def handle(grip, pommel, paint, accent, cap):
    if grip == "ribs":
        band(paint,.22,2.2,1.55,12,.05)
        for i in range(5):
            band(accent,.265,.1,.6+i*.45)
    elif grip == "tape":
        band(paint,.2,2.3,1.55,12,.04)
        helix(accent,.2,.45,2.65,4.5,.05)
    elif grip == "twin":
        band(paint,.2,2.3,1.55,12,.04)
        helix(accent,.2,.45,2.65,3,.05)
        helix("Inlay",.2,.45,2.65,3,.05,pi)
    elif grip == "coil":
        band(paint,.18,2.3,1.55,12,.04)
        helix(accent,.215,.45,2.65,7,.06)
    elif grip == "stripes":
        for i in range(7):
            band(paint if i % 2 else accent,.225,.32,.5+i*.32,12,.015)
    elif grip == "taper":
        cyl(paint,.27,2.3,(0,0,1.55-hammer.L),cb.UP,8,.04,.18)
        band(accent,.29,.09,.48,8)
        band(accent,.21,.09,2.62,8)
    elif grip == "turned":
        lathe(paint,[(.35,.15),(.4,.25),(.55,.27),(.68,.2),(.8,.23),(1.2,.25),(2.0,.23),
                     (2.35,.2),(2.48,.26),(2.62,.26),(2.7,.17)])
        band(accent,.262,.06,2.2)
        band(accent,.262,.06,.95)
    elif grip == "bone":
        band(paint,.19,2.0,1.55,12,.04)
        for zb in (.55,2.55):
            for s in SIDES:
                ball(paint,(.17,.17,.17),(s*.11,0,zb-hammer.L),10,6)
    if pommel == "oct":
        cyl(cap,.34,.34,(0,0,.08-hammer.L),cb.UP,8,.07)
        band("HeadGlow",.33,.09,.32,16,0)
    elif pommel == "ball":
        ball(cap,(.3,.3,.28),(0,0,.12-hammer.L),12,7)
    elif pommel == "flare":
        cyl(cap,.36,.4,(0,0,.1-hammer.L),cb.UP,8,.05,.2)
        band("HeadGlow",.23,.07,.34,16,0)
    elif pommel == "cap":
        band(cap,.32,.16,.08,12,.05)
        band("HeadGlow",.3,.07,.2,16,0)
    elif pommel == "spike":
        cyl(cap,.08,.5,(0,0,.05-hammer.L),cb.UP,8,.02,.25)
        band("HeadGlow",.25,.07,.32,8,0)


def hotdog():
    # Two toasted rolls, a projecting frank and a real raised mustard wave.
    capsule("Enamel", (0,.045,.5), (.47,.41,.47), 1.27, 20)
    for s in SIDES:
        capsule("Inlay", (s*.49,0,.015), (.51,.48,.615), .86)
        capsule("Ivory", (s*.36,0,.065), (.43,.49,.59), .88)
        for i in range(5):
            ball("Ivory", (.054,.091,.047), (s*(.80+.088*(i%2)), -.72+i*.36, .484-.102*(i%2)), 8, 4, .4*(-1)**i)
    line = []
    for i in range(45):
        x = .275*sin(i*pi/5.5)
        line.append((x, -1.17+i*.055, .5+sqrt(.47**2-x**2)+.018))
    tube("Mustard", line, .08)
    for p in (line[0],line[-1]):
        ball("Mustard", (.081,)*3,p,8,4)
    for i in (-1,0,1):
        box("Frame", (.045,.04,.23), (i*.135,1.716-abs(i)*.02,.5), .018, .1)
    side("Steel", [(-1.18,-.37),(-.91,-.68),(.91,-.68),(1.18,-.37),(.85,-.48),(-.85,-.48)],1.37)
    for s in SIDES:
        box("Frame", (1.56,.25,.21),(0,s*.64,-.565),.065)
        box("FaceGlow" if s>0 else "HeadGlow", (1.59,.14,.107),(0,s*.64,-.58),.025)


def binary():
    # Twin offset crescents orbit the central bearing. Slightly divergent ends leave two windows.
    for s,role in ((1,"Ivory"),(-1,"Enamel")):
        moon = [(1.45,-.16),(1.34,.54),(.89,1.09),(.23,1.37),(-.19,1.30),
                (.43,.93),(.76,.55),(.87,.06),(.75,-.39),(.46,-.78),
                (.85,-.71),(1.22,-.48)]
        arc = [(s*y,s*z+.065) for y,z in moon]
        side("Frame",arc,.85,bevel=.06)
        for k in SIDES:
            side(role,arc,.21,k*.49,.045)
            side("Inlay",[(s*y,s*z+.065) for y,z in [(.38,1.19),(.88,.98),(1.24,.51),
                 (1.28,.26),(.81,.87)]],.054,k*.605,.013)
            cyl("Hardware",.105,.07,(k*.61,s*1.1,s*.015+.065),X,8,.017)
    ball("Steel",(.56,)*3,(0,0,.06),14,8)
    ring("Core",.705,.62,.11,(0,0,.06),X,24)
    for s in SIDES:
        ring("Inlay",.43,.32,.115,(s*.404,0,.06),X,14)
        cyl("Frame",.308,.12,(s*.51,0,.06),X,12,.035)
        cyl("Core",.18,.09,(s*.582,0,.06),X,10)
        ball("Ivory",(.112,)*3,(s*.08,s*.24,1.155*s+.06),8,4)
    cyl("Frame",.68,.38,(0,1.39,.14),cb.OCT,8,.055)
    cyl("Bumper",.605,.14,(0,1.605,.14),cb.OCT,8,.04)
    ring("FaceGlow",.507,.358,.09,(0,1.675,.14),Y,16)
    cyl("Hardware",.29,.11,(0,1.66,.14),cb.OCT,8,.035)
    ring("HeadGlow",.697,.57,.12,(0,1.401,.14),Y,16)
    side("Steel",[(-.51,-1.05),(.22,-1.26),(.93,-.73),(.78,-.52),(.06,-.88)],.59)


def rivet():
    cyl("Enamel",.61,2.16,(0,0,0),cb.OCT,8,.074)
    for s in SIDES:
        cyl("Hardware",1.03,.32,(0,s*1.04,0),cb.OCT,8,.05)
        cyl("Bumper",.965,.32,(0,s*1.32,0),cb.OCT,8,.058)
        cyl("Steel",.55,.12,(0,s*1.49,0),cb.OCT,8,.025)
        ring("FaceGlow" if s>0 else "HeadGlow",.47,.33,.09,(0,s*1.53,0),Y,16)
        cyl("Hardware",.24,.15,(0,s*1.51,0),cb.OCT,8,.035)
        ring("HeadGlow",.654,.53,.12,(0,s*.69,0),cb.OCT,8)
        for a in range(8):
            t = a*pi/4
            add("Frame",br.box((.106,.254,.054),center(.9*sin(t),s*1.32,.9*cos(t)),(0,t,0)))


def dogbone():
    capsule("Enamel",(0,0,0),(.49,.3,.45),1.02)
    for s in SIDES:
        for k in SIDES:
            ball("Ivory",(.62,.56,.595),(0,1.08*s,k*.42),16,10)
        cyl("Frame",.545,.21,(0,s*.53,0),Y,12,.035)
        cyl("FaceGlow" if s>0 else "HeadGlow",.552,.105,(0,s*.53,0))
    for s in SIDES:
        cyl("Hardware",.24,.09,(s*.46,0,0),X,12,.02)
        # Paw print
        ball("Bumper",(.03,.095,.082),(s*.502,0,-.065),8,4)
        for i in range(-1,2):
            ball("Bumper",(.03,.04,.048),(s*.506,i*.106,.106-.04*abs(i)),8,4)


def ladle():
    # Continuous concave bowl with its rolled rim facing the viewer.
    rows = [(-.53,.17),(-.45,.59),(-.28,.80),(.02,.94),(.26,1),(.33,.98),
            (.33,.89),(.10,.83),(-.12,.70),(-.26,.51),(-.30,.19)]
    add("Hardware",cb.loft([[(x,1.57*r*cos(i*pi/12),H+.11+1.135*r*sin(i*pi/12))
                              for i in range(24)] for x,r in rows]))
    cyl("Enamel",.635,.32,(-.491,0,.11),X,16,.05)
    cyl("Bumper",.52,.15,(-.706,0,.11),X,16,.04)
    for s in SIDES:
        box("Frame",(.64,.32,.54),(-.19,s*1.31,.11),.086)
        box("FaceGlow" if s>0 else "HeadGlow",(.695,.19,.36),(-.19,s*1.4,.11))
    # Soup sits just inside the rolled lip. The cream swirl hides the shaft tip.
    ball("Inlay",(.255,1.343,.973),(-.02,0,.11),24,12)
    tube("Ivory",[(.238-.002*i, (.12+i*.019)*cos(i*.285),
                   .11+(.098+i*.013)*sin(i*.285)) for i in range(35)],.048,7)
    for y,z in [(.32,.62),(-.785,.038),(.754,-.264)]:
        box("Ivory",(.18,.21,.17),(.158,y,z),.033,y)


def stopper():
    cyl("Enamel",.335,1.95,(0,-.59,0),Y,12,.04)
    cyl("Hardware",.4,.23,(0,-1.47,0),cb.OCT,8,.04)
    cyl("Frame",.51,.6,(0,.16,0),cb.OCT,8,.047)
    cyl("HeadGlow",.52,.14,(0,.22,0),cb.OCT,8)
    profile = [(.37,.46),(.48,.63),(.72,.78),(1.19,.928),(1.27,1.06),
               (1.5,1.06),(1.54,1.01),(1.54,.83),(1.28,.79),(.9,.61),(.76,.28)]
    add("Inlay",cb.loft([[(r*cos(i*pi/12),y,H+r*sin(i*pi/12)) for i in range(24)] for y,r in profile]))
    ring("Bumper",1.066,.826,.123,(0,1.52,0),Y,24)
    ring("FaceGlow",.813,.72,.125,(0,1.16,0),Y,20)
    ring("Frame",.764,.645,.086,(0,.65,0))
    cyl("Bumper",.413,.115,(0,-1.57,0),Y,12,.02)


def melon():
    def slice_layer(role,r,w):
        points = [(r*cos(pi*i/18),.96-r*1.165*sin(pi*i/18)) for i in range(19)]
        side(role,points,w,bevel=.038)
    slice_layer("Frame",1.61,.91)
    slice_layer("Inlay",1.556,.975)
    slice_layer("Ivory",1.37,1.008)
    slice_layer("Enamel",1.294,1.06)
    for s in SIDES:
        for y,z in [(-.8,.59),(-.31,.65),(.28,.63),(.81,.58),(-.49,.13),(.48,.12),(0,-.16)]:
            ball("Bumper",(.044,.073,.132),(s*.529,y,z),8,5,-y*.9)
        for k in SIDES:
            side("FaceGlow" if s>0 else "HeadGlow",[(s*1.46,.725),(s*1.39,.39),
                (s*1.295,.188),(s*1.354,.49)],.045,k*.49,.01)
    cyl("Frame",.45,.25,(0,0,-.87),cb.UP,8,.05)


def sucker():
    for s in SIDES:
        cyl("Enamel",1.19,.465,(s*.226,0,.17),X,24,.11)
        line=[]
        for i in range(74):
            t=i*pi/16
            r=.085+.068*t
            line.append((s*.471,r*cos(t),.17+r*sin(t)))
        tube("Ivory",line,.093,6)
        for p in (line[0],line[-1]):
            ball("Ivory",(.097,)*3,p,8,4)
    ring("Steel",1.214,1.125,.17,(0,0,.17),X,28)
    ring("FaceGlow",1.232,1.17,.10,(0,0,.17),X,28,25,155)
    ring("HeadGlow",1.232,1.17,.10,(0,0,.17),X,28,205,335)
    side("Hardware",[(-.61,-.945),(-.32,-1.12),(.32,-1.12),(.61,-.945),(.3,-.785),(-.3,-.785)],.73)


def topiary():
    side("Enamel",[(-.26,-.76),(-.41,-.235),(-1.25,.045),(-1.14,.34),(-.37,.14),(-.18,.78),
                   (.19,.78),(.28,-.14),(1.28,.29),(1.29,-.07),(.34,-.55),(.23,-.76)],.55)
    for y,z,w,d in [(-1,.54,1.14,1.36),(-.04,1.045,1.29,1.57),(1.076,.3,1.19,1.48)]:
        box("Bumper",(d-.07,w-.05,.18),(0,y,z-.196),.066)
        box("Inlay",(d,w,.535),(0,y,z+.064),.115)
        for s in SIDES:
            for i in (-1,1):
                box("Ivory",(.045,.123,.124),(s*d*.5,y+i*.20,z+.065),.01,pi/4)
        if y:
            box("FaceGlow" if y>0 else "HeadGlow",(d-.18,w+.014,.095),(0,y,z-.13),.025)
    for s in SIDES:
        cyl("Steel",.213,.08,(s*.28,0,-.27),X,8,.018)
        cyl("Hardware",.115,.11,(s*.3,0,-.27),X,8)


def floodlight():
    cyl("Enamel",.865,1.29,(0,.38,0),cb.OCT,8,.05,.462)
    cyl("Bumper",.487,1.22,(0,-.942,0),cb.OCT,8,.055)
    for i in range(4):
        cyl("Hardware",.64-i*.036,.117,(0,-.282-i*.22,0),cb.OCT,8,.02)
    cyl("HeadGlow",.509,.167,(0,-1.27,0),cb.OCT,8)
    cyl("Frame",1.049,.36,(0,1.067,0),cb.OCT,8,.047)
    ring("FaceGlow",1.021,.8,.175,(0,1.215,0),cb.OCT,8)
    ring("Hardware",1.034,.828,.119,(0,1.34,0),cb.OCT,8)
    ball("Ivory",(.78,.255,.78),(0,1.21,0),16,10)
    ring("Core",.49,.38,.092,(0,1.411,0))
    side("Enamel",[(.33,.65),(.815,1.095),(1.76,1.095),(1.47,.855),(.93,.787)],.91)
    for s in SIDES:
        cyl("Frame",.222,.23,(s*.669,.5,0),X,10,.028)
        cyl("Inlay",.14,.18,(s*.755,.5,0),X,10,.02)


def piepress():
    # A baked lattice with a missing slice and a fluted foil cup.
    start_counts = {role:len(meshes) for role,meshes in parts.items()}
    rows = []
    for z,r in [(-.62,1.065),(-.53,1.155),(.32,1.47),(.43,1.49)]:
        row = [(0,0,H+z)]
        for i in range(35):
            a = radians(-130+310*i/34)
            rr = r-(i%2)*.082
            row.append((.704*rr*cos(a),rr*sin(a),H+z))
        rows.append(row)
    add("Hardware",cb.loft(rows))
    def wedge(role,r,h,z):
        m = br.band(r,.12,h,(0,0,0),Z,32,radians(-130),pi)
        add(role,br._xf(m,center(0,0,z),Z,(.704,1,1)))
    wedge("Inlay",1.38,.32,.49)
    wedge("Enamel",1.49,.225,.578)
    wedge("Inlay",1.253,.175,.628)
    for i in range(17):
        t=radians(-128+306*i/16)
        ball("Enamel",(.12,.163,.157),(.951*cos(t),1.352*sin(t),.697),8,4)
    for k in SIDES:
        for i in range(-2,3):
            y = i*.342
            half = .85-.098*abs(i)
            start = None
            for j in range(82):
                x = (2*j/80-1)*half
                v = y+x*k*.84
                inside = x*x/.78+v*v/1.41<1 and (v>.056 or v<1.76*x-.061)
                if inside and j<=80:
                    if start is None:
                        start = x
                elif start is not None:
                    if x-start>.12:
                        u = (x+start)/2
                        add("Ivory",br.box(((x-start)*1.30,.115,.099),
                            center(u,y+u*k*.84,.737+.022*k),(0,0,k*.699),.018,1))
                    start = None
    for s in SIDES:
        box("Frame",(.96,.235,.32),(0,s*1.287,-.21))
        box("FaceGlow" if s>0 else "HeadGlow",(.978,.144,.16),(0,s*1.356,-.21))
    # Tip the whole pan so the crimped edge and lattice read from the side.
    tip = Matrix.Translation((0,0,H)) @ Matrix.Rotation(.35,4,'X') @ Matrix.Translation((0,0,-H))
    for role,meshes in parts.items():
        for mesh in meshes[start_counts.get(role,0):]:
            mesh.transform(tip)


def coil():
    bolt = [(-1.22,.36),(.34,1.34),(.055,.443),(1.21,.04),
            (1.26,-.64),(-.52,-.07),(-.24,.496),(-1.19,-.29)]
    side("Enamel",bolt,.9,bevel=.055)
    for k in SIDES:
        side("Inlay",[(y*.87,z*.81) for y,z in bolt],.085,k*.477,.018)
        side("Core",[(-.91,.228),(.065,1.01),(-.154,.326),(.97,-.18),
                    (-.346,.172),(-.194,.594)],.05,k*.528,.008)
    side("Frame",[(-1.25,-.32),(-.98,-.78),(.5,-.97),(1.28,-.65),
                  (.85,-.48),(.24,-.65),(-.72,-.528),(-.97,-.18)],.46)
    for s in SIDES:
        y,z = s*1.22,-s*.27
        cyl("Frame",.794,.52,(0,y,z),cb.OCT,8,.079)
        cyl("FaceGlow" if s>0 else "HeadGlow",.81,.147,(0,y,z),cb.OCT,8)
        cyl("Hardware",.72,.172,(0,1.522*s,z),cb.OCT,8,.037)
        cyl("Bumper",.471,.13,(0,1.598*s,z),cb.OCT,8,.035)
        cyl("Core",.246,.107,(0,1.618*s,z),cb.OCT,8)


def sundial():
    ring("Enamel",1.285,.897,.542,(0,-.101,.106),X,32)
    for s in SIDES:
        ring("Hardware",1.27,1.159,.07,(s*.284,-.101,.106),X,28)
        ring("Core",.953,.877,.068,(s*.285,-.101,.106),X,28)
        for i in range(12):
            a=i*pi/6
            box("Ivory",(.058,.083,.188 if i%3==0 else .115),
                (s*.286,-.101-1.055*sin(a),.106+1.055*cos(a)),.012,a)
    side("Ivory",[(-1.12,.72),(-.07,.22),(.41,.773),(.16,.088),(-.095,-.073)],.15)
    side("Frame",[(-.92,-.725),(-.10,.226),(.923,-.766),(.568,-.745),
                  (-.1,-.158),(-.62,-.745)],.21)
    cyl("Steel",.31,.662,(0,-.1,.105),X,12,.033)
    for s in SIDES:
        cyl("Inlay",.215,.065,(s*.34,-.1,.105),X,12)
    cyl("Bumper",.755,.452,(0,1.331,0),cb.OCT,8,.05)
    cyl("FaceGlow",.778,.132,(0,1.362,0),cb.OCT,8)
    cyl("Hardware",.495,.139,(0,1.549,0),cb.OCT,8,.035)


def sprout():
    # Five swept petals around a pollen hub and one folded leaf behind.
    leaf=[(-.14,-.42),(-.9,.1),(-1.62,.82),(-1.56,-.01),(-1.13,-.62),(-.47,-.73)]
    side("Steel",leaf,.44)
    for k in SIDES:
        side("Inlay",[(-.28,-.55),(-1.17,-.25),(-1.52,.59),(-1.018,.005)],.126,k*.267)
    for i in range(5):
        t = i*2*pi/5+.07
        def petal(r):
            return [(.27+r*(y*cos(t)-z*sin(t)),.02+r*(z*cos(t)+y*sin(t))) for y,z in
                    [(-.22,.32),(-.439,.852),(-.284,1.233),(.135,1.369),(.412,1.01),(.266,.336)]]
        side("Ivory",petal(1),.66,bevel=.072)
        for k in SIDES:
            side("Enamel",petal(.776),.086,k*.356,.021)
    cyl("Frame",.65,1.043,(0,.27,.02),X,16,.05)
    for s in SIDES:
        ring("FaceGlow",.55,.401,.10,(s*.533,.27,.02),X,16)
        ball("Inlay",(.196,.381,.381),(s*.527,.27,.02),12,6)


def sonar():
    for i in (-1,0,1):
        p = [(-1.57,.21),(-1.19,.61),(-.22,.894),(1.115,1.273),(1.647,1.09),
             (1.42,.881),(-.18,.49),(-.99,.145)]
        if not i:
            cyl("Hardware",.34,2.38,(0,.2,0),cb.OCT,8,.05)
            cyl("Enamel",.422,.74,(0,.25,0),cb.OCT,8,.03)
            cyl("FaceGlow",.365,.178,(0,1.131,0),cb.OCT,8)
            continue
        side("Enamel",[(y,z*i) for y,z in p],.92)
        side("Bumper",[(y,z*i) for y,z in [(1.01,1.293),(1.362,1.28),(1.724,1.077),
             (1.526,.819),(.891,.746)]],1.059)
        for s in SIDES:
            side("Inlay",[(y,z*i) for y,z in [(-1.24,.35),(.99,1.139),(.99,.951),(-.72,.37)]],
                 .077,s*.497,.021)
            box("FaceGlow",(.075,.131,.31),(s*.536,1.315,i*1.027),.024,.32*i)
    cyl("Frame",.716,.64,(0,-1.102,0),cb.OCT,8,.053)
    cyl("HeadGlow",.73,.156,(0,-1.285,0),cb.OCT,8)
    cyl("Hardware",.503,.24,(0,-1.47,0),cb.OCT,8,.043)


def kiln():
    cyl("Frame",.947,1.671,(0,.026,0),cb.OCT,8,.082)
    cyl("Core",.957,.976,(0,.098,0),cb.OCT,8)
    for i in range(4):
        cyl("Enamel",1.02,.154,(0,-.457+i*.36,0),cb.OCT,8,.028)
    for i in range(3):
        y = -1.328+i*.62
        z = 1.278-i*.133
        p = [(y-.3,z),(y+.181,z),(y+.555,.351),(y+.066,.233)]
        side("Ivory",p,.82,bevel=.051)
        box("Frame",(.927,.525,.112),(0,y-.044,z-.008))
        box("Core",(.664,.294,.074),(0,y-.044,z+.044),.023)
        for s in SIDES:
            side("Inlay",[(y-.17,z-.11),(y+.044,z-.11),(y+.175,z-.456)],.067,s*.415,.011)
    for s in SIDES:
        cyl("Hardware",.756,.206,(0,s*.793,0),cb.OCT,8,.032)
    cyl("Bumper",.635,.579,(0,-1.085,0),cb.OCT,8,.071)
    cyl("HeadGlow",.652,.131,(0,-1.235,0),cb.OCT,8)
    cyl("Inlay",.609,.54,(0,1.046,0),cb.OCT,8,.054)
    cyl("Bumper",1.034,.36,(0,1.41,0),cb.OCT,8,.047)
    ring("FaceGlow",1.06,.913,.141,(0,1.421,0),cb.OCT,8)
    ring("Enamel",.736,.434,.14,(0,1.581,0),cb.OCT,8)
    cyl("Core",.387,.092,(0,1.609,0),cb.OCT,8)


def prism():
    for s in SIDES:
        # Tall hollow kite with stepped swept-back fins.
        outer=[(-1.558,.854),(-.338,1.34),(1.579,.17),(1.222,.052),(-.21,.77),
               (-.69,.365),(-1.161,.22),(-.93,.646)]
        side("Enamel",[(y,s*z) for y,z in outer],.53)
        for k in SIDES:
            side("Ivory",[(y,s*z) for y,z in [(-1.572,.851),(-.338,1.337),(.976,.523),
                 (-.288,.97)]],.129,k*.304,.022)
            side("Inlay",[(y,s*z) for y,z in [(-.946,.944),(-.208,.835),(-.67,.438),(-1.12,.34)]],
                 .176,k*.31,.018)
        side("Hardware",[(y,s*z) for y,z in [(-.118,.881),(1.19,.113),(1.44,.34),(.072,1.005)]],
             .668)
        for k in SIDES:
            side("Core",[(y,s*z) for y,z in [(.091,.881),(1.208,.244),(1.066,.209),(.188,.664)]],.075,k*.367,.009)
    side("Frame",[(-1.545,0),(-.576,.551),(-.474,.419),(-.783,0),(-.474,-.419),(-.576,-.551)],.412)
    side("Inlay",[(-.52,0),(-.109,.486),(.392,0),(-.109,-.486)],.644)
    for k in SIDES:
        box("Core",(.129,.256,.256),(k*.325,-.081,0),.025,pi/4)
    cyl("Frame",.664,.32,(0,1.367,0),cb.OCT,8,.045)
    cyl("FaceGlow",.678,.116,(0,1.436,0),cb.OCT,8)
    cyl("Ivory",.528,.215,(0,1.598,0),cb.OCT,8,.065)


def tempest():
    for y,z,r in [(-.915,.317,.705),(-.214,.586,.796),(.596,.489,.655),(1.143,.223,.532)]:
        ball("Ivory",(r*1.095,r,r),(0,y,z),16,9)
    capsule("Enamel",(0,.013,-.085),(.79,.668,.537),.878,14)
    side("Frame",[(-1.329,-.205),(-.893,-.475),(.937,-.475),(1.492,-.145),(1.305,-.619),
                  (.123,-.842),(-1.156,-.689)],1.28,bevel=.063)
    bolt=[(-.084,.743),(-.79,-.184),(-.18,-.099),(-.524,-1.236),(.754,.134),(.124,.05),(.562,.743)]
    for s in SIDES:
        side("Frame",bolt,.20,s*.828)
        side("Inlay",[(y*.879,z*.879) for y,z in bolt],.097,s*.951,.025)
        side("Core",[(y*.62,z*.62) for y,z in bolt],.065,s*.996,.019)
        for i in SIDES:
            box("FaceGlow" if i>0 else "HeadGlow",(.162,.343,.126),(s*.635,i*1.064,-.518),.032,i*.163)
    cyl("Hardware",.371,.158,(0,1.49,-.113),cb.OCT,8,.031)
    cyl("FaceGlow",.289,.178,(0,1.518,-.113),cb.OCT,8)
    # Two swept lightning outriggers frame the cloud below its belly.
    for s in SIDES:
        fork = [(1.08,-.34),(.732,-.975),(1.037,-.905),(.897,-1.409),
                (1.521,-.662),(1.216,-.714),(1.463,-.348)]
        side("Frame",[(s*y,z) for y,z in fork],.45,bevel=.023)
        for k in SIDES:
            side("Inlay",[(s*(1.11+(y-1.11)*.81),-.819+(z+.819)*.82) for y,z in fork],.074,k*.23,.012)


def skipper():
    # Nose forward, tail up, foreflippers hugging the rink drum.
    ball("Enamel",(.794,1.17,.665),(0,-.047,.075),18,10)
    ball("Ivory",(.814,.83,.817),(0,.657,.454),20,12)
    for s in SIDES:
        ball("Inlay",(.237,.684,.264),(s*.759,-.034,-.17),12,7,.377)
        ball("Enamel",(.251,.576,.23),(s*.164,-1.227,.509),12,6,-.81)
        ball("Bumper",(.111,.123,.146),(s*.514,1.214,.596),12,7)
        ball("Ivory",(.045,)*3,(s*.577,1.291,.654),8,4)
        ball("Inlay",(.169,.173,.10),(s*.577,1.118,.339),10,5)
        ball("Ivory",(.244,.189,.179),(s*.194,1.413,.324),12,6)
        for i in (-1,1):
            tube("Frame",[(s*.306,1.54,.316),(s*.73,1.582,.33+i*.115)],.026,6)
    ball("Bumper",(.153,.145,.114),(0,1.545,.46),10,6)
    cyl("Frame",.571,.152,(0,.647,1.105),Z,12,.029)
    ball("Inlay",(.634,.62,.293),(0,.648,1.121),14,6)
    ball("Hardware",(.601,.44,.062),(0,1.128,1.077),12,4)
    box("Core",(.195,.113,.168),(0,1.242,1.241),.034)
    cyl("Steel",.789,.398,(0,0,-.569),cb.UP,8,.047)
    cyl("HeadGlow",.796,.126,(0,0,-.62),cb.UP,8)
    cyl("Bumper",.409,.44,(0,.922,-.475),cb.OCT,8,.038)
    cyl("FaceGlow",.416,.153,(0,1.033,-.475),cb.OCT,8)


def victorylap():
    cyl("Frame",.65,.412,(0,0,-.677),cb.UP,8,.046,.423)
    cyl("HeadGlow",.627,.116,(0,0,-.79),cb.UP,8)
    cyl("Inlay",.494,.595,(0,0,-.283),cb.UP,8,.056,.856)
    ring("Hardware",.898,.625,.134,(0,0,0),Z,16)
    for s in SIDES:
        profile=[(.686,-.376),(1.371,-.174),(1.66,.551),(1.536,.792),(.753,.628),
                 (.738,.403),(1.349,.539),(1.169,.028),(.625,-.149)]
        side("Enamel",[(y*s,z) for y,z in profile],.416)
        for k in SIDES:
            side("Inlay",[(s*y,z) for y,z in [(1.246,-.094),(1.543,.633),(1.439,.603),(1.169,-.051)]],.055,k*.224,.011)
        for i in range(3):
            y,z=.318+i*.199,.058+i*.293
            side("Ivory",[(s*(y+a),z+b) for a,b in [(-.119,0),(.26,.205),(.319,.619),(-.087,.302)]],.718-i*.097)
        box("FaceGlow" if s>0 else "HeadGlow",(.456,.124,.234),(0,s*1.49,.343),.024,-s*.38)
    ring("Inlay",.592,.476,.299,(0,0,.708),X,24)
    ring("Core",.459,.393,.188,(0,0,.708),X,24)
    star = [((.375 if i%2==0 else .196)*sin(i*pi/5),.708+(.375 if i%2==0 else .196)*cos(i*pi/5)) for i in range(10)]
    side("Inlay",star,.466)
    for s in SIDES:
        side("Core",[(y*.634,.26+z*.634) for y,z in star],.088,s*.248,.013)
        box("Frame",(.065,.397,.397),(s*.656,0,-.064),.025,pi/4)
        box("Inlay",(.075,.262,.262),(s*.693,0,-.064),.018,pi/4)


# id, display name, rarity, painted shell, secondary paint
CAT = {
    "rivet": ("Rivet Roller","Common","576675","A2ACBB"),
    "dogbone": ("Fetch","Common","DFD3BC","957C65"),
    "ladle": ("Soup Service","Common","6A798A","EBC967"),
    "stopper": ("Drain Crew","Common","B68B61","883665"),
    "hotdog": ("Stadium Frank","Rare","B63F23","EB9A42"),
    "melon": ("Rind Rebound","Rare","EE5471","459961"),
    "sucker": ("Sugar Spin","Rare","F17AC1","EBB5DA"),
    "topiary": ("Park Patrol","Rare","895033","46B47B"),
    "floodlight": ("Night Shift","Rare","F4AA32","FFC351"),
    "piepress": ("Crust Crusher","Epic","D4752F","823153"),
    "coil": ("Coil Skip","Epic","4431A3","AC99FF"),
    "sundial": ("Overtime","Epic","25405B","8CD2E5"),
    "sprout": ("Full Bloom","Epic","D44491","EBA4CF"),
    "sonar": ("Echo Array","Epic","126C7D","6FF7CA"),
    "binary": ("Split Orbit","Legendary","392963","C490FF"),
    "kiln": ("Kiln Crown","Legendary","9A4926","E89A57"),
    "prism": ("Sky Fold","Legendary","545BBA","63EAFD"),
    "tempest": ("Cloud Nine","Legendary","6688B7","FFBF29"),
    "skipper": ("Rink Captain","Exclusive","81CACA","F782AB"),
    "victorylap": ("Victory Lap","Exclusive","352972","F6B946"),
}


def build(key):
    title, _, paint, trim = CAT[key]
    mats, std, proxy = hammer.build("blue")
    mats["shell"] = br.mat("BR_PaintedMetal_Skin",paint,.18,.39,coat=.35)
    mats["inlay"] = br.mat("BR_PaintedMetal_Trim",trim,.13,.41,coat=.27)
    mats["mustard"] = br.mat("BR_PaintedMetal_Mustard","FFCA08",.03,.46)
    bpy.context.preferences.filepaths.save_version = 0
    ref = br.stats(std), cb.bounds(std[5:]), cb.bounds([std[5]])
    c = std[0].users_collection[0]
    c.name = title
    parts.clear()
    # Only the steel core is shared. Each skin builds its own grip and pommel
    # (handle), and there are no shared collars or neck block: in first person
    # they covered most of what little of the head is on screen.
    result = std[:1]
    for ob in result:
        ob.name = ob.data.name = ob.name.replace("BR_Hammer_",P)
    for ob in std[1:]+[proxy]:
        bpy.data.objects.remove(ob,do_unlink=True)
    # A slim mounting shoe is the part that drives grip position. Its lower
    # edge matches HeadShell exactly. Other painted masses may overhang the shoe.
    lip = H-ref[2][2][0]
    cyl("HeadShell",.235,.24,(0,0,-lip+.12),cb.UP,8,.04)
    # Paired locating pins on the inner liner keep the ribbon centred on the head.
    for s in SIDES:
        x = -.32 if key=="ladle" else 0
        z = {"hotdog":lip-.12,"binary":s*(lip-.12),"coil":-.42 if s>0 else .24,
             "sundial":-.51,"prism":.43,"victorylap":-.24}.get(key,0)
        box("HeadShell",(.17,.12,.24),(x,.05+s*.79,z),.03)
    handle(*HANDLES[key])
    globals()[key]()
    for role, meshes in parts.items():
        ob = br.finish(br.merge(*meshes),P+role,mats[ROLES[role]],c,weld=False,sharp_deg=38)
        result.append(ob)
    bpy.context.view_layer.update()
    count = br.stats(result)
    head = [v.co for o in result[1:] for v in o.data.vertices if v.co.z>1]
    dims = [(min(v[i] for v in head),max(v[i] for v in head)) for i in range(3)]
    for ob in result:
        m = ob.data
        assert ob.matrix_world == cb.IDENTITY and len(m.materials)==1 and br.stats([ob])<10000
        assert not m.validate() and min(t.area for t in m.loop_triangles)>1e-9,ob.name
        bm = bmesh.new()
        bm.from_mesh(m)
        assert all(e.is_manifold and e.is_contiguous for e in bm.edges),ob.name
        assert all(v.is_manifold for v in bm.verts) and bm.calc_volume(signed=True)>0,ob.name
        bm.free()
    assert abs(cb.bounds([bpy.data.objects[P+"HeadShell"]])[2][0]-ref[2][2][0])<1e-5
    assert sum(cb.bounds([bpy.data.objects[P+"FaceGlow"]])[1]) > sum(cb.bounds([bpy.data.objects[P+"HeadShell"]])[1])
    for i,(a,b) in enumerate(zip(dims,ref[1])):
        origin = H if i==2 else 0
        assert all(abs(x-origin)<=1.15*abs(y-origin) for x,y in zip(a,b)),(i,a,b)
    assert count<=min(5000,1.5*ref[0]) and len(result)<=14
    # Match Core Breaker's probe of the idle ViewModel at 70 degrees vertical FOV.
    butt = Vector((-2.4, 2.09, -1.76))
    axis = (Vector((3.6, 2, .35)) - butt).normalized()
    across = (Vector((1, 0, 0)) - axis * axis.x).normalized()
    basis = Matrix((across, axis.cross(across), axis)).transposed().to_4x4()
    pose = Matrix.Translation(butt - axis * cb.bounds(result)[2][0]) @ basis
    left = min(.5 + p.x/(2*p.y*tan(radians(35))*16/9) for p in (pose @ v for v in head))
    assert left > .5
    print("AUDIT", json.dumps(dict(id=key, tris=count, dims=dims, standard=ref, left=left,
          parts={o.name[len(P):]:br.stats([o]) for o in result})), flush=True)
    return result


def camera(objects,key,size):
    loc = (6.4,3,7.6) if key=="hotdog" else (7.6,2.9,3.7)
    if key in ("stopper","floodlight","rivet","skipper"):
        loc = (6.7,5.5,4.3)
    if key=="piepress":
        loc = (-5,-5,8)
    if key=="skipper":
        loc = (4.7,7.25,4.35)
    cam = br.camera(loc,(0,0,1.4),38,"Hero")
    cam.rotation_euler.rotate_axis("Z",radians(38))
    bpy.context.view_layer.update()
    mat = cam.matrix_world.inverted()
    pts = [mat @ v.co for o in objects for v in o.data.vertices]
    (l,r),(b,t) = [(min(a),max(a)) for a in [[v[k]/-v.z for v in pts] for k in (0,1)]]
    span = max(r-l,(t-b)*size[0]/size[1])/.875
    cam.data.lens = cam.data.sensor_width/span
    cam.data.shift_x,cam.data.shift_y = (r+l)/(2*span),(t+b)/(2*span)
    return cam


def hero(objects,key,draft,render):
    cb.lighting()
    cb.bloom()
    size = (1600,1280) if key in ("binary","hotdog") else (1100,880)
    cam = camera(objects,key,size)
    sc = cb.setup_render(cam,size,7 if size[0]==1600 else 5,draft)
    sc.cycles.max_bounces = 2
    cb.FBX = ROOT / ("exports/hammer/BR_Hammer_"+key+".fbx")
    cb.BLEND = ROOT / ("blender/hammer_"+key+".blend")
    if not draft:
        # Core Breaker's exporter sets its own render path just before saving.
        def set_path(_):
            sc.render.filepath = "//../renders/hammers/" + key + ".png"
        bpy.app.handlers.save_pre.append(set_path)
        try:
            reference = cb.export(objects)
        finally:
            bpy.app.handlers.save_pre.remove(set_path)
    if render:
        cb.backdrop(cam)
        sc.render.filepath = str(OUT / (key+".png"))
        bpy.ops.render.render(write_still=True)
    if not draft:
        cb.roundtrip(*reference)


if __name__=="__main__":
    args = sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
    unknown = set(args) - CAT.keys() - {"check","asset","draft"}
    if unknown:
        raise ValueError("Unknown skin or mode: " + ", ".join(sorted(unknown)))
    OUT.mkdir(parents=True,exist_ok=True)
    for key in [k for k in args if k in CAT] or CAT:
        objects = build(key)
        if "check" not in args:
            hero(objects,key,"draft" in args,"asset" not in args)
