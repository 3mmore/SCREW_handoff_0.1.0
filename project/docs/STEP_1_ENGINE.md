# Step 1 — engine additions

## Visibility projection
`GameEngine.playerView(viewerIndex)` returns a `PlayerView` DTO with four own-knowledge slots (null means unknown), public discard top, deck count, opponents' IDs/counts/slot indices only, scores supplied by the caller, and current turn. `OpponentView` deliberately has no card field. Do not serialize `GameEngine.hands` in client/server messages; the server should create a viewer-specific DTO.

## Match and timeout
`MatchEngine` supports exactly 3/5/7/10 rounds, accumulates round awards, relies on the round engine's rotating start seat, and exposes final standings with shared rank on ties. `GameEngine.autoPlayOnTimeout()` draws from the draw pile, discards without changing hand, and silently skips any resulting power.

## CI
`.github/workflows/flutter-ci.yml` runs on push and pull request. It creates a temporary Flutter shell because the checked-in repository has not yet had its Flutter app/platform scaffold generated, copies the Dart source/tests, then runs dependency resolution, analysis, tests, and Android debug APK build. GitHub Actions must execute before a genuine green status exists; there is no GitHub remote execution result available from this local workspace. Do not report this workflow as green until the Actions run succeeds.
