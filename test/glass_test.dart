import 'dart:typed_data';

import 'package:ExaHub/app/liquid_glass.dart';
import 'package:ExaHub/app/theme.dart';
import 'package:ExaHub/features/admin/data/admin_api_client.dart';
import 'package:ExaHub/features/catalog/data/catalog_service.dart';
import 'package:ExaHub/features/catalog/models/catalog.dart';
import 'package:ExaHub/features/catalog/presentation/admin_screen.dart';
import 'package:ExaHub/features/catalog/presentation/browse_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAdminApiClient extends AdminApiClient {
  _FakeAdminApiClient({this.session, this.snapshot});

  AdminSession? session;
  AdminCatalogSnapshot? snapshot;
  bool published = false;
  String? lastCreatedEntity;
  String? lastCreatedName;

  @override
  AdminSession? get currentSession => session;

  @override
  Future<AdminSession?> restoreSession() async => session;

  @override
  Future<Uri> buildMobileAuthorizeUrl() async => Uri.parse(
    '$adminBaseUrl/auth/mobile?state=${'s' * 43}&code_challenge=${'c' * 43}',
  );

  @override
  Future<AdminSession> handleAuthCallback(Uri uri) async {
    session = const AdminSession(
      accessToken: 'fake-bearer',
      refreshToken: 'fake-refresh',
      sessionId: '00000000-0000-4000-8000-000000000001',
      id: 66388015,
      login: 'test-admin',
      expiresAtEpochSeconds: 2000000000,
    );
    return session!;
  }

  @override
  Future<void> signOut() async {
    session = null;
  }

  @override
  Future<AdminCatalogSnapshot> fetchCatalog() async =>
      snapshot ??
      const AdminCatalogSnapshot(
        commitSha: 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
        catalog: Catalog(faculties: []),
      );

  @override
  Future<String> createStructure({
    required AdminStructureEntity entity,
    required List<String> parentIds,
    required String id,
    required String name,
    required String expectedCommitSha,
  }) async {
    lastCreatedEntity = entity.wireName;
    lastCreatedName = name;
    return 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
  }

  @override
  Future<String> publishPdf({
    required String facultyId,
    required String departmentId,
    required String yearId,
    required String semesterId,
    required String moduleId,
    required String category,
    required String academicYear,
    required String title,
    required Uint8List bytes,
    String role = 'document',
    String? relatedExamId,
    bool replacePlaceholder = false,
    void Function(int sent, int total)? onProgress,
  }) async {
    published = true;
    onProgress?.call(bytes.length, bytes.length);
    return 'cccccccccccccccccccccccccccccccccccccccc';
  }
}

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

  testWidgets('Admin shows in-app sign-in and opens PKCE browser auth', (
    tester,
  ) async {
    final api = _FakeAdminApiClient();
    Uri? launchedUri;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.dark),
        home: AdminScreen(
          apiClient: api,
          authLinks: const Stream<Uri>.empty(),
          launchDashboard: (uri) async {
            launchedUri = uri;
            return true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('In-app Admin panel'), findsOneWidget);
    expect(find.text('Sign in with GitHub'), findsOneWidget);
    expect(find.textContaining('No personal access token'), findsOneWidget);

    await tester.tap(find.text('Sign in with GitHub'));
    await tester.pumpAndSettle();
    expect(launchedUri?.path, '/exahub-admin/auth/mobile');

    await tester.tap(find.text('Open web dashboard'));
    await tester.pumpAndSettle();
    expect(launchedUri, exaHubAdminDashboardUri);
  });

  testWidgets('Admin reports when the system browser cannot open', (
    tester,
  ) async {
    final api = _FakeAdminApiClient();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.dark),
        home: AdminScreen(
          apiClient: api,
          authLinks: const Stream<Uri>.empty(),
          launchDashboard: (_) async => false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open web dashboard'));
    await tester.pumpAndSettle();

    expect(
      find.text('Could not open ExaHub Admin. Try again.'),
      findsOneWidget,
    );
  });

  testWidgets('Signed-in Admin supports Quick Add and Manage CRUD tabs', (
    tester,
  ) async {
    final api = _FakeAdminApiClient(
      session: const AdminSession(
        accessToken: 'tok',
        refreshToken: 'ref',
        sessionId: '00000000-0000-4000-8000-000000000002',
        id: 66388015,
        login: 'admin-user',
        expiresAtEpochSeconds: 2000000000,
      ),
      snapshot: const AdminCatalogSnapshot(
        commitSha: 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
        catalog: Catalog(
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
                      name: 'First year',
                      semesters: [
                        Semester(
                          id: 's1',
                          name: 'S1',
                          modules: [
                            Module(
                              id: 'algo',
                              name: 'Algorithms',
                              exams: [
                                ExamItem(
                                  id: 'e1',
                                  title: 'Algo Cours 1',
                                  academicYear: '2025-2026',
                                  category: 'Cours',
                                  pdfUrl: 'https://example.invalid/e1.pdf',
                                  sizeKb: 25,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );

    tester.view.physicalSize = const Size(420, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.light),
        home: AdminScreen(
          apiClient: api,
          authLinks: const Stream<Uri>.empty(),
          pickPdf: () async => PickedAdminPdf(
            name: 'Lecture_2.pdf',
            bytes: Uint8List.fromList('%PDF-1.4\n%%EOF'.codeUnits),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('@admin-user'), findsOneWidget);
    expect(find.text('Quick Add'), findsOneWidget);
    expect(find.text('Manage'), findsOneWidget);

    // Quick Add flow: pick PDF auto-fills title and publishes cleanly.
    final pickButton = find.text('Pick PDF (max 4 MB)');
    await tester.tap(pickButton);
    await tester.pumpAndSettle();
    expect(find.textContaining('Lecture_2.pdf'), findsOneWidget);

    final publishButton = find.text('Publish Material');
    await tester.tap(publishButton);
    await tester.pumpAndSettle();
    expect(api.published, isTrue);

    // Switch to Manage tab and drill down to Materials.
    await tester.tap(find.text('Manage'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('FST'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('MI'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('First year'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('S1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Algorithms'));
    await tester.pumpAndSettle();
    expect(find.text('Algo Cours 1'), findsOneWidget);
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
