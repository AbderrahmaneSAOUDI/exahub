import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'app/theme.dart';
import 'core/storage/retire_legacy_github_credentials.dart';
import 'features/catalog/presentation/browse_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  await loadThemeMode();
  try {
    const storage = FlutterSecureStorage();
    await retireLegacyGitHubCredentials(
      deleteKey: (key) => storage.delete(key: key),
    );
  } on Object {
    debugPrint('Legacy GitHub credential cleanup could not finish.');
  }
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
