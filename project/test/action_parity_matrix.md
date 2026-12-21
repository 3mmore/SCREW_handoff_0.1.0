# Bot/controller ↔ authoritative online action parity matrix

Both modes call `GameEngine` from `lib/engine/game_engine.dart`; bots are a turn-policy in `GameSessionController`, while online requests are validated then applied to the same engine by `ScrewServer._gameAction`. This matrix records the concrete suites exercised. It is not a claim that every parity permutation or real Windows/iPhone device has been run.

| Action / rule | Shared engine / bot coverage | Independent online-client/backend coverage | Verified behavior |
|---|---|---|---|
| Draw, take discard, replace, discard drawn | `test/engine_test.dart`; `test/game_session_flow_test.dart` | `backend/test/server_integration_test.dart` | Top card handling, forced swap for discard-pile take, action/turn checks |
| Initial two-card peek / private visibility | engine and session flow tests | two-client room integration | Owner-only private reveal; public projection contains counts, not hidden identities |
| Own peek / opponent spy | engine + local power-flow tests | power protocol integration | Player-specific reveal routed only to acting socket; temporary display hides again |
| BLIND SWAP | engine power validation | server integration power traversal | Different-player slots exchanged without reveal; knowledge invalidated |
| LOOK & SWAP | engine power validation | server integration power traversal | Private target reveal, explicit decision, then atomic exchange |
| TAKE & GIVE | engine + local flow | server integration power traversal | Blind exchange and knowledge invalidation |
| KAAB DAYR | engine requires exactly two distinct own slots; local flow test | server integration sends two own-slot inspections | Opponent targeting rejected; private reveal and retained own knowledge |
| BASRA table action | success/miss engine test and local-controller flow | `backend/test/basra_sync_test.dart`, two independent sockets | Match removes selected card (3 cards); miss prepends visible card (5 cards); peers see count, replay rejected, count survives reconnect |
| SCREW / final turns / score | engine and local flow | two-client three-round and three- and four-client final-turn integration | Each other player gets a final turn; strict-lower penalty doubles caller score, ties do not |
| Timeouts / reconnect | engine/session timer tests | server integration restart/reconnect/timeout checks | Deterministic action recovery and persisted private/public state |

Not covered by this matrix: public Cloudflare tunnel from Windows, native Windows process lifecycle, real iPhone Safari, and pixel-level animation timing. Those require the Windows/device/network environment and are not reported as tested here.
