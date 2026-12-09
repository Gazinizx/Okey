import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:okey/ui/widgets/okey_two_row_rack.dart';

void main() {
  testWidgets('renders every tile across two rows', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: OkeyTwoRowRack<int>(
            items: List<int>.generate(14, (index) => index),
            itemKey: (item) => item.toString(),
            tileWidth: 40,
            rowHeight: 60,
            itemBuilder: (context, item, index) => Container(
              width: 36,
              height: 52,
              alignment: Alignment.center,
              color: Colors.white,
              child: Text('$item'),
            ),
            onReorder: (_, __) {},
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    for (var tile = 0; tile < 14; tile++) {
      expect(find.text('$tile'), findsOneWidget);
    }
    final rackSize = tester.getSize(find.byType(OkeyTwoRowRack<int>));
    expect(rackSize.height, greaterThanOrEqualTo(120));
  });

  testWidgets('keeps a classic 14-tile hand on one horizontal row', (tester) async {
    tester.view.physicalSize = const Size(1000, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: OkeyTwoRowRack<int>(
            items: List<int>.generate(14, (index) => index),
            itemKey: (item) => item.toString(),
            maxPerRow: 14,
            tileWidth: 40,
            rowHeight: 62,
            itemBuilder: (context, item, index) => SizedBox(
              width: 36,
              height: 58,
              child: Center(child: Text('$item')),
            ),
            onReorder: (_, __) {},
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    final rackSize = tester.getSize(find.byType(OkeyTwoRowRack<int>));
    expect(rackSize.height, 62);
    for (var tile = 0; tile < 14; tile++) {
      expect(find.text('$tile'), findsOneWidget);
    }
  });

  testWidgets('fits a 22-tile 101 hand into two compact rows', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: OkeyTwoRowRack<int>(
            items: List<int>.generate(22, (index) => index),
            itemKey: (item) => item.toString(),
            maxPerRow: 11,
            tileWidth: 34,
            rowHeight: 52,
            itemBuilder: (context, item, index) => SizedBox(
              width: 30,
              height: 50,
              child: Center(child: Text('$item')),
            ),
            onReorder: (_, __) {},
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    final rackSize = tester.getSize(find.byType(OkeyTwoRowRack<int>));
    expect(rackSize.height, 106);
    for (var tile = 0; tile < 22; tile++) {
      expect(find.text('$tile'), findsOneWidget);
    }
  });

  testWidgets('allows moving a tile from the first row to the second row', (tester) async {
    final items = List<int>.generate(10, (index) => index);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: OkeyTwoRowRack<int>(
            items: items,
            itemKey: (item) => item.toString(),
            tileWidth: 40,
            rowHeight: 60,
            itemBuilder: (context, item, index) => Container(
              width: 36,
              height: 52,
              alignment: Alignment.center,
              color: Colors.white,
              child: Text('$item'),
            ),
            onReorder: (from, to) {
              final moved = items.removeAt(from);
              items.insert(to, moved);
            },
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    final source = tester.getCenter(find.text('0'));
    final target = tester.getCenter(find.text('9'));
    final gesture = await tester.startGesture(source);
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveTo(target);
    await tester.pump(const Duration(milliseconds: 100));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(items.first, 1);
    expect(items.last, 0);
  });
}
