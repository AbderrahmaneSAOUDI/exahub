import 'package:ExaHub/app/liquid_glass.dart';
import 'package:ExaHub/app/theme.dart';
import 'package:ExaHub/features/catalog/data/catalog_service.dart';
import 'package:ExaHub/features/catalog/models/catalog.dart';
import 'package:ExaHub/features/catalog/presentation/admin_screen.dart';
import 'package:ExaHub/features/catalog/presentation/browse_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('LiquidGlassSegmentedControl changes selected option', (
    tester,
  ) async {
    final value = ValueNotifier<ThemeMode>(ThemeMode.system);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.light),
        home: Scaffold(
          body: Center(
            child: ValueListenableBuilder<ThemeMode>(
              valueListenable: value,
              builder: (context, selected, _) =>
                  LiquidGlassSegmentedControl<ThemeMode>(
                    values: ThemeMode.values,
                    selected: selected,
                    label: (mode) => switch (mode) {
                      ThemeMode.system => 'System',
                      ThemeMode.light => 'Light',
                      ThemeMode.dark => 'Dark',
                    },
                    onChanged: (mode) => value.value = mode,
                  ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    expect(value.value, ThemeMode.dark);
    expect(find.bySemanticsLabel('Dark'), findsOneWidget);
    value.dispose();
  });

  testWidgets('Empty category displays compact text inside ModulePage', (
    tester,
  ) async {
    const module = Module(
      id: 'm-empty',
      name: 'Algebra and Analysis',
      exams: [
        ExamItem(
          id: 'e1',
          title: 'Algebra and Analysis Cours',
          academicYear: '2024-2025',
          category: 'Cours',
          pdfUrl: 'https://example.com/a.pdf',
          sizeKb: 13,
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.dark),
        home: ModulePage(module: module, downloadService: PdfDownloadService()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('TD'));
    await tester.pumpAndSettle();

    expect(find.text('No materials in this category.'), findsOneWidget);
  });

  testWidgets('Module search expands and filters by title and academic year', (
    tester,
  ) async {
    const module = Module(
      id: 'search-module',
      name: 'Search fixture',
      exams: [
        ExamItem(
          id: 'search-exam',
          title: 'Linear algebra final',
          academicYear: '2025-2026',
          category: 'Cours',
          pdfUrl: 'https://example.com/linear.pdf',
          sizeKb: 10,
        ),
        ExamItem(
          id: 'search-other-year',
          title: 'Linear algebra final',
          academicYear: '2023-2024',
          category: 'Cours',
          pdfUrl: 'https://example.com/old-linear.pdf',
          sizeKb: 10,
        ),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.light),
        home: ModulePage(module: module, downloadService: PdfDownloadService()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Search documents'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '2025-2026');
    await tester.pumpAndSettle();

    expect(find.text('Linear algebra final'), findsOneWidget);
    expect(find.text('No materials match your search.'), findsNothing);
    await tester.enterText(find.byType(TextField), 'not present');
    await tester.pumpAndSettle();
    expect(find.text('No materials match your search.'), findsOneWidget);
  });

  testWidgets('Admin offers the authenticated web dashboard safely', (
    tester,
  ) async {
    Uri? launchedUri;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.dark),
        home: AdminScreen(
          launchDashboard: (uri) async {
            launchedUri = uri;
            return true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Open ExaHub Admin in browser'), findsOneWidget);
    expect(
      find.textContaining('This app does not ask for a GitHub token.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Open ExaHub Admin in browser'));
    await tester.pumpAndSettle();
    expect(launchedUri, exaHubAdminDashboardUri);
  });

  testWidgets('Admin reports when the system browser cannot open', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.dark),
        home: AdminScreen(launchDashboard: (_) async => false),
      ),
    );
    await tester.tap(find.text('Open ExaHub Admin in browser'));
    await tester.pumpAndSettle();

    expect(
      find.text('Could not open ExaHub Admin. Try again.'),
      findsOneWidget,
    );
  });

  testWidgets('LiquidGlassBottomSheet displays title, message, and actions', (
    tester,
  ) async {
    bool? result;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.dark),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: LiquidGlassButton(
                label: 'Open',
                onPressed: () async {
                  result = await showLiquidGlassBottomSheet<bool>(
                    context: context,
                    builder: (sheetContext) => LiquidGlassBottomSheet(
                      title: 'Delete material?',
                      message: 'Remove this material and its PDF files?',
                      destructiveTint: true,
                      actions: [
                        LiquidGlassButton(
                          label: 'Delete material',
                          style: LiquidGlassButtonStyle.destructive,
                          onPressed: () => Navigator.pop(sheetContext, true),
                        ),
                        LiquidGlassButton(
                          label: 'Cancel',
                          style: LiquidGlassButtonStyle.secondary,
                          onPressed: () => Navigator.pop(sheetContext, false),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.text('Delete material?'), findsOneWidget);
    await tester.tap(find.text('Delete material'));
    await tester.pumpAndSettle();

    expect(result, isTrue);
  });

  testWidgets('LiquidGlassBottomSheet skips motion when reduced motion is on', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final observer = _LastRouteObserver();

    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [observer],
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showLiquidGlassBottomSheet<void>(
                context: context,
                builder: (_) => const SizedBox(height: 100),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pump();
    expect(
      (observer.lastRoute as ModalRoute<dynamic>).transitionDuration,
      Duration.zero,
    );
  });
}

class _LastRouteObserver extends NavigatorObserver {
  Route<dynamic>? lastRoute;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    lastRoute = route;
    super.didPush(route, previousRoute);
  }
}
