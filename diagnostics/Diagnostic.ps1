# GTA VI Performance Diagnostic 1.0 - external read-only telemetry
param([ValidateRange(30,180)][int]$Seconds=90,[string]$Label='', [switch]$SelfTest,[switch]$SmokeTest)
$ErrorActionPreference='Stop'
$ProgressPreference='SilentlyContinue'
$inv=[Globalization.CultureInfo]::InvariantCulture
function QpcMs { [double][Diagnostics.Stopwatch]::GetTimestamp()*1000/[Diagnostics.Stopwatch]::Frequency }
function Num($v) { $n=0.0; if([double]::TryParse([string]$v,[Globalization.NumberStyles]::Float,$inv,[ref]$n) -and ![double]::IsInfinity($n) -and ![double]::IsNaN($n)){return $n}; return $null }
function Fmt($n){if($null -ne $n){return ([double]$n).ToString('0.###',$inv)};return ''}
function Percentile($sorted,[double]$p){if($sorted.Count){return $sorted[[Math]::Max(0,[Math]::Min($sorted.Count-1,[int][Math]::Ceiling($p*$sorted.Count)-1))]};return $null}
function Metric($r,[string[]]$names){foreach($n in $names){$prop=$r.PSObject.Properties[$n];if($prop){$v=Num $prop.Value;if($null -ne $v){return $v}}};return $null}
function Analyze-Frames($rows,[int]$targetId,$samples,$hostSamples) {
 # Keep the largest swap chain only: do not mix the game with auxiliary swap chains.
 $valid=@(foreach($r in $rows){
   if([string]$r.ProcessID -ne [string]$targetId){continue}
   $ft=Metric $r @('FrameTime','MsBetweenPresents','MsBetweenAppStart')
   if($null -eq $ft -or $ft -le 0){continue}
   [pscustomobject]@{chain=$r.SwapChainAddress;ft=$ft;qpc=(Metric $r @('CPUStartQPCTime'));display=(Metric $r @('DisplayedTime','MsBetweenDisplayChange'));cpu=(Metric $r @('CPUBusy','MsCPUBusy'));gpu=(Metric $r @('GPUBusy','MsGPUBusy'));gpuwait=(Metric $r @('GPUWait','MsGPUWait'));mode=$r.PresentMode}
 })
 $groups=@($valid|Group-Object chain|Sort-Object Count -Descending)
 if(!$groups.Count){return [pscustomobject]@{Summary=$null;Spikes=@();Chains=@()}}
 $frames=@($groups[0].Group);$sorted=@($frames.ft|Sort-Object);$med=Percentile $sorted .5
 $n=[Math]::Max(1,[int][Math]::Ceiling($sorted.Count*.01))
 $avg=($sorted|Measure-Object -Average).Average
 $slow=($sorted|Select-Object -Last $n|Measure-Object -Average).Average
 $threshold=[Math]::Max(20,2.5*$med)
 $hits=@($frames|Where-Object {$_.ft -ge $threshold})
 $display=@($frames|Where-Object {$null -ne $_.display -and $_.display -gt 0}|ForEach-Object {$_.display}|Sort-Object)
 $summary=[pscustomobject]@{swapchain=$groups[0].Name;frames=$frames.Count;other_chain_frames=$valid.Count-$frames.Count;mean_fps=(Fmt (1000/$avg));one_percent_low_fps=(Fmt (1000/$slow));median_ms=(Fmt $med);p95_ms=(Fmt (Percentile $sorted .95));p99_ms=(Fmt (Percentile $sorted .99));max_ms=(Fmt $sorted[-1]);spike_threshold_ms=(Fmt $threshold);spikes=$hits.Count;over_33ms=@($frames|Where-Object {$_.ft -ge 33.333}).Count;over_50ms=@($frames|Where-Object {$_.ft -ge 50}).Count;over_100ms=@($frames|Where-Object {$_.ft -ge 100}).Count;display_samples=$display.Count;display_p99_ms=(Fmt (Percentile $display .99))}
 $spikes=@(foreach($hit in ($hits|Sort-Object ft -Descending|Select-Object -First 500)){
  $proc=@();$hostSample=$null
  if($null -ne $hit.qpc){
    $proc=@($samples|Where-Object { $hit.qpc -ge $_.interval_start_qpc_ms -and $hit.qpc -lt $_.interval_end_qpc_ms })
    $hostSample=$hostSamples|Where-Object { [Math]::Abs($_.qpc_ms-$hit.qpc) -le 3500 }|Sort-Object {[Math]::Abs($_.qpc_ms-$hit.qpc)}|Select-Object -First 1
  }
  $game=$proc|Where-Object {$_.pid -eq $targetId}|Select-Object -First 1
  $top=$proc|Where-Object {$_.pid -ne $targetId}|Sort-Object cpu_cores_pct -Descending|Select-Object -First 1
  $bv=$proc|Where-Object {$_.process -match '^radar_(renderer|reader)$'}
  [pscustomobject]@{qpc_ms=(Fmt $hit.qpc);frametime_ms=(Fmt $hit.ft);display_ms=(Fmt $hit.display);cpu_busy_ms=(Fmt $hit.cpu);gpu_busy_ms=(Fmt $hit.gpu);gpu_wait_ms=(Fmt $hit.gpuwait);present_mode=$hit.mode;game_cpu_cores_pct=$game.cpu_cores_pct;top_other_process=$top.process;top_other_cpu_cores_pct=$top.cpu_cores_pct;bv_cpu_cores_pct=if($bv){($bv|Measure-Object cpu_cores_pct -Sum).Sum}else{''};nearby_system_cpu_pct=$hostSample.cpu_total_pct;nearby_busiest_core_pct=$hostSample.cpu_max_core_pct;nearby_disk_queue=$hostSample.disk_queue;nearby_gpu_engine_pct=$hostSample.gpu_max_engine_pct;nearby_available_ram_mb=$hostSample.ram_available_mb}
 })
 [pscustomobject]@{Summary=$summary;Spikes=$spikes;Chains=@($groups|ForEach-Object {[pscustomobject]@{swapchain=$_.Name;frames=$_.Count}})}
}
if($SelfTest){
 $rows=@(1..100|ForEach-Object {[pscustomobject]@{ProcessID=7;SwapChainAddress='game';FrameTime=if($_ -eq 100){100}else{10};CPUStartQPCTime=1000+$_*10;CPUBusy=5;GPUBusy=8;DisplayedTime=10;PresentMode='test'}})
 $rows+= [pscustomobject]@{ProcessID=7;SwapChainAddress='other';FrameTime=800}
 $psamples=@([pscustomobject]@{pid=7;process='game';cpu_cores_pct=130;interval_start_qpc_ms=1900;interval_end_qpc_ms=2100},[pscustomobject]@{pid=8;process='radar_renderer';cpu_cores_pct=8;interval_start_qpc_ms=1900;interval_end_qpc_ms=2100})
 $out=Analyze-Frames $rows 7 $psamples @()
 if($out.Summary.frames -ne 100 -or $out.Summary.spikes -ne 1 -or $out.Summary.one_percent_low_fps -ne '10' -or $out.Summary.other_chain_frames -ne 1){throw 'Self-test failed'}
 if($out.Spikes[0].top_other_process -ne 'radar_renderer' -or $out.Spikes[0].bv_cpu_cores_pct -ne 8){throw 'Correlation self-test failed'}
 if((Analyze-Frames @() 7 @() @()).Summary){throw 'Empty capture should not report results'}
 Write-Host 'Self-test passed (main swap chain, percentiles, spikes, CPU correlation, empty capture)';exit 0
}
$base=Join-Path $env:LOCALAPPDATA 'GTA-VI-Performance-Diagnostic'
$duration=if($SmokeTest){5}else{$Seconds}
if($SmokeTest){$Label='smoke-test';$base=Join-Path ([IO.Path]::GetTempPath()) ('GTA-VI-Perf-Smoke-'+[guid]::NewGuid().ToString('N'))}
New-Item -ItemType Directory -Force -Path $base|Out-Null
if(!$Label){$Label=Read-Host 'Nom du test (ex. tous-mods, sans-BetterVitals)'}
$Label=($Label -replace '[^a-zA-Z0-9_-]','_');if(!$Label){$Label='test'};if($Label.Length -gt 60){$Label=$Label.Substring(0,60)}
$outDir=Join-Path $base ((Get-Date -Format 'yyyyMMdd-HHmmss')+'-'+$Label+'-'+[guid]::NewGuid().ToString('N').Substring(0,5))
New-Item -ItemType Directory -Path $outDir|Out-Null
$notes=New-Object 'System.Collections.Generic.List[string]'
function Note([string]$s){$notes.Add("$(Get-Date -Format o) $s");Write-Host $s -ForegroundColor DarkGray}
function Save-Csv($items,[string]$name){if(@($items|ForEach-Object {$_}).Count -gt 0){$items|Export-Csv -LiteralPath (Join-Path $outDir $name) -NoTypeInformation -Encoding UTF8}}
function Safe($s){if($null -eq $s){return ''};return ([string]$s).Replace($env:USERPROFILE,'%USERPROFILE%')}
Write-Host 'GTA VI Performance Diagnostic 1.0' -ForegroundColor Cyan
Write-Host 'Lance GTA VI et charge une partie avant ce test. Aucun mod ne sera modifie.'
$pm=Join-Path $base 'PresentMon-2.6.1-x64.exe'
$pmHash='809c339627136cb618b1c702a330045614d90bed42a9a4c74f0d817d8142845a'
$pmUrl='https://github.com/GameTechDev/PresentMon/releases/download/v2.6.1/PresentMon-2.6.1-x64.exe'
$pmOK=$false
if(Test-Path -LiteralPath $pm -PathType Leaf){$pmOK=(Get-FileHash -LiteralPath $pm -Algorithm SHA256).Hash -ieq $pmHash}
if(!$pmOK -and !$SmokeTest){
 Write-Host 'PresentMon portable (Intel, 980 Ko) : mesure des images via ETW. Aucun driver a installer.'
 if((Read-Host 'Telecharger depuis GitHub et verifier SHA-256 ? [O/N]') -match '^(o|oui|y|yes)$'){
   $tmp=Join-Path $base ('presentmon-'+[guid]::NewGuid().ToString('N')+'.download')
   try{
    [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -UseBasicParsing -Uri $pmUrl -OutFile $tmp -TimeoutSec 60
    if((Get-FileHash -LiteralPath $tmp -Algorithm SHA256).Hash -ine $pmHash){throw 'SHA-256 incorrect, binaire non execute.'}
    Move-Item -LiteralPath $tmp -Destination $pm -Force
    $pmOK=$true
   }catch{Note "PresentMon indisponible : $($_.Exception.Message)"}finally{if(Test-Path -LiteralPath $tmp){Remove-Item -LiteralPath $tmp -Force}}
 }
}
if(!$pmOK){Note 'Mode ressources seulement : aucune mesure fiable des frametimes.'}
if($SmokeTest){$game=Get-Process -Id $PID}else{
$all=@(Get-Process|Where-Object {$_.MainWindowHandle -ne 0 -or $_.ProcessName -match '(?i)vodka|larp|darner|gta|vise|vice|leonida'}|Sort-Object CPU -Descending)
Write-Host 'Selectionne le processus du JEU (pas la fenetre du lanceur).'
for($i=0;$i -lt $all.Count;$i++){Write-Host ('[{0}] {1}  PID={2}  {3}' -f ($i+1),$all[$i].ProcessName,$all[$i].Id,$all[$i].MainWindowTitle)}
if(!$all.Count){throw 'Aucun processus de jeu detecte. Lance GTA VI avant le diagnostic.'}
do{$k=0;$ok=[int]::TryParse((Read-Host 'Numero'),[ref]$k) -and $k -ge 1 -and $k -le $all.Count}until($ok)
$game=$all[$k-1]}
$gameId=$game.Id;$gameName=$game.ProcessName
$gamePath=$null;try{$gamePath=$game.Path}catch{}
$roots=New-Object 'System.Collections.Generic.List[string]'
$default=Join-Path $env:LOCALAPPDATA 'VODKA\mods'
if(Test-Path -LiteralPath $default -PathType Container){$roots.Add($default)}
if($gamePath){$parent=Split-Path -Parent $gamePath;foreach($n in @('mods','scripts','plugins')){$r=Join-Path $parent $n;if((Test-Path -LiteralPath $r -PathType Container) -and !($roots -contains $r)){$roots.Add($r)}}}
Write-Host "Dossiers detectes : $($roots -join '; ')"
$extra='';if(!$SmokeTest){$extra=Read-Host 'Autre dossier de mods (Entree pour ignorer)'}
if($extra){$extra=$extra.Trim('"');if(Test-Path -LiteralPath $extra -PathType Container){$r=(Resolve-Path -LiteralPath $extra).Path;if(!($roots -contains $r)){$roots.Add($r)}}}
$inventory=New-Object 'System.Collections.Generic.List[object]'
$seen=@{};$limit=10000;$visited=0
foreach($r in $roots){
 $stack=New-Object 'System.Collections.Generic.Stack[object]';$stack.Push(@($r,0))
 while($stack.Count -and $visited -lt $limit){
  $node=$stack.Pop();$folder=[string]$node[0];$depth=[int]$node[1]
  foreach($f in @(Get-ChildItem -LiteralPath $folder -Force -ErrorAction SilentlyContinue)){
   if(++$visited -gt $limit){break}
   if($f.Attributes -band [IO.FileAttributes]::ReparsePoint){continue}
   if($f.PSIsContainer){if($depth -lt 7 -and $f.Name -notmatch '(?i)backup|cache|^\.git$|^node_modules$'){$stack.Push(@($f.FullName,($depth+1)))};continue}
   if($f.Name -notmatch '(?i)\.(asi|dll|lua|luau|js|ts|cs|py|ps1|exe|asi\.disabled|dll\.disabled|lua\.disabled)$|^(manifest|plugin)\.(ini|json|toml)$'){continue}
   if($seen.ContainsKey($f.FullName)){continue};$seen[$f.FullName]=$true
   $inventory.Add([pscustomobject]@{root=(Safe $r);file=$f.FullName.Substring($r.TrimEnd('\').Length+1);size_bytes=$f.Length;modified_utc=$f.LastWriteTimeUtc.ToString('o');type=$f.Extension;disabled=($f.Name -match '\.disabled$')})
  }
 }
}
if($visited -ge $limit){Note 'Inventaire limite a 10 000 entrees.'}
Save-Csv $inventory 'mods.csv'
$modExes=@($inventory|Where-Object {$_.type -eq '.exe'}|ForEach-Object {[IO.Path]::GetFileNameWithoutExtension($_.file)})
$modules=@()
try{$modules=@(Get-Process -Id $gameId -Module -ErrorAction Stop|ForEach-Object {
 $p=$_.FileName;$match=$false;foreach($r in $roots){if($p.StartsWith($r.TrimEnd('\')+'\',[StringComparison]::OrdinalIgnoreCase)){$match=$true;break}}
 if($match -or $_.ModuleName -match '(?i)\.asi$|vicehook|reshade|script|bettervitals' -or ($env:WINDIR -and !$p.StartsWith($env:WINDIR,[StringComparison]::OrdinalIgnoreCase))){[pscustomobject]@{module=$_.ModuleName;path=(Safe $p);mod_root=$match;version=$_.FileVersionInfo.FileVersion}}
});Save-Csv $modules 'modules.csv'}catch{Note "Modules non accessibles : $($_.Exception.Message)"}
$bv=@(foreach($r in $roots){$cfg=Join-Path $r 'BetterVitals\settings.ini';if(Test-Path -LiteralPath $cfg){Get-Content -LiteralPath $cfg|Where-Object {$_ -match '^\s*(external_render|radar_visual|heartbeat|auto_update|focus_rank)\s*='}}})
$meta=[ordered]@{tool='1.0';label=$Label;duration_requested_s=$duration;game_process=$gameName;game_pid=$gameId;game_path=(Safe $gamePath);logical_processors=[Environment]::ProcessorCount;presentmon=$pmOK;presentmon_version='2.6.1';mod_roots=@($roots|ForEach-Object {Safe $_});better_vitals_settings=$bv;inventory_entries=$inventory.Count;loaded_modules_reported=$modules.Count;qpc_frequency=[Diagnostics.Stopwatch]::Frequency;start_utc=[DateTime]::UtcNow.ToString('o')}
try{$meta.cpu=@(Get-CimInstance Win32_Processor -OperationTimeoutSec 3|Select-Object Name,NumberOfCores,NumberOfLogicalProcessors);$meta.gpu=@(Get-CimInstance Win32_VideoController -OperationTimeoutSec 3|Select-Object Name,DriverVersion);$meta.ram_bytes=(Get-CimInstance Win32_ComputerSystem -OperationTimeoutSec 3).TotalPhysicalMemory;$meta.os=(Get-CimInstance Win32_OperatingSystem -OperationTimeoutSec 3).BuildNumber}catch{Note 'Informations materielles partielles.'}
# Slow CIM providers are disabled after first failure or excessive duration.
$bad=@{}
function Perf([string]$class){
 if($bad.ContainsKey($class)){return}
 $sw=[Diagnostics.Stopwatch]::StartNew()
 try{Get-CimInstance -ClassName $class -OperationTimeoutSec 3 -ErrorAction Stop}catch{$bad[$class]=$true;Note "Compteur indisponible : $class"}
 finally{if($sw.ElapsedMilliseconds -gt 1500){$bad[$class]=$true;Note "Compteur trop lent, arrete : $class"}}
}
function Snapshot {
 $h=@{};foreach($p in @(Get-Process -ErrorAction SilentlyContinue)){
  try{if($null -ne $p.CPU){$h[$p.Id]=[pscustomobject]@{id=$p.Id;name=$p.ProcessName;cpu=[double]$p.CPU;ram=$p.WorkingSet64;private=$p.PrivateMemorySize64;start=$p.StartTime.Ticks}}}catch{}
 };return $h
}
$processRows=New-Object 'System.Collections.Generic.List[object]'
$systemRows=New-Object 'System.Collections.Generic.List[object]'
$gpuRows=New-Object 'System.Collections.Generic.List[object]'
$memoryRows=New-Object 'System.Collections.Generic.List[object]'
$pmProc=$null;$nvProc=$null
$nvCandidates=@((Join-Path $env:WINDIR 'System32\nvidia-smi.exe'),(Join-Path $env:ProgramFiles 'NVIDIA Corporation\NVSMI\nvidia-smi.exe'))
$nv=$nvCandidates|Where-Object {Test-Path -LiteralPath $_ -PathType Leaf}|Select-Object -First 1
$session='GTAVIPerf-'+[guid]::NewGuid().ToString('N').Substring(0,12)
$frameFile=Join-Path $outDir 'frames.csv'
Write-Host 'Retourne dans le jeu des maintenant. Capture dans 10 secondes.' -ForegroundColor Green
try{
 if($pmOK){
  $argsPM='--process_id '+$gameId+' --delay 10 --timed '+$Seconds+' --terminate_after_timed --terminate_on_proc_exit --no_console_stats --no_track_input --qpc_time_ms --session_name '+$session+' --output_file "'+$frameFile+'"'
  try{$pmProc=Start-Process -FilePath $pm -ArgumentList $argsPM -NoNewWindow -PassThru -RedirectStandardOutput (Join-Path $outDir 'presentmon-output.txt') -RedirectStandardError (Join-Path $outDir 'presentmon-errors.txt')}catch{Note "PresentMon n'a pas demarre : $($_.Exception.Message)"}
 }
 if($nv -and !$SmokeTest){
  try{$nvProc=Start-Process -FilePath $nv -ArgumentList '--query-gpu=timestamp,index,name,temperature.gpu,utilization.gpu,memory.used,memory.total,clocks.current.graphics,power.draw,pstate --format=csv,nounits --loop=2' -NoNewWindow -PassThru -RedirectStandardOutput (Join-Path $outDir 'nvidia.csv') -RedirectStandardError (Join-Path $outDir 'nvidia-errors.txt')}catch{Note 'Telemetrie NVIDIA indisponible.'}
 }
 if(!$SmokeTest){Start-Sleep -Seconds 10}
 $start=QpcMs;$end=$start+$duration*1000;$meta.capture_start_qpc_ms=$start
 $previous=Snapshot;$prevTime=QpcMs;$iter=0
 while((QpcMs) -lt $end){
  if(!(Get-Process -Id $gameId -ErrorAction SilentlyContinue)){Note 'Jeu ferme : arret de la capture.';break}
  Start-Sleep -Milliseconds 1000
  $curr=Snapshot;$t=QpcMs;$dt=($t-$prevTime)/1000
  $curRows=@(foreach($e in $curr.Values){
   if($previous.ContainsKey($e.id) -and $previous[$e.id].start -eq $e.start -and $dt -gt 0){
    $cpu=[Math]::Max(0,100*($e.cpu-$previous[$e.id].cpu)/$dt)
    [pscustomobject]@{interval_start_qpc_ms=$prevTime;interval_end_qpc_ms=$t;utc=[DateTime]::UtcNow.ToString('o');pid=$e.id;process=$e.name;cpu_cores_pct=[Math]::Round($cpu,2);cpu_system_pct=[Math]::Round($cpu/[Environment]::ProcessorCount,2);working_set_mb=[Math]::Round($e.ram/1MB,1);private_mb=[Math]::Round($e.private/1MB,1);is_game=($e.id -eq $gameId)}
   }
  })
  $top=@($curRows|Sort-Object cpu_cores_pct -Descending|Select-Object -First 15)
  $keep=@($top+@($curRows|Where-Object {$_.is_game -or $modExes -contains $_.process -or $_.process -match '(?i)radar_|vodka|vice|presentmon|powershell|dwm|audiodg|nvidia|msmpeng'} )|Sort-Object pid -Unique)
  foreach($row in $keep){$processRows.Add($row)}
  $previous=$curr;$prevTime=$t
  if(($iter++ % 3) -eq 0){
   $ht=QpcMs
   $cpu=@(Perf 'Win32_PerfFormattedData_PerfOS_Processor')
   $mem=Perf 'Win32_PerfFormattedData_PerfOS_Memory'|Select-Object -First 1
   $disk=Perf 'Win32_PerfFormattedData_PerfDisk_PhysicalDisk'|Where-Object {$_.Name -eq '_Total'}|Select-Object -First 1
   $eng=@(Perf 'Win32_PerfFormattedData_GPUPerformanceCounters_GPUEngine')
   $pg=@(Perf 'Win32_PerfFormattedData_GPUPerformanceCounters_GPUProcessMemory')
   $ag=@(Perf 'Win32_PerfFormattedData_GPUPerformanceCounters_GPUAdapterMemory')
   # GPU engines are shared: sum across processes for each physical engine, then max across engines.
   $engineTotals=@{};foreach($e in $eng){
    if($e.Name -match '^pid_(\d+)_(.+)$'){$pIdFound=[int]$Matches[1];$id=$Matches[2];$u=[double]$e.UtilizationPercentage;if(!$engineTotals.ContainsKey($id)){$engineTotals[$id]=0.0};$engineTotals[$id]+=$u
     if($u -gt 0 -or $pIdFound -eq $gameId){$gpuRows.Add([pscustomobject]@{qpc_ms=$ht;pid=$pIdFound;engine=$id;utilization_pct=$u})}
    }
   }
   foreach($v in $pg){if($v.Name -match '^pid_(\d+)_(.+)$'){$pIdFound=[int]$Matches[1];if($pIdFound -eq $gameId -or [double]$v.DedicatedUsage -ge 20MB){$memoryRows.Add([pscustomobject]@{qpc_ms=$ht;scope='process';pid=$pIdFound;adapter=$Matches[2];dedicated_mb=[Math]::Round($v.DedicatedUsage/1MB,1);shared_mb=[Math]::Round($v.SharedUsage/1MB,1)})}}}
   foreach($v in $ag){$memoryRows.Add([pscustomobject]@{qpc_ms=$ht;scope='adapter';pid='';adapter=$v.Name;dedicated_mb=[Math]::Round($v.DedicatedUsage/1MB,1);shared_mb=[Math]::Round($v.SharedUsage/1MB,1)})}
   $systemRows.Add([pscustomobject]@{qpc_ms=$ht;sample_end_qpc_ms=(QpcMs);utc=[DateTime]::UtcNow.ToString('o');cpu_total_pct=($cpu|Where-Object {$_.Name -eq '_Total'}|Select-Object -First 1).PercentProcessorTime;cpu_max_core_pct=($cpu|Where-Object {$_.Name -ne '_Total'}|Measure-Object PercentProcessorTime -Maximum).Maximum;ram_available_mb=$mem.AvailableMBytes;ram_committed_pct=$mem.PercentCommittedBytesInUse;pages_input_sec=$mem.PagesInputPersec;disk_queue=$disk.CurrentDiskQueueLength;disk_read_bytes_sec=$disk.DiskReadBytesPersec;disk_write_bytes_sec=$disk.DiskWriteBytesPersec;gpu_max_engine_pct=if($engineTotals.Count){[Math]::Min(100,($engineTotals.Values|Measure-Object -Maximum).Maximum)}else{''}})
  }
 }
}catch{Note "Capture interrompue : $($_.Exception.Message)"}
finally{
 if($nvProc){try{if(!$nvProc.HasExited){$nvProc.Kill();$nvProc.WaitForExit(2000)|Out-Null}}catch{Note 'Fin de la telemetrie NVIDIA non confirmee.'}}
 if($pmProc){try{if(!$pmProc.WaitForExit(5000)){# Stop only our uniquely named ETW session.
    & $pm --session_name $session --terminate_existing_session 2>&1|Out-Null
    if(!$pmProc.WaitForExit(3000)){$pmProc.Kill()}}
   $meta.presentmon_exit_code=$pmProc.ExitCode
  }catch{Note "Fin PresentMon : $($_.Exception.Message)"}}
 $meta.capture_end_qpc_ms=QpcMs
 $meta.nvidia_telemetry=($null -ne $nvProc)
 Save-Csv $processRows 'processes.csv';Save-Csv $systemRows 'system.csv';Save-Csv $gpuRows 'gpu-engines.csv';Save-Csv $memoryRows 'gpu-memory.csv'
 $meta|ConvertTo-Json -Depth 6|Set-Content -LiteralPath (Join-Path $outDir 'session.json') -Encoding UTF8
}
# Analyse only after capture. Export a correlation, not an automatic causal verdict.
try{if(Test-Path -LiteralPath $frameFile){
 $frames=Import-Csv -LiteralPath $frameFile
 $a=Analyze-Frames $frames $gameId $processRows $systemRows
 if($a.Summary){Save-Csv @($a.Summary) 'summary.csv';Save-Csv $a.Spikes 'spikes.csv';Save-Csv $a.Chains 'swapchains.csv';$a.Summary|Format-List|Out-Host}
 else{Note 'Aucune image exploitable : verifier le PID et presentmon-errors.txt.'}
}else{Note 'Pas de frames.csv : mesures ressources uniquement.'}}catch{Note "Analyse frametime : $($_.Exception.Message)"}
# Limited recent log evidence, after recording; no full log or saved games collected.
$logLines=New-Object 'System.Collections.Generic.List[object]'
foreach($r in $roots){foreach($p in @((Join-Path $r 'ViceHook.log'),(Join-Path (Split-Path -Parent $r) 'ViceHook.log'),(Join-Path $r 'BetterVitals\renderer.log'))){
 if(Test-Path -LiteralPath $p -PathType Leaf){try{foreach($line in @(Get-Content -LiteralPath $p -Tail 400|Where-Object {$_ -match '(?i)error|warning|exception|timeout|slow|failed|stutter|renderer|Better Vitals'}|Select-Object -Last 100)){$logLines.Add([pscustomobject]@{log=(Safe $p);line=(Safe $line)})}}catch{}}
}}
Save-Csv $logLines 'log-excerpts.csv'
if(!$notes.Count){$notes.Add('Aucun avertissement du collecteur.')}
$notes|Set-Content -LiteralPath (Join-Path $outDir 'diagnostic-notes.txt') -Encoding UTF8
$zip=$outDir+'.zip'
Compress-Archive -Path (Join-Path $outDir '*') -DestinationPath $zip -Force
Write-Host "TERMINE : $zip" -ForegroundColor Green
Write-Host 'Envoie le ZIP dans le chat. Controle son contenu si necessaire.'
if($SmokeTest){
 foreach($f in @('session.json','processes.csv','system.csv')){
  if(!(Test-Path -LiteralPath (Join-Path $outDir $f))){throw "Smoke test missing $f"}
 }
 if(!(Test-Path -LiteralPath $zip)){throw 'Smoke test missing archive'}
 Write-Host 'Smoke test passed (Windows sampler and report export)'
}else{Start-Process explorer.exe -ArgumentList ('/select,"'+$zip+'"')}
