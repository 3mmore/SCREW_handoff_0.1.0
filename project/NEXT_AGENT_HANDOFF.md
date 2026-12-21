# NEXT AGENT HANDOFF

## What SCREW is

SCREW (سكرو) is a Flutter card memory game with local bot/pass-and-play play and a Dart authoritative multiplayer server. Confirmed rules in the project and user notes supersede older Stitch HTML instructions.

## Architecture

- `lib/config/deck.dart`, `powers.dart`, `rules.dart`: configured card identities, power mapping, constants.
- `lib/engine/game_engine.dart`: deterministic round rules, card zones, scores, serialized engine state, visibility-safe views.
- `lib/engine/match_engine.dart`: 3/5/7/10-round cumulative match and standings.
- `lib/features/game/game_session_controller.dart`: local session, bots, pass-and-play, timing, action orchestration.
- `lib/features/game/game_screens.dart`, `step2/screw_screens.dart`: Flutter screens and card/table UI.
- `lib/features/online/online_client.dart`, `online_screens.dart`: WebSocket frontend and room/play views.
- `backend/lib/screw_server.dart`: authoritative HTTP and WebSocket backend, authenticated rooms, command validation, persistence, reconnect, timers, privacy projections.
- `backend/test/server_integration_test.dart`: standalone runner using separate authenticated socket clients; imports Basra sync scenario.
- `test/`: Flutter engine/controller/widget tests.
- `assets/`: fonts, card back, brand/logo and UI audio assets.
- `design_reference/stitch_latest_0afff706/`: supplied Stitch HTML/CSS design repository snapshot.

## Directory guide

`lib/` is the application; `backend/` contains server and standalone tests; `test/` contains Flutter tests; `assets/` contains bundled assets; `docs/` contains audit and architecture notes; `design_reference/` contains supplied source references. Generated/build/cache folders are deliberately excluded from the ZIP.

## Setup and run

Install a compatible Flutter stable SDK and Dart (included with Flutter), then:

```sh
flutter pub get
flutter run -d chrome
```

Backend in another terminal:

```sh
dart run backend/bin/server.dart
```

Set values described in `.env.example` / `backend/DEPLOYMENT.md` (bind, port, data path, turn duration, allowed origins). `/health` should return `ok: true`. The app can accept `?server=https://<backend-host>`.

## Verification commands

```sh
flutter pub get
flutter test --reporter expanded
dart analyze --format machine
dart run backend/test/server_integration_test.dart
flutter build web --release
flutter build apk --release
```

Do not run the backend test with `flutter test`: it is a standalone `dart run` executable and Flutter reports no tests (exit 79). Exact results at this handoff: see `PROJECT_STATUS.md`. Latest successful Flutter suite: 39 tests. Latest backend standalone integration run: exit 0 with per-round traces. Latest analyzer: exit 0 with info/hint diagnostics. Web JS release passed using `--no-wasm-dry-run`; Wasm dry-run had stalled previously. Android blocked by missing SDK.

## Confirmed rules

1. خُد: a sender transfers one chosen hidden card to another player; sender -1, receiver +1; no replacement.
2. كعب داير: choose exactly one mode: one card from every player including self, or two own cards.
3. LOOK & SWAP: after reveal, player must complete exchange.
4. Basra is a distinct command and an always-available action. Numerals match equal printed number irrespective of emblem. Specials match same actual type/value. Success removes selected hand card. Miss keeps selected card and adds top discard at hand index zero.
5. Maintain the configured 60-card inventory but don't declare unverified exact quantities official.

## Implemented vs verified

Implemented rules are represented in the engine, local UI/controller and server. Flutter tests and the standalone server integration runner passed during this session. This does not mean all production, privacy, or target-device checks are complete. The detailed backend runner prints per-round state trace and a final PASS only after its assertions complete.

The Stitch sheet `design_reference/stitch_latest_0afff706/playing_card_system_sheet/code.html` contains inline face examples, CSS and SVG snippets that can be ported; standalone face exports are absent. Current Flutter faces are not verified pixel-identical. Existing visual animations include card flip/pile transitions; generated sound cues, mute and volume UI exist in local and online game views. Full transfer/deal/reveal/result animation and sound QA on target devices remain incomplete.

## Important technical decisions

- Basra compares semantic card values/types, not artwork or instance ID.
- Session saves completed-round card-zone snapshots before match engine advances to a new round; use saved snapshot zones for conservation checks.
- Backend serializes mutations and projects only own known cards; never add opponent face values to room-wide projections.
- Integration runner uses a deterministic seed for first-draw LOOK & SWAP. The final-turn driver must resolve all legal power states and each socket stream must be consumed exactly once for each broadcast.
- `ScrewServer.fixedMatchSeed` is optional for deterministic fixtures; production remains randomized unless a fixture seed is injected.

## Exact last verification

See `PROJECT_STATUS.md`. Last recorded commands:
- `dart run backend/test/server_integration_test.dart` — exit 0, printed round traces for all three rounds and PASS.
- `flutter test --reporter expanded` — exit 0, 39 passed.
- `dart analyze --format machine` — exit 0; info/hint diagnostics only.
- `flutter build web --release --no-wasm-dry-run -v` — exit 0; Wasm dry-run previously stalled. Android build blocked by absent Android SDK.

## Next tasks (priority order)

1. Review the final backend test diff. Consider adding an explicitly asserted privacy check for LOOK & SWAP from a second live socket and focused separate assertions for both KAAB modes and خُد receiver counts.
2. Obtain approved Stitch card-face exports and integrate through native Flutter card widgets; do not recreate faces from scratch.
3. Complete local and online movement animations/audio mapping for deal, draw, discard, transfers, reveals, round results. Add tests; validate audio volume/mute persistence and supported platform playback.
4. Investigate the Wasm dry-run stall only if Wasm output is required; the supported `--no-wasm-dry-run` JS release build passed. Do not start another 900-second run without a diagnostic plan.
5. Install/configure Android SDK and run Android build.
6. Perform mobile-sized and Arena browser visual QA; verify RTL, card readability, reconnect, privacy and actual independent-client scenarios.
7. Review dirty working tree and complete project docs before committing.
