# Actions
function DrawBash {
    Place 2 8 0.98
        $flash='M132 117L150 23 173 91 235 44 201 111 243 122 202 141 240 181 182 165 194 226 149 176 125 182Z'
        Shape 'FFCD1B FF7700 E96100' $flash 11
        Shape 'FFCC13 FF9000 EE6506' $flash
        Shape 'FFFFCC FFF043 FFB016' 'M140 112L151 39 172 105 222 60 190 117 232 123 186 137 222 170 171 155 189 211 150 161Z'
        Shape 'FFFFFF' 'M133 106L152 62 167 114 211 74 181 121 221 124 176 134 202 158 161 147 180 192 135 146Z'
        foreach($line in @('M18 100L100 97V124L31 114Z','M14 146L101 131V162L26 158Z','M19 195L106 167V194L34 205Z')){
            Shape $blue $line 10
            Shape $blue $line
        }
        Shape 'E6FFFF' 'M18 100L84 97 52 102 25 107Z M14 146L86 134 40 147 19 151Z M19 195L85 174 43 194 26 199Z'
        EnergyCore 118 141 .70 -11
        Halo 180 123 34 'A0FFD629'
        Shape 'FFFFFF' 'M141 131L166 115 168 94 179 111 214 80 189 118 231 123 188 132 223 170 175 143 168 166 165 135Z'
    $dc.Pop()
}
function DrawGrapple {
    Place 5 4 0.97
        # A bright conductor inside the taut cable, with a short pulse.
        $wire='M26 227L128 121'
        Shape '' $wire 32
        Shape '' $wire 20 '027DFF 03C9FF 066CFF'
        Shape '' $wire 11 '42EDFF'
        Shape '' $wire 5 'EDFFFF'
        Halo 63 188 35 '9433DBFF'
        Shape '27CCFF' 'M34 165L56 178 76 151 71 178 89 191 68 190 50 214 52 189Z'
        Shape 'F3FFFF' 'M39 170L58 182 73 158 66 181 84 189 65 187 53 207 57 187Z'
        Place 141 114 .913 44
        Shape $chrome 'M-29 34H29V66L17 78H-17L-29 66Z' 10
        Shape $metal 'M-29 48H29V58H-29Z M-21 69H21L17 78H-17Z'
        Shape $blue 'M-29 49H29V56H-29Z'
        Shape $metal 'M-15 28L-16 -69 0 -115 16 -69 15 28Z' 11
        Shape '647FA4 203851' 'M0 -115L16 -69 15 28H0Z'
        Shape $chrome 'M-16 -69L0 -115V11H-15Z'
        Shape 'F3FFFF' 'M-16 -69L0 -115 -8 -65 -8 -8H-16Z'
        Shape $blue 'M0 -92L8 -66 0 -45 -8 -66Z'
        foreach($side in 1,-1){
            Place 0 0 $side 0 1
            $prong='M14 0L49 -16 65 -49 46 -89 92 -60 97 -43 72 7 27 39 10 26Z'
            Shape $metal $prong 14
            Shape $metal $prong
            Shape $chrome 'M14 0L49 -16 65 -49 46 -89 92 -60 84 -44 63 -3 21 23Z'
            Shape 'D7ECFF' 'M14 0L49 -16 65 -49 46 -89 76 -51 54 -10 18 8Z'
            Shape 'FFFFFF' 'M46 -89L92 -60 86 -55 65 -71Z'
            Shape '333E54' 'M84 -44L97 -43 72 7 63 -3Z'
            Shape 'AEBAD7 343A52' 'M84 -44L92 -60 97 -43Z'
            Shape '1C2E4D' 'M57 -20L76 -12 72 -4 53 -13Z'
            Shape $blue 'M59 -22L73 -17 69 -10 55 -15Z'
            $dc.Pop()
        }
        Shape $metal 'M-38 3L-24 -12H24L38 3V29L20 46H-20L-38 29Z' 9
        Shape 'C4CCDC' 'M-38 3L-24 -12H24L38 3 22 -5H-21L-33 7V27L-38 29Z'
        Halo 0 16 36 'CE20CEFF'
        Oval $blue 0 16 19 19 5
        Oval 'DFFFFF' -3 12 11 10
        $dc.Pop()
    $dc.Pop()
}
function DrawShockwave {
    Place 4 8 0.97
        foreach($ring in @('M60 131C-27 153 8 226 127 228C251 228 276 151 194 131C253 158 221 200 127 201C33 201 6 158 60 131Z',
                             'M91 141C17 147 39 191 127 191C215 191 240 145 162 141C221 155 174 171 127 171C80 171 37 156 91 141Z')){
            Shape 'FFB932 FF7110 D94A00' $ring 9
            Shape $orange $ring
        }
        Shape 'FFF7BB FFB224' 'M22 162C15 218 222 240 235 163C223 211 32 216 22 162Z M55 158C66 184 187 184 200 157C190 191 65 191 55 158Z'
        Shape '' 'M27 181Q40 205 86 212' 4 'FFF9D6'
        Shape $metal 'M20 110L15 89 31 84 45 106 36 116Z M205 108L215 80 237 88 232 109 215 117Z M198 201L216 196 227 214 205 225Z' 7
        Shape 'B1BFD7' 'M15 89L31 84 36 92 23 96 20 110Z M205 108L215 80 237 88 222 93 214 110Z M198 201L216 196 213 204 203 210Z'
        Shape $gold 'M102 165L19 131 79 136 45 62 98 116 94 59 144 112 207 51 177 132 235 120 164 169Z' 6
        Shape 'FFFDE1' 'M121 166L44 137 95 145 65 92 116 143 192 80 159 149 215 128 156 166Z'
        Place 128 130 1 22
        Place 0 0 .84 0 -.84
        Hammer 0 0 1 0 $false 137
        $dc.Pop()
        $dc.Pop()
        Halo 134 161 57
        Shape 'FFCC00' 'M68 170L107 155 80 125 122 148 126 105 140 145 178 113 157 151 200 159 157 166 175 185 132 173 102 186 111 169Z'
        Shape 'FFFFFF' 'M75 168L121 157 99 141 129 153 127 119 139 153 166 132 148 157 193 159 147 163 160 176 131 167 112 179 119 165Z'
        Glint 80 45 .76
        Glint 217 35 .58
    $dc.Pop()
}
function DrawBlink {
    Place 7 -9 .96 0 1.06
        Place 65 134 .84
        $ghost='M-21 -32C-44 -53 -37 -96 -4 -96C29 -96 38 -55 17 -32L52 3Q60 20 43 23L23 10 41 55Q46 81 23 76L-3 36 -31 76Q-54 80 -49 58L-31 9 -46 23Q-66 23 -58 2Z'
        Shape '2C155F 431A95 251751' $ghost 19
        Shape '' $ghost 15 '783AD4'
        Shape '241644 4C239E 241644' $ghost
        Shape '' $ghost 10 '7230CE'
        $dashPen=[System.Windows.Media.Pen]::new((Paint 'FFF0FF CFACFF F1D9FF'),10)
        $dashPen.DashStyle=[System.Windows.Media.DashStyle]::new([double[]]@(1.18,1.91),.58)
        $dashPen.DashCap='Round'
        $dashPen.LineJoin='Round'
        $dc.DrawGeometry($null,$dashPen,[System.Windows.Media.Geometry]::Parse($ghost))
        $dc.Pop()
        foreach($p in @(@(119,65),@(138,56),@(159,53),@(180,59),@(195,72))){
            Oval 'A77BFF 38C8FF' $p[0] $p[1] 7 7 4
            Oval 'ECFFFF' $p[0] $p[1] 4 4
        }
        Oval '0773FF 34E7FF' 181 201 57 16 9
        Oval '04164A' 181 201 43 10
        $burst='M157 202L127 149 157 168 140 94 174 145 205 86 199 156 243 125 202 201Z'
        Shape '0E7AFF 21EBFF' $burst 12
        Shape '39EEFF 0093FF' $burst
        Shape 'DBFFFF' 'M162 201L132 160 166 184 148 111 177 164 200 103 191 177 233 137 197 201Z'
        Halo 180 184 29 'AF4BFFFF'
        Shape 'FFFFFF' 'M168 203L140 171 173 193 165 150 178 181 195 135 186 192 216 160 190 204Z'
        Glint 226 80 .72 $blue
    $dc.Pop()
}
# Match
function DrawKo {
    Place 5 6 0.96
        $hit='M30 139L13 72 75 99 57 39 126 74 170 37 178 79 236 51 215 114 245 146 205 157 226 215 158 199 134 239 101 204 32 227 51 172 12 157Z'
        Shape 'FF7C4D FF3B30 DC1529 980927' $hit 11
        Shape 'FFAB36 FF4023' 'M57 155L24 87 83 121 71 62 156 89 224 67 197 126 232 143 182 148 213 201 150 178 132 225 109 187 46 214 79 151Z'
        Shape 'FFFDD7 FFC117' 'M104 144L34 104 96 161 60 201 133 168 199 186 178 143 221 79Z'
        Place 128 138 1 9
        $hat='M-77 31V-25Q-75 -67 -29 -70H29Q73 -66 77 -25V31L65 45H47L39 59H-39L-47 45H-65Z'
        Shape $white $hat 12
        Shape $white $hat
        Shape 'B9A494 766878' 'M48 -64Q74 -52 77 -25V31L65 45H47L39 59H-39L-47 45H27Q49 20 48 -64Z'
        Shape 'FFFEF9' 'M-77 -10V-25Q-75 -67 -29 -70H29L45 -65H-21Q-60 -62 -65 -24Z'
        Shape $orange 'M-11 -70H14L16 -22H-19Z'
        Shape 'FFCA68' 'M-11 -70L-5 -70 -8 -22H-19Z'
        Shape $metal 'M-65 -14L-49 -26H49L65 -14V28L46 41H-46L-65 28Z' 7
        Shape '11182A 2F3A53' 'M-62 -8L-47 -19H47L62 -8V24L44 36H-44L-62 24Z'
        Shape '4A5670' 'M-62 -8L-47 -19H-8L-48 30 -62 24Z'
        foreach($side in -1,1){
            Place 0 0 $side 0 1
            Shape $steel 'M65 -7L80 -12 87 -3V26L77 34 65 29Z' 6
            Shape 'B7C4D7' 'M65 -7L80 -12 87 -3 71 1 65 29Z'
            Shape '' 'M17 -4L42 21M42 -4L17 21' 12 'FFFDF0'
            $dc.Pop()
        }
        Shape '4F5160' 'M-18 48H18L13 55H-13Z'
        $dc.Pop()
        $orbit='M42 48C49 22 202 16 210 36C222 58 81 77 49 59'
        Shape '' $orbit 11
        Shape '' $orbit 5 'FFF19A FF9A04'
        GoldStar 45 54 .77 -17
        GoldStar 122 30 .54 12
        GoldStar 205 44 .79 16
    $dc.Pop()
}
function DrawSteal {
    Place 10 11 0.945
        $swipe='M222 144C246 201 188 239 123 221L139 241 75 215 132 183 120 204Q202 216 222 144Z'
        Shape 'A2FFFF 23DAFF 0070FF' $swipe 10
        Shape $blue $swipe
        Shape 'D8FFFF' 'M81 215L132 183 120 204Q202 216 222 144Q213 217 113 210L121 194Z'
        Place 122 132 1 -34
        Shape $metal 'M-68 40Q-102 11 -98 -28L-95 -55 -49 -70 46 -32 52 6 19 51H-55Z' 11
        $dc.Pop()
        EnergyCore 158 117 .70 12
        # Curled fingertips and a thumb overlap opposite edges of the core.
        Place 85 138 1 -39
        $palm='M-54 36L-62 17 -55 -40 -39 -57 23 -51 16 -15 21 8Q58 -10 74 7Q83 21 64 27L38 41Q15 59 -30 53Z'
        Shape $white $palm 10
        Shape 'FFFFFF F2EBDD B59783' $palm
        Shape 'B09B93 6D5E65' 'M-60 8L-42 19Q-15 47 18 39L49 25 73 15Q75 24 64 27L38 41Q15 59 -30 53L-54 36Z'
        Shape 'FFFEF5' 'M-3 25Q8 21 21 8Q58 -10 74 7L62 8Q41 8 12 26Z'
        Shape '' 'M-2 15Q10 12 21 8' 5 '815F50'
        foreach($finger in @(@(-44,-28,.87),@(-19,-41,1),@(10,-45,1),@(37,-40,.89))){
            Place $finger[0] $finger[1] $finger[2] 10
            $knuckle='M-15 16V-10L-10 -20 8 -24H25Q42 -20 37 -3L26 3 11 5V19L-9 25Z'
            Shape $white $knuckle 9
            Shape $white $knuckle
            Shape 'C0A79A 836F6C' 'M-9 18L5 12V-5L27 -9 35 -15Q43 -3 26 3L11 5V19L-9 25Z'
            Shape 'FFFFFF' 'M-15 9V-10L-10 -20 8 -24H25L30 -20 0 -14 -9 -8Z'
            $dc.Pop()
        }
        Shape $blue 'M-58 29H15L25 40V65L16 72H-57L-66 63V39Z' 11
        Shape $blue 'M-58 29H15L25 40V65L16 72H-57L-66 63V39Z'
        Shape '093DAB 10245C' 'M4 29L15 29 25 40V65L16 72H-57L-66 63H4Z'
        Shape 'DBFFFF' 'M-66 57V39L-58 29H6L0 36H-53L-59 42Z'
        Shape $metal 'M-38 40H-15V59H-38Z' 4
        Rivet -26 49 .85
        $dc.Pop()
    $dc.Pop()
}
function DrawRelay {
    # Broad arrowheads stay outside the core at thumbnail scale.
    foreach($side in 1,-1){
        Place 128 128 $side 0 $side
        $turn='M-109 7C-111 -94 -3 -139 66 -87L83 -109 108 -28 37 -34 50 -51C-5 -94 -84 -67 -96 13Z'
        Shape '449A11 80E60D 187C2A' $turn 13
        Shape $green $turn
        Shape 'EFFF9E' 'M-109 7C-111 -94 -3 -139 66 -87L83 -109 79 -91 68 -75C1 -130 -100 -83 -109 7Z'
        Shape 'FFFFFF' 'M-82 -59Q-61 -96 -14 -98Q-9 -94 -16 -91Q-48 -89 -82 -59Z'
        Shape '338A22' 'M37 -34L50 -51 58 -49 50 -40 96 -38 108 -28Z'
        Shape 'CDFF69' 'M83 -109L108 -28 96 -38 79 -91Z'
        Shape '51BD15' 'M-96 13C-84 -67 -5 -94 50 -51C-9 -102 -92 -65 -102 10Z'
        $dc.Pop()
    }
    EnergyCore 128 128 .43 0 $false
}
# Progression
function DrawLevel {
    Place 2 5 0.98
        $shield='M35 75L128 23 221 75 225 84V179L217 192 138 237H118L39 192 31 179V84Z'
        Shape '098EDB 0054B4 062460' $shield 13
        Shape $blue 'M35 75L128 23 221 75 225 84V172L128 226 31 172V84Z'
        Shape 'D7FFFF' 'M31 84L35 75 128 23 221 75 225 84 128 38Z'
        Shape '0093FA' 'M128 38L225 84V172L128 226Z'
        Shape '5FEBFF' 'M31 172L128 209 225 172 128 226Z'
        Shape 'A0FFFF' 'M31 84L46 91V163L31 172Z'
        Shape '165493 0079DD 03BAFF' 'M48 94L128 50 208 94V166L128 207 48 166Z' 7 '043773'
        Shape '0467D1 0443A3' 'M128 55L204 96V164L128 202Z'
        Shape '6CEEFF' 'M48 94L128 50 208 94 128 57Z'
        foreach($y in 101,147){
            Place 128 $y
            $chev='M-61 4L0 -29 61 4V30L55 35 0 7 -55 35 -61 30Z'
            Shape 'A6989F' $chev 9
            Shape $white 'M-61 4L0 -29 61 4V26L0 0 -61 26Z'
            Shape 'FFFFFF' 'M-61 4L0 -29 61 4 0 -21 -56 9 -61 26Z'
            Shape 'D6C4BA' 'M0 0L61 26 61 30 55 35 0 7Z'
            $dc.Pop()
        }
        GoldStar 128 53 1.22
    $dc.Pop()
}
function DrawQuest {
    Place 0 -5 1
        Place 128 133 1 8
        $board='M-88 -81L-73 -96H73L88 -81V84L73 99H-73L-88 84Z'
        Shape $metal $board 13
        Shape $metal $board
        Shape 'ADBBD5' 'M-88 84V-81L-73 -96H73L88 -81 72 -86H-67L-80 -74 -81 76Z'
        Shape '1D253D' 'M71 -80L88 -81V84L73 99H-73L-88 84H62L73 73Z'
        Shape $white 'M-70 -68L-61 -76H61L70 -68V51L46 79H-63L-70 72Z' 6
        Shape 'FFFFFF' 'M-70 72V-68L-61 -76H61L70 -68H-55L-62 -62V70Z'
        Shape 'BDA895' 'M38 78L42 50 70 44V51L46 79Z'
        Shape 'FFFBEA' 'M44 76L47 55 68 51Z'
        Shape 'B9A28F' 'M-39 -76H45V-56H-39Z'
        Shape $chrome 'M-44 -89L-36 -98H-18L-13 -108H13L18 -98H36L44 -89V-65H-44Z' 9
        Shape 'F7FFFF' 'M-44 -89L-36 -98H-18L-13 -108H13L18 -98H36L44 -89 32 -92H-32L-39 -84V-71H-44Z'
        Shape '3A465E' 'M-44 -70H44V-65H-44Z'
        Shape '' 'M-27 -81H27' 6 '3E4C69'
        Oval 'FFCA22' 0 -98 6 6 3
        foreach($y in -34,6,46){
            Place 0 $y
            Shape 'B2A8A4 FFFDF2' 'M-50 -11H-28V11H-50Z' 6 '31394F'
            Shape '' 'M-7 -1H43' 11 '34405B'
            Shape '' 'M-8 -4H41' 3 '5A6980'
            $dc.Pop()
        }
        $tick='M-67 -37L-56 -47 -42 -36 -21 -62 -8 -51 -37 -14 -43 -13Z'
        Shape '50AE0B' $tick 7
        Shape $green 'M-67 -37L-56 -47 -42 -36 -21 -62 -8 -51 -41 -19Z'
        Shape 'F5FFBD' 'M-67 -37L-56 -47 -42 -36 -21 -62 -17 -58 -42 -28 -56 -41Z'
        $dc.Pop()
    $dc.Pop()
}
function DrawReward {
    Place 0 4 1
        Place 87 89 .77 -38
        $lid='M-99 -19L-87 -31H87L99 -19V24H-99Z'
        Shape $metal $lid 12
        Shape 'B9C8E1' 'M-99 12V-19L-87 -31H87L99 -19 83 -24H-81L-91 -14Z'
        Shape '181E30' 'M-99 6H99V24H-99Z'
        Shape $orange 'M-66 -25H66V-3H-66Z' 5
        foreach($x in -53,-20,13,46){
            Place $x -25
            Shape '20283C' 'M-13 22L0 0H16L3 22Z'
            $dc.Pop()
        }
        Rivet -81 -11
        Rivet 81 -11
        $dc.Pop()
        Shape 'FFBF03 FF7007' 'M44 163L45 105 91 122 82 65 116 95 146 27 155 84 215 35 187 100 242 87 203 165Z' 7
        Halo 140 112 69
        Shape 'FFDC28 FFFFFA' 'M53 161L56 113 101 135 88 76 120 113 146 44 151 102 202 53 177 124 232 94 192 164Z'
        Shape 'FFFFFF' 'M78 155L55 120 111 139 95 92 133 122 166 81 157 128 209 113 173 161Z'
        foreach($c in @(@(92,99,-30,.235),@(149,76,22,.30),@(203,47,38,.26))){
            Place $c[0] $c[1] $c[3] $c[2]
            Oval $gold 0 0 87 105 24
            Shape $bronze 'M-6 -104C107 -104 118 105 -6 105C74 97 85 -91 -6 -104Z'
            Place -15 0 .8 0 .99
            Oval $gold 0 0 87 105 6 'AC5202'
            Oval 'FC8D03 FFE02C' 0 0 68 85 8 'FFF493'
            Shape 'FFDC28' 'M-43 -24L0 -50 43 -24V24L0 50 -43 24Z' 13 'BE5803'
            Shape 'FFFFFF' 'M-65 -44Q-60 -80 -17 -88L-28 -72Z'
            $dc.Pop()
            $dc.Pop()
        }
        Glint 55 34 .78
        Glint 221 90 .78
        Shape $steel 'M32 141H224V212L209 230H47L32 212Z' 12
        Shape $metal 'M44 145H212V210H44Z'
        Shape '121D37' 'M50 163H206V171H50Z M49 196H207V204H49Z'
        Shape 'D46908' 'M52 167H204V199H52Z'
        foreach($x in 64,100,136,172){
            Place $x 167 1 0 1.6
            Shape $orange 'M-8 20L6 0H25L12 20Z'
            Shape '151B25' 'M12 20L25 0H42L28 20Z'
            $dc.Pop()
        }
        foreach($side in -1,1){
            Place 128 0 $side 0 1
            $strap='M57 143H101V218L87 232H57Z'
            Shape $metal $strap 8
            Shape $chrome 'M57 143H88V210L77 223H57Z'
            Shape 'D2DCED' 'M57 143H64V218L57 223Z'
            Rivet 73 165
            Rivet 73 207
            $dc.Pop()
        }
        Shape 'FF9911 FFF794' 'M27 134H229V149H27Z' 7
        Shape 'FFFFFF' 'M28 135H228L191 141H70Z'
        Halo 127 137 64 'BFFFFF67'
        Shape $metal 'M103 133H153V178L128 193 103 178Z' 8
        Shape 'C4D2EA' 'M103 133H153L146 140H110L103 178Z'
        Shape $gold 'M112 151L128 142 144 151V173L128 182 112 173Z' 5
        Shape 'FFFFCE' 'M113 152L128 144 141 151 126 152 113 169Z'
    $dc.Pop()
}
# Menu
function DrawLocker {
    $case='M81 32L95 19H212L232 33V210L217 224H88L81 216Z'
    Shape '156EE7 093A85 031747' $case 13
    Shape 'A5FAFF 10B6FF' 'M81 32L95 19H212L232 33 213 42H81Z'
    Shape $blue 'M81 32H208L218 41V214L210 224H88L81 216Z'
    Shape 'D6FFFF' 'M87 32H208L202 37H91V209H87Z'
    Shape '187CE4' 'M218 41L232 33V210L218 216Z'
    Shape '162944 263C5E' 'M94 46H203V207H94Z' 7
    Shape '111D36' 'M94 46H203L182 63H109V193L94 207Z'
    Shape '43698C' 'M94 207L109 193H182L203 207Z'
    Shape '' 'M109 100H119V85M185 100H174V85' 10
    Hammer 148 84 .54 0 $false 194
    Shape '0546B3' 'M91 25L32 39 23 50V220L35 231 92 216Z' 12
    Shape $blue 'M84 29L32 39 23 50V220L35 231 84 215Z'
    Shape '9BF8FF' 'M84 29L32 39 23 50V220L30 214V54L38 46Z'
    Shape '0367DA' 'M84 29L77 43V206L35 221V231L84 215Z'
    Shape '287BDF' 'M35 221L77 206 84 215 35 231Z'
    foreach($y in 62,78,94,181,197){
        Place 54 $y
        Shape '' 'M-13 4L13 -2' 8 '82EFFF'
        Shape '' 'M-13 0L13 -6' 8 '0E395F'
        $dc.Pop()
    }
    Shape $metal 'M35 122L56 117V151L35 156Z' 6
    Shape $chrome 'M36 123L53 119V131L36 135Z'
    Rivet 46 143 .65
    Shape $chrome 'M79 54H96V72H79Z M79 169H96V187H79Z' 5
}
function DrawPractice {
    Shape $metal 'M61 219L76 207H180L195 219V235H61Z' 11
    Shape $chrome 'M61 219L76 207H180L195 219Z'
    Shape '8997AC' 'M65 222H91V232H65Z'
    Shape $orange 'M104 219H152V235H104Z' 5
    Shape $metal 'M108 152H148V211H108Z' 9
    foreach($y in 179,194,209){
        Place 128 $y
        Shape '' 'M-26 0L26 -8' 17
        Shape '' 'M-26 0L26 -8' 10 'DCEAFF 828FA8 465673'
        Shape '' 'M-24 -3L3 -7' 3 'FFFFFF'
        $dc.Pop()
    }
    Place 126 114 1 -7
    foreach($side in 1,-1){
        Place 0 0 $side 0 1
        Shape $metal 'M42 -24H94V11H42Z' 8
        Shape $white 'M70 -33L79 -42H95L105 -32V22L96 31H79L70 23Z' 10
        Shape 'B29A8A' 'M96 -27L105 -32V22L96 31H79L70 23H89L96 16Z'
        Shape 'FFFFFF' 'M70 -33L79 -42H95L105 -32 83 -34 77 -28 73 19Z'
        Shape $orange 'M70 1H96V13H70Z'
        Shape 'B63B08' 'M96 1L105 -3V8L96 13Z'
        $dc.Pop()
    }
    Shape $steel 'M-21 -60H21V-25H-21Z' 10
    Shape $white 'M-41 -81L-30 -92H30L41 -81V-55L33 -46H-33L-41 -55Z' 11
    Shape 'A89080' 'M29 -82L41 -81V-55L33 -46H-33L-41 -55H23L29 -61Z'
    Shape 'FFFFFF' 'M-41 -81L-30 -92H30L41 -81 26 -85H-26L-35 -76 -41 -55Z'
    Shape '' 'M-15 -74V-64M11 -74V-64' 9
    $torso='M-58 -25L-45 -36H45L58 -25 48 43 35 55H-35L-48 43Z'
    Shape $white $torso 11
    Shape $white $torso
    Shape 'B29A8D 867171' 'M39 -25L58 -25 48 43 35 55H-35L-48 43H29Z'
    Shape 'FFFEF9' 'M-58 -25L-45 -36H45L58 -25 38 -30H-39L-49 -20 -48 43Z'
    Oval $orange -3 8 40 40 3 '9A3B0F'
    Oval 'FFFEF0' -3 8 27 27
    Oval $orange -3 8 16 16
    Shape 'FFFFCA' 'M-36 1Q-30 -23 -5 -27Q-25 -20 -36 1Z'
    $dc.Pop()
}
function DrawSettings {
    # A single outline keeps the valleys between all six teeth clean.
    $outline='M-55 -65L-29 -80 -25 -105 -18 -112 18 -112 25 -105 29 -80Q43 -74 55 -65L55 -65 78 -74 88 -72 106 -40 103 -31 84 -15Q86 0 84 15L84 15 103 31 106 40 88 72 78 74 55 65Q43 74 29 80L29 80 25 105 18 112 -18 112 -25 105 -29 80Q-43 74 -55 65L-55 65 -78 74 -88 72 -106 40 -103 31 -84 15Q-86 0 -84 -15L-84 -15 -103 -31 -106 -40 -88 -72 -78 -74 -55 -65Q-43 -74 -29 -80Z'
    Place 128 133 .96
    Shape $metal $outline 15
    Place 0 -11
    Shape 'E5F3FF 9CAEC8 536484 394460' $outline 10
    foreach($i in 0..5){
        Place 0 0 1 (60*$i)
        Shape '24314D' 'M18 -112L25 -105 29 -80 20 -69 15 -99Z'
        Shape 'F3FAFF' 'M-29 -80L-25 -105 -18 -112H18L15 -101H-15L-19 -75Z'
        Shape '8895AE 475571' 'M-29 -80L-19 -75 -45 -62 -53 -66Z'
        $dc.Pop()
    }
    Oval '203151 36405A 8594AC' 0 0 65 65 4 'E5EEFF 737C93 344157'
    Oval '11192C 576582' 0 3 57 57 5
    Shape $metal 'M0 -51L45 -26V26L0 52 -45 26V-26Z' 6
    Shape $chrome 'M0 -51L45 -26 31 -17 0 -34 -31 -17 -45 -26Z'
    Shape 'D2E1FA' 'M-45 -26L-31 -17V17L-45 26Z'
    Shape '303B50' 'M45 -26L31 -17V17L45 26Z'
    Shape '71809C' 'M-45 26L-31 17 0 35 31 17 45 26 0 52Z'
    Halo 0 0 40 'A835C8FF'
    Oval $blue 0 0 23 23 6
    Oval 'EFFFFF' -7 -8 9 7
    $dc.Pop()
    $dc.Pop()
}
function DrawStats {
    foreach($column in @(@(28,164,$blue,'0852B8','C0FFFF'),@(103,134,$orange,'B93304','FFF4B6'),@(178,109,$gold,'D07800','FFFFCC'))){
        $x,$y,$surface,$dark,$light=$column
        Place $x $y
        $h=226-$y
        $bevel=$h-10
        $bar="M0 0L39 -19 54 -11V$bevel L44 $h H8L0 $bevel Z"
        Shape $surface $bar 12
        Shape $dark "M39 -5L54 -11V$bevel L44 $h H8L0 $bevel H39Z"
        Shape $light 'M0 0L39 -19 54 -11 14 8Z'
        Shape 'FFFFFF' 'M0 0L39 -19 42 -16 7 2Z'
        Shape $light "M0 0L8 5V$bevel H0Z"
        Shape '40FFFFFF' 'M39 -5L54 -11V0L39 6Z'
        $dc.Pop()
    }
    $up='M17 114L96 49 130 63 174 27 145 20 229 18 214 82 202 56 137 105 101 91 34 138Z'
    Shape '9B8991' $up 11
    Shape $white 'M17 114L96 49 130 63 174 27 145 20 229 18 212 74 202 49 136 96 100 82 30 131Z'
    Shape 'FFFFFF' 'M17 114L96 49 130 63 174 27 145 20 229 18 219 25H175L187 28 131 71 98 57 23 122Z'
    Shape 'CCB6A1' 'M202 49L229 18 212 74Z'
}
function DrawSkins {
    Place -3 3 0.99
        Hammer 112 63 1 -9 $true
        # Loaded paintbrush, leaning against the grip.
        Place 191 151 .885 29
        Shape 'FECF71 FF8A36 C34004' 'M-20 1H20L12 93Q3 117 -9 98Z' 11
        Shape 'FFF495' 'M-14 17H-5V94L-10 81Z'
        Shape 'A0390B' 'M9 18H18L12 93 6 99Z'
        Shape 'F2EBDD CC9B76 815338' 'M-24 -15Q-46 -47 17 -90Q12 -72 27 -53Q39 -36 23 -15Z' 10
        Shape 'FFDFA2' 'M-24 -29Q-29 -48 -8 -62L-14 -24Z'
        Shape $blue 'M-30 -37Q-30 -61 17 -90Q12 -72 27 -53Q33 -40 30 -34L15 -43Q10 -23 -1 -36L-8 -48Q-14 -33 -30 -37Z'
        Shape 'DBFFFF' 'M-25 -46Q-22 -64 10 -81L-4 -66 -17 -48Z'
        Shape $chrome 'M-27 -21H27L20 17H-20Z' 7
        Shape 'FFFFFF' 'M-20 -18H-11L-8 12H-15Z'
        Shape '3C455B' 'M14 -19H24L17 15H11Z'
        Shape '' 'M-24 5H22' 4 '263754'
        $dc.Pop()
        Glint 54 149 1.02 $gold
        Glint 82 193 .60 $violet
        Glint 221 47 .78 $gold
    $dc.Pop()
}
# Modes. Offset the face and eyes toward the centre of each encounter.
function PlayerHead($x,$y,$angle,$look,$up,$purple=$true){
    Place $x $y 1 $angle
    $face=if($purple){'F3D6FF C290FF 8444FF'}else{$white}
    $side=if($purple){'AE68FA 7039D3 411686'}else{'CDBCAF 8B7175'}
    $top=if($purple){'F1D9FF C996FF'}else{'FFFFFF F8EFDC'}
    $block='M-39 -21L-28 -32H27L39 -21V21L29 32H-28L-39 21Z'
    Shape $side $block 11
    Shape $side $block
    Shape $top 'M-39 -21L-28 -32H27L39 -21 26 -13H-26Z'
    Place (6*$look) (4*$up)
    Shape $face 'M-32 -17L-26 -26H25L32 -19V17L24 25H-25L-32 18Z'
    Shape 'FFF8FF' 'M-32 -17L-26 -26H24L29 -21H-22L-28 -14 -32 18Z'
    Shape '35FFFFFF' 'M-28 -13L-20 -20H4L-28 10Z'
    Place (4*$look) (5*$up)
    Shape '' 'M-13 -7V6M13 -7V6' 10
    $dc.Pop()
    $dc.Pop()
    $dc.Pop()
}
function DrawMode_ffa {
    Place 9 8 0.93
        PlayerHead 128 48 0 0 1
        PlayerHead 49 128 10 1 0
        PlayerHead 207 128 -10 -1 0
        PlayerHead 128 208 0 0 -1
        Place 128 128 .86
        $flare='M0 -50L11 -24 60 -59 29 -7 53 3 24 13 47 55 3 29 -14 48 -18 23 -60 48 -31 6 -51 -7 -23 -14 -52 -59 -9 -24Z'
        Shape 'FFCB06 FF8403' $flare 9
        Shape 'FFCB06 FF8403' $flare
        Halo 0 0 35 'DFFFDE00'
        Shape $gold 'M0 -50L8 -19 53 -52 22 -2 46 2 16 8 40 48 1 19 -12 41 -13 16 -54 43 -20 5 -46 -7 -15 -10 -46 -52 -6 -15Z'
        Shape 'FFFFFF' 'M1 -30L6 -12 37 -35 14 -2 34 3 10 7 29 35 0 12 -10 27 -10 9 -36 28 -12 2 -26 -5 -8 -7 -31 -35 -3 -12Z'
        $dc.Pop()
    $dc.Pop()
}
function DrawMode_2teams {
    Oval 'FF9942 C13C01 811F06' 128 128 110 110 13
    Oval 'FFD681 FF8730 FF6605' 128 123 104 103
    Shape 'E85507 BA3801' 'M83 220Q217 249 224 98C258 174 163 266 83 220Z'
    Shape 'FFF1A9' 'M178 35Q224 55 232 110Q216 62 178 35Z'
    Shape '2BCEFC 1887FD 033BA5' 'M77 225A110 110 0 0 1 180 31L137 115 104 159Z'
    Shape $blue 'M77 220A103 103 0 0 1 174 32L117 135Z'
    Shape 'C4FFFF' 'M29 145Q13 50 107 25Q28 53 29 145Z'
    Shape 'FFFFFF' 'M47 70Q61 43 98 35Q66 49 47 70Z'
    Shape '' 'M78 212A99 99 0 0 1 164 36' 5 'D6FFFF 48DEFF 1C98EE'
    Shape '' 'M178 44A99 99 0 0 1 92 220' 5 'FFF6A7 FFBD57 FF9224'
    Shape 'BBFFFFFF' 'M33 103Q47 54 99 38L68 78Z M77 63L110 35 123 35 100 58Z'
    Shape 'FFBF54' 'M177 42Q202 51 214 82L202 71Z'
    $bolt='M170 24L191 34 141 108 178 104 84 231 63 218 112 144 78 148Z'
    Shape 'CDAF98' $bolt 10
    Shape 'AF8775' $bolt
    Shape $white 'M170 24L191 34 133 113 173 107 84 231 64 219 121 137 78 148Z'
    Shape 'FFFFFF' 'M170 24L177 27 94 138 121 137 78 148Z M133 113L173 107 84 231 149 123Z'
    Place 77 89 .79
    PlayerHead 0 0 9 1 1 $false
    $dc.Pop()
    Place 179 167 .79
    PlayerHead 0 0 -9 -1 -1 $false
    $dc.Pop()
}
function DrawMode_4teams {
    Place 128 128
    $plus='M-43 -94L-28 -109H28L43 -94V-43H94L109 -28V28L94 43H43V94L28 109H-28L-43 94V43H-94L-109 28V-28L-94 -43H-43Z'
    Shape '171B30' $plus 15
    foreach($arm in @(@(0,$orange,'AE3400','FFF7AE'),@(90,$blue,'033DAD','C0FFFF'),@(180,$green,'368911','E9FFA5'),@(270,$violet,'4B19B1','EAD1FF'))){
        $angle,$surface,$shadow,$light=$arm
        Place 0 0 1 $angle
        $armPath='M-43 -94L-28 -109H28L43 -94V-44L0 -3 -43 -44Z'
        Shape $shadow $armPath
        Shape $surface 'M-43 -94L-28 -109H28L39 -98 32 -57 0 -26 -43 -58Z'
        Shape $light 'M-43 -94L-28 -109H28L39 -98H-23L-34 -87V-59L-43 -51Z'
        Shape 'FFFFFF' 'M-38 -98L-28 -109H5L-5 -103H-26Z'
        Shape '44FFFFFF' 'M-30 -83L-20 -93H23L-30 -66Z'
        $dc.Pop()
    }
    EnergyCore 0 0 .59 0 $false
    $dc.Pop()
}
# Awards
function DrawMvp {
    Place 4 12 0.97
        # A folded ribbon between two short sprays of leaves.
        foreach($side in -1,1){
            Place 128 0 $side 0 1
            Shape 'E3C3A3 998083' 'M43 176L108 165 95 190 110 205 57 215 40 201Z' 10
            Shape $white 'M43 176L108 165 95 190 110 205 76 203 69 184Z'
            Shape 'FFFFFF' 'M65 174L108 165 95 175 75 179Z'
            Shape $white 'M32 195Q78 170 91 125Q108 163 65 180Q92 148 116 144Q112 182 67 188L42 204Z' 8
            Shape 'FFFDF3' 'M68 178L91 125Q108 150 68 178Z M81 180L116 144Q108 177 81 180Z'
            $dc.Pop()
        }
        $crown='M-94 78L-46 108 0 38 46 108 94 78 69 179Q0 192 -69 179Z'
        Place 128 0
        Shape 'FFE978 FFBA00 D76600' $crown 13
        Shape 'FFE978 FFBA00 D76600' $crown
        Shape $gold 'M-94 78L-46 108 0 38 46 108 94 78 60 161H-61Z'
        Shape 'E06901' 'M0 38L46 108 36 133 0 66Z M94 78L69 179 40 165 66 146Z'
        Shape 'FFFABB' 'M-94 78L-46 108 0 38 -33 129 -78 98 -57 162 -69 162Z'
        Shape 'FFFFFF' 'M-66 112L-51 121 -45 143 -56 139Z M-36 113L-4 51 -18 94Z'
        Shape 'FF9F03' 'M-73 148Q0 136 73 148L70 167H-70Z'
        Shape $gold 'M-72 158Q0 145 72 158V179Q0 170 -72 179Z' 8
        Shape 'FFFFCE' 'M-72 158Q0 145 72 158L66 163Q0 153 -66 165L-72 176Z'
        Shape 'FFF8C1' 'M-26 110L0 91 26 110 24 134 0 151 -24 134Z' 5 'C26600'
        Shape '6CF3FF 0A9FFF 0338AA' 'M-18 113L0 100 18 113 17 130 0 141 -17 130Z' 4 '984605'
        Shape 'BFFFFF' 'M-18 113L0 100 18 113 2 111 -17 130Z'
        Shape 'FFFFFF' 'M-14 114L0 104 -6 116Z'
        foreach($g in @(@(-94,75,.88,-16),@(0,42,1,0),@(94,75,.88,16))){
            Place $g[0] $g[1] $g[2] $g[3]
            Shape $gold 'M0 -24L22 -12V12L0 24 -22 12V-12Z' 9
            Shape $gold 'M0 -24L22 -12V12L0 24 -22 12V-12Z'
            Shape '60EBFF 149BFF 004BCB' 'M0 -16L14 -8V8L0 16 -14 8V-8Z' 3 'B46405'
            Shape 'E7FFFF' 'M-14 -8L0 -16 12 -8 -2 -8 -8 7 -14 8Z'
            $dc.Pop()
        }
        $sash='M-68 181Q0 162 68 181V218Q0 201 -68 218Z'
        Shape $white $sash 10
        Shape 'FFFDF4 E8D6BF FFF9EB E4C5AA' $sash
        Shape 'BDA393' 'M-68 209Q0 192 68 209V218Q0 201 -68 218Z'
        Shape 'FFFFFF' 'M-68 181Q0 162 68 181L59 186Q0 171 -55 188L-68 209Z'
        $dc.Pop()
    $dc.Pop()
}
function DrawFinisher {
    # Waving chequered flag tucked behind the goal.
    Place 127 28 1 -12
    Shape '' 'M0 0V142' 15
    Shape '' 'M0 0V142' 7 'F8FDFF 6C7C9C'
    Oval $gold 0 0 9 9 6
    $flag='M-95 5C-64 -17 -36 24 -2 5V73C-36 92 -64 51 -95 73Z'
    Shape $white $flag 11
    $dc.PushClip([System.Windows.Media.Geometry]::Parse($flag))
    foreach($x in -96,-49){
        Place $x 0
        if($x -eq -96){
            Shape '10172B' 'M0 -4H24V22Q12 21 0 28Z M24 22L47 29V52L24 45Z M0 50Q12 44 24 45V83H0Z'
        }else{
            Shape '10172B' 'M0 -4H24V35L0 29Z M24 35Q36 35 48 28V51Q36 58 24 58Z M0 52L24 58V86H0Z'
        }
        $dc.Pop()
    }
    $dc.Pop()
    $dc.Pop()
    Place 167 142 .68 18 .94
    Oval 'BB5605 813804' 0 0 104 104 14
    Oval $ink 0 0 75 75
    foreach($i in 0..9){
        Place 0 0 1 ($i*36)
        Shape $gold 'M-31 -96Q0 -106 31 -96L23 -66Q0 -73 -23 -66Z' 6
        Shape 'FFF9B6' 'M-31 -96Q0 -106 31 -96L25 -91Q0 -99 -24 -91L-23 -66Z'
        Shape 'FF9306 C35803' 'M-25 -77Q0 -83 25 -77L23 -66Q0 -73 -23 -66Z'
        $dc.Pop()
    }
    $dc.Pop()
    $trails='M15 159L118 111 149 182 35 232 82 183 16 203 66 163Z'
    Shape '008BFF 38E4FF' $trails 10
    Shape $blue $trails
    Shape 'DFFFFF' 'M15 159L111 118 37 157Z M16 203L103 147 81 172Z M35 232L96 176 107 189Z'
    Shape 'FFCA0A' 'M114 150L130 74 147 117 194 79 169 129 218 127 172 152 195 182 154 168 158 203Z'
    Shape 'FFFFFF' 'M119 150L133 96 144 126 184 95 162 135 206 130 160 148 185 175 145 158 153 187Z'
    EnergyCore 110 148 .57 -6 $false
    Halo 171 134 37 'AFFFDE55'
    Shape 'FFFFFF' 'M170 105L179 129 204 136 178 141 169 168 164 143 143 137 164 130Z'
}
function DrawKaboom {
    Place 3 7 0.975
        $cloud='M54 184C-1 175 7 115 41 106C24 61 71 34 97 53C128 3 191 33 185 74C228 57 251 108 223 135C266 175 209 214 183 196C166 243 106 237 98 209C74 229 45 207 54 184Z'
        Shape 'FB9E06 FF6C08 C63E00' $cloud 13
        Shape 'FB9E06 FF6C08 C63E00' $cloud
        Shape 'FFD33C FF9422 FF6108' 'M54 176C1 153 26 104 56 120C29 79 78 44 101 74C106 35 170 15 174 88C214 63 246 116 206 140C244 155 220 207 181 178C171 225 109 221 105 195C87 214 61 199 67 171Z'
        Shape 'FFF784 FFD22F FFA100' 'M77 170C37 188 12 121 78 129C47 107 69 60 103 94C121 25 174 56 159 109C194 66 232 128 184 145C220 162 196 192 165 167C162 208 115 217 111 178Q80 203 77 170Z'
        Shape 'FFF9C5' 'M49 89C40 68 72 46 92 67C64 59 57 89 49 89Z M106 60C114 36 146 23 162 48Q135 33 106 60Z M22 147C15 126 33 106 51 116Q28 119 22 147Z M190 83Q218 73 225 101Q213 85 190 91Z'
        Halo 131 133 85 'FFFFF167'
        Shape 'FFFDD4 FFFA52' 'M39 140L97 119 70 71 117 102 138 40 149 104 209 87 171 129 222 153 158 154 173 207 125 166 80 196 95 153Z'
        Shape 'FFFFFF' 'M49 139L109 126 86 91 123 114 136 62 144 116 192 99 159 132 203 148 146 145 163 190 126 155 91 184 107 145Z'
        foreach($piece in @(@(43,45,1.01,-28),@(211,42,.94,45),@(211,215,1.02,145),@(46,215,.89,-137))){
            Place $piece[0] $piece[1] $piece[2] $piece[3]
            Shape $metal 'M-28 8L-14 -14 13 -14 28 9 15 17 5 2H-6L-15 17Z' 9
            Shape $metal 'M-28 8L-14 -14 13 -14 28 9 15 17 5 2H-6L-15 17Z'
            Shape $chrome 'M-28 8L-14 -14 13 -14 8 -9H-10L-22 12Z'
            Shape 'FFBE08' 'M-15 17L-6 2H5L15 17 3 7H-4Z'
            Rivet 0 -6 .83
            $dc.Pop()
        }
        Glint 84 24 .55
        Glint 233 82 .51
    $dc.Pop()
}
