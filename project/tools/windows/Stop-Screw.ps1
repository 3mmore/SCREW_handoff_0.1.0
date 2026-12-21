$ErrorActionPreference='Stop'
$stateDir=Join-Path $env:LOCALAPPDATA 'SCREW';$pidFile=Join-Path $stateDir 'runtime.json';$logDir=Join-Path $stateDir 'logs'
if(-not(Test-Path $pidFile)){Write-Host 'No active SCREW runtime record. Nothing was stopped.';exit 0}
$state=Get-Content $pidFile -Raw | ConvertFrom-Json
$expectedRoot=[string]$state.root
$killed=@()
foreach($entry in @($state.processes)){
  $id=[int]$entry.pid
  $proc=Get-CimInstance Win32_Process -Filter "ProcessId=$id" -ErrorAction SilentlyContinue
  if(-not $proc){continue}
  $cmd=[string]$proc.CommandLine;$exe=[string]$proc.ExecutablePath
  if($entry.started -and $proc.CreationDate){
    $expectedStart=[datetime]$entry.started
    $actualStart=[Management.ManagementDateTimeConverter]::ToDateTime($proc.CreationDate)
    if([math]::Abs(($actualStart.ToUniversalTime()-$expectedStart.ToUniversalTime()).TotalSeconds) -gt 5){Add-Content (Join-Path $logDir 'startup.log') "$(Get-Date -Format o) STOP skipped PID $id (PID creation time mismatch)";continue}
  }
  $ours=$false
  if($cmd -and $cmd.Contains('backend/bin/server.dart') -and $exe -match 'dart(\.exe)?$'){$ours=$true}
  if($cmd -and $cmd.Contains('build/web') -and ($cmd.Contains('http.server 8080') -or $cmd.Contains('http.server'))){$ours=$true}
  if($exe -match 'cloudflared(\.exe)?$' -and $cmd -and $cmd.Contains('tunnel') -and ($cmd.Contains('127.0.0.1:8765') -or $cmd.Contains('127.0.0.1:8080'))){$ours=$true}
  # cloudflared may be launched from a PATH-resolved executable; verify exact process args and PID ownership record.
  if(-not $ours){Add-Content (Join-Path $logDir 'startup.log') "$(Get-Date -Format o) STOP skipped PID $id (identity check did not match SCREW arguments)";continue}
  Stop-Process -Id $id -Force -ErrorAction SilentlyContinue
  $killed+=$id
}
$launcherId=0
if($state.launcherPid){$launcherId=[int]$state.launcherPid}
if($launcherId -gt 0){
  $launcher=Get-CimInstance Win32_Process -Filter "ProcessId=$launcherId" -ErrorAction SilentlyContinue
  if($launcher -and ([string]$launcher.CommandLine).Contains('Start-Screw.ps1')){
    Stop-Process -Id $launcherId -Force -ErrorAction SilentlyContinue
    $killed+=$launcherId
  }
}
Remove-Item $pidFile -Force
Remove-Item (Join-Path $stateDir 'starting.json') -Force -ErrorAction SilentlyContinue
Add-Content (Join-Path $logDir 'startup.log') "$(Get-Date -Format o) STOP completed stoppedPids=$($killed -join ',')"
Write-Host "Stopped SCREW-owned processes: $($killed -join ', ')"
Write-Host "Persistent guest/friend data was preserved at $stateDir\screw-data.json"
