# Project status

Status date: 2026-12-21. App version `0.1.0+1`.

## Repository layout (this GitHub repo)

- Repository root contains only the original upload `SCREW_handoff_0.1.0.zip`
  (commit `711728b` on `main`).
- The extracted Flutter project lives in **`project/`** on branch
  `arena/2a68dc1f-screw-handoff-0-1-0`. Run all Flutter/Dart commands from
  `project/` (that directory is the project root: `pubspec.yaml`, `lib/`,
  `test/`, `backend/`).
- `docs/github-actions-root-ci.yml` at the repo root is a ready-to-activate
  GitHub Actions workflow (see "CI blocker" below).

## Verification state in the 2026-12-21 sandbox — READ THIS FIRST

This execution sandbox has **no Flutter/Dart SDK and no Android SDK**, and
its outbound proxy only allows `github.com`/`api.github.com`/`codeload`,
npm and PyPI. Installing Flutter from `github.com/flutter/flutter` works,
but the tool then downloads its Dart SDK/engine from
`storage.googleapis.com`, which the proxy rejects (`curl: (35) ... SSL_ERROR_SYSCALL`).
`pub.dev` is likewise unreachable. Therefore, in this sandbox:

- `flutter pub get` — **attempted, failed (exit 35)** at the Dart SDK download.
- `flutter test` — **attempted, failed (exit 35)** for the same reason.
- `dart run backend/test/server_integration_test.dart` — **attempted, failed (exit 35)**.
- `flutter build apk` — **not possible** (no Android SDK, no Java).

Do not cite this milestone as "tests passed" from the sandbox. What was
actually verified here:

- All 28 Dart files (26 at handoff + 2 new test files) parse cleanly with a
  tree-sitter Dart grammar (syntax only, no type checking).
- Every relative/`package:screw/` import resolves; all 186 l10n keys are
  present and identical across `app_en.arb`, `app_ar.arb` and the three
  generated `app_localizations*.dart` files (member sets and parameterized
  signatures verified programmatically); every `l.<key>` used in code exists.
- Uncertain framework/package APIs used by new code
  (`PositionedDirectional`, `AlignmentDirectional.centerStart/centerEnd`,
  `TestFlutterView.reset`, `SharedPreferences.setMockInitialValues`) were
  checked against the current Flutter/package sources.
- `git diff --check` passes.

Executable verification still has to happen where the toolchain can reach
the network: copy `docs/github-actions-root-ci.yml` to
`.github/workflows/ci.yml` at the repo root (blocked here only by the
connected GitHub App lacking the `workflows` permission — see
`KNOWN_ISSUES.md`) or run the commands below on any machine with Flutter.

## Changes made in this milestone (source-level, pending executable run)

Game rules were preserved. Changes are hardening/coverage fixes found by
auditing the handoff code against `KNOWN_ISSUES.md`/`NEXT_AGENT_HANDOFF.md`:

- **Engine**: `attemptBasra` now rejects while a drawn card is pending
  (previously it finished the turn with the card still pending for the next
  player). `_startRound` clears stale pending/KAAB/LOOK state.
  Inspected LOOK & SWAP may be skipped only when the actor's hand is empty
  (exchange impossible; timeout must not stall).
- **Local session**: opponent slot validation now checks the opponent's hand
  size (SPY / LOOK & SWAP / TAKE & GIVE), not the current player's. Power
  timeouts skip instead of throwing when a forced resolution needs a card
  from an empty hand or an impossible KAAB mode.
- **Backend**: same empty-hand timeout guards server-side; `lookTarget` /
  `activePower` cleared on round completion and match (re)start; persisted
  event history capped at the latest 128 events so restart snapshots stay
  bounded. Reconnect/restart recovery itself (drawn phase, persisted
  knowledge/action-ids) was already implemented and is now covered deeper.
- **Online client**: exponential reconnect backoff (1s→30s cap, pure
  `reconnectDelay` helper), old socket closed on reconnect, guest token kept
  across transient HTTP failures at launch, identity restored from the
  WebSocket `authenticated` payload, hub refresh retries bootstrap when
  identity is missing.
- **Audio**: mute/volume now persist via SharedPreferences
  (`screw_audio_muted_v1`/`screw_audio_volume_v1`, clamped 0..1), load at
  startup (`main`), and settings icons/dialogs listen to the service
  (`ChangeNotifier`) so they update immediately. Settings screen's
  "Sound Effects" toggle now drives the real service instead of a preview
  boolean. Sound dialogs and KAAB mode labels/power hints are localized
  (EN/AR) instead of hardcoded English.
- **Mobile/RTL**: local hand scales down via `FittedBox` instead of
  overflowing with 5+ cards; online hand width shrinks to fit
  (`onlineHandCardWidth`, replacing the 48px minimum clamp); round-result
  and opponent-seat cards use `Wrap`; table seating and key paddings use
  directional (`start`/`end`) layout so Arabic mirrors correctly; gold
  button labels ellipsize. The stale `scoringBody` rules text (tie
  "counts against the caller", "+10") was corrected in EN/AR to match the
  engine: tied-lowest hands score 0, caller doubled only when another
  player is strictly lower.
- **Localization completion (follow-up)**: the online hub/lobby (invite
  dialog, tabs, room list/lobby, friends, profile, error toasts, header
  badges, semantics labels) is now fully localized EN/AR — 39 new keys
  (186 total), replacing hardcoded English. `deckCount`/`roundTurn` are
  parameterized (`Deck ({count})`, `Round {round} • Turn {turn}`) so
  numbers/mock values no longer live inside translations; the Step-2
  design-preview table passes its Stitch mock values explicitly. The
  local BASRA button uses a localized label, and the Arabic
  `onlineNotAvailable` grammar was polished. The online *in-game* prompts
  still use inline `_isArabic` ternaries (functional EN/AR); migrating
  them to ARB keys is remaining cleanup, noted in `KNOWN_ISSUES.md`.
- **Tests added**: engine Basra-while-drawn rejection and empty-hand
  LOOK & SWAP skip; audio persistence/clamping; online hand-width fit,
  reconnect backoff values, and 320×640 EN/AR local-table widget tests;
  backend scenarios for KAAB `ownTwo` end-to-end (mode-first, opponent and
  duplicate rejection, privacy on the other socket), خُد sender/receiver
  counts verified on both independent clients, timed absence of private
  reveals on observer sockets (LOOK & SWAP, PEEK, KAAB), and interrupted
  power-phase backend-restart recovery with persisted action-id dedup.
  Expected Flutter suite size if all pass: 50 tests (was 39).

## User Windows run at `7445ff6` (2026-12-22) — first executable run of this branch

Reported by the maintainer from their Windows machine (Flutter SDK present):

- `flutter pub get` — succeeded.
- `dart run backend/test/server_integration_test.dart` — **PASS** (all
  scenarios including the new KAAB `ownTwo`, خُد dual-client, and
  interrupted power-phase restart recovery).
- `flutter test` — **48 passed, 3 failed** (51 total): the audio
  persistence test hit `MissingPluginException` from eager `AudioPlayer`
  construction, and both 320×640 local-table tests (EN/AR) hit a
  `RenderFlex` overflow in the piles row. All three are fixed at source
  level in the follow-up commit (lazy/injectable audio player; piles row
  wrapped in `FittedBox(scaleDown)`); a maintainer rerun is pending to
  confirm 51/51. No test, dependency, or rule was changed.

## Stitch assets + KAAB/mobile milestone (follow-up commit, pending Windows rerun)

- Integrated the `stitch_luxury_card_game_ui_kit` repository (a ZIP of
  Stitch exports) into `project/assets/cards/png/`: 18 individual card
  fronts + the universal burgundy/gold card back (560x800 PNGs), mapped
  centrally in `lib/config/deck.dart` (`cardArtAsset`/`cardArtFor`).
  Local `_FaceCard` and online `_OnlineCard` now render the Stitch image
  whenever the kit supplies that identity; the drawn face remains only as
  fallback. The old `assets/cards/card_back_premium.png` was deleted and
  all four card-back load sites (local back/deck/hand, online cards,
  Step-2 preview) now use the single `assets/cards/png/card_back.png`.
- **Missing asset:** the kit contains no خُد (khud) front, so khud cards
  keep the drawn fallback face; everything else uses supplied art. The
  kit inventory doc also mentions 600x840 SVGs, but the ZIP contained
  PNGs only.
- **KAAB DAYR fix:** selections now accumulate visibly
  (`kaabInspectedCards` in the controller; inspected own cards stay
  face-up, opponent inspections stay marked, progress hint shows
  "Inspected X of Y" in EN/AR, online mirrors the same markers/progress).
  Previously only the latest pick stayed visible, so KAAB DAYR looked
  one-card-only even though the count logic required two. New controller
  tests cover own-two and every-player accumulation.
- **Responsive sizing:** opponent, pile, and own-hand cards scale with
  phone width (clamped); own cards fill the width up to 76px instead of
  one fixed size; existing scale-down guards retained for narrow screens.
- **Activity history:** the local event strip is tappable and opens the
  full public event history; the online game header gains a history
  button fed by server-broadcast events. Public seat/action info only.
- **Animation:** selection border/glow now animates (`AnimatedContainer`
  in `_BackCard`); draw pile gained the flip transition the discard pile
  already had. Existing sound cues (deal/draw/discard/reveal/transfer/
  round) are reused; the kit supplied no audio.
- Not executed in the sandbox (no Flutter/Dart SDK): maintainer rerun on
  Windows still owes `flutter analyze`, full `flutter test` (now 53
  tests), and a Web release build.

## Mobile polish milestone: orientation, real card flights, iOS audio unlock, precache (pending Windows/iPhone rerun)

- **Orientation:** opponent cards now face their seats — top seat rotated
  180 degrees, side seats rotated so card tops point toward the center
  (direction-aware for RTL), applied per card in local `_OpponentSeat`
  and online `_onlineSeat` (name labels stay upright for the local
  viewer; card faces/backs and touch areas rotate with the cards).
  New widget tests assert seat turns at 320px with no overflow.
- **Real card flights (local):** the drawn card animates draw-pile ->
  hand and discarded/swapped-out cards animate hand/seat -> discard
  pile, driven by authoritative state (pending drawn card / top discard
  ids), deduped by card id, fire-and-forget so logic/input/sync never
  block; entries are removed on completion or dispose. Selection lift
  (`AnimatedSlide` in `_BackCard`), draw-pile flip, and phase
  cross-fades for round/pass transitions added. Online keeps its
  event-id-keyed card animations and gains a discard-pile switcher.
- **iOS audio:** first-gesture unlock (`Listener` onPointerDown +
  `ScrewAudio.unlock()` creating/resuming the single lazily-created
  player), lifecycle resume re-unlock, cached cue sources. Existing
  on/off controls retained. **Not verified on a real iPhone** — needs
  device confirmation (Safari web-audio behavior).
- **Performance:** all 19 card images precached after the first frame
  (`allCardArtAssets` in `deck.dart`); full-resolution decode reused
  from the image cache; height-aware card scaling for landscape;
  viewport meta prevents accidental zoom, overscroll disabled on web.
  Orientation lock relaxed to portrait + both landscapes.
- Engine, scoring, powers, server, and protocol untouched. Executable
  verification (analyze/test/backend/web build) still pending on the
  maintainer's Windows machine; suite is now 55 tests.

## Previously recorded verification (2026-12-09 handoff workspace)

Preserved for history; these results belong to the earlier workspace that
had Flutter 3.50.3 / Dart 3.14.3, not to the 2026-12-21 sandbox:

- `flutter test --reporter expanded` — 39 passed (at that time).
- `dart run backend/test/server_integration_test.dart` — exit 0, three-round
  two-client match with traces.
- `dart analyze --format machine` — 0 warnings/errors (infos only).
- `flutter build web --release --no-wasm-dry-run` — passed.
- Android build was blocked by missing SDK there too.

## Backend round-results root cause and fix (earlier milestone, unchanged)

The integration runner's simulated client originally did not submit the
required legal actions for pending LOOK & SWAP / خُد / KAAB mode selection,
so the authoritative server correctly retained the unresolved power. The
runner now drives all pending powers, asserts result states, and checks
خُد sender/receiver counts (now also on both clients — see above).

## Still blocked / not verified

- Executable test/build verification in this sandbox (toolchain downloads
  blocked) — activate the root CI workflow or run locally; see top section.
- Root `.github/workflows/ci.yml` could not be pushed: the Arena GitHub App
  connection lacks the `workflows` permission
  (`refusing to allow a GitHub App to create or update workflow ... without
  workflows permission`). The file is ready at `docs/github-actions-root-ci.yml`;
  grant the permission/reconnect GitHub, then copy it into place. It runs
  pub get, analyze, `flutter test`, the standalone backend runner, and an
  Android *debug* APK on GitHub-hosted runners (which have the Android SDK).
- Native Stitch card-face port — not complete (no separate face exports;
  current Flutter faces are not pixel-verified). No art was invented.
- No real-device visual/audio QA (phone sizes, Arabic rendering, actual
  `audioplayers` playback on device), no Wasm build verification, no
  Windows launcher / tunnel verification. Widget tests at 320×640 now cover
  layout overflow in EN/AR, but screenshots on a real device are still owed.
