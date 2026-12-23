import 'package:okey_game/drag.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:okey_game/main.dart';

void main() {
  testWidgets('continuous drag across the rack', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(820, 400);
    addTearDown(t.view.reset);
    await t.pumpWidget(
        MaterialApp(home: Game(await SharedPreferences.getInstance())));
    await t.tap(find.text('Oyuna başla'));
    await t.pumpAndSettle();
    final tiles = find.byType(DragPiece<int>);
    final id = t.widget<DragPiece<int>>(tiles.first).data;
    final start = t.getCenter(tiles.first);
    final end = t.getCenter(tiles.at(14));
    final g = await t.startGesture(start);
    await g.moveTo(start + const Offset(45, 0));
    await t.pumpAndSettle();
    int builds = 0;
    final previous = debugOnRebuildDirtyWidget;
    debugOnRebuildDirtyWidget = (_, __) => builds++;
    try {
      for (int i = 1; i <= 90; i++) {
        await g.moveTo(Offset.lerp(start + const Offset(45, 0), end, i / 90)!);
        await t.pump(const Duration(milliseconds: 8));
      }
    } finally {
      debugOnRebuildDirtyWidget = previous;
    }
    debugPrint('90 updates: $builds builds');
    // A second finger must not steal the active drag.
    final second = await t.startGesture(end);
    await second.moveTo(start);
    await second.up();
    await g.cancel();
    await t.pump();
    expect(t.widget<DragPiece<int>>(tiles.first).data, id);
    // Grab again while the cancelled tile is still returning.
    final next = await t.startGesture(start);
    await next.moveTo(t.getCenter(tiles.at(15)));
    await next.up();
    await t.pumpAndSettle();
    expect(builds, 0);
    expect(t.widget<DragPiece<int>>(tiles.at(15)).data, id);
  });
}
