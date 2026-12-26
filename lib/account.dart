import 'dart:async';
import 'arena.dart';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';

class Player {
  final String id, name, secret;
  final int avatar;
  const Player(this.id, this.name, this.avatar, this.secret);
  const Player.guest() : this('', 'Misafir', 0, '');
  String pref(String key) => id.isEmpty ? key : 'player.$id.$key';
  String get formatted => RegExp('.{4}')
      .allMatches(secret)
      .map((m) => m[0])
      .join('-')
      .toUpperCase();
}

class AccountService {
  static const vault = MethodChannel('sedir/vault');
  Future<String?> read() async {
    try {
      return await vault.invokeMethod<String>('read');
    } on PlatformException {
      return null;
    }
  }

  Future<bool> remember(String key) async {
    try {
      return await vault.invokeMethod<bool>(
              key.isEmpty ? 'clear' : 'save', key) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  Future<Player> credentials(String op, String login, String password,
      {String code = '',
      String key = '',
      String name = '',
      int avatar = 0}) async {
    final client = ArenaClient();
    try {
      final data = await client.send({
        'op': op,
        'login': login,
        'password': password,
        if (code.isNotEmpty) 'code': code,
        'key': key,
        'name': name,
        'avatar': avatar
      });
      return Player(data['id'], data['name'], data['avatar'], data['key']);
    } on ArenaError catch (e) {
      if (e.verification) rethrow;
      throw FormatException(e.message);
    } finally {
      client.close();
    }
  }

  Future<Player> request(String op,
      {String key = '', String name = '', int avatar = 0}) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      final req = await client.postUrl(
          Uri.https('sedir-okey-login.y7923934.workers.dev', '/profile'));
      final payload = utf8.encode(
          jsonEncode({'op': op, 'name': name, 'avatar': avatar, 'key': key}));
      req.followRedirects = false;
      req.headers.contentType = ContentType.json;
      req.contentLength = payload.length;
      req.add(payload);
      final res = await req.close().timeout(const Duration(seconds: 8));
      if (res.statusCode == 403)
        throw const FormatException('Giriş anahtarı geçersiz.');
      if (res.statusCode == 429)
        throw const FormatException('Bir dakika sonra tekrar dene.');
      if (res.statusCode != 200) throw const HttpException('account');
      if (op == 'delete') return const Player.guest();
      final data = jsonDecode(await utf8.decoder
          .bind(res)
          .join()
          .timeout(const Duration(seconds: 6)));
      return Player(
          data['id'], data['name'], data['avatar'], data['key'] ?? key);
    } finally {
      client.close(force: true);
    }
  }
}
