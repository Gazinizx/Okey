import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:okey/main.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/shared_preferences'),
      (call) async {
        if (call.method == 'getAll') return <String, Object>{};
        return null;
      },
    );

    await Supabase.initialize(
      url: 'https://mihwdxastexyvlnjwury.supabase.co',
      anonKey: 'sb_publishable_gAZMGjq0VwXu2HbPivn5Rw_OH5Q_M0G',
    );
  });

  testWidgets('shows the Okey sign-in screen when signed out', (tester) async {
    await tester.pumpWidget(const OkeyApp());
    await tester.pump();

    expect(find.text('OKEY'), findsOneWidget);
    expect(find.text('E-posta adresi'), findsOneWidget);
    expect(find.text('Şifre'), findsOneWidget);
    expect(find.text('MASAYA GİRİŞ YAP'), findsOneWidget);
    expect(find.text('ROBOTLARLA ANTRENMAN YAP'), findsOneWidget);
  });
}
