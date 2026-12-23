import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from r6lib import *
reset(); sky(); sun((50, 0, 25)); studs("#C9CED8")
K = ["team", "teamB", "kiln", "prism", "tempest", "binary", "corebreaker", "skipper", "victorylap", "hotdog", "melon", "sucker", "piepress", "ladle", "sprout", "rivet", "coil", "floodlight", "sonar", "dogbone", "sundial", "stopper", "topiary"]
for i, k in enumerate(K):
    h = hammer("team" if k == "teamB" else k, CYAN if k == "teamB" else ORANGE); h.at(((i % 12-5.5)*4.4, 0 if i < 12 else -1, 10.5 if i < 12 else 2.9), (0, 0, 215))
goal("blue", Matrix.Translation((27, 2, 0)) @ Matrix.Rotation(radians(180), 4, "Z"))
R6(torso="#F4661B", legs=NOOBLEG).pose((21.5, -3, 3), (0, 0, 180))
camera((3, -46, 9), (3, 0, 7.4), 66); shot("props", 10, 85)
