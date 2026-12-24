import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:okey_game/main.dart';
import 'package:okey_game/arena.dart';
import 'package:okey_game/drag.dart';
import 'package:okey_game/account.dart';
import 'package:okey_game/rules.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:math';

class FakeArena extends ArenaClient {
  bool queued = false, playing = false;
  int balance = 0;
  String ticket = '';
  @override
  Future<StateMap> send(StateMap data) async {
    expect(data['key'], 'key');
    if (data['op'] == 'chips') {
      expect(data['amount'], 500);
      ticket = 'Bekliyor';
    }
    if (data['op'] == 'match' || data['op'] == 'create') {
      expect(balance, greaterThanOrEqualTo(100));
      queued = true;
    }
    if (data['op'] == 'cancel') queued = false;
    return {
      'balance': balance,
      'config': {'entry': 100, 'version': 1, 'table': 5, 'winner': 5},
      'prize': 361,
      if (ticket.isNotEmpty) 'ticket': {'status': ticket, 'amount': 500},
      if (data['op'] == 'wallet' && queued) 'active': 'abc',
      if (data['op'] != 'wallet' && queued) ...{
        'game': 'abc',
        'code': '',
        'classic': false,
        'p': 0,
        'count': playing ? 4 : 1,
        'names': ['Ben', 'Oyuncu iki', 'Oyuncu üç', 'Oyuncu dört'],
        'avatars': [0, 1, 2, 3],
        if (playing) 'state': view(deal(false, Random(12)), 0),
      }
    };
  }
}

void main() {
  for (final size in [
    const Size(568, 320),
    const Size(915, 412),
    const Size(1024, 768)
  ]) {
    testWidgets('Online wallet and queue $size', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({'coins': 9000});
      final api = FakeArena();
      await t.pumpWidget(MaterialApp(
          home: Game(await SharedPreferences.getInstance(),
              player: const Player('id', 'Ben', 0, 'key'), arena: api)));
      Future<void> tap(String text) async {
        await t.tap(find.text(text).first);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }

      await tap('Çok oyunculu');
      expect(find.text('Yetersiz çip'), findsOneWidget);
      await tap('Çip al');
      await tap('Talep gönder');
      expect(api.ticket, 'Bekliyor');
      expect(find.text('Yetersiz çip'), findsOneWidget);
      api.balance = 500;
      api.ticket = 'Onaylandı';
      await t.pump(const Duration(seconds: 13));
      await t.pumpAndSettle();
      expect(find.textContaining('500 çip'), findsWidgets);
      await tap('Rastgele eşleş');
      await tap('Eşleşmeyi iptal et');
      expect(api.queued, isFalse);
      await tap('Arkadaşlarla');
      expect(find.text('Masa kur'), findsOneWidget);
      await tap('Çok oyunculu');
      await tap('Rastgele eşleş');
      api.playing = true;
      api.balance = 400;
      await t.pump(const Duration(seconds: 4));
      await t.pumpAndSettle();
      expect(find.textContaining('400 çip'), findsOneWidget);
      final pieces = find.byType(DragPiece<int>);
      final id = t.widget<DragPiece<int>>(pieces.first).data;
      final gesture = await t.startGesture(t.getCenter(pieces.first));
      await gesture.moveTo(t.getCenter(pieces.at(3)));
      await gesture.up();
      await t.pumpAndSettle();
      expect(t.widget<DragPiece<int>>(pieces.at(3)).data, id);
      await tap('Çık');
      await tap('Masaya dön');
      expect(t.widget<DragPiece<int>>(pieces.at(3)).data, id);
      await tap('Çık');
      await tap('Botlarla oyna');
      expect(find.text('  1000'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });
  }
}
