param([Parameter(Mandatory=$true)][string]$Root,[Parameter(Mandatory=$true)][string]$Target,[ValidateSet('Install','Uninstall')][string]$Operation='Install')
$ErrorActionPreference='Stop'
$ProgressPreference='SilentlyContinue'
$mutex=[Threading.Mutex]::new($false,'Local\BetterVitalsAutoStart')
$locked=$false
function Step([int]$Percent){[Console]::WriteLine("BVSTEP $Percent")}
try{
    try{$locked=$mutex.WaitOne(0)}catch [Threading.AbandonedMutexException]{$locked=$true}
    if(!$locked){throw 'Another Better Vitals installation or update is active. Close the game and try again.'}
    . (Join-Path $PSScriptRoot 'Manager-220.ps1') -Action Install
    Step 8
    $targetPath=Normal $Target
    if(!$targetPath -or !(Test-Path -LiteralPath (Join-Path $targetPath 'ViceHook.dll') -PathType Leaf)){throw 'Select the exact mods folder containing ViceHook.dll.'}
    $info=Inspect $targetPath
    if($info.Conflict){throw 'Unrecognized Better Vitals files found. Nothing was changed.'}
    if($Operation -eq 'Install'){
        $release=Read-Package $Root
        if($release.version -ne '2.2.5'){throw 'This installer expects the Better Vitals 2.2.5 package.'}
        if(!(Test-InstallVersion $info.Version $release.version)){throw 'A newer unrelated version is already installed. No files changed.'}
    }elseif(!(($info.Owned -and (Test-Path -LiteralPath $info.Asi -PathType Leaf)) -or $info.Legacy.Count)){throw 'No recognized Better Vitals installation found.'}
    $parent=(Split-Path -Parent $targetPath)+'\'
    $running=@(Get-Process -ErrorAction SilentlyContinue | Where-Object {
        $name=$_.ProcessName
        if($name -match '^(vodka(?:-launcher)?|larp|darner|gta6|gta_vi|vise|radar_renderer|radar_reader)$'){return $true}
        try{$_.Path -and $_.Path.StartsWith($parent,[StringComparison]::OrdinalIgnoreCase) -and $name -match '(?i)vodka|larp|darner|gta|vise'}catch{$false}
    })
    if($running.Count){throw 'Close GTA VI, its launcher and any Better Vitals helper before installing.'}
    if($info.Owned -and (Test-Path -LiteralPath $info.Asi -PathType Leaf)){Wait-UpdateReady $info '' -TimeoutSeconds 10}
    Step 33
    # Apply-Install stages verified files, saves old files, and rolls back on error.
    $prior=$info.Version
    $before=$info
    $heartbeat=Get-Heartbeat $info
    $info=Inspect $targetPath
    if($info.Conflict -or $info.Version -ne $prior){throw 'Installation changed during verification. Try again.'}
    if($Operation -eq 'Uninstall'){
        if($info.Owned -ne $before.Owned -or ($info.Legacy -join '|') -ne ($before.Legacy -join '|')){throw 'Installation changed. Try again.'}
        Step 50
        Apply-Uninstall $info
        Step 90
        $after=Inspect $targetPath
        if($after.Owned -or $after.Legacy.Count -or $after.Conflict){throw 'Removal could not be verified. Your backup is retained.'}
        Step 100
        [Console]::WriteLine('BVINSTALL REMOVED')
        [Console]::WriteLine('BVRESULT OK')
        exit 0
    }
    $kind='FRESH';$priorLabel=''
    if($info.Owned -and (Test-Path -LiteralPath $info.Asi -PathType Leaf)){
        if($prior -eq $release.version){$kind='REPAIR'}else{$kind='UPDATE';$priorLabel=$prior}
    }elseif($info.Legacy.Count){$kind='UPDATE';$priorLabel='legacy'}
    Step 50
    Apply-Install $info $Root $release $heartbeat
    Step 90
    $after=Inspect $targetPath
    if(!$after.Owned -or $after.Version -ne $release.version -or (Get-FileHash -LiteralPath $after.Asi).Hash -ine $release.asi_sha256){throw 'Installation could not be verified. Your backup is retained.'}
    if($prior -match '^\d+\.\d+\.\d+$' -and $prior -ne $release.version){
        try{Set-Content -LiteralPath (Join-Path $after.Assets 'update-notice.txt') -Value "$prior $($release.version)" -Encoding ASCII}catch{}
    }
    Step 100
    [Console]::WriteLine(('BVINSTALL '+$kind+' '+$priorLabel).Trim())
    [Console]::WriteLine('BVRESULT OK')
    exit 0
}catch{
    [Console]::Error.WriteLine($_.Exception.Message)
    exit 1
}finally{
    if($locked){$mutex.ReleaseMutex()};$mutex.Dispose()
}


