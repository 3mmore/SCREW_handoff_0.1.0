# SCREW / سكرو

A Flutter card game project with one shared rules engine, local bot/pass-and-play sessions, and a Dart authoritative multiplayer backend. This ZIP is a development handoff, not a claim that every target build or visual behavior is verified.

## Repository layout

On GitHub, the repository root holds the original `SCREW_handoff_0.1.0.zip`;
the extracted source tree is committed under `project/` (on the Arena
branch). **Run every command below from `project/`** — it is the Flutter
project root (`pubspec.yaml`, `lib/`, `test/`, `backend/`).

## Current status

See [`PROJECT_STATUS.md`](PROJECT_STATUS.md), [`KNOWN_ISSUES.md`](KNOWN_ISSUES.md), and [`NEXT_AGENT_HANDOFF.md`](NEXT_AGENT_HANDOFF.md) for exact verification state and next work. The current tested commands in this workspace are:

```sh
flutter pub get
flutter test --reporter expanded
dart analyze --format machine
dart run backend/test/server_integration_test.dart
```

At the 2026-12-09 handoff: Flutter tests passed (39); the standalone backend integration runner exited zero with independent clients; analysis exited zero with info/hint lints; and the JavaScript Web release build passed with `--no-wasm-dry-run`. Android was blocked by the missing SDK. The 2026-12-21 hardening changes on top of that handoff have **not yet been executed** (the sandbox had no reachable Flutter/Dart toolchain) — activate `docs/github-actions-root-ci.yml` at the repo root or run the commands locally. See `PROJECT_STATUS.md` for the exact boundary.

## Architecture

- `lib/config/`: configured deck, power identity, and gameplay constants.
- `lib/engine/`: deterministic round and match engines and visibility-safe player views.
- `lib/features/game/`: local session controller, bots, timers, and responsive Flutter game UI.
- `lib/features/online/`: WebSocket client, room UI, reconnect state, and server projections.
- `backend/lib/screw_server.dart`: authenticated HTTP/WebSocket server; authoritative room commands, validation, reconnect, persistence, timers, and state projections.
- `backend/test/`: executable independent-client integration scenarios.
- `test/`: unit and widget tests.
- `assets/`: fonts, logo/card-back, and synthesized UI sound cues.
- `design_reference/stitch_latest_0afff706/`: supplied Stitch HTML/CSS and inline face references. Separate face exports are absent; native port is pending.

## Install and run

Requires Flutter/Dart SDK. Extract anywhere; do not copy machine-specific SDK paths.

```sh
flutter pub get
flutter run -d chrome
```

To run the backend locally:

```sh
dart run backend/bin/server.dart
```

Environment variables are documented in `.env.example` and `backend/DEPLOYMENT.md`. The server has a `/health` endpoint. The online client accepts `?server=https://<backend-origin>` for runtime backend selection. Do not commit real credentials or production data.

## Tests and analysis

```sh
flutter test --reporter expanded
dart analyze --format machine
dart run backend/test/server_integration_test.dart
```

The backend script is a standalone Dart runner; `flutter test backend/test/server_integration_test.dart` is not the intended runner. It launches real local sockets and independent clients, and should exit nonzero on assertions or exceptions.

## Confirmed gameplay rules

- خُد privately transfers one selected card from sender to another player; sender loses one, receiver gains one, no replacement.
- كعب داير requires exactly one mode: inspect one card from every seated player including self, or two own cards.
- LOOK & SWAP requires an exchange after reveal.
- Basra is distinct from the Basra command. Number cards match on equal printed value regardless of emblem; specials match by actual type/value. Success removes the selected hand card. Failure retains it and adds the top discard at the far-left hand position.
- Current configured deck contains 60 cards; unverified individual quantities are not represented as official rules.

## Assets and visual status

The supplied Stitch snapshot includes `playing_card_system_sheet/code.html` with inline examples for numbered, command, and special card faces, plus SVG markup/CSS, a logo, and a premium card back. This is usable as a source for a careful native Flutter port; current Flutter faces have not been verified as pixel-identical to the reference. There are no separately exported face files. Do not invent replacements. Request standalone SVG/PNG exports only if original art layers are required or cannot be faithfully reconstructed from the supplied HTML.
