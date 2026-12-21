$ErrorActionPreference = 'Stop'
$health = Invoke-RestMethod -Uri 'http://127.0.0.1:8765/health' -TimeoutSec 3
if (-not $health.ok) { throw 'SCREW backend health check failed.' }
$cloudflared = Get-Command cloudflared -ErrorAction SilentlyContinue
if (-not $cloudflared) { throw 'Install cloudflared (Cloudflare Tunnel) and add it to PATH first.' }
Write-Host 'Starting temporary Cloudflare Quick Tunnel. Copy the https://*.trycloudflare.com URL printed below.'
Write-Host 'Keep this window open. Closing it immediately disables the public tunnel.'
& $cloudflared.Source tunnel --url 'http://127.0.0.1:8765'
