param([Parameter(Mandatory=$true)][ValidateSet('Install','Update','Uninstall')][string]$Action)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$repo = 'SalimLabz/GTA-VI-Better-Vitals'
$legacy = 'vice' + 'hud'
$ProgressPreference = 'SilentlyContinue'
function Choose-Scripts {
    Write-Host 'Select your launcher:' -ForegroundColor Cyan
    Write-Host '  1. VODKA (default installation)'
    Write-Host '  2. Custom ViceLua-compatible launcher or scripts folder'
    $choice = Read-Host 'Choice'
    if ($choice -eq '1') { return (Join-Path $env:LOCALAPPDATA 'VODKA\mods\scripts') }
    if ($choice -ne '2') { throw 'Invalid choice.' }
    $path = (Read-Host 'Enter the launcher folder or its existing scripts folder').Trim().Trim('"')
    if (-not (Test-Path -LiteralPath $path -PathType Container)) { throw 'Folder not found.' }
    $path = (Resolve-Path -LiteralPath $path).Path
    if ((Split-Path -Leaf $path) -eq 'scripts') { return $path }
    if (Test-Path -LiteralPath (Join-Path $path 'mods') -PathType Container) { return (Join-Path $path 'mods\scripts') }
    if ((Split-Path -Leaf $path) -eq 'mods') { return (Join-Path $path 'scripts') }
    if (Test-Path -LiteralPath (Join-Path $path 'scripts') -PathType Container) { return (Join-Path $path 'scripts') }
    throw 'No compatible scripts directory found. Select the actual ViceLua scripts directory.'
}
function Read-Manifest([string]$dir) {
    $file = Join-Path $dir 'manifest.ini'
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { throw "Unrecognized mod directory: $dir" }
    $content = Get-Content -LiteralPath $file -Raw
    if ($content -notmatch '(?im)^id\s*=\s*(bettervitals|vicehud)\s*$') { throw "Unrecognized mod: $dir" }
    if ($content -notmatch '(?im)^version\s*=\s*([0-9]+\.[0-9]+(?:\.[0-9]+)?)\s*$') { throw "Invalid mod version: $dir" }
    return [version]$Matches[1]
}
function Audio-Choice([string]$existing) {
    if ($Action -eq 'Update' -and $existing) {
        $lua = Get-Content -LiteralPath (Join-Path $existing 'main.lua') -Raw
        return ($lua -notmatch 'heartbeatEnabled\s*=\s*false')
    }
    Write-Host '  1. Heartbeat enabled (recommended)'
    Write-Host '  2. Silent (visual warning only)'
    $value = Read-Host 'Audio option'
    if ($value -notin @('1','2')) { throw 'Invalid audio option.' }
    return ($value -eq '1')
}
function Reminder {
    Write-Host ''
    Write-Host '============================================================' -ForegroundColor Yellow
    Write-Host ' IMPORTANT: DISABLE THE NATIVE VITALS BEFORE PLAYING!' -ForegroundColor Yellow
    Write-Host ' Settings > Interface > Player / Vehicle Status' -ForegroundColor White
    Write-Host ' Player Vitals: Off (None)' -ForegroundColor White
    Write-Host ' Keep the minimap enabled. Page Up toggles Better Vitals.' -ForegroundColor White
    Write-Host '============================================================' -ForegroundColor Yellow
}
$temp = $null
$stage = $null
$backup = $null
$existing = $null
$installed = $false
try {
    $Host.UI.RawUI.WindowTitle = "GTA VI Better Vitals - $Action"
    Write-Host "GTA VI Better Vitals | $Action" -ForegroundColor Magenta
    Write-Host 'Close the game and launcher before continuing.'
    if ((Read-Host 'Are both closed? [y/N]') -ne 'y') { throw 'Cancelled.' }
    $scripts = Choose-Scripts
    $parent = Split-Path -Parent $scripts
    if (-not (Test-Path -LiteralPath $parent -PathType Container)) { throw "Launcher mods directory not found: $parent" }
    if (-not (Test-Path -LiteralPath (Join-Path $parent 'ViceLua.asi') -PathType Leaf)) {
        Write-Host 'ViceLua.asi was not found beside the scripts folder.' -ForegroundColor Yellow
        if ((Read-Host 'Continue only if this launcher supports ViceLua API 2 [y/N]') -ne 'y') { throw 'Cancelled.' }
    }
    $target = Join-Path $scripts 'bettervitals'
    $old = Join-Path $scripts $legacy
    foreach ($candidate in @($target,$old)) {
        if (Test-Path -LiteralPath $candidate) {
            $null = Read-Manifest $candidate
            if ($existing) { throw 'Two installations found. Remove the duplicate manually before continuing.' }
            $existing=$candidate
        }
    }
    Write-Host "Destination: $target" -ForegroundColor Cyan
    if ($Action -eq 'Uninstall') {
        if (-not $existing) { throw 'No installation found.' }
        if ((Read-Host 'Remove Better Vitals? [y/N]') -ne 'y') { throw 'Cancelled.' }
        $backup = Join-Path $parent ('Better-Vitals-Backup-' + [guid]::NewGuid().ToString('N'))
        Move-Item -LiteralPath $existing -Destination $backup
        Write-Host "Uninstalled. Backup: $backup" -ForegroundColor Green
        Write-Host 'Re-enable Player Vitals in the game settings if desired.'
        exit 0
    }
    $source = Join-Path $root 'scripts\bettervitals'
    if ($Action -eq 'Update') {
        if (-not $existing) { throw 'No installation found. Run Install first.' }
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $headers = @{'User-Agent'='GTA-VI-Better-Vitals-Updater';'Accept'='application/vnd.github+json'}
        $release = Invoke-RestMethod -Uri "https://api.github.com/repos/$repo/releases/latest" -Headers $headers
        if ($release.tag_name -notmatch '^v(\d+\.\d+(?:\.\d+)?)$') { throw 'Unexpected release tag.' }
        $version = $Matches[1]; $tag = $release.tag_name
        if ((Read-Manifest $existing) -ge [version]$version) { Write-Host 'Already up to date.' -ForegroundColor Green; Reminder; exit 0 }
        if ((Read-Host "Install release $version? [y/N]") -ne 'y') { throw 'Cancelled.' }
        $name = "GTA-VI-Better-Vitals-$version-Windows.zip"
        $temp = Join-Path ([IO.Path]::GetTempPath()) ('BetterVitals-' + [guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $temp | Out-Null
        $zip = Join-Path $temp $name
        $asset = @($release.assets | Where-Object { $_.name -eq $name }) | Select-Object -First 1
        if ($asset) {
            $url = "https://github.com/$repo/releases/download/$tag/$name"
        } else {
            $url = "https://raw.githubusercontent.com/$repo/$tag/downloads/$name"
        }
        Invoke-WebRequest -UseBasicParsing -Uri $url -Headers @{'User-Agent'='GTA-VI-Better-Vitals-Updater'} -OutFile $zip
        if ($asset -and $asset.digest -match '^sha256:([a-fA-F0-9]{64})$') {
            if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ne $Matches[1]) { throw 'Release checksum mismatch.' }
        }
        Expand-Archive -LiteralPath $zip -DestinationPath (Join-Path $temp 'package')
        $source = Join-Path $temp 'package\scripts\bettervitals'
        if ((Read-Manifest $source) -ne [version]$version) { throw 'Downloaded package version does not match the release.' }
    }
    $version = Read-Manifest $source
    if ($existing -and (Read-Manifest $existing) -gt $version) { throw 'The installed version is newer. Use Update instead.' }
    $heartbeat = Audio-Choice $existing
    if ((Read-Host "Confirm $Action to the destination above [y/N]") -ne 'y') { throw 'Cancelled.' }
    New-Item -ItemType Directory -Path $scripts -Force | Out-Null
    $stage = Join-Path $parent ('Better-Vitals-Stage-' + [guid]::NewGuid().ToString('N'))
    Copy-Item -LiteralPath $source -Destination $stage -Recurse
    $luaPath = Join-Path $stage 'main.lua'
    $lua = Get-Content -LiteralPath $luaPath -Raw
    if ($lua -notmatch 'heartbeatEnabled\s*=\s*(true|false)') { throw 'Invalid audio configuration.' }
    $lua = $lua -replace 'heartbeatEnabled\s*=\s*(true|false)', ('heartbeatEnabled=' + $heartbeat.ToString().ToLowerInvariant())
    [IO.File]::WriteAllText($luaPath,$lua,(New-Object Text.UTF8Encoding($false)))
    if ($existing) {
        $store = Join-Path $existing 'store.json'
        if (Test-Path -LiteralPath $store -PathType Leaf) { Copy-Item -LiteralPath $store -Destination (Join-Path $stage 'store.json') }
        $backup = Join-Path $parent ('Better-Vitals-Backup-' + [guid]::NewGuid().ToString('N'))
        Move-Item -LiteralPath $existing -Destination $backup
    }
    Move-Item -LiteralPath $stage -Destination $target
    $installed = $true
    Write-Host "GTA VI Better Vitals $version installed successfully." -ForegroundColor Green
    if ($backup) { Write-Host "Previous installation backed up: $backup" }
    Write-Host "Heartbeat: $heartbeat"
    Reminder
} catch {
    if (-not $installed -and $backup -and $existing -and (Test-Path -LiteralPath $backup) -and -not (Test-Path -LiteralPath $existing)) {
        Move-Item -LiteralPath $backup -Destination $existing
    }
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
} finally {
    if ($stage -and (Test-Path -LiteralPath $stage)) { Remove-Item -LiteralPath $stage -Recurse -Force }
    if ($temp -and (Test-Path -LiteralPath $temp)) { Remove-Item -LiteralPath $temp -Recurse -Force }
}
