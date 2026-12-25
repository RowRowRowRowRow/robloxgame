"""Does a hammer's Roblox export meet the game's rules? Run hammer_v2_game.py for it first.
python .claude/skills/hammer-modeling/scripts/check.py <id>...   Exits 1 if one fails.
Limits are the outer bounds of the seven hammers Rowan approved (Roblox axes: shaft +Y, face -Z, origin mid-shaft)."""
import json, re, sys
from pathlib import Path
R = Path(__file__).resolve().parents[4]
LO, HI, SLACK = (-.97, -3.10, -1.84), (.97, 5.48, 1.80), .02
TRIS, MESHES, ONE = 16500, 27, 10000
WIRING = ("art/scripts/hammer_v2_rigs.py", "art/scripts/skin_icons.py", "art/hammer_v2/bake.html", "src/shared/Config.luau", "src/shared/HammerRigs.luau",
          "src/client/HammerMotion.luau", "src/client/HammerKo.luau", "src/client/Icons.luau", "tests/hammer-skins.luau")
read = lambda p: (R/p).read_text(encoding="utf8")
looks = set(re.findall(r"(\w+) = \{ (?:rgb|Color3)", re.search(r"local RIG_LOOK.*?\n\}", read("src/server/ArtAssets.luau"), re.S)[0]))

def check(k):
    f = R/f"art/exports/hammer/v2/{k}.json"
    if not f.exists(): return [f"no export: {f.relative_to(R)}"]
    d = json.loads(f.read_text()); P = d["parts"]; names = [p["name"] for p in P]; bad = []
    lo = [min(p["at"][i]-p["size"][i]/2 for p in P) for i in range(3)]; hi = [max(p["at"][i]+p["size"][i]/2 for p in P) for i in range(3)]
    for i, side in enumerate(("sideways (x)", "in height (z in Blender)", "front to back (y in Blender)")):
        if lo[i] < LO[i]-SLACK or hi[i] > HI[i]+SLACK: bad.append(f"too big {side}: {lo[i]:.2f} to {hi[i]:.2f}, limit {LO[i]} to {HI[i]}")
    if d["tris"] > TRIS: bad.append(f"{d['tris']} triangles, limit {TRIS}")
    if len(P) > MESHES: bad.append(f"{len(P)} meshes, limit {MESHES}")
    bad += [f"{p['name']} has {p['tris']} triangles, limit {ONE} a mesh" for p in P if p["tris"] > ONE]
    bad += [f"{n}: the game has no look called {n.split('_')[-1]!r} (it has {', '.join(sorted(looks))})" for n in names if n.split("_")[-1] not in looks]
    if not {"head_paint", "head_crystal", "head_metal"} & set(names): bad.append("no head_paint, head_crystal or head_metal: the game can't place the hands")
    if "shaft_paint" not in names: bad.append("no shaft_paint: the game uses it as the handle")
    for where in ("shaft", "the head"):
        if not any(n.endswith("_team") and n.startswith("shaft") == (where == "shaft") for n in names): bad.append(f"no team light on {where}")
    bad += [f"pivot {v} has no parts" for v in d["pivots"] if not any(n.rsplit("_", 1)[0] == v for n in names)]
    if not d["pivots"]: bad.append("no moving parts")
    print(f"{k}: {d['tris']} triangles, {len(P)} meshes, pivots {', '.join(d['pivots']) or 'none'}"); return bad

failed = False
if len(sys.argv) < 2: sys.exit(__doc__)
for k in sys.argv[1:]:
    bad = check(k); failed |= bool(bad)
    print("\n".join("  FAIL "+b for b in bad) or "  OK")
    if bad and bad[0].startswith("no export"): continue
    todo = [p for p in WIRING if not re.search(rf"\b{re.escape(k)}\b", read(p))]
    if todo: print("  Not in the game yet, no mention in:", ", ".join(todo))
sys.exit(failed)
