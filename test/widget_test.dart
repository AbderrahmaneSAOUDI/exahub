import 'dart:convert';
import 'dart:io';

import 'package:ExaHub/app/theme.dart';
import 'package:ExaHub/features/catalog/data/catalog_service.dart';
import 'package:ExaHub/features/catalog/models/catalog.dart';
import 'package:ExaHub/features/catalog/presentation/browse_screen.dart';
import 'package:ExaHub/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeCatalogService extends CatalogService {
  _FakeCatalogService(this._catalog);

  final Catalog _catalog;

  @override
  Future<Catalog> loadCatalog() async => _catalog;
}

void main() {
  testWidgets('ExaHub app shows clean title without marketing subtitle', (
    tester,
  ) async {
    await tester.pumpWidget(const ExaHubApp());

    expect(find.text('ExaHub'), findsOneWidget);
    expect(find.text('University exam archive'), findsNothing);
    expect(find.byTooltip('Appearance'), findsOneWidget);
  });

  testWidgets('theme transitions follow reduced-motion setting changes', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    await tester.pumpWidget(const ExaHubApp());
    var app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeAnimationDuration, Duration.zero);

    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures();
    await tester.pump();
    app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeAnimationDuration, ExaDurations.state);
  });

  testWidgets('BrowseScreen displays error state and recovers on retry', (
    tester,
  ) async {
    final json = jsonDecode(
      File('assets/mock_catalog.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final catalog = Catalog.fromJson(json);
    var shouldFail = true;

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.dark),
        home: _DynamicBrowseHarness(
          load: () async {
            if (shouldFail) throw const SocketException('Offline');
            return catalog;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text("Couldn't load the catalog."), findsOneWidget);
    expect(find.text('Check your connection.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);

    shouldFail = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.text('كلية العلوم والتكنولوجيا - FST'), findsOneWidget);
  });

  testWidgets('BrowseScreen refreshes catalog after app resume and pull', (
    tester,
  ) async {
    final json = jsonDecode(
      File('assets/mock_catalog.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final catalog = Catalog.fromJson(json);
    var loads = 0;
    final service = _CallbackCatalogService(() async {
      loads++;
      return catalog;
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.light),
        home: BrowseScreen(catalogService: service),
      ),
    );
    await tester.pumpAndSettle();
    expect(loads, 1);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(loads, 2);

    await tester.tap(find.byTooltip('Refresh catalog'));
    await tester.pumpAndSettle();
    expect(loads, 3);

    await tester.drag(find.byType(ListView), const Offset(0, 350));
    await tester.pumpAndSettle();
    expect(loads, 4);
  });

  testWidgets('ModulePage replaces visible catalog data after app resume', (
    tester,
  ) async {
    const originalModule = Module(
      id: 'test-module',
      name: 'Test module',
      exams: [
        ExamItem(
          id: 'test-document',
          title: 'Old acceptance title',
          academicYear: '2025-2026',
          category: 'Cours',
          pdfUrl: 'https://example.invalid/test.pdf',
          sizeKb: 1,
        ),
      ],
    );
    const updatedModule = Module(
      id: 'test-module',
      name: 'Test module',
      exams: [
        ExamItem(
          id: 'test-document',
          title: 'New acceptance title',
          academicYear: '2025-2026',
          category: 'Cours',
          pdfUrl: 'https://example.invalid/test.pdf',
          sizeKb: 1,
        ),
      ],
    );
    final updatedCatalog = Catalog(
      faculties: [
        Faculty(
          id: 'fst',
          name: 'FST',
          departments: [
            Department(
              id: 'mi',
              name: 'MI',
              years: [
                YearLevel(
                  id: 'l1',
                  name: 'L1',
                  semesters: [
                    Semester(
                      id: 's1',
                      name: 'S1',
                      modules: const [updatedModule],
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    );

    var loads = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.dark),
        home: ModulePage(
          module: originalModule,
          catalogService: _CallbackCatalogService(() async {
            loads++;
            return updatedCatalog;
          }),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Old acceptance title'), findsOneWidget);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(loads, 1);
    expect(find.text('New acceptance title'), findsOneWidget);
    expect(find.text('Old acceptance title'), findsNothing);

    await tester.tap(find.byTooltip('Refresh catalog'));
    await tester.pumpAndSettle();
    expect(loads, 2);
  });

  testWidgets(
    'BrowseScreen navigates faculty, department, year, semester, module',
    (tester) async {
      final json = jsonDecode(
        File('assets/mock_catalog.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final catalog = Catalog.fromJson(json);

      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(Brightness.light),
          home: BrowseScreen(catalogService: _FakeCatalogService(catalog)),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('كلية العلوم والتكنولوجيا - FST'));
      await tester.pumpAndSettle();
      expect(find.text('قسم الرياضيات والإعلام الآلي - MI'), findsOneWidget);

      await tester.tap(find.text('قسم الرياضيات والإعلام الآلي - MI'));
      await tester.pumpAndSettle();
      expect(find.text('First year'), findsOneWidget);
      expect(find.text('Second year'), findsOneWidget);
      expect(find.text('Third year'), findsOneWidget);

      await tester.tap(find.text('First year'));
      await tester.pumpAndSettle();
      expect(find.text('Semester 1'), findsOneWidget);
      expect(find.text('Algebra and Analysis').first, findsOneWidget);

      await tester.tap(find.text('Algebra and Analysis').first);
      await tester.pumpAndSettle();
      expect(find.text('Cours'), findsOneWidget);
      expect(find.text('TD'), findsOneWidget);
      expect(find.text('TP'), findsOneWidget);
      expect(find.text('Algebra and Analysis Cours'), findsOneWidget);
    },
  );

  testWidgets('Narrow viewport RTL large text renders without overflow', (
    tester,
  ) async {
    final json = jsonDecode(
      File('assets/mock_catalog.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final catalog = Catalog.fromJson(json);

    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.light),
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 720),
            textScaler: TextScaler.linear(1.4),
          ),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: BrowseScreen(catalogService: _FakeCatalogService(catalog)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('كلية العلوم والتكنولوجيا - FST'), findsOneWidget);
  });
}

class _DynamicBrowseHarness extends StatefulWidget {
  const _DynamicBrowseHarness({required this.load});
  final Future<Catalog> Function() load;

  @override
  State<_DynamicBrowseHarness> createState() => _DynamicBrowseHarnessState();
}

class _DynamicBrowseHarnessState extends State<_DynamicBrowseHarness> {
  late final _service = _CallbackCatalogService(widget.load);

  @override
  Widget build(BuildContext context) => BrowseScreen(catalogService: _service);
}

class _CallbackCatalogService extends CatalogService {
  _CallbackCatalogService(this._load);
  final Future<Catalog> Function() _load;

  @override
  Future<Catalog> loadCatalog() => _load();
}
