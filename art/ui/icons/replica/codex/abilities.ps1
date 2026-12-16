# The seven dash-slot abilities of 2026-12-16. Run render.ps1 -Abilities.
function DrawRewind {
    # A clock whose rim is an arrow turning back.
    $arc='M196 74 A88 88 0 1 1 62 72'
    Shape '' $arc 46
    Shape '' $arc 32 '88FAFF 38C8FF 0075F9'
    Shape '' 'M190 80 A80 80 0 0 1 208 140' 6 'D1FFFF'
    $head='M20 88 L96 22 L104 112 Z'
    Shape $blue $head 14
    Shape $blue $head
    Shape 'D1FFFF' 'M32 85 L92 33 L94 46 L44 88 Z'
    Oval $white 128 130 56 56 12
    Oval 'FFFEF8 F2EBDD D1B9A8' 128 130 52 52
    foreach($a in 0,90,180,270){
        $dc.PushTransform([System.Windows.Media.RotateTransform]::new($a,128,130))
        Shape '504654' 'M124 82H132V94H124Z'
        $dc.Pop()
    }
    Shape '' 'M128 130 L128 96 M128 130 L104 146' 13 '151B25'
    Oval 'FF7138' 128 130 9 9 4
}
function DrawBarricade {
    $slab='M18 84 L34 68 H222 L238 84 V190 L226 206 H30 L18 190Z'
    Shape $steel $slab 14
    Shape $steel $slab
    Shape 'A9B3C6' 'M18 84L34 68H222L238 84H18Z'
    Shape '4C566F 343D50' 'M34 98H222V180H34Z'
    foreach($x in 34,96,158){
        Shape $orange "M$x 180 L$($x+36) 98 H$($x+64) L$($x+28) 180Z"
        Shape 'FFD0A8' "M$($x+33) 105 L$($x+36) 98 H$($x+64) L$($x+61) 105Z"
    }
    Shape '' 'M34 98H222V180H34Z' 5
    foreach($x in 28,228){ Rivet $x 92 .8; Rivet $x 188 .8 }
    foreach($x in 40,176){
        Shape $steel "M$x 206 H$($x+40) L$($x+50) 232 H$($x-10)Z" 10
        Shape 'A9B3C6' "M$x 206 H$($x+40) L$($x+43) 213 H$($x-3)Z"
    }
    Shape $blue 'M34 52 H222 V66 H34Z' 10
    Shape 'D1FFFF' 'M38 53 H218 V57 H38Z'
}
function DrawPad {
    Oval $steel 128 196 108 40 13
    Oval '252C38' 128 188 108 38
    Oval 'A9B3C6 414B5B' 128 184 104 35
    Oval $orange 128 184 80 25 6
    Oval '361D20' 128 184 60 17
    Oval $gold 128 184 44 11
    foreach($y in 0,58){
        $c="M128 $(18+$y) L196 $(78+$y) V$(112+$y) L128 $(62+$y) L60 $(112+$y) V$(78+$y)Z"
        Shape $blue $c 13
        Shape $blue $c
        Shape 'D1FFFF' "M128 $(18+$y) L196 $(78+$y) V$(86+$y) L128 $(30+$y) L60 $(86+$y) V$(78+$y)Z"
    }
}
function DrawTether {
    # Three links of chain between two cuffs.
    foreach($p in @(@(70,186),@(186,70))){
        Oval '' $p[0] $p[1] 42 42 36
        Oval '' $p[0] $p[1] 42 42 22 '88FAFF 38C8FF 0075F9'
        Oval '' ($p[0]-1) ($p[1]-1) 47 47 4 'D1FFFF'
    }
    foreach($o in -32,32,0){
        $dc.PushTransform([System.Windows.Media.TranslateTransform]::new($o,-$o))
        $dc.PushTransform([System.Windows.Media.RotateTransform]::new(-45,128,128))
        $l='M108 112 H148 A16 16 0 0 1 148 144 H108 A16 16 0 0 1 108 112Z'
        Shape '' $l 27
        Shape '' $l 14 $gold
        Shape '' 'M108 108H148' 4 'FFFBC4'
        $dc.Pop(); $dc.Pop()
    }
}
function DrawSlick {
    $pool='M24 190 Q8 150 62 150 Q84 128 128 142 Q176 124 196 152 Q250 154 234 192 Q226 222 176 216 Q140 238 98 220 Q36 228 24 190Z'
    Shape '514370 251C3C 120D22' $pool 14 'A77BFF'
    Shape '514370 251C3C 120D22' $pool
    Shape 'A77BFF' 'M44 178 Q44 162 74 162 Q92 148 122 154 Q84 158 74 172 Q52 170 44 178Z'
    Shape '38C8FF' 'M170 196 Q206 198 216 178 Q222 206 180 206Z'
    $drop='M128 14 Q184 84 176 122 A49 49 0 0 1 80 122 Q72 84 128 14Z'
    Shape '7D69A8 33284F 161027' $drop 14
    Shape '7D69A8 33284F 161027' $drop
    Shape 'D9C9FF' 'M118 46 Q88 88 92 116 Q96 130 104 132 Q98 92 124 52Z'
    Shape 'FFFFFF' 'M106 72 Q94 92 96 108 L101 110 Q100 92 110 76Z'
}
function DrawThrow {
    foreach($l in @('M10 120 Q44 60 104 36 L108 46 Q60 74 34 128Z','M34 178 Q54 116 98 84 L104 94 Q72 128 58 180Z','M74 222 Q82 178 110 148 L118 156 Q102 186 98 222Z')){
        Shape $blue $l 11
        Shape $blue $l
    }
    Place 148 122 .98 52
    Hammer 0 0 1 0 $false 150
    $dc.Pop()
}
function DrawMine {
    foreach($side in 1,-1){
        $dc.PushTransform([System.Windows.Media.ScaleTransform]::new($side,1,128,0))
        # A jaw with teeth.
        $jaw='M134 206 L210 188 L238 118 L222 84 L206 112 L198 92 L184 122 L174 106 L164 138 L134 160Z'
        Shape $steel $jaw 14
        Shape $steel $jaw
        Shape 'E3EFFF' 'M222 84 L206 112 L212 120 L226 96Z M198 92 L184 122 L190 130 L201 106Z M174 106 L164 138 L170 142 L178 120Z'
        $dc.Pop()
    }
    Shape $steel 'M40 200 H216 L228 216 V232 H28 V216Z' 12
    Shape 'A9B3C6' 'M40 200 H216 L222 208 H34Z'
    Oval 'FF9A8F FF3B30 A3120C' 128 168 40 40 13
    Oval 'FF9A8F FF3B30 A3120C' 128 168 38 38
    Shape 'FFE5E0' 'M102 158 Q108 138 130 136 Q114 144 110 162Z'
    Halo 128 150 70 'AAFF3B30'
    Shape $gold 'M122 40 H134 L132 92 H124Z M66 58 L76 50 L104 96 L98 100Z M190 58 L180 50 L152 96 L158 100Z' 7
}
