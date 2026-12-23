# source this before rendering
export THUMB_FONTS="$(ls -d $HOME/AppData/Local/Roblox/Versions/*/ | while read r; do [ -f "$r/RobloxStudioBeta.exe" ] && cygpath -m "$r/content/fonts"; done | head -1)"
export R6_HEAD="$(dirname "$THUMB_FONTS")/avatar/heads/head.mesh"
export R6_WORK="${R6_WORK:?set R6_WORK to a scratch folder}"; export R6_TEX="$R6_WORK/tex" R6_AVATAR="$(cygpath -m "$PWD/../../refs/roblox_avatar")" THUMB_WORK="$R6_WORK/exr"; mkdir -p "$THUMB_WORK"
BL="/c/Program Files/Blender Foundation/Blender 5.3/blender.exe"
