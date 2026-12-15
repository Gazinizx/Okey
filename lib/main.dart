import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'domain/game_mode.dart';
import 'ui/local_bot_table_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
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
        scaffoldBackgroundColor: const Color(0xFF100A06),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFE5B95F),
          brightness: Brightness.dark,
          surface: const Color(0xFF21150E),
        ),
        useMaterial3: true,
      ),
      home: const LocalBotTableScreen(mode: GameMode.okey101),
    );
  }
}
