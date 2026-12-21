$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
Set-Location $repo
flutter pub get
flutter build web --release --no-wasm-dry-run
npx wrangler pages deploy build/web --project-name screw-game
