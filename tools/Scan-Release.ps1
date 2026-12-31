param([Parameter(Mandatory=$true)][string]$Path)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath $Path).Path
$status=Get-MpComputerStatus
if(!$status.AMServiceEnabled -or !$status.AntivirusEnabled){throw 'Microsoft Defender is not available; publication held.'}
$before=@{}
Get-ChildItem -LiteralPath $root -Recurse -File | ForEach-Object {$before[$_.FullName]=(Get-FileHash -LiteralPath $_.FullName).Hash}
$started=Get-Date
Start-MpScan -ScanType CustomScan -ScanPath $root
$detected=@(Get-MpThreatDetection | Where-Object {
    $_.InitialDetectionTime -ge $started.AddMinutes(-1) -and
    (($_.Resources -join ' ') -like "*$root*")
})
if($detected.Count){throw 'Defender reported a detection; publication held.'}
foreach($file in $before.Keys){if(!(Test-Path -LiteralPath $file -PathType Leaf) -or (Get-FileHash -LiteralPath $file).Hash -ne $before[$file]){throw "Scan changed or removed a build artifact: $file"}}
Write-Host "Defender custom scan completed; $($before.Count) file hashes unchanged. This is not a Microsoft submission verdict."
