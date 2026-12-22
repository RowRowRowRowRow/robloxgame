# Run with Windows PowerShell. WPF path coordinates use a 256-unit canvas.
# -TopBar updates only the menu exports in ../../final/.
param([switch]$TopBar, [switch]$Afk, [switch]$Undo, [switch]$Abilities, [switch]$Bomb)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationCore,WindowsBase
$ink='080F22'
$gold='FFF39A FFD23F FFA609'
$bronze='DE7805 A84308'
$white='FFFCF5 F2EBDD E7CEB3'
$blue='88FAFF 38C8FF 0075F9'
$steel='78849E 414B5B 252C38'
function Paint($s) {
    if ($s -is [System.Windows.Media.Brush]) {return $s}
    if (!$s) {return $null}
    $c=$s.Split(' ')
    if ($c.Length -eq 1) {return [System.Windows.Media.SolidColorBrush]::new([System.Windows.Media.Color]"#$s")}
    $b=[System.Windows.Media.LinearGradientBrush]::new()
    $b.EndPoint=[System.Windows.Point]::new(.72,1)
    for($i=0;$i -lt $c.Length;$i++){
        $b.GradientStops.Add([System.Windows.Media.GradientStop]::new([System.Windows.Media.Color]("#"+$c[$i]),$i/($c.Length-1)))
    }
    return $b
}
function Shape($fill,$path,$width=0,$edge=$ink) {
    $pen=$null
    if($width){
        $pen=[System.Windows.Media.Pen]::new((Paint $edge),$width)
        $pen.LineJoin='Round'
        $pen.StartLineCap=$pen.EndLineCap='Round'
    }
    $dc.DrawGeometry((Paint $fill),$pen,[System.Windows.Media.Geometry]::Parse($path))
}
function Oval($fill,$x,$y,$rx,$ry,$width=0,$edge=$ink){
    Shape $fill "M$($x-$rx) $y a$rx $ry 0 1 0 $($rx*2) 0 a$rx $ry 0 1 0 $(-2*$rx) 0Z" $width $edge
}
function DrawDash {
    foreach($line in @('M16 76 L87 73 102 79 95 90 27 87Z','M22 117 L112 111 122 120 110 132 34 129Z','M14 161 L82 156 91 163 78 172 24 171Z')){
        Shape $blue $line 10
        Shape $blue $line
    }
    Shape 'EDFFFF' 'M16 76L87 73 90 77 27 80Z M22 117L108 111 107 116 40 121Z M14 161L82 156 79 160 26 165Z'
    $face='M84 46 L130 46 139 52 171 119 169 129 95 206 86 210 39 210 36 201 109 123 78 54Z'
    foreach($dx in @(0,70)){
        $dc.PushTransform([System.Windows.Media.TranslateTransform]::new($dx,0))
        Shape '897472' $face 13
        Shape 'C6AB9B 746062 504654' $face
        Shape 'D7BFA9' 'M109 123L119 124 45 206 36 201Z'
        Shape 'FFFFFF F2EBDD FFFCF4 E4CEBA' 'M84 46L130 46 163 119 86 200 36 201 109 123 78 54Z'
        Shape 'FFFFFF' 'M84 46H130L122 56H92L122 124 109 123 78 54Z'
        Shape 'FFFFFF FFF9EB F4DFBE' 'M109 123L122 124 57 191 36 201Z'
        Shape 'E5D0B5 B59886 886D68' 'M122 56L130 46 163 119 147 119Z'
        Shape 'FFFEF5' 'M147 119H163L86 200 79 189Z'
        Shape 'FFF3DD D6BBA7 A88977' 'M36 201L57 191 79 189 86 200Z'
        Shape 'AF9283 79605C 544754' 'M163 119L171 119 169 129 95 206 86 210 86 200Z'
        Shape 'C2AA9A 6C5651' 'M130 46L139 52 171 119H163Z'
        Shape 'FFFFFF' 'M111 100L135 90 140 102 116 112Z M65 179L98 143 112 142 85 169Z'
        Shape 'F8E6CE' 'M147 119H163L155 128 141 126Z'
        $dc.Pop()
    }
}
function DrawLock {
    $dc.PushTransform([System.Windows.Media.TranslateTransform]::new(0,8))
    $loop='M68 131 V91 C68 10 188 10 188 91 V131'
    Shape '' $loop 48
    Shape '' $loop 35 '8996AD E3EFFF 6D7C98 343D58 A1AEC6 45526D 1C243E'
    Shape '' 'M57 89V79Q59 40 99 27' 5 'B2BEDD E0E8F8'
    Shape 'B1BED0 43536E' 'M51 72L69 72V97H51Z'
    Shape '' 'M54 98V91C54 1 190 -5 201 79' 3 'ECF3FF'
    Shape '' 'M79 102V91 C79 25 199 17 199 91V110' 8 '3B445A'
    Shape 'E7EDFF' 'M58 68 Q65 43 89 30 L96 38 Q78 50 72 70Z'
    Shape 'FFFFFF' 'M60 61Q68 42 86 33L89 38Q72 49 66 63Z'
    Shape '222A3D' 'M50 92H86V115H50Z M170 92H206V115H170Z'
    $body='M39 121L54 106H202L217 121V210L201 226H55L39 210Z'
    Shape $white $body 13
    Shape 'BEA997 746765' $body
    Shape 'E1CBBA' 'M39 121L54 106H202L217 121 206 129H49V205L39 210Z'
    Shape 'FFFEF8' 'M39 121L54 106H202L192 117H60L49 129 49 204 39 210Z'
    Shape 'FFFEF7 E9D9C5 FFFCF1 F2EBDD D1B9A8' 'M49 129L60 117H194L206 129V201L195 212H60L49 201Z'
    Shape '70FFFFFF' 'M49 172L106 117H146L56 206 49 201Z M150 117H165L70 212H60Z'
    Shape 'FFFDF9 EBD4BB AE9181' 'M49 201L60 212H195L206 201V191L190 200H64L49 187Z'
    Shape 'A48C83 715D61' 'M217 121V210L202 200V130Z'
    Shape 'DABEA4' 'M194 117L202 106 217 121 202 130Z'
    Shape 'FFF9EA' 'M49 129L60 117H194L198 121H62L53 130V199L49 201Z'
    Shape 'E3CCB7 A9897B' 'M60 212H195L206 201 217 210 201 226H55Z'
    Shape 'B69983 8B736F 6D585E' 'M55 226H201L195 212H60Z'
    Shape 'D0B299' 'M39 210L49 201 60 212 55 226Z'
    Shape 'FFF7DF' 'M59 211H196L192 214H63Z'
    foreach($x in @(65,190)){
        Rivet $x 138 1.03
    }
    $hole='M116 166 A23 23 0 1 1 140 166 L146 190 142 194H114L110 190Z'
    Shape '151B25' $hole 14 'FFFFFB FFECCF FFFFFF'
    Shape '151B25' $hole 8 '93746A C5A897 624F54'
    Shape '060D1C 31384B' $hole
    Shape '495064' 'M117 183L122 167 119 188H140L142 191H114Z'
    $dc.Pop()
}
function Badge {
    Shape $bronze 'M128 74L174 101V155L128 182 82 155V101Z' 9 'FFF195'
    Shape 'FFDD46 E47900' 'M128 74L174 101V155L128 182 82 155V101Z' 5 'B65704'
    Shape 'FFFBC2 FFB800' 'M128 79L169 103 156 111 128 95 100 111 87 103Z'
    Shape 'B74F00' 'M128 163L157 146V110L128 93 99 110V146Z'
    Shape 'FFFBD0 FFE859 FFA900' 'M128 105L151 118V143L128 156 105 143V118Z'
    Shape 'FFFFFF' 'M108 120L127 109 134 113 113 133 108 132Z'
}
function DrawCoin {
    $dc.PushTransform([System.Windows.Media.RotateTransform]::new(19,128,128))
    $dc.PushTransform([System.Windows.Media.TranslateTransform]::new(-9,-2))
    Oval $bronze 147 128 89 104 13
    Oval $gold 126 128 89 104 13
    Oval 'FFDE39 FFFF6D FF9F00 FFDE39 D96507 963807' 147 128 89 104
    foreach($a in @(-72,-54,-36,-18,0,18,36,54,72)){
        $dc.PushTransform([System.Windows.Media.RotateTransform]::new($a,147,128))
        Shape 'AD4B08' 'M201 127L236 127V131H201Z'
        Shape 'FFBE14' 'M201 124L236 124V127H201Z'
        $dc.Pop()
    }
    Oval $gold 126 128 89 104 4 '9D4309'
    Oval 'FFFEE6 FFDB32 FFAB04 FFF586 FFB504 F27900' 124 126 86 101
    Oval 'B84600 F28D05 FFC627 FFF8B0' 126 128 74 88
    Oval 'FF9700 FFD12E FFF07C FFBB03 F59904' 128 132 69 82
    $dc.PushClip([System.Windows.Media.EllipseGeometry]::new([System.Windows.Point]::new(128,132),69,82))
    Shape '79FFFFD6 20FFFBC3' 'M31 131L142 3H195L49 196Z M58 201L203 26V50Z'
    $dc.Pop()
    Shape 'FFFB9A FFFFFF FFB20C' 'M40 145Q39 189 94 218Q56 207 43 170Z M180 50Q212 75 210 122L205 132Q208 84 180 50Z'
    Shape 'FFFFFF' 'M182 189Q173 211 139 218L147 211Q168 205 182 189Z'
    Shape 'FFFFFF' 'M47 99 Q56 54 96 38 Q103 37 101 44 Q70 59 54 100 Q49 107 47 99Z'
    Shape 'FFF9BD' 'M199 141 Q194 190 151 212 L158 215 Q200 188 205 140Z'
    $dc.PushTransform([System.Windows.Media.TranslateTransform]::new(14,0))
    $dc.PushTransform([System.Windows.Media.ScaleTransform]::new(.88,1))
    Badge
    $dc.Pop()
    $dc.Pop()
    $dc.Pop()
    $dc.Pop()
}
function DrawGoal {
    Oval '361D20' 128 145 93 93 12
    Oval '9F3C06 FF9E01 FFEA45' 128 145 66 66 4 '151B25'
    foreach($i in 0..9){
        $dc.PushTransform([System.Windows.Media.RotateTransform]::new(($i*36),128,145))
        Shape 'ED8800 A84209' 'M103 56 Q128 48 153 56 L155 62 147 86 141 90 Q128 87 115 90 L109 86 101 62Z' 4
        Shape $gold 'M103 56 Q128 48 153 56 L145 79 Q128 75 111 79Z'
        Shape 'FFF9BA' 'M103 56 Q128 48 153 56 L149 59 Q128 54 108 60 L111 79Z'
        Shape 'FFBA0A' 'M111 79Q128 75 145 79 L141 84 Q128 82 115 84Z'
        $dc.Pop()
    }
    Shape 'FFDF31' 'M128 92 L137 128 174 105 150 139 190 147 150 155 176 186 139 164 128 205 118 164 80 185 105 155 66 147 105 139 85 108 118 129Z'
    Shape 'FFFFCB FFFD70' 'M128 99 L137 132 174 105 143 142 184 147 143 153 166 180 134 160 128 199 121 160 88 179 111 153 72 147 111 141 93 116 122 133Z'
    Shape 'FFFFFF' 'M128 118L134 138 154 129 139 145 164 148 137 152 147 166 131 157 128 184 123 157 110 166 118 152 93 147 118 143 105 129 123 138Z'
    $arrow='M65 28L75 16H88L128 43 168 16H181L191 28V49L128 98 65 49Z'
    Shape '0048C4' $arrow 12
    Shape $blue 'M65 28L75 16H88L128 43 168 16H181L191 28 128 81Z'
    Shape 'D1FFFF' 'M65 28L75 16H88L128 43 168 16H181L128 56 82 22Z'
    Shape '0385FF' 'M128 56L181 16 191 28 128 81Z'
    Shape '63ECFF' 'M65 28L128 74 191 28 191 36 128 86 65 36Z'
}
function DrawWin {
    foreach($side in @(1,-1)){
        $dc.PushTransform([System.Windows.Media.ScaleTransform]::new($side,1,128,0))
        $handle='M82 59H36L29 67Q30 120 92 134'
        Shape '' $handle 31
        Shape '' $handle 19 'FFE97C FFB005 D46100'
        Shape '' 'M73 53H35L23 65 Q25 104 62 118' 4 'FFF8C4'
        Shape '' 'M73 66H39L36 71Q39 107 85 124' 4 'B24D02'
        $dc.Pop()
    }
    Shape $steel 'M77 195H179L190 205V214L198 219V232H58V219L66 214V205Z' 12
    Shape '8994AA' 'M66 205L77 195H179L190 205Z'
    Shape '262D40' 'M66 214H190L198 219H58Z'
    Shape '4C566F' 'M58 219H198V223H58Z'
    Shape 'A9B3C6' 'M77 195L90 195 85 205H66Z M58 219L66 214H82L77 219Z'
    Shape '171D30' 'M167 205H190V214H167Z M176 223H198V232H176Z'
    Shape $gold 'M108 140H148L141 162Q141 179 166 185V196H90V185Q115 179 115 162Z' 10
    Shape 'BC5404' 'M108 140H148L141 162 144 172 132 167 113 164Z'
    Shape 'FFFAAD' 'M118 165L124 166 118 181 99 185Q114 177 118 165Z'
    Shape 'D77800' 'M90 190H166V196H90Z'
    $cup='M59 38H197L190 98Q186 141 136 155H120Q70 141 66 98Z'
    Shape $gold $cup 12
    Shape 'F19200 BE4C01' 'M175 43L197 38 190 98Q186 141 136 155H120Q82 141 73 119Q107 146 143 127Q167 115 175 43Z'
    Shape 'FFB300' 'M184 62L190 62 184 98Q180 123 155 136Q174 120 178 97Z'
    Shape 'FFF7A7' 'M69 56L88 56 92 103Q94 123 111 138Q82 126 77 99Z'
    Shape 'FFFFFF' 'M73 67Q77 60 85 65L86 87Q81 98 76 91Z'
    Shape 'DA6C00' 'M62 47H195L193 60H64Z'
    Shape $gold 'M53 32L61 24H195L203 32V47L197 51H59L53 47Z' 9
    Shape 'FFFBC4' 'M53 32L61 24H195L203 32Z'
    Shape 'D87400' 'M53 43H203V47L197 51H59L53 47Z'
    Shape 'FFFFFF' 'M68 28H112L103 34H63Z'
    Shape 'FFFAAD' 'M114 154L142 154 141 158H115Z'
    Shape 'FFF3A4' 'M109 209H147L151 213V222L147 226H109L105 222V213Z' 3
    Shape $gold 'M109 212H147V222H109Z'
    $dc.PushTransform([System.Windows.Media.TranslateTransform]::new(65.28,36))
    $dc.PushTransform([System.Windows.Media.ScaleTransform]::new(.49,.49))
    Badge
    $dc.Pop()
    $dc.Pop()
}
function RenderIcon($name){
    $visual=[System.Windows.Media.DrawingVisual]::new()
    $dc=$visual.RenderOpen()
    $dc.PushTransform([System.Windows.Media.ScaleTransform]::new(4,4))
    & "Draw$name"
    $dc.Pop()
    $dc.Close()
    $bmp=[System.Windows.Media.Imaging.RenderTargetBitmap]::new(1024,1024,96,96,[System.Windows.Media.PixelFormats]::Pbgra32)
    $bmp.Render($visual)
    return $bmp
}
function SaveBitmap($bmp,$name){
    $encoder=[System.Windows.Media.Imaging.PngBitmapEncoder]::new()
    $encoder.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($bmp))
    $stream=[IO.File]::Create((Join-Path $PSScriptRoot "$name.png"))
    try {$encoder.Save($stream)} finally {$stream.Dispose()}
}

. "$PSScriptRoot/parts.ps1"
. "$PSScriptRoot/icons.ps1"

# Group by meaning. Each row is centred so both members of a pair of
# related groups (match/progression and modes/awards) fit on one line.
$rows=@(
    ('core','swing','parry','blink'),
    ('bash','grapple','shockwave','blink'),
    ('ko','steal','relay','level','quest','reward'),
    ('locker','practice','settings','stats','skins'),
    ('mode_ffa','mode_2teams','mode_4teams','mvp','finisher','kaboom'),
    ('dash','lock','coin','goal','win')
)
function ResizeIcon($icon,$size){
    $ratio=$size/$icon.PixelWidth
    return [System.Windows.Media.Imaging.TransformedBitmap]::new($icon,[System.Windows.Media.ScaleTransform]::new($ratio,$ratio))
}
if ($Bomb) {
    # Every icon that shows the bomb, with the v3 bomb (bomb.png, from art/scripts/bomb_icon.py) in place of the drawn core.
    $bombArt=[System.Windows.Media.Imaging.BitmapFrame]::Create([Uri](Join-Path $PSScriptRoot 'bomb.png'),'None','OnLoad')
    function EnergyCore([double]$x,[double]$y,[double]$s=1,$angle=0,$fuse=$true){
        if ($angle -gt 0) { $s*=.93; $y+=9 }   # Steal: room for the tail under the top edge
        if (!$fuse) { $y+=26*$s; $s*=.78 }   # small bombs: centre the ball and tail together
        Place $x $y $s $angle
        $dc.DrawImage($bombArt,[System.Windows.Rect]::new(-160,-200,324,324))   # the ball's centre on 0,0
        $dc.Pop()
    }
    . "$PSScriptRoot/topbar.ps1"
    foreach ($name in 'bash','steal','relay','mode_4teams','finisher','codex') {
        SaveBitmap (ResizeIcon (RenderIcon $name) 256) "../../final/$name"
    }
    return
}
if ($Abilities) {
    . "$PSScriptRoot/abilities.ps1"
    foreach ($name in 'rewind','barricade','pad','tether','slick','throw','mine') {
        SaveBitmap (ResizeIcon (RenderIcon $name) 256) "../../final/$name"
    }
    return
}
if ($Undo) {
    . "$PSScriptRoot/topbar.ps1"
    SaveBitmap (ResizeIcon (RenderIcon 'undo') 256) "../../final/undo"
    return
}
if ($Afk) {
    . "$PSScriptRoot/topbar.ps1"
    SaveBitmap (ResizeIcon (RenderIcon 'afk') 256) "../../final/afk"
    return
}
if ($TopBar) {
    . "$PSScriptRoot/topbar.ps1"
    foreach ($name in 'calendar','gift','hide_ui','show_ui','codex','codes','playtime') {
        SaveBitmap (ResizeIcon (RenderIcon $name) 256) "../../final/$name"
    }
    return
}
$sheet=[System.Windows.Media.DrawingVisual]::new()
[System.Windows.Media.RenderOptions]::SetBitmapScalingMode($sheet,'HighQuality')
$canvas=$sheet.RenderOpen()
$w=1008
$h=1296
$canvas.DrawRectangle((Paint '252C38'),$null,[System.Windows.Rect]::new(0,0,$w,$h))
$face=[System.Windows.Media.Typeface]::new('Segoe UI Semibold')
for($r=0;$r -lt $rows.Count;$r++){
    $x=($w-162*($rows[$r].Count-1))/2
    $y=216*$r+6
    foreach($name in $rows[$r]){
        $caption=$name
        if($r -eq 0){
            $ref=[IO.Path]::GetFullPath("$PSScriptRoot/../../256/$name.png")
            $icon=[System.Windows.Media.Imaging.BitmapFrame]::Create([Uri]$ref)
            $caption="ForgeGUI / $name"
        }else{
            $icon=ResizeIcon (RenderIcon $name) 512
            SaveBitmap $icon $name
        }
        foreach($size in 128,40){
            $top=if($size -eq 128){$y}else{$y+134}
            $canvas.DrawImage((ResizeIcon $icon $size),[System.Windows.Rect]::new(($x-$size/2),$top,$size,$size))
        }
        $label=[System.Windows.Media.FormattedText]::new($caption,[Globalization.CultureInfo]::InvariantCulture,'LeftToRight',$face,13,(Paint 'BFCBDF'),1.0)
        $canvas.DrawText($label,[System.Windows.Point]::new(($x-$label.Width/2),($y+179)))
        $x+=162
    }
}
$canvas.Close()
$preview=[System.Windows.Media.Imaging.RenderTargetBitmap]::new($w,$h,96,96,[System.Windows.Media.PixelFormats]::Pbgra32)
$preview.Render($sheet)
SaveBitmap $preview sheet
