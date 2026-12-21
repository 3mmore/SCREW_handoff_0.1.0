# Verification record

Run in the Linux workspace with Flutter 3.50.3 / Dart 3.14.3:

- `flutter test --no-pub --concurrency=1 --reporter compact` — passed (34 tests).
- `dart run backend/test/server_integration_test.dart` — passed: two-client three-round match; exercised all reported power paths; guest/friend workflows; privacy; duplicate/out-of-turn rejection; timeout; restart/reconnect; scoring; three-/four-player final turns; independent-client Basra count synchronization and reconnect/duplicate rejection.
- `flutter build web --release --no-wasm-dry-run` — passed.
- `dart analyze --format machine` — 149 INFO findings (116 style, 20 deprecated API, 13 const/import preferences); 0 warnings, 0 errors.
- Backend smoke: started on port 18765 and `/health` returned `{"ok":true,"service":"screw-authoritative"}`; process was stopped after check.
- `git diff --check` — passed.

Not executed here: Windows PowerShell runtime startup/stop, Windows cloudflared Quick Tunnel public reachability, and iPhone Safari/PWA testing. The scripts and instructions are included, but these remain owner-device verification items. No deployment or external transfer was performed.

The source deck's physical multiplicities and command-card score remain marked provisional in the project; see `docs/gameplay-audit.md`. The latest available Stitch repository export provides HTML/CSS references and logo/icon art, not separate card-face artwork.
