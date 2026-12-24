"""Extra faces for the fourth set, and the classic "bacon" player. python paint4.py OUT_DIR [BACON_DIR AVATAR_DIR]
BACON_DIR is what the roblox-thumbnails skill's get_avatar.py writes for `bacon`; its clothes become our strips, its hair joins AVATAR_DIR (not committed)."""
import sys, json; from paint3 import *; import numpy as np

def faces4():
    f = Face(41); f.eye(33, 40, 14.5, (.80, .62), .27, w=3); f.eye(67, 40, 14.5, (-.80, .62), .27, w=3); f.stroke([(16, 24), (27, 13), (41, 13)], 3.8); f.stroke([(59, 13), (73, 13), (84, 24)], 3.8)                     # staring at the end of his own nose
    f.stroke([(35, 74), (41, 70), (46, 75), (51, 70), (56, 75), (60, 70), (66, 74)], 3.6, taper=.7); f.stroke([(23, 66), (19, 73), (24, 80)], 2.6); f.stroke([(77, 66), (81, 73), (76, 80)], 2.6); f.save("cross")
    f = Face(42)                                                                                # squashed flat
    for s in (-1, 1): f.stroke([(50+s*31, 28), (50+s*12, 37), (50+s*31, 47)], 4.8, taper=.75)
    mouth(f, [(27, 82), (34, 65), (50, 59), (66, 65), (73, 82), (61, 79), (50, 76), (39, 79)], teeth=[(15, 50), (85, 50), (85, 66), (15, 66)]); f.save("ouch")
    f = Face(43); f.fill([(23, 42), (34, 40), (45, 42), (43, 49), (34, 51), (25, 49)], WHITE); f.fill([(55, 42), (66, 40), (77, 42), (75, 49), (66, 51), (57, 49)], WHITE); f.blob((37, 45.4), 4.2, 5, INK, 0); f.blob((63, 45.4), 4.2, 5, INK, 0)      # not impressed
    f.stroke([(21, 41), (34, 39.5), (47, 41.5)], 5.2, taper=.8); f.stroke([(53, 41.5), (66, 39.5), (79, 41)], 5.2, taper=.8); f.stroke([(21, 30), (34, 28), (46, 32)], 3.8); f.stroke([(54, 25), (66, 19), (79, 23)], 3.8); f.stroke([(37, 70), (50, 71), (62, 68), (70, 62)], 4.0, taper=.7); f.save("nope")
    f = Face(44); f.eye(33, 40, 13.5, (1, -.05), .54, w=4.6); f.eye(67, 40, 13.5, (1, -.05), .54, w=4.6); f.stroke([(18, 22), (28, 15), (41, 17)], 3.6); f.stroke([(59, 17), (72, 15), (82, 22)], 3.6)                      # he heard something
    mouth(f, [(36, 68), (50, 65), (64, 68), (64, 77), (50, 80), (36, 77)], inside=WHITE); f.stroke([(37, 72.5), (63, 72.5)], 2.2, taper=.9); [f.stroke([(x, 67), (x, 78)], 2.0, taper=.9) for x in (43.5, 50, 56.5)]; f.save("gulp")
    f = Face(45); f.eye(34, 36, 12.5, (0, -.95), .30, w=3); f.eye(66, 36, 12.5, (0, -.95), .30, w=3); mouth(f, [(37, 66), (50, 60), (63, 66), (65, 79), (50, 87), (35, 79)], tongue=(50, 88, 12, 8)); f.save("whoa")
    f = Face(46); [f.stroke([(50+s*28, 26), (50+s*18, 21), (50+s*8, 20)], 3.6) for s in (-1, 1)]; f.eye(33, 42, 11, (0, .55), .36, w=2.8); f.eye(67, 42, 11, (0, .55), .36, w=2.8); f.stroke([(35, 76), (42, 69), (50, 67), (58, 69), (65, 76)], 4.0, taper=.7)
    f.fill([(27, 55), (31, 66), (27, 72), (22, 66)], TEAR); f.stroke([(27, 55), (31, 66), (27, 72), (22, 66)], 2.0, closed=True); f.save("sad")
    f = Face(47)                                                                                # a wide, pleased grin
    for s in (-1, 1): f.dot(50+s*17, 38, 5.4, 9); f.stroke([(50+s*8, 27), (50+s*18, 21), (50+s*29, 23)], 4.0)
    P = [(23, 55), (50, 60), (77, 55), (70, 73), (50, 81), (30, 73)]; mouth(f, P, inside=WHITE, w=3.4); f.stroke([(27, 65), (50, 70), (73, 65)], 2.0, taper=.9); [f.stroke([(x, 58), (x, 79)], 1.9, taper=.9) for x in (38, 50, 62)]; f.save("grin")
    f = Face(48)                                                                                # white eyes and teeth, for a face in the dark
    f.fill([(16, 26), (31, 33), (46, 45), (40, 52), (28, 50), (19, 40)], WHITE); f.fill([(84, 26), (69, 33), (54, 45), (60, 52), (72, 50), (81, 40)], WHITE); P = [(18, 60), (34, 67), (50, 69), (66, 67), (82, 60), (74, 79), (50, 87), (26, 79)]; f.fill(P, WHITE)
    for x, a, b in ((34, 66, 84), (50, 68, 88), (66, 66, 84)): f.stroke([(x, a), (x, b)], 2.0, col=(24, 12, 34, 255), taper=1)
    f.stroke([(21, 69), (50, 78), (79, 69)], 2.0, col=(24, 12, 34, 255), taper=1); f.save("dark")

def bacon(src, av):
    """The classic 585 x 559 clothing template (get_avatar writes it 4x) cut into F B R L U D strips."""
    T = Image.open(os.path.join(src, "top.png")).convert("RGBA"); L = Image.open(os.path.join(src, "legs.png")).convert("RGBA"); cut = lambda im, x, y, w, h, z: im.crop((x*4+4, y*4+4, (x+w)*4-4, (y+h)*4-4)).resize(z, Image.LANCZOS)
    B = dict(torso=[(231, 74, 128, 128), (427, 74, 128, 128), (165, 74, 64, 128), (361, 74, 64, 128), (231, 8, 128, 64), (231, 204, 128, 64)], arm=[(217, 355, 64, 128), (85, 355, 64, 128), (151, 355, 64, 128), (19, 355, 64, 128), (217, 289, 64, 64), (217, 485, 64, 64)]); B["leg"] = B["arm"]
    for k, im in (("torso", T), ("arm", T), ("leg", L)):
        p = Part(k); p.f = [cut(im, *b, f.size) for b, f in zip(B[k], p.f)]; p.save("bacon")
    d = np.load(os.path.join(src, "acc_63690008.npz")); f = d["f"].ravel().tolist(); json.dump(dict(scale=[1, 1, 1], offset=[0, 0, 0], cf=[0, .6, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1], v=d["v"].tolist(), u=d["uv"].tolist(), i=[k for a in f for k in (a, a)]), open(os.path.join(av, "63690008.json"), "w")); Image.open(os.path.join(src, "acc_63690008.png")).save(os.path.join(av, "63690008.png"))

if __name__ == "__main__":
    faces4()
    if len(sys.argv) > 3: bacon(*sys.argv[2:4])
