# Phase A implementation audit and verification status

**Base commit:** `bfee91bb59091c98801538535a4859b843fe189f` on `main`.
**Workspace:** project root (portable checkout).
**State:** implementation in progress; not verified, not release-ready, and not safe to call complete. No commit or push was performed. The Windows `D:\\screw_fixed\\screw` and handoff paths supplied in the latest request are not mounted in this execution environment; this report is based on the Linux checkout above.

## Audit scope

Inspected all files in `lib/engine/` and `lib/config/`, plus `GameSessionController`, game screens, localization, navigation, tests, and current workspace changes. Detailed configured-rule inventory and unresolved variant questions: `docs/gameplay-audit.md`.

Current configured edition: 59 cards (four suits/emblems × values 0–13; two wilds at 0; one penalty at 15); 7/8 PEEK; 9/10 SPY; 11/12 BLIND SWAP; 13 LOOK & SWAP. No Take & Give / Kaab Dayer / Basra card or ruleset is configured; these are not fabricated. Match lengths remain 3/5/7/10 (default 5). Existing discard-take, exchange, Screw, scoring, match aggregation and player-view behaviors are preserved except the narrow verified fixes below.

## Fixes made during this pass

- Engine `_requireTurn()` now rejects attempts to draw, take discard, or call Screw while a power resolution is pending.
- BLIND SWAP now rejects same-player swaps; the UI's two-card selection is intended to exchange between distinct seats.
- Draw callback now sets its actual pending card before notifying listeners. Previously a listener rebuilt with a null/stale pending-card presentation, making the central pile appear not to respond. Added a widget regression test targeting the actual draw-pile key and checking engine pending-card state.
- Event log objects no longer store card identities. Human SPY observations are stored as the acting observer's knowledge rather than incorrectly attached to the inspected player's own knowledge. Bot unknown-value estimates are limited to the acting bot's own knowledge and observations.
- Round results preserve the completed round's actual hands before `MatchEngine.recordRound()` starts the next deal, and the results UI displays the revealed cards.
- Countdown is shown for configured 30/60-second human turns. Timeout auto-plays once during normal play; a pending drawn-card decision deterministically exchanges slot zero if forced, otherwise discards the drawn card and skips any resulting power; a pending power timeout skips that effect. Timers still default Off; no 40-second timer exists in repository config.
- Added face-card power glyph/name, a premium card-back fallback, and keyed flip transitions for reveal/draw/discard-pile changes. This is partial UI animation: there is no full spatial flight animation for each card moving between pile and selected hand slot.
- Arabic action labels now include the requested colloquial PEEK/SPY terms; the exact appropriate edition terminology for BLIND SWAP versus Take & Give remains a rules question.

The engine changes are limited to guarding pending-power actions and rejecting same-seat BLIND SWAP. No files in `lib/config/` were changed. Full implementation diff is supplied separately in the handoff package.

## Flow and remaining limitations

- Home → bot setup → session and Home → Pass & Play setup → session are wired in `main.dart`.
- Session supports initial peeks, draw/take discard, swap/discard, the four configured powers, bots, Screw, round result continuation, match standings/restart, and home navigation.
- Pass & Play displays a full-screen cover instead of the table between turns and clears temporary reveal slots. This is a shared-device privacy barrier only, not a security boundary; no automated test proves screenshots/OS snapshots/process memory are private.
- Login providers and several non-game Step 2 preview/reference surfaces remain placeholders; online rooms explicitly say no backend is connected.
- The UI still reads local engine state directly; this is not server-authoritative. No multiplayer, authentication, reconnect, or network hidden-information security exists.
- The table has not been validated for narrow device sizes or desktop browser. Rules sheet is only a summary, and timeout during an initial peek/pass-cover is not separately timed. Animation does not yet cover all requested card trajectories. Power variants absent from config remain unsupported.
- Keep rule variations unresolved unless the owner selects a physical deck edition; do not silently map Kaab Dayer or Basra to existing effects.

## Tests added/updated (not run)

- `test/game_table_interaction_test.dart`: taps the real draw-pile widget and asserts pending engine card and visible pending card; checks Pass & Play table is replaced by cover after temporary peek clears.
- `test/session_timer_test.dart`: normal-turn timeout progression; timeout during pending draw decision; timeout during unresolved power.
- `test/game_session_flow_test.dart`: initial peek exact count/flip-back; discard-take forced exchange and bot progression; Screw end-of-round/scoring; match rounds/ranking/restart; four configured powers; Pass & Play handoff sequence and saved round hands.
- `test/engine_test.dart`: adds non-power discard turn advancement and rejection of draw/take/Screw during unresolved power; also asserts same-seat BLIND SWAP is rejected in power validation.
- `test/additions_test.dart` existing coverage includes PlayerView privacy projection, engine timeout, MatchEngine aggregation/rotation/ranking.
- `test/step2_ui_test.dart` covers Home labels/Arabic direction and deferred auth notice.

**No tests have been executed.** Flutter/Dart are not installed (`flutter: command not found`). No analyzer, tests, or build result is available. A delimiter scan and localization-accessor lookup are only static checks, not compilation.

## Online and iPhone release readiness

The workspace inventory contains no backend/server project, WebSocket implementation, HTTP client, Firebase/Supabase configuration, room authorization, guest identity service, or friend system. The online room screens are unavailable notices only. No deployable endpoint, account credentials, tunnel, signing service, or mounted Windows/Mac host is available here. Therefore this pass does not implement or claim real online multiplayer, server-side guest identity/friends, a reachable HTTPS URL, a PWA release, or a native iOS IPA. An offline local pass/bot build cannot satisfy the requested multi-iPhone online test; do not tell friends to connect to a fabricated URL.

The missing `PlayerView` import and positional-record field accesses noted in the request were verified in the current checkout and corrected (`player_view.dart`; record access via `.$1`/`.$2`). `main.dart` already contains the Flutter services import for `SystemChrome`/`DeviceOrientation`. These edits are source-level only until analyzed with the SDK.

## Required local verification

From the existing repo root, use the project-compatible Flutter SDK and run:

```sh
flutter pub get
flutter gen-l10n
flutter analyze --no-fatal-infos
flutter test
flutter build web --release
```

Fix failures and manually check actual bot play, Pass & Play handoff, timer expiry in every action phase, English/Arabic layout, card readability, and round/match results. Build/run Android where available and use configured cloud CI for iOS signing. Do not claim CI green absent a successful Actions run. No code was committed or pushed by this work.
