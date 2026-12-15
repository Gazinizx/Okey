import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:okey/main.dart';

void main() {
  testWidgets('launches directly into the four-player 101 Okey table', (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const OkeyApp());
    await tester.pump();

    expect(find.text('SIRA SİZDE'), findsOneWidget);
    expect(find.text('MELİS'), findsOneWidget);
    expect(find.text('EMRE'), findsOneWidget);
    expect(find.text('SENA'), findsOneWidget);
    expect(find.text('GAZİ'), findsOneWidget);
    expect(find.text('SERİ DİZ'), findsOneWidget);
    expect(find.text('ÇİFT DİZ'), findsOneWidget);
    expect(find.text('E-posta adresi'), findsNothing);
    expect(find.text('MASAYA GİRİŞ YAP'), findsNothing);
  });
}
