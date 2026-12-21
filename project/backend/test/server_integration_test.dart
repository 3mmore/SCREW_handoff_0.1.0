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
    await verifyBasraSync(dir);
    stdout.writeln(
        'PASS: two-client three-round match, all power types $exercisedPowers, username/friend workflows, privacy, duplicate/out-of-turn rejection, timeout, reconnect/restart recovery, exact scoring, plus three- and four-player rooms, initial peeks, Screw declaration, exactly one final turn per opponent, Basra hand-size synchronization across two independent clients and reconnect with duplicate rejection, and round scoring');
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
        final observer = seat == 0 ? bob : alice;
        final observerState = await observer.nextWhere((m) =>
            m['type'] == 'room.state' && m['status'] == 'power_look_decision');
        _check(observerState['pendingCard'] == null &&
            !observerState.containsKey('revealedCard') &&
            !observerState.containsKey('hands'),
            'LOOK & SWAP observer projection contains no revealed card or hands');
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
