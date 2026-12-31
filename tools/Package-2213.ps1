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
@{id='gta-vi-better-vitals';version='2.2.12';sha256=$oldHash} |
    ConvertTo-Json | Set-Content -LiteralPath (Join-Path $assets $Marker) -Encoding UTF8
Set-Content -LiteralPath (Join-Path $assets 'settings.ini') -Value "heartbeat=0`nverify_setting=kept" -Encoding ASCII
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
$release.version = '2.2.13'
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
# Bonus has to be visually LIGHTER than the normal reserve even on a dark
# scene. Use the normal tile's RGB as the reference and preserve the bonus
# geometry; scale interior alpha to the same maximum as the normal artwork.
foreach ($tile in ($tiles | Where-Object { $_.BaseName -match '_bonus(_join)?$' })) {
    $referenceName = $tile.BaseName -replace '_bonus_join$','_join' -replace '_bonus$','_fill'
    $normal = [Drawing.Bitmap]::new((Join-Path $art ($referenceName+'.png')))
    $bonus = [Drawing.Bitmap]::new($tile.FullName)
    $out = [Drawing.Bitmap]::new($bonus.Width,$bonus.Height,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
    try {
        $na=0; $ba=0
        for ($y=0; $y -lt $normal.Height; $y++) {for ($x=0; $x -lt $normal.Width; $x++) {
            $na=[Math]::Max($na,[int]($normal.GetPixel($x,$y).A))
        }}
        for ($y=0; $y -lt $bonus.Height; $y++) {for ($x=0; $x -lt $bonus.Width; $x++) {
            $ba=[Math]::Max($ba,[int]($bonus.GetPixel($x,$y).A))
        }}
        if ($na -eq 0 -or $ba -eq 0) {throw "Empty gauge art: $($tile.Name)"}
        $normalL=0.0; $bonusL=0.0; $n=0
        for ($y=0; $y -lt $bonus.Height; $y++) {for ($x=0; $x -lt $bonus.Width; $x++) {
            $c=$bonus.GetPixel($x,$y)
            # Sample the corresponding central normal fill, not its edge bevel.
            $nx=[Math]::Min($normal.Width-1,[int]([Math]::Floor($normal.Width/2)))
            $ny=[Math]::Min($normal.Height-1,[int]([Math]::Floor(($y+0.5)*$normal.Height/$bonus.Height)))
            $r=$normal.GetPixel($nx,$ny)
            $alpha=[int][Math]::Min(255,[Math]::Round($c.A*$na/[double]$ba))
            $rr=[int][Math]::Round(0.65*$r.R+0.35*255)
            $gg=[int][Math]::Round(0.65*$r.G+0.35*255)
            $bb=[int][Math]::Round(0.65*$r.B+0.35*255)
            $out.SetPixel($x,$y,[Drawing.Color]::FromArgb($alpha,$rr,$gg,$bb))
            if ($alpha -ge $na*0.9 -and $r.A -ge $na*0.9) {
                $normalL+=0.2126*$r.R+0.7152*$r.G+0.0722*$r.B
                $bonusL+=0.2126*$rr+0.7152*$gg+0.0722*$bb
                $n++
            }
        }}
        if ($n -eq 0 -or $bonusL/$n -le $normalL/$n) {throw "Bonus tint luminance test failed: $($tile.Name)"}
        $out.Save(($tile.FullName+'.tmp'),[Drawing.Imaging.ImageFormat]::Png)
        Write-Host "Bonus tint verified: $($tile.Name)"
    } finally { $normal.Dispose();$bonus.Dispose();$out.Dispose() }
    Move-Item -LiteralPath ($tile.FullName+'.tmp') -Destination $tile.FullName -Force
}
Copy-Item -LiteralPath 'target/x86_64-pc-windows-msvc/release/radar_reader.exe' -Destination (Join-Path $art 'radar_reader.exe')
Copy-Item -LiteralPath 'target/x86_64-pc-windows-msvc/release/radar_renderer.exe' -Destination (Join-Path $art 'radar_renderer.exe')
$rendererTest=Start-Process -FilePath (Join-Path $art 'radar_renderer.exe') -ArgumentList @('--selftest', ('"'+$art+'"')) -Wait -PassThru
if($rendererTest.ExitCode -ne 0){throw ('Renderer self-test failed: '+$rendererTest.ExitCode)}
Write-Host 'Independent renderer self-test passed (visibility, debounce, alpha, all 60 artwork files).'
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
BetterVitals 2.2.13 for Windows

Close GTA VI and its launcher. Extract the whole archive, then run Install GTA VI Better Vitals.cmd.
Select your existing ViceHook folder. Choose Keep preference to retain your heartbeat setting.
The installer backs up the old install and preserves settings and calibration.
In the game, keep the minimap enabled and leave Player Vitals disabled under Interface > Player / Vehicle Status.
Auto update checks stable GitHub releases at game start, installs only after exit and after HUD helpers and file locks have cleared. On a transient install lock it retries only after checking complete rollback. It logs the failing stage and blocked file. Disable with auto_update=0 in BetterVitals/settings.ini. Log: %LOCALAPPDATA%/GTA VI Better Vitals/auto-update.log.
Health and stamina use current native capacity including boosts. Persistent attribute ranks 30/31 prevent long bonuses from being learned as progression. Focus uses the derived rank-33 baseline and a retained observed bonus peak; expiry is inferred after a sustained normal refill, not a verified native signal. Bonus tints are lighter, and stamina/focus loss icons warn only at low charge. Disable with focus_rank=0; the old per-character calibration is retained as fallback. Page Down when native focus is visibly full and unboosted can override the current rank for this session. Live rank mapping is pending validation. Independent renderer uses the same art, latest-state-only mailbox and foreground 16:9 radar detection; it uses a click-through desktop window and does not hook DirectX. Weapon wheel remains an exception. Set external_render=0 to use the previous ViceHook overlay with visual detection; set radar_visual=0 to disable visual detection. Radio station card detection overrides wheel exceptions; renderer.log records visibility transitions, without screenshots. Live behavior and exclusive fullscreen capture are not yet verified. RMB no longer hides the bars. F12 starts a bounded 60-second read-only dialogue survey; press F12 again at each radar visibility change to mark the scene. The report is BetterVitals/dialogue-probe.csv. No visibility decision uses the survey. The subtitle count is cumulative, not current visibility. In-game validation pending.
'@
Set-Content -LiteralPath (Join-Path $package 'READ-ME-2.2.13.txt') -Value $notes -Encoding UTF8

$env:LOCALAPPDATA = $fixture
. (Join-Path $package 'Manage-Better-Vitals.ps1')
$verified = Read-Package $package
$info = Inspect $target
if (!$info.Owned -or $info.Version -ne '2.2.12' -or (Get-Heartbeat $info)) {
    throw 'The simulated 2.2.12 install is not recognized or heartbeat preference is incorrect.'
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
    if((Inspect $target).Version -ne '2.2.12'){throw 'Blocked updater modified installed version.'}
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
if (!$after.Owned -or $after.Version -ne '2.2.13' -or (Get-Heartbeat $after) -or $settings -notmatch 'verify_setting=kept') {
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
# Verify PowerShell syntax on the actual Windows runner.
foreach ($f in @('tools/AutoUpdate.ps1','tools/Manager-220.ps1')) {
    $tokens=$null;$errors=$null
    [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $root $f),[ref]$tokens,[ref]$errors)|Out-Null
    if($errors.Count){throw ($errors|Out-String)}
}
Write-Host '2.2.12 -> 2.2.13 upgrade verified: binary, backup, calibration, settings, updater scripts.'

New-Item -ItemType Directory -Path 'delivery' | Out-Null
$zip = 'GTA-VI-Better-Vitals-2.2.13-Windows.zip'
Compress-Archive -Path (Join-Path $package '*') -DestinationPath "delivery/$zip"
$sha = (Get-FileHash -LiteralPath "delivery/$zip").Hash.ToLowerInvariant()
Set-Content -LiteralPath "delivery/$zip.sha256" -Value "$sha  $zip" -Encoding ASCII
