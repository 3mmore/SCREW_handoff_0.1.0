# SCREW rules, engine, and verification audit

## Current architecture

`GameEngine` is the single round rules authority used by bot/local sessions and by the Dart backend. `GameSessionController` supplies local-human/bot decisions; `ScrewServer._gameAction` authenticates and validates online intents before calling the same engine. `PlayerView` exposes card counts/positions and only the requesting player's remembered cards. Online state serialization sends each viewer's `yourKnownCards` separately; opponent arrays contain counts/seat positions, never identities. Private peek messages are sent only to the acting socket.

Online commands are serialized, accept client action IDs for deduplication, and produce increasing room revisions and stable event IDs. Reconnect restores the persisted match, hand sizes, knowledge, action IDs, and event sequence.

## User-confirmed facts and rules

- 60 total physical cards; exact card multiplicities remain unverified.
- Two to four players; each starts with four cards and privately inspects exactly two.
- Fixed positional hand cards, lowest total wins.
- Calling SCREW gives each other player exactly one final turn, then reveal/score.
- SCREW caller is doubled only when some other player has a strictly lower score. A tie for lowest does not apply this penalty.
- Confirmed special scores: -1, Screw Driver 0, +20, Red SCREW 25.
- Confirmed command powers: 7/8 inspect one own card; 9/10 inspect one opponent card; TAKE & GIVE blind exchange; KAAB DAYR inspects any two distinct own-hand cards privately; Basra command card's prior remove-one behavior is preserved only as a separately configured drawn power. A command activates only when drawn from the draw pile, never merely by holding it.
- Arena's BLIND SWAP and LOOK & SWAP remain separate card powers with distinct engine methods.
- New always-available BASRA turn action selects any own card and compares it with the visible table card. On match it permanently removes the selected card; on miss it takes the table card and inserts it at the far left. Server and engine synchronize hand sizes 3/5 and support an empty discard/table after a miss.

## Basra match predicate limitation

The latest supplied Stitch references state the prior Basra discard behavior but do not describe the new match/mismatch comparison. No primary physical rule sheet or card text in the supplied project defines whether comparison is by numeral rank, card family, emblem, or exact identity. The implementation currently uses equal printed numeral value for two number cards and exact kind/value/command identity for specials. This is explicitly a provisional software predicate, not a verified physical rule. Confirm the physical matching condition before treating this edge case as authentic.

## Configured deck status

`lib/config/deck.dart` contains an editable 60-card placeholder. `unverifiedCardQuantities` sums to 60 and its multiplicities are expressly not an authentic physical distribution. It currently includes one placeholder BLIND SWAP and one LOOK & SWAP card, with adjusted numeral copies; these counts are also unverified. `unverifiedCommandScore` is 10 for command cards solely as a placeholder because their physical score was not confirmed. Only the listed user-confirmed special scores and numeral values are asserted as verified.

## Test coverage currently present

- `test/engine_test.dart`: engine actions, variable hand sizes, Basra success/miss/order, SCREW strict-lower doubling, all powers.
- `test/game_session_flow_test.dart`: bot/controller flows and own-hand KAAB DAYR constraints.
- `backend/test/server_integration_test.dart`: multi-round two-client room, four-player final-turn room, protocol powers, privacy/reconnect/timeout/scoring.
- `backend/test/basra_sync_test.dart`: separate authenticated WebSocket clients verify 3/5 card-count synchronization, duplicate-action rejection, and reconnect persistence.
- `test/action_parity_matrix.md`: component/action parity cross-reference.

## External Stitch source audit

Latest fetched supplied repository HEAD: `0afff706a9ba6d511ea534158237d29be1bafae4` from `https://github.com/3mmore/stitch_luxury_card_game_ui_kit.git`. It contains latest HTML/CSS references for the card system, table, power states, rules, and card back, and a logo/icon image. It does **not** contain separately exported playing-card face/back image assets. Exact reference source is copied under `design_reference/stitch_latest_0afff706/`; the new PWA icons use the supplied Stitch logo artwork. Flutter card widgets are not pixel-identical HTML renders, and no generated/recreated card-face artwork is represented as authentic. This remains an implementation limitation.

## Validation boundaries

The latest full Flutter test run and Dart backend integration test passed in this Linux workspace. The Flutter Web release build passed. Analyzer currently yields info-only lint/deprecation items. No native Windows launch, Windows backend process shutdown, public Cloudflare tunnel, real iPhone Safari, or pixel-level animation timing was exercised here. The Windows launcher and diagnostics are present but require owner-side Windows verification.
