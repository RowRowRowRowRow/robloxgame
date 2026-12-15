# Shared shapes use their own centres as origins. Each Place needs one Pop.
$violet='DBB9FF A77BFF 7444FA 4724AB'
$green='F4FFAC B7FF43 83EF15 30AF23'
$orange='FFCB67 FF8736 FF6408 E34D05'
$chrome='FCFFFF B3C3DE 7786A5 505B75'
$metal='919DB8 55627F 303951 171F35'
function Place($x,$y,$s=1,$a=0,$sy=$s){
    $matrix=[System.Windows.Media.Matrix]::Identity
    $matrix.Scale($s,$sy)
    $matrix.Rotate($a)
    $matrix.Translate($x,$y)
    $dc.PushTransform([System.Windows.Media.MatrixTransform]::new($matrix))
}
function Halo($x,$y,$radius,$colour='FFFFB000'){
    $b=[System.Windows.Media.RadialGradientBrush]::new([System.Windows.Media.Color]"#$colour",[System.Windows.Media.Color]("#00"+$colour.Substring(2)))
    Oval $b $x $y $radius $radius
}
function Rivet($x,$y,$s=1){
    Place $x $y $s
    Oval '202735 555E77' 0 1 7 7 2 '10192B'
    Oval $chrome 0 -1 5.5 5.5
    Shape '' 'M-4 0 Q-4 -5 1 -5' 1.6 'FFFFFF'
    $dc.Pop()
}
function Glint($x,$y,$s=1,$col=$gold){
    Place $x $y $s
    Shape $col 'M0 -24Q4 -4 18 0 Q4 4 0 24Q-4 4 -18 0Q-4 -4 0 -24Z' 6
    Shape 'FFFFFF' 'M0 -19L3 -3 12 0 2 2 0 12 -3 2 -14 0 -3 -3Z'
    $dc.Pop()
}
function GoldStar($x,$y,$s=1,$angle=0){
    Place $x $y $s $angle
    Shape 'FFAD01 BE4E01' 'M-4 -30Q0 -36 4 -30L13 -14 31 -11Q38 -10 33 -4L20 10 22 28Q22 34 16 31L0 23 -17 31Q-23 34 -22 26L-19 10 -33 -4Q-38 -10 -31 -11L-13 -14Z' 8
    Shape $gold 'M0 -31L11 -12 33 -8 17 6 20 26 0 16 -20 26 -17 6 -33 -8 -11 -12Z'
    Shape 'FFFDD2' 'M0 -31L-6 -7 -33 -8 -11 -12Z M-17 6L-11 5 -20 26Z M0 -31L11 -12 33 -8 8 -7Z'
    Shape 'FFC524 FFA301' 'M0 -31L11 -12 33 -8 0 -3Z M0 -3L17 6 20 26Z M0 -3L0 16 -20 26Z'
    Shape 'FFFFFF' 'M-22 -7L-5 -9 -11 -3Z'
    $dc.Pop()
}
function EnergyCore($x,$y,$s=1,$angle=0,$fuse=$true){
    Place $x $y $s $angle
    # A hexagonal lens and four curved windows under the steel frame.
    $shell='M-100 -13L-91 -27Q-79 -62 -60 -77L-51 -87 -28 -94Q0 -102 28 -94L51 -87 60 -77Q79 -62 91 -27L100 -13V13L91 27Q79 62 60 77L51 87 28 94Q0 102 -28 94L-51 87 -60 77Q-79 62 -91 27L-100 13Z'
    Shape '1C2438' $shell 15
    Shape $metal $shell
    Oval '493028 291F21' 0 0 92 92
    Oval 'FFFFCE FFD932 FFA509 FFCE20' 0 0 88 88 3 'DE7106'
    Oval 'FFFEE6 FFD935 FFA700' 0 -3 80 80
    Shape 'FFFFFF' 'M-79 -26Q-75 -48 -51 -58Q-42 -56 -53 -43L-70 -24Q-78 -18 -79 -26Z'
    Shape 'FFF69F' 'M-77 17Q-73 41 -53 52L-56 39Z M50 -60L68 -46 75 -31 65 -34Z M54 52Q70 43 76 22L63 29Z'
    Shape 'FFEE6A' 'M-23 81Q0 89 25 81Q0 92 -23 81Z'
    foreach($i in 0..5){
        Place 0 0 1 (60*$i)
        $outer=if($i%3 -eq 0){100}else{96}
        Shape '282F45' "M53 -13L86 -17 $outer -12V12L86 17 53 13Z" 5 '151B25'
        Shape $steel "M66 -12L86 -16 $outer -11V9L68 10Z"
        Shape '818CA6' "M66 -12L86 -16 $outer -11 86 -13 66 -8Z"
        $dc.Pop()
    }
    $frame='M-78 0L-39 -67H39L78 0 39 67H-39Z'
    Shape '141C2E' $frame 9 '201E25'
    Shape $metal $frame
    Shape '' 'M-74 0L-37 -64H37L74 0 37 64H-37Z' 3 'AFBCD4 5D6680 242B40'
    Shape '202437' 'M-57 0L-29 -50H29L57 0 29 50H-29Z'
    Halo 0 0 72 'EFFF9E00'
    Shape 'FFDF00 FF9800 FFAB00' 'M-50 -6L-29 -42 -24 -44H24L29 -42 50 -6V6L29 42 24 44H-24L-29 42 -50 6Z' 3 '814005'
    Shape 'FFF896 FFD22E FFFA9F' 'M-45 -4L-26 -37 -21 -39H21L26 -37 45 -4V4L26 37 21 39H-21L-26 37 -45 4Z'
    Shape 'FFFFFC FFF7B3 FFCC0C' 'M-39 -3L-21 -32H21L39 -3V3L21 32H-21L-39 3Z' 2 'FFFDE6'
    Shape 'FFFFFF' 'M-31 -4L-16 -27Q1 -34 9 -19Q4 -1 -12 4Q-24 7 -31 -4Z'
    foreach($i in 0..5){
        $ang=$i*[Math]::PI/3
        $bx=63*[math]::Cos($ang)
        $by=63*[math]::Sin($ang)
        Place $bx $by
        Shape $steel 'M-13 -8L0 -16 13 -8V8L0 16 -13 8Z' 2 'BDC3D4 505A74 202638'
        Rivet 0 0 .88
        $dc.Pop()
    }
    if($fuse){
        Shape $metal 'M-30 -106H30V-87C30 -72 -30 -72 -30 -87Z' 8
        Shape '8994AC' 'M-22 -103H-11V-80L-22 -83Z'
        Oval '888FA4 323C55' 0 -106 30 9 2 'B3C0DD'
        Oval $ink 0 -106 16 5
        Shape '' 'M-2 -107Q-4 -123 7 -128' 13 '653D26'
        Shape '' 'M-6 -110Q-6 -122 4 -126' 4 'DAB585'
        $spark='M7 -135L-12 -157 5 -145 18 -163 16 -144 36 -151 20 -135 32 -129 17 -129 7 -121 -1 -130 -16 -133Z'
        Shape $gold $spark 15
        Shape 'FFFA5D FF9200' $spark
        Halo 8 -135 18 'ACFFAC12'
        Shape 'FFFFFF' 'M7 -133L-4 -147 8 -139 15 -153 13 -137 26 -144 15 -132 23 -130 10 -129 7 -125 3 -131 -9 -133Z'
    }
    $dc.Pop()
}

# Hammer is 180 units wide. Positive Y runs down its handle.
function Hammer($x,$y,$s,$angle=0,$painted=$false,$length=162){
    Place $x $y $s $angle
    $end=$length-14
    $grip=$end-55
    Shape $metal "M-16 -42H16V$length H-16Z" 11
    Shape 'A3A8B4 313B52' 'M-16 -42H16V-31H-16Z'
    Shape 'A1ABC4 434F66' "M-16 30H-10V$end H-16Z"
    Shape '202B44' "M6 30H16V$end H6Z"
    for($i=52;$i -lt $grip;$i+=15){
        Shape '' "M-16 $i h32" 4
    }
    Place 0 $grip
    Shape 'FFAD2D FF7700 E84103' 'M-17 0Q0 -5 17 0V55H-17Z' 6
    Shape 'BA3800' 'M6 -1L17 0V55H6Z'
    Shape '' 'M-17 14L17 18M-17 32L17 36' 3 '7D3118'
    Place 0 55
    Shape $steel 'M-19 0H19V12L14 17H-14L-19 12Z' 6
    Shape '788299' 'M-19 0H19L14 4H-13L-19 12Z'
    $dc.Pop()
    $dc.Pop()
    $body=if($painted){$violet}else{$white}
    $trim=if($painted){'7840E4 3C1B87'}else{'C0A99B 817677'}
    $shine=if($painted){'F2CCFF'}else{'FFFFFF'}
    $head='M-90 -23L-80 -34H-60L-55 -31H55L60 -34H80L90 -23V23L80 34H60L55 31H-55L-60 34H-80L-90 23Z'
    Shape $body $head 13
    Shape $body $head
    Shape $trim 'M-90 14H90V23L80 34H60L55 31H-55L-60 34H-80L-90 23Z'
    Shape $shine 'M-90 -23L-80 -34H-60L-55 -31H55L60 -34H80L90 -23 79 -26 -78 -26 -86 -19 -86 14 -90 22Z'
    Shape 'FFFFFF' 'M-49 -26H7L-2 -21H-49Z'
    if($painted){
        Shape '532587' 'M-55 -17L-29 -3 0 -22 29 -3 55 -17V-2L29 14 0 -6 -29 14 -55 -2Z'
        Shape $gold 'M-55 -20L-29 -6 0 -25 29 -6 55 -20V-9L29 7 0 -13 -29 7 -55 -9Z'
        Shape 'FFF9C0' 'M-55 -20L-29 -6 0 -25 29 -6 55 -20V-17L29 -2 0 -21 -29 -2 -55 -17Z'
    }
    Shape $trim 'M72 -30L82 -29 90 -23V23L80 34H69L77 23V-23Z'
    Shape $shine 'M73 -30L82 -29 90 -23 80 -20Z'
    foreach($side in -1,1){
        Place 0 0 $side 0 1
        Shape '343546' 'M57 -32L62 -34V34L57 32Z'
        Shape $shine 'M62 -34H68V13L62 22Z'
        $dc.Pop()
    }
    Shape $metal 'M-25 15L-18 8H18L25 15V37L17 43H-17L-25 37Z' 6
    Shape 'B8BECD' 'M-25 15L-18 8H18L25 15 17 13H-16L-21 18V35L-25 37Z'
    Shape '1C2334' 'M15 19L25 15V37L17 43H-17L-25 37H15Z'
    Rivet 0 25 1.25
    $dc.Pop()
}
