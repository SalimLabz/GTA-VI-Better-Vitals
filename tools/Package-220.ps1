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
$fixture = Join-Path $root 'upgrade-fixture'
$target = Join-Path $fixture 'mods'
New-Item -ItemType Directory -Path $target -Force | Out-Null
Copy-Item -Path (Join-Path $payload '*') -Destination $target -Recurse
$assets = Join-Path $target 'BetterVitals'
$oldHash = (Get-FileHash -LiteralPath (Join-Path $target 'BetterVitals.asi')).Hash
foreach($n in @('radar_reader.exe','radar_renderer.exe')){Set-Content -LiteralPath (Join-Path $assets $n) -Value 'legacy test fixture'}
$Marker = 'bettervitals-install.json'
@{id='gta-vi-better-vitals';version='2.1.6';sha256=$oldHash} |
    ConvertTo-Json | Set-Content -LiteralPath (Join-Path $assets $Marker) -Encoding UTF8
Set-Content -LiteralPath (Join-Path $assets 'settings.ini') -Value "heartbeat=0`nverify_setting=kept`nauto_update=0`nradar_visual=0`nhud_toggle_key=33" -Encoding ASCII
Set-Content -LiteralPath (Join-Path $assets 'calibration.txt') -Value '12 100 100 5' -Encoding ASCII
Set-Content -LiteralPath (Join-Path $assets 'calibration-v22.txt') -Value '12 100 100 10' -Encoding ASCII
$oldV22=(Get-FileHash -LiteralPath (Join-Path $assets 'calibration-v22.txt')).Hash
Set-Content -LiteralPath (Join-Path $assets 'calibration-v221.txt') -Value '12 100 100 5 1' -Encoding ASCII
$oldV221=(Get-FileHash -LiteralPath (Join-Path $assets 'calibration-v221.txt')).Hash
Set-Content -LiteralPath (Join-Path $assets 'calibration-v229.txt') -Value '12 100 100 11 1' -Encoding ASCII
$oldV229=(Get-FileHash -LiteralPath (Join-Path $assets 'calibration-v229.txt')).Hash
Set-Content -LiteralPath (Join-Path $assets 'calibration-v2212.txt') -Value '12 100 100 11 1 50 50' -Encoding ASCII
$oldV2212=(Get-FileHash -LiteralPath (Join-Path $assets 'calibration-v2212.txt')).Hash
$oldCalibration = (Get-FileHash -LiteralPath (Join-Path $assets 'calibration.txt')).Hash
New-Item -ItemType File -Path (Join-Path $target 'ViceHook.dll') | Out-Null
Set-Content -LiteralPath (Join-Path $target 'unrelated.txt') -Value 'unchanged'
$binary = Join-Path $payload 'BetterVitals.asi'
Copy-Item -LiteralPath 'target/x86_64-pc-windows-msvc/release/better_vitals.dll' -Destination $binary -Force
$release = Get-Content -LiteralPath $manifest[0].FullName -Raw | ConvertFrom-Json
$release.version = '3.0.1'
$release.asi_sha256 = (Get-FileHash -LiteralPath $binary).Hash.ToLowerInvariant()
$release.files.'BetterVitals.asi' = $release.asi_sha256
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
# 4x atlas: one complete fill per region, with a fixed 4px right corner.
# Copy pixels, never blend two semitransparent rectangles. Two-pixel edge
# padding avoids sampling a neighboring region at fractional screen coordinates.
$widths=@(8,12,18,26,36,48,64,80,100,120)
function New-FillAtlas([string]$name,[string]$sourceName) {
 $src=[Drawing.Bitmap]::new((Join-Path $art ($sourceName+'.png')))
 $end=[Drawing.Bitmap]::new((Join-Path $art ($name+'.png')))
 $total=0;foreach($w in $widths){$total+=4*$w+4}
 $atlas=[Drawing.Bitmap]::new($total,72,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
 try {
  $start=2
  foreach($width in $widths) {
   $w=4*$width
   for($y=0;$y -lt 68;$y++) {
    $left=@();for($x=0;$x -lt 16;$x++){$left+= $src.GetPixel([Math]::Min($x,$src.Width-1),$y)}
    $center=$src.GetPixel([int][Math]::Floor($src.Width/2),$y)
    $right=@();for($x=0;$x -lt 16;$x++){$right+=$end.GetPixel($x,$y)}
    for($x=-2;$x -lt $w+2;$x++){
     $i=[Math]::Max(0,[Math]::Min($w-1,$x))
     $c=if($i -ge $w-16){$right[$i-$w+16]}elseif($i -lt 16){$left[$i]}else{$center}
     $atlas.SetPixel($start+$x,$y+2,$c)
    }
   }
   for($x=-2;$x -lt $w+2;$x++){
    $top=$atlas.GetPixel($start+$x,2);$bottom=$atlas.GetPixel($start+$x,69)
    $atlas.SetPixel($start+$x,0,$top);$atlas.SetPixel($start+$x,1,$top)
    $atlas.SetPixel($start+$x,70,$bottom);$atlas.SetPixel($start+$x,71,$bottom)
   }
   # The two center pixels at the former join must be identical.
   if($atlas.GetPixel($start+$w-17,36).ToArgb() -ne $atlas.GetPixel($start+$w-16,36).ToArgb()){throw "Fill atlas seam: $name / $width"}
   $start+=$w+4
  }
  $atlas.Save((Join-Path $art ($name+'_atlas.png')),[Drawing.Imaging.ImageFormat]::Png)
 } finally {$src.Dispose();$end.Dispose();$atlas.Dispose()}
}
foreach($name in $caps.Keys){if($name -notin @('focus_flash_right','boost_flash')){New-FillAtlas $name $caps[$name]}}
# Explicit transparent repaint marker for a HUD hide transition.
$empty=[Drawing.Bitmap]::new(4,4,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
try{$empty.Save((Join-Path $art 'clear_hud.png'),[Drawing.Imaging.ImageFormat]::Png)}finally{$empty.Dispose()}
# Package our existing HUD artwork as bounded straight-alpha BGRA tiles.
$renderNames=@('base','critical_fill','critical_icon','loss','notch','critical_join','loss_full','loss_join','boost_flash','boost_flash_join','health_icon','health_fill','health_join','health_bonus','health_bonus_join','health_loss_icon','health_gain_icon','stamina_icon','stamina_fill','stamina_join','stamina_bonus','stamina_bonus_join','stamina_loss_icon','stamina_gain_icon','focus_icon','focus_fill','focus_join','focus_bonus','focus_bonus_join','focus_loss_icon','focus_gain_icon','armor_track','armor_fill','gold_health_icon','gold_health_fill','gold_health_join','gold_health_bonus','gold_health_bonus_join','gold_health_gain_icon','gold_stamina_icon','gold_stamina_fill','gold_stamina_join','gold_stamina_bonus','gold_stamina_bonus_join','gold_stamina_gain_icon','gold_focus_icon','gold_focus_fill','gold_focus_join','gold_focus_bonus','gold_focus_bonus_join','gold_focus_gain_icon','armor_left','armor_body','armor_right','health_sweep_body','health_sweep_right','stamina_sweep_body','stamina_sweep_right','focus_sweep_body','focus_sweep_right','oxygen_fill','oxygen_icon','oxygen_loss_icon','oxygen_gain_icon','focus_flash_right','focus_normal_right','gold_focus_normal_right','focus_bonus_flash_right','health_normal_right','gold_health_normal_right','stamina_normal_right','gold_stamina_normal_right','oxygen_join','oxygen_right','critical_right','loss_atlas','health_bonus_atlas','stamina_bonus_atlas','focus_bonus_atlas','gold_health_bonus_atlas','gold_stamina_bonus_atlas','gold_focus_bonus_atlas','health_sweep_right_atlas','stamina_sweep_right_atlas','focus_sweep_right_atlas','focus_normal_right_atlas','gold_focus_normal_right_atlas','focus_bonus_flash_right_atlas','health_normal_right_atlas','gold_health_normal_right_atlas','stamina_normal_right_atlas','gold_stamina_normal_right_atlas','oxygen_right_atlas','critical_right_atlas')
$tileStream=[IO.File]::Open((Join-Path $art 'render-tiles.bin'),[IO.FileMode]::Create)
$tileWriter=[IO.BinaryWriter]::new($tileStream)
try {
 $tileWriter.Write([Text.Encoding]::ASCII.GetBytes('BVART003'))
 $tileWriter.Write([uint32]$renderNames.Count)
 foreach($name in $renderNames){
  $image=[Drawing.Bitmap]::new((Join-Path $art ($name+'.png')))
  try{
   $tileWriter.Write([uint32]$image.Width);$tileWriter.Write([uint32]$image.Height)
   $bounds=[Drawing.Rectangle]::new(0,0,$image.Width,$image.Height)
   $bits=$image.LockBits($bounds,[Drawing.Imaging.ImageLockMode]::ReadOnly,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
   try{
    $row=[byte[]]::new($image.Width*4)
    for($y=0;$y -lt $image.Height;$y++){
     [Runtime.InteropServices.Marshal]::Copy([IntPtr]::Add($bits.Scan0,$y*$bits.Stride),$row,0,$row.Length)
     $tileWriter.Write($row)
    }
   }finally{$image.UnlockBits($bits)}
  } finally {$image.Dispose()}
 }
}finally{$tileWriter.Dispose();$tileStream.Dispose()}
# Brand card and graphical arrow, identical to the approved preview.
$noticeCard=Join-Path $art 'notice-card.png'
$noticeArrow=Join-Path $art 'notice-arrow.png'
[IO.File]::WriteAllBytes($noticeCard,[Convert]::FromBase64String((Get-Content 'tools/NoticeCard.b64' -Raw)))
[IO.File]::WriteAllBytes($noticeArrow,[Convert]::FromBase64String((Get-Content 'tools/NoticeArrow.b64' -Raw)))
$approvedNotice=[Drawing.Bitmap]::new($noticeCard)
$noticeImage=[Drawing.Bitmap]::new(864,216,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
try{
 if($approvedNotice.Width -ne 1296 -or $approvedNotice.Height -ne 324){throw 'Invalid notice card dimensions'}
 # Retain exact approved PNG for installer / legacy rendering, and use a
 # two-times resolution canvas for the VISE renderer (under 1024 px wide).
 $noticeGraphics=[Drawing.Graphics]::FromImage($noticeImage)
 try{
  $noticeGraphics.CompositingMode=[Drawing.Drawing2D.CompositingMode]::SourceCopy
  $noticeGraphics.InterpolationMode=[Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $noticeGraphics.PixelOffsetMode=[Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  $noticeGraphics.Clear([Drawing.Color]::Transparent)
  $noticeGraphics.DrawImage($approvedNotice,0,0,864,216)
 }finally{$noticeGraphics.Dispose()}
 $noticeBounds=[Drawing.Rectangle]::new(0,0,$noticeImage.Width,$noticeImage.Height)
 $noticeBits=$noticeImage.LockBits($noticeBounds,[Drawing.Imaging.ImageLockMode]::ReadOnly,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
 try{
  $noticeStream=[IO.File]::Open((Join-Path $art 'notice-card.rgba'),[IO.FileMode]::Create)
  try{
   $row=[byte[]]::new($noticeImage.Width*4)
   for($y=0;$y -lt $noticeImage.Height;$y++){
    [Runtime.InteropServices.Marshal]::Copy([IntPtr]::Add($noticeBits.Scan0,$y*$noticeBits.Stride),$row,0,$row.Length)
    for($i=0;$i -lt $row.Length;$i+=4){$blue=$row[$i];$row[$i]=$row[$i+2];$row[$i+2]=$blue}
    $noticeStream.Write($row,0,$row.Length)
   }
  }finally{$noticeStream.Dispose()}
 }finally{$noticeImage.UnlockBits($noticeBits)}
}finally{$noticeImage.Dispose();$approvedNotice.Dispose()}
# No external HUD runtime files, including accidental copies from the seed.
foreach($n in @('radar_reader.exe','radar_renderer.exe')){
    $old=Join-Path $art $n
    if(Test-Path -LiteralPath $old){Remove-Item -LiteralPath $old -Force}
    $release.files.PSObject.Properties.Remove("BetterVitals/$n")
}
Copy-Item -LiteralPath 'THIRD-PARTY-NOTICES.txt' -Destination (Join-Path $art 'THIRD-PARTY-NOTICES.txt')
Copy-Item -LiteralPath 'tools/AutoUpdate.ps1' -Destination (Join-Path $art 'AutoUpdate.ps1')
Copy-Item -LiteralPath 'tools/Manager-220.ps1' -Destination (Join-Path $art 'UpdateManager.ps1')
Copy-Item -LiteralPath 'tools/Manager-220.ps1' -Destination (Join-Path $package 'Manage-Better-Vitals.ps1') -Force
foreach ($f in Get-ChildItem -LiteralPath $payload -Recurse -File) {
    $key=$f.FullName.Substring($payload.Length+1).Replace('\','/')
    $hash=(Get-FileHash -LiteralPath $f.FullName).Hash.ToLowerInvariant()
    $release.files | Add-Member -NotePropertyName $key -NotePropertyValue $hash -Force
}

$release | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $manifest[0].FullName -Encoding UTF8

$notes = @'
Better Vitals 3.0.1 for Windows
Extract the entire archive, close GTA VI and its launcher, and run Better Vitals Setup.exe.
Select the folder containing ViceHook.dll. Previous files, settings and calibration are preserved.
Keep the minimap enabled and disable native Player Vitals under Settings > Interface > Player / Vehicle Status.
Underwater oxygen temporarily replaces stamina and stays visible until it refills after surfacing.
Automatic updates and native radar tracking are built in. Automatic updates apply after the game closes.
HUD icons use alpha-aware antialiasing in the VISE renderer. Bonus reserves have animated boundaries; the branded update notification uses a graphical arrow.
HUD visibility follows gameplay and the minimap automatically. Focus calibration is automatic. No mod keyboard shortcuts.
See the official GitHub release for full release notes.
'@
Get-ChildItem -LiteralPath $package -File | Where-Object { $_.Name -match '^(READ.?ME|LISEZ.?MOI)' } | Remove-Item -Force
Set-Content -LiteralPath (Join-Path $package 'READ-ME-3.0.1.txt') -Value $notes -Encoding UTF8

$env:LOCALAPPDATA = $fixture
. (Join-Path $package 'Manage-Better-Vitals.ps1')
$verified = Read-Package $package
# Simulate extraction of an Internet-marked archive onto NTFS.
foreach($n in @('AutoUpdate.ps1','UpdateManager.ps1')){Set-Content -LiteralPath (Join-Path $art $n) -Stream Zone.Identifier -Value "`[ZoneTransfer`]`nZoneId=3"}
$info = Inspect $target
if (!$info.Owned -or $info.Version -ne '2.1.6' -or (Get-Heartbeat $info)) {
    throw 'The simulated 2.1.6 install is not recognized or heartbeat preference is incorrect.'
}
# Exercise actual Windows sharing violations before the upgrade.
$lockPath=Join-Path $assets 'settings.ini'
$held=[IO.File]::Open($lockPath,[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
try {
    if(!(Get-UpdateBlocker $info)){throw 'Exclusive Windows file lock was not detected.'}
    $timedOut=$false
    try {Wait-UpdateReady $info '' -TimeoutSeconds 1 -PollMilliseconds 50}
    catch {
        if($_.Exception.Message -like 'Files did not become available*'){$timedOut=$true}else{throw}
    }
    if(!$timedOut){throw 'Updater failed to time out on locked file.'}
    if((Inspect $target).Version -ne '2.1.6'){throw 'Blocked updater modified installed version.'}
}finally{$held.Dispose()}
Wait-UpdateReady $info '' -TimeoutSeconds 3 -PollMilliseconds 50
$restartGuard=$false
try {Wait-UpdateReady $info ((Get-Process -Id $PID).ProcessName) -TimeoutSeconds 1}
catch {if($_.Exception.Message -like 'Game runner restarted*'){$restartGuard=$true}else{throw}}
if(!$restartGuard){throw 'Running-game guard failed.'}
Write-Host 'Windows exclusive lock, timeout, release and runner restart checks passed.'
# Simulate a transient lock at transaction entry; only a verified original
# fingerprint permits the retry, which performs the real installation.
$realInstall=(Get-Command Apply-Install -CommandType Function).ScriptBlock
$script:attempts=0
function Apply-Install($Info,[string]$Source,$Release,[bool]$Heartbeat){
    $script:attempts++
    if($script:attempts -eq 1){throw ([IO.IOException]::new('Simulated sharing violation',-2147024864))}
    & $realInstall $Info $Source $Release $Heartbeat
}
try {Apply-AutoInstall $info $package $verified '' {param($message) Write-Host $message}}
finally {Set-Item -Path Function:Apply-Install -Value $realInstall}
if($script:attempts -ne 2){throw 'Verified rollback retry did not execute exactly twice.'}
Write-Host 'Sharing violation retry with full installation fingerprint passed.'

$after = Inspect $target
$settings = Get-Content -LiteralPath (Join-Path $assets 'settings.ini') -Raw
if (!$after.Owned -or $after.Version -ne '3.0.1' -or (Get-Heartbeat $after) -or $settings -notmatch 'verify_setting=kept') {
    throw 'The upgrade did not retain the installation or settings.'
}
if ((Get-FileHash -LiteralPath (Join-Path $assets 'calibration.txt')).Hash -ne $oldCalibration) {
    throw 'The upgrade did not retain calibration.'
}
if ((Get-FileHash -LiteralPath (Join-Path $assets 'calibration-v22.txt')).Hash -ne $oldV22) { throw '2.2 calibration was not retained.' }
if ((Get-FileHash -LiteralPath (Join-Path $assets 'calibration-v221.txt')).Hash -ne $oldV221) { throw '2.2.1 calibration was not retained.' }
if ((Get-FileHash -LiteralPath (Join-Path $assets 'calibration-v229.txt')).Hash -ne $oldV229) { throw '2.2.9 calibration was not retained.' }
if ((Get-FileHash -LiteralPath (Join-Path $assets 'calibration-v2212.txt')).Hash -ne $oldV2212) { throw 'Rank calibration was not retained.' }
if ((Get-FileHash -LiteralPath (Join-Path $target 'BetterVitals.asi')).Hash -ine $verified.asi_sha256) {
    throw 'The upgraded binary did not match the manifest.'
}
$backup = @(Get-ChildItem -LiteralPath (Join-Path $fixture 'BetterVitals-Backups') -Filter 'BetterVitals.asi' -Recurse -File)
if ($backup.Count -ne 1 -or (Get-FileHash -LiteralPath $backup[0].FullName).Hash -ne $oldHash) {
    throw 'The previous binary was not backed up.'
}
if ((Get-Content -LiteralPath (Join-Path $target 'unrelated.txt')) -ne 'unchanged') {
    throw 'The upgrade affected an unrelated file.'
}
if (Test-Path -LiteralPath (Join-Path $assets 'radar_renderer.exe')) {throw 'Legacy renderer retained'}
if (Test-Path -LiteralPath (Join-Path $assets 'radar_reader.exe')) {throw 'Legacy radar reader retained'}
if (!(Test-Path -LiteralPath (Join-Path $assets 'AutoUpdate.ps1'))) {throw 'Missing updater'}
if (!(Test-Path -LiteralPath (Join-Path $assets 'UpdateManager.ps1'))) {throw 'Missing update manager'}
foreach($n in @('AutoUpdate.ps1','UpdateManager.ps1')){
    $sp=Join-Path $assets $n
    if(Get-Item -LiteralPath $sp -Stream Zone.Identifier -ErrorAction SilentlyContinue){throw "Internet mark carried into verified install: $n"}
    if((Get-FileHash -LiteralPath $sp).Hash -ine $verified.files.PSObject.Properties["BetterVitals/$n"].Value){throw "Installed script checksum changed: $n"}
    # Keep release payload free of test marks.
    Unblock-File -LiteralPath (Join-Path $art $n)
}
Write-Host 'Verified Internet-marked scripts installed without Zone.Identifier.'
# Verify PowerShell syntax on the actual Windows runner.
foreach ($f in @('tools/AutoUpdate.ps1','tools/Manager-220.ps1')) {
    $tokens=$null;$errors=$null
    [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $root $f),[ref]$tokens,[ref]$errors)|Out-Null
    if($errors.Count){throw ($errors|Out-String)}
}
Write-Host '2.1.6 -> 3.0.1 upgrade verified: binary, backup, calibration, settings, updater scripts.'
if($settings -notmatch 'auto_update=1' -or $settings -match 'radar_visual=' -or $settings -match 'hud_toggle_key'){throw 'Mandatory feature migration failed'}
if(!(Test-InstallVersion '2.1.6' '3.0.1') -or (Test-InstallVersion '3.1.0' '3.0.1')){throw 'Migration version guard failed'}
# Manual package: exactly two visible entries. The old updater continues to
# receive its canonical root manifest and payload in its separate technical ZIP.
$manual=Join-Path $root 'manual-layout'
$resources=Join-Path $manual 'Resources'
New-Item -ItemType Directory -Path $resources -Force|Out-Null
Copy-Item -LiteralPath $manifest[0].FullName -Destination (Join-Path $resources 'release.json')
Copy-Item -LiteralPath $payload -Destination (Join-Path $resources 'payload') -Recurse
$setup=Join-Path $manual 'Better Vitals Setup.exe'
Copy-Item -LiteralPath 'target/x86_64-pc-windows-msvc/release/setup.exe' -Destination $setup
$manualRelease=Read-Package $resources
if($manualRelease.asi_sha256 -ne $verified.asi_sha256){throw 'Manual and updater payload mismatch'}
# Real installer backend in a separate Windows PowerShell process.
@{id='gta-vi-better-vitals';version='2.1.6';sha256=$verified.asi_sha256} |
    ConvertTo-Json | Set-Content -LiteralPath (Join-Path $assets $Marker) -Encoding UTF8
$upgradeOutput=@(& powershell.exe -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File (Join-Path $root 'tools/SetupBackend.ps1') -Root $resources -Target $target)
if($LASTEXITCODE -ne 0 -or $upgradeOutput -notcontains 'BVINSTALL UPDATE 2.1.6'){throw 'Graphical installer backend migration or update status failed'}
Write-Host ($upgradeOutput -join [Environment]::NewLine)
if((Inspect $target).Version -ne '3.0.1' -or (Get-Heartbeat (Inspect $target))){throw 'GUI migration did not preserve settings'}
if((Get-FileHash -LiteralPath (Join-Path $assets 'calibration-v2212.txt')).Hash -ne $oldV2212){throw 'GUI migration lost calibration'}
if((Get-Content -LiteralPath (Join-Path $assets 'update-notice.txt') -Raw).Trim() -ne '2.1.6 3.0.1'){throw 'GUI migration notification missing'}
$fresh=Join-Path $fixture 'fresh mods'
New-Item -ItemType Directory -Path $fresh | Out-Null
New-Item -ItemType File -Path (Join-Path $fresh 'ViceHook.dll') | Out-Null
$freshOutput=@(& powershell.exe -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File (Join-Path $root 'tools/SetupBackend.ps1') -Root $resources -Target $fresh)
if($LASTEXITCODE -ne 0 -or (Inspect $fresh).Version -ne '3.0.1' -or $freshOutput -notcontains 'BVINSTALL FRESH'){throw 'Fresh GUI install or status failed'}
Write-Host ($freshOutput -join [Environment]::NewLine)
$repairOutput=@(& powershell.exe -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File (Join-Path $root 'tools/SetupBackend.ps1') -Root $resources -Target $fresh)
if($LASTEXITCODE -ne 0 -or $repairOutput -notcontains 'BVINSTALL REPAIR'){throw 'Same-version repair status failed'}
Write-Host ($repairOutput -join [Environment]::NewLine)
# Uninstall must preserve unrelated files and save owned files in a backup.
Set-Content -LiteralPath (Join-Path $fresh 'another-mod.txt') -Value 'must remain'
$previousBackups=@(Get-ChildItem -LiteralPath (Join-Path $fixture 'BetterVitals-Backups') -Directory | Select-Object -ExpandProperty FullName)
$removed=@(& powershell.exe -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File (Join-Path $root 'tools/SetupBackend.ps1') -Root $resources -Target $fresh -Operation Uninstall)
if($LASTEXITCODE -ne 0 -or $removed -notcontains 'BVINSTALL REMOVED' -or (Inspect $fresh).Owned -or (Test-Path -LiteralPath (Join-Path $fresh 'BetterVitals.asi')) -or (Test-Path -LiteralPath (Join-Path $fresh 'BetterVitals'))){throw 'GUI uninstall failed'}
if((Get-Content -LiteralPath (Join-Path $fresh 'another-mod.txt')) -ne 'must remain' -or !(Test-Path -LiteralPath (Join-Path $fresh 'ViceHook.dll'))){throw 'Uninstall affected unrelated files'}
$newBackups=@(Get-ChildItem -LiteralPath (Join-Path $fixture 'BetterVitals-Backups') -Directory | Where-Object {$previousBackups -notcontains $_.FullName})
$uninstallBackup=@($newBackups | ForEach-Object {Get-ChildItem -LiteralPath $_.FullName -Filter 'BetterVitals.asi' -Recurse -File} | Where-Object {(Get-FileHash -LiteralPath $_.FullName).Hash -ieq $verified.asi_sha256})
if(!$uninstallBackup.Count){throw 'Uninstall backup missing'}
# Reject uninstall in a clean target.
$refused=@(& powershell.exe -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File (Join-Path $root 'tools/SetupBackend.ps1') -Root $resources -Target $fresh -Operation Uninstall 2>$null)
if($LASTEXITCODE -eq 0){throw 'Uninstall accepted a fresh directory'}
# Protected collision is rejected.
New-Item -ItemType Directory -Path (Join-Path $fresh 'BetterVitals') -Force|Out-Null
Set-Content -LiteralPath (Join-Path $fresh 'BetterVitals/other.txt') -Value 'protected'
$refused=@(& powershell.exe -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File (Join-Path $root 'tools/SetupBackend.ps1') -Root $resources -Target $fresh -Operation Uninstall 2>$null)
if($LASTEXITCODE -eq 0 -or (Get-Content -LiteralPath (Join-Path $fresh 'BetterVitals/other.txt')) -ne 'protected'){throw 'Uninstall did not protect unknown files'}
Write-Host 'GUI uninstall: backup, no unrelated modifications, fresh and conflict rejection passed.'
$gui=Start-Process -FilePath $setup -ArgumentList '--selftest' -Wait -PassThru
if($gui.ExitCode -ne 0){throw ('Graphical installer UI self-test failed: '+$gui.ExitCode)}
Write-Host 'GUI backend fresh installation, migration, repair, uninstall, bilingual UI verified.'

New-Item -ItemType Directory -Path 'delivery' | Out-Null
Copy-Item -LiteralPath 'RELEASE-NOTES.md' -Destination 'delivery/RELEASE-NOTES.md'
# Legacy updater checks the root release.json/payload; no extra launcher files.
$update=Join-Path $root 'update-layout'
New-Item -ItemType Directory -Path $update|Out-Null
Copy-Item -LiteralPath $manifest[0].FullName -Destination (Join-Path $update 'release.json')
Copy-Item -LiteralPath $payload -Destination (Join-Path $update 'payload') -Recurse
$updateZip='GTA-VI-Better-Vitals-3.0.1-Windows.zip'
$manualZip='GTA-VI-Better-Vitals-3.0.1-Setup.zip'
Compress-Archive -Path (Join-Path $update '*') -DestinationPath "delivery/$updateZip"
Compress-Archive -Path (Join-Path $manual '*') -DestinationPath "delivery/$manualZip"
foreach($zip in @($updateZip,$manualZip)){
 $sha=(Get-FileHash -LiteralPath "delivery/$zip").Hash.ToLowerInvariant()
 Set-Content -LiteralPath "delivery/$zip.sha256" -Value "$sha  $zip" -Encoding ASCII
}
Expand-Archive -LiteralPath "delivery/$manualZip" -DestinationPath 'manual-zip-check'
$entries=@(Get-ChildItem -LiteralPath 'manual-zip-check' -Force | Select-Object -ExpandProperty Name)
if($entries.Count -ne 2 -or $entries -notcontains 'Resources' -or $entries -notcontains 'Better Vitals Setup.exe'){throw 'Manual ZIP top level is not clean'}
if((Read-Package (Join-Path $root 'manual-zip-check/Resources')).asi_sha256 -ne $verified.asi_sha256){throw 'Manual ZIP verification failed'}
Expand-Archive -LiteralPath "delivery/$updateZip" -DestinationPath 'update-zip-check'
if((Read-Package (Join-Path $root 'update-zip-check')).asi_sha256 -ne $verified.asi_sha256){throw 'Legacy updater ZIP verification failed'}
Write-Host 'Manual ZIP only Setup.exe and Resources; legacy updater root verified.'

# All assertions succeeded. Expected uninstall refusals returned nonzero.
exit 0

