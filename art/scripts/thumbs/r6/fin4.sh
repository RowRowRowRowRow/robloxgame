# fin4.sh out ids... [--quick] : finish several pictures, N at a time (default 6)
o=$1; shift; F=""; I=(); for a in "$@"; do [ "$a" = "--quick" ] && F=$a || I+=($a); done
N=${N:-6}; for ((k=0;k<N;k++)); do ( L=(); for ((i=k;i<${#I[@]};i+=N)); do L+=(${I[i]}); done; [ ${#L[@]} -gt 0 ] && python r6/finish4.py "$o" "${L[@]}" $F ) & done; wait
