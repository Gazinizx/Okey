import 'package:okey_game/rules.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:okey_game/main.dart';
import 'package:okey_game/drag.dart';

void main() {
  testWidgets('rack lift and insertion cost', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(820, 400);
    addTearDown(t.view.reset);
    final key = GlobalKey();
    await t.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(home: Game(await SharedPreferences.getInstance()))));
    await t.tap(find.text('Oyuna başla'));
    await t.pumpAndSettle();
    final dynamic state = t.state(find.byType(Game));
    state.local['indicator'] = 102;
    state.local['hands'][0] = List<int>.generate(22, (i) => i * 4);
    state.slots.fillRange(0, state.slots.length, null);
    state.update(view(state.local, 0));
    await t.tap(find.byTooltip('Masa rengi'));
    await t.pumpAndSettle();
    final tiles = find.byType(DragPiece<int>);
    final id = t.widget<DragPiece<int>>(tiles.first).data;
    final start = t.getCenter(tiles.first);
    final end = t.getCenter(tiles.at(14));
    final g = await t.startGesture(start);
    int count = 0;
    final old = debugOnRebuildDirtyWidget;
    debugOnRebuildDirtyWidget = (_, __) => count++;
    addTearDown(() => debugOnRebuildDirtyWidget = old);
    await g.moveTo(start + const Offset(10, 0));
    await t.pumpAndSettle();
    final feedback = find
        .descendant(of: find.byType(Flow), matching: find.byType(Container))
        .first;
    expect((t.getCenter(feedback) - start).distance, lessThan(12));
    final lift = count;
    debugPrint('lift $lift');
    final boundary =
        key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final times = <int>[];
    for (int i = 1; i <= 16; i++) {
      await g.moveTo(Offset.lerp(start, end, i / 16)!);
      await t.pump(const Duration(milliseconds: 8));
      if (i >= 2) {
        final point = Offset.lerp(start, end, i / 16)!;
        expect(
            (t.getCenter(feedback) - point - const Offset(0, -17 * 400 / 576))
                .distance,
            lessThan(.01));
      }
      if (const bool.fromEnvironment('RASTER')) {
        await t.runAsync(() async {
          final sw = Stopwatch()..start();
          final img = await boundary.toImage(pixelRatio: 2.5);
          times.add(sw.elapsedMicroseconds);
          img.dispose();
        });
      }
    }
    if (times.isNotEmpty) {
      times.sort();
      debugPrint('snapshot us $times');
    }
    count = 0;
    await g.up();
    await t.pumpAndSettle();
    debugPrint('drop $count');
    expect(lift, lessThan(20));
    expect(count, lessThan(60));
    expect(t.widget<DragPiece<int>>(tiles.at(14)).data, id);
    expect(state.slots.take(16).toList(),
        [for (int i = 1; i <= 14; i++) i * 4, id, 60]);
    expect(t.getCenter(tiles.at(14)), end);
    final stable = t.widget(tiles.at(10));
    await t.tap(tiles.first);
    await t.pumpAndSettle();
    expect(t.widget(tiles.at(10)), same(stable));
    expect(t.takeException(), isNull);
  });
}
