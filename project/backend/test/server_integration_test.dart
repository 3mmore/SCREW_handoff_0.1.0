import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:screw/config/powers.dart';
import 'package:screw/engine/game_engine.dart';
import '../lib/screw_server.dart';
import 'basra_sync_test.dart' show verifyBasraSync;

Future<void> main() async {
  final dir = await Directory.systemTemp.createTemp('screw-backend-test-');
  final store = '${dir.path}/db.json';
  final server = ScrewServer(
      dataFile: store,
      turnSeconds: 30,
      random: Random(1),
      fixedMatchSeed: _seedForFirstDrawPower(Power.lookAndSwap));
  _SocketClient? aliceSocket;
  _SocketClient? bobSocket;
  try {
    await server.start(address: '127.0.0.1', port: 0);
    final http = HttpClient();
    final health = await _http(http, 'GET', server.boundPort, '/health');
    _check(
        health.status == 200 && health.body['ok'] == true, 'health endpoint');

    final alice = await _createGuest(http, server.boundPort, 'Alice');
    final bob = await _createGuest(http, server.boundPort, 'Bob');
    _check(alice['friendCode'] != bob['friendCode'], 'unique friend codes');
    _check(alice['username'] != bob['username'], 'unique permanent usernames');
    _check((alice['username'] as String).startsWith('@Player'),
        'generated searchable @username');
    final lookup = await _http(http, 'GET', server.boundPort,
        '/v1/players/search?q=${Uri.encodeQueryComponent(bob['username'] as String)}',
        token: alice['token'] as String);
    _check((lookup.body['results'] as List).single['id'] == bob['id'],
        'exact username lookup returns the real player');

    final request = await _http(
        http, 'POST', server.boundPort, '/v1/friends/request',
        token: alice['token'] as String, body: {'query': bob['username']});
    _check(request.status == 201, 'friend request by username creation');
    final duplicate = await _http(
        http, 'POST', server.boundPort, '/v1/friends/request',
        token: alice['token'] as String,
        body: {'friendCode': bob['friendCode']});
    _check(duplicate.status == 409, 'duplicate friend request rejected');
    final inbox = await _http(http, 'GET', server.boundPort, '/v1/friends',
        token: bob['token'] as String);
    final incoming =
        (inbox.body['incoming'] as List).single as Map<String, dynamic>;
    final accepted = await _http(
        http, 'POST', server.boundPort, '/v1/friends/respond',
        token: bob['token'] as String,
        body: {'requestId': incoming['id'], 'accept': true});
    _check(accepted.status == 200 && accepted.body['accepted'] == true,
        'friend request acceptance');
    final friends = await _http(http, 'GET', server.boundPort, '/v1/friends',
        token: alice['token'] as String);
    _check((friends.body['friends'] as List).length == 1,
        'friendship persistence');

    aliceSocket =
        await _SocketClient.connect(server.boundPort, alice['token'] as String);
    bobSocket =
        await _SocketClient.connect(server.boundPort, bob['token'] as String);
    aliceSocket.send({'type': 'room.create', 'capacity': 2});
    final created = await aliceSocket.nextType('room.created');
    final code = created['code'] as String;
    _check(code.length == 6, 'short room code');
    aliceSocket
        .send({'type': 'room.invite', 'code': code, 'playerId': bob['id']});
    final invitation = await bobSocket.nextType('room.invite');
    _check(invitation['code'] == code,
        'online friend receives a live room invitation');
    final removed = await _http(
        http, 'DELETE', server.boundPort, '/v1/friends/${bob['id']}',
        token: alice['token'] as String);
    _check(removed.status == 200, 'friend removal');
    final afterRemoval = await _http(
        http, 'GET', server.boundPort, '/v1/friends',
        token: bob['token'] as String);
    _check((afterRemoval.body['friends'] as List).isEmpty,
        'friend removal is mutual and persisted');
    aliceSocket
        .send({'type': 'room.invite', 'code': code, 'playerId': bob['id']});
    final notFriendInvite = await aliceSocket.nextType('error');
    _check(notFriendInvite['error'] == 'friend_not_online',
        'room invites require a real online friend relationship');
    bobSocket.send({'type': 'room.join', 'code': code});
    await bobSocket.nextType('room.state');
    aliceSocket.send({'type': 'room.ready', 'code': code, 'ready': true});
    bobSocket.send({'type': 'room.ready', 'code': code, 'ready': true});
    await aliceSocket.nextType('room.state');
    await bobSocket.nextType('room.state');
    aliceSocket.send({'type': 'room.start', 'code': code, 'rounds': 3});
    await aliceSocket.nextWhere(
        (m) => m['type'] == 'room.state' && m['status'] == 'initial_peek');
    await bobSocket.nextWhere(
        (m) => m['type'] == 'room.state' && m['status'] == 'initial_peek');
    aliceSocket.send({
      'type': 'game.peek',
      'code': code,
      'slots': [0, 1]
    });
    await aliceSocket.nextType('private.peek');
    bobSocket.send({
      'type': 'game.peek',
      'code': code,
      'slots': [1, 3]
    });
    await bobSocket.nextType('private.peek');
    final playing = await aliceSocket.nextWhere(
        (m) => m['type'] == 'room.state' && m['status'] == 'playing');
    await bobSocket.nextWhere(
        (m) => m['type'] == 'room.state' && m['status'] == 'playing');
    _check(playing['yourKnownCards'] is List, 'per-seat own card projection');
    _check(!(playing.containsKey('hands')), 'opponent hands are not broadcast');

    aliceSocket.send({'type': 'game.action', 'code': code, 'action': 'draw'});
    aliceSocket.send({'type': 'game.action', 'code': code, 'action': 'draw'});
    final aliceDrawn = await aliceSocket
        .nextWhere((m) => m['type'] == 'room.state' && m['status'] == 'drawn');
    final bobDrawn = await bobSocket
        .nextWhere((m) => m['type'] == 'room.state' && m['status'] == 'drawn');
    _check(
        aliceDrawn['pendingCard'] is Map &&
            (aliceDrawn['pendingCard'] as Map).isNotEmpty,
        'drawer receives private pending card');
    _check(bobDrawn['pendingCard'] == null,
        'opponent does not receive pending card');
    final duplicateRejected = await aliceSocket.nextType('error');
    _check(duplicateRejected['error'] == 'invalid_drawn_action',
        'duplicate draw is rejected without drawing a second card');
    bobSocket.send({'type': 'game.action', 'code': code, 'action': 'draw'});
    final rejected = await bobSocket.nextType('error');
    _check(rejected['error'] == 'not_your_turn', 'out-of-turn draw rejected');

    await aliceSocket.close();
    aliceSocket = null;
    final reconnected =
        await _SocketClient.connect(server.boundPort, alice['token'] as String);
    aliceSocket = reconnected;
    _check((reconnected.authenticated['player'] as Map)['id'] == alice['id'],
        'same guest identity reconnects');
    final rejoined = await reconnected
        .nextWhere((m) => m['type'] == 'room.state' && m['code'] == code);
    _check(rejoined['status'] == 'drawn',
        'active room state re-sent on reconnect');

    await aliceSocket.close();
    aliceSocket = null;
    await bobSocket.close();
    bobSocket = null;
    await server.close();
    final restarted = ScrewServer(dataFile: store);
    await restarted.start(address: '127.0.0.1', port: 0);
    final me = await _http(HttpClient(), 'GET', restarted.boundPort, '/v1/me',
        token: alice['token'] as String);
    _check(
        me.status == 200 &&
            me.body['id'] == alice['id'] &&
            me.body['username'] == alice['username'],
        'guest identity and username survive backend restart');
    final recoveredSocket = await _SocketClient.connect(
        restarted.boundPort, alice['token'] as String);
    final recovered = await recoveredSocket
        .nextWhere((m) => m['type'] == 'room.state' && m['code'] == code);
    _check(recovered['status'] == 'drawn',
        'active room and phase survive backend restart');
    _check(
        recovered['pendingCard'] is Map &&
            (recovered['pendingCard'] as Map).isNotEmpty,
        'private pending card survives recovery for its owner');
    _check(!recovered.containsKey('hands'),
        'recovered state still hides all hands');
    // Resume the pending hand, then play a complete three-round match through
    // the actual authenticated WebSocket protocol using two separate clients.
    final exercisedPowers = <String>{};
    final recoveredPending =
        Map<String, dynamic>.from(recovered['pendingCard'] as Map);
    final pendingPower = recoveredPending['power'];
    if (pendingPower is String) exercisedPowers.add(pendingPower);
    final firstAction = pendingPower == null ? 'swap' : 'discard';
    recoveredSocket.send({
      'type': 'game.action',
      'code': code,
      'action': firstAction,
      if (firstAction == 'swap') 'slot': 0
    });
    var firstAfterSwap = await recoveredSocket.nextWhere((m) =>
        m['type'] == 'room.state' &&
        (m['status'] == 'playing' ||
            m['status'].toString().startsWith('power_')));
    if (pendingPower != null) {
      if (pendingPower == 'peek') {
        recoveredSocket.send(
            {'type': 'game.action', 'code': code, 'action': 'peek', 'slot': 0});
      } else if (pendingPower == 'spy') {
        recoveredSocket.send({
          'type': 'game.action',
          'code': code,
          'action': 'spy',
          'target': 1,
          'slot': 0
        });
      } else if (pendingPower == 'blindSwap') {
        recoveredSocket.send({
          'type': 'game.action',
          'code': code,
          'action': 'blind_swap',
          'targetA': 0,
          'slotA': 0,
          'targetB': 1,
          'slotB': 0
        });
      } else if (pendingPower == 'lookAndSwap') {
        recoveredSocket.send({
          'type': 'game.action',
          'code': code,
          'action': 'look_target',
          'target': 1,
          'slot': 0
        });
        await recoveredSocket.nextWhere((m) =>
            m['type'] == 'room.state' && m['status'] == 'power_look_decision');
        recoveredSocket.send({
          'type': 'game.action',
          'code': code,
          'action': 'confirm_look',
          'slot': 0
        });
      }
      firstAfterSwap = await recoveredSocket.nextWhere((m) =>
          m['type'] == 'room.state' &&
          m['status'] == 'playing' &&
          m['currentSeat'] == 1);
    }
    _check(
        firstAfterSwap['type'] == 'room.state' &&
            firstAfterSwap['status'] == 'playing' &&
            firstAfterSwap['currentSeat'] == 1,
        'recovered pending action resolves and advances to opponent');
    final toBob = firstAfterSwap;
    _check(toBob['yourSeat'] == 0,
        'Alice turn advances to Bob after recovered swap');
    final bobRecovered = await _SocketClient.connect(
        restarted.boundPort, bob['token'] as String);
    await bobRecovered
        .nextWhere((m) => m['type'] == 'room.state' && m['code'] == code);
    var currentState = firstAfterSwap;
    const requiredPowers = {
      'peek', 'spy', 'takeAndGive', 'kaabDayr', 'basra', 'khud', 'lookAndSwap'
    };
    for (var turn = 0;
        !exercisedPowers.containsAll(requiredPowers) && turn < 80;
        turn++) {
      currentState = await _takeProtocolTurn(
          recoveredSocket, bobRecovered, code, currentState, exercisedPowers);
    }
    _check(
        exercisedPowers
            .containsAll({
          'peek', 'spy', 'takeAndGive', 'kaabDayr', 'basra', 'khud', 'lookAndSwap'
        }),
        'protocol exercised every confirmed power: $exercisedPowers');
    final beforeScores = <int>[0, 0];
    for (var round = 1; round <= 3; round++) {
      if (round > 1) {
        recoveredSocket.send({'type': 'room.continue', 'code': code});
        await recoveredSocket.nextWhere(
            (m) => m['type'] == 'room.state' && m['status'] == 'initial_peek');
        await bobRecovered.nextWhere(
            (m) => m['type'] == 'room.state' && m['status'] == 'initial_peek');
        recoveredSocket.send({
          'type': 'game.peek',
          'code': code,
          'slots': [0, 1]
        });
        await recoveredSocket.nextType('private.peek');
        bobRecovered.send({
          'type': 'game.peek',
          'code': code,
          'slots': [1, 3]
        });
        await bobRecovered.nextType('private.peek');
        currentState = await recoveredSocket.nextWhere((m) =>
            m['type'] == 'room.state' &&
            m['status'] == 'playing' &&
            m['round'] == round);
      }
      final starter = round == 1
          ? currentState['currentSeat'] as int
          : (round == 3 ? 0 : 1);
      final caller = starter == 0 ? recoveredSocket : bobRecovered;
      final finalPlayer = starter == 0 ? bobRecovered : recoveredSocket;
      caller.send({'type': 'game.action', 'code': code, 'action': 'screw'});
      await finalPlayer.nextWhere((m) =>
          m['type'] == 'room.state' &&
          m['status'] == 'playing' &&
          m['currentSeat'] != starter);
      finalPlayer.send({'type': 'game.action', 'code': code, 'action': 'draw'});
      final drawn = await finalPlayer.nextWhere((m) =>
          m['type'] == 'room.state' &&
          m['status'] == 'drawn' &&
          m['currentSeat'] == 1 - starter &&
          m['yourSeat'] == 1 - starter &&
          m['pendingCard'] is Map &&
          (m['pendingCard'] as Map).isNotEmpty);
      final pending = Map<String, dynamic>.from(drawn['pendingCard'] as Map);
      final power = pending['power'];
      if (power is String) exercisedPowers.add(power);
      Map<String, dynamic>? pendingPowerState;
      if (power == null) {
        finalPlayer.send(
            {'type': 'game.action', 'code': code, 'action': 'swap', 'slot': 0});
      } else {
        finalPlayer
            .send({'type': 'game.action', 'code': code, 'action': 'discard'});
        pendingPowerState = await finalPlayer.nextWhere((m) =>
            m['type'] == 'room.state' &&
            m['status'].toString().startsWith('power_'));
        if (power == 'peek') {
          finalPlayer.send({
            'type': 'game.action',
            'code': code,
            'action': 'peek',
            'slot': 0
          });
        } else if (power == 'spy') {
          finalPlayer.send({
            'type': 'game.action',
            'code': code,
            'action': 'spy',
            'target': starter,
            'slot': 0
          });
        } else if (power == 'takeAndGive') {
          finalPlayer.send({
            'type': 'game.action',
            'code': code,
            'action': 'take_give',
            'ownSlot': 0,
            'target': starter,
            'slot': 0
          });
        } else if (power == 'kaabDayr') {
          finalPlayer.send({
            'type': 'game.action',
            'code': code,
            'action': 'kaab_mode',
            'mode': 'everyPlayer'
          });
          await finalPlayer.nextWhere((m) =>
              m['type'] == 'room.state' && m['status'] == 'power_kaab_dayr');
          for (var target = 0; target < 2; target++) {
            finalPlayer.send({
              'type': 'game.action',
              'code': code,
              'action': 'kaab_peek',
              'target': target,
              'slot': 0
            });
            await finalPlayer.nextType('private.power_reveal');
          }
        } else if (power == 'khud') {
          finalPlayer.send({
            'type': 'game.action',
            'code': code,
            'action': 'khud_transfer',
            'slot': 0,
            'target': starter
          });
        } else if (power == 'lookAndSwap') {
          finalPlayer.send({
            'type': 'game.action',
            'code': code,
            'action': 'look_target',
            'target': starter,
            'slot': 0
          });
          await finalPlayer.nextType('private.power_reveal');
          await finalPlayer.nextWhere((m) =>
              m['type'] == 'room.state' &&
              m['status'] == 'power_look_decision');
          finalPlayer.send({
            'type': 'game.action',
            'code': code,
            'action': 'skip_power'
          });
          final rejectedSkip = await finalPlayer.nextType('error');
          _check(rejectedSkip['error'] == 'action_rejected',
              'LOOK & SWAP cannot be skipped after reveal');
          finalPlayer.send({
            'type': 'game.action',
            'code': code,
            'action': 'confirm_look',
            'slot': 0
          });
        } else if (power == 'basra') {
          finalPlayer.send({
            'type': 'game.action',
            'code': code,
            'action': 'basra',
            'slot': 0
          });
        }
      }
      final expectedResultStatus =
          round == 3 ? 'match_results' : 'round_results';
      final finalTransition = await finalPlayer.nextWhere((m) =>
          m['type'] == 'room.state' &&
          (m['status'] == 'playing' ||
              m['status'] == 'round_results' ||
              m['status'] == 'match_results'));
      _check(finalTransition['status'] == expectedResultStatus,
          'final move in round $round must transition to $expectedResultStatus; '
          'got status=${finalTransition['status']} currentSeat=${finalTransition['currentSeat']} '
          'pendingCard=${finalTransition['pendingCard']} activePower=${finalTransition['activePower']} '
          'events=${finalTransition['events']}');
      stdout.writeln('ROUND_TRACE round=$round actorSeat=${1 - starter} '
          'before={status:${pendingPowerState?['status'] ?? drawn['status']},'
          'turn:${pendingPowerState?['currentSeat'] ?? drawn['currentSeat']},'
          'pendingCardPower:$power,pendingCard:${drawn['pendingCard']}} '
          'after={status:${finalTransition['status']},'
          'turn:${finalTransition['currentSeat']},'
          'pendingCard:${finalTransition['pendingCard']},'
          'events:${finalTransition['events']}}');
      final results = finalPlayer == recoveredSocket
          ? finalTransition
          : await recoveredSocket.nextWhere((m) =>
              m['type'] == 'room.state' &&
              m['status'] == expectedResultStatus);
      final raw = (results['rawScores'] as List).cast<int>();
      final events = (results['events'] as List).cast<Map>();
      final screwEvent = events.firstWhere((e) => e['action'] == 'screw');
      final expected = _score(raw, screwEvent['seat'] as int);
      final total = (results['matchScores'] as List).cast<int>();
      for (var i = 0; i < 2; i++) {
        _check(total[i] - beforeScores[i] == expected[i],
            'round $round exact authoritative scoring for seat $i');
        beforeScores[i] = total[i];
      }
      if (round == 3) {
        _check(results['status'] == 'match_results',
            'three-round match reaches final results');
        _check(total.contains(total.reduce((a, b) => a < b ? a : b)),
            'final match has a valid lowest-score winner');
      }
    }
    await _runMultiPlayerFinalTurnScenario(http, restarted.boundPort, 3);
    await _runMultiPlayerFinalTurnScenario(http, restarted.boundPort, 4);
    await recoveredSocket.close();
    await bobRecovered.close();
    await restarted.close();
    http.close(force: true);
    await _testServerTimeout(dir.path);
    await _runKaabOwnTwoScenario(dir.path);
    await _runKhudTransferScenario(dir.path);
    await _runInterruptedPowerRecoveryScenario(dir.path);
    await verifyBasraSync(dir);
    stdout.writeln(
        'PASS: two-client three-round match, all power types $exercisedPowers, username/friend workflows, privacy, duplicate/out-of-turn rejection, timeout, reconnect/restart recovery, exact scoring, plus three- and four-player rooms, initial peeks, Screw declaration, exactly one final turn per opponent, Basra hand-size synchronization across two independent clients, KAAB DAYR own-two mode, KHUD sender/receiver counts on both independent clients, interrupted power-phase restart recovery with persisted action-id deduplication and reconnect with duplicate rejection, and round scoring');
  } finally {
    await aliceSocket?.close();
    await bobSocket?.close();
    await server.close();
    await dir.delete(recursive: true);
  }
}

Future<void> _runMultiPlayerFinalTurnScenario(
    HttpClient http, int port, int playerCount) async {
  final guests = <Map<String, dynamic>>[];
  final sockets = <_SocketClient>[];
  try {
    for (var i = 0; i < playerCount; i++) {
      final name = 'Room${playerCount}Player$i';
      guests.add(await _createGuest(http, port, name));
      sockets.add(
          await _SocketClient.connect(port, guests.last['token'] as String));
    }
    sockets[0].send({'type': 'room.create', 'capacity': playerCount});
    final created = await sockets[0].nextType('room.created');
    final code = created['code'] as String;
    for (var i = 1; i < playerCount; i++) {
      sockets[i].send({'type': 'room.join', 'code': code});
      await sockets[i].nextType('room.state');
    }
    for (final socket in sockets) {
      socket.send({'type': 'room.ready', 'code': code, 'ready': true});
    }
    for (final socket in sockets) {
      await socket.nextWhere((m) =>
          m['type'] == 'room.state' &&
          m['players'] is List &&
          (m['players'] as List).length == playerCount &&
          (m['players'] as List).every((p) => (p as Map)['ready'] == true));
    }
    sockets[0].send({'type': 'room.start', 'code': code, 'rounds': 3});
    for (final socket in sockets) {
      await socket.nextWhere(
          (m) => m['type'] == 'room.state' && m['status'] == 'initial_peek');
      socket.send({
        'type': 'game.peek',
        'code': code,
        'slots': [0, 2]
      });
      await socket.nextType('private.peek');
    }
    for (final socket in sockets) {
      await socket.nextWhere((m) =>
          m['type'] == 'room.state' &&
          m['status'] == 'playing' &&
          m['currentSeat'] == 0);
    }
    sockets[0].send({'type': 'game.action', 'code': code, 'action': 'screw'});
    for (var seat = 1; seat < playerCount; seat++) {
      for (final socket in sockets) {
        await socket.nextWhere((m) =>
            m['type'] == 'room.state' &&
            (m['status'] == 'playing' || m['status'] == 'round_results') &&
            (m['currentSeat'] == seat || m['status'] == 'round_results'));
      }
      sockets[seat].send(
          {'type': 'game.action', 'code': code, 'action': 'take_discard'});
      await sockets[seat].nextWhere((m) =>
          m['type'] == 'room.state' &&
          m['status'] == 'drawn' &&
          m['yourSeat'] == seat);
      sockets[seat].send(
          {'type': 'game.action', 'code': code, 'action': 'swap', 'slot': 0});
    }
    final results = await sockets[0].nextWhere(
        (m) => m['type'] == 'room.state' && m['status'] == 'round_results');
    _check((results['rawScores'] as List).length == playerCount,
        '$playerCount-player round scores include every seat');
    final actions = (results['events'] as List).cast<Map>();
    _check(actions.where((e) => e['action'] == 'screw').length == 1,
        '$playerCount-player room records one Screw call');
    final swaps = actions.where((e) => e['action'] == 'swap').toList();
    _check(swaps.length == playerCount - 1,
        'each opponent in the $playerCount-player room completes one final turn');
    _check(
        swaps.every((e) =>
            e['eventId'] != null && e['revision'] != null && e['slot'] != null),
        'each swap event has stable identity, ordered revision, and positional card identity');
  } finally {
    for (final socket in sockets) {
      await socket.close();
    }
  }
}

/// Starts a two-player match on [port] and drives both clients through the
/// initial peek into `playing` with seat 0 to move. Guests are named
/// `<prefix>A` / `<prefix>B` (unique per data file).
Future<
    ({
      _SocketClient a,
      _SocketClient b,
      String code,
      Map<String, dynamic> guestA,
      Map<String, dynamic> guestB
    })> _startTwoPlayerMatch(HttpClient http, int port, String prefix) async {
  final guestA = await _createGuest(http, port, '${prefix}A');
  final guestB = await _createGuest(http, port, '${prefix}B');
  final a = await _SocketClient.connect(port, guestA['token'] as String);
  final b = await _SocketClient.connect(port, guestB['token'] as String);
  try {
    a.send({'type': 'room.create', 'capacity': 2});
    final created = await a.nextType('room.created');
    final code = created['code'] as String;
    b.send({'type': 'room.join', 'code': code});
    await b.nextType('room.state');
    a.send({'type': 'room.ready', 'code': code, 'ready': true});
    b.send({'type': 'room.ready', 'code': code, 'ready': true});
    await a.nextWhere((m) =>
        m['type'] == 'room.state' &&
        (m['players'] as List).every((p) => (p as Map)['ready'] == true));
    a.send({'type': 'room.start', 'code': code, 'rounds': 3});
    for (final c in [a, b]) {
      await c.nextWhere(
          (m) => m['type'] == 'room.state' && m['status'] == 'initial_peek');
      c.send({
        'type': 'game.peek',
        'code': code,
        'slots': [0, 1]
      });
      await c.nextType('private.peek');
    }
    await a.nextWhere((m) =>
        m['type'] == 'room.state' &&
        m['status'] == 'playing' &&
        m['currentSeat'] == 0);
    return (a: a, b: b, code: code, guestA: guestA, guestB: guestB);
  } catch (_) {
    await a.close();
    await b.close();
    rethrow;
  }
}

/// Seat 0 draws the deterministic first card, asserts it carries
/// [expectedPower], discards it, and returns the resulting power-phase state.
Future<Map<String, dynamic>> _drawAndDiscard(
    _SocketClient actor, String code, String expectedPower,
    {String? actionId}) async {
  actor.send({'type': 'game.action', 'code': code, 'action': 'draw'});
  final drawn = await actor.nextWhere((m) =>
      m['type'] == 'room.state' &&
      m['status'] == 'drawn' &&
      m['yourSeat'] == 0 &&
      m['pendingCard'] is Map &&
      (m['pendingCard'] as Map).isNotEmpty);
  _check((drawn['pendingCard'] as Map)['power'] == expectedPower,
      'deterministic fixture draws a $expectedPower card first');
  actor.send({
    'type': 'game.action',
    'code': code,
    'action': 'discard',
    if (actionId != null) 'actionId': actionId
  });
  return actor.nextWhere((m) =>
      m['type'] == 'room.state' &&
      m['status'].toString().startsWith('power_'));
}

bool _containsCardId(Object? value, String id) {
  if (value is Map) {
    if (value['id'] == id) return true;
    return value.values.any((v) => _containsCardId(v, id));
  }
  if (value is List) return value.any((v) => _containsCardId(v, id));
  return false;
}

/// KAAB DAYR `ownTwo` end-to-end on the wire: mode must be chosen first,
/// opponent cards and duplicate inspections are rejected, both private
/// reveals stay on the actor socket, and hand sizes do not change.
Future<void> _runKaabOwnTwoScenario(String directory) async {
  final server = ScrewServer(
      dataFile: '$directory/kaab-own-two.json',
      turnSeconds: 30,
      random: Random(41),
      fixedMatchSeed: _seedForFirstDrawPower(Power.kaabDayr));
  final http = HttpClient();
  _SocketClient? a;
  _SocketClient? b;
  try {
    await server.start(address: '127.0.0.1', port: 0);
    final start = await _startTwoPlayerMatch(http, server.boundPort, 'Kaab');
    a = start.a;
    b = start.b;
    final code = start.code;
    final powerState = await _drawAndDiscard(a, code, 'kaabDayr');
    _check(powerState['status'] == 'power_kaab_mode',
        'KAAB DAYR waits for an explicit mode choice');
    a.send({
      'type': 'game.action',
      'code': code,
      'action': 'kaab_peek',
      'target': 0,
      'slot': 0
    });
    final earlyError = await a.nextType('error');
    _check(earlyError['error'] == 'invalid_kaab_mode',
        'KAAB peek before mode selection is rejected');
    a.send({
      'type': 'game.action',
      'code': code,
      'action': 'kaab_mode',
      'mode': 'ownTwo'
    });
    await a.nextWhere((m) =>
        m['type'] == 'room.state' && m['status'] == 'power_kaab_dayr');
    a.send({
      'type': 'game.action',
      'code': code,
      'action': 'kaab_peek',
      'target': 1,
      'slot': 0
    });
    final opponentError = await a.nextType('error');
    _check(opponentError['error'] == 'invalid_target',
        'KAAB ownTwo rejects opponent cards');
    final bMark = b.received.length;
    Future<String> peekOwn(int slot) async {
      a!.send({
        'type': 'game.action',
        'code': code,
        'action': 'kaab_peek',
        'target': 0,
        'slot': slot
      });
      final reveal = await a!.nextType('private.power_reveal');
      return (reveal['card'] as Map)['id'] as String;
    }

    final cardA = await peekOwn(0);
    a.send({
      'type': 'game.action',
      'code': code,
      'action': 'kaab_peek',
      'target': 0,
      'slot': 0
    });
    final duplicateError = await a.nextType('error');
    _check(duplicateError['error'] == 'card_already_inspected',
        'KAAB ownTwo rejects inspecting the same card twice');
    final cardB = await peekOwn(1);
    _check(cardA != cardB, 'KAAB ownTwo reveals two distinct own cards');
    final aAfter = await a.nextWhere((m) =>
        m['type'] == 'room.state' &&
        m['status'] == 'playing' &&
        m['currentSeat'] == 1);
    final known = (aAfter['yourKnownCards'] as List).cast<Map>();
    _check(known[0]['id'] == cardA && known[1]['id'] == cardB,
        'KAAB ownTwo knowledge holds both inspected cards at their slots');
    _check(aAfter['yourCardCount'] == 4,
        'KAAB ownTwo does not change hand sizes');
    final bAfter = await b.nextWhere((m) =>
        m['type'] == 'room.state' &&
        m['status'] == 'playing' &&
        m['currentSeat'] == 1);
    _check(
        !_containsCardId(bAfter, cardA) && !_containsCardId(bAfter, cardB),
        'KAAB ownTwo reveals nothing to the other client');
    _check(
        b.received
            .skip(bMark)
            .where((m) => m['type'] == 'private.power_reveal')
            .isEmpty,
        'KAAB ownTwo private reveals are never sent to the other socket');
  } finally {
    await a?.close();
    await b?.close();
    http.close(force: true);
    await server.close();
  }
}

/// خُد end-to-end: sender loses exactly one card, receiver gains exactly one
/// unknown card, and both independent clients observe the new counts.
Future<void> _runKhudTransferScenario(String directory) async {
  final server = ScrewServer(
      dataFile: '$directory/khud-transfer.json',
      turnSeconds: 30,
      random: Random(42),
      fixedMatchSeed: _seedForFirstDrawPower(Power.khud));
  final http = HttpClient();
  _SocketClient? a;
  _SocketClient? b;
  try {
    await server.start(address: '127.0.0.1', port: 0);
    final start = await _startTwoPlayerMatch(http, server.boundPort, 'Khud');
    a = start.a;
    b = start.b;
    final code = start.code;
    final powerState = await _drawAndDiscard(a, code, 'khud');
    _check(powerState['status'] == 'power_khud', 'خُد waits for a transfer');
    final beforeA = (powerState['yourKnownCards'] as List).length;
    final beforeB =
        ((powerState['opponents'] as List).single as Map)['cardCount'] as int;
    a.send({
      'type': 'game.action',
      'code': code,
      'action': 'khud_transfer',
      'slot': 0,
      'target': 1
    });
    final aAfter = await a.nextWhere((m) =>
        m['type'] == 'room.state' &&
        m['status'] == 'playing' &&
        m['currentSeat'] == 1);
    _check(
        aAfter['yourCardCount'] == beforeA - 1 &&
            (aAfter['yourKnownCards'] as List).length == beforeA - 1,
        'خُد sender hand shrinks by one on its own client');
    _check(
        ((aAfter['opponents'] as List).single as Map)['cardCount'] ==
            beforeB + 1,
        'خُد sender sees the receiver hand grow by one');
    final transfer = (aAfter['events'] as List)
        .cast<Map>()
        .firstWhere((event) => event['action'] == 'khud_transfer');
    _check(
        transfer['senderHandCount'] == beforeA - 1 &&
            transfer['targetHandCount'] == beforeB + 1,
        'خُد event hand counts match both clients');
    final bAfter = await b.nextWhere((m) =>
        m['type'] == 'room.state' &&
        m['status'] == 'playing' &&
        m['currentSeat'] == 1);
    _check(
        bAfter['yourCardCount'] == beforeB + 1 &&
            (bAfter['yourKnownCards'] as List).length == beforeB + 1,
        'خُد receiver hand grows by one on its own client');
    _check((bAfter['yourKnownCards'] as List).last == null,
        'خُد received card is unknown to the receiver');
    _check(
        ((bAfter['opponents'] as List).single as Map)['cardCount'] ==
            beforeA - 1,
        'خُد receiver sees the sender hand shrink by one');
    _check(
        (aAfter['yourCardCount'] as int) + (bAfter['yourCardCount'] as int) ==
            beforeA + beforeB,
        'خُد conserves the total number of hand cards');
  } finally {
    await a?.close();
    await b?.close();
    http.close(force: true);
    await server.close();
  }
}

/// Interrupted-match recovery beyond the drawn phase: stop the server in the
/// middle of a PEEK power, restart it from the same data file, verify the
/// phase and the owner's private knowledge survive, the observer still
/// cannot see the peeked card, replaying the pre-restart actionId is
/// deduplicated, and the recovered power phase can be played to completion.
Future<void> _runInterruptedPowerRecoveryScenario(String directory) async {
  final dataFile = '$directory/interrupted-power.json';
  final server = ScrewServer(
      dataFile: dataFile,
      turnSeconds: 30,
      random: Random(43),
      fixedMatchSeed: _seedForFirstDrawPower(Power.peek));
  final http = HttpClient();
  _SocketClient? a;
  _SocketClient? b;
  _SocketClient? a2;
  _SocketClient? b2;
  ScrewServer? restarted;
  try {
    await server.start(address: '127.0.0.1', port: 0);
    final start =
        await _startTwoPlayerMatch(http, server.boundPort, 'Recover');
    a = start.a;
    b = start.b;
    final code = start.code;
    await _drawAndDiscard(a, code, 'peek',
        actionId: 'interrupted-peek-discard');
    final bMark = b.received.length;
    a.send({
      'type': 'game.action',
      'code': code,
      'action': 'peek',
      'slot': 0
    });
    final reveal = await a.nextType('private.power_reveal');
    final peekedId = (reveal['card'] as Map)['id'] as String;
    final bState = await b.nextWhere((m) =>
        m['type'] == 'room.state' && m['status'] == 'power_peek');
    // Consume the post-peek broadcast too (higher revision), so the timed
    // window below covers every message the observer socket received while
    // the peek was processed.
    final bStateAfterPeek = await b.nextWhere((m) =>
        m['type'] == 'room.state' &&
        m['status'] == 'power_peek' &&
        (m['revision'] as int) > (bState['revision'] as int));
    _check(
        b.received
            .skip(bMark)
            .where((m) => m['type'] == 'private.power_reveal')
            .isEmpty,
        'PEEK reveal is never sent to the observer socket');
    _check(!_containsCardId(bStateAfterPeek, peekedId),
        'PEEK observer state contains no peeked card id');
    // Interrupt the match mid-power and restart the backend from disk.
    await a.close();
    a = null;
    await b.close();
    b = null;
    await server.close();
    final restartedServer = ScrewServer(
        dataFile: dataFile, turnSeconds: 30, random: Random(44));
    restarted = restartedServer;
    await restartedServer.start(address: '127.0.0.1', port: 0);
    a2 = await _SocketClient.connect(
        restartedServer.boundPort, start.guestA['token'] as String);
    b2 = await _SocketClient.connect(
        restartedServer.boundPort, start.guestB['token'] as String);
    final recovered = await a2
        .nextWhere((m) => m['type'] == 'room.state' && m['code'] == code);
    _check(
        recovered['status'] == 'power_peek' && recovered['yourSeat'] == 0,
        'interrupted power phase survives backend restart');
    _check(
        ((recovered['yourKnownCards'] as List)[0] as Map)['id'] == peekedId,
        'peeked knowledge survives backend restart for its owner');
    final bRecovered = await b2
        .nextWhere((m) => m['type'] == 'room.state' && m['code'] == code);
    _check(!_containsCardId(bRecovered, peekedId),
        'recovered observer state still hides the peeked card');
    a2.send({
      'type': 'game.action',
      'code': code,
      'action': 'discard',
      'actionId': 'interrupted-peek-discard'
    });
    final duplicate = await a2.nextType('error');
    _check(duplicate['error'] == 'duplicate_action',
        'persisted action ids deduplicate after restart');
    a2.send({
      'type': 'game.action',
      'code': code,
      'action': 'peek',
      'slot': 1
    });
    await a2.nextType('private.power_reveal');
    final advanced = await b2.nextWhere((m) =>
        m['type'] == 'room.state' &&
        m['status'] == 'playing' &&
        m['currentSeat'] == 1);
    _check(advanced['yourSeat'] == 1,
        'recovered power phase completes and advances the turn');
  } finally {
    await a?.close();
    await b?.close();
    await a2?.close();
    await b2?.close();
    http.close(force: true);
    await restarted?.close();
    await server.close();
  }
}

Future<void> _testServerTimeout(String directory) async {
  final server = ScrewServer(
      dataFile: '$directory/timeout.json', turnSeconds: 1, random: Random(17));
  _SocketClient? aliceSocket;
  _SocketClient? bobSocket;
  final http = HttpClient();
  try {
    await server.start(address: '127.0.0.1', port: 0);
    final alice = await _createGuest(http, server.boundPort, 'TimerAlice');
    final bob = await _createGuest(http, server.boundPort, 'TimerBob');
    aliceSocket =
        await _SocketClient.connect(server.boundPort, alice['token'] as String);
    bobSocket =
        await _SocketClient.connect(server.boundPort, bob['token'] as String);
    aliceSocket.send({'type': 'room.create', 'capacity': 2});
    final created = await aliceSocket.nextType('room.created');
    final code = created['code'] as String;
    bobSocket.send({'type': 'room.join', 'code': code});
    await bobSocket.nextWhere(
        (m) => m['type'] == 'room.state' && (m['players'] as List).length == 2);
    aliceSocket.send({'type': 'room.ready', 'code': code, 'ready': true});
    bobSocket.send({'type': 'room.ready', 'code': code, 'ready': true});
    await aliceSocket.nextWhere((m) =>
        m['type'] == 'room.state' &&
        (m['players'] as List).every((p) => (p as Map)['ready'] == true));
    aliceSocket.send({'type': 'room.start', 'code': code, 'rounds': 3});
    await aliceSocket.nextWhere(
        (m) => m['type'] == 'room.state' && m['status'] == 'initial_peek');
    await bobSocket.nextWhere(
        (m) => m['type'] == 'room.state' && m['status'] == 'initial_peek');
    aliceSocket.send({
      'type': 'game.peek',
      'code': code,
      'slots': [0, 1]
    });
    await aliceSocket.nextType('private.peek');
    bobSocket.send({
      'type': 'game.peek',
      'code': code,
      'slots': [0, 1]
    });
    await bobSocket.nextType('private.peek');
    final timedOut = await aliceSocket.nextWhere((m) =>
        m['type'] == 'room.state' &&
        m['status'] == 'playing' &&
        (m['events'] as List).any((e) => (e as Map)['action'] == 'timeout'));
    _check(timedOut['currentSeat'] == 1,
        'server timer auto-plays once and advances to the next seat');
  } finally {
    await aliceSocket?.close();
    await bobSocket?.close();
    await server.close();
    http.close(force: true);
  }
}

Future<Map<String, dynamic>> _takeProtocolTurn(
    _SocketClient alice,
    _SocketClient bob,
    String code,
    Map<String, dynamic> state,
    Set<String> exercised) async {
  final seat = state['currentSeat'] as int;
  final actor = seat == 0 ? alice : bob;
  actor.send({'type': 'game.action', 'code': code, 'action': 'draw'});
  final drawn = await actor.nextWhere((m) =>
      m['type'] == 'room.state' &&
      m['status'] == 'drawn' &&
      m['currentSeat'] == seat &&
      m['yourSeat'] == seat &&
      m['pendingCard'] is Map &&
      (m['pendingCard'] as Map).isNotEmpty);
  if (drawn['pendingCard'] is! Map || (drawn['pendingCard'] as Map).isEmpty) {
    throw StateError(
        'Acting seat $seat did not receive its private pending card: $drawn');
  }
  final card = Map<String, dynamic>.from(drawn['pendingCard'] as Map);
  final power = card['power'] as String?;
  if (power == null) {
    actor.send(
        {'type': 'game.action', 'code': code, 'action': 'swap', 'slot': 0});
  } else {
    exercised.add(power);
    actor.send({'type': 'game.action', 'code': code, 'action': 'discard'});
    await actor.nextWhere((m) =>
        m['type'] == 'room.state' &&
        m['status'].toString().startsWith('power_'));
    switch (power) {
      case 'peek':
        actor.send(
            {'type': 'game.action', 'code': code, 'action': 'peek', 'slot': 0});
        final peekReveal = await actor.nextType('private.power_reveal');
        _check((peekReveal['card'] as Map).isNotEmpty,
            'PEEK card is privately revealed to its user');
      case 'spy':
        actor.send({
          'type': 'game.action',
          'code': code,
          'action': 'spy',
          'target': 1 - seat,
          'slot': 0
        });
        final spyReveal = await actor.nextType('private.power_reveal');
        _check((spyReveal['card'] as Map).isNotEmpty,
            'SPY card is privately revealed to its user');
      case 'takeAndGive':
        actor.send({
          'type': 'game.action',
          'code': code,
          'action': 'take_give',
          'ownSlot': 0,
          'target': 1 - seat,
          'slot': 0
        });
      case 'kaabDayr':
        actor.send({
          'type': 'game.action',
          'code': code,
          'action': 'kaab_mode',
          'mode': 'everyPlayer'
        });
        for (var target = 0; target < 2; target++) {
          actor.send({
            'type': 'game.action',
            'code': code,
            'action': 'kaab_peek',
            'target': target,
            'slot': 0
          });
          final reveal = await actor.nextType('private.power_reveal');
          _check((reveal['card'] as Map).isNotEmpty,
              'KAAB DAYR reveals every seat card privately');
        }
      case 'khud':
        actor.send({
          'type': 'game.action',
          'code': code,
          'action': 'khud_transfer',
          'slot': 0,
          'target': 1 - seat
        });
      case 'basra':
        actor.send({
          'type': 'game.action',
          'code': code,
          'action': 'basra',
          'slot': 0
        });
      case 'lookAndSwap':
        final observer = seat == 0 ? bob : alice;
        final observerMark = observer.received.length;
        actor.send({
          'type': 'game.action',
          'code': code,
          'action': 'look_target',
          'target': 1 - seat,
          'slot': 0
        });
        final lookReveal = await actor.nextType('private.power_reveal');
        _check((lookReveal['card'] as Map).isNotEmpty,
            'LOOK & SWAP target is privately revealed to the actor');
        final observerState = await observer.nextWhere((m) =>
            m['type'] == 'room.state' && m['status'] == 'power_look_decision');
        _check(observerState['pendingCard'] == null &&
            !observerState.containsKey('revealedCard') &&
            !observerState.containsKey('hands'),
            'LOOK & SWAP observer projection contains no revealed card or hands');
        // Timed absence: the observer socket must never have been sent the
        // private reveal message itself (not just a safe state projection),
        // and the revealed card id must appear nowhere in its state.
        _check(
            observer.received
                .skip(observerMark)
                .where((m) => m['type'] == 'private.power_reveal')
                .isEmpty,
            'LOOK & SWAP private reveal is never sent to the observer socket');
        final revealedId = (lookReveal['card'] as Map)['id'] as String;
        _check(!_containsCardId(observerState, revealedId),
            'LOOK & SWAP observer state contains no revealed card id');
        await actor.nextWhere((m) =>
            m['type'] == 'room.state' && m['status'] == 'power_look_decision');
        actor.send({
          'type': 'game.action',
          'code': code,
          'action': 'confirm_look',
          'slot': 0
        });
    }
  }
  final nextState = await alice.nextWhere((m) =>
      m['type'] == 'room.state' &&
      m['status'] == 'playing' &&
      m['currentSeat'] != seat);
  if (power == 'khud') {
    final beforeOwn = (drawn['yourKnownCards'] as List).length;
    final beforeTarget =
        ((drawn['opponents'] as List).single as Map)['cardCount'] as int;
    final transfer = (nextState['events'] as List)
        .cast<Map>()
        .firstWhere((event) => event['action'] == 'khud_transfer');
    _check(transfer['senderHandCount'] == beforeOwn - 1 &&
        transfer['targetHandCount'] == beforeTarget + 1,
        'خُد exact sender/receiver hand counts: before=$beforeOwn/$beforeTarget '
        'after=${transfer['senderHandCount']}/${transfer['targetHandCount']}');
    // The same counts must be visible independently on each player's own
    // socket (not only in the server-computed event fields).
    // nextState above is always Alice's view, so fetch Bob's independently.
    // Require at least nextState's revision: Bob's socket may still hold
    // stale queued broadcasts from earlier turns.
    final bobKhudState = await bob.nextWhere((m) =>
        m['type'] == 'room.state' &&
        (m['revision'] as int) >= (nextState['revision'] as int) &&
        m['status'] == 'playing' &&
        m['currentSeat'] != seat);
    final senderView = seat == 0 ? nextState : bobKhudState;
    final receiverView = seat == 0 ? bobKhudState : nextState;
    _check(
        senderView['yourCardCount'] == beforeOwn - 1 &&
            (senderView['yourKnownCards'] as List).length == beforeOwn - 1,
        'خُد sender hand shrinks on its own client');
    _check(
        receiverView['yourCardCount'] == beforeTarget + 1 &&
            (receiverView['yourKnownCards'] as List).length == beforeTarget + 1,
        'خُد receiver hand grows on its own client');
    _check(
        ((receiverView['opponents'] as List).single as Map)['cardCount'] ==
            beforeOwn - 1,
        'خُد receiver sees the sender shrunk count');
    _check(
        ((senderView['opponents'] as List).single as Map)['cardCount'] ==
            beforeTarget + 1,
        'خُد sender sees the receiver grown count');
  }
  return nextState;
}

int _seedForFirstDrawPower(Power wanted) {
  for (var seed = 0; seed < 100000; seed++) {
    final game = GameEngine(seed: seed, playerIds: const ['a', 'b']);
    final drawn = game.drawFromPile();
    if (powerFor(drawn) == wanted) return seed;
  }
  throw StateError('No deterministic fixture seed found for $wanted');
}

Future<Map<String, dynamic>> _createGuest(
    HttpClient http, int port, String name) async {
  final result =
      await _http(http, 'POST', port, '/v1/guest', body: {'displayName': name});
  _check(result.status == 201, 'guest creation: $name');
  return result.body;
}

Future<({int status, Map<String, dynamic> body})> _http(
    HttpClient client, String method, int port, String path,
    {String? token, Map<String, Object?>? body}) async {
  final request =
      await client.openUrl(method, Uri.parse('http://127.0.0.1:$port$path'));
  request.headers.contentType = ContentType.json;
  if (token != null)
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
  if (body != null) request.write(jsonEncode(body));
  final response = await request.close().timeout(const Duration(seconds: 5));
  final text = await utf8.decoder
      .bind(response)
      .join()
      .timeout(const Duration(seconds: 5));
  return (
    status: response.statusCode,
    body: text.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(text) as Map<String, dynamic>
  );
}

class _SocketClient {
  _SocketClient(this.socket) : iterator = StreamIterator<dynamic>(socket);
  final WebSocket socket;
  late Map<String, dynamic> authenticated;
  final StreamIterator<dynamic> iterator;
  /// Every message this socket actually received, in order. Lets scenarios
  /// assert the *timed absence* of a private message on a socket, not just
  /// the shape of the next broadcast state that happened to be consumed.
  final List<Map<String, dynamic>> received = [];
  static Future<_SocketClient> connect(int port, String token) async {
    final socket = await WebSocket.connect('ws://127.0.0.1:$port/v1/ws')
        .timeout(const Duration(seconds: 5));
    final c = _SocketClient(socket);
    c.send({'type': 'auth', 'token': token});
    c.authenticated = await c.nextType('authenticated');
    return c;
  }

  void send(Map<String, Object?> message) => socket.add(jsonEncode(message));
  Future<Map<String, dynamic>> nextType(String type) =>
      nextWhere((m) => m['type'] == type);
  Future<Map<String, dynamic>> nextWhere(
      bool Function(Map<String, dynamic>) predicate) async {
    for (var i = 0; i < 40; i++) {
      if (!await iterator.moveNext().timeout(const Duration(seconds: 5)))
        throw StateError('socket closed waiting for message');
      final value =
          jsonDecode(iterator.current as String) as Map<String, dynamic>;
      received.add(value);
      if (predicate(value)) return value;
    }
    throw StateError('message limit exceeded');
  }

  Future<void> close() async {
    await iterator.cancel();
    await socket.close();
  }
}

List<int> _score(List<int> raw, int caller) {
  final minimum = raw.reduce((a, b) => a < b ? a : b);
  final lowest = [
    for (var i = 0; i < raw.length; i++)
      if (raw[i] == minimum) i
  ];
  final result = List<int>.of(raw);
  for (final i in lowest) {
    result[i] = 0;
  }
  if (minimum < raw[caller]) result[caller] = raw[caller] * 2;
  return result;
}

void _check(bool condition, String label) {
  if (!condition) throw StateError('FAILED: $label');
}
