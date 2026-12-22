# NEXT AGENT HANDOFF

## What SCREW is

SCREW (سكرو) is a Flutter card memory game with local bot/pass-and-play play and a Dart authoritative multiplayer server. Confirmed rules in the project and user notes supersede older Stitch HTML instructions.

## Repository layout on GitHub (2026-12-21)

The GitHub repo root contains only `SCREW_handoff_0.1.0.zip` (commit `711728b`).
The extracted source lives in **`project/`** on branch
`arena/2a68dc1f-screw-handoff-0-1-0` — run every command below from `project/`.
A ready root CI workflow sits at repo-root `docs/github-actions-root-ci.yml`;
it could not be pushed into `.github/workflows/` because the connected GitHub
App lacks `workflows` permission. Copy it there once permission is granted.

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

Run from `project/`:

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

Implemented rules are represented in the engine, local UI/controller and server. Flutter tests and the standalone server integration runner passed in the 2026-12-09 handoff workspace; the 2026-12-21 changes on top of this handoff have **not yet been executed** (no Dart/Flutter SDK reachable in that sandbox — see `PROJECT_STATUS.md` 'Verification state'). This does not mean all production, privacy, or target-device checks are complete. The detailed backend runner prints per-round state trace and a final PASS only after its assertions complete.

The Stitch sheet `design_reference/stitch_latest_0afff706/playing_card_system_sheet/code.html` contains inline face examples, CSS and SVG snippets that can be ported; standalone face exports are absent. Current Flutter faces are not verified pixel-identical. Existing visual animations include card flip/pile transitions; generated sound cues, mute and volume UI exist in local and online game views. Full transfer/deal/reveal/result animation and sound QA on target devices remain incomplete.

## Important technical decisions

- Basra compares semantic card values/types, not artwork or instance ID.
- Session saves completed-round card-zone snapshots before match engine advances to a new round; use saved snapshot zones for conservation checks.
- Backend serializes mutations and projects only own known cards; never add opponent face values to room-wide projections.
- Integration runner uses a deterministic seed for first-draw LOOK & SWAP. The final-turn driver must resolve all legal power states and each socket stream must be consumed exactly once for each broadcast.
- `ScrewServer.fixedMatchSeed` is optional for deterministic fixtures; production remains randomized unless a fixture seed is injected.

## Exact last verification

See `PROJECT_STATUS.md` for the full boundary. Summary:

- 2026-12-09 workspace (Flutter 3.50.3 / Dart 3.14.3): `flutter test` 39 passed, backend standalone runner exit 0, `dart analyze` exit 0 (infos only), web JS release (`--no-wasm-dry-run`) passed, Android blocked (no SDK).
- 2026-12-21 Arena sandbox: **no executable verification** — Flutter/Dart downloads are blocked by the sandbox proxy (`storage.googleapis.com`/`pub.dev` unreachable, exit 35) and the root CI workflow cannot be pushed (GitHub App lacks `workflows` permission). Verified there instead: all 28 Dart files parse (tree-sitter), imports/l10n keys/assets statically consistent (186/186 l10n keys across both ARBs and all three generated files, signatures verified), new framework APIs checked against Flutter sources, `git diff --check` clean. Treat the new/changed tests as *written but not yet run* until CI or a local SDK executes them. Update: the maintainer ran them at `7445ff6` on Windows — backend PASS, `flutter test` 48/51; the 3 failures (audio plugin init, piles overflow EN/AR) are fixed in the follow-up commit, rerun pending.

## Next tasks (priority order)

1. **Activate executable verification.** Grant the GitHub connection `workflows` permission (or push with another credential), copy repo-root `docs/github-actions-root-ci.yml` to `.github/workflows/ci.yml`, and let CI run `flutter pub get`, analyze, `flutter test`, `dart run backend/test/server_integration_test.dart`, and the Android debug build from `project/`. Fix anything it surfaces — the 2026-12-21 changes are syntax-checked but not yet type-checked/run. Alternatively run the same commands on any machine with Flutter + network.
2. **Device visual/audio QA.** 320×640 EN/AR widget tests now guard local-table overflow, but take real screenshots (small phone, Arabic RTL table, online table, results with 5+ card hands) and confirm card readability, mirrored seating, actual `audioplayers` playback, and mute/volume persistence on device. Check the online hand at 5–7 cards visually too.
3. **Android release path.** Debug APK via CI first; release signing (`key.properties` is gitignored) and a release build still need owner configuration. Local sandbox had no Android SDK/Java — do not claim an APK was built from there.
4. **Stitch card faces.** Obtain approved standalone face exports if original layers are required and port them through native Flutter card widgets; do not recreate artwork from scratch. Current faces are not pixel-verified.
5. **Animation/audio completeness.** Deal/draw/discard/transfer/reveal/round-result cues are wired in local and online views and settings now persist; remaining work is coordinated spatial flight animation for every path plus on-device confirmation (see also `KNOWN_ISSUES.md`).
6. **Repo hygiene decision.** Decide whether to flatten `project/` to the repo root on merge (the nested `project/.github/workflows/flutter-ci.yml` never runs in this layout; the root workflow in task 1 supersedes it).
7. Investigate the Wasm dry-run stall only if Wasm output is required; the supported `--no-wasm-dry-run` JS release build passed previously. Do not start another 900-second run without a diagnostic plan.
