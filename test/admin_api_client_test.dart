import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:ExaHub/features/admin/data/admin_api_client.dart';
import 'package:ExaHub/features/admin/data/admin_auth_links.dart';
import 'package:ExaHub/features/catalog/presentation/admin_screen.dart';
import 'package:ExaHub/app/theme.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _InMemorySecureStorage extends FlutterSecureStorage {
  _InMemorySecureStorage([Map<String, String>? seed])
    : values = Map<String, String>.from(seed ?? const {});

  final Map<String, String> values;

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

class _FakeHttpAdapter implements HttpClientAdapter {
  _FakeHttpAdapter(this.handler);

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

ResponseBody _jsonResponse(
  int status,
  Map<String, dynamic> body, {
  Map<String, List<String>>? headers,
}) => ResponseBody.fromString(
  jsonEncode(body),
  status,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
    ...?headers,
  },
);

Dio _dioWith(Future<ResponseBody> Function(RequestOptions options) handler) {
  final dio = Dio();
  dio.httpClientAdapter = _FakeHttpAdapter(handler);
  return dio;
}

void main() {
  group('isAdminAuthCallbackUri', () {
    test('accepts only the verified HTTPS Android App Link callback', () {
      expect(
        isAdminAuthCallbackUri(
          Uri.parse(
            'https://www.saoudi.online/exahub-admin/auth/mobile/callback?code=abc&state=xyz',
          ),
        ),
        isTrue,
      );
      expect(
        isAdminAuthCallbackUri(
          Uri.parse('exahub://admin-auth/callback?code=abc&state=xyz'),
        ),
        isFalse,
      );
      expect(
        isAdminAuthCallbackUri(
          Uri.parse(
            'http://www.saoudi.online/exahub-admin/auth/mobile/callback',
          ),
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
          Uri.parse('https://www.saoudi.online/exahub-admin/auth/callback'),
        ),
        isFalse,
      );
    });
  });

  group('AdminApiClient helpers and OAuth lifecycle', () {
    test(
      'buildMobileAuthorizeUrl persists state/verifier and sends PKCE S256',
      () async {
        final storage = _InMemorySecureStorage();
        final client = AdminApiClient(storage: storage);
        final uri = await client.buildMobileAuthorizeUrl();
        expect(uri.scheme, 'https');
        expect(uri.host, 'www.saoudi.online');
        expect(uri.path, '/exahub-admin/auth/mobile');
        expect(uri.queryParameters['code_challenge_method'], 'S256');
        final state = uri.queryParameters['state']!;
        final challenge = uri.queryParameters['code_challenge']!;
        expect(state, matches(RegExp(r'^[A-Za-z0-9_-]{43}$')));
        expect(challenge, matches(RegExp(r'^[A-Za-z0-9_-]{43}$')));

        final storedVerifier = storage.values['exahub.admin.oauth.verifier']!;
        final expectedChallenge = base64UrlEncode(
          sha256.convert(utf8.encode(storedVerifier)).bytes,
        ).replaceAll('=', '');
        expect(storage.values['exahub.admin.oauth.state'], state);
        expect(challenge, expectedChallenge);
      },
    );

    test('completes callback across process death using stored state/verifier and ignores duplicate', () async {
      final storage = _InMemorySecureStorage();
      final starter = AdminApiClient(storage: storage);
      final authorizeUri = await starter.buildMobileAuthorizeUrl();
      final state = authorizeUri.queryParameters['state']!;

      var exchangeCalls = 0;
      final restored = AdminApiClient(
        storage: storage,
        dio: _dioWith((options) async {
          expect(options.uri.path, '/exahub-admin/api/v1/auth/mobile/exchange');
          exchangeCalls += 1;
          final body = options.data as Map<String, dynamic>;
          expect(body['deviceLabel'], 'ExaHub Android');
          expect(body['code'], 'one-time-code');
          return _jsonResponse(200, {
            'accessToken': 'access-1',
            'refreshToken': 'refresh-1',
            'sessionId': '00000000-0000-4000-8000-000000000001',
            'expiresAt': 2000000000,
            'admin': {'id': 66388015, 'login': 'AbderrahmaneSAOUDI'},
            'role': 'owner',
            'permissions': ['catalog:read'],
          });
        }),
      );

      final callback = Uri.parse(
        'https://www.saoudi.online/exahub-admin/auth/mobile/callback?code=one-time-code&state=$state',
      );
      final session = await restored.handleAuthCallback(callback);
      expect(session.login, 'AbderrahmaneSAOUDI');
      expect(storage.values['exahub.admin.session.accessToken'], 'access-1');
      expect(storage.values['exahub.admin.session.refreshToken'], 'refresh-1');
      expect(storage.values.containsKey('exahub.admin.oauth.state'), isFalse);

      // Duplicate delivery of the exact same state returns active session cleanly.
      final duplicate = await restored.handleAuthCallback(callback);
      expect(duplicate.sessionId, session.sessionId);
      expect(exchangeCalls, 1);
    });

    test('maps callback error codes and preserves state on transient refresh failure', () async {
      final storage = _InMemorySecureStorage();
      final client = AdminApiClient(storage: storage);

      final url = await client.buildMobileAuthorizeUrl();
      final state = url.queryParameters['state']!;
      await expectLater(
        () => client.handleAuthCallback(
          Uri.parse(
            'https://www.saoudi.online/exahub-admin/auth/mobile/callback?error=not_authorized&state=$state',
          ),
        ),
        throwsA(
          isA<AdminApiException>().having(
            (e) => e.authStatus,
            'authStatus',
            AdminAuthStatus.unauthorized,
          ),
        ),
      );

      final seededStorage = _InMemorySecureStorage({
        'exahub.admin.session.accessToken': 'expired-access',
        'exahub.admin.session.refreshToken': 'valid-refresh',
        'exahub.admin.session.id': '00000000-0000-4000-8000-000000000002',
        'exahub.admin.session.login': 'owner',
        'exahub.admin.session.userId': '66388015',
        'exahub.admin.session.expiresAt': '100',
      });

      final outageClient = AdminApiClient(
        storage: seededStorage,
        dio: _dioWith(
          (_) async => _jsonResponse(503, {
            'error': {
              'code': 'mobile_auth_store_unavailable',
              'message': 'Temporarily unavailable.',
              'correlationId': 'corr-503',
            },
          }),
        ),
      );

      final preserved = await outageClient.restoreSession();
      expect(preserved, isNotNull);
      expect(outageClient.lastAuthStatus, AdminAuthStatus.serverUnavailable);
      expect(
        seededStorage.values['exahub.admin.session.refreshToken'],
        'valid-refresh',
      );

      final expiredClient = AdminApiClient(
        storage: seededStorage,
        dio: _dioWith(
          (_) async => _jsonResponse(401, {
            'error': {'code': 'session_revoked', 'message': 'Revoked.'},
          }),
        ),
      );
      expect(await expiredClient.restoreSession(), isNull);
      expect(expiredClient.lastAuthStatus, AdminAuthStatus.sessionExpired);
      expect(
        seededStorage.values.containsKey('exahub.admin.session.refreshToken'),
        isFalse,
      );
    });

    test(
      'uses single-flight refresh and guards logout race condition',
      () async {
        final storage = _InMemorySecureStorage({
          'exahub.admin.session.accessToken': 'tok-old',
          'exahub.admin.session.refreshToken': 'ref-old',
          'exahub.admin.session.id': '00000000-0000-4000-8000-000000000003',
          'exahub.admin.session.login': 'owner',
          'exahub.admin.session.userId': '66388015',
          'exahub.admin.session.expiresAt': '2000000000',
        });
        var refreshCalls = 0;
        var catalogCalls = 0;

        final client = AdminApiClient(
          storage: storage,
          dio: _dioWith((options) async {
            if (options.path.endsWith('/api/v1/session')) {
              return _jsonResponse(200, {
                'authenticated': true,
                'admin': {'id': 66388015, 'login': 'owner'},
                'role': 'owner',
                'permissions': ['catalog:read'],
                'expiresAt': 2000000000,
              });
            }
            if (options.path.endsWith('/api/v1/auth/mobile/refresh')) {
              refreshCalls += 1;
              await Future<void>.delayed(const Duration(milliseconds: 25));
              return _jsonResponse(200, {
                'accessToken': 'tok-new',
                'refreshToken': 'ref-new',
                'sessionId': '00000000-0000-4000-8000-000000000003',
                'expiresAt': 2000000900,
                'admin': {'id': 66388015, 'login': 'owner'},
                'role': 'owner',
                'permissions': ['catalog:read'],
              });
            }
            if (options.path.endsWith('/api/v1/catalog')) {
              catalogCalls += 1;
              final auth = options.headers['Authorization'] as String?;
              if (auth == 'Bearer tok-old') {
                return _jsonResponse(401, {
                  'error': {'code': 'unauthenticated', 'message': 'Expired.'},
                });
              }
              return _jsonResponse(200, {
                'catalog': {'faculties': []},
                'metadata': {'commitSha': 'a' * 40},
              });
            }
            if (options.path.endsWith('/api/v1/auth/mobile/logout')) {
              return ResponseBody.fromString('', 204);
            }
            return _jsonResponse(404, {});
          }),
        );

        expect(await client.restoreSession(), isNotNull);
        await Future.wait([client.fetchCatalog(), client.fetchCatalog()]);
        expect(refreshCalls, 1);
        expect(catalogCalls, 4);
        expect(storage.values['exahub.admin.session.refreshToken'], 'ref-new');

        await client.signOut();
        expect(client.currentSession, isNull);
        expect(storage.values.isEmpty, isTrue);
      },
    );

    test('slugifyAdminId and suggestDocumentTitle normalize safely', () {
      expect(slugifyAdminId('Computer Science L2!'), 'computer-science-l2');
      expect(
        suggestDocumentTitle('Final_Exam_2025-2026.pdf'),
        'Final Exam 2025 2026',
      );
    });
  });

  group('AdminAuthLinkCoordinator', () {
    test(
      'handles cold-start initial link and deduplicates stream replay',
      () async {
        final streamController = StreamController<Uri>.broadcast();
        addTearDown(streamController.close);
        final initialUri = Uri.parse(
          'https://www.saoudi.online/exahub-admin/auth/mobile/callback?code=c1&state=s1',
        );
        final routed = <Uri>[];
        final coordinator = AdminAuthLinkCoordinator(
          getInitialLink: () async => initialUri,
          uriLinkStream: streamController.stream,
        );
        addTearDown(coordinator.dispose);

        await coordinator.start(onNewRouteCallback: routed.add);
        // Re-emitting exact initial URI on stream must be ignored.
        streamController.add(initialUri);
        // Invalid custom scheme must be ignored.
        streamController.add(
          Uri.parse('exahub://admin-auth/callback?code=x&state=y'),
        );
        await Future<void>.delayed(Duration.zero);

        expect(routed, [initialUri]);
        expect(coordinator.takePendingCallback(), initialUri);
        expect(coordinator.takePendingCallback(), isNull);

        // Warm start while AdminScreen is active forwards directly without pushing new route.
        final received = <Uri>[];
        final sub = coordinator.callbacks.listen(received.add);
        addTearDown(sub.cancel);
        coordinator.setActiveAdminListener(true);
        final warmUri = Uri.parse(
          'https://www.saoudi.online/exahub-admin/auth/mobile/callback?code=c2&state=s2',
        );
        streamController.add(warmUri);
        await Future<void>.delayed(Duration.zero);
        expect(received, [warmUri]);
        expect(routed, [initialUri]);
      },
    );
  });

  testWidgets(
    'AdminScreen displays waiting-for-browser state with cancel button',
    (tester) async {
      final storage = _InMemorySecureStorage();
      final api = AdminApiClient(
        storage: storage,
        dio: _dioWith((_) async => _jsonResponse(401, {})),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(Brightness.dark),
          home: AdminScreen(
            apiClient: api,
            authLinks: const Stream<Uri>.empty(),
            launchDashboard: (_) async => true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Sign in with GitHub'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Waiting for browser authentication'),
        findsOneWidget,
      );
      expect(find.text('Cancel sign-in'), findsOneWidget);

      await tester.tap(find.text('Cancel sign-in'));
      await tester.pumpAndSettle();
      expect(find.textContaining('canceled'), findsOneWidget);
      expect(storage.values.containsKey('exahub.admin.oauth.state'), isFalse);
    },
  );
}
