import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:screw/config/deck.dart';
import 'package:screw/config/powers.dart';
import 'package:screw/config/rules.dart';
import 'package:screw/engine/game_engine.dart' show GameEngine, KaabDayrMode;
import 'package:screw/engine/match_engine.dart';

/// Authoritative HTTP/WebSocket service. GameEngine/MatchEngine own rules and scores.
class ScrewServer {
  ScrewServer(
      {required this.dataFile,
      this.turnSeconds = 40,
      this.allowedOrigins = const {'*'},
      this.fixedMatchSeed,
      Random? random})
      : _random = random ?? Random.secure();
  final String dataFile;
  final int turnSeconds;
  /// Optional deterministic match seed for repeatable integration fixtures.
  final int? fixedMatchSeed;

  /// Exact allowed browser origins. Use explicit HTTPS origins in production;
  /// wildcard is convenient only for local development.
  final Set<String> allowedOrigins;
  final Random _random;
  final Map<String, _Player> _players = {};
  final Map<String, _Room> _rooms = {};
  final Map<String, WebSocket> _sockets = {};
  HttpServer? _http;
  int get boundPort => _http!.port;

  // One serialized mutation queue prevents two independently connected sockets
  // from racing room/turn validation and applying the same turn twice.
  Future<void> _commandTail = Future<void>.value();
  Future<void> _saveTail = Future<void>.value();

  Future<void> start({String address = '0.0.0.0', int port = 8765}) async {
    if (_http != null) throw StateError('Server already started');
    await _load();
    _http = await HttpServer.bind(address, port, shared: true);
    _http!.listen((r) => unawaited(_handle(r)), onError: (_) {});
  }

  Future<void> close() async {
    if (_http == null) return;
    for (final r in _rooms.values) {
      r.timer?.cancel();
      r.revealTimer?.cancel();
      r.connected.clear();
    }
    await _save();
    final sockets = _sockets.values.toSet().toList();
    _sockets.clear();
    for (final s in sockets) {
      try {
        await s.close(WebSocketStatus.goingAway, 'server shutdown');
      } on Object {/* already closed */}
    }
    await _http?.close(force: true);
    _http = null;
  }

  Future<void> _handle(HttpRequest req) async {
    try {
      final origin = req.headers.value('origin');
      final originAllowed = origin == null ||
          allowedOrigins.contains('*') ||
          allowedOrigins.contains(origin);
      if (!originAllowed)
        return _reply(req, 403, {'error': 'origin_not_allowed'});
      if (origin != null) {
        req.response.headers
          ..set('access-control-allow-origin',
              allowedOrigins.contains('*') ? '*' : origin)
          ..set('vary', 'Origin');
      }
      req.response.headers
        ..set('access-control-allow-headers', 'authorization, content-type')
        ..set('access-control-allow-methods',
            'GET, POST, PATCH, DELETE, OPTIONS');
      if (req.method == 'OPTIONS') return _reply(req, 204, {});
      if (req.uri.path == '/health' && req.method == 'GET')
        return _reply(req, 200, {'ok': true, 'service': 'screw-authoritative'});
      if (req.uri.path == '/v1/ws' &&
          WebSocketTransformer.isUpgradeRequest(req)) {
        _acceptSocket(await WebSocketTransformer.upgrade(req));
        return;
      }
      if (req.uri.path == '/v1/guest' && req.method == 'POST')
        return await _guest(req);
      final me = _auth(req);
      if (me == null) return _reply(req, 401, {'error': 'unauthorized'});
      if (req.uri.path == '/v1/me' && req.method == 'GET')
        return _reply(req, 200, me.public(online: _sockets.containsKey(me.id)));
      if (req.uri.path == '/v1/me' && req.method == 'PATCH') {
        final b = await _body(req);
        final name = b['displayName'];
        if (name is! String ||
            !_validName(name) ||
            _players.values.any((p) =>
                p.id != me.id && p.name.toLowerCase() == name.toLowerCase()))
          return _reply(req, 409, {'error': 'invalid_or_taken_name'});
        me.name = name.trim();
        await _save();
        return _reply(req, 200, me.public(online: true));
      }
      if (req.uri.path == '/v1/players/search' && req.method == 'GET') {
        final query = (req.uri.queryParameters['q'] ?? '').trim();
        final normalized = query.startsWith('@') ? query.substring(1) : query;
        final results = normalized.isEmpty
            ? <Map<String, Object?>>[]
            : _players.values
                .where((p) =>
                    p.id != me.id &&
                    (p.username.substring(1).toLowerCase() ==
                            normalized.toLowerCase() ||
                        p.code.toUpperCase() == normalized.toUpperCase()))
                .map((p) => p.public(online: _sockets.containsKey(p.id)))
                .toList();
        return _reply(req, 200, {'results': results});
      }
      if (req.uri.path == '/v1/friends' && req.method == 'GET') {
        final incoming = <Map<String, Object?>>[];
        for (final sender in _players.values) {
          for (final f in sender.requests.values.where((f) => f.to == me.id)) {
            incoming.add(f.json(sender));
          }
        }
        return _reply(req, 200, {
          'friends': me.friends
              .map((id) => _players[id])
              .whereType<_Player>()
              .map((p) => p.public(online: _sockets.containsKey(p.id)))
              .toList(),
          'incoming': incoming
        });
      }
      if (req.uri.path == '/v1/friends/request' && req.method == 'POST') {
        final requestBody = await _body(req);
        final query = requestBody['query'] ?? requestBody['friendCode'];
        final normalized =
            query is String ? query.trim().replaceFirst(RegExp(r'^@'), '') : '';
        final target = _players.values
            .where((p) =>
                p.code.toUpperCase() == normalized.toUpperCase() ||
                p.username.substring(1).toLowerCase() ==
                    normalized.toLowerCase())
            .firstOrNull;
        if (target == null)
          return _reply(req, 404, {'error': 'friend_code_not_found'});
        if (target.id == me.id)
          return _reply(req, 400, {'error': 'cannot_add_self'});
        if (me.friends.contains(target.id))
          return _reply(req, 409, {'error': 'already_friends'});
        if (me.requests.values.any((r) => r.to == target.id) ||
            target.requests.values.any((r) => r.to == me.id))
          return _reply(req, 409, {'error': 'request_already_exists'});
        final fr =
            _Friend(_id(_random, 12), me.id, target.id, DateTime.now().toUtc());
        me.requests[fr.id] = fr;
        await _save();
        final targetSocket = _sockets[target.id];
        if (targetSocket != null) {
          _send(
              targetSocket, {'type': 'friend.request', 'request': fr.json(me)});
        }
        return _reply(req, 201, {'requestId': fr.id, 'to': target.public()});
      }
      if (req.uri.path == '/v1/friends/respond' && req.method == 'POST') {
        final b = await _body(req);
        final id = b['requestId'];
        _Friend? found;
        _Player? sender;
        for (final p in _players.values) {
          final f = p.requests[id];
          if (f != null && f.to == me.id) {
            found = f;
            sender = p;
            break;
          }
        }
        if (found == null || sender == null)
          return _reply(req, 404, {'error': 'request_not_found'});
        sender.requests.remove(found.id);
        final accept = b['accept'] == true;
        if (accept) {
          sender.friends.add(me.id);
          me.friends.add(sender.id);
        }
        await _save();
        final senderSocket = _sockets[sender.id];
        if (senderSocket != null) {
          _send(senderSocket, {'type': 'friend.updated'});
        }
        return _reply(req, 200, {
          'accepted': accept,
          'friend': sender.public(online: _sockets.containsKey(sender.id))
        });
      }
      if (req.uri.path.startsWith('/v1/friends/') && req.method == 'DELETE') {
        final id = req.uri.pathSegments.last;
        final other = _players[id];
        if (other == null)
          return _reply(req, 404, {'error': 'player_not_found'});
        me.friends.remove(id);
        other.friends.remove(me.id);
        await _save();
        return _reply(req, 200, {'removed': true});
      }
      return _reply(req, 404, {'error': 'not_found'});
    } on FormatException {
      _reply(req, 400, {'error': 'invalid_json'});
    } on Object {
      try {
        _reply(req, 500, {'error': 'internal_error'});
      } on Object {
        stderr.writeln('request failed after response closed');
      }
    }
  }

  Future<void> _guest(HttpRequest req) async {
    final b = await _body(req);
    final requested = b['displayName'];
    final name = requested is String && _validName(requested)
        ? requested.trim()
        : 'ScrewPlayer${_random.nextInt(9000) + 1000}';
    if (_players.values.any((p) => p.name.toLowerCase() == name.toLowerCase()))
      return _reply(req, 409, {'error': 'display_name_taken'});
    final id = _id(_random, 18), token = _id(_random, 32), code = _newCode();
    final p = _Player(
        id: id,
        username: '@Player$code',
        name: name,
        code: code,
        tokenHash: sha256.convert(utf8.encode(token)).toString());
    _players[id] = p;
    await _save();
    _reply(req, 201, {...p.public(), 'token': token});
  }

  _Player? _auth(HttpRequest req) {
    final header = req.headers.value(HttpHeaders.authorizationHeader);
    if (header == null || !header.startsWith('Bearer ')) return null;
    final hash = sha256.convert(utf8.encode(header.substring(7))).toString();
    return _players.values.where((p) => p.tokenHash == hash).firstOrNull;
  }

  void _acceptSocket(WebSocket socket) {
    String? player;
    Future<void> queue = Future<void>.value();
    late StreamSubscription<dynamic> sub;
    Future<void> process(dynamic raw) async {
      try {
        final value = jsonDecode(raw as String);
        if (value is! Map<String, dynamic>) throw const FormatException();
        if (player == null) {
          if (value['type'] != 'auth' || value['token'] is! String) {
            _send(socket, {'type': 'error', 'error': 'auth_required'});
            await socket.close(
                WebSocketStatus.policyViolation, 'auth required');
            return;
          }
          final hash =
              sha256.convert(utf8.encode(value['token'] as String)).toString();
          player =
              _players.values.where((p) => p.tokenHash == hash).firstOrNull?.id;
          if (player == null) {
            _send(socket, {'type': 'error', 'error': 'unauthorized'});
            await socket.close(WebSocketStatus.policyViolation, 'unauthorized');
            return;
          }
          final old = _sockets[player];
          if (old != null && !identical(old, socket)) {
            try {
              await old.close(WebSocketStatus.goingAway, 'reconnected');
            } on Object {/* stale socket */}
          }
          _sockets[player!] = socket;
          _send(socket, {
            'type': 'authenticated',
            'player': _players[player]!.public(online: true)
          });
          for (final room
              in _rooms.values.where((r) => r.seats.contains(player))) {
            room.connected.add(player!);
            if (room.host == null || !room.connected.contains(room.host))
              room.host = player;
            _broadcast(room);
          }
        } else {
          await _command(player!, socket, value);
        }
      } on Object {
        _send(socket, {'type': 'error', 'error': 'invalid_message'});
      }
    }

    sub = socket.listen((raw) {
      queue = queue.then((_) => process(raw)).catchError((Object _) {
        _send(socket, {'type': 'error', 'error': 'command_failed'});
      });
    }, onDone: () {
      unawaited(queue.then((_) {
        final id = player;
        if (id != null && identical(_sockets[id], socket)) {
          _sockets.remove(id);
          for (final room in _rooms.values.where((r) => r.seats.contains(id))) {
            room.connected.remove(id);
            if (room.host == id)
              room.host = room.seats.firstWhere(
                  (seat) => room.connected.contains(seat),
                  orElse: () => id);
            _broadcast(room);
          }
        }
        unawaited(sub.cancel());
      }));
    }, onError: (_) {
      if (player != null && identical(_sockets[player], socket))
        _sockets.remove(player);
    });
  }

  Future<void> _command(
      String id, WebSocket socket, Map<String, dynamic> b) async {
    final prior = _commandTail;
    final release = Completer<void>();
    _commandTail = release.future;
    await prior;
    try {
      await _applyCommand(id, socket, b);
      await _save();
    } finally {
      release.complete();
    }
  }

  Future<void> _applyCommand(
      String id, WebSocket socket, Map<String, dynamic> b) async {
    final type = b['type'];
    if (type == 'room.create') {
      final cap = b['capacity'];
      if (cap is! int || cap < 2 || cap > 4)
        return _send(socket, {'type': 'error', 'error': 'invalid_capacity'});
      final code = _newRoom();
      final r = _Room(code, cap, id)
        ..seats.add(id)
        ..connected.add(id)
        ..ready[id] = false;
      _rooms[code] = r;
      _send(socket, {'type': 'room.created', 'code': code});
      _broadcast(r);
      return;
    }
    final code = b['code'] is String ? (b['code'] as String).toUpperCase() : '';
    final room = _rooms[code];
    if (type == 'room.join') {
      if (room == null)
        return _send(socket, {'type': 'error', 'error': 'room_not_found'});
      if (room.status != 'lobby' || room.seats.length >= room.capacity)
        return _send(
            socket, {'type': 'error', 'error': 'room_full_or_started'});
      if (!room.seats.contains(id)) room.seats.add(id);
      room.connected.add(id);
      room.ready[id] = false;
      _broadcast(room);
      return;
    }
    if (room == null || !room.seats.contains(id))
      return _send(socket, {'type': 'error', 'error': 'not_in_room'});
    switch (type) {
      case 'room.ready':
        if (room.status != 'lobby')
          return _send(
              socket, {'type': 'error', 'error': 'match_already_started'});
        room.ready[id] = b['ready'] == true;
        _broadcast(room);
      case 'room.invite':
        final target = b['playerId'];
        if (target is! String ||
            !_players[id]!.friends.contains(target) ||
            !_sockets.containsKey(target))
          return _send(socket, {'type': 'error', 'error': 'friend_not_online'});
        _send(_sockets[target]!, {
          'type': 'room.invite',
          'code': room.code,
          'from': _players[id]!.public()
        });
      case 'room.start':
        if (room.host != id)
          return _send(socket, {'type': 'error', 'error': 'host_only'});
        if (room.seats.length < 2 ||
            !room.seats.every((seat) => room.ready[seat] == true))
          return _send(socket, {'type': 'error', 'error': 'players_not_ready'});
        final rounds = b['rounds'] is int && roundChoices.contains(b['rounds'])
            ? b['rounds'] as int
            : defaultRounds;
        room.match = MatchEngine(
            seed: fixedMatchSeed ?? _random.nextInt(1 << 31),
            playerIds: List.of(room.seats),
            rounds: rounds);
        room.status = 'initial_peek';
        room.knowledge = {
          for (final seat in room.seats) seat: List<GameCard?>.filled(4, null)
        };
        room.peeked.clear();
        room.kaabSeen.clear();
        room.kaabMode = null;
        room.lookTarget = null;
        room.activePower = null;
        room.events.clear();
        _broadcast(room);
      case 'game.peek':
        if (room.status != 'initial_peek' || room.peeked.contains(id))
          return _send(socket, {'type': 'error', 'error': 'invalid_peek'});
        final slots = b['slots'] is List
            ? (b['slots'] as List).whereType<int>().toList()
            : <int>[];
        if (slots.length != 2 ||
            slots.toSet().length != 2 ||
            slots.any((i) => i < 0 || i > 3))
          return _send(
              socket, {'type': 'error', 'error': 'select_two_distinct_slots'});
        final hand = room.match!.game.hands[room.seats.indexOf(id)];
        room.knowledge[id]![slots[0]] = hand[slots[0]];
        room.knowledge[id]![slots[1]] = hand[slots[1]];
        room.peeked.add(id);
        _send(socket, {
          'type': 'private.peek',
          'cards': [
            for (final i in slots) {'slot': i, 'card': _card(hand[i])}
          ],
          'durationMs': 3000
        });
        if (room.peeked.length == room.seats.length) {
          room.status = 'playing';
          _startTimer(room);
        }
        _broadcast(room);
      case 'game.action':
        final actionId = b['actionId'];
        if (actionId is String && actionId.isNotEmpty) {
          if (!room.seenActionIds.add('$id:$actionId')) {
            _send(socket, {'type': 'error', 'error': 'duplicate_action'});
            return;
          }
          while (room.seenActionIds.length > 2048) {
            room.seenActionIds.remove(room.seenActionIds.first);
          }
        }
        _gameAction(room, id, socket, b);
      case 'room.continue':
        if (room.host != id)
          return _send(socket, {'type': 'error', 'error': 'host_only'});
        if (room.status == 'round_results' && room.match?.complete == false) {
          room.status = 'initial_peek';
          room.peeked.clear();
          room.kaabSeen.clear();
          room.kaabMode = null;
          room.lookTarget = null;
          room.activePower = null;
          room.knowledge = {
            for (final seat in room.seats) seat: List<GameCard?>.filled(4, null)
          };
          _broadcast(room);
        } else if (room.status == 'match_results') {
          room.status = 'lobby';
          room.match = null;
          room.ready.updateAll((_, __) => false);
          _broadcast(room);
        } else
          _send(socket, {'type': 'error', 'error': 'cannot_continue'});
      case 'room.leave':
        if (room.status == 'lobby') {
          room.seats.remove(id);
          room.ready.remove(id);
          room.connected.remove(id);
          if (room.seats.isEmpty)
            _rooms.remove(room.code);
          else {
            if (room.host == id) room.host = room.seats.first;
            _broadcast(room);
          }
        } else {
          room.connected.remove(id);
          _broadcast(room);
        }
      default:
        _send(socket, {'type': 'error', 'error': 'unknown_command'});
    }
  }

  void _gameAction(
      _Room room, String id, WebSocket socket, Map<String, dynamic> b) {
    final match = room.match;
    if (match == null || room.status == 'initial_peek')
      return _send(socket, {'type': 'error', 'error': 'match_not_ready'});
    final game = match.game;
    final actor = room.seats.indexOf(id);
    if (actor < 0 || actor != game.currentPlayer)
      return _send(socket, {'type': 'error', 'error': 'not_your_turn'});
    final action = b['action'];
    try {
      switch (room.status) {
        case 'playing':
          if (action == 'draw') {
            room.pending[id] = game.drawFromPile();
            room.fromDraw[id] = true;
            room.status = 'drawn';
            room.events.insert(0, {'seat': actor, 'action': 'draw'});
          } else if (action == 'take_discard') {
            room.pending[id] = game.takeDiscard();
            room.fromDraw[id] = false;
            room.status = 'drawn';
            room.events.insert(0, {'seat': actor, 'action': 'take_discard'});
          } else if (action == 'basra') {
            final slot = b['slot'];
            if (slot is! int || slot < 0 || slot >= game.hands[actor].length)
              return _send(socket, {'type': 'error', 'error': 'invalid_slot'});
            final success = game.attemptBasra(slot);
            final ownKnowledge = List<GameCard?>.of(room.knowledge[id]!);
            room.knowledge[id] = ownKnowledge;
            if (success) {
              ownKnowledge.removeAt(slot);
            } else {
              ownKnowledge.insert(0, null);
            }
            room.events.insert(0, {
              'seat': actor,
              'action': success ? 'basra_success' : 'basra_miss',
              'handCount': game.hands[actor].length,
              'slot': slot
            });
            _afterMove(room);
            return;
          } else if (action == 'screw') {
            game.callScrew();
            room.events.insert(0, {'seat': actor, 'action': 'screw'});
            _afterMove(room);
            return;
          } else
            return _send(
                socket, {'type': 'error', 'error': 'invalid_turn_action'});
        case 'drawn':
          if (action == 'swap') {
            final slot = b['slot'];
            if (slot is! int || slot < 0 || slot >= game.hands[actor].length)
              return _send(socket, {'type': 'error', 'error': 'invalid_slot'});
            final card = room.pending.remove(id)!;
            game.swap(slot);
            room.fromDraw.remove(id);
            room.knowledge[id]![slot] = card;
            room.events
                .insert(0, {'seat': actor, 'action': 'swap', 'slot': slot});
            _afterMove(room);
            return;
          }
          if (action == 'discard') {
            if (game.mustSwap)
              return _send(socket,
                  {'type': 'error', 'error': 'discard_card_must_be_swapped'});
            room.pending.remove(id);
            room.fromDraw.remove(id);
            final power = game.discardDrawn();
            room.events.insert(0, {'seat': actor, 'action': 'discard'});
            if (power == null) {
              _afterMove(room);
              return;
            }
            room.activePower = power;
            room.status = switch (power) {
              Power.peek => 'power_peek',
              Power.spy => 'power_spy',
              Power.khud => 'power_khud',
              Power.lookAndSwap => 'power_look_target',
              Power.takeAndGive => 'power_take_give',
              Power.kaabDayr => 'power_kaab_mode',
              Power.basra => 'power_basra',
            };
          } else
            return _send(
                socket, {'type': 'error', 'error': 'invalid_drawn_action'});
        case 'power_peek':
          if (action != 'peek' ||
              b['slot'] is! int ||
              b['slot'] < 0 ||
              b['slot'] >= game.hands[actor].length)
            return _send(socket, {'type': 'error', 'error': 'invalid_slot'});
          final card = game.peekOwn(b['slot'] as int);
          room.knowledge[id]![b['slot'] as int] = card;
          _send(socket, {
            'type': 'private.power_reveal',
            'card': _card(card),
            'target': actor,
            'slot': b['slot'],
            'durationMs': 3000
          });
          _powerRevealTimer(room);
        case 'power_spy':
          final target = b['target'], slot = b['slot'];
          if (action != 'spy' ||
              target is! int ||
              target < 0 ||
              target >= room.seats.length ||
              target == actor ||
              slot is! int ||
              slot < 0 ||
              slot >= game.hands[target].length)
            return _send(socket, {'type': 'error', 'error': 'invalid_target'});
          final card = game.spy(target, slot);
          _send(socket, {
            'type': 'private.power_reveal',
            'card': _card(card),
            'target': target,
            'slot': slot,
            'durationMs': 3000
          });
          _powerRevealTimer(room);
        case 'power_take_give':
          final ownSlot = b['ownSlot'],
              target = b['target'],
              targetSlot = b['slot'];
          if (action != 'take_give' ||
              ownSlot is! int ||
              target is! int ||
              targetSlot is! int ||
              ownSlot < 0 ||
              ownSlot >= game.hands[actor].length ||
              target < 0 ||
              target >= room.seats.length ||
              target == actor ||
              targetSlot < 0 ||
              targetSlot >= game.hands[target].length)
            return _send(socket, {'type': 'error', 'error': 'invalid_target'});
          game.takeAndGive(ownSlot, target, targetSlot);
          room.knowledge[id]![ownSlot] = null;
          room.knowledge[room.seats[target]]![targetSlot] = null;
          room.events.insert(0, {
            'seat': actor,
            'action': 'take_give',
            'slotA': ownSlot,
            'targetB': target,
            'slotB': targetSlot
          });
          _afterMove(room);
          return;
        case 'power_kaab_mode':
          final mode = b['mode'];
          if (action != 'kaab_mode' ||
              (mode != 'everyPlayer' && mode != 'ownTwo')) {
            return _send(socket, {'type': 'error', 'error': 'invalid_kaab_mode'});
          }
          room.kaabMode = mode == 'everyPlayer'
              ? KaabDayrMode.everyPlayer
              : KaabDayrMode.ownTwo;
          game.startKaabDayr(room.kaabMode!);
          room.status = 'power_kaab_dayr';
          room.kaabSeen[id] = <int>{};
          _broadcast(room);
          return;
        case 'power_kaab_dayr':
          final target = b['target'], slot = b['slot'];
          if (action != 'kaab_peek' ||
              target is! int ||
              slot is! int ||
              target < 0 ||
              target >= room.seats.length ||
              slot < 0 ||
              slot >= game.hands[target].length ||
              room.kaabMode == null ||
              (room.kaabMode == KaabDayrMode.ownTwo && target != actor))
            return _send(socket, {'type': 'error', 'error': 'invalid_target'});
          room.kaabSeen.putIfAbsent(id, () => <int>{});
          final inspectionKey = target * 100 + slot;
          if (room.kaabSeen[id]!.any((key) =>
              (room.kaabMode == KaabDayrMode.ownTwo
                  ? key == inspectionKey
                  : key ~/ 100 == target)))
            return _send(
                socket, {'type': 'error', 'error': 'card_already_inspected'});
          final observed = game.kaabDayrPeek(target, slot);
          room.kaabSeen[id]!.add(inspectionKey);
          if (target == actor) room.knowledge[id]![slot] = observed;
          _send(socket, {
            'type': 'private.power_reveal',
            'card': _card(observed),
            'target': target,
            'slot': slot,
            'durationMs': 2500
          });
          final requiredInspections =
              room.kaabMode == KaabDayrMode.ownTwo ? 2 : room.seats.length;
          if (room.kaabSeen[id]!.length == requiredInspections) {
            room.kaabSeen.remove(id);
            game.resolveKaabDayr();
            room.events.insert(0, {'seat': actor, 'action': 'kaab_dayr'});
            _afterMove(room);
          }
          return;
        case 'power_khud':
          final slot = b['slot'];
          final target = b['target'];
          if (action != 'khud_transfer' ||
              slot is! int ||
              slot < 0 ||
              slot >= game.hands[actor].length ||
              target is! int ||
              target < 0 ||
              target >= room.seats.length ||
              target == actor) {
            return _send(socket, {'type': 'error', 'error': 'invalid_target'});
          }
          final senderCountBefore = game.hands[actor].length;
          final targetCountBefore = game.hands[target].length;
          game.khudTransfer(slot, target);
          room.knowledge[id] = List<GameCard?>.of(room.knowledge[id]!)
            ..removeAt(slot);
          final receiverId = room.seats[target];
          room.knowledge[receiverId] =
              List<GameCard?>.of(room.knowledge[receiverId]!)..add(null);
          room.events.insert(0, {
            'seat': actor,
            'action': 'khud_transfer',
            'target': target,
            'fromSlot': slot,
            'toSlot': targetCountBefore,
            'senderHandCount': senderCountBefore - 1,
            'targetHandCount': targetCountBefore + 1
          });
          _afterMove(room);
          return;
        case 'power_basra':
          final slot = b['slot'];
          if (action != 'basra' ||
              slot is! int ||
              slot < 0 ||
              slot >= game.hands[actor].length)
            return _send(socket, {'type': 'error', 'error': 'invalid_slot'});
          game.resolveBasra(slot);
          room.knowledge[id] = List<GameCard?>.of(room.knowledge[id]!)
            ..removeAt(slot);
          room.events.insert(
              0, {'seat': actor, 'action': 'basra_command', 'slot': slot});
          _afterMove(room);
          return;
        case 'power_look_target':
          final target = b['target'], slot = b['slot'];
          if (action != 'look_target' ||
              target is! int ||
              target < 0 ||
              target >= room.seats.length ||
              target == actor ||
              slot is! int ||
              slot < 0 ||
              slot >= game.hands[target].length)
            return _send(socket, {'type': 'error', 'error': 'invalid_target'});
          room.lookTarget = (target, slot);
          final card = game.lookAndSwapPeek(target, slot);
          _send(socket, {
            'type': 'private.power_reveal',
            'card': _card(card),
            'durationMs': 3000,
            'target': target,
            'slot': slot,
            'decision': 'look_swap'
          });
          room.status = 'power_look_decision';
        case 'power_look_decision':
          final own = b['slot'];
          if (action != 'confirm_look' ||
              own is! int ||
              own < 0 ||
              own >= game.hands[actor].length ||
              room.lookTarget == null)
            return _send(socket, {'type': 'error', 'error': 'invalid_slot'});
          final target = room.lookTarget!;
          final seen = game.lookAndSwapPeek(target.$1, target.$2);
          game.lookAndSwap(target.$1, target.$2, own);
          room.knowledge[id]![own] = seen;
          room.knowledge[room.seats[target.$1]]![target.$2] = null;
          room.events.insert(0, {
            'seat': actor,
            'action': 'look_swap',
            'slotA': own,
            'targetB': target.$1,
            'slotB': target.$2
          });
          room.lookTarget = null;
          _afterMove(room);
          return;
        default:
          return _send(socket, {'type': 'error', 'error': 'invalid_phase'});
      }
      _broadcast(room);
    } on Object catch (error, stack) {
      stderr.writeln('game action rejected: $error\n$stack');
      _send(socket, {'type': 'error', 'error': 'action_rejected'});
    }
  }

  void _powerRevealTimer(_Room room) {
    room.revealTimer?.cancel();
    room.revealTimer = Timer(const Duration(seconds: 3), () {
      if (room.match?.game.pendingPower == null) return;
      room.match!.game.skipPower();
      room.revealTimer = null;
      _afterMove(room);
    });
  }

  void _afterMove(_Room room) {
    room.revealTimer?.cancel();
    room.revealTimer = null;
        room.kaabSeen.clear();
        room.kaabMode = null;
        room.timer?.cancel();
    room.timer = null;
    room.pending.clear();
    room.fromDraw.clear();
    final match = room.match!;
    final game = match.game;
    if (game.roundComplete) {
      room.lastHands = game.hands;
      room.lastRaw = game.rawScores;
      room.lastAwards = game.scoreRound();
      match.recordRound();
      room.lookTarget = null;
      room.activePower = null;
      room.status = match.complete ? 'match_results' : 'round_results';
      _broadcast(room);
      unawaited(_save());
      return;
    }
    room.status = 'playing';
    room.activePower = null;
    room.lookTarget = null;
    _broadcast(room);
    _startTimer(room);
    unawaited(_save());
  }

  /// Whether a forced KAAB DAYR timeout resolution cannot be completed
  /// (own-two needs two own cards; every-player needs a card from everyone).
  bool _kaabTimeoutImpossible(_Room room, GameEngine game, int actor) {
    final mode = room.kaabMode ??
        (room.seats.length > 2
            ? KaabDayrMode.everyPlayer
            : KaabDayrMode.ownTwo);
    if (mode == KaabDayrMode.ownTwo) {
      return game.hands[actor].length < 2;
    }
    return game.hands.any((hand) => hand.isEmpty);
  }

  void _startTimer(_Room room, {bool restore = false}) {
    room.timer?.cancel();
    if (room.status == 'initial_peek' ||
        room.status == 'lobby' ||
        room.status == 'round_results' ||
        room.status == 'match_results' ||
        room.match == null ||
        room.match!.game.roundComplete) return;
    final now = DateTime.now().toUtc();
    final delay = restore && room.deadline != null
        ? (room.deadline!.difference(now).isNegative
            ? Duration.zero
            : room.deadline!.difference(now))
        : Duration(seconds: turnSeconds);
    room.deadline = now.add(delay);
    room.timer = Timer(delay, () {
      if (room.match == null ||
          room.status == 'round_results' ||
          room.status == 'match_results') return;
      final game = room.match!.game;
      final actor = game.currentPlayer;
      room.revealTimer?.cancel();
      if (room.status == 'playing')
        game.autoPlayOnTimeout();
      else if (room.status == 'drawn') {
        final id = room.seats[actor];
        final card = room.pending[id];
        if (game.mustSwap) {
          game.swap(0);
          if (card != null) room.knowledge[id]![0] = card;
        } else {
          final power = game.discardDrawn();
          if (power != null) game.skipPower();
        }
      } else if (room.status.startsWith('power_')) {
        final pendingPower = game.pendingPower;
        // Forced resolutions that need a card from an empty hand (actor's own
        // hand emptied by Basra/خُد, a KAAB mode that cannot be completed, or
        // an empty TAKE & GIVE target) must skip instead of throwing inside
        // the timer callback and stalling the room.
        if (pendingPower != null &&
            game.hands[actor].isEmpty &&
            pendingPower != Power.peek &&
            pendingPower != Power.spy) {
          game.skipPower();
        } else if (pendingPower == Power.takeAndGive &&
            game.hands[(actor + 1) % room.seats.length].isEmpty) {
          game.skipPower();
        } else if (pendingPower == Power.kaabDayr &&
            _kaabTimeoutImpossible(room, game, actor)) {
          game.skipPower();
        } else if (pendingPower == Power.lookAndSwap &&
            room.lookTarget != null) {
          final target = room.lookTarget!;
          final ownSlot = List<int>.generate(game.hands[actor].length, (i) => i)
              .reduce((a, b) => game.hands[actor][a].value >=
                      game.hands[actor][b].value
                  ? a
                  : b);
          game.lookAndSwap(target.$1, target.$2, ownSlot);
          room.knowledge[room.seats[target.$1]]![target.$2] = null;
          room.knowledge[room.seats[actor]]![ownSlot] =
              game.hands[actor][ownSlot];
          room.events.insert(0, {
            'seat': actor,
            'action': 'look_swap_timeout',
            'slotA': ownSlot,
            'targetB': target.$1,
            'slotB': target.$2
          });
        } else if (pendingPower == Power.khud) {
          final ownSlot = List<int>.generate(game.hands[actor].length, (i) => i)
              .reduce((a, b) => game.hands[actor][a].value >=
                      game.hands[actor][b].value
                  ? a
                  : b);
          final target = (actor + 1) % room.seats.length;
          final targetBefore = game.hands[target].length;
          game.khudTransfer(ownSlot, target);
          room.knowledge[room.seats[actor]]!.removeAt(ownSlot);
          room.knowledge[room.seats[target]]!.add(null);
          room.events.insert(0, {
            'seat': actor,
            'action': 'khud_transfer',
            'target': target,
            'fromSlot': ownSlot,
            'toSlot': targetBefore,
            'senderHandCount': game.hands[actor].length,
            'targetHandCount': game.hands[target].length
          });
        } else if (pendingPower == Power.basra) {
          final removedAt = 0;
          game.resolveBasra(removedAt);
          room.knowledge[room.seats[actor]]!.removeAt(removedAt);
          room.events.insert(0, {'seat': actor, 'action': 'basra_command', 'slot': removedAt});
        } else if (pendingPower == Power.takeAndGive) {
          final target = (actor + 1) % room.seats.length;
          game.takeAndGive(0, target, 0);
          room.knowledge[room.seats[actor]]![0] = null;
          room.knowledge[room.seats[target]]![0] = null;
          room.events.insert(0, {'seat': actor, 'action': 'take_give', 'slotA': 0, 'targetB': target, 'slotB': 0});
        } else if (pendingPower == Power.kaabDayr) {
          var mode = room.kaabMode;
          if (mode == null) {
            mode = room.seats.length > 2
                ? KaabDayrMode.everyPlayer
                : KaabDayrMode.ownTwo;
            room.kaabMode = mode;
            game.startKaabDayr(mode);
          }
          final seen = room.kaabSeen.putIfAbsent(room.seats[actor], () => <int>{});
          if (mode == KaabDayrMode.ownTwo) {
            for (var slot = 0; seen.length < 2 && slot < game.hands[actor].length; slot++) {
              final key = actor * 100 + slot;
              if (seen.contains(key)) continue;
              final card = game.kaabDayrPeek(actor, slot);
              seen.add(key);
              room.knowledge[room.seats[actor]]![slot] = card;
            }
          } else {
            for (var target = 0; target < room.seats.length; target++) {
              if (seen.any((key) => key ~/ 100 == target)) continue;
              final card = game.kaabDayrPeek(target, 0);
              seen.add(target * 100);
              if (target == actor) room.knowledge[room.seats[actor]]![0] = card;
            }
          }
          room.kaabSeen.remove(room.seats[actor]);
          game.resolveKaabDayr();
          room.events.insert(0, {'seat': actor, 'action': 'kaab_dayr_timeout', 'mode': mode.name});
        } else if (pendingPower != null) {
          game.skipPower();
        }
      } else
        return;
      room.events.insert(0, {'seat': actor, 'action': 'timeout'});
      _afterMove(room);
    });
  }

  void _broadcast(_Room r) {
    r.revision++;
    // Events are newest-first and clients only ever receive the latest 8.
    // Bound the persisted history so a long match cannot grow the store file
    // (and every restart snapshot) without limit; eventIds already assigned
    // to kept events stay stable because ids are stamped before trimming.
    if (r.events.length > 128) r.events.removeRange(128, r.events.length);
    for (final event in r.events) {
      event.putIfAbsent('eventId', () => '${r.code}:${++r.eventSequence}');
      event['revision'] = r.revision;
    }
    for (final id in List<String>.of(r.connected)) {
      final s = _sockets[id];
      if (s != null) _send(s, _view(r, id));
    }
  }

  Map<String, Object?> _view(_Room r, String viewer) {
    final players = r.seats
        .map((id) => {
              'id': id,
              'name': _players[id]?.name ?? 'Player',
              'ready': r.ready[id] == true,
              'connected': r.connected.contains(id),
              'host': r.host == id,
              'cardCount': r.match?.game.hands[r.seats.indexOf(id)].length ?? 4
            })
        .toList();
    final m = r.match;
    if (m == null)
      return {
        'type': 'room.state',
        'revision': r.revision,
        'code': r.code,
        'status': r.status,
        'capacity': r.capacity,
        'players': players
      };
    final seat = r.seats.indexOf(viewer);
    final g = m.game;
    return {
      'type': 'room.state',
      'revision': r.revision,
      'code': r.code,
      'status': r.status,
      'capacity': r.capacity,
      'players': players,
      'round': g.roundNumber,
      'rounds': m.rounds,
      'scores': m.scores,
      'currentSeat': g.currentPlayer,
      'yourSeat': seat,
      'yourCardCount': g.hands[seat].length,
      'yourPeekComplete': r.peeked.contains(viewer),
      'kaabMode': r.kaabMode?.name,
      'deadline': r.deadline?.toIso8601String(),
      'drawCount': g.drawPile.length,
      'discardTop': g.topDiscard == null ? null : _card(g.topDiscard!),
      'yourKnownCards':
          r.knowledge[viewer]?.map((c) => c == null ? null : _card(c)).toList(),
      'opponents': [
        for (var i = 0; i < r.seats.length; i++)
          if (i != seat)
            {
              'seat': i,
              'playerId': r.seats[i],
              'cardCount': g.hands[i].length,
              'positions': List<int>.generate(g.hands[i].length, (slot) => slot)
            }
      ],
      'pendingCard': g.currentPlayer == seat && r.pending[viewer] != null
          ? _card(r.pending[viewer])
          : null,
      'canDiscardPending': r.fromDraw[viewer] == true &&
          g.currentPlayer == seat &&
          g.pendingCard != null,
      'events': r.events.take(8).toList(),
      'roundHands': r.status == 'round_results' || r.status == 'match_results'
          ? r.lastHands?.map((h) => h.map(_card).toList()).toList()
          : null,
      'rawScores': r.status == 'round_results' || r.status == 'match_results'
          ? r.lastRaw
          : null,
      'roundAwards': r.status == 'round_results' || r.status == 'match_results'
          ? r.lastAwards
          : null,
      'matchScores': m.scores,
    };
  }

  Future<void> _load() async {
    final f = File(dataFile);
    if (!await f.exists()) return;
    final root = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
    final schemaVersion = root['schemaVersion'] as int? ?? 0;
    if (schemaVersion > 1) {
      throw FormatException(
          'Unsupported SCREW storage schema version $schemaVersion');
    }
    // Version 0 (the original guest-only store) migrates implicitly: player
    // records already have the same representation and no rooms are assumed.
    for (final raw in root['players'] as List? ?? const []) {
      final p = _Player.read(raw as Map<String, dynamic>);
      _players[p.id] = p;
    }
    for (final raw in root['rooms'] as List? ?? const []) {
      final room = _Room.read(raw as Map<String, dynamic>);
      _rooms[room.code] = room;
      if (room.status == 'playing' ||
          room.status == 'drawn' ||
          room.status.startsWith('power_')) {
        _startTimer(room, restore: true);
      }
    }
  }

  Future<void> _save() {
    final prior = _saveTail;
    final release = Completer<void>();
    _saveTail = release.future;
    return () async {
      await prior;
      try {
        await _writeState();
      } finally {
        release.complete();
      }
    }();
  }

  Future<void> _writeState() async {
    final f = File(dataFile);
    await f.parent.create(recursive: true);
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(
        jsonEncode({
          'schemaVersion': 1,
          'players': _players.values.map((p) => p.write()).toList(),
          'rooms': _rooms.values.map((room) => room.write()).toList(),
        }),
        flush: true);
    await tmp.rename(f.path);
  }

  String _newCode({int length = 8}) {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    String next() =>
        List.generate(length, (_) => chars[_random.nextInt(chars.length)])
            .join();
    var code = next();
    while (_players.values.any((p) => p.code == code) ||
        _rooms.containsKey(code)) {
      code = next();
    }
    return code;
  }

  String _newRoom() => _newCode(length: 6);
  static bool _validName(String s) =>
      s.trim().length >= 3 &&
      s.trim().length <= 22 &&
      RegExp(r'^[\p{L}\p{N} _-]+$', unicode: true).hasMatch(s.trim());
  static Future<Map<String, dynamic>> _body(HttpRequest r) async =>
      (jsonDecode(await utf8.decoder.bind(r).join()) as Map)
          .cast<String, dynamic>();
  static void _reply(HttpRequest r, int status, Object value) {
    r.response.statusCode = status;
    r.response.headers.contentType = ContentType.json;
    r.response.headers.set('cache-control', 'no-store');
    r.response.write(jsonEncode(value));
    unawaited(r.response.close());
  }

  static Map<String, Object?> _card(GameCard? c) => c == null
      ? <String, Object?>{}
      : {
          'id': c.id,
          'value': c.value,
          'kind': c.kind.name,
          'color': c.cardColor.name,
          'commandName': c.commandName,
          'emblem': c.emblem.name,
          'power': powerFor(c)?.name
        };
  static void _send(WebSocket s, Object value) {
    if (s.readyState != WebSocket.open) return;
    try {
      s.add(jsonEncode(value));
    } on Object {/* peer closed between state check and write */}
  }
}

class _Player {
  _Player(
      {required this.id,
      required this.username,
      required this.name,
      required this.code,
      required this.tokenHash});
  final String id, username, code, tokenHash;
  String name;
  final Set<String> friends = {};
  final Map<String, _Friend> requests = {};
  Map<String, Object?> public({bool online = false}) => {
        'id': id,
        'username': username,
        'displayName': name,
        'friendCode': code,
        'online': online
      };
  Map<String, Object?> write() => {
        ...public(),
        'tokenHash': tokenHash,
        'friends': friends.toList(),
        'requests': requests.values.map((f) => f.write()).toList()
      };
  factory _Player.read(Map<String, dynamic> m) {
    final p = _Player(
        id: m['id'] as String,
        username: m['username'] as String? ?? '@Player${m['friendCode']}',
        name: m['displayName'] as String,
        code: m['friendCode'] as String,
        tokenHash: m['tokenHash'] as String);
    p.friends.addAll((m['friends'] as List? ?? const []).cast<String>());
    for (final f in m['requests'] as List? ?? const []) {
      final x = _Friend.read(f as Map<String, dynamic>);
      p.requests[x.id] = x;
    }
    return p;
  }
}

class _Friend {
  _Friend(this.id, this.from, this.to, this.created);
  final String id, from, to;
  final DateTime created;
  Map<String, Object?> write() =>
      {'id': id, 'from': from, 'to': to, 'created': created.toIso8601String()};
  Map<String, Object?> json(_Player sender) =>
      {...write(), 'sender': sender.public()};
  factory _Friend.read(Map<String, dynamic> m) => _Friend(
      m['id'] as String,
      m['from'] as String,
      m['to'] as String,
      DateTime.parse(m['created'] as String));
}

class _Room {
  _Room(this.code, this.capacity, this.host);

  Map<String, Object?> write() => {
        'code': code,
        'revision': revision,
        'eventSequence': eventSequence,
        'seenActionIds': seenActionIds.toList(),
        'capacity': capacity,
        'host': host,
        'status': status,
        'seats': seats,
        'ready': ready,
        'match': match?.toJson(),
        'knowledge': knowledge
            .map((id, cards) => MapEntry(id, cards.map((c) => c?.id).toList())),
        'peeked': peeked.toList(),
        'pending': pending.map((id, card) => MapEntry(id, card.id)),
        'fromDraw': fromDraw,
        'events': events,
        'kaabSeen': kaabSeen.map((id, seats) => MapEntry(id, seats.toList())),
        'kaabMode': kaabMode?.name,
        'activePower': activePower?.name,
        'lookTarget':
            lookTarget == null ? null : [lookTarget!.$1, lookTarget!.$2],
        'lastHands':
            lastHands?.map((hand) => hand.map((c) => c.id).toList()).toList(),
        'lastRaw': lastRaw,
        'lastAwards': lastAwards,
        'deadline': deadline?.toIso8601String(),
      };

  factory _Room.read(Map<String, dynamic> json) {
    final room = _Room(json['code'] as String, json['capacity'] as int,
        json['host'] as String?);
    GameCard card(String id) => deck.firstWhere((c) => c.id == id);
    room.revision = json['revision'] as int? ?? 0;
    room.eventSequence = json['eventSequence'] as int? ?? 0;
    room.seenActionIds
        .addAll((json['seenActionIds'] as List? ?? const []).cast<String>());
    room.status = json['status'] as String;
    room.seats.addAll((json['seats'] as List).cast<String>());
    room.connected
        .clear(); // every socket must authenticate again after restart
    room.ready.addAll(
        (json['ready'] as Map).map((k, v) => MapEntry(k as String, v as bool)));
    final match = json['match'];
    room.match = match == null
        ? null
        : MatchEngine.fromJson(Map<String, dynamic>.from(match as Map));
    final rawKnowledge = json['knowledge'] as Map?;
    if (rawKnowledge != null) {
      room.knowledge = rawKnowledge.map((id, values) => MapEntry(
          id as String,
          (values as List)
              .map((value) => value == null ? null : card(value as String))
              .toList()));
    }
    room.peeked.addAll((json['peeked'] as List? ?? const []).cast<String>());
    final rawPending = json['pending'] as Map?;
    if (rawPending != null)
      room.pending.addAll(rawPending
          .map((id, value) => MapEntry(id as String, card(value as String))));
    final rawFromDraw = json['fromDraw'] as Map?;
    if (rawFromDraw != null)
      room.fromDraw.addAll(rawFromDraw
          .map((id, value) => MapEntry(id as String, value as bool)));
    room.events.addAll((json['events'] as List? ?? const [])
        .map((e) => Map<String, Object?>.from(e as Map)));
    final rawKaab = json['kaabSeen'] as Map?;
    if (rawKaab != null) {
      room.kaabSeen = rawKaab.map((id, values) =>
          MapEntry(id as String, (values as List).cast<int>().toSet()));
    }
    final kaabModeName = json['kaabMode'] as String?;
    room.kaabMode = kaabModeName == null
        ? null
        : KaabDayrMode.values.firstWhere((mode) => mode.name == kaabModeName);
    final power = json['activePower'] as String?;
    room.activePower =
        power == null ? null : Power.values.firstWhere((p) => p.name == power);
    final target = json['lookTarget'] as List?;
    if (target != null) room.lookTarget = (target[0] as int, target[1] as int);
    final hands = json['lastHands'] as List?;
    if (hands != null)
      room.lastHands = hands
          .map((h) => (h as List).cast<String>().map(card).toList())
          .toList();
    room.lastRaw = (json['lastRaw'] as List?)?.cast<int>();
    room.lastAwards = (json['lastAwards'] as List?)?.cast<int>();
    room.deadline =
        DateTime.tryParse(json['deadline']?.toString() ?? '')?.toUtc();
    return room;
  }

  final String code;
  int revision = 0;
  int eventSequence = 0;
  final Set<String> seenActionIds = {};
  final int capacity;
  String? host;
  String status = 'lobby';
  final List<String> seats = [];
  final Set<String> connected = {};
  final Map<String, bool> ready = {};
  MatchEngine? match;
  Map<String, List<GameCard?>> knowledge = {};
  final Set<String> peeked = {};
  final Map<String, GameCard> pending = {};
  final Map<String, bool> fromDraw = {};
  final List<Map<String, Object?>> events = [];
  Map<String, Set<int>> kaabSeen = {};
  KaabDayrMode? kaabMode;
  Power? activePower;
  (int, int)? lookTarget;
  List<List<GameCard>>? lastHands;
  List<int>? lastRaw;
  List<int>? lastAwards;
  DateTime? deadline;
  Timer? timer, revealTimer;
}

extension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}

String _id(Random r, int n) => base64Url
    .encode(List.generate(n, (_) => r.nextInt(256)))
    .replaceAll('=', '');
