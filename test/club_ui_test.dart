import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:okey_game/main.dart';
import 'package:okey_game/arena.dart';
import 'package:okey_game/account.dart';
import 'package:okey_game/rules.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeArena extends ArenaClient {
  bool seated = false, ready = false, playing = false;
  StateMap submitted = {};
  int polls = 0;
  @override
  Future<void> listen(String game, String key, void Function() refresh) async {}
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
    if (['social', 'friend', 'withdraw'].contains(data['op'])) {
      final player = {
        'id': 'abc12345',
        'name': 'Deniz',
        'avatar': 0,
        'online': true,
        'xp': 50
      };
      return {
        'sent': data['op'] == 'friend' ? [player] : [],
        'requests': [],
        'invites': [],
        'blocked': [],
        'friends': [],
        'results':
            data['query'] == 'Deniz' && data['op'] == 'social' ? [player] : []
      };
    }
    if (['create', 'match', 'join'].contains(data['op'])) {
      seated = true;
      submitted = data;
    }
    final preview = data['op'] == 'preview';
    if (data['op'] == 'poll') polls++;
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
      if (seated || preview) ...{
        'game': 'abc',
        'title': 'Masa',
        'code': '12345678',
        'p': 0,
        'classic': false,
        'count': playing ? 4 : 1,
        if (playing) ...{
          'round': 1,
          'scores': [0, 0, 0, 0],
          'history': [],
          'messages': [],
          'deadline': DateTime.now().millisecondsSinceEpoch + 30000,
          'auto': [false, true, false, false],
          'state': view(deal(false, Random(31)), 0)
        },
        'names': playing ? ['Ben', 'Can', 'Gül', 'Ece'] : ['Ben', '', '', ''],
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
          'access': preview ? 'password' : 'public',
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
        if (find.text(text).hitTestable().evaluate().isEmpty) {
          await t.ensureVisible(find.text(text).last);
          await t.pumpAndSettle();
        }
        await t.tap(find.text(text).hitTestable().first);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }

      await tap('Çok oyunculu');

      await t.tap(find.byTooltip('Kariyer ve görevler'));
      await t.pumpAndSettle();
      await tap('Günlük +10 XP');
      await tap('Salon seç');
      await tap('Hemen oyna');
      await tap('Masa kur');
      expect(find.text('361 çip'), findsOneWidget);
      await tap('Eşli');
      await tap('7');
      await tap('45 sn');
      await tap('Şifreli');
      Future<void> enter(String value) async {
        await t.enterText(find.byType(TextFormField), value);
        await t.pumpAndSettle();
        await tap('Tamam');
      }

      await tap('Şifre belirle');
      await enter('4521');
      await tap('Masayı aç');
      expect(api.submitted['passcode'], '4521');
      expect(api.submitted['options'], containsPair('teams', true));
      expect(api.submitted['options'], containsPair('rounds', 7));
      expect(api.submitted['options'], containsPair('seconds', 45));
      expect(find.text('361 çip'), findsOneWidget);
      await tap('Hazırım');
      expect(api.ready, isTrue);
      await tap('Masadan ayrıl');
      await tap('Arkadaşlar');
      await tap('Arkadaş ekle');
      await t.enterText(find.byType(TextFormField), 'Deniz');
      await t.testTextInput.receiveAction(TextInputAction.search);
      await t.pumpAndSettle();
      await tap('Arkadaş ekle');
      expect(find.text('Gönderilen istekler'), findsOneWidget);
      await tap('İsteği geri çek');
      await tap('Kapat');
      await tap('Kodla katıl');
      await enter('12345678');
      await tap('Şifre gir');
      await enter('4521');
      await tap('Katıl');
      expect(api.submitted['op'], 'join');
      expect(api.submitted['code'], '12345678');
      expect(api.submitted['passcode'], '4521');
      await tap('Masadan ayrıl');
      await tap('Hemen oyna');
      await tap('Rastgele eşleş');
      expect(api.seated, isTrue);
      api.playing = true;
      await t.pump(const Duration(seconds: 3));
      await t.pumpAndSettle();
      expect(find.textContaining('BOT · Can'), findsOneWidget);
      final n = api.polls;
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pump();
      expect(api.polls, greaterThan(n));
      await t.tap(find.byTooltip('Sesi kapat'));
      await t.pumpAndSettle();
      expect(find.byTooltip('Sesi aç'), findsOneWidget);
      await tap('Çık');
      await t.pumpWidget(const SizedBox());
    });
  }
}
