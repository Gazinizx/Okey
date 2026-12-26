import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:okey_game/main.dart';
import 'package:okey_game/entry.dart';
import 'package:okey_game/account.dart';

import 'package:okey_game/arena.dart';
import 'package:okey_game/rules.dart';
import 'entry_test.dart' show FakeAccount;

class AccountFixture extends FakeAccount {
  final ops = <String>[];
  @override
  Future<Player> credentials(String op, String login, String password,
      {String phone = '',
      String code = '',
      String key = '',
      String name = '',
      int avatar = 0}) async {
    expect(login, 'test@example.org');
    expect(phone, op == 'signIn' ? '' : '05320000000');
    expect(password, 'test-only-123');
    if (op == 'linkLogin') expect(key, 'a' * 32);
    if (op == 'register' && code != '123456')
      throw const ArenaError('Kod gir', verification: true);
    ops.add(op);
    return Player('test', 'Ada', 1, 'a' * 32);
  }
}

class ShopFixture extends ArenaClient {
  int? requested;
  @override
  Future<StateMap> send(StateMap d) async {
    if (d['op'] == 'chips') requested = d['amount'];
    return {
      'v': 2,
      'balance': 100,
      'minimum': 777,
      'config': {
        'id': 0,
        'entry': 100,
        'name': 'Salon',
        'table': 5,
        'winner': 5,
        'version': 1
      },
      'me': {'xp': 0},
      'rooms': [],
      'halls': [],
      'online': 1,
      'roomCount': 0,
      if (requested != null)
        'ticket': {'amount': requested, 'status': 'Bekliyor'}
    };
  }
}

void main() {
  for (final size in [
    const Size(568, 320),
    const Size(915, 412),
    const Size(1024, 768)
  ]) {
    testWidgets('Password account and custom chip controls $size', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({});
      final service = AccountFixture(),
          arena = ShopFixture(),
          prefs = await SharedPreferences.getInstance();
      await t.pumpWidget(MaterialApp(
          home: Entry(
              service: service,
              lobby: (p, f) =>
                  Game(prefs, player: p, profile: f, arena: arena))));
      Future<void> tap(String label) async {
        final f = find.text(label).last;
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }

      Future<void> fill(String id) async {
        if (find.byKey(const ValueKey('phone')).evaluate().isNotEmpty)
          await t.enterText(find.byKey(const ValueKey('phone')), '05320000000');
        await t.enterText(find.byKey(const ValueKey('contact')), id);
        await t.enterText(
            find.byKey(const ValueKey('password')), 'test-only-123');
      }

      await tap('Hesap oluştur');
      await t.enterText(find.byType(TextField).first, 'Ada');
      await fill('test@example.org');
      await tap('Hesabımı oluştur');
      await t.enterText(find.byType(TextField).last, '123456');
      await tap('Hesabımı oluştur');

      await tap('Ada');
      await tap('E-posta ve şifre');
      await fill('test@example.org');
      await tap('Kaydet');
      await tap('Çıkış yap');
      await tap('Giriş yap');
      await fill('test@example.org');
      await tap('Giriş yap');
      expect(service.ops, ['register', 'linkLogin', 'signIn']);
      await tap('Çok oyunculu');
      await tap('Çip al');
      expect(find.textContaining('En az 777'), findsOneWidget);
      for (final v in ['776', '-1', '2.3', '1000001', '']) {
        await t.enterText(find.byType(TextFormField), v);
        await t.pumpAndSettle();
        expect(
            t
                .widget<FilledButton>(
                    find.widgetWithText(FilledButton, 'Talep gönder'))
                .onPressed,
            isNull);
      }
      await t.enterText(find.byType(TextFormField), '1237');
      await t.pumpAndSettle();
      await tap('Talep gönder');
      expect(arena.requested, 1237);
      await tap('Çip al');
      expect(find.byType(TextFormField), findsNothing);
      await tap('Kapat');
      await t.pumpWidget(const SizedBox());
    });
  }
}
