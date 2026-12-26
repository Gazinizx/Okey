import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'rules.dart';

// Only retry explicit edge routing rejections. A timeout or Worker exception
// may follow a committed move, payment request or registration.
Future<(int, String)> withRoutingRetry(
    Future<(int, String)> Function() send) async {
  for (int attempt = 0;; attempt++) {
    final result = await send();
    if (attempt >= 2 ||
        result.$1 != 404 ||
        result.$2.trim() != 'error code: 1042') return result;
    await Future<void>.delayed(Duration(milliseconds: 300 << attempt));
  }
}

Future<(int, String)> postJson(
    HttpClient client, String host, String path, StateMap data) {
  final bytes = utf8.encode(jsonEncode(data));
  const timeout = Duration(seconds: 8);
  return withRoutingRetry(() async {
    final req = await client
        .postUrl(Uri.https(host, path,
            {'request': DateTime.now().microsecondsSinceEpoch.toString()}))
        .timeout(timeout);
    req.followRedirects = false;
    req.headers.contentType = ContentType.json;
    req.contentLength = bytes.length;
    req.add(bytes);
    final res = await req.close().timeout(timeout);
    final raw = await utf8.decoder.bind(res).join().timeout(timeout);
    return (res.statusCode, raw);
  });
}

class ArenaClient {
  final HttpClient http = HttpClient()
    ..connectionTimeout = const Duration(seconds: 6);
  Future<StateMap> send(StateMap data) async {
    final (status, raw) = await postJson(
        http, 'sedir-okey-arena.y7923934.workers.dev', '/api', data);
    if (!raw.trimLeft().startsWith('{'))
      throw const ArenaError('Sunucuya ulaşılamadı. Tekrar dene.');
    final body = jsonDecode(raw);
    if (status != 200)
      throw ArenaError(body['error'] ?? 'Tekrar dene',
          verification: status == 428);
    return StateMap.from(body);
  }

  int _session = 0;
  WebSocket? _socket;
  String? _game;
  bool get connected => _socket?.readyState == WebSocket.open;
  int _failures = 0;
  String? _retryGame;
  DateTime? _retryAfter;
  Future<WebSocket> openSocket(String game, String key) => WebSocket.connect(
      'wss://sedir-okey-arena.y7923934.workers.dev/events?game=$game',
      headers: {'Authorization': 'Bearer $key'},
      customClient: http);
  Future<void> listen(String game, String key, void Function() refresh) async {
    if (_game == game) return;
    if (_retryGame == game) {
      if (DateTime.now().isBefore(_retryAfter!)) return;
    } else {
      disconnect();
    }
    final session = ++_session;
    _game = game;
    void lost() {
      if (session != _session) return;
      _session++;
      _game = null;
      final socket = _socket;
      _socket = null;
      socket?.close();
      _retryGame = game;
      _retryAfter =
          DateTime.now().add(Duration(seconds: const [2, 4, 8, 12][_failures]));
      if (_failures < 3) _failures++;
      refresh();
    }

    try {
      final pending = openSocket(game, key);
      final ws =
          await pending.timeout(const Duration(seconds: 8), onTimeout: () {
        unawaited(pending.then<void>((lateSocket) {
          lateSocket.close();
        }, onError: (Object _) {}));
        throw const SocketException('Zaman aşımı');
      });
      if (session != _session) {
        ws.close();
        return;
      }
      _socket = ws;
      ws.pingInterval = const Duration(seconds: 22);
      ws.listen((_) {
        if (session != _session) return;
        _failures = 0;
        refresh();
      }, onError: (_) => lost(), onDone: lost, cancelOnError: true);
      refresh();
    } catch (_) {
      lost();
    }
  }

  void disconnect() {
    _retryGame = null;
    _failures = 0;
    _session++;
    _game = null;
    _socket?.close();
    _socket = null;
  }

  void close() {
    disconnect();
    http.close(force: true);
  }
}

class ArenaError implements Exception {
  final String message;
  final bool verification;
  const ArenaError(this.message, {this.verification = false});
}
