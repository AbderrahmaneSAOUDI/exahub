import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:ExaHub/app/catalog_tiles.dart';
import 'package:ExaHub/app/liquid_glass.dart';
import 'package:ExaHub/app/theme.dart';
import 'package:ExaHub/features/catalog/data/catalog_service.dart';
import 'package:ExaHub/features/catalog/data/github_catalog_service.dart';
import 'package:ExaHub/features/catalog/models/catalog.dart';
import 'package:ExaHub/features/catalog/presentation/admin_screen.dart';
import 'package:ExaHub/features/catalog/presentation/browse_screen.dart';
import 'package:ExaHub/features/catalog/presentation/pdf_viewer_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _outputDir = 'artifacts/liquid-glass-redesign';

Future<void> _loadFonts() async {
  final googleSans = FontLoader('Google Sans');
  for (final path in const [
    'assets/fonts/GoogleSans-Regular.woff2',
    'assets/fonts/GoogleSans-Medium.woff2',
    'assets/fonts/GoogleSans-Bold.woff2',
    'assets/fonts/GoogleSans-Italic.woff2',
    'assets/fonts/GoogleSans-MediumItalic.woff2',
    'assets/fonts/GoogleSans-BoldItalic.woff2',
  ]) {
    final bytes = File(path).readAsBytesSync();
    googleSans.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await googleSans.load();

  const iconFontPath =
      '/home/saoudi26/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
  if (File(iconFontPath).existsSync()) {
    final icons = FontLoader('MaterialIcons');
    icons.addFont(
      Future.value(ByteData.sublistView(File(iconFontPath).readAsBytesSync())),
    );
    await icons.load();
  }
}

class _StubCatalogService extends CatalogService {
  _StubCatalogService({this.catalog, this.pending = false, this.fail = false});

  final Catalog? catalog;
  final bool pending;
  final bool fail;

  @override
  Future<Catalog> loadCatalog() async {
    if (pending) return Completer<Catalog>().future;
    if (fail) throw const SocketException('Offline');
    return catalog!;
  }
}

class _StubGitHubService extends GitHubCatalogService {
  @override
  Future<String?> get token async => '••••••••••••••';

  @override
  Future<String> get owner async => 'AbderrahmaneSAOUDI';

  @override
  Future<String> get repo async => 'exahub-data';

  @override
  Future<String> get branch async => 'main';
}

Future<void> _captureWidget(
  WidgetTester tester,
  String filename,
  Brightness brightness,
  Widget child, {
  bool pushed = false,
  Future<void> Function(WidgetTester)? afterPump,
}) async {
  const logicalSize = Size(390, 844);
  const dpr = 2.0;
  tester.view.physicalSize = logicalSize * dpr;
  tester.view.devicePixelRatio = dpr;
  final boundaryKey = GlobalKey();
  final wrapped = MediaQuery(
    data: const MediaQueryData(
      size: logicalSize,
      devicePixelRatio: dpr,
      padding: EdgeInsets.only(top: 44, bottom: 24),
      disableAnimations: true,
    ),
    child: child,
  );

  await tester.pumpWidget(
    RepaintBoundary(
      key: boundaryKey,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(brightness),
        home: pushed ? const SizedBox.shrink() : wrapped,
        builder: (context, appChild) => MediaQuery(
          data: const MediaQueryData(
            size: logicalSize,
            devicePixelRatio: dpr,
            padding: EdgeInsets.only(top: 44, bottom: 24),
            disableAnimations: true,
          ),
          child: appChild ?? const SizedBox.shrink(),
        ),
      ),
    ),
  );
  if (pushed) {
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(
      nav.push(
        PageRouteBuilder<void>(
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
          pageBuilder: (_, _, _) => wrapped,
        ),
      ),
    );
  }
  await tester.pump(const Duration(milliseconds: 50));
  if (afterPump != null) {
    await afterPump(tester);
  }
  await tester.pump(const Duration(milliseconds: 50));

  final boundary =
      boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await tester.runAsync(
    () => boundary.toImage(pixelRatio: dpr),
  );
  final bytes = await tester.runAsync(
    () => image!.toByteData(format: ui.ImageByteFormat.png),
  );
  image!.dispose();

  await tester.runAsync(() async {
    final file = File('$_outputDir/$filename');
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

void main() {
  testWidgets('capture redesigned screens in light and dark mode', (
    tester,
  ) async {
    await tester.runAsync(_loadFonts);
    final rawJson =
        jsonDecode(File('assets/mock_catalog.json').readAsStringSync())
            as Map<String, dynamic>;
    final catalog = Catalog.fromJson(rawJson);
    final faculty = catalog.faculties.first;
    final department = faculty.departments.first;
    final l1 = department.years.first;
    final module = l1.semesters.first.modules.first;
    final cours = module.exams.first;
    final tp = module.exams.last;
    final adminRow = (
      year: l1,
      semester: l1.semesters.first,
      module: module,
      item: cours,
    );
    final github = _StubGitHubService();

    for (final brightness in const [Brightness.light, Brightness.dark]) {
      final mode = brightness == Brightness.dark ? 'dark' : 'light';
      appThemeMode.value = brightness == Brightness.dark
          ? ThemeMode.dark
          : ThemeMode.light;

      await _captureWidget(
        tester,
        '01-years-$mode.png',
        brightness,
        YearsPage(department: department),
        pushed: true,
      );

      await _captureWidget(
        tester,
        '02-semesters-$mode.png',
        brightness,
        SemestersPage(year: l1),
        pushed: true,
      );

      await _captureWidget(
        tester,
        '03-module-tp-$mode.png',
        brightness,
        ModulePage(module: module),
        pushed: true,
        afterPump: (t) async {
          await t.tap(find.text('TP'));
          await t.pump();
        },
      );

      await _captureWidget(
        tester,
        '04-pdf-viewer-$mode.png',
        brightness,
        PdfViewerScreen(
          item: cours,
          initialFile: File('/tmp/dummy.pdf'),
          customPdfBuilder: (_) => const Padding(
            padding: EdgeInsets.all(24),
            child: Align(
              alignment: Alignment.topLeft,
              child: Text(
                'Dummy PDF file',
                style: TextStyle(
                  fontFamily: 'Google Sans',
                  fontSize: 18,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF1A2230),
                ),
              ),
            ),
          ),
        ),
        pushed: true,
      );

      await _captureWidget(
        tester,
        '10-admin-catalog-$mode.png',
        brightness,
        AdminScreen(githubService: github, initialCatalogJson: rawJson),
        pushed: true,
      );

      await _captureWidget(
        tester,
        '11-admin-settings-$mode.png',
        brightness,
        AdminGitHubSettingsScreen(githubService: github),
        pushed: true,
      );

      await _captureWidget(
        tester,
        '12-admin-upload-$mode.png',
        brightness,
        AdminMaterialFormScreen.upload(
          githubService: github,
          catalog: catalog,
        ),
        pushed: true,
      );

      await _captureWidget(
        tester,
        '13-admin-edit-$mode.png',
        brightness,
        AdminMaterialFormScreen.edit(githubService: github, row: adminRow),
        pushed: true,
      );

      await _captureWidget(
        tester,
        '14-admin-delete-sheet-$mode.png',
        brightness,
        Stack(
          children: [
            AdminScreen(githubService: github, initialCatalogJson: rawJson),
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black.withValues(
                  alpha: brightness == Brightness.dark ? 0.34 : 0.14,
                ),
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: LiquidGlassBottomSheet(
                    title: 'Delete material?',
                    message: 'Remove this material and its PDF files?',
                    destructiveTint: true,
                    actions: [
                      LiquidGlassButton(
                        label: 'Delete material',
                        style: LiquidGlassButtonStyle.destructive,
                        onPressed: () {},
                      ),
                      LiquidGlassButton(
                        label: 'Cancel',
                        style: LiquidGlassButtonStyle.secondary,
                        onPressed: () {},
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        pushed: true,
      );

      await _captureWidget(
        tester,
        '15-empty-category-$mode.png',
        brightness,
        ModulePage(
          module: Module(
            id: 'empty-td',
            name: 'Algebra and Analysis',
            exams: [tp],
          ),
        ),
        pushed: true,
        afterPump: (t) async {
          await t.tap(find.text('TD'));
          await t.pump();
        },
      );

      await _captureWidget(
        tester,
        '16-catalog-loading-$mode.png',
        brightness,
        BrowseScreen(catalogService: _StubCatalogService(pending: true)),
      );

      await _captureWidget(
        tester,
        '17-catalog-error-$mode.png',
        brightness,
        BrowseScreen(catalogService: _StubCatalogService(fail: true)),
      );

      await _captureWidget(
        tester,
        '18-download-progress-$mode.png',
        brightness,
        LiquidGlassScaffold(
          ambientVariant: AmbientVariant.catalog,
          appBar: const LiquidGlassAppBar(title: 'Algebra and Analysis'),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              LiquidGlassSegmentedControl<String>(
                values: const ['Cours', 'TD', 'TP'],
                selected: 'Cours',
                label: (v) => v,
                onChanged: (_) {},
              ),
              const SizedBox(height: 18),
              DocumentTile(
                title: 'Algebra and Analysis Cours',
                subtitle: '2024–2025 · 13 KB',
                onTap: () {},
              ),
              const SizedBox(height: 16),
              const GlassProgressIndicator(label: 'Downloading', progress: 0.64),
            ],
          ),
        ),
        pushed: true,
      );

      await _captureWidget(
        tester,
        '19-appearance-$mode.png',
        brightness,
        const AppearanceScreen(),
        pushed: true,
      );

      await _captureWidget(
        tester,
        '20-admin-error-$mode.png',
        brightness,
        AdminScreen(
          githubService: github,
          initialError: 'Check repository access and token.',
        ),
        pushed: true,
      );

      await _captureWidget(
        tester,
        '21-popup-menu-$mode.png',
        brightness,
        AdminScreen(githubService: github, initialCatalogJson: rawJson),
        pushed: true,
        afterPump: (t) async {
          await t.tap(find.byTooltip('Material actions').first);
          await t.pump(const Duration(milliseconds: 250));
        },
      );

      await _captureWidget(
        tester,
        '00-home-faculties-$mode.png',
        brightness,
        BrowseScreen(catalogService: _StubCatalogService(catalog: catalog)),
      );
    }

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}
