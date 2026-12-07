import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens/main_shell.dart';
import 'state/providers.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(
    ProviderScope(
      overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
      child: const AskSkinApp(),
    ),
  );
}

class AskSkinApp extends StatelessWidget {
  const AskSkinApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'AskSkin',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    home: const MainShell(),
  );
}
