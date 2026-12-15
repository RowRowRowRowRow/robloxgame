# Menu icons for render.ps1 -TopBar. All paths are original on the 256-unit grid.
function DrawCalendar {
    # Enamel flip calendar with a stamped star and twin steel clasps.
    Shape $metal 'M23 65L40 49H214L233 66V215L215 234H41L23 216Z' 12
    Shape '687690' 'M23 195L233 191V216L215 234H41L23 216Z'
    Shape '253149' 'M42 225H215L233 207V216L215 234H41Z'
    Shape $white 'M26 77H230V201L211 219H44L26 201Z' 8
    Shape 'C2A894' 'M30 119H226V130H30Z M30 190L47 207H209L226 190V200L210 215H46L30 200Z'
    Shape 'FFFFFF' 'M35 183V131H125L99 145H48Z M181 131H209L136 205H107Z'
    Shape $blue 'M20 62L36 46H220L236 62V111L229 118H27L20 111Z' 11
    Shape '0050C9' 'M21 101H235V111L229 118H27L21 111Z'
    Shape 'B9FFFF' 'M20 62L36 46H220L236 62H220L212 56H40L29 68V97L20 103Z'
    Shape 'F5FFFF' 'M26 61L39 50H100L89 57H39L26 70Z'
    foreach($x in 69,187){
        Place $x 0
        Oval '132043' 0 77 23 15
        Shape $chrome 'M-15 30L-7 21H7L15 30V72L9 80H-9L-15 72Z' 8
        Shape 'FFFFFF' 'M-11 33L-6 25H7L11 31H-4L-7 70 -11 66Z'
        Shape '35415F' 'M7 42L14 34V72L8 79H-8L-14 72H7Z'
        $dc.Pop()
    }
    foreach($x in 63,193){
        Place $x 167
        Shape '58637B 243048' 'M-14 -25H13V-5H-14Z M-14 7H13V27H-14Z' 4 '34435A'
        Shape 'AFBBD0' 'M-14 -25H13V-20H-14Z M-14 7H13V12H-14Z'
        $dc.Pop()
    }
    GoldStar 128 163 1.13 -7
}

function DrawGift {
    # Glossy violet wrapping under a gold split bow.
    foreach($s in -1,1){
        Place 128 79 $s 0 1
        Shape $gold 'M-7 4C5 -28 51 -82 76 -49C103 -10 64 18 13 18Z' 13
        Shape 'A74005 E87300' 'M17 0Q50 -43 61 -35Q79 -10 17 0Z' 4 'A84308'
        Shape 'FFFABC' 'M4 -7C22 -36 56 -70 74 -49C52 -61 25 -23 4 -7Z'
        Shape 'FFFFFF' 'M30 -37Q53 -59 66 -51L58 -46Q47 -46 30 -37Z'
        $dc.Pop()
    }
    Shape $gold 'M102 57L113 47H143L154 57V92H102Z' 9
    Shape 'FFFAB7' 'M106 61L115 51H141L149 57H117L111 81Z'
    Shape $violet 'M33 113H223V220L209 234H47L33 220Z' 13
    Shape '5521AB' 'M33 129H223V151H33Z M33 208L47 219H208L223 207V220L209 234H47L33 220Z'
    Shape 'D6B8FF' 'M36 151H48V211L36 204Z M51 151H84L51 189Z M165 151H205L165 192Z'
    Shape '8351F5' 'M51 220H205L207 224H56Z'
    Shape $gold 'M102 119H154V234H102Z' 8
    Shape 'CF6400' 'M102 121H154V151H102Z M102 218H154V234H102Z'
    Shape 'FFFAC1' 'M106 151H116V211L106 217Z'
    Shape $violet 'M18 94L30 82H226L238 94V129L230 137H26L18 129Z' 12
    Shape 'FFEDFF' 'M18 94L30 82H226L238 94H227L219 91H35L26 100V124L18 130Z'
    Shape '5320B6' 'M18 122H238V129L230 137H26L18 129Z'
    Shape 'B782FF' 'M31 124H224L219 128H36Z'
    Shape $gold 'M96 82H160V137H96Z' 8
    Shape 'FFFBD2' 'M96 82H160V91H111L106 117 96 123Z'
    Shape 'EB7900' 'M96 122H160V137H96Z'
    Shape 'FFF6A0' 'M99 122H156V125H99Z'
    Glint 195 173 .83
}

function DrawLens {
    $eye='M14 126Q60 48 128 48Q196 48 242 126V135Q190 212 128 212Q66 212 14 135Z'
    Shape $metal $eye 12
    Shape '435270 243149' 'M14 126Q128 266 242 126V135Q190 212 128 212Q66 212 14 135Z'
    Shape $white 'M14 126Q60 48 128 48Q196 48 242 126Q188 201 128 201Q68 201 14 126Z' 7
    Shape 'C1AB9A' 'M19 126Q69 52 128 52Q187 52 237 126Q183 78 128 78Q73 78 19 126Z'
    Shape 'FFFFFF' 'M23 126Q71 58 128 58Q185 58 233 126Q184 78 128 78Q72 78 23 126Z'
    Shape 'DBBF9F' 'M27 136Q128 222 229 136Q129 257 27 136Z'
    Oval '0C2B5B 005DD3' 128 124 65 64 7
    Oval '0061F8 12BCFF 82F9FF' 128 126 56 55
    Shape 'D8FFFF' 'M80 134Q94 174 130 174Q164 174 179 134Q174 178 128 180Q92 180 80 134Z'
    Oval $ink 128 124 35 35
    Oval 'FFFFFF' 110 101 17 14
    Oval '98FAFF' 145 144 7 6
    Shape 'FFFFFF' 'M35 126L58 106V143Z'
}
function DrawShow_ui {
    DrawLens
    Glint 193 60 .92 $blue
}
function DrawHide_ui {
    DrawLens
    Shape 'FFFDF6 D6DFF1 8593AE' 'M33 52L52 33H62L223 194V204L204 223H194L33 62Z' 14
    Shape 'FFFFFF' 'M33 52L52 33H62L223 194 212 196 56 43 39 58Z'
    Shape '546682' 'M33 62L43 60 199 215 221 200 204 223H194Z'
}

function DrawCodex {
    # Hardbound field manual with a core clasp, corner guards and bookmark.
    Place 128 128 1 8
    Shape '12203C' 'M-90 -79Q-90 -102 -67 -102H83L94 -92V97L83 108H-67Q-90 108 -90 83Z' 12
    Shape $white 'M-85 55H84V93H-67Q-85 93 -85 79Z' 6
    Shape 'AB8E7D' 'M-71 76H83V81Z M-61 86H84V89Z'
    Shape $gold 'M12 59H51V115L32 103 12 115Z' 7
    Shape 'FFEF9B' 'M17 72H24V101L17 107Z'
    Shape $blue 'M-90 78V-79Q-90 -102 -67 -102H83L94 -92V55L84 65H-69Q-81 65 -90 78Z' 9
    Shape 'A2FCFF' 'M-85 54V-78Q-85 -97 -66 -97H81L89 -88H-66L-76 -80V47Z'
    Shape '0055C6' 'M-55 51H83L90 42V53L82 60H-55Z'
    Shape '1599FF 003FA8' 'M-89 69V-79Q-89 -100 -66 -100H-53V62H-69Q-83 62 -89 69Z' 6
    Shape '53DFFF' 'M-82 57V-81L-75 -91 -71 -93V52Z'
    foreach($y in -74,25){
        Place 0 $y
        Shape $chrome 'M-91 1L-82 -4H-52V12H-81L-91 17Z' 5
        Shape 'FFFFFF' 'M-89 2L-82 -2H-56V2H-81L-89 6Z'
        $dc.Pop()
    }
    Shape $chrome 'M53 -102H83L94 -92V-59H80L53 -84Z M94 23V55L84 65H53V49L80 23Z' 6
    Rivet 80 -87 .84
    Rivet 80 50 .84
    EnergyCore 18 -17 .54 0 $false
    $dc.Pop()
}

function DrawCodes {
    # Punched golden ticket. Perforations and barcode stay distinct from the book.
    Place 128 128 .91 -21
    $ticket='M-110 -55L-96 -69H96L110 -55V-23C83 -21 83 16 110 18V55L96 69H-96L-110 55V18C-83 16 -83 -21 -110 -23Z'
    Place 0 10
    Shape 'C36A06 8A3706' $ticket 13
    $dc.Pop()
    Shape $gold $ticket 10
    Shape 'FFFCC6' 'M-110 -55L-96 -69H96L110 -55 99 -53 90 -59H-90L-100 -49V-26L-110 -23Z'
    Shape 'DB6D00' 'M-110 55L-96 69H96L110 55 99 50 91 58H-91L-99 49Z'
    Shape 'FFFFFF' 'M-101 -55L-93 -63H-38L-49 -56Z'
    Shape 'FFED81' 'M-99 41L-10 -52H20L-82 54H-94Z'
    Shape '9A3805' 'M-85 -49H25V-43H-85Z M-85 44H25V50H-85Z'
    GoldStar -28 -1 1.13 8
    foreach($y in -56,-33,-10,13,36){
        Shape $ink "M35 $y h7 v13 h-7Z"
    }
    Shape '16203B' 'M54 -48H62V46H54Z M67 -48H72V46H67Z M78 -48H83V46H78Z'
    $dc.Pop()
    Glint 44 55 1
    Glint 214 194 .84
}

function DrawPlaytime {
    # A sports stopwatch with a gold elapsed sector.
    Place 124 145 .965 9
    Shape $metal 'M-14 -88V-116H14V-88Z M50 -71L74 -99 96 -80 72 -53Z' 9
    Shape $blue 'M58 -93L74 -111 105 -84 90 -67Z' 9
    Shape 'D4FFFF' 'M58 -93L74 -111 105 -84 98 -80 74 -101 63 -89Z'
    Shape $gold 'M-31 -120L-25 -127H25L31 -120V-103H-31Z' 10
    Shape 'FFFAD3' 'M-31 -120L-25 -127H25L31 -120H-20V-107H-31Z'
    Oval '27324A' 0 4 96 96 12
    Oval $chrome 0 -2 94 94 6
    Oval '09152D' 0 -2 81 81
    Oval 'FFFCF1 E6EFF8 ABC6EB' 0 -2 75 75
    Shape $gold 'M0 -2V-77A75 75 0 0 1 65 35Z'
    Shape 'FFFFFF' 'M-60 -38Q-43 -70 -12 -74V-8L-58 32Q-80 0 -60 -38Z'
    for($a=0;$a -lt 360;$a+=30){
        Place 0 -2 1 $a
        if($a%90 -eq 0){Shape '18233A' 'M-5 -72H5V-55H-5Z'}
        else {Shape '334363' 'M-3 -72H3V-63H-3Z'}
        $dc.Pop()
    }
    Shape $ink 'M-9 4L-12 -42 -4 -52 4 -47 9 -12 52 6 56 16 47 22Z' 5
    Oval $gold 0 -2 15 15 7
    Oval 'FFFDFC' -4 -7 6 5
    Shape 'FFFFFF' 'M-87 -21Q-75 -79 -16 -89L-24 -83Q-67 -70 -80 -27Z'
    $dc.Pop()
}

# A pause key set into a steel inset dial.
function DrawAfk {
    Oval $metal 128 136 110 109 13
    Oval $chrome 128 121 110 108 10
    Shape 'FFFFFF' 'M29 99Q52 12 146 20Q68 26 29 99Z'
    Oval '16243F 34537A' 128 122 92 90 8
    Oval '146AE6 38C8FF 91F6FF' 128 123 84 82
    Oval '19223A 344869' 128 121 74 73 5
    foreach($x in 99,157){
        Place $x 123
        Shape $white 'M-19 -43L-12 -51H12L19 -44V45L12 53H-12L-19 45Z' 10
        Shape $white 'M-19 -43L-12 -51H12L19 -44V45L12 53H-12L-19 45Z'
        Shape 'FFFFFF' 'M-19 -43L-12 -51H12L19 -44H-8L-12 -38V36L-19 43Z'
        Shape 'B39985' 'M-19 42H12V-35L19 -42V45L12 53H-12Z'
        $dc.Pop()
    }
    Rivet 128 22 1
    Rivet 128 220 1
}

# A hooked return arrow. The bright bevel keeps the head distinct at 24 px.
function DrawUndo {
    $arrow='M17 88L93 19Q103 11 103 27V58H153C266 58 266 232 151 232H52L40 220V180L52 169H151C185 169 185 121 151 121H103V153Q103 167 93 160L17 98Z'
    Shape $white $arrow 17
    Shape 'BDA78F' 'M18 93L93 144V112H154Q187 113 175 152Q179 121 151 121H103V153Q103 167 93 160L17 98Z'
    Shape 'BAA07F' 'M43 207L54 216H149Q216 216 233 151Q228 228 151 232H52L40 220Z'
    Shape 'FFFFFF' 'M22 88L93 23Q99 18 99 27V40L92 35L24 94Z M103 58H153Q214 58 230 118Q206 69 151 72H103Z M43 182L53 172H145L133 183Z'
    Shape $null $arrow 9
}
