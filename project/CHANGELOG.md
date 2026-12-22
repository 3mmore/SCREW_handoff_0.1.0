# Changelog

## Unreleased — 2026-12-21 Arena continuation (source-level, pending executable CI run)

- Hardened the shared engine: Basra is rejected while a drawn card is pending; round setup clears stale pending/KAAB/LOOK state; an inspected LOOK & SWAP can be skipped only when the actor's hand is empty (exchange impossible).
- Local session: opponent-slot validation now uses the opponent's hand size; power timeouts skip safely instead of throwing on empty hands/impossible KAAB modes.
- Backend: matching empty-hand timeout guards; stale `lookTarget`/`activePower` cleared on round/match transitions; persisted event history capped at 128 events.
- Online client: exponential reconnect backoff (1s–30s), socket cleanup on reconnect, guest token preserved across transient HTTP failures at launch, identity restored from the WebSocket auth payload, hub refresh retries bootstrap.
- Audio: mute/volume persist across restarts (SharedPreferences, clamped), restore in `main`, icons/dialogs listen to changes; Settings "Sound Effects" toggle drives the real service; sound dialogs localized EN/AR.
- Mobile/RTL: hands can no longer overflow narrow screens (local `FittedBox`, online fitted card widths, `Wrap` in results/opponent seats), directional table layout/padding for Arabic mirroring, button-label ellipsizing, localized KAAB mode labels and power hints, corrected stale scoring rules text in EN/AR.
- Tests: engine Basra-while-drawn + empty-hand LOOK & SWAP; audio persistence; online hand-width, reconnect backoff, 320×640 EN/AR table layout; backend KAAB `ownTwo`, خُد dual-client counts, observer-socket private-reveal absence, and interrupted power-phase restart recovery scenarios. Expected Flutter suite: 50 tests.
- Localization: online hub/lobby fully localized EN/AR (invite dialog, tabs, room lobby, friends, profile, error toasts, badges, semantics labels; 186 keys total); `deckCount`/`roundTurn` parameterized so numbers no longer live in translations; BASRA button localized; Arabic `onlineNotAvailable` polished.
- Fixes from the first executable run (maintainer Windows machine at `7445ff6`: pub get OK, backend PASS, flutter test 48/51): `ScrewAudio` now creates its platform player lazily via an injectable factory (no plugin initialization at construction; settings/persistence tests run plugin-free, production playback unchanged), and the table piles row scales down instead of overflowing on narrow EN/AR screens. Rerun pending.
- Mobile gameplay polish: inward-facing opponent card orientation for all seats (local + online, RTL-aware), real draw/discard card flight animations deduped by card id, selection lift, phase cross-fades, first-gesture iOS audio unlock with lifecycle resume and cached cue sources, startup precache of all card art, landscape-aware scaling, and no-zoom viewport on web. Engine/rules/server unchanged. Pending Windows + iPhone verification.
- Stitch luxury kit integration: 18 card fronts + universal card back (560x800 PNGs) under `assets/cards/png/`, central identity mapping in `deck.dart`, image faces in local/online card widgets (drawn fallback only for khud, whose front was not supplied); old card back removed from all screens. KAAB DAYR selections now accumulate visibly with an EN/AR progress hint (local + online) and new controller tests. Responsive card sizing by phone width, tappable public activity history (local strip + online header), animated selection glow and draw-pile flip. Pending maintainer Windows rerun (analyze/test/web build).
- Repo: extracted `SCREW_handoff_0.1.0.zip` into `project/` on the Arena branch and added a ready-to-activate root CI workflow at `docs/github-actions-root-ci.yml` (push blocked by GitHub App `workflows` permission; see `PROJECT_STATUS.md`).

## 0.1.0+1 — working-tree handoff

- Added authoritative rule flows for خُد, explicit KAAB DAYR mode choice, mandatory LOOK & SWAP, Basra movement/matching, cumulative scoring, and round completion.
- Added coverage for card conservation across saved round zones and variable hand sizes.
- Updated backend integration final-turn client actions so all pending power types resolve; added result-state traces and avoided reading a single socket's broadcast twice.
- Added synthesized UI cue files and a sound service with mute/volume controls for local play.
- Preserved supplied Stitch design references and documented missing exported faces.
- Verification and platform blockers are recorded in `PROJECT_STATUS.md` and `KNOWN_ISSUES.md`.
