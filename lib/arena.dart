import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'rules.dart';

class ArenaClient {
  final HttpClient http = HttpClient()
    ..connectionTimeout = const Duration(seconds: 6);
  Future<StateMap> send(StateMap data) async {
    final req = await http
        .postUrl(Uri.https('sedir-okey-arena.y7923934.workers.dev', '/api',
            {'request': DateTime.now().microsecondsSinceEpoch.toString()}))
        .timeout(const Duration(seconds: 8));
    final bytes = utf8.encode(jsonEncode(data));
    req.followRedirects = false;
    req.headers.contentType = ContentType.json;
    req.contentLength = bytes.length;
    req.add(bytes);
    final res = await req.close().timeout(const Duration(seconds: 8));
    final body = jsonDecode(await utf8.decoder
        .bind(res)
        .join()
        .timeout(const Duration(seconds: 8)));
    if (res.statusCode != 200)
      throw ArenaError(body['error'] ?? 'Tekrar dene',
          verification: res.statusCode == 428);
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
