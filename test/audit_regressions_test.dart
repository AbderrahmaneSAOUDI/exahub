import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ExaHub/app/liquid_glass.dart';
import 'package:ExaHub/features/admin/data/admin_api_client.dart';
import 'package:ExaHub/features/admin/data/admin_auth_links.dart';
import 'package:ExaHub/features/catalog/data/catalog_service.dart';
import 'package:ExaHub/features/catalog/models/catalog.dart';
import 'package:ExaHub/features/catalog/presentation/pdf_viewer_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter_pdfview/flutter_pdfview.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _RecordingSecureStorage extends FlutterSecureStorage {
  _RecordingSecureStorage([Map<String, String>? seed])
    : values = Map<String, String>.from(seed ?? const {});

  final Map<String, String> values;
  final List<String> writeOrder = [];

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    WindowsOptions? wOptions,
    AppleOptions? mOptions,
  }) async => values[key];

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    WindowsOptions? wOptions,
    AppleOptions? mOptions,
  }) async {
    writeOrder.add(key);
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    WindowsOptions? wOptions,
    AppleOptions? mOptions,
  }) async {
    values.remove(key);
  }
}

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);
  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => handler(options);

  @override
  void close({bool force = false}) {}
}

void main() {
  test('ExamItem.fromJson tolerates fractional non-negative sizes and rejects invalid sizes', () {
    final parsed = ExamItem.fromJson({
      'id': 'exam-float',
      'title': 'Float Size',
      'academicYear': '2025-2026',
      'category': 'Cours',
      'pdfUrl': 'https://example.invalid/a.pdf',
      'sizeKb': 12.2,
      'solutionUrl': 'https://example.invalid/a_solution.pdf',
      'solutionSizeKb': 5.1,
    });
    expect(parsed.sizeKb, 13);
    expect(parsed.solutionSizeKb, 6);

    for (final invalid in [-1, double.nan, double.infinity, '12']) {
      expect(
        () => ExamItem.fromJson({
          'id': 'exam-bad',
          'title': 'Bad Size',
          'academicYear': '2025-2026',
          'category': 'Cours',
          'pdfUrl': 'https://example.invalid/a.pdf',
          'sizeKb': invalid,
        }),
        throwsA(isA<FormatException>()),
      );
    }
  });

  test('CatalogService falls back to raw.githubusercontent.com when GitHub API is rate limited', () async {
    final dir = await Directory.systemTemp.createTemp('exahub-fallback-');
    addTearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });
    final hosts = <String>[];
    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            hosts.add(options.uri.host);
            if (options.uri.host == 'api.github.com') {
              handler.reject(
                DioException(
                  requestOptions: options,
                  type: DioExceptionType.badResponse,
                  response: Response(
                    requestOptions: options,
                    statusCode: HttpStatus.forbidden,
                    headers: Headers.fromMap({
                      'x-ratelimit-remaining': ['0'],
                    }),
                  ),
                ),
              );
              return;
            }
            handler.resolve(
              Response<String>(
                requestOptions: options,
                statusCode: HttpStatus.ok,
                data: jsonEncode({
                  'faculties': [
                    {'id': 'fst', 'name': 'FST', 'departments': []},
                  ],
                }),
              ),
            );
          },
        ),
      );
    final service = CatalogService(
      dio: dio,
      downloads: PdfDownloadService(downloadDirectory: dir),
      cacheDirectory: dir,
    );

    final catalog = await service.loadCatalog();
    expect(hosts, ['api.github.com', 'raw.githubusercontent.com']);
    expect(catalog.faculties.single.id, 'fst');
  });

  test('PdfDownloadService rejects corrupted metadata JSON and cleans orphan .pdf.url files', () async {
    final dir = await Directory.systemTemp.createTemp('exahub-cache-audit-');
    addTearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });
    final service = PdfDownloadService(downloadDirectory: dir);
    const item = ExamItem(
      id: 'exam-corrupt',
      title: 'Corrupt',
      academicYear: '2025-2026',
      category: 'TD',
      pdfUrl: 'https://example.invalid/exam.pdf',
      sizeKb: 1,
    );
    final target = await service.fileFor(item);
    await target.writeAsString('%PDF-1.4 sample');
    await File('${target.path}.metadata.json').writeAsString('{broken-json');

    expect(await service.getLocalFileIfExists(item), isNull);

    final orphanUrl = File('${dir.path}/deleted-item.pdf.url');
    await orphanUrl.writeAsString('https://example.invalid/deleted.pdf');
    await service.reconcileCatalog(const Catalog(faculties: []));
    expect(await orphanUrl.exists(), isFalse);
  });

  test('AdminSession defaults role fail-closed and callback check rejects ports and userInfo', () {
    const session = AdminSession(
      accessToken: 'tok',
      id: 1,
      login: 'user',
      expiresAtEpochSeconds: 2000000000,
    );
    expect(session.role, isEmpty);
    expect(session.hasPermission('document:delete'), isFalse);

    expect(
      isAdminAuthCallbackUri(
        Uri.parse(
          'https://user:pass@www.saoudi.online/exahub-admin/auth/mobile/callback',
        ),
      ),
      isFalse,
    );
    expect(
      isAdminAuthCallbackUri(
        Uri.parse(
          'https://www.saoudi.online:8443/exahub-admin/auth/mobile/callback',
        ),
      ),
      isFalse,
    );
    expect(
      isAdminAuthCallbackUri(
        Uri.parse(
          'https://www.saoudi.online:443/exahub-admin/auth/mobile/callback',
        ),
      ),
      isTrue,
    );
    expect(
      isAdminAuthCallbackUri(
        Uri.parse('http://www.saoudi.online/exahub-admin/auth/mobile/callback'),
      ),
      isFalse,
    );
    expect(
      isAdminAuthCallbackUri(
        Uri.parse('https://evil.example/exahub-admin/auth/mobile/callback'),
      ),
      isFalse,
    );
    expect(
      isAdminAuthCallbackUri(
        Uri.parse(
          'https://www.saoudi.online/exahub-admin/auth/mobile/callback/extra',
        ),
      ),
      isFalse,
    );
    expect(
      isAdminAuthCallbackUri(Uri.parse('exahub://auth/mobile/callback')),
      isFalse,
    );
  });

  test('AdminAuthLinkCoordinator deduplicates alternating URIs', () async {
    final controller = StreamController<Uri>.broadcast();
    addTearDown(controller.close);
    final received = <Uri>[];
    final coordinator = AdminAuthLinkCoordinator(
      getInitialLink: () async => null,
      uriLinkStream: controller.stream,
    );
    addTearDown(coordinator.dispose);
    coordinator.setActiveAdminListener(true);
    final sub = coordinator.callbacks.listen(received.add);
    addTearDown(sub.cancel);
    await coordinator.start(onNewRouteCallback: (_) {});

    final uriA = Uri.parse(
      'https://www.saoudi.online/exahub-admin/auth/mobile/callback?code=a&state=s1',
    );
    final uriB = Uri.parse(
      'https://www.saoudi.online/exahub-admin/auth/mobile/callback?code=b&state=s2',
    );
    controller.add(uriA);
    controller.add(uriB);
    controller.add(uriA);
    await Future<void>.delayed(Duration.zero);

    expect(received, [uriA, uriB]);
  });

  testWidgets(
    'LiquidGlassRadio disables animation when reduced motion is enabled',
    (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: Center(child: LiquidGlassRadio(selected: true))),
        ),
      );
      final container = tester.widget<AnimatedContainer>(
        find.byType(AnimatedContainer),
      );
      expect(container.duration, Duration.zero);
    },
  );

  test('AdminApiClient degrades corrupted permissions JSON and persists accessToken last', () async {
    final futureExp = (DateTime.now().millisecondsSinceEpoch ~/ 1000) + 3600;
    final corruptStorage = _RecordingSecureStorage({
      'exahub.admin.session.accessToken': 'tok-1',
      'exahub.admin.session.login': 'owner',
      'exahub.admin.session.userId': '42',
      'exahub.admin.session.expiresAt': '$futureExp',
      'exahub.admin.session.role': 'owner',
      'exahub.admin.session.permissions': '{broken-json',
    });
    final dio = Dio()
      ..httpClientAdapter = _StubAdapter((options) async {
        if (options.path.endsWith('/api/v1/session')) {
          return ResponseBody.fromString(
            jsonEncode({
              'authenticated': true,
              'role': 'reviewer',
              'admin': {'id': 42, 'login': 'owner'},
              'expiresAt': futureExp,
            }),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        }
        return ResponseBody.fromString(
          jsonEncode({
            'accessToken': 'tok-new',
            'refreshToken': 'ref-new',
            'sessionId': 'sid-1',
            'role': 'owner',
            'permissions': ['catalog:read'],
            'expiresAt': futureExp,
            'admin': {'id': 42, 'login': 'owner'},
          }),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });
    final client = AdminApiClient(dio: dio, storage: corruptStorage);
    final restored = await client.restoreSession();
    expect(restored, isNotNull);
    expect(restored!.role, 'reviewer');
    expect(restored.permissions, isEmpty);

    corruptStorage.writeOrder.clear();
    final authUri = await client.buildMobileAuthorizeUrl();
    final state = authUri.queryParameters['state']!;
    corruptStorage.writeOrder.clear();
    await client.handleAuthCallback(
      Uri.parse(
        'https://www.saoudi.online/exahub-admin/auth/mobile/callback?code=abc&state=$state',
      ),
    );
    expect(corruptStorage.writeOrder.last, 'exahub.admin.session.accessToken');
  });

  test('PdfDownloadService deletes stale cached PDF when rate-limit fallback returns 404', () async {
    final dir = await Directory.systemTemp.createTemp('exahub-404-fallback-');
    addTearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });
    const rawUrl =
        'https://raw.githubusercontent.com/owner/exahub-data/main/FST/MI/l1/s1/m1/deleted.pdf';
    const item = ExamItem(
      id: 'deleted-after-limit',
      title: 'Deleted',
      academicYear: '2025-2026',
      category: 'TD',
      pdfUrl: rawUrl,
      sizeKb: 1,
    );
    final serviceDio = Dio()
      ..httpClientAdapter = _StubAdapter((options) async {
        if (options.method == 'HEAD' && options.uri.host == 'api.github.com') {
          return ResponseBody.fromString('', 200);
        }
        if (options.method == 'GET' && options.uri.host == 'api.github.com') {
          return ResponseBody.fromString(
            'rate limited',
            HttpStatus.tooManyRequests,
          );
        }
        if (options.method == 'HEAD' &&
            options.uri.host == 'raw.githubusercontent.com') {
          return ResponseBody.fromString('', 404);
        }
        return ResponseBody.fromString('', 500);
      });
    final service = PdfDownloadService(dio: serviceDio, downloadDirectory: dir);
    final target = await service.fileFor(item);
    await target.writeAsString('%PDF-1.4 old-cached-pdf');

    await expectLater(
      service.download(item, onProgress: (_, _) {}),
      throwsA(isA<PdfNotFoundException>()),
    );
    expect(await target.exists(), isFalse);
  });

  testWidgets(
    'PdfViewerScreen displays error state and re-download action on PDFView error',
    (tester) async {
      final pdfFile = File('${Directory.systemTemp.path}/exahub-broken-ui.pdf');
      const item = ExamItem(
        id: 'broken-exam',
        title: 'Broken Exam',
        academicYear: '2025-2026',
        category: 'Cours',
        pdfUrl: 'https://example.invalid/broken.pdf',
        sizeKb: 1,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: PdfViewerScreen(item: item, initialFile: pdfFile),
        ),
      );
      final pdfView = tester.widget<PDFView>(find.byType(PDFView));
      pdfView.onError?.call('Cannot open PDF');
      await tester.pump();

      expect(
        find.text(
          'Could not open this PDF. It may be corrupted or unsupported.',
        ),
        findsOneWidget,
      );
      expect(find.text('Re-download PDF'), findsOneWidget);
    },
  );
}
