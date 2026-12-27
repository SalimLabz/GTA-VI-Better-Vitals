param([Parameter(Mandatory=$true)][int]$GamePid,[Parameter(Mandatory=$true)][string]$Mods)
$ErrorActionPreference='Stop'
$ProgressPreference='SilentlyContinue'
$state=Join-Path $env:LOCALAPPDATA 'GTA VI Better Vitals'
New-Item -ItemType Directory -Path $state -Force | Out-Null
function Log([string]$Message){try{Add-Content -LiteralPath (Join-Path $state 'auto-update.log') -Value "[$(Get-Date -Format o)] $Message" -Encoding UTF8}catch{}}
$mutex=[Threading.Mutex]::new($false,'Local\BetterVitalsAutoStart')
$locked=$false;$tmp=$null;$phase='startup'
try{
    try{$locked=$mutex.WaitOne(0)}catch [Threading.AbandonedMutexException]{$locked=$true}
    if(!$locked){Log "Skipped: another Better Vitals update is active";return}
    $game=Get-Process -Id $GamePid -ErrorAction Stop
    $gameName=$game.ProcessName
    $manager=Join-Path $PSScriptRoot 'UpdateManager.ps1'
    . $manager -Action Update
    $info=Inspect $Mods
    if(!$info.Owned -or $info.Conflict -or $info.Legacy.Count -or !(Test-Path -LiteralPath $info.Asi -PathType Leaf)){throw 'Unrecognized installation'}
    $installed=[version]$info.Version
    $phase='check release'
    $latest=Get-Latest -TimeoutSeconds 10
    if([version]$latest.Version -le $installed){Log "Already current: $installed";return}
    $tmp=Join-Path ([IO.Path]::GetTempPath()) ('BetterVitals-Update-'+[guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $tmp | Out-Null
    $phase='download and verify'
    $source=Download-Release $latest $tmp -TimeoutSeconds 45
    $verified=Read-Package $source
    if([version]$verified.version -le $installed){throw 'Not a newer stable release'}
    Log "Verified $($verified.version); waiting for game exit"
    $phase='waiting for game exit'
    $game.WaitForExit()
    $phase='waiting for files and installing'
    # Abort if a game runner has restarted or another instance is still alive.
    if(@(Get-Process -Name $gameName -ErrorAction SilentlyContinue).Count){throw 'Another game instance is running'}
    $info=Inspect $Mods
    if(!$info.Owned -or $info.Conflict -or $info.Legacy.Count -or [version]$info.Version -ne $installed){throw 'Installation changed during download'}
    if((Get-Content -LiteralPath (Join-Path $info.Assets 'settings.ini') -ErrorAction SilentlyContinue) -match '^\s*auto_update\s*=\s*0\s*$'){throw 'Updates disabled'}
    # Wait for the independent renderer and other temporary file handles.
    # Retry a transaction only if complete rollback is verified.
    Apply-AutoInstall $info $source $verified $gameName {param($message) Log $message}
    Log "Installed $($verified.version); active at next game launch"
    # Local, generated notification texture (the updater never runs downloaded code).
    try {
        Add-Type -AssemblyName System.Drawing
        $bmp=[Drawing.Bitmap]::new(740,164,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $g=[Drawing.Graphics]::FromImage($bmp)
        $bg=[Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(225,19,23,29))
        $fg=[Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(255,235,239,243))
        $accent=[Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(255,91,201,156))
        $font=[Drawing.Font]::new('Segoe UI',27,[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)
        $sub=[Drawing.Font]::new('Segoe UI',24,[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)
        try {
            $g.Clear([Drawing.Color]::Transparent)
            $g.FillRectangle($bg,0,0,740,164);$g.FillRectangle($accent,0,0,8,164)
            $g.DrawString('Better Vitals updated successfully',$font,$fg,34,32)
            $arrow=[char]0x2192
            $g.DrawString("v$installed  $arrow  v$($verified.version)",$sub,$accent,34,91)
            $bmp.Save((Join-Path $info.Assets 'update-notice.png'),[Drawing.Imaging.ImageFormat]::Png)
        }finally{$font.Dispose();$sub.Dispose();$bg.Dispose();$fg.Dispose();$accent.Dispose();$g.Dispose();$bmp.Dispose()}
        Set-Content -LiteralPath (Join-Path $info.Assets 'update-notice.txt') -Value "$installed $($verified.version)" -Encoding ASCII
    }catch{Log "Notification unavailable: $($_.Exception.Message)"}
}catch{Log "Update skipped [$phase]: $($_.Exception.Message)"}finally{
    if($tmp){Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue}
    if($locked){$mutex.ReleaseMutex()};$mutex.Dispose()
}
