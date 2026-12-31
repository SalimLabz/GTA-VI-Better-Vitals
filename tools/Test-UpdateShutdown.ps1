$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Manager-220.ps1')
function Mock-Process([bool]$Exited,[int]$Id){
    $p=[pscustomobject]@{HasExited=$Exited;Id=$Id;ProcessName='tequila';Path='C:\test\native\tequila.exe'}
    $p | Add-Member -MemberType ScriptMethod -Name Dispose -Value {}
    return $p
}
# Confirm exited handles aren't mistaken for live processes.
function Get-Process {param($Name,$ErrorAction) Mock-Process $true 123}
if(@(Get-LiveGameBlockers 'tequila').Count){throw 'Exited process not ignored'}
Assert-GameExited 'tequila'
# Confirm matching live processes remain protected.
function Get-Process {param($Name,$ErrorAction) Mock-Process $false 124}
if(@(Get-LiveGameBlockers 'tequila').Count -ne 1){throw 'Live process missed'}
$blocked=$false
try{Assert-GameExited 'tequila'}catch{if($_.Exception.Message -like 'Game runner restarted*PID 124*'){$blocked=$true}else{throw}}
if(!$blocked){throw 'Live process did not prevent installation'}
# Confirm transient shutdown clears and a persistent process times out.
$script:Polls=0
function Get-Process {param($Name,$ErrorAction) $script:Polls++; Mock-Process ($script:Polls -ge 3) 125}
Wait-GameShutdown 'tequila' -TimeoutSeconds 2 -PollMilliseconds 50
if($script:Polls -lt 3){throw 'Did not wait for shutdown'}
function Get-Process {param($Name,$ErrorAction) Mock-Process $false 126}
$blocked=$false
try{Wait-GameShutdown 'tequila' -TimeoutSeconds 1 -PollMilliseconds 50}catch{if($_.Exception.Message -like 'Game processes still running*'){$blocked=$true}else{throw}}
if(!$blocked){throw 'Persistent live process failed to block update'}
Remove-Item Function:Get-Process
# In an actual Windows session verify the current runner is positively detected.
$name=(Get-Process -Id $PID).ProcessName
if(!(@(Get-LiveGameBlockers $name) -match "PID $PID \(")){throw 'Actual live process missing'}
# Verify scripts parse under PowerShell 5.1.
foreach($n in @('AutoUpdate.ps1','Manager-220.ps1')){
    $tokens=$null;$errors=$null
    [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot $n),[ref]$tokens,[ref]$errors)|Out-Null
    if($errors.Count){throw ($errors|Out-String)}
}
Write-Host 'Exited, live, transient, timeout, actual runner and PowerShell 5.1 parse checks passed.'
