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
$Marker = 'bettervitals-install.json'
@{id='gta-vi-better-vitals';version='2.1.4';sha256=$oldHash} |
    ConvertTo-Json | Set-Content -LiteralPath (Join-Path $assets $Marker) -Encoding UTF8
Set-Content -LiteralPath (Join-Path $assets 'settings.ini') -Value "heartbeat=0`nverify_setting=kept`nauto_update=0`nradar_visual=0" -Encoding ASCII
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
$release.version = '2.1.5'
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

# Oxygen occupies stamina's original slot; derive its silhouette from the
# existing original stamina texture and replace only its tint.
$st=[Drawing.Bitmap]::new((Join-Path $art 'stamina_fill.png'))
$ob=[Drawing.Bitmap]::new($st.Width,$st.Height,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
try{
 for($y=0;$y -lt $st.Height;$y++){
  for($x=0;$x -lt $st.Width;$x++){
   $c=$st.GetPixel($x,$y);$l=(0.2126*$c.R+0.7152*$c.G+0.0722*$c.B)/255.0
   $v=0.65+0.35*$l
   $ob.SetPixel($x,$y,[Drawing.Color]::FromArgb($c.A,[int](119*$v),[int](216*$v),[int](255*$v)))
  }
 }
 $ob.Save((Join-Path $art 'oxygen_fill.png'),[Drawing.Imaging.ImageFormat]::Png)
}finally{$st.Dispose();$ob.Dispose()}
# Original outlined, two-lobe lung pictogram with a central airway.
foreach($variant in @(@{name='oxygen_icon';rgb=@(240,250,255)},@{name='oxygen_loss_icon';rgb=@(255,66,79)},@{name='oxygen_gain_icon';rgb=@(124,219,255)})){
 $oi=[Drawing.Bitmap]::new(76,76,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
 $og=[Drawing.Graphics]::FromImage($oi)
 $outline=[Drawing.Pen]::new([Drawing.Color]::FromArgb(245,26,41,52),4.0)
 $color=[Drawing.Color]::FromArgb(255,$variant.rgb[0],$variant.rgb[1],$variant.rgb[2])
 $brush=[Drawing.SolidBrush]::new($color)
 $air=[Drawing.Pen]::new($color,4.0)
 $path=[Drawing.Drawing2D.GraphicsPath]::new()
 try{
  $og.SmoothingMode=[Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $outline.LineJoin=[Drawing.Drawing2D.LineJoin]::Round
  $air.StartCap=[Drawing.Drawing2D.LineCap]::Round;$air.EndCap=[Drawing.Drawing2D.LineCap]::Round
  $path.StartFigure()
  $path.AddBezier(31,20,20,12,8,35,8,52)
  $path.AddBezier(8,52,7,65,21,65,30,57)
  $path.AddBezier(30,57,34,53,33,33,31,20)
  $path.CloseFigure()
  $path.StartFigure()
  $path.AddBezier(45,20,56,12,68,35,68,52)
  $path.AddBezier(68,52,69,65,55,65,46,57)
  $path.AddBezier(46,57,42,53,43,33,45,20)
  $path.CloseFigure()
  $og.FillPath($brush,$path);$og.DrawPath($outline,$path)
  $og.DrawLine($air,38,10,38,31);$og.DrawLine($air,38,31,30,37);$og.DrawLine($air,38,31,46,37)
  $oi.Save((Join-Path $art ($variant.name+'.png')),[Drawing.Imaging.ImageFormat]::Png)
 }finally{$path.Dispose();$air.Dispose();$brush.Dispose();$outline.Dispose();$og.Dispose();$oi.Dispose()}
}
# Correct the rightmost focus corner in every normal/gold/bonus state.
# Preserve existing alpha, gradients and borders; apply a 3.5px radius.
function Set-FocusRound([string]$name,[double]$logicalWidth,[string]$sourceName=''){
 if(!$sourceName){$sourceName=$name}
 $p=Join-Path $art ($sourceName+'.png')
 $bmp=[Drawing.Bitmap]::new($p)
 $capOnly=$logicalWidth -lt 10
 $ow=if($capOnly){16}else{$bmp.Width}
 $oh=if($capOnly){68}else{$bmp.Height}
 $out=[Drawing.Bitmap]::new($ow,$oh,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
 try{
  $radius=[Math]::Min(3.5,$logicalWidth)
  for($y=0;$y -lt $oh;$y++){
   for($x=0;$x -lt $ow;$x++){
    $srcX=if($capOnly){[int][Math]::Floor($bmp.Width/2)}else{$x}
    $srcY=[int][Math]::Min($bmp.Height-1,[Math]::Floor($y*$bmp.Height/$oh))
    $c=$bmp.GetPixel($srcX,$srcY)
    $coverage=0.0
    foreach($sy in @(0.25,0.75)){foreach($sx in @(0.25,0.75)){
     $right=$logicalWidth-($x+$sx)*$logicalWidth/$ow
     $edge=[Math]::Min(($y+$sy)*17.0/$oh,17.0-($y+$sy)*17.0/$oh)
     if($right -ge $radius -or $edge -ge $radius -or (($radius-$right)*($radius-$right)+($radius-$edge)*($radius-$edge) -le $radius*$radius)){$coverage+=0.25}
    }}
    $out.SetPixel($x,$y,[Drawing.Color]::FromArgb([int]($c.A*$coverage),$c.R,$c.G,$c.B))
   }
  }
  $out.Save((Join-Path $art ($name+'.tmp')),[Drawing.Imaging.ImageFormat]::Png)
 }finally{$bmp.Dispose();$out.Dispose()}
 Move-Item -LiteralPath (Join-Path $art ($name+'.tmp')) -Destination (Join-Path $art ($name+'.png')) -Force
}
foreach($n in @('focus_fill','gold_focus_fill')){Set-FocusRound $n 89}
foreach($n in @('focus_bonus','gold_focus_bonus','focus_sweep_right')){Set-FocusRound $n 3.5}
Set-FocusRound 'focus_flash_right' 3.5 'boost_flash'
# Confirm each rightmost corner is transparent and the body still exists.
foreach($n in @('focus_fill','gold_focus_fill','focus_bonus','gold_focus_bonus','focus_sweep_right','focus_flash_right')){
 $bmp=[Drawing.Bitmap]::new((Join-Path $art ($n+'.png')))
 try{if($bmp.GetPixel($bmp.Width-1,0).A -gt 40 -or $bmp.GetPixel($bmp.Width-1,$bmp.Height-1).A -gt 40){throw "Unrounded focus right corner: $n"}}finally{$bmp.Dispose()}
}
Copy-Item -LiteralPath 'target/x86_64-pc-windows-msvc/release/radar_reader.exe' -Destination (Join-Path $art 'radar_reader.exe')
Copy-Item -LiteralPath 'target/x86_64-pc-windows-msvc/release/radar_renderer.exe' -Destination (Join-Path $art 'radar_renderer.exe')
$rendererTest=Start-Process -FilePath (Join-Path $art 'radar_renderer.exe') -ArgumentList @('--selftest', ('"'+$art+'"')) -Wait -PassThru
if($rendererTest.ExitCode -ne 0){throw ('Renderer self-test failed: '+$rendererTest.ExitCode)}
Write-Host 'Independent renderer self-test passed (visibility, debounce, alpha, all 65 artwork files).'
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
Better Vitals 2.1.5 for Windows
Extract the entire archive, close GTA VI and its launcher, and run Better Vitals Setup.exe.
Select the folder containing ViceHook.dll. Previous files, settings and calibration are preserved.
Keep the minimap enabled and disable native Player Vitals under Settings > Interface > Player / Vehicle Status.
Underwater oxygen temporarily replaces stamina and stays visible until it refills after surfacing.
Automatic updates and visual radar tracking are built in. Automatic updates apply after the game closes.
Page Up toggles the HUD (hud_toggle_key=0 in settings.ini disables it); Page Down confirms full unboosted focus for the current character.
See CHANGELOG.md for the full release notes.
'@
Get-ChildItem -LiteralPath $package -File | Where-Object { $_.Name -match '^(READ.?ME|LISEZ.?MOI)' } | Remove-Item -Force
Set-Content -LiteralPath (Join-Path $package 'READ-ME-2.1.5.txt') -Value $notes -Encoding UTF8

$env:LOCALAPPDATA = $fixture
. (Join-Path $package 'Manage-Better-Vitals.ps1')
$verified = Read-Package $package
# Simulate extraction of an Internet-marked archive onto NTFS.
foreach($n in @('AutoUpdate.ps1','UpdateManager.ps1')){Set-Content -LiteralPath (Join-Path $art $n) -Stream Zone.Identifier -Value "`[ZoneTransfer`]`nZoneId=3"}
$info = Inspect $target
if (!$info.Owned -or $info.Version -ne '2.1.4' -or (Get-Heartbeat $info)) {
    throw 'The simulated 2.1.4 install is not recognized or heartbeat preference is incorrect.'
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
    if((Inspect $target).Version -ne '2.1.4'){throw 'Blocked updater modified installed version.'}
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
if (!$after.Owned -or $after.Version -ne '2.1.5' -or (Get-Heartbeat $after) -or $settings -notmatch 'verify_setting=kept') {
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
if (!(Test-Path -LiteralPath (Join-Path $assets 'radar_renderer.exe'))) {throw 'Missing independent renderer'}
if (!(Test-Path -LiteralPath (Join-Path $assets 'radar_reader.exe'))) {throw 'Missing visual radar helper'}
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
Write-Host '2.1.4 -> 2.1.5 upgrade verified: binary, backup, calibration, settings, updater scripts.'
if($settings -notmatch 'auto_update=1' -or $settings -notmatch 'radar_visual=1'){throw 'Mandatory feature migration failed'}
if(!(Test-InstallVersion '2.1.4' '2.1.5') -or (Test-InstallVersion '2.3.0' '2.1.5')){throw 'Migration version guard failed'}
# Real installer backend in a separate Windows PowerShell process.
@{id='gta-vi-better-vitals';version='2.1.4';sha256=$verified.asi_sha256} |
    ConvertTo-Json | Set-Content -LiteralPath (Join-Path $assets $Marker) -Encoding UTF8
$upgradeOutput=@(& powershell.exe -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File (Join-Path $root 'tools/SetupBackend.ps1') -Root $package -Target $target)
if($LASTEXITCODE -ne 0 -or $upgradeOutput -notcontains 'BVINSTALL UPDATE 2.1.4'){throw 'Graphical installer backend migration or update status failed'}
Write-Host ($upgradeOutput -join [Environment]::NewLine)
if((Inspect $target).Version -ne '2.1.5' -or (Get-Heartbeat (Inspect $target))){throw 'GUI migration did not preserve settings'}
if((Get-FileHash -LiteralPath (Join-Path $assets 'calibration-v2212.txt')).Hash -ne $oldV2212){throw 'GUI migration lost calibration'}
if((Get-Content -LiteralPath (Join-Path $assets 'update-notice.txt') -Raw).Trim() -ne '2.1.4 2.1.5'){throw 'GUI migration notification missing'}
$fresh=Join-Path $fixture 'fresh mods'
New-Item -ItemType Directory -Path $fresh | Out-Null
New-Item -ItemType File -Path (Join-Path $fresh 'ViceHook.dll') | Out-Null
$freshOutput=@(& powershell.exe -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File (Join-Path $root 'tools/SetupBackend.ps1') -Root $package -Target $fresh)
if($LASTEXITCODE -ne 0 -or (Inspect $fresh).Version -ne '2.1.5' -or $freshOutput -notcontains 'BVINSTALL FRESH'){throw 'Fresh GUI install or status failed'}
Write-Host ($freshOutput -join [Environment]::NewLine)
$repairOutput=@(& powershell.exe -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File (Join-Path $root 'tools/SetupBackend.ps1') -Root $package -Target $fresh)
if($LASTEXITCODE -ne 0 -or $repairOutput -notcontains 'BVINSTALL REPAIR'){throw 'Same-version repair status failed'}
Write-Host ($repairOutput -join [Environment]::NewLine)
$setup=Join-Path $package 'Better Vitals Setup.exe'
Copy-Item -LiteralPath 'target/x86_64-pc-windows-msvc/release/setup.exe' -Destination $setup
$gui=Start-Process -FilePath $setup -ArgumentList '--selftest' -Wait -PassThru
if($gui.ExitCode -ne 0){throw 'Graphical installer UI self-test failed'}
Get-ChildItem -LiteralPath $package -Filter 'Install*.cmd' | ForEach-Object {
    Set-Content -LiteralPath $_.FullName -Encoding ASCII -Value @('@echo off','start "" "%~dp0Better Vitals Setup.exe"')
}
Copy-Item -LiteralPath 'CHANGELOG.md' -Destination $package -Force
Write-Host 'GUI backend fresh installation, migration, preserved calibration and bilingual UI verified.'

New-Item -ItemType Directory -Path 'delivery' | Out-Null
Copy-Item -LiteralPath 'RELEASE-NOTES.md' -Destination 'delivery/RELEASE-NOTES.md'
$zip = 'GTA-VI-Better-Vitals-2.1.5-Windows.zip'
Compress-Archive -Path (Join-Path $package '*') -DestinationPath "delivery/$zip"
$sha = (Get-FileHash -LiteralPath "delivery/$zip").Hash.ToLowerInvariant()
Set-Content -LiteralPath "delivery/$zip.sha256" -Value "$sha  $zip" -Encoding ASCII

