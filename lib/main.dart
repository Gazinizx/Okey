import 'package:flutter/material.dart';

import 'data/supabase_config.dart';
import 'ui/okey_app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await OkeySupabaseConfig.initializeIfConfigured();
  runApp(const OkeyApp());
}

class OkeyApp extends StatelessWidget {
  const OkeyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Okey',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF081D19),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFD8B66A),
          brightness: Brightness.dark,
          surface: const Color(0xFF102A24),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF081D19),
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: false,
        ),
        cardTheme: CardThemeData(
          color: const Color(0xFF102A24),
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF0B211B),
          labelStyle: const TextStyle(color: Colors.white60, fontSize: 12),
          prefixIconColor: const Color(0xFFD8B66A),
          contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 16),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: const BorderSide(color: Colors.white12),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: const BorderSide(color: Color(0xFFD8B66A), width: 1.3),
          ),
        ),
        useMaterial3: true,
      ),
      home: const OkeyAppShell(),
    );
  }
}
