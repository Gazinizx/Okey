import 'package:flutter_test/flutter_test.dart';
import 'package:okey/main.dart';

void main() {
  testWidgets('shows Supabase setup requirement when credentials are absent', (tester) async {
    await tester.pumpWidget(const OkeyApp());

    expect(find.text('OKEY'), findsOneWidget);
    expect(find.textContaining('Supabase Project URL'), findsOneWidget);
  });
}
