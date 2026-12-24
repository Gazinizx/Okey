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
    if (res.statusCode != 200) throw ArenaError(body['error'] ?? 'Tekrar dene');
    return StateMap.from(body);
  }

  int _session = 0;
  WebSocket? _socket;
  String? _game;
  bool get connected => _socket?.readyState == WebSocket.open;
  Future<void> listen(String game, String key, void Function() refresh) async {
    if (_game == game) return;
    disconnect();
    final session = _session;
    _game = game;
    try {
      final ws = await WebSocket.connect(
              'wss://sedir-okey-arena.y7923934.workers.dev/events?game=$game',
              headers: {'Authorization': 'Bearer $key'},
              customClient: http)
          .timeout(const Duration(seconds: 8));
      if (session != _session || _game != game) {
        ws.close();
        return;
      }
      _socket = ws;
      ws.pingInterval = const Duration(seconds: 22);
      void lost() {
        if (identical(ws, _socket)) {
          _socket = null;
          _game = null;
          refresh();
        }
      }

      ws.listen((_) => refresh(),
          onError: (_) => lost(), onDone: lost, cancelOnError: true);
      refresh();
    } catch (_) {
      if (_session == session) _game = null;
    }
  }

  void disconnect() {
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
  const ArenaError(this.message);
}
