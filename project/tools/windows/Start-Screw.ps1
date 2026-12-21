$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$stateDir = Join-Path $env:LOCALAPPDATA 'SCREW'
$logDir = Join-Path $stateDir 'logs'
New-Item -ItemType Directory -Force -Path $stateDir,$logDir | Out-Null
$pidFile = Join-Path $stateDir 'runtime.json'
$lockFile = Join-Path $stateDir 'starting.json'
if (Test-Path $lockFile) {
  try { $lock=Get-Content $lockFile -Raw | ConvertFrom-Json; if(Get-Process -Id ([int]$lock.launcherPid) -ErrorAction SilentlyContinue){throw 'Another SCREW launcher is currently starting. Wait for it or use STOP_SCREW.bat.'} } catch { if($_.Exception.Message -like 'Another SCREW launcher*'){throw}; Remove-Item $lockFile -Force }
}
if (Test-Path $pidFile) {
  try {
    $prior = Get-Content $pidFile -Raw | ConvertFrom-Json
    $alive = @($prior.processes | Where-Object { Get-Process -Id ([int]$_.pid) -ErrorAction SilentlyContinue })
    if ($alive.Count) { throw "A SCREW instance is already running (tracked PIDs: $($alive.pid -join ', ')). Run STOP_SCREW.bat first." }
  } catch { if ($_.Exception.Message -like 'A SCREW instance*') { throw }; Remove-Item $pidFile -Force }
}
@{launcherPid=$PID;root=$repo;created=(Get-Date).ToString('o')} | ConvertTo-Json | Set-Content -Encoding UTF8 $lockFile
$flutterCmd = Get-Command flutter -ErrorAction SilentlyContinue
if (-not $flutterCmd) {
  throw 'Flutter is not installed or not on PATH. Install Flutter stable and add its bin directory to PATH.'
} else { $flutterExe = $flutterCmd.Source }
$flutterBin = Split-Path $flutterExe
$dartExe = Join-Path $flutterBin 'dart.exe'
if (-not (Test-Path $dartExe)) { $dartCmd = Get-Command dart -ErrorAction SilentlyContinue; if (-not $dartCmd) { throw 'Dart was not found beside Flutter and is not on PATH.' }; $dartExe = $dartCmd.Source }
$cloudflaredCmd = Get-Command cloudflared -ErrorAction SilentlyContinue
if (-not $cloudflaredCmd) { throw 'cloudflared.exe is not on PATH. Install Cloudflare Tunnel (cloudflared) and retry.' }
$cloudflared = $cloudflaredCmd.Source
$pythonCmd = Get-Command py -ErrorAction SilentlyContinue
if (-not $pythonCmd) { $pythonCmd = Get-Command python -ErrorAction SilentlyContinue }
if (-not $pythonCmd) { throw 'Python 3 is required to serve the built static Flutter Web app on port 8080.' }
$env:SCREW_BIND = '127.0.0.1'; $env:SCREW_PORT = '8765'
$env:SCREW_DATA_FILE = Join-Path $stateDir 'screw-data.json'
$env:SCREW_TURN_SECONDS = '40'; $env:SCREW_ALLOWED_ORIGINS = '*'
Set-Location $repo
& $flutterExe pub get
if ($LASTEXITCODE -ne 0) { throw 'flutter pub get failed; check network/dependency diagnostics.' }
# Stop stale listeners rather than risk sending traffic to an unrelated service.
foreach ($port in @(8765,8080)) {
  $listener = Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($listener) { throw "Port $port is already occupied by PID $($listener.OwningProcess). No unrelated process was stopped; close it or change the SCREW port configuration." }
}
$started = @()
function Start-Tracked($file,$arguments,$stdout,$stderr,$envVars=@{}) {
  $psi = [System.Diagnostics.ProcessStartInfo]::new()
  $psi.FileName = $file; $psi.Arguments = $arguments; $psi.WorkingDirectory = $repo
  $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
  $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
  foreach ($key in $envVars.Keys) { $psi.EnvironmentVariables[$key] = [string]$envVars[$key] }
  $proc = [System.Diagnostics.Process]::new(); $proc.StartInfo = $psi
  [void]$proc.Start()
  $outStream = [System.IO.StreamWriter]::new($stdout,$true); $errStream = [System.IO.StreamWriter]::new($stderr,$true)
  $outHandlerScript = { param($s,$e) if ($e.Data) { $outStream.WriteLine("$(Get-Date -Format s) $($e.Data)"); $outStream.Flush() } }.GetNewClosure()
  $errHandlerScript = { param($s,$e) if ($e.Data) { $errStream.WriteLine("$(Get-Date -Format s) $($e.Data)"); $errStream.Flush() } }.GetNewClosure()
  $proc.add_OutputDataReceived([System.Diagnostics.DataReceivedEventHandler]$outHandlerScript)
  $proc.add_ErrorDataReceived([System.Diagnostics.DataReceivedEventHandler]$errHandlerScript)
  $proc.BeginOutputReadLine(); $proc.BeginErrorReadLine()
  $script:started += [pscustomobject]@{pid=$proc.Id;name=[IO.Path]::GetFileName($file);started=$proc.StartTime.ToString('o')}
  [ordered]@{root=$repo;launcherPid=$PID;started=(Get-Date).ToString('o');processes=$script:started} | ConvertTo-Json -Depth 5 | Set-Content -Encoding UTF8 $pidFile
  return $proc
}
try {
  $serverLog=Join-Path $logDir 'backend.log'
  $server=Start-Tracked $dartExe 'run backend/bin/server.dart' $serverLog (Join-Path $logDir 'backend.err.log') @{SCREW_BIND='127.0.0.1';SCREW_PORT='8765';SCREW_DATA_FILE=$env:SCREW_DATA_FILE;SCREW_TURN_SECONDS='40';SCREW_ALLOWED_ORIGINS='*'}
  $healthy=$false
  for($i=0;$i -lt 45;$i++){ Start-Sleep -Seconds 1; try { $h=Invoke-RestMethod 'http://127.0.0.1:8765/health' -TimeoutSec 2; if($h.ok){$healthy=$true;break} } catch {} }
  if(-not $healthy){throw "Backend did not become healthy. See $serverLog"}
  $backendTunnelLog=Join-Path $logDir 'backend-tunnel.log'
  $bt=Start-Tracked $cloudflared "tunnel --no-autoupdate --url http://127.0.0.1:8765 --logfile `"$backendTunnelLog`"" (Join-Path $logDir 'backend-tunnel.stdout.log') (Join-Path $logDir 'backend-tunnel.stderr.log')
  $backendUrl=$null
  for($i=0;$i -lt 90;$i++){ Start-Sleep -Seconds 1; if(Test-Path $backendTunnelLog){$txt=Get-Content $backendTunnelLog -Raw -ErrorAction SilentlyContinue; if($txt -match 'https://[a-z0-9-]+\.trycloudflare\.com'){$backendUrl=$Matches[0];break}}; if($bt.HasExited){throw "Backend Quick Tunnel exited. See $backendTunnelLog"} }
  if(-not $backendUrl){throw "Backend Quick Tunnel URL was not discovered within 90 seconds. See $backendTunnelLog"}
  Write-Host "Backend tunnel: $backendUrl"
  & $flutterExe build web --release --no-wasm-dry-run "--dart-define=SCREW_SERVER_URL=$backendUrl"
  if($LASTEXITCODE -ne 0){throw 'Flutter Web release build failed.'}
  $frontLog=Join-Path $logDir 'frontend.log'
  if($pythonCmd.Name -eq 'py.exe' -or $pythonCmd.Name -eq 'py'){$front=$pythonCmd.Source; $frontArgs='-3 -m http.server 8080 --bind 127.0.0.1 --directory "build/web"'}else{$front=$pythonCmd.Source; $frontArgs='-m http.server 8080 --bind 127.0.0.1 --directory "build/web"'}
  $web=Start-Tracked $front $frontArgs $frontLog (Join-Path $logDir 'frontend.err.log')
  $frontHealthy=$false
  for($i=0;$i -lt 20;$i++){Start-Sleep -Milliseconds 500; try{Invoke-WebRequest 'http://127.0.0.1:8080/' -TimeoutSec 2 | Out-Null;$frontHealthy=$true;break}catch{}}
  if(-not $frontHealthy){throw "Frontend did not become healthy. See $frontLog"}
  $frontTunnelLog=Join-Path $logDir 'frontend-tunnel.log'
  $ft=Start-Tracked $cloudflared "tunnel --no-autoupdate --url http://127.0.0.1:8080 --logfile `"$frontTunnelLog`"" (Join-Path $logDir 'frontend-tunnel.stdout.log') (Join-Path $logDir 'frontend-tunnel.stderr.log')
  $frontUrl=$null
  for($i=0;$i -lt 90;$i++){Start-Sleep -Seconds 1;if(Test-Path $frontTunnelLog){$txt=Get-Content $frontTunnelLog -Raw -ErrorAction SilentlyContinue;if($txt -match 'https://[a-z0-9-]+\.trycloudflare\.com'){$frontUrl=$Matches[0];break}};if($ft.HasExited){throw "Frontend Quick Tunnel exited. See $frontTunnelLog"}}
  if(-not $frontUrl){throw "Frontend Quick Tunnel URL was not discovered. See $frontTunnelLog"}
  $shareUrl=$frontUrl+'/?server='+[uri]::EscapeDataString($backendUrl)
  $state=[ordered]@{root=$repo;launcherPid=$PID;started=(Get-Date).ToString('o');backendUrl=$backendUrl;gameUrl=$shareUrl;processes=$started}
  $state | ConvertTo-Json -Depth 5 | Set-Content -Encoding UTF8 $pidFile
  Remove-Item $lockFile -Force -ErrorAction SilentlyContinue
  Add-Content (Join-Path $logDir 'startup.log') "$(Get-Date -Format o) START OK game=$shareUrl backend=$backendUrl pids=$(($started.pid -join ','))"
  Write-Host ''; Write-Host 'SCREW is ready.' -ForegroundColor Green
  Write-Host "Public game URL (share this only): $shareUrl" -ForegroundColor Yellow
  Write-Host "Public backend URL: $backendUrl"
  Write-Host "Backend health: $(Invoke-RestMethod ($backendUrl.TrimEnd('/')+'/health') -TimeoutSec 20 | ConvertTo-Json -Compress)"
  Write-Host "Local app: http://127.0.0.1:8080/  | local backend: http://127.0.0.1:8765/health"
  Write-Host "Keep this launcher window open. Stop only this SCREW instance with STOP_SCREW.bat. Logs: $logDir"
  Write-Host 'The Windows laptop must remain online and awake; Quick Tunnel URLs change on restart.'
  while(-not $server.HasExited -and -not $bt.HasExited -and -not $web.HasExited -and -not $ft.HasExited){Start-Sleep -Seconds 2}
  throw 'A tracked SCREW process exited unexpectedly. Run STOP_SCREW.bat, then inspect the logs.'
} catch {
  Add-Content (Join-Path $logDir 'startup.log') "$(Get-Date -Format o) ERROR $($_.Exception.Message)"
  foreach($p in $started){Stop-Process -Id ([int]$p.pid) -Force -ErrorAction SilentlyContinue}
  Remove-Item $pidFile -Force -ErrorAction SilentlyContinue
  Remove-Item $lockFile -Force -ErrorAction SilentlyContinue
  throw
}
