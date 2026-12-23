import 'package:okey_game/assistant.dart';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:okey_game/main.dart';
import 'package:okey_game/rules.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('rack boundaries, double tiles and joker', () {
    final rules = Rules(deal(false, Random(3))..['indicator'] = 102);
    final slots = List<int?>.filled(24, null);
    slots.setAll(0, [0, 78, 4, null, 26, 28, 30, null, 44, 45, 10, 12, 14]);
    expect(rackMelds(rules, slots), [
      [0, 78, 4],
      [26, 28, 30]
    ]);
    expect(rackMelds(rules, slots, pairs: true), [
      [0, 78],
      [44, 45]
    ]);
    slots.setAll(0, [0, 2, 4, 6, 8, 10]);
    expect(rackMelds(rules, slots).first.length, 6);
  });
  testWidgets('separate manual runs stay private and open intact', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.pumpWidget(
        MaterialApp(home: Game(await SharedPreferences.getInstance())));
    await t.tap(find.text('Oyuna başla'));
    await t.pumpAndSettle();
    final dynamic state = t.state(find.byType(Game));
    state.local['indicator'] = 102;
    state.local['hands']
        [0] = [0, 2, 4, 6, 8, 10, 18, 20, 22, 24, 44, 46, 48, 50, 60];
    state.slots.fillRange(0, 24, null);
    state.update(view(state.local, 0));
    await t.tap(find.byTooltip('Masa rengi'));
    await t.pumpAndSettle();
    for (final tiles in [
      [0, 2, 4],
      [6, 8, 10],
      [18, 20, 22, 24],
      [44, 46, 48, 50]
    ]) {
      for (final id in tiles) {
        await t.tap(
            find.byWidgetPredicate((w) => w is Draggable<int> && w.data == id));
        await t.pumpAndSettle();
      }
      await t.tap(find.text('Per yap'));
      await t.pumpAndSettle();
      expect(state.local['groups'], isEmpty);
    }
    expect(find.text('4 per'), findsOneWidget);
    expect(find.text('113 puan'), findsOneWidget);
    await t.tap(find.text('Per aç'));
    await t.pumpAndSettle();
    expect(state.local['groups'], [
      [0, 2, 4],
      [6, 8, 10],
      [18, 20, 22, 24],
      [44, 46, 48, 50]
    ]);
    expect(state.local['hands'][0], [60]);
    expect(t.takeException(), isNull);
  });

  for (final classic in [true, false]) {
    test('deal & bot round $classic', () {
      final s = deal(classic, Random(5));
      final game = Rules(s);
      for (int i = 0; i < 60 && s['winner'] == null; i++) {
        final all = [
          s['indicator'],
          ...s['deck'],
          ...s['hands'].expand((a) => a as List),
          ...s['groups'].expand((a) => a as List),
          ...s['piles'].expand((a) => a as List)
        ];
        expect(all.length, 106);
        expect(all.toSet().length, 106);
        expect(game.play((s['turn'] + 1) % 4, 'çek', []), isNotNull);
        game.bot();
      }
      expect(s['winner'], isNotNull);
    });
  }
  test('joker, runs, pairs & opening', () {
    final s = deal(false, Random(1))..['indicator'] = 102;
    final g = Rules(s);
    expect(g.joker(78), true);
    expect(g.face(104), 39);
    expect(g.score([0, 78, 4]), 6);
    expect(g.score([0, 1, 2]), -1);
    expect(g.score([22, 24, 0]), -1);
    final runs = [18, 20, 22, 24, 44, 46, 48, 50, 70, 72, 74, 76];
    s['hands'][0] = [...runs, 0];
    expect(g.play(0, 'aç', [18, 20, 22]), isNotNull);
    expect(g.play(0, 'aç', runs), isNull);
    expect(g.play(0, 'at', [0]), isNull);
    expect(s['winner'], 0);
    s['classic'] = true;
    expect(g.score([22, 24, 0]), greaterThan(0));
    expect(g.wins(List.generate(14, (i) => i)), true);
    expect(g.wins([0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 26, 28, 30]), true);
  });
  test('101 penalties at stock exhaustion', () {
    final s = deal(false, Random(2))..['indicator'] = 102;
    s['deck'].clear();
    s['opened'] = [1, 2, 0, 1];
    s['hands'] = [
      [0, 4],
      [2, 4],
      [2],
      [78, 2]
    ];
    expect(Rules(s).play(0, 'at', [4]), isNull);
    expect(s['scores'], [1, 10, 202, 103]);
    expect(s['winner'], 0);
  });
  test('left pickup and five pairs', () {
    final s = deal(false, Random(1))..['indicator'] = 102;
    final g = Rules(s);
    s['hands'][0] = [...List.generate(9, (i) => i), 12];
    s['drawn'] = false;
    s['piles'][3].add(9);
    expect(g.play(0, 'sol', []), isNull);
    expect(g.play(0, 'at', [12]), isNotNull);
    expect(g.play(0, 'iade', []), isNull);
    expect(g.play(0, 'sol', []), isNull);
    expect(g.play(0, 'çift', List.generate(10, (i) => i)), isNull);
    expect(s['groups'].length, 5);
  });
  testWidgets('101 preview, confirm and inspect table', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
        MaterialApp(home: Game(await SharedPreferences.getInstance())));
    await tester.tap(find.text('Oyuna başla'));
    await tester.pumpAndSettle();
    final dynamic state = tester.state(find.byType(Game));
    state.local['indicator'] = 102;
    state.local['hands'][0] = [
      18,
      20,
      22,
      24,
      44,
      46,
      48,
      50,
      70,
      72,
      74,
      76,
      0,
      2,
      6,
      8,
      14,
      28,
      32,
      66,
      82,
      92
    ];
    state.update(view(state.local, 0));
    expect(find.text('Nasıl açılır?'), findsNothing);
    expect(find.text('Taş at'), findsNothing);
    await tester.tap(find.text('Per bul'));
    await tester.pumpAndSettle();
    expect(find.text('162 puan'), findsOneWidget);
    expect(state.local['groups'], isEmpty);
    await tester.tap(find.text('Per aç'));
    await tester.pumpAndSettle();
    expect(state.local['opened'][0], 1);
    await tester.tap(find.text('AÇILAN PERLER'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Açılan perler'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  for (final size in [
    const Size(568, 320),
    const Size(915, 412),
    const Size(1024, 768)
  ]) {
    testWidgets('table $size', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
          MaterialApp(home: Game(await SharedPreferences.getInstance())));
      await tester.tap(find.text('Oyuna başla'));
      await tester.pumpAndSettle();
      expect(find.byType(Draggable<int>), findsNWidgets(22));
      await tester.tap(find.byTooltip('Masa rengi'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Çık'));
      await tester.pumpAndSettle();
      expect(find.text('Safir masa'), findsOneWidget);
      await tester.tap(find.text('Arkadaşlarla'));
      await tester.pumpAndSettle();
      expect(find.text('Masa kur'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Botlarla oyna'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Klasik Okey'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Oyuna başla'));
      await tester.pumpAndSettle();
      expect(find.byType(Draggable<int>), findsNWidgets(15));
      final tiles = find.byType(Draggable<int>);
      final first = tester.widget<Draggable<int>>(tiles.first).data;
      await tester.drag(tiles.first,
          tester.getCenter(tiles.at(1)) - tester.getCenter(tiles.first));
      await tester.pumpAndSettle();
      expect(tester.widget<Draggable<int>>(tiles.at(1)).data, first);
      await tester.drag(tiles.first,
          tester.getCenter(find.text('At')) - tester.getCenter(tiles.first));
      await tester.pump();
      expect(tiles, findsNWidgets(14));
      expect(find.text('Per bul'), findsNothing);
      expect(find.text('Çift bul'), findsNothing);
      for (int i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 600));
      }
      final from = find.textContaining('Çek  •');
      await tester.drag(
          from, tester.getCenter(tiles.first) - tester.getCenter(from));
      await tester.pumpAndSettle();
      expect(tiles, findsNWidgets(15));
      expect(tester.takeException(), isNull);
    });
  }
}
