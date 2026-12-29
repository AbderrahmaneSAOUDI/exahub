import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'app/theme.dart';
import 'features/catalog/presentation/browse_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  await loadThemeMode();
  runApp(const ExaHubApp());
}

class ExaHubApp extends StatelessWidget {
  const ExaHubApp({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
    valueListenable: appThemeMode,
    builder: (context, mode, _) => MaterialApp(
      title: 'ExaHub',
      debugShowCheckedModeBanner: false,
      themeMode: mode,
      theme: buildAppTheme(Brightness.light),
      darkTheme: buildAppTheme(Brightness.dark),
      home: const BrowseScreen(),
    ),
  );
}
