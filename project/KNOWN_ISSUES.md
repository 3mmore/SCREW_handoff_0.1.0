# Known issues and blockers

Updated 2026-12-21 (see `PROJECT_STATUS.md` for the full verification
boundary of that sandbox run).

1. **Stitch card fronts integrated, with one missing identity.** The
   supplied `stitch_luxury_card_game_ui_kit` ZIP contained individual
   560x800 PNG fronts for every identity except **خُد (khud)** — khud
   cards therefore still use the drawn fallback face (reported, not
   invented). The kit also contains no SVG files despite its inventory
   doc mentioning `600x840` SVGs; PNGs are the supplied source. The
   universal card back (`assets/cards/png/card_back.png`) replaced the
   old premium back everywhere; the old file was removed. To complete
   khud, supply its individual front export and add one line to
   `cardArtAsset` in `lib/config/deck.dart`.
2. **Android SDK absent in sandbox.** `flutter build apk` cannot run here (no SDK, no Java). The ready-made root CI workflow (`docs/github-actions-root-ci.yml`, copy to `.github/workflows/ci.yml`) builds a debug APK on GitHub-hosted runners; a *release* APK still needs signing configuration.
3. **Root CI workflow blocked by GitHub App permission.** Pushing `.github/workflows/ci.yml` is rejected because the connected Arena GitHub App lacks `workflows` permission. Reconnect GitHub with workflows permission (or push the file with another credential), then copy `docs/github-actions-root-ci.yml` to `.github/workflows/ci.yml`. Until then the executable baseline relies on a machine with Flutter + network access to pub.dev/storage.googleapis.com.
4. **Web build nuance (unchanged).** Plain `flutter build web --release` was previously observed to stall during Wasm dry-run compilation. The diagnostic `flutter build web --release --no-wasm-dry-run` passed in the earlier workspace. Wasm compilation remains unverified; do not spend another long run on it without a diagnostic plan.
5. **Sound settings persistence — implemented in source, pending executable verification.** Mute/volume now persist via SharedPreferences and restore at startup; unit tests cover load/save/clamp. Actual `audioplayers` playback, volume audibility, and mute behavior on target devices still need device QA. Music/haptics toggles in the Step-2 settings preview remain decorative (no music/haptics systems exist); the Sound Effects toggle is wired to the real service.
6. **Independent-client depth — addressed in source, pending an executable run.** The standalone backend runner now includes: KAAB `ownTwo` end-to-end (mode-first, opponent/duplicate rejection, privacy), خُد sender/receiver counts asserted on *both* sockets, timed absence of `private.power_reveal` on observer sockets for LOOK & SWAP / PEEK / KAAB (via per-socket received-message history plus card-id scans), and interrupted *power-phase* restart recovery with persisted action-id dedup. These scenarios have been syntax-checked but not yet executed in the 2026-12-21 sandbox (no Dart SDK); run `dart run backend/test/server_integration_test.dart` where Dart is available.
7. **No target visual QA yet.** New 320×640 EN/AR widget tests guard the local table against overflow, but no real phone/browser screenshots have been taken after the responsive/RTL changes. Card readability at small sizes, actual Arabic shaping, and online table layout on a narrow device still need visual confirmation.
8. **Online in-game prompts bypass ARB.** The online hub/lobby is fully
   localized (186 keys), but the in-game online view still uses inline
   `_isArabic ? '…' : '…'` ternaries for prompts/labels (functional in
   EN/AR, including Egyptian-dialect wording). Migrate them to ARB keys
   opportunistically so translators own all strings in one place.
9. **ZIP-only repository history.** `main` contains only `SCREW_handoff_0.1.0.zip`. The extracted source is committed under `project/` on the Arena branch; merging that branch (or flattening `project/` to the root in a follow-up) is a maintainer decision. The nested `project/.github/workflows/flutter-ci.yml` does not run from GitHub in this layout — use the root workflow file described above.

Previously resolved in earlier milestones (kept for context): backend
final-turn client actions for all pending powers, Basra synchronization
across independent clients, guest/friend workflows, and restart/reconnect
persistence of identity, rooms, knowledge and seen action ids.
