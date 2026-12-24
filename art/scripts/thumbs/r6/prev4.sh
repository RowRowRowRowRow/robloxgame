# prev4.sh pct spp ids... : renders, two Blender processes with 4 threads each
p=$1; s=$2; shift 2; A=(); B=(); i=0; for n in "$@"; do if ((i++%2)); then B+=($n); else A+=($n); fi; done
run(){ [ $# -gt 0 ] && timeout ${TMO:-560} "$BL" -b --factory-startup -t 4 -P r6/set4.py -- "$@" --pct $p --spp $s 2>&1 | grep -E "Error|line [0-9]+, in|!!" ; }
run "${A[@]}" & run "${B[@]}" & wait
