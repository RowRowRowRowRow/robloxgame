# fin3.sh out ids... [--quick] : finish several pictures, three at a time
o=$1; shift; F=""; I=(); for a in "$@"; do [ "$a" = "--quick" ] && F=$a || I+=($a); done
for k in 0 1 2; do ( L=(); for ((i=k;i<${#I[@]};i+=3)); do L+=(${I[i]}); done; [ ${#L[@]} -gt 0 ] && python r6/finish3.py "$o" "${L[@]}" $F ) & done; wait
