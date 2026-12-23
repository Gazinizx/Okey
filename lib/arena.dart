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

  void close() => http.close(force: true);
}

class ArenaError implements Exception {
  final String message;
  const ArenaError(this.message);
}
