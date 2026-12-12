param($out,$cols,$w,$h,[string[]]$files)
Add-Type -AssemblyName System.Drawing
$rows=[int][math]::Ceiling($files.Count/$cols)
$heights=@(0)*$rows
for($i=0;$i -lt $files.Count;$i++){
    $im=[Drawing.Image]::FromFile((Resolve-Path $files[$i]).Path)
    $row=[math]::Floor($i/$cols)
    $heights[$row]=[math]::Max([int]$heights[$row],[int][math]::Min([double]$h,($w*$im.Height/$im.Width)))
    $im.Dispose()
}
$bmp=[Drawing.Bitmap]::new(($cols*$w+12),[int](($heights | Measure-Object -Sum).Sum+$rows*62))
$g=[Drawing.Graphics]::FromImage($bmp)
$g.Clear([Drawing.Color]::FromArgb(20,23,30))
$g.InterpolationMode='HighQualityBicubic'
$g.TextRenderingHint='AntiAliasGridFit'
$font=[Drawing.Font]::new('Arial',18,[Drawing.FontStyle]::Bold)
$names='CONTESTANT','HAMMER GRIP','BOMB CARRY','GAUNTLETS','DISTANCE'
$y=0
for($i=0;$i -lt $files.Count;$i++){
    $im=[Drawing.Image]::FromFile((Resolve-Path $files[$i]).Path)
    $row=[int][math]::Floor($i/$cols)
    $x=[int](($i%$cols)*($w+12))
    $s=[math]::Min($w/$im.Width,$h/$im.Height)
    $tag=if($out -like '*before_after_v2.jpg'){if($x){'V2'}else{'V1'}}elseif($x){'FINAL'}else{'DRAFT'}
    $g.DrawString(($tag+'    /    '+$names[$row]),$font,[Drawing.Brushes]::White,($x+24),($y+16))
    $g.DrawImage($im,$x,($y+62),[int]($s*$im.Width),[int]($s*$im.Height))
    $im.Dispose()
    if(($i+1)%$cols -eq 0){$y+=$heights[$row]+62}
}
$bmp.Save((Join-Path $PWD $out),[Drawing.Imaging.ImageFormat]::Jpeg)
$font.Dispose()
$g.Dispose()
$bmp.Dispose()
