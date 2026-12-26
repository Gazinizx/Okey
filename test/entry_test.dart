import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:okey_game/main.dart';
import 'package:okey_game/entry.dart';
import 'package:okey_game/account.dart';

class FakeAccount extends AccountService {
  String stored = '';
  int calls = 0;
  @override
  Future<Player> credentials(String op, String login, String password,
      {String phone = '',
      String code = '',
      String key = '',
      String name = '',
      int avatar = 0}) async {
    calls++;
    if (password != 'sample-12345')
      throw const FormatException('E-posta veya şifre hatalı.');
    if (op == 'register') expect(phone, '05320000000');
    return Player('test', name.isEmpty ? 'Bora' : name, avatar, 'a' * 32);
  }

  @override
  Future<String?> read() async => stored;
  @override
  Future<bool> remember(String key) async {
    stored = key;
    return true;
  }

  @override
  Future<Player> request(String op,
      {String key = '', String name = '', int avatar = 0}) async {
    calls++;
    if (op == 'login' && key != 'a' * 32)
      throw const FormatException('Giriş anahtarı geçersiz.');
    return Player('test', name.isEmpty ? 'Bora' : name, avatar, 'a' * 32);
  }
}

void main() {
  for (final size in [
    const Size(568, 320),
    const Size(900, 420),
    const Size(1024, 768)
  ]) {
    testWidgets('entry, registration, login and guest isolation $size',
        (t) async {
      SharedPreferences.setMockInitialValues(
          {'coins': 1500, 'player.test.coins': 1100});
      final prefs = await SharedPreferences.getInstance();
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      addTearDown(t.view.reset);
      final api = FakeAccount();
      await t.pumpWidget(MaterialApp(
          theme: ThemeData.dark(),
          home: Entry(
              service: api,
              lobby: (player, profile) =>
                  Game(prefs, player: player, profile: profile))));
      Future<void> tap(String text) async {
        final f = find.text(text).last;
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }

      expect(find.text("Efsane101", findRichText: true), findsOneWidget);
      await tap('Hesap oluştur');
      expect(find.textContaining('anahtar'), findsNothing);
      await tap('Hesabımı oluştur');
      expect(api.calls, 0);
      await t.enterText(find.byKey(const ValueKey('username')), 'Bora');
      await t.enterText(
          find.byKey(const ValueKey('contact')), 'bora@example.org');
      await t.enterText(find.byKey(const ValueKey('password')), 'sample-12345');
      await tap('Hesabımı oluştur');
      expect(api.calls, 0);
      await t.enterText(find.byKey(const ValueKey('phone')), '0532 000 00 00');
      t.view.viewInsets = const FakeViewPadding(bottom: 175);
      await t.pumpAndSettle();
      await tap('Hesabımı oluştur');
      t.view.resetViewInsets();
      await t.pumpAndSettle();
      expect(api.stored, 'a' * 32);

      expect(find.text('  1100'), findsOneWidget);
      await tap('Bora');
      await tap('Profili düzenle');
      await t.enterText(find.byType(TextField), 'Ada');
      await tap('Kaydet');
      expect(find.text('Ada'), findsOneWidget);
      await tap('Çıkış yap');
      expect(api.stored, isEmpty);
      await tap('Giriş yap');
      expect(find.byType(TextField), findsNWidgets(2));
      await t.enterText(
          find.byKey(const ValueKey('contact')), 'bora@example.org');
      await t.enterText(find.byKey(const ValueKey('password')), 'wrong-12345');
      await tap('Giriş yap');
      expect(find.text('E-posta veya şifre hatalı.'), findsOneWidget);
      await t.enterText(find.byKey(const ValueKey('password')), 'sample-12345');
      await tap('Giriş yap');
      await tap('Bora');
      await tap('Çıkış yap');
      await tap('Misafir olarak oyna');
      expect(find.text('  1500'), findsOneWidget);
      await tap('Oyuna başla');
      await tap('Çık');
      await tap('Misafir');
      await tap('Giriş ekranı');
      expect(find.text('Hoş geldin'), findsOneWidget);
    });
  }
}
