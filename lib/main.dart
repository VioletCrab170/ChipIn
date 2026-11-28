import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/profile.dart';
import 'core/theme.dart';
import 'ui/screens/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final profile = await Profile.load();
  runApp(ChipInApp(profile: profile));
}

class ChipInApp extends StatelessWidget {
  const ChipInApp({super.key, required this.profile});

  final Profile profile;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ChipIn',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: ThemeMode.system,
      home: HomeScreen(profile: profile),
    );
  }
}
