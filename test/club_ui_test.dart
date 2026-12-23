import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:okey_game/main.dart';
import 'package:okey_game/arena.dart';
import 'package:okey_game/account.dart';
import 'package:okey_game/rules.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeArena extends ArenaClient {
  bool seated = false, ready = false;
  final hall = {
    'id': 0,
    'entry': 100,
    'name': 'Başlangıç',
    'table': 5,
    'winner': 5,
    'version': 1
  };
  @override
  Future<StateMap> send(StateMap data) async {
    if (data['op'] == 'create' || data['op'] == 'match') seated = true;
    if (data['op'] == 'cancel') seated = false;
    if (data['op'] == 'ready') ready = data['ready'];
    return {
      'v': 2,
      'balance': 500,
      'config': hall,
      'prize': 361,
      'pot': 400,
      'halls': [hall],
      'rooms': [],
      'me': {'xp': 0},
      'online': 1,
      'roomCount': 0,
      if (seated) ...{
        'game': 'abc',
        'title': 'Masa',
        'code': '12345678',
        'p': 0,
        'classic': false,
        'count': 1,
        'names': ['Ben', '', '', ''],
        'avatars': [0, 0, 0, 0],
        'players': ['id', '', '', ''],
        'owner': 'id',
        'ready': [ready, false, false, false],
        'startAt': 0,
        'options': {
          'teams': false,
          'progressive': false,
          'seconds': 30,
          'rounds': 1,
          'access': 'public',
          'chat': true
        }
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
    testWidgets('Club lobby and ready $size', (t) async {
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

      await tap('Salon seç');
      await tap('Hemen oyna');
      await tap('Masa kur');
      await tap('Masayı aç');
      await tap('Hazırım');
      expect(api.ready, isTrue);
      await tap('Masadan ayrıl');
      await tap('Rastgele eşleş');
      expect(api.seated, isTrue);
      await t.pumpWidget(const SizedBox());
    });
  }
}
