import 'dart:io';

import 'package:flutter/material.dart';

import 'data/dns_fallback.dart';

import 'data/supabase_config.dart';
import 'ui/okey_app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = OkeyDnsHttpOverrides();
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
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF102A24),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        ),
        useMaterial3: true,
      ),
      home: const OkeyAppShell(),
    );
  }
}
