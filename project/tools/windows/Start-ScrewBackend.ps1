param(
  [string]$PagesOrigin = 'https://screw-game-cl7.pages.dev'
)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
if (-not $PagesOrigin.StartsWith('https://')) { throw 'PagesOrigin must be the exact HTTPS Pages origin.' }
$flutter = Get-Command flutter -ErrorAction SilentlyContinue
if (-not $flutter) { throw 'Flutter SDK is required. Install Flutter and add its bin directory to PATH, then rerun this script.' }
$dataDir = Join-Path $env:LOCALAPPDATA 'SCREW'
New-Item -ItemType Directory -Force -Path $dataDir | Out-Null
$env:SCREW_BIND = '127.0.0.1'
$env:SCREW_PORT = '8765'
$env:SCREW_DATA_FILE = Join-Path $dataDir 'screw-data.json'
$env:SCREW_TURN_SECONDS = '40'
$env:SCREW_ALLOWED_ORIGINS = $PagesOrigin.TrimEnd('/')
Set-Location $repo
& $flutter.Source pub get
if ($LASTEXITCODE -ne 0) { throw 'flutter pub get failed.' }
$dart = Get-Command dart -ErrorAction SilentlyContinue
if ($dart) {
  & $dart.Source run backend/bin/server.dart
} else {
  $flutterBin = Split-Path $flutter.Source
  $dartExe = Join-Path $flutterBin 'cache\dart-sdk\bin\dart.exe'
  if (-not (Test-Path $dartExe)) { throw 'Could not locate Dart in the Flutter SDK. Ensure Flutter is installed correctly.' }
  & $dartExe run backend/bin/server.dart
}
