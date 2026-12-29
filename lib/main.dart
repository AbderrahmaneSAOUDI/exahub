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

class ExaHubApp extends StatefulWidget {
  const ExaHubApp({super.key});

  @override
  State<ExaHubApp> createState() => _ExaHubAppState();
}

class _ExaHubAppState extends State<ExaHubApp> with WidgetsBindingObserver {
  bool _disableAnimations = WidgetsBinding
      .instance
      .platformDispatcher
      .accessibilityFeatures
      .disableAnimations;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAccessibilityFeatures() {
    final disableAnimations = WidgetsBinding
        .instance
        .platformDispatcher
        .accessibilityFeatures
        .disableAnimations;
    if (disableAnimations != _disableAnimations) {
      setState(() => _disableAnimations = disableAnimations);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
    valueListenable: appThemeMode,
    builder: (context, mode, _) => MaterialApp(
      title: 'ExaHub',
      debugShowCheckedModeBanner: false,
      themeMode: mode,
      themeAnimationDuration: _disableAnimations
          ? Duration.zero
          : ExaDurations.state,
      themeAnimationCurve: ExaMotionCurves.state,
      theme: buildAppTheme(Brightness.light),
      darkTheme: buildAppTheme(Brightness.dark),
      home: const BrowseScreen(),
    ),
  );
}
