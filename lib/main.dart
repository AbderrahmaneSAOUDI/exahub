import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'app/theme.dart';
import 'core/storage/retire_legacy_github_credentials.dart';
import 'features/admin/data/admin_auth_links.dart';
import 'features/catalog/presentation/admin_screen.dart';
import 'features/catalog/presentation/browse_screen.dart';
import 'features/updates/data/app_update_controller.dart';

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
  const ExaHubApp({super.key, this.authLinkCoordinator, this.updateController});

  final AdminAuthLinkCoordinator? authLinkCoordinator;
  final AppUpdateController? updateController;

  @override
  State<ExaHubApp> createState() => _ExaHubAppState();
}

class _ExaHubAppState extends State<ExaHubApp> with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  late final AdminAuthLinkCoordinator _authLinks =
      widget.authLinkCoordinator ?? AdminAuthLinkCoordinator();
  late final bool _ownsAuthLinks = widget.authLinkCoordinator == null;
  late final AppUpdateController _updateController =
      widget.updateController ?? AppUpdateController();
  late final bool _ownsUpdateController = widget.updateController == null;

  bool _disableAnimations = WidgetsBinding
      .instance
      .platformDispatcher
      .accessibilityFeatures
      .disableAnimations;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_authLinks.start(onNewRouteCallback: _openAdminForCallback));
    unawaited(_updateController.initialize());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_updateController.onAppResumed());
    }
  }

  void _openAdminForCallback(Uri uri) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final nav = _navigatorKey.currentState;
      if (nav == null) return;
      final pending = _authLinks.takePendingCallback() ?? uri;
      unawaited(
        nav.push(
          buildGlassRoute<void>(
            builder: (_) => AdminScreen(
              initialAuthCallback: pending,
              authLinks: _authLinks.callbacks,
              linkCoordinator: _authLinks,
            ),
          ),
        ),
      );
    });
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
    if (_ownsAuthLinks) _authLinks.dispose();
    if (_ownsUpdateController) _updateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
    valueListenable: appThemeMode,
    builder: (context, mode, _) => MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'ExaHub',
      debugShowCheckedModeBanner: false,
      themeMode: mode,
      themeAnimationDuration: _disableAnimations
          ? Duration.zero
          : ExaDurations.state,
      themeAnimationCurve: ExaMotionCurves.state,
      theme: buildAppTheme(Brightness.light),
      darkTheme: buildAppTheme(Brightness.dark),
      home: BrowseScreen(
        authLinkCoordinator: _authLinks,
        updateController: _updateController,
      ),
    ),
  );
}
