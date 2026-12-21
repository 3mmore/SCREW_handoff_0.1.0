import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Thin transport client. Authorization and game decisions remain server-side.
class OnlineClient extends ChangeNotifier {
  OnlineClient({http.Client? httpClient}) : _http = httpClient ?? http.Client();
  static const _configuredUrl = String.fromEnvironment('SCREW_SERVER_URL');
  static const _tokenKey = 'screw_guest_token_v1';
  static const _serverUrlKey = 'screw_server_url_v1';
  final http.Client _http;
  final _messages = StreamController<Map<String, dynamic>>.broadcast();
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  Timer? _retry;
  SharedPreferences? _preferences;
  String? _token;
  String? _serverOverride;
  int _retryAttempt = 0;
  Map<String, dynamic>? identity;
  Object? lastError;
  bool ready = false, connecting = false, disposed = false;
  Stream<Map<String, dynamic>> get messages => _messages.stream;
  String? get token => _token;

  Uri get _base {
    final raw = (_serverOverride ??
            _preferences?.getString(_serverUrlKey) ??
            _configuredUrl)
        .trim();
    if (raw.isNotEmpty) return Uri.parse(raw);
    final here = Uri.base;
    return here.replace(path: '', query: null, fragment: null);
  }

  Uri _httpUri(String path) {
    final b = _base;
    final scheme = b.scheme == 'ws'
        ? 'http'
        : b.scheme == 'wss'
            ? 'https'
            : b.scheme;
    return b.replace(
        scheme: scheme,
        path: '/$path'.replaceAll(RegExp(r'^/+'), ''),
        query: null,
        fragment: null);
  }

  Uri _wsUri() {
    final b = _base;
    final scheme = b.scheme == 'http'
        ? 'ws'
        : b.scheme == 'https'
            ? 'wss'
            : b.scheme;
    return b.replace(
        scheme: scheme, path: '/v1/ws', query: null, fragment: null);
  }

  static String _validateServerOrigin(String value) {
    final uri = Uri.parse(value);
    if (!{'http', 'https'}.contains(uri.scheme) ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        (uri.path.isNotEmpty && uri.path != '/') ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw FormatException(
          'Server link must be an HTTP(S) origin without a path');
    }
    return uri.replace(path: '', query: null, fragment: null).toString();
  }

  Future<void> initialize({String? displayName}) async {
    _preferences = await SharedPreferences.getInstance();
    final serverFromLink = Uri.base.queryParameters['server']?.trim();
    if (serverFromLink != null && serverFromLink.isNotEmpty) {
      _serverOverride = _validateServerOrigin(serverFromLink);
      await _preferences!.setString(_serverUrlKey, _serverOverride!);
    } else {
      _serverOverride = _preferences!.getString(_serverUrlKey);
    }
    _token = _preferences!.getString(_tokenKey);
    if (_token != null) {
      try {
        identity = await _request('GET', 'v1/me');
      } on OnlineApiException catch (e) {
        if (e.status != 401) rethrow;
        _token = null;
        identity = null;
        await _preferences!.remove(_tokenKey);
      } on Object catch (e) {
        // Transient network/server failure (app reopened while the backend
        // is down or restarting): keep the stored guest token and fall
        // through to connect(), whose retry loop recovers the session.
        // Identity is restored from the WebSocket 'authenticated' payload.
        lastError = e;
      }
    }
    if (_token == null) {
      final result = await _request('POST', 'v1/guest',
          body: {
            if (displayName != null && displayName.trim().isNotEmpty)
              'displayName': displayName.trim()
          },
          authenticated: false);
      _token = result['token'] as String;
      identity = result;
      await _preferences!.setString(_tokenKey, _token!);
    }
    await connect();
  }

  Future<Map<String, dynamic>> _request(String method, String path,
      {Map<String, Object?>? body,
      Map<String, String>? query,
      bool authenticated = true}) async {
    final request =
        http.Request(method, _httpUri(path).replace(queryParameters: query));
    request.headers['content-type'] = 'application/json';
    if (authenticated) {
      if (_token == null)
        throw StateError('Guest identity has not been created');
      request.headers['authorization'] = 'Bearer $_token';
    }
    if (body != null) request.body = jsonEncode(body);
    final response =
        await _http.send(request).timeout(const Duration(seconds: 12));
    final text = await response.stream
        .bytesToString()
        .timeout(const Duration(seconds: 12));
    final decoded = text.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(text) as Map<String, dynamic>;
    if (response.statusCode < 200 || response.statusCode >= 300)
      throw OnlineApiException(response.statusCode,
          decoded['error']?.toString() ?? 'request_failed');
    return decoded;
  }

  /// Exponential reconnect backoff: 1s, 2s, 4s, 8s, 16s, then capped at 30s.
  /// Pure and clamped so it can be unit-tested without timers or sockets.
  static Duration reconnectDelay(int attempt) {
    final shift = attempt.clamp(0, 5);
    final seconds = (1 << shift).clamp(1, 30);
    return Duration(seconds: seconds);
  }

  Future<void> connect() async {
    if (disposed || _token == null) return;
    if (connecting) {
      // A retry fired while another attempt is in flight must not be lost:
      // schedule the next one instead of silently returning.
      _scheduleReconnect();
      return;
    }
    connecting = true;
    try {
      await _subscription?.cancel();
      unawaited(_channel?.sink.close());
      final channel = WebSocketChannel.connect(_wsUri());
      _channel = channel;
      await channel.ready.timeout(const Duration(seconds: 12));
      channel.sink.add(jsonEncode({'type': 'auth', 'token': _token}));
      _subscription = channel.stream.listen((raw) {
        try {
          final message = jsonDecode(raw as String) as Map<String, dynamic>;
          if (message['type'] == 'authenticated') {
            ready = true;
            lastError = null;
            _retryAttempt = 0;
            final player = message['player'];
            if (identity == null && player is Map<String, dynamic>) {
              // Recovered after a restart without a successful HTTP /v1/me.
              identity = player;
            }
          }
          if (message['type'] == 'error') lastError = message['error'];
          _messages.add(message);
          notifyListeners();
        } on Object catch (e) {
          lastError = e;
          notifyListeners();
        }
      }, onError: (Object e) {
        ready = false;
        lastError = e;
        notifyListeners();
      }, onDone: () {
        ready = false;
        if (!disposed) _scheduleReconnect();
        notifyListeners();
      });
    } on Object catch (e) {
      ready = false;
      lastError = e;
      if (!disposed) _scheduleReconnect();
      notifyListeners();
    } finally {
      connecting = false;
    }
  }

  void _scheduleReconnect() {
    if (_retry?.isActive == true || disposed) return;
    final delay = reconnectDelay(_retryAttempt++);
    _retry = Timer(delay, () {
      if (!disposed) unawaited(connect());
    });
  }

  void send(Map<String, Object?> message) {
    if (!ready || _channel == null)
      throw StateError('Not connected to the SCREW server');
    _channel!.sink.add(jsonEncode(message));
  }

  Future<Map<String, dynamic>> friends() => _request('GET', 'v1/friends');
  Future<Map<String, dynamic>> searchPlayers(String query) =>
      _request('GET', 'v1/players/search', query: {'q': query.trim()});
  Future<Map<String, dynamic>> addFriend(String code) =>
      _request('POST', 'v1/friends/request', body: {'query': code.trim()});
  Future<Map<String, dynamic>> respondFriend(String id, bool accept) =>
      _request('POST', 'v1/friends/respond',
          body: {'requestId': id, 'accept': accept});
  Future<void> removeFriend(String id) async {
    await _request('DELETE', 'v1/friends/$id');
  }

  Future<Map<String, dynamic>> changeName(String name) async {
    final updated =
        await _request('PATCH', 'v1/me', body: {'displayName': name.trim()});
    identity = updated;
    notifyListeners();
    return updated;
  }

  @override
  void dispose() {
    disposed = true;
    _retry?.cancel();
    unawaited(_subscription?.cancel());
    unawaited(_channel?.sink.close());
    _http.close();
    unawaited(_messages.close());
    super.dispose();
  }
}

class OnlineApiException implements Exception {
  const OnlineApiException(this.status, this.code);
  final int status;
  final String code;
  @override
  String toString() => code;
}
