$ErrorActionPreference = 'Stop'
$root = (Get-Location).Path
$seedHash = '1e7ac969b62a896286e605767702d51679f22c60603b69f615a80eb1cb194eef'
if ((Get-FileHash -LiteralPath 'seed.zip').Hash -ine $seedHash) {
    throw 'The verified 2.0.0 installer archive has changed.'
}
Expand-Archive -LiteralPath 'seed.zip' -DestinationPath 'seed'
$manifest = @(Get-ChildItem -LiteralPath 'seed' -Filter 'release.json' -Recurse -File)
if ($manifest.Count -ne 1) { throw 'Expected a single release manifest.' }
$package = $manifest[0].Directory.FullName
$payload = Join-Path $package 'payload'
# Keep the original geometry and alpha channel. Reduce saturation by 20%.
Add-Type -AssemblyName System.Drawing
$art = Join-Path $payload 'BetterVitals'
$tiles = @(Get-ChildItem -LiteralPath $art -Filter '*.png' -File | Where-Object {
    $_.BaseName -match '^(gold_)?(health|stamina|focus)_(fill|join|bonus|bonus_join|sweep_body|sweep_right)$|^armor_(fill|left|body|right)$'
})
if ($tiles.Count -lt 20) { throw 'Expected original bar textures' }
foreach ($tile in $tiles) {
    $bmp = [Drawing.Bitmap]::new($tile.FullName)
    $out = [Drawing.Bitmap]::new($bmp.Width,$bmp.Height,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
    try {
        for ($y=0; $y -lt $bmp.Height; $y++) {
            for ($x=0; $x -lt $bmp.Width; $x++) {
                $c=$bmp.GetPixel($x,$y); $l=0.2126*$c.R+0.7152*$c.G+0.0722*$c.B
                $out.SetPixel($x,$y,[Drawing.Color]::FromArgb($c.A,[int](0.8*$c.R+0.2*$l),[int](0.8*$c.G+0.2*$l),[int](0.8*$c.B+0.2*$l)))
            }
        }
        $out.Save(($tile.FullName+'.tmp'),[Drawing.Imaging.ImageFormat]::Png)
    } finally { $bmp.Dispose();$out.Dispose() }
    Move-Item -LiteralPath ($tile.FullName+'.tmp') -Destination $tile.FullName -Force
}
# Retain the original darker bonus palette (same 20% desaturation as the normal fill).
foreach ($tile in ($tiles | Where-Object { $_.BaseName -match '_bonus(_join)?$' })) {
    $referenceName = $tile.BaseName -replace '_bonus_join$','_join' -replace '_bonus$','_fill'
    $normal=[Drawing.Bitmap]::new((Join-Path $art ($referenceName+'.png')))
    $bonus=[Drawing.Bitmap]::new($tile.FullName)
    try{
        $r=$normal.GetPixel([int]($normal.Width/2),[int]($normal.Height/2))
        $c=$bonus.GetPixel(0,[int]($bonus.Height/2))
        $nl=0.2126*$r.R+0.7152*$r.G+0.0722*$r.B
        $bl=0.2126*$c.R+0.7152*$c.G+0.0722*$c.B
        if($bl -ge $nl){throw "Expected darker bonus: $($tile.Name)"}
        Write-Host "Darker bonus verified: $($tile.Name)"
    }finally{$normal.Dispose();$bonus.Dispose()}
}
# Two 6.75-pixel opposing notches at 1080p, with a 3.5-pixel transparent gap.
# Dark outline and pale inner stroke for visibility on light and dark colors.
$notch=Join-Path $art 'notch.png'
$mark=[Drawing.Bitmap]::new(8,68,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
try{
    for($y=0;$y -lt 68;$y++){
        $d=[Math]::Min($y,67-$y)
        if($d -ge 27){continue}
        $taper=if($d -ge 25){(27-$d)/3.0}else{1.0}
        for($x=0;$x -lt 8;$x++){
            $c=if($x -le 3){[Drawing.Color]::FromArgb([int](204*$taper),28,36,39)}
               elseif($x -le 6){[Drawing.Color]::FromArgb([int](220*$taper),231,239,235)}
               else{[Drawing.Color]::FromArgb([int](125*$taper),186,199,196)}
            $mark.SetPixel($x,$y,$c)
        }
    }
    for($y=27;$y -lt 41;$y++){for($x=0;$x -lt 8;$x++){if($mark.GetPixel($x,$y).A -ne 0){throw 'Notch center must remain transparent'}}}
    if($mark.GetPixel(5,20).A -lt 180 -or $mark.GetPixel(5,47).A -lt 180){throw 'Notches too short'}
    $mark.Save(($notch+'.tmp'),[Drawing.Imaging.ImageFormat]::Png)
}finally{$mark.Dispose()}
Move-Item -LiteralPath ($notch+'.tmp') -Destination $notch -Force
Write-Host 'Notches verified: two extended strokes, transparent center.'

# Oxygen occupies stamina's original slot, preserving its original alpha.
# Approved glacier-blue vertical palette: #A2DCF1 -> #639FBE.
foreach($source in @('stamina_fill','stamina_join')){
 $st=[Drawing.Bitmap]::new((Join-Path $art ($source+'.png')))
 $ob=[Drawing.Bitmap]::new($st.Width,$st.Height,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
 try{
  for($y=0;$y -lt $st.Height;$y++){
   $t=$y/[Math]::Max(1,$st.Height-1)
   for($x=0;$x -lt $st.Width;$x++){
    $c=$st.GetPixel($x,$y)
    $ob.SetPixel($x,$y,[Drawing.Color]::FromArgb($c.A,[int](162-63*$t),[int](220-61*$t),[int](241-51*$t)))
   }
  }
  $ob.Save((Join-Path $art (($source -replace 'stamina','oxygen')+'.png')),[Drawing.Imaging.ImageFormat]::Png)
 }finally{$st.Dispose();$ob.Dispose()}
}
# Refined, symmetric lung silhouette using the approved original vector.
foreach($variant in @(@{name='oxygen_icon';rgb=@(238,250,255)},@{name='oxygen_loss_icon';rgb=@(250,104,120)},@{name='oxygen_gain_icon';rgb=@(168,222,244)})){
 $oi=[Drawing.Bitmap]::new(128,128,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
 $og=[Drawing.Graphics]::FromImage($oi)
 $outline=[Drawing.Pen]::new([Drawing.Color]::FromArgb(245,40,53,68),2.8)
 $color=[Drawing.Color]::FromArgb(255,$variant.rgb[0],$variant.rgb[1],$variant.rgb[2])
 $brush=[Drawing.SolidBrush]::new($color)
 $air=[Drawing.Pen]::new($color,3.4)
 $airOutline=[Drawing.Pen]::new([Drawing.Color]::FromArgb(245,40,53,68),6.4)
 $path=[Drawing.Drawing2D.GraphicsPath]::new()
 $mirror=[Drawing.Drawing2D.Matrix]::new(-1,0,0,1,64,0)
 $right=$null
 try{
  $og.SmoothingMode=[Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $og.ScaleTransform(2,2)
  $outline.LineJoin=[Drawing.Drawing2D.LineJoin]::Round
  foreach($pen in @($air,$airOutline)){$pen.StartCap=[Drawing.Drawing2D.LineCap]::Round;$pen.EndCap=[Drawing.Drawing2D.LineCap]::Round;$pen.LineJoin=[Drawing.Drawing2D.LineJoin]::Round}
  $path.StartFigure()
  $path.AddBezier(26,14,22,9,16,15,12,23)
  $path.AddBezier(12,23,5,32,5,47,8,52)
  $path.AddBezier(8,52,12,57,21,54,26,48)
  $path.AddBezier(26,48,29,44,28,35,28,29)
  $path.AddBezier(28,29,28,21,29,16,26,14)
  $path.CloseFigure()
  $right=$path.Clone();$right.Transform($mirror);$path.AddPath($right,$false)
  $og.FillPath($brush,$path);$og.DrawPath($outline,$path)
  foreach($pen in @($airOutline,$air)){
   $og.DrawLines($pen,[Drawing.PointF[]]@([Drawing.PointF]::new(32,7),[Drawing.PointF]::new(32,24),[Drawing.PointF]::new(24,30)))
   $og.DrawLine($pen,32,24,40,30)
  }
  $oi.Save((Join-Path $art ($variant.name+'.png')),[Drawing.Imaging.ImageFormat]::Png)
 }finally{if($right){$right.Dispose()};$mirror.Dispose();$path.Dispose();$airOutline.Dispose();$air.Dispose();$brush.Dispose();$outline.Dispose();$og.Dispose();$oi.Dispose()}
}
# Common 4px right corner. Each shape comes from a flat join so the
# terminal slice and full bar share exactly the same gradient and mask.
function Set-MeterEnd([string]$name,[string]$sourceName,[int]$fullWidth=0){
 $src=[Drawing.Bitmap]::new((Join-Path $art ($sourceName+'.png')))
 $ow=if($fullWidth -gt 0){4*$fullWidth}else{16};$oh=68;$radius=4.0
 $out=[Drawing.Bitmap]::new($ow,$oh,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
 try{
  for($y=0;$y -lt $oh;$y++){
   for($x=0;$x -lt $ow;$x++){
    $srcX=if($fullWidth -gt 0){[int][Math]::Min($src.Width-1,[Math]::Floor($x*$src.Width/$ow))}else{[int][Math]::Floor($src.Width/2)}
    $srcY=[int][Math]::Min($src.Height-1,[Math]::Floor($y*$src.Height/$oh))
    $c=$src.GetPixel($srcX,$srcY);$coverage=0.0
    foreach($sy in @(0.125,0.375,0.625,0.875)){foreach($sx in @(0.125,0.375,0.625,0.875)){
     $right=($ow-$x-$sx)/4.0;$edge=[Math]::Min(($y+$sy)/4.0,($oh-$y-$sy)/4.0)
     if($right -ge $radius -or $edge -ge $radius -or (($radius-$right)*($radius-$right)+($radius-$edge)*($radius-$edge) -le $radius*$radius)){$coverage+=0.0625}
    }}
    $out.SetPixel($x,$y,[Drawing.Color]::FromArgb([int]($c.A*$coverage),$c.R,$c.G,$c.B))
   }
  }
  $out.Save((Join-Path $art ($name+'.tmp')),[Drawing.Imaging.ImageFormat]::Png)
 }finally{$src.Dispose();$out.Dispose()}
 Move-Item -LiteralPath (Join-Path $art ($name+'.tmp')) -Destination (Join-Path $art ($name+'.png')) -Force
}
$caps=@{}
foreach($n in @('health','stamina','focus','gold_health','gold_stamina','gold_focus')){
 $w=if($n -match 'health$'){119}else{89}
 Set-MeterEnd ($n+'_fill') ($n+'_join') $w
 Set-MeterEnd ($n+'_normal_right') ($n+'_join');$caps[($n+'_normal_right')]=($n+'_join')
 Set-MeterEnd ($n+'_bonus') ($n+'_bonus_join');$caps[($n+'_bonus')]=($n+'_bonus_join')
}
foreach($n in @('health','stamina','focus')){Set-MeterEnd ($n+'_sweep_right') ($n+'_sweep_body');$caps[($n+'_sweep_right')]=($n+'_sweep_body')}
Set-MeterEnd 'oxygen_fill' 'oxygen_join' 89
$extraCaps=@{oxygen_right='oxygen_join';focus_flash_right='boost_flash_join';focus_bonus_flash_right='boost_flash_join';boost_flash='boost_flash_join';loss='loss_join';critical_right='critical_join'}
foreach($n in $extraCaps.Keys){Set-MeterEnd $n $extraCaps[$n];$caps[$n]=$extraCaps[$n]}
foreach($n in $caps.Keys){
 $bmp=[Drawing.Bitmap]::new((Join-Path $art ($n+'.png')))
 try{
  if($bmp.Width -ne 16 -or $bmp.GetPixel(15,0).A -gt 10 -or $bmp.GetPixel(15,67).A -gt 10 -or $bmp.GetPixel(15,34).A -lt 100 -or $bmp.GetPixel(0,0).A -lt 100){throw "Meter cap mask invalid: $n"}
 }finally{$bmp.Dispose()}
}
$renderer = (Resolve-Path 'target/x86_64-pc-windows-msvc/release/radar_renderer.exe').Path
$rendererTest=Start-Process -FilePath $renderer -ArgumentList @('--selftest', ('"'+$art+'"')) -Wait -PassThru
if($rendererTest.ExitCode -ne 0){throw ('Renderer self-test failed: '+$rendererTest.ExitCode)}
Write-Host 'Independent renderer self-test passed (visibility, debounce, alpha, all 75 artwork files).'
