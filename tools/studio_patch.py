"""Make a Roblox Studio patch for execute_luau (published place, no Rojo plugin): exact string replacements from
git <base> to the working tree, guarded by hashes (h = (h*31 + byte) % 1000000007 over the source with \r removed).
The patch refuses to run unless Studio's script equals <base>, and checks the result equals the working-tree file.
Studio must hold the <base> version (usually HEAD). New scripts: create them in Studio separately.
Usage: python tools/studio_patch.py <base-rev> <out.luau> src/path.luau:game.Instance.Path ...
Then send the whole of <out.luau> as the code of execute_luau (datamodel Edit)."""
import sys, subprocess, difflib

def h(s):
    v = 0
    for b in s.encode("utf-8"):
        v = (v * 31 + b) % 1000000007
    return v

def lb(s):
    n = 1
    while ("]" + "=" * n + "]") in s:
        n += 1
    return "[" + "=" * n + "[\n" + s + "]" + "=" * n + "]"

base, out = sys.argv[1], sys.argv[2]
parts = ["local results = {}"]
for spec in sys.argv[3:]:
    f, path = spec.split(":")
    old = subprocess.run(["git", "show", f"{base}:{f}"], capture_output=True, text=True, encoding="utf-8").stdout.replace("\r", "") if base != "NEW" else ""
    new = open(f, encoding="utf-8").read().replace("\r", "")
    a, b = old.splitlines(keepends=True), new.splitlines(keepends=True)
    reps = []
    for tag, i1, i2, j1, j2 in difflib.SequenceMatcher(None, a, b, autojunk=False).get_opcodes():
        if tag == "equal":
            continue
        c = 1
        while True:
            o = "".join(a[max(0, i1 - c):min(len(a), i2 + c)])
            if old.count(o) == 1 or c > 12:
                break
            c += 1
        n = "".join(a[max(0, i1 - c):i1]) + "".join(b[j1:j2]) + "".join(a[i2:min(len(a), i2 + c)])
        reps.append((o, n))
    parts.append(f"do\n local inst = {path}\n local src = inst.Source:gsub('\\r', '')")
    parts.append(" local function hash(s) local v = 0 for i = 1, #s do v = (v * 31 + string.byte(s, i)) % 1000000007 end return v end")
    parts.append(f" if hash(src) == {h(new)} then table.insert(results, '{f}: already current') else")
    parts.append(f"  assert(hash(src) == {h(old)}, '{f}: studio source is not the base version')")
    parts.append("  local reps = {")
    for o, n in reps:
        parts.append(f"   {{ {lb(o)}, {lb(n)} }},")
    parts.append("  }")
    parts.append("  for _, r in reps do local s, e = string.find(src, r[1], 1, true); assert(s, 'hunk not found'); src = src:sub(1, s - 1) .. r[2] .. src:sub(e + 1) end")
    parts.append(f"  assert(hash(src) == {h(new)}, '{f}: result hash mismatch')")
    parts.append(f"  inst.Source = src; table.insert(results, '{f}: patched ' .. #reps .. ' hunks')")
    parts.append(" end\nend")
parts.append("return table.concat(results, '\\n')")
open(out, "w", encoding="utf-8").write("\n".join(parts))
print("wrote", out)
