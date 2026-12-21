# build.sh <ids...> [old]: build and render each hammer, up to 3 Blenders at a time, then join the stills into sheet.png
cd /c/Users/row2r/robloxgame; export B="/c/Program Files/Blender Foundation/Blender 5.3/blender.exe"
OLD=; KS=; for k in $@; do [ $k = old ] && OLD=old || KS="$KS $k"; done; export OLD
one() { "$B" -b --factory-startup -P art/scripts/hammer_v2.py -- $1 $OLD 2>&1 | grep -E "BUILT|OLD|Error|error|line |no extra"
  "$B" -b --factory-startup -P art/scripts/hammer_v2_look.py -- $1 2>&1 | grep -E "Error|line "; }
export -f one; printf '%s\n' $KS | xargs -P 3 -I{} bash -c 'one {}'
python - $KS <<'P'
import sys
from PIL import Image
ks=sys.argv[1:]; W=Image.new("RGB",(1560,520*len(ks)))
for j,k in enumerate(ks):
    for i,n in enumerate(("look","side","front")): W.paste(Image.open(f"art/hammer_v2/stills/{k}_{n}.png").convert("RGB"),(520*i,520*j))
W.save("art/hammer_v2/stills/sheet.png")
P
