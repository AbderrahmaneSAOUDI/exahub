import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:ExaHub/features/admin/data/admin_api_client.dart';
import 'package:ExaHub/features/admin/presentation/collab_dashboard_tab.dart';
import 'package:ExaHub/features/admin/presentation/collab_team_tab.dart';
import 'package:ExaHub/features/admin/presentation/collab_workspace_screen.dart';
import 'package:ExaHub/features/catalog/data/catalog_service.dart';
import 'package:ExaHub/features/catalog/models/catalog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('buildGoogleMobileAuthorizeUrl targets /auth/google/mobile with PKCE S256 and optional invite', () async {
    final client = AdminApiClient();
    final uri = await client.buildGoogleMobileAuthorizeUrl(
      inviteToken: 'invite-token-1234567890',
    );
    expect(uri.host, 'www.saoudi.online');
    expect(uri.path, '/exahub-admin/auth/google/mobile');
    expect(uri.queryParameters['code_challenge_method'], 'S256');
    expect(uri.queryParameters['invite'], 'invite-token-1234567890');
    expect(uri.queryParameters['state'], isNotEmpty);
    expect(uri.queryParameters['code_challenge'], isNotEmpty);
  });

  test('degraded visibility response preserves cached hidden exam IDs', () async {
    final tempDir = await Directory.systemTemp.createTemp('exahub_vis_cache_');
    addTearDown(() => tempDir.delete(recursive: true));

    final sampleCatalog = jsonEncode({
      'faculties': [
        {
          'id': 'fst',
          'name': 'FST',
          'departments': [
            {
              'id': 'mi',
              'name': 'MI',
              'years': [
                {
                  'id': 'l1',
                  'name': 'L1',
                  'semesters': [
                    {
                      'id': 's1',
                      'name': 'S1',
                      'modules': [
                        {
                          'id': 'algo',
                          'name': 'Algo',
                          'exams': [
                            {
                              'id': 'exam-hidden',
                              'title': 'Hidden Exam',
                              'category': 'Cours',
                              'academicYear': '2025-2026',
                              'pdfUrl': 'https://example.com/a.pdf',
                              'sizeKb': 10,
                            },
                            {
                              'id': 'exam-visible',
                              'title': 'Visible Exam',
                              'category': 'Cours',
                              'academicYear': '2025-2026',
                              'pdfUrl': 'https://example.com/b.pdf',
                              'sizeKb': 10,
                            },
                          ],
                        },
                      ],
                    },
                  ],
                },
              ],
            },
          ],
        },
      ],
    });

    await File('${tempDir.path}/catalog_cache.json').writeAsString(sampleCatalog);
    await File('${tempDir.path}/visibility_cache.json').writeAsString(
      jsonEncode({'hiddenExamIds': ['exam-hidden']}),
    );

    final catalogDio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) => handler.resolve(
            Response(requestOptions: options, statusCode: 200, data: sampleCatalog),
          ),
        ),
      );
    final degradedVisDio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) => handler.resolve(
            Response(
              requestOptions: options,
              statusCode: 200,
              data: {'hiddenExamIds': <String>[], 'degraded': true},
            ),
          ),
        ),
      );

    final service = CatalogService(
      dio: catalogDio,
      visibilityDio: degradedVisDio,
      downloads: PdfDownloadService(downloadDirectory: tempDir),
      cacheDirectory: tempDir,
    );
    final loaded = await service.loadCatalog();
    final exams = loaded.faculties.first.departments.first.years.first.semesters.first.modules.first.exams;
    expect(exams.map((e) => e.id).toList(), ['exam-visible']);
  });

  testWidgets('CollabDashboardTab isolates global statistics strictly to Owner', (tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const contrib = AdminSession(
      accessToken: 't',
      id: 8000000000000001,
      login: 'contrib@example.com',
      expiresAtEpochSeconds: 9999999999,
      role: 'contributor',
      permissions: ['stats:personal'],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CollabDashboardTab(
            session: contrib,
            stats: const {
              'personal': {'uploadedFiles': 4, 'pendingSubmissions': 1},
              'global': {'editorsCount': 99},
            },
            notifications: const [],
            loading: false,
            onRefresh: () async {},
            onMarkNotificationRead: (_) async {},
            onOpenAuditLog: null,
          ),
        ),
      ),
    );
    expect(find.text('Personal statistics'), findsOneWidget);
    expect(find.text('Global ecosystem (Owner)'), findsNothing);
    expect(find.text('99'), findsNothing);

    const owner = AdminSession(
      accessToken: 't',
      id: 66388015,
      login: 'owner',
      expiresAtEpochSeconds: 9999999999,
      role: 'owner',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CollabDashboardTab(
            session: owner,
            stats: const {
              'personal': {'uploadedFiles': 4},
              'global': {'editorsCount': 2, 'contributorsCount': 5},
            },
            notifications: const [],
            loading: false,
            onRefresh: () async {},
            onMarkNotificationRead: (_) async {},
            onOpenAuditLog: () {},
          ),
        ),
      ),
    );
    expect(find.text('Global ecosystem (Owner)'), findsOneWidget);
    expect(find.text('View Audit Log'), findsOneWidget);
  });

  testWidgets('AcademicScopeSelector renders human-readable catalog names and emits added scopes', (tester) async {
    final catalog = Catalog.fromJson({
      'faculties': [
        {
          'id': 'fst',
          'name': 'Science & Tech Faculty',
          'departments': [
            {
              'id': 'mi',
              'name': 'Math & CS',
              'years': [
                {
                  'id': 'l1',
                  'name': 'L1',
                  'semesters': [
                    {
                      'id': 's1',
                      'name': 'S1',
                      'modules': [
                        {'id': 'algo', 'name': 'Algorithms', 'exams': []},
                      ],
                    },
                  ],
                },
              ],
            },
          ],
        },
      ],
    });
    var latest = <Map<String, dynamic>>[
      {'facultyId': 'fst', 'departmentId': 'mi'},
    ];
    expect(
      formatAcademicScopeReadable(latest.first, catalog),
      'Science & Tech Faculty › Math & CS',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: AcademicScopeSelector(
              catalog: catalog,
              scopes: latest,
              onChanged: (next) => latest = next,
            ),
          ),
        ),
      ),
    );
    expect(find.text('Science & Tech Faculty › Math & CS'), findsOneWidget);
    expect(find.text('Add scope'), findsOneWidget);
  });

  testWidgets('CollabWorkspaceScreen renders all Owner section tabs without clipping across narrow widths and text scaling', (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const owner = AdminSession(
      accessToken: 't',
      id: 66388015,
      login: 'owner',
      expiresAtEpochSeconds: 9999999999,
      role: 'owner',
    );
    final fakeDio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) => handler.resolve(
            Response(
              requestOptions: options,
              statusCode: 200,
              data: <String, dynamic>{},
            ),
          ),
        ),
      );

    for (final width in [320.0, 360.0, 390.0]) {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(width, 844),
              textScaler: TextScaler.linear(width == 320.0 ? 1.3 : 1.0),
            ),
            child: CollabWorkspaceScreen(
              api: AdminApiClient(dio: fakeDio),
              session: owner,
              catalog: const Catalog(faculties: []),
              onSignOut: () async {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      for (final label in ['Stats', 'Upload', 'Reviews', 'Deletions', 'Team']) {
        final sem = find.bySemanticsLabel(label);
        expect(sem, findsOneWidget, reason: '$label missing at width $width');
        final rect = tester.getRect(sem);
        expect(rect.left, greaterThanOrEqualTo(0), reason: '$label clipped left at $width');
        expect(rect.right, lessThanOrEqualTo(width), reason: '$label clipped right at $width');
        expect(rect.height, greaterThanOrEqualTo(48), reason: '$label touch target < 48dp at $width');
      }
      expect(tester.takeException(), isNull, reason: 'Exception at width $width');
    }

    // Verify switching to Team tab actually renders Team Management content.
    await tester.tap(find.bySemanticsLabel('Team'));
    await tester.pumpAndSettle();
    expect(find.text('Add scope'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
