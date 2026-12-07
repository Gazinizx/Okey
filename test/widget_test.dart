import 'package:flutter_test/flutter_test.dart';
import 'package:okey/main.dart';

void main() {
  testWidgets('lobby presents both Okey game modes', (tester) async {
    await tester.pumpWidget(const OkeyApp());

    expect(find.text('OKEY'), findsOneWidget);
    expect(find.text('Klasik Okey'), findsOneWidget);
    expect(find.text('101 Okey'), findsOneWidget);
    expect(find.text('Sanal Çip Bakiyesi'), findsOneWidget);
  });
}
