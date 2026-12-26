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
      {String phone = '',
      String code = '',
      String key = '',
      String name = '',
      int avatar = 0}) async {
    final client = ArenaClient();
    try {
      final data = await client.send({
        'op': op,
        'login': login,
        if (op != 'signIn') 'phone': phone,
        'password': password,
        if (code.isNotEmpty) 'code': code,
        if (op == 'linkLogin') 'key': key,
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
      final (status, raw) = await postJson(
          client,
          'sedir-okey-login.y7923934.workers.dev',
          '/profile',
          {'op': op, 'name': name, 'avatar': avatar, 'key': key});
      if (status == 403)
        throw const FormatException(
            'Oturum geçersiz. E-posta ve şifrenle giriş yap.');
      if (status == 429)
        throw const FormatException('Bir dakika sonra tekrar dene.');
      if (status != 200) throw const HttpException('account');
      if (op == 'delete') return const Player.guest();
      final data = jsonDecode(raw);
      return Player(
          data['id'], data['name'], data['avatar'], data['key'] ?? key);
    } finally {
      client.close(force: true);
    }
  }
}
