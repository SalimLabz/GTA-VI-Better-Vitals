param([ValidateSet('Install','Update','Uninstall')][string]$Action='Install',[string]$Directory)
$ErrorActionPreference='Stop'
$ProgressPreference='SilentlyContinue'
$Repo='SalimLabz/GTA-VI-Better-Vitals'
$PackageRoot=$PSScriptRoot
$StateRoot=Join-Path $env:LOCALAPPDATA 'GTA VI Better Vitals'
$History=Join-Path $StateRoot 'installations.txt'
$Marker='bettervitals-install.json'
$Hint='(?i)vodka|larp|darner|gta.?vi|gta.?6|vicehook|vise|leonida'
$Skip='^(?i)(Windows|WindowsApps|ProgramData|System Volume Information|\$Recycle\.Bin|node_modules|\.git|cache|logs|assets|textures|shaders|saves|Packages|Microsoft|Google|Mozilla|NVIDIA|AMD|Temp|BetterVitals-Backups)$'
$script:Found=@{};$script:Seen=@{};$script:Probed=@{};$script:Budget=0
function Banner([string]$Title){
    Clear-Host
    Write-Host ''
    Write-Host '  GTA VI  /  BETTER VITALS' -ForegroundColor Magenta
    Write-Host '  ------------------------------------------------------' -ForegroundColor DarkGray
    Write-Host "  $Title" -ForegroundColor Cyan
    Write-Host ''
}
function Ask([string]$Prompt,[string[]]$Allowed,[string]$Default=''){
    while($true){
        $v=([string](Read-Host "  $Prompt")).Trim().ToUpperInvariant()
        if(!$v -and $Default){$v=$Default}
        if($Allowed -contains $v){return $v}
        Write-Host ('  Invalid choice. Please select '+($Allowed -join ' / ')) -ForegroundColor Yellow
    }
}
function Yes([string]$Prompt){return (Ask "$Prompt [y/N]" @('Y','N') 'N') -eq 'Y'}
function Normal([string]$Path){
    if(!$Path){return}
    try{
        $Path=[Environment]::ExpandEnvironmentVariables($Path.Trim().Trim('"'))
        if(Test-Path -LiteralPath $Path -PathType Leaf){$Path=Split-Path -Parent $Path}
        if(Test-Path -LiteralPath $Path -PathType Container){return (Resolve-Path -LiteralPath $Path).ProviderPath}
    }catch{}
}
function Probe([string]$Path){
    $p=Normal $Path
    if(!$p -or $script:Probed.ContainsKey($p)){return}
    $script:Probed[$p]=1
    foreach($d in @($p,(Join-Path $p 'mods'),(Join-Path $p 'plugins'),(Join-Path $p 'bin'),(Join-Path $p 'bin\mods'),(Join-Path $p 'engine\mods'),(Join-Path $p 'Binaries\Win64\mods'))){
        if(Test-Path -LiteralPath (Join-Path $d 'ViceHook.dll') -PathType Leaf){
            $n=Normal $d
            if($n){$script:Found[$n]=$n}
        }
    }
}
function Scan([string]$Path,[int]$Depth,[bool]$NamedOnly=$false){
    $p=Normal $Path
    if(!$p -or $Depth -lt 0 -or $script:Budget -le 0){return}
    $key="$p|$Depth|$NamedOnly"
    if($script:Seen.ContainsKey($key)){return}
    $script:Seen[$key]=1;$script:Budget--
    Probe $p
    if($Depth -eq 0){return}
    foreach($d in @(Get-ChildItem -LiteralPath $p -Directory -ErrorAction SilentlyContinue | Where-Object {$_.Name -notmatch $Skip -and !(($_.Attributes -band [IO.FileAttributes]::ReparsePoint))})){
        if($script:Budget -le 0){break}
        if($d.Name -match $Hint){Scan $d.FullName 4 $false}
        elseif(!$NamedOnly -or $d.Name -match '^(?i)(Games|Launchers|Programs|bin|bins|engines|runners|runtime|builds|versions|mods|plugins|GTA)$'){Scan $d.FullName ($Depth-1) $NamedOnly}
        else{$script:Budget--;Probe $d.FullName}
    }
}
function Discover{
    $script:Found=@{};$script:Seen=@{};$script:Probed=@{};$script:Budget=2500
    if(Test-Path -LiteralPath $History){foreach($p in @(Get-Content -LiteralPath $History)){Probe $p}}
    foreach($base in @($env:LOCALAPPDATA,$env:APPDATA,$env:ProgramData,$env:USERPROFILE,$env:ProgramFiles,[Environment]::GetEnvironmentVariable('ProgramFiles(x86)'))){
        if(!$base){continue}
        foreach($n in @('VODKA','LARP','Darner','VISE','GTA VI','GTA 6','GTA-VI','GTA6','Launchers','Games')){Scan (Join-Path $base $n) 4 $false}
        Scan $base 1 $true
    }
    $menyoo=Join-Path $env:LOCALAPPDATA 'MenyooDX12\installed_dirs.txt'
    if(Test-Path -LiteralPath $menyoo -PathType Leaf){foreach($p in @(Get-Content -LiteralPath $menyoo)){Scan $p 3 $false}}
    foreach($p in @($PackageRoot,(Split-Path -Parent $PackageRoot),"$env:USERPROFILE\Downloads","$env:USERPROFILE\Desktop","$env:USERPROFILE\Documents")){Scan $p 2 $false}
    if($env:OS -eq 'Windows_NT'){
        foreach($k in @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*')){
            foreach($r in @(Get-ItemProperty $k -ErrorAction SilentlyContinue | Where-Object {$_.DisplayName -match $Hint})){if($r.InstallLocation){Scan $r.InstallLocation 4 $false}}
        }
        foreach($pr in @(Get-Process -ErrorAction SilentlyContinue | Where-Object {$_.ProcessName -match $Hint})){try{if($pr.Path){Scan (Split-Path -Parent $pr.Path) 3 $false}}catch{}}
        try{
            $wsh=New-Object -ComObject WScript.Shell
            foreach($root in @("$env:USERPROFILE\Desktop","$env:PUBLIC\Desktop","$env:APPDATA\Microsoft\Windows\Start Menu\Programs","$env:ProgramData\Microsoft\Windows\Start Menu\Programs")){
                if(!(Test-Path -LiteralPath $root -PathType Container)){continue}
                foreach($lnk in @(Get-ChildItem -LiteralPath $root -Filter '*.lnk' -Recurse -File -ErrorAction SilentlyContinue | Where-Object {$_.BaseName -match $Hint})){
                    try{$p=$wsh.CreateShortcut($lnk.FullName).TargetPath;if($p){Scan $p 3 $false}}catch{}
                }
            }
        }catch{}
        foreach($drive in @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' -ErrorAction SilentlyContinue)){
            Scan ($drive.DeviceID+'\') 2 $true
            foreach($n in @('Games','Launchers','Gaming','GTA','GTA VI','GTA 6','Program Files','Program Files (x86)')){Scan (Join-Path ($drive.DeviceID+'\') $n) 3 $true}
        }
    }
}
function Inspect([string]$Dir){
    $assets=Join-Path $Dir 'BetterVitals';$asi=Join-Path $Dir 'BetterVitals.asi'
    $owned=$false;$version='';$conflict=$false
    if(Test-Path -LiteralPath (Join-Path $assets $Marker) -PathType Leaf){
        try{$m=Get-Content -LiteralPath (Join-Path $assets $Marker) -Raw | ConvertFrom-Json
            if($m.id -eq 'gta-vi-better-vitals' -and $m.version -match '^\d+\.\d+\.\d+$'){$owned=$true;$version=$m.version}
        }catch{}
    }elseif(Test-Path -LiteralPath (Join-Path $assets 'private-rust-test.txt') -PathType Leaf){
        $v=(Get-Content -LiteralPath (Join-Path $assets 'private-rust-test.txt') -Raw).Trim()
        if($v -match '^2\.0\.0-alpha\.\d+$'){$owned=$true;$version=$v}
    }
    if(((Test-Path -LiteralPath $asi) -or (Test-Path -LiteralPath $assets)) -and !$owned){$conflict=$true}
    $legacy=@()
    foreach($n in @('bettervitals',('vice'+'hud'))){
        $p=Join-Path (Join-Path $Dir 'scripts') $n
        if(Test-Path -LiteralPath $p){
            $manifest=Join-Path $p 'manifest.ini'
            if((Test-Path -LiteralPath $manifest -PathType Leaf) -and ((Get-Content -LiteralPath $manifest -Raw) -match '(?im)^id\s*=\s*(bettervitals|vicehud)\s*$')){$legacy+=$p}
            else{$conflict=$true}
        }
    }
    return [PSCustomObject]@{Dir=$Dir;Assets=$assets;Asi=$asi;Owned=$owned;Version=$version;Legacy=$legacy;Conflict=$conflict}
}
function Select-Target{
    if($Directory){Probe $Directory;$c=@($script:Found.Keys);if($c.Count -eq 1){return $c[0]}}
    $rescan=$true
    while($true){
        Banner "$Action  /  Step 1 of 3 - Choose launcher"
        if($rescan){
            Write-Host '  Looking for compatible ViceHook directories...' -ForegroundColor DarkGray
            Discover
            $list=@($script:Found.Keys | Sort-Object)
            $rescan=$false
        }
        Write-Host ''
        if(!$list.Count){Write-Host '  No compatible installation detected. Enter its folder manually.' -ForegroundColor Yellow}
        for($i=0;$i -lt $list.Count;$i++){
            $info=Inspect $list[$i]
            $tag=if($info.Conflict){'Conflict - protected'}elseif($info.Owned){'Installed '+$info.Version}elseif($info.Legacy.Count){'Lua installed'}else{'Ready'}
            Write-Host "  [$($i+1)] $tag"
            Write-Host "      $($list[$i])" -ForegroundColor DarkGray
        }
        Write-Host ''
        Write-Host '  [B] Enter another folder manually'
        Write-Host '  [R] Rescan'
        Write-Host '  [Q] Quit'
        $choice=([string](Read-Host '  Select')).Trim().ToUpperInvariant()
        if($choice -eq 'Q'){return}
        if($choice -eq 'R'){$rescan=$true;continue}
        if($choice -eq 'B'){
            $p=([string](Read-Host '  Launcher or exact mods folder (blank = back)')).Trim()
            if(!$p){continue}
            $rescan=$true
            $script:Found=@{};$script:Seen=@{};$script:Probed=@{};$script:Budget=500
            Scan $p 4 $false
            $c=@($script:Found.Keys | Sort-Object)
            if($c.Count -eq 1){return $c[0]}
            if($c.Count -gt 1){
                for($i=0;$i -lt $c.Count;$i++){Write-Host "  [$($i+1)] $($c[$i])"}
                $opts=@('Q')+@(1..$c.Count | ForEach-Object {[string]$_})
                $num=Ask 'Choose a compatible folder or Q to go back' $opts
                if($num -ne 'Q'){return $c[[int]$num-1]}
            }else{Write-Host '  No ViceHook.dll found. Install ViceHook first or select its exact folder.' -ForegroundColor Yellow;[void](Read-Host '  Press Enter to retry')}
            continue
        }
        $num=0
        if([int]::TryParse($choice,[ref]$num) -and $num -ge 1 -and $num -le $list.Count){return $list[$num-1]}
        Write-Host '  Invalid choice. Please try again.' -ForegroundColor Yellow
        [void](Read-Host '  Press Enter')
    }
}
function Save-History([string]$Dir,[bool]$Remove=$false){
    try{
        New-Item -ItemType Directory -Path $StateRoot -Force | Out-Null
        $old=if(Test-Path -LiteralPath $History){@(Get-Content -LiteralPath $History)}else{@()}
        $all=@($old | Where-Object {$_ -and $_ -ine $Dir})
        if(!$Remove){$all+=$Dir}
        Set-Content -LiteralPath $History -Value $all -Encoding UTF8
    }catch{Write-Host '  Discovery history could not be saved.' -ForegroundColor Yellow}
}
function Read-Package([string]$Root){
    $r=Get-Content -LiteralPath (Join-Path $Root 'release.json') -Raw | ConvertFrom-Json
    if($r.id -ne 'gta-vi-better-vitals' -or $r.version -notmatch '^\d+\.\d+\.\d+$' -or ([version]$r.version).Major -lt 2){throw 'Not a supported stable Rust release.'}
    $payload=Join-Path $Root 'payload';$asi=Join-Path $payload 'BetterVitals.asi'
    if(!(Test-Path -LiteralPath $asi -PathType Leaf) -or !(Test-Path -LiteralPath (Join-Path $payload 'BetterVitals') -PathType Container)){throw 'Incomplete release payload.'}
    if((Get-FileHash -LiteralPath $asi -Algorithm SHA256).Hash -ine $r.asi_sha256){throw 'Plugin checksum mismatch. Extract a fresh official archive.'}
    if(!$r.files){throw 'Release file manifest missing.'}
    $listed=@{}
    foreach($entry in $r.files.PSObject.Properties){
        if($entry.Name -notmatch '^BetterVitals/[a-zA-Z0-9_.-]+$|^BetterVitals\.asi$'){throw 'Unexpected payload path.'}
        $path=Join-Path $payload $entry.Name
        if(!(Test-Path -LiteralPath $path -PathType Leaf) -or (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ine $entry.Value){throw "Payload checksum mismatch: $($entry.Name)"}
        $listed[$entry.Name]=$true
    }
    foreach($f in @(Get-ChildItem -LiteralPath $payload -Recurse -File -Force)){
        $relative=$f.FullName.Substring($payload.Length+1).Replace('\','/')
        if(!$listed.ContainsKey($relative)){throw "Unexpected file in package: $relative"}
    }
    return $r
}
function Get-Heartbeat($Info){
    $settings=Join-Path $Info.Assets 'settings.ini'
    if(Test-Path -LiteralPath $settings -PathType Leaf){return ((Get-Content -LiteralPath $settings -Raw) -notmatch '(?im)^\s*heartbeat\s*=\s*0\s*$')}
    foreach($p in $Info.Legacy){
        $main=Join-Path $p 'main.lua'
        if(Test-Path -LiteralPath $main){return ((Get-Content -LiteralPath $main -Raw) -notmatch 'heartbeatEnabled\s*=\s*false')}
    }
    return $true
}
function Import-Calibration($Info,[string]$NewAssets){
    $from=Join-Path $Info.Assets 'calibration.txt'
    if(Test-Path -LiteralPath $from -PathType Leaf){Copy-Item -LiteralPath $from -Destination (Join-Path $NewAssets 'calibration.txt');return}
    $models=@{}
    foreach($p in $Info.Legacy){
        $store=Join-Path $p 'store.json'
        if(!(Test-Path -LiteralPath $store -PathType Leaf)){continue}
        try{
            $data=Get-Content -LiteralPath $store -Raw | ConvertFrom-Json
            foreach($prop in $data.PSObject.Properties){
                if($prop.Name -match '^(normal-health|normal-stamina|focus)-(\d+)$'){
                    $kind=$Matches[1];$key=$Matches[2];$number=[double]$prop.Value
                    if($number -gt 0 -and $number -le 10000){
                        if(!$models.ContainsKey($key)){$models[$key]=@{'normal-health'=0.0;'normal-stamina'=0.0;'focus'=10.0}}
                        $models[$key][$kind]=$number
                    }
                }
            }
        }catch{Write-Host '  Lua calibration could not be imported; it will be relearned.' -ForegroundColor Yellow}
    }
    $ci=[Globalization.CultureInfo]::InvariantCulture
    $lines=@(foreach($key in $models.Keys){$m=$models[$key];"$key $($m['normal-health'].ToString($ci)) $($m['normal-stamina'].ToString($ci)) $($m['focus'].ToString($ci))"})
    if($lines.Count){Set-Content -LiteralPath (Join-Path $NewAssets 'calibration.txt') -Value $lines -Encoding ASCII}
}
function New-Backup([string]$Dir){
    $base=Join-Path (Split-Path -Parent $Dir) 'BetterVitals-Backups'
    New-Item -ItemType Directory -Path $base -Force | Out-Null
    $path=Join-Path $base ((Get-Date -Format 'yyyyMMdd-HHmmss')+'-'+[guid]::NewGuid().ToString('N').Substring(0,8))
    New-Item -ItemType Directory -Path $path | Out-Null
    return $path
}
function Move-Owned([string]$Path,[string]$Backup,[string]$Name,[System.Collections.Generic.List[object]]$Journal){
    if(!(Test-Path -LiteralPath $Path)){return}
    $dest=Join-Path $Backup $Name
    Move-Item -LiteralPath $Path -Destination $dest -ErrorAction Stop
    $Journal.Add([PSCustomObject]@{Original=$Path;Backup=$dest})
}
function Restore-Journal($Journal){
    for($i=$Journal.Count-1;$i -ge 0;$i--){
        $entry=$Journal[$i]
        try{
            if(Test-Path -LiteralPath $entry.Original){throw 'Destination exists'}
            Move-Item -LiteralPath $entry.Backup -Destination $entry.Original -ErrorAction Stop
        }catch{Write-Host "  Restore needed: $($entry.Backup) -> $($entry.Original)" -ForegroundColor Red}
    }
}
function Park-Old($Info,$Backup,$Journal){
    if($Info.Owned){
        Move-Owned $Info.Asi $Backup 'BetterVitals.asi' $Journal
        Move-Owned $Info.Assets $Backup 'BetterVitals' $Journal
        $parked=Join-Path $Info.Dir 'BetterVitals-Rust-Lua-Backup'
        if(Test-Path -LiteralPath $parked -PathType Container){Move-Owned $parked $Backup 'previous-lua-backup' $Journal}
    }
    foreach($p in $Info.Legacy){Move-Owned $p $Backup ('lua-'+(Split-Path -Leaf $p)) $Journal}
}
# Auto-update only: the runner may have exited a little before its renderer,
# or Windows may still hold an image/file handle. Never kill a process.
function Test-SharingViolation($ErrorRecord){
    $ex=$ErrorRecord.Exception
    while($ex){
        if($ex -is [IO.IOException] -and (($ex.HResult -band 65535) -in @(32,33))){return $true}
        $ex=$ex.InnerException
    }
    return $false
}
function Assert-GameExited([string]$GameName){
    if($GameName -and @(Get-Process -Name $GameName -ErrorAction SilentlyContinue).Count){
        throw 'Game runner restarted or another instance is still running; update cancelled.'
    }
}
function Get-UpdateBlocker($Info){
    foreach($p in @(Get-Process -Name 'radar_renderer','radar_reader' -ErrorAction SilentlyContinue)){
        $path=$null
        try{$path=$p.Path}catch{}
        if($path -and ($path -ieq (Join-Path $Info.Assets 'radar_renderer.exe') -or $path -ieq (Join-Path $Info.Assets 'radar_reader.exe'))){
            return "HUD helper still running: $($p.ProcessName)"
        }
    }
    $files=@($Info.Asi)+@(Get-ChildItem -LiteralPath $Info.Assets -Recurse -File -Force | ForEach-Object {$_.FullName})
    foreach($path in $files){
        try{
            $stream=[IO.File]::Open($path,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::None)
            $stream.Dispose()
        }catch{
            if(Test-SharingViolation $_){return "File still in use: $(Split-Path -Leaf $path)"}
            throw
        }
    }
    return $null
}
function Wait-UpdateReady($Info,[string]$GameName,[int]$TimeoutSeconds=60,[int]$PollMilliseconds=500,[scriptblock]$Report={}){
    $clock=[Diagnostics.Stopwatch]::StartNew()
    $previous=''
    $clear=0
    do{
        Assert-GameExited $GameName
        $blocked=Get-UpdateBlocker $Info
        if($blocked){
            if($blocked -ne $previous){& $Report $blocked;$previous=$blocked}
            $clear=0
        }else{
            # Two consecutive unlocked observations reduce the shutdown race.
            $clear++
            if($clear -ge 2){return}
        }
        Start-Sleep -Milliseconds $PollMilliseconds
    }while($clock.Elapsed.TotalSeconds -lt $TimeoutSeconds)
    throw "Files did not become available within $TimeoutSeconds seconds; no replacement was attempted."
}
function Get-UpdateFingerprint($Info){
    # Hash the complete old installation, including settings and calibration.
    # This is used to prove rollback before a second transaction.
    $files=@($Info.Asi)+@(Get-ChildItem -LiteralPath $Info.Assets -Recurse -File -Force | ForEach-Object {$_.FullName})
    return (@($files | Sort-Object | ForEach-Object {"$_="+(Get-FileHash -LiteralPath $_ -Algorithm SHA256).Hash}) -join [Environment]::NewLine)
}
function Apply-AutoInstall($Info,[string]$Source,$Release,[string]$GameName,[scriptblock]$Report={}){
    Wait-UpdateReady $Info $GameName -Report $Report
    $before=Get-UpdateFingerprint $Info
    $oldVersion=$Info.Version
    for($attempt=1;$attempt -le 3;$attempt++){
        Assert-GameExited $GameName
        $current=Inspect $Info.Dir
        if(!$current.Owned -or $current.Conflict -or $current.Legacy.Count -or $current.Version -ne $oldVersion){throw 'Installation changed; update cancelled.'}
        try{
            Apply-Install $current $Source $Release (Get-Heartbeat $current)
            return
        }catch{
            if(!(Test-SharingViolation $_) -or $attempt -ge 3){throw}
            & $Report "File lock during install; checking rollback before retry $($attempt+1)/3."
            # A failed rollback is NOT a reason to retry. Wait, inspect and
            # require byte-for-byte agreement with the old owned installation.
            $restored=Inspect $Info.Dir
            if(!$restored.Owned -or $restored.Conflict -or $restored.Version -ne $oldVersion -or !(Test-Path -LiteralPath $restored.Asi -PathType Leaf)){
                throw 'Rollback could not be verified; previous backup retained. Manual recovery required.'
            }
            Wait-UpdateReady $restored $GameName -Report $Report
            if((Get-UpdateFingerprint $restored) -cne $before){throw 'Rollback fingerprint mismatch; no retry attempted. Previous backup retained.'}
        }
    }
}
function Test-InstallVersion([string]$Current,[string]$New){
    if($Current -notmatch '^\d+\.\d+\.\d+$Info,[string]$Source,$Release,[bool]$Heartbeat){
    $backup=New-Backup $Info.Dir
    $journal=New-Object 'System.Collections.Generic.List[object]'
    $stage=Join-Path $backup 'stage';$placed=@()
    try{
        New-Item -ItemType Directory -Path $stage | Out-Null
        Copy-Item -LiteralPath (Join-Path $Source 'payload/BetterVitals.asi') -Destination $stage
        Copy-Item -LiteralPath (Join-Path $Source 'payload/BetterVitals') -Destination $stage -Recurse
        $new=Join-Path $stage 'BetterVitals'
        # Only the two verified package scripts may be unblocked. Never change
        # PowerShell policy or strip the Internet mark from unrelated files.
        foreach($name in @('AutoUpdate.ps1','UpdateManager.ps1')){
            $scriptPath=Join-Path $new $name
            $entry=$Release.files.PSObject.Properties["BetterVitals/$name"]
            if(!$entry -or !(Test-Path -LiteralPath $scriptPath -PathType Leaf) -or
                (Get-FileHash -LiteralPath $scriptPath -Algorithm SHA256).Hash -ine $entry.Value){
                throw "Staged updater checksum mismatch: $name"
            }
            Unblock-File -LiteralPath $scriptPath
        }
        $settings=Join-Path $Info.Assets 'settings.ini'
        $content=if(Test-Path -LiteralPath $settings -PathType Leaf){Get-Content -LiteralPath $settings -Raw}else{''}
        $content=($content -replace '(?im)^\s*(?:heartbeat|auto_update|radar_visual)\s*=.*(?:\r?\n|$)','').Trim()
        $value=if($Heartbeat){'1'}else{'0'}
        Set-Content -LiteralPath (Join-Path $new 'settings.ini') -Value (($content+[Environment]::NewLine+"heartbeat=$value`nauto_update=1`nradar_visual=1").Trim()) -Encoding ASCII
        Import-Calibration $Info $new
        foreach($name in @("calibration-v22.txt","calibration-v221.txt","calibration-v229.txt","calibration-v2212.txt")){
            $cal=Join-Path $Info.Assets $name
            if(Test-Path -LiteralPath $cal -PathType Leaf){Copy-Item -LiteralPath $cal -Destination $new -Force}
        }
        @{id='gta-vi-better-vitals';version=$Release.version;installed=(Get-Date -Format 'o');sha256=$Release.asi_sha256} | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $new $Marker) -Encoding UTF8
        Park-Old $Info $backup $journal
        Move-Item -LiteralPath (Join-Path $stage 'BetterVitals') -Destination $Info.Assets
        $placed+=$Info.Assets
        Move-Item -LiteralPath (Join-Path $stage 'BetterVitals.asi') -Destination $Info.Asi
        $placed+=$Info.Asi
        Save-History $Info.Dir
        if($journal.Count){Write-Host "  Previous files saved: $backup" -ForegroundColor DarkGray}
    }catch{
        $failure=$_
        foreach($p in $placed){Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue}
        Restore-Journal $journal
        throw $failure
    }finally{
        if(Test-Path -LiteralPath $stage){Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue}
        if((Test-Path -LiteralPath $backup) -and !(Get-ChildItem -LiteralPath $backup -Force | Select-Object -First 1)){Remove-Item -LiteralPath $backup -Force -ErrorAction SilentlyContinue}
    }
}
function Apply-Uninstall($Info){
    $backup=New-Backup $Info.Dir
    $journal=New-Object 'System.Collections.Generic.List[object]'
    try{
        Park-Old $Info $backup $journal
        Save-History $Info.Dir $true
        Write-Host "  Removed files saved in: $backup" -ForegroundColor DarkGray
    }catch{Restore-Journal $journal;throw}
}
function Get-Latest([int]$TimeoutSeconds=30){
    [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
    $r=Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/releases/latest" -Headers @{'User-Agent'='GTA-VI-Better-Vitals-Manager';Accept='application/vnd.github+json'} -TimeoutSec $TimeoutSeconds
    if(!$r -or $r.draft -or $r.prerelease -or $r.tag_name -notmatch '^v?(\d+\.\d+(?:\.\d+)?)$'){throw 'No compatible stable release is available.'}
    $v=[version]$Matches[1]
    if($v.Major -lt 2){throw 'Rust 2.0 Stable is not published yet. Your installation was not changed.'}
    $version="$($v.Major).$($v.Minor).$([Math]::Max(0,$v.Build))"
    $name="GTA-VI-Better-Vitals-$version-Windows.zip"
    $assets=@($r.assets | Where-Object {$_.name -ceq $name})
    if($assets.Count -ne 1){throw "Official Windows archive not found: $name"}
    return [PSCustomObject]@{Version=$version;Tag=$r.tag_name;Asset=$assets[0];Assets=$r.assets}
}
function Download-Release($Latest,[string]$Temp,[int]$TimeoutSeconds=120){
    $a=$Latest.Asset
    $expected="https://github.com/$Repo/releases/download/$($Latest.Tag)/$($a.name)"
    if($a.browser_download_url -cne $expected -or [long]$a.size -gt 67108864){throw 'Unexpected release download address or size.'}
    $hash=''
    if($a.digest -match '^sha256:([a-fA-F0-9]{64})$'){$hash=$Matches[1]}
    else{
        $side=@($Latest.Assets | Where-Object {$_.name -ceq ($a.name+'.sha256')})
        if($side.Count -ne 1 -or $side[0].browser_download_url -cne ($expected+'.sha256') -or [long]$side[0].size -gt 4096){throw 'Official SHA-256 checksum unavailable. Update cancelled.'}
        $check=Join-Path $Temp 'checksum.txt'
        Invoke-WebRequest -UseBasicParsing -Uri ($expected+'.sha256') -OutFile $check -Headers @{'User-Agent'='BetterVitals-Manager'} -TimeoutSec ([Math]::Min(30,$TimeoutSeconds))
        if((Get-Content -LiteralPath $check -Raw).Trim() -notmatch '^([a-fA-F0-9]{64})(?:\s+.*)?$'){throw 'Invalid checksum format.'}
        $hash=$Matches[1]
    }
    $zip=Join-Path $Temp 'release.zip'
    Write-Host '  Downloading official release...' -ForegroundColor Cyan
    Invoke-WebRequest -UseBasicParsing -Uri $expected -OutFile $zip -Headers @{'User-Agent'='BetterVitals-Manager'} -TimeoutSec $TimeoutSeconds
    if((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ine $hash){throw 'Download checksum mismatch. No files changed.'}
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $z=[IO.Compression.ZipFile]::OpenRead($zip)
    try{
        $total=0L;$names=@{}
        foreach($e in $z.Entries){
            $n=$e.FullName.Replace('\','/')
            if($n -match '(^/|:|(^|/)\.\.(/|$))' -or $names.ContainsKey($n)){throw 'Unsafe or duplicate ZIP path.'}
            $names[$n]=1;$total+=$e.Length
            if($total -gt 134217728){throw 'Extracted release exceeds 128 MB.'}
        }
    }finally{$z.Dispose()}
    $out=Join-Path $Temp 'extracted'
    Expand-Archive -LiteralPath $zip -DestinationPath $out
    $r=Read-Package $out
    if($r.version -ne $Latest.Version){throw 'Release manifest does not match GitHub tag.'}
    return $out
}
function Reminder{
    Write-Host ''
    Write-Host '  IMPORTANT - TURN OFF NATIVE PLAYER VITALS' -ForegroundColor Yellow
    Write-Host '  Settings > Interface > Player / Vehicle Status'
    Write-Host '  Player Vitals: Off (None). Keep the minimap enabled.'
    Write-Host '  Page Up: toggle Better Vitals. No other hotkey.'
}
function Invoke-Manager{
    while($true){
        $target=Select-Target
        if(!$target){return}
        $info=Inspect $target
        if($info.Conflict){Write-Host '  Unrecognized Better Vitals files found. They will not be overwritten.' -ForegroundColor Yellow}
        elseif(($Action -eq 'Uninstall' -or $Action -eq 'Update') -and !$info.Owned -and !$info.Legacy.Count){Write-Host '  No existing installation in this folder.' -ForegroundColor Yellow}
        else{break}
        if(!(Yes 'Choose a different folder?')){return}
        $Directory=''
    }
    Banner "$Action  /  Step 2 of 3 - Review"
    Write-Host "  Target: $target"
    if($info.Owned){Write-Host "  Current version: $($info.Version)"}
    elseif($info.Legacy.Count){Write-Host '  Current version: Lua (will be safely backed up)'}
    else{Write-Host '  Current version: Not installed'}
    $temp=$null
    try{
        if($Action -eq 'Update'){
            Write-Host '  Checking GitHub for the latest stable version...' -ForegroundColor Cyan
            $latest=Get-Latest
            if($info.Version -match '^\d+\.\d+\.\d+$' -and [version]$info.Version -ge [version]$latest.Version){Write-Host "  Already up to date ($($info.Version))." -ForegroundColor Green;return}
            Write-Host "  Available: $($latest.Version)" -ForegroundColor Green
            if(!(Yes 'Download this stable update?')){return}
            $temp=Join-Path ([IO.Path]::GetTempPath()) ('BetterVitals-'+[guid]::NewGuid().ToString('N'))
            New-Item -ItemType Directory -Path $temp | Out-Null
            $source=Download-Release $latest $temp
            $release=Read-Package $source
        }elseif($Action -eq 'Install'){
            $source=$PackageRoot;$release=Read-Package $source
            if(!(Test-InstallVersion $info.Version $release.version)){throw 'A newer version is installed. Use Update instead.'}
            Write-Host "  Installing: $($release.version)" -ForegroundColor Green
        }
        if($Action -ne 'Uninstall'){
            $heartbeat=Get-Heartbeat $info
        }
        Write-Host ''
        Write-Host '  Close GTA VI and the selected launcher before continuing.' -ForegroundColor Yellow
        if(!(Yes 'Are both closed?')){Write-Host '  Cancelled. No files changed.';return}
        if($env:OS -eq 'Windows_NT'){
            $running=@(Get-Process -ErrorAction SilentlyContinue | Where-Object {
                try{$_.Path -and $_.Path.StartsWith((Split-Path -Parent $target)+'\',[StringComparison]::OrdinalIgnoreCase) -and $_.ProcessName -match '(?i)vodka|larp|darner|gta|vise'}catch{$false}
            })
            if($running.Count){throw 'Launcher/game still running in this location. Close it and retry.'}
        }
        if(!(Yes "Confirm $Action?")){Write-Host '  Cancelled. No files changed.';return}
        $info=Inspect $target
        if($info.Conflict){throw 'New file conflict detected. Nothing changed.'}
        Banner "$Action  /  Step 3 of 3 - Applying"
        if($Action -eq 'Uninstall'){
            Apply-Uninstall $info
            Write-Host '  SUCCESS - Better Vitals removed.' -ForegroundColor Green
            Write-Host '  Re-enable Player Vitals in game if desired.'
        }else{
            Apply-Install $info $source $release $heartbeat
            Write-Host "  SUCCESS - Better Vitals $($release.version) installed." -ForegroundColor Green
            Reminder
        }
    }finally{
        if($temp -and (Test-Path -LiteralPath $temp)){Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue}
    }
}
if($MyInvocation.InvocationName -ne '.'){
    while($true){
        try{Invoke-Manager;exit 0}
        catch{
            Write-Host ''
            Write-Host "  Could not complete $Action." -ForegroundColor Yellow
            Write-Host "  $($_.Exception.Message)" -ForegroundColor Yellow
            Write-Host '  Existing backups are kept.'
            if(!(Yes 'Return to launcher selection?')){exit 1}
            $Directory=''
        }
    }
}
){return $true}
    $v=[version]$Current;$n=[version]$New
    return ($v -le $n -or ($n -eq [version]'2.1.0' -and $v -gt $n -and $v -le [version]'2.2.16'))
}
function Apply-Install($Info,[string]$Source,$Release,[bool]$Heartbeat){
    $backup=New-Backup $Info.Dir
    $journal=New-Object 'System.Collections.Generic.List[object]'
    $stage=Join-Path $backup 'stage';$placed=@()
    try{
        New-Item -ItemType Directory -Path $stage | Out-Null
        Copy-Item -LiteralPath (Join-Path $Source 'payload/BetterVitals.asi') -Destination $stage
        Copy-Item -LiteralPath (Join-Path $Source 'payload/BetterVitals') -Destination $stage -Recurse
        $new=Join-Path $stage 'BetterVitals'
        # Only the two verified package scripts may be unblocked. Never change
        # PowerShell policy or strip the Internet mark from unrelated files.
        foreach($name in @('AutoUpdate.ps1','UpdateManager.ps1')){
            $scriptPath=Join-Path $new $name
            $entry=$Release.files.PSObject.Properties["BetterVitals/$name"]
            if(!$entry -or !(Test-Path -LiteralPath $scriptPath -PathType Leaf) -or
                (Get-FileHash -LiteralPath $scriptPath -Algorithm SHA256).Hash -ine $entry.Value){
                throw "Staged updater checksum mismatch: $name"
            }
            Unblock-File -LiteralPath $scriptPath
        }
        $settings=Join-Path $Info.Assets 'settings.ini'
        $content=if(Test-Path -LiteralPath $settings -PathType Leaf){Get-Content -LiteralPath $settings -Raw}else{''}
        $content=($content -replace '(?im)^\s*heartbeat\s*=.*(?:\r?\n|$)','').Trim()
        $value=if($Heartbeat){'1'}else{'0'}
        Set-Content -LiteralPath (Join-Path $new 'settings.ini') -Value (($content+[Environment]::NewLine+"heartbeat=$value").Trim()) -Encoding ASCII
        Import-Calibration $Info $new
        foreach($name in @("calibration-v22.txt","calibration-v221.txt","calibration-v229.txt","calibration-v2212.txt")){
            $cal=Join-Path $Info.Assets $name
            if(Test-Path -LiteralPath $cal -PathType Leaf){Copy-Item -LiteralPath $cal -Destination $new -Force}
        }
        @{id='gta-vi-better-vitals';version=$Release.version;installed=(Get-Date -Format 'o');sha256=$Release.asi_sha256} | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $new $Marker) -Encoding UTF8
        Park-Old $Info $backup $journal
        Move-Item -LiteralPath (Join-Path $stage 'BetterVitals') -Destination $Info.Assets
        $placed+=$Info.Assets
        Move-Item -LiteralPath (Join-Path $stage 'BetterVitals.asi') -Destination $Info.Asi
        $placed+=$Info.Asi
        Save-History $Info.Dir
        if($journal.Count){Write-Host "  Previous files saved: $backup" -ForegroundColor DarkGray}
    }catch{
        $failure=$_
        foreach($p in $placed){Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue}
        Restore-Journal $journal
        throw $failure
    }finally{
        if(Test-Path -LiteralPath $stage){Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue}
        if((Test-Path -LiteralPath $backup) -and !(Get-ChildItem -LiteralPath $backup -Force | Select-Object -First 1)){Remove-Item -LiteralPath $backup -Force -ErrorAction SilentlyContinue}
    }
}
function Apply-Uninstall($Info){
    $backup=New-Backup $Info.Dir
    $journal=New-Object 'System.Collections.Generic.List[object]'
    try{
        Park-Old $Info $backup $journal
        Save-History $Info.Dir $true
        Write-Host "  Removed files saved in: $backup" -ForegroundColor DarkGray
    }catch{Restore-Journal $journal;throw}
}
function Get-Latest([int]$TimeoutSeconds=30){
    [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
    $r=Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/releases/latest" -Headers @{'User-Agent'='GTA-VI-Better-Vitals-Manager';Accept='application/vnd.github+json'} -TimeoutSec $TimeoutSeconds
    if(!$r -or $r.draft -or $r.prerelease -or $r.tag_name -notmatch '^v?(\d+\.\d+(?:\.\d+)?)$'){throw 'No compatible stable release is available.'}
    $v=[version]$Matches[1]
    if($v.Major -lt 2){throw 'Rust 2.0 Stable is not published yet. Your installation was not changed.'}
    $version="$($v.Major).$($v.Minor).$([Math]::Max(0,$v.Build))"
    $name="GTA-VI-Better-Vitals-$version-Windows.zip"
    $assets=@($r.assets | Where-Object {$_.name -ceq $name})
    if($assets.Count -ne 1){throw "Official Windows archive not found: $name"}
    return [PSCustomObject]@{Version=$version;Tag=$r.tag_name;Asset=$assets[0];Assets=$r.assets}
}
function Download-Release($Latest,[string]$Temp,[int]$TimeoutSeconds=120){
    $a=$Latest.Asset
    $expected="https://github.com/$Repo/releases/download/$($Latest.Tag)/$($a.name)"
    if($a.browser_download_url -cne $expected -or [long]$a.size -gt 67108864){throw 'Unexpected release download address or size.'}
    $hash=''
    if($a.digest -match '^sha256:([a-fA-F0-9]{64})$'){$hash=$Matches[1]}
    else{
        $side=@($Latest.Assets | Where-Object {$_.name -ceq ($a.name+'.sha256')})
        if($side.Count -ne 1 -or $side[0].browser_download_url -cne ($expected+'.sha256') -or [long]$side[0].size -gt 4096){throw 'Official SHA-256 checksum unavailable. Update cancelled.'}
        $check=Join-Path $Temp 'checksum.txt'
        Invoke-WebRequest -UseBasicParsing -Uri ($expected+'.sha256') -OutFile $check -Headers @{'User-Agent'='BetterVitals-Manager'} -TimeoutSec ([Math]::Min(30,$TimeoutSeconds))
        if((Get-Content -LiteralPath $check -Raw).Trim() -notmatch '^([a-fA-F0-9]{64})(?:\s+.*)?$'){throw 'Invalid checksum format.'}
        $hash=$Matches[1]
    }
    $zip=Join-Path $Temp 'release.zip'
    Write-Host '  Downloading official release...' -ForegroundColor Cyan
    Invoke-WebRequest -UseBasicParsing -Uri $expected -OutFile $zip -Headers @{'User-Agent'='BetterVitals-Manager'} -TimeoutSec $TimeoutSeconds
    if((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ine $hash){throw 'Download checksum mismatch. No files changed.'}
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $z=[IO.Compression.ZipFile]::OpenRead($zip)
    try{
        $total=0L;$names=@{}
        foreach($e in $z.Entries){
            $n=$e.FullName.Replace('\','/')
            if($n -match '(^/|:|(^|/)\.\.(/|$))' -or $names.ContainsKey($n)){throw 'Unsafe or duplicate ZIP path.'}
            $names[$n]=1;$total+=$e.Length
            if($total -gt 134217728){throw 'Extracted release exceeds 128 MB.'}
        }
    }finally{$z.Dispose()}
    $out=Join-Path $Temp 'extracted'
    Expand-Archive -LiteralPath $zip -DestinationPath $out
    $r=Read-Package $out
    if($r.version -ne $Latest.Version){throw 'Release manifest does not match GitHub tag.'}
    return $out
}
function Reminder{
    Write-Host ''
    Write-Host '  IMPORTANT - TURN OFF NATIVE PLAYER VITALS' -ForegroundColor Yellow
    Write-Host '  Settings > Interface > Player / Vehicle Status'
    Write-Host '  Player Vitals: Off (None). Keep the minimap enabled.'
    Write-Host '  Page Up: toggle Better Vitals. No other hotkey.'
}
function Invoke-Manager{
    while($true){
        $target=Select-Target
        if(!$target){return}
        $info=Inspect $target
        if($info.Conflict){Write-Host '  Unrecognized Better Vitals files found. They will not be overwritten.' -ForegroundColor Yellow}
        elseif(($Action -eq 'Uninstall' -or $Action -eq 'Update') -and !$info.Owned -and !$info.Legacy.Count){Write-Host '  No existing installation in this folder.' -ForegroundColor Yellow}
        else{break}
        if(!(Yes 'Choose a different folder?')){return}
        $Directory=''
    }
    Banner "$Action  /  Step 2 of 3 - Review"
    Write-Host "  Target: $target"
    if($info.Owned){Write-Host "  Current version: $($info.Version)"}
    elseif($info.Legacy.Count){Write-Host '  Current version: Lua (will be safely backed up)'}
    else{Write-Host '  Current version: Not installed'}
    $temp=$null
    try{
        if($Action -eq 'Update'){
            Write-Host '  Checking GitHub for the latest stable version...' -ForegroundColor Cyan
            $latest=Get-Latest
            if($info.Version -match '^\d+\.\d+\.\d+$' -and [version]$info.Version -ge [version]$latest.Version){Write-Host "  Already up to date ($($info.Version))." -ForegroundColor Green;return}
            Write-Host "  Available: $($latest.Version)" -ForegroundColor Green
            if(!(Yes 'Download this stable update?')){return}
            $temp=Join-Path ([IO.Path]::GetTempPath()) ('BetterVitals-'+[guid]::NewGuid().ToString('N'))
            New-Item -ItemType Directory -Path $temp | Out-Null
            $source=Download-Release $latest $temp
            $release=Read-Package $source
        }elseif($Action -eq 'Install'){
            $source=$PackageRoot;$release=Read-Package $source
            if($info.Version -match '^\d+\.\d+\.\d+$' -and [version]$info.Version -gt [version]$release.version){throw 'A newer version is installed. Use Update instead.'}
            Write-Host "  Installing: $($release.version)" -ForegroundColor Green
        }
        if($Action -ne 'Uninstall'){
            $default=Get-Heartbeat $info;$desc=if($default){'ON'}else{'OFF'}
            Write-Host ''
            Write-Host "  [1] Keep preference / default ($desc)"
            Write-Host '  [2] Heartbeat enabled'
            Write-Host '  [3] Silent (visual warnings only)'
            Write-Host '  [Q] Cancel'
            $choice=Ask 'Audio [1]' @('1','2','3','Q') '1'
            if($choice -eq 'Q'){return}
            $heartbeat=if($choice -eq '1'){$default}else{$choice -eq '2'}
        }
        Write-Host ''
        Write-Host '  Close GTA VI and the selected launcher before continuing.' -ForegroundColor Yellow
        if(!(Yes 'Are both closed?')){Write-Host '  Cancelled. No files changed.';return}
        if($env:OS -eq 'Windows_NT'){
            $running=@(Get-Process -ErrorAction SilentlyContinue | Where-Object {
                try{$_.Path -and $_.Path.StartsWith((Split-Path -Parent $target)+'\',[StringComparison]::OrdinalIgnoreCase) -and $_.ProcessName -match '(?i)vodka|larp|darner|gta|vise'}catch{$false}
            })
            if($running.Count){throw 'Launcher/game still running in this location. Close it and retry.'}
        }
        if(!(Yes "Confirm $Action?")){Write-Host '  Cancelled. No files changed.';return}
        $info=Inspect $target
        if($info.Conflict){throw 'New file conflict detected. Nothing changed.'}
        Banner "$Action  /  Step 3 of 3 - Applying"
        if($Action -eq 'Uninstall'){
            Apply-Uninstall $info
            Write-Host '  SUCCESS - Better Vitals removed.' -ForegroundColor Green
            Write-Host '  Re-enable Player Vitals in game if desired.'
        }else{
            Apply-Install $info $source $release $heartbeat
            Write-Host "  SUCCESS - Better Vitals $($release.version) installed." -ForegroundColor Green
            Reminder
        }
    }finally{
        if($temp -and (Test-Path -LiteralPath $temp)){Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue}
    }
}
if($MyInvocation.InvocationName -ne '.'){
    while($true){
        try{Invoke-Manager;exit 0}
        catch{
            Write-Host ''
            Write-Host "  Could not complete $Action." -ForegroundColor Yellow
            Write-Host "  $($_.Exception.Message)" -ForegroundColor Yellow
            Write-Host '  Existing backups are kept.'
            if(!(Yes 'Return to launcher selection?')){exit 1}
            $Directory=''
        }
    }
}
