import 'package:okey_game/drag.dart';
import 'package:okey_game/turn.dart';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:okey_game/main.dart';
import 'package:okey_game/rules.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('background moves are isolated and keep turn order', () async {
    for (final classic in [true, false]) {
      final first = deal(classic, Random(19));
      final int tile = first['hands'][0].first;
      var result = await backgroundTurn((state: first, discard: tile));
      expect(first['turn'], 0);
      expect(result.error, isNull);
      for (int p = 1; p < 4; p++) {
        expect(result.state['turn'], p);
        result = await backgroundTurn((state: result.state, discard: null));
        expect(result.error, isNull);
      }
      expect(result.state['turn'], 0);
      expect(result.state['drawn'], isFalse);
    }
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
        [0] = [0, 6, 18, 44, 2, 8, 20, 46, 4, 10, 22, 48, 60, 24, 50];
    state.slots.fillRange(0, state.slots.length, null);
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
            find.byWidgetPredicate((w) => w is DragPiece<int> && w.data == id));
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
    expect(find.text('5 puan'), findsNothing);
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
    state.slots.fillRange(0, state.slots.length, null);
    state.update(view(state.local, 0));
    await tester.tap(find.byTooltip("Masa rengi"));
    await tester.pumpAndSettle();
    expect(find.text('Nasıl açılır?'), findsNothing);
    expect(find.text('Taş at'), findsNothing);
    for (final text in ['Per bul', 'Çift bul']) {
      expect(find.text(text), findsNothing);
    }
    expect(find.text('DİZ'), findsNothing);
    expect(find.text('3 per'), findsNothing);
    Finder tile(int id) =>
        find.byWidgetPredicate((w) => w is DragPiece<int> && w.data == id);
    for (final id in [0, 6, 14]) {
      await tester.tap(tile(id));
      await tester.pump();
    }
    await tester.tap(find.text('Per yap'));
    await tester.pumpAndSettle();
    expect(find.text('Geçersiz per'), findsOneWidget);
    await tester.tap(find.text('Temizle'));
    await tester.pumpAndSettle();
    await tester.tap(tile(20));
    await tester.pumpAndSettle();
    expect(state.selected, {20});
    expect(find.text('138 puan'), findsNothing);
    await tester.tap(tile(20));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Per aç'));
    await tester.pumpAndSettle();
    expect(state.local['groups'], isEmpty);
    state.slots.fillRange(0, 32, null);
    state.slots.setRange(
        0, 14, [18, 20, 22, 24, null, 44, 46, 48, 50, null, 70, 72, 74, 76]);
    state.slots.setRange(16, 26, [0, 2, 6, 8, 14, 28, 32, 66, 82, 92]);
    state.repaint(() => state.status = '');
    await tester.pumpAndSettle();
    expect(find.text('138 puan'), findsOneWidget);
    expect(find.text('3 per'), findsOneWidget);
    await tester.tap(tile(20));
    await tester.pumpAndSettle();
    expect(state.selected, {18, 20, 22, 24});
    final origin = tester.getCenter(tile(18));
    final step = tester.getCenter(tile(20)) - origin;
    await tester.drag(
        tile(20), tester.getCenter(tile(82)) - tester.getCenter(tile(20)));
    await tester.pumpAndSettle();
    expect(state.slots.sublist(23, 27), [18, 20, 22, 24]);
    expect(state.slots.sublist(27, 30), [66, 82, 92]);
    expect(find.text('92 puan'), findsOneWidget);
    expect(state.selected, isEmpty);
    for (final (i, id) in [18, 20, 22, 24].indexed) {
      await tester.drag(
          tile(id), origin + step * i.toDouble() - tester.getCenter(tile(id)));
      await tester.pumpAndSettle();
    }
    expect(find.text('138 puan'), findsOneWidget);
    expect(state.selected, isEmpty);
    expect(state.local['groups'], isEmpty);
    await tester.tap(find.text('Per aç'));
    await tester.pumpAndSettle();
    expect(state.local['opened'][0], 1);
    await tester.tap(find.text('AÇILAN PERLER'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Açılan perler'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('16 columns, no assistance and separate pair grid', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.pumpWidget(
        MaterialApp(home: Game(await SharedPreferences.getInstance())));
    await t.tap(find.text('Oyuna başla'));
    await t.pumpAndSettle();
    final dynamic st = t.state(find.byType(Game));
    final before = List<int>.from(st.hand);
    expect(st.slots.length, 32);
    for (final key in ['SERİ', 'ÇİFT']) {
      expect(find.text(key), findsNothing);
      await t.pumpAndSettle();
      expect((st.slots as List<int?>).nonNulls, unorderedEquals(before));
      expect(st.local['groups'], isEmpty);
    }
    st.local['indicator'] = 102;
    st.local['hands'][0] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 12];
    st.slots.fillRange(0, 32, null);
    st.repaint(() => st.update(view(st.local, 0)));
    await t.pumpAndSettle();
    for (int i = 0; i < 10; i += 2) {
      for (final id in [i, i + 1]) {
        await t.tap(
            find.byWidgetPredicate((w) => w is DragPiece<int> && w.data == id));
        await t.pumpAndSettle();
      }
      await t.tap(find.text('Çift yap'));
      await t.pumpAndSettle();
    }
    await t.tap(find.text('Çift aç'));
    await t.pumpAndSettle();
    expect(st.local['opened'][0], 2);
    for (final key in ['pair-grid', 'run-grid']) {
      expect(
          find.descendant(
              of: find.byKey(ValueKey(key)), matching: find.text('3')),
          key == 'pair-grid' ? findsNWidgets(2) : findsNothing);
    }
    expect(find.text('14 puan'), findsNothing);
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
      await tester.pumpWidget(MaterialApp(
          home: Game(await SharedPreferences.getInstance(),
              runTurn: (job) async => evaluateTurn(job))));
      await tester.tap(find.text('Oyuna başla'));
      await tester.pumpAndSettle();
      expect(find.byType(DragPiece<int>), findsNWidgets(22));
      await tester.tap(find.byTooltip('Masa rengi'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Çık'));
      await tester.pumpAndSettle();
      expect(find.text('Yakut masa'), findsOneWidget);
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
      expect(find.byType(DragPiece<int>), findsNWidgets(15));
      final tiles = find.byType(DragPiece<int>);
      final first = tester.widget<DragPiece<int>>(tiles.first).data;
      await tester.drag(tiles.first,
          tester.getCenter(tiles.at(1)) - tester.getCenter(tiles.first));
      await tester.pumpAndSettle();
      expect(tester.widget<DragPiece<int>>(tiles.at(1)).data, first);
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
