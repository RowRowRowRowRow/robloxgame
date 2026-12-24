# loop4.sh ids... : re-block a few scenes small, finish them and put them on one sheet
bash r6/prev4.sh ${PCT:-34} 5 "$@"; bash r6/fin4.sh "$R6_WORK/q" "$@" --quick; python r6/sheet3.py $R6_WORK/loop.jpg $R6_WORK/q 2 960 "$@"
