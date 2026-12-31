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
    $gamePath='unknown path'
    try{if($game.Path){$gamePath=$game.Path}}catch{}
    Log "Update session: PID $GamePid ($gameName, $gamePath)"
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
    try{$game.WaitForExit()}finally{$game.Dispose()}
    $phase='waiting for game shutdown'
    # Give a terminating runner time to leave the process table. Never modify
    # files while a matching live process exists; recheck before replacement.
    Wait-GameShutdown $gameName -Report {param($message) Log $message}
    $phase='waiting for files and installing'
    $info=Inspect $Mods
    if(!$info.Owned -or $info.Conflict -or $info.Legacy.Count -or [version]$info.Version -ne $installed){throw 'Installation changed during download'}
    # Wait for the independent renderer and other temporary file handles.
    # Retry a transaction only if complete rollback is verified.
    Apply-AutoInstall $info $source $verified $gameName {param($message) Log $message}
    Log "Installed $($verified.version); active at next game launch"
    # The receipt is authoritative; optional fallback art cannot prevent the notice.
    try{
        Set-Content -LiteralPath (Join-Path $info.Assets 'update-notice.txt') -Value "$installed $($verified.version)" -Encoding ASCII
        Add-Type -AssemblyName System.Drawing
        $card=[Drawing.Bitmap]::new((Join-Path $info.Assets 'notice-card.png'))
        $arrow=[Drawing.Bitmap]::new((Join-Path $info.Assets 'notice-arrow.png'))
        $bmp=[Drawing.Bitmap]::new($card.Width,$card.Height,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $g=[Drawing.Graphics]::FromImage($bmp)
        $accent=[Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(255,217,184,245))
        $oldText="v$installed";$newText="v$($verified.version)"
        $size=[Math]::Max(33.,51.*[Math]::Min(1.,29./($oldText.Length+$newText.Length+3)))
        $font=[Drawing.Font]::new('Segoe UI',[single]$size,[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)
        try{
            $g.Clear([Drawing.Color]::Transparent)
            $g.DrawImage($card,0,0,$bmp.Width,$bmp.Height)
            $g.TextRenderingHint=[Drawing.Text.TextRenderingHint]::AntiAliasGridFit
            $x=261;$y=199
            $g.DrawString($oldText,$font,$accent,$x,$y)
            $ax=[int]($x+$g.MeasureString($oldText,$font).Width+20)
            $g.DrawImage($arrow,$ax,213,60,33)
            $g.DrawString($newText,$font,$accent,($ax+87),$y)
            $bmp.Save((Join-Path $info.Assets 'update-notice.png'),[Drawing.Imaging.ImageFormat]::Png)
        }finally{$font.Dispose();$accent.Dispose();$g.Dispose();$bmp.Dispose();$arrow.Dispose();$card.Dispose()}
    }catch{Log "Notification fallback unavailable: $($_.Exception.Message)"}
}catch{Log "Update skipped [$phase]: $($_.Exception.Message)"}finally{
    if($tmp){Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue}
    if($locked){$mutex.ReleaseMutex()};$mutex.Dispose()
}

