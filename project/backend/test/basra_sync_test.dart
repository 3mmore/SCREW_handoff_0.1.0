// Standalone independent-client test runner; invoked by server_integration_test.dart.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import '../lib/screw_server.dart';

Future<void> verifyBasraSync(Directory parent) async {
  final server = ScrewServer(
      dataFile: '${parent.path}/basra-sync.json',
      turnSeconds: 30,
      random: Random(78));
  final http = HttpClient();
  _Client? a, b;
  try {
    await server.start(address: '127.0.0.1', port: 0);
    final pa = await _guest(http, server.boundPort, 'BasraA');
    final pb = await _guest(http, server.boundPort, 'BasraB');
    a = await _Client.connect(server.boundPort, pa['token'] as String);
    b = await _Client.connect(server.boundPort, pb['token'] as String);
    a.send({'type': 'room.create', 'capacity': 2});
    final created = await a.next('room.created');
    final code = created['code'];
    b.send({'type': 'room.join', 'code': code});
    await a.nextWhere(
        (m) => m['type'] == 'room.state' && (m['players'] as List).length == 2);
    a.send({'type': 'room.ready', 'code': code, 'ready': true});
    b.send({'type': 'room.ready', 'code': code, 'ready': true});
    await a.nextWhere((m) =>
        m['type'] == 'room.state' &&
        (m['players'] as List).every((p) => (p as Map)['ready'] == true));
    a.send({'type': 'room.start', 'code': code, 'rounds': 1});
    for (final c in [a, b]) {
      await c.nextWhere(
          (m) => m['type'] == 'room.state' && m['status'] == 'initial_peek');
      c.send({
        'type': 'game.peek',
        'code': code,
        'slots': [0, 1]
      });
      await c.next('private.peek');
    }
    final turn = await a.nextWhere((m) =>
        m['type'] == 'room.state' &&
        m['status'] == 'playing' &&
        m['currentSeat'] == 0);
    final revisionBefore = turn['revision'] as int;
    final action = {
      'type': 'game.action',
      'code': code,
      'action': 'basra',
      'slot': 0,
      'actionId': 'basra-sync-once'
    };
    a.send(action);
    final afterA = await a.nextWhere((m) =>
        m['type'] == 'room.state' &&
        m['revision'] > revisionBefore &&
        m['events'] is List &&
        (m['events'] as List).any((e) =>
            (e as Map)['action'] == 'basra_success' ||
            e['action'] == 'basra_miss'));
    final afterB = await b.nextWhere((m) =>
        m['type'] == 'room.state' &&
        m['revision'] >= afterA['revision'] &&
        m['status'] == 'playing');
    final newCount = (afterA['yourCardCount'] as int);
    if (newCount != 3 && newCount != 5)
      throw StateError(
          'Basra result should produce three or five cards; got $newCount');
    if ((afterB['opponents'] as List).single['cardCount'] != newCount)
      throw StateError(
          'Second independent client did not see authoritative hand count $newCount');
    if ((afterA['yourKnownCards'] as List).length != newCount)
      throw StateError('Owner knowledge array did not resize to hand count');
    // Replay the same client action identifier: server must reject without a second mutation.
    a.send(action);
    await a.nextWhere(
        (m) => m['type'] == 'error' && m['error'] == 'duplicate_action');
    final reconnect =
        await _Client.connect(server.boundPort, pa['token'] as String);
    await reconnect.nextWhere(
        (m) => m['type'] == 'room.state' && m['yourCardCount'] == newCount);
    await reconnect.close();
  } finally {
    await a?.close();
    await b?.close();
    http.close(force: true);
    await server.close();
  }
}

Future<Map<String, dynamic>> _guest(HttpClient h, int port, String name) async {
  final r = await h.postUrl(Uri.parse('http://127.0.0.1:$port/v1/guest'));
  r.headers.contentType = ContentType.json;
  r.write('{"displayName":"$name"}');
  final x = await r.close();
  final s = await x.transform(systemEncoding.decoder).join();
  return Map<String, dynamic>.from((jsonDecode(s) as Map));
}

class _Client {
  _Client(this.ws) {
    ws.listen((x) {
      final m = Map<String, dynamic>.from(jsonDecode(x as String));
      messages.add(m);
    });
  }
  final WebSocket ws;
  final List<Map<String, dynamic>> messages = [];
  static Future<_Client> connect(int port, String token) async {
    final ws = await WebSocket.connect('ws://127.0.0.1:$port/v1/ws');
    final c = _Client(ws);
    c.send({'type': 'auth', 'token': token});
    return c;
  }

  void send(Map<String, Object?> m) => ws.add(jsonEncode(m));
  Future<Map<String, dynamic>> next(String type) =>
      nextWhere((m) => m['type'] == type);
  Future<Map<String, dynamic>> nextWhere(
      bool Function(Map<String, dynamic>) p) async {
    final limit = DateTime.now().add(const Duration(seconds: 8));
    while (DateTime.now().isBefore(limit)) {
      for (var i = 0; i < messages.length; i++) {
        if (p(messages[i])) return messages.removeAt(i);
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    throw TimeoutException(
        'No expected server message; queued=${messages.map((m) => '${m['type']}:${m['status']}:${m['error']}:${m['events']}').join(' | ')}');
  }

  Future<void> close() => ws.close();
}
