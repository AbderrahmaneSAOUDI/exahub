import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ExaHub/app/catalog_tiles.dart';
import 'package:ExaHub/app/liquid_glass.dart';
import 'package:ExaHub/app/theme.dart';
import 'package:ExaHub/features/catalog/data/catalog_service.dart';
import 'package:ExaHub/features/catalog/models/catalog.dart';
import 'package:ExaHub/features/catalog/presentation/browse_screen.dart';
import 'package:ExaHub/features/catalog/presentation/pdf_viewer_screen.dart';
import 'package:ExaHub/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeCatalogService extends CatalogService {
  _FakeCatalogService(this._catalog);

  final Catalog _catalog;

  @override
  Future<Catalog> loadCachedCatalog() async => _catalog;

  @override
  Future<Catalog> loadCatalog() async => _catalog;
}

class _CountingDownloadService extends PdfDownloadService {
  _CountingDownloadService();

  int downloadCalls = 0;
  int solutionDownloadCalls = 0;
  final Map<String, Completer<({File exam, File? solution})>> pending = {};

  @override
  Future<File?> getLocalFileIfExists(ExamItem item) async => null;

  @override
  Future<File?> getLocalSolutionFileIfExists(ExamItem item) async => null;

  @override
  Future<({File exam, File? solution})> downloadWithSolution(
    ExamItem item, {
    required void Function(int received, int total) onProgress,
  }) {
    downloadCalls++;
    if (item.solutionUrl != null) solutionDownloadCalls++;
    final completer = pending[item.id];
    if (completer != null) return completer.future;
    return super.downloadWithSolution(item, onProgress: onProgress);
  }

  @override
  Future<File> download(
    ExamItem item, {
    required void Function(int received, int total) onProgress,
  }) {
    downloadCalls++;
    return super.download(item, onProgress: onProgress);
  }

  @override
  Future<File> downloadSolution(
    ExamItem item, {
    required void Function(int received, int total) onProgress,
  }) {
    solutionDownloadCalls++;
    return super.downloadSolution(item, onProgress: onProgress);
  }
}

void main() {
  testWidgets('ExaHub app shows clean title and appearance toggle button', (
    tester,
  ) async {
    appThemeMode.value = ThemeMode.system;
    await tester.pumpWidget(const ExaHubApp());

    expect(find.text('ExaHub'), findsOneWidget);
    expect(find.bySemanticsLabel('ExaHub app icon'), findsOneWidget);
    expect(find.text('University exam archive'), findsNothing);
    expect(find.byTooltip('Appearance: auto'), findsOneWidget);

    await tester.tap(find.byTooltip('Appearance: auto'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.byType(AnimatedSwitcher), findsWidgets);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byTooltip('Appearance: dark'), findsOneWidget);
    appThemeMode.value = ThemeMode.system;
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

  testWidgets(
    'BrowseScreen displays skeleton while loading and recovers on retry',
    (tester) async {
      final json = jsonDecode(
        File('assets/mock_catalog.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final catalog = Catalog.fromJson(json);
      var shouldFail = true;
      final gate = Completer<Catalog>();
      var firstRefresh = true;

      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(Brightness.dark),
          home: _DynamicBrowseHarness(
            loadCached: () async => catalog,
            load: () {
              if (firstRefresh) {
                firstRefresh = false;
                return gate.future;
              }
              if (shouldFail) throw const SocketException('Offline');
              return Future.value(catalog);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AcademicGridTile), findsOneWidget);
      await tester.tap(find.byTooltip('Refresh catalog'));
      await tester.pump();
      expect(find.byType(GlassSkeleton), findsOneWidget);
      expect(
        tester.widget<GlassSkeleton>(find.byType(GlassSkeleton)).isGrid,
        isTrue,
      );

      gate.completeError(const SocketException('Offline'));
      await tester.pumpAndSettle();

      expect(find.text("Couldn't load the catalog."), findsOneWidget);
      expect(find.text('Check your connection.'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);

      shouldFail = false;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();

      expect(find.text('كلية العلوم والتكنولوجيا - FST'), findsOneWidget);
    },
  );

  testWidgets(
    'BrowseScreen loads fresh data only when refresh button is clicked',
    (tester) async {
      final json = jsonDecode(
        File('assets/mock_catalog.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final catalog = Catalog.fromJson(json);
      var cachedLoads = 0;
      var networkLoads = 0;
      final service = _CallbackCatalogService(
        () async {
          networkLoads++;
          return catalog;
        },
        loadCached: () async {
          cachedLoads++;
          return catalog;
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(Brightness.light),
          home: BrowseScreen(catalogService: service),
        ),
      );
      await tester.pumpAndSettle();
      expect(cachedLoads, 1);
      expect(networkLoads, 0);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(networkLoads, 0);

      await tester.drag(find.byType(ListView), const Offset(0, 350));
      await tester.pumpAndSettle();
      expect(networkLoads, 0);

      await tester.tap(find.byTooltip('Refresh catalog'));
      await tester.pumpAndSettle();
      expect(networkLoads, 1);
    },
  );

  testWidgets(
    'ModulePage shows total size and allows up to 5 parallel downloads',
    (tester) async {
      final service = _CountingDownloadService();
      final exams = [
        for (var i = 1; i <= 6; i++)
          ExamItem(
            id: 'item-$i',
            title: 'Material $i',
            academicYear: '2025-2026',
            category: 'Cours',
            pdfUrl: 'https://example.invalid/$i.pdf',
            sizeKb: 100,
            solutionUrl: i == 1 ? 'https://example.invalid/$i-sol.pdf' : null,
            solutionSizeKb: i == 1 ? 50 : null,
          ),
      ];
      for (final item in exams) {
        service.pending[item.id] = Completer<({File exam, File? solution})>();
      }

      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(Brightness.dark),
          home: ModulePage(
            module: Module(id: 'm1', name: 'Parallel Module', exams: exams),
            downloadService: service,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('150 KB'), findsOneWidget);

      for (var i = 1; i <= 5; i++) {
        final target = find.text('Material $i');
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pump();
      }
      expect(service.downloadCalls, 5);
      expect(service.solutionDownloadCalls, 1);

      final sixth = find.text('Material 6');
      await tester.ensureVisible(sixth);
      await tester.tap(sixth);
      await tester.pump();
      expect(service.downloadCalls, 5);
      expect(
        find.text('You can download up to 5 materials at the same time.'),
        findsOneWidget,
      );

      for (final item in exams.take(5)) {
        service.pending[item.id]!.complete((
          exam: File('/tmp/${item.id}.pdf'),
          solution: item.solutionUrl != null
              ? File('/tmp/${item.id}_solution.pdf')
              : null,
        ));
      }
      await tester.pumpAndSettle();
      expect(find.byType(PdfViewerScreen), findsNothing);
    },
  );

  testWidgets(
    'PdfViewerScreen switches solution instantly without page counter or divider',
    (tester) async {
      final downloads = _CountingDownloadService();
      const item = ExamItem(
        id: 'e1',
        title: 'Algebra Final',
        academicYear: '2025-2026',
        category: 'Cours',
        pdfUrl: 'https://example.invalid/e1.pdf',
        sizeKb: 20,
        solutionUrl: 'https://example.invalid/e1_solution.pdf',
        solutionSizeKb: 30,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(Brightness.light),
          home: PdfViewerScreen(
            item: item,
            initialFile: File('/tmp/e1.pdf'),
            initialSolutionFile: File('/tmp/e1_solution.pdf'),
            downloadService: downloads,
            customPdfBuilder: (_) => const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(Divider), findsNothing);
      expect(find.text('1 / 1'), findsNothing);
      expect(find.text('—'), findsNothing);
      expect(find.text('Cours · Offline · 20 KB'), findsOneWidget);

      await tester.tap(find.text('Solution'));
      await tester.pump();
      expect(find.text('Solution · Offline · 30 KB'), findsOneWidget);
      expect(downloads.downloadCalls, 0);
      expect(downloads.solutionDownloadCalls, 0);
    },
  );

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
      expect(find.text('Semester 2'), findsOneWidget);
      expect(find.textContaining('1 module'), findsNothing);
      expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);
      expect(find.byIcon(Icons.chevron_left_rounded), findsNothing);
      expect(find.text('Algebra and Analysis').first, findsOneWidget);

      await tester.tap(find.text('Semester 2'));
      await tester.pumpAndSettle();
      expect(find.text('Algebra and Analysis').first, findsOneWidget);

      await tester.tap(find.text('Semester 1'));
      await tester.pumpAndSettle();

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
  const _DynamicBrowseHarness({required this.load, this.loadCached});
  final Future<Catalog> Function() load;
  final Future<Catalog> Function()? loadCached;

  @override
  State<_DynamicBrowseHarness> createState() => _DynamicBrowseHarnessState();
}

class _DynamicBrowseHarnessState extends State<_DynamicBrowseHarness> {
  late final _service = _CallbackCatalogService(
    widget.load,
    loadCached: widget.loadCached,
  );

  @override
  Widget build(BuildContext context) => BrowseScreen(catalogService: _service);
}

class _CallbackCatalogService extends CatalogService {
  _CallbackCatalogService(this._load, {this._loadCached});
  final Future<Catalog> Function() _load;
  final Future<Catalog> Function()? _loadCached;

  @override
  Future<Catalog> loadCachedCatalog() => (_loadCached ?? _load)();

  @override
  Future<Catalog> loadCatalog() => _load();
}
