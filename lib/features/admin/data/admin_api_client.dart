import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../catalog/models/catalog.dart';

const String adminBaseUrl = 'https://www.saoudi.online/exahub-admin';
const String adminMobileCallbackHost = 'www.saoudi.online';
const String adminMobileCallbackPath = '/exahub-admin/auth/mobile/callback';
const int maxAdminPdfBytes = 4 * 1024 * 1024;

const String _accessTokenKey = 'exahub.admin.session.accessToken';
const String _refreshTokenKey = 'exahub.admin.session.refreshToken';
const String _sessionIdKey = 'exahub.admin.session.id';
const String _loginKey = 'exahub.admin.session.login';
const String _userIdKey = 'exahub.admin.session.userId';
const String _expiresAtKey = 'exahub.admin.session.expiresAt';
const String _roleKey = 'exahub.admin.session.role';
const String _permissionsKey = 'exahub.admin.session.permissions';
const String _pendingStateKey = 'exahub.admin.oauth.state';
const String _pendingVerifierKey = 'exahub.admin.oauth.verifier';

enum AdminAuthStatus {
  signedOut,
  connecting,
  waitingForBrowser,
  completing,
  canceled,
  serverUnavailable,
  sessionExpired,
  unauthorized,
  networkUnavailable,
  authenticated,
}

enum _RefreshOutcome { refreshed, unauthorized, transientFailure }

class AdminSession {
  const AdminSession({
    required this.accessToken,
    this.refreshToken,
    this.sessionId,
    required this.id,
    required this.login,
    required this.expiresAtEpochSeconds,
    this.role = '',
    this.permissions = const [],
    this.scopes = const [],
  });

  final String accessToken;
  final String? refreshToken;
  final String? sessionId;
  final int id;
  final String login;
  final int expiresAtEpochSeconds;
  final String role;
  final List<String> permissions;
  final List<Map<String, dynamic>> scopes;

  bool get isExpired =>
      DateTime.now().millisecondsSinceEpoch ~/ 1000 >= expiresAtEpochSeconds;

  bool hasPermission(String permission) =>
      role == 'owner' || permissions.contains(permission);

  bool get isOwner => role == 'owner';
  bool get isEditor => role == 'editor';
  bool get isContributor => role == 'contributor';
}

class AdminCatalogSnapshot {
  const AdminCatalogSnapshot({required this.catalog, required this.commitSha});

  final Catalog catalog;
  final String commitSha;
}

class PickedAdminPdf {
  const PickedAdminPdf({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;

  int get sizeBytes => bytes.lengthInBytes;
  int get sizeKb => (sizeBytes / 1024).ceil();
}

enum AdminStructureEntity { faculty, department, year, semester, module }

extension AdminStructureEntityX on AdminStructureEntity {
  String get wireName => name;

  String get singularLabel => switch (this) {
    AdminStructureEntity.faculty => 'Faculty',
    AdminStructureEntity.department => 'Speciality',
    AdminStructureEntity.year => 'Year',
    AdminStructureEntity.semester => 'Semester',
    AdminStructureEntity.module => 'Module',
  };

  String get pluralLabel => switch (this) {
    AdminStructureEntity.faculty => 'Faculties',
    AdminStructureEntity.department => 'Specialities',
    AdminStructureEntity.year => 'Years',
    AdminStructureEntity.semester => 'Semesters',
    AdminStructureEntity.module => 'Modules',
  };
}

class AdminApiException implements Exception {
  const AdminApiException({
    required this.code,
    required this.message,
    this.statusCode,
    this.correlationId,
  });

  final String code;
  final String message;
  final int? statusCode;
  final String? correlationId;

  AdminAuthStatus get authStatus => mapAdminAuthStatus(code, statusCode);

  @override
  String toString() => message;
}

AdminAuthStatus mapAdminAuthStatus(String code, int? statusCode) {
  switch (code) {
    case 'provider_denied':
      return AdminAuthStatus.canceled;
    case 'not_authorized':
    case 'forbidden':
      return AdminAuthStatus.unauthorized;
    case 'mobile_auth_store_unavailable':
    case 'auth_unavailable':
    case 'provider_unavailable':
    case 'endpoint_missing':
      return AdminAuthStatus.serverUnavailable;
    case 'network_error':
      return AdminAuthStatus.networkUnavailable;
    case 'invalid_state':
    case 'invalid_code':
    case 'invalid_pkce':
    case 'invalid_transaction':
    case 'session_revoked':
    case 'token_reuse_detected':
    case 'invalid_refresh_token':
    case 'unauthenticated':
      return AdminAuthStatus.sessionExpired;
  }
  if (statusCode == 403) return AdminAuthStatus.unauthorized;
  if (statusCode == 401) return AdminAuthStatus.sessionExpired;
  if (statusCode == 503 || statusCode == 502 || statusCode == 504) {
    return AdminAuthStatus.serverUnavailable;
  }
  return AdminAuthStatus.serverUnavailable;
}

bool isAdminAuthCallbackUri(Uri uri) =>
    uri.scheme == 'https' &&
    uri.host == adminMobileCallbackHost &&
    uri.path == adminMobileCallbackPath &&
    uri.userInfo.isEmpty &&
    (!uri.hasPort || uri.port == 443);

class AdminApiClient {
  AdminApiClient({
    Dio? dio,
    FlutterSecureStorage? storage,
    this.baseUrl = adminBaseUrl,
  }) : _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 10),
               receiveTimeout: const Duration(seconds: 30),
               sendTimeout: const Duration(seconds: 60),
             ),
           ),
       _storage = storage ?? const FlutterSecureStorage();

  final Dio _dio;
  final FlutterSecureStorage _storage;
  final String baseUrl;

  AdminSession? _session;
  String? _pendingState;
  String? _pendingVerifier;
  String? _lastCompletedState;
  Future<_RefreshOutcome>? _refreshInFlight;
  int _sessionEpoch = 0;

  AdminSession? get currentSession => _session;

  /// Last non-sensitive authentication status captured during restore/refresh.
  AdminAuthStatus lastAuthStatus = AdminAuthStatus.signedOut;

  /// Optional non-sensitive error message matching [lastAuthStatus].
  String? lastAuthMessage;

  String _endpoint(String path) => '$baseUrl$path';

  Map<String, String> _authHeaders({Map<String, String>? extra}) {
    final token = _session?.accessToken;
    return {
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      ...?extra,
    };
  }

  Future<AdminSession?> restoreSession() async {
    lastAuthStatus = AdminAuthStatus.signedOut;
    lastAuthMessage = null;
    try {
      final values = await Future.wait([
        _storage.read(key: _accessTokenKey),
        _storage.read(key: _refreshTokenKey),
        _storage.read(key: _sessionIdKey),
        _storage.read(key: _loginKey),
        _storage.read(key: _userIdKey),
        _storage.read(key: _expiresAtKey),
        _storage.read(key: _roleKey),
        _storage.read(key: _permissionsKey),
      ]);
      final accessToken = values[0];
      final refreshToken = values[1];
      final sessionId = values[2];
      final login = values[3];
      final id = int.tryParse(values[4] ?? '');
      final expiresAt = int.tryParse(values[5] ?? '');
      final role = values[6] ?? '';
      final permissionsRaw = values[7];
      List<String> permissions = const [];
      if (permissionsRaw != null && permissionsRaw.isNotEmpty) {
        try {
          final decoded = jsonDecode(permissionsRaw);
          if (decoded is List) {
            permissions = decoded.whereType<String>().toList(growable: false);
          }
        } on Object {
          // Corrupted permissions metadata degrades to least-privilege empty list.
          permissions = const [];
        }
      }
      if (accessToken == null ||
          accessToken.isEmpty ||
          login == null ||
          login.isEmpty ||
          id == null ||
          expiresAt == null) {
        return null;
      }
      _session = AdminSession(
        accessToken: accessToken,
        refreshToken: refreshToken,
        sessionId: sessionId,
        id: id,
        login: login,
        expiresAtEpochSeconds: expiresAt,
        role: role,
        permissions: permissions,
      );
      if (_session!.isExpired) {
        final outcome = await _refreshSession();
        if (outcome == _RefreshOutcome.unauthorized) {
          await _clearLocalSession();
          lastAuthStatus = AdminAuthStatus.sessionExpired;
          lastAuthMessage = 'Your session expired. Sign in again.';
          return null;
        }
        if (outcome == _RefreshOutcome.transientFailure) {
          return _session;
        }
      }
      final response = await _dio.get<Map<String, dynamic>>(
        _endpoint('/api/v1/session'),
        options: Options(headers: _authHeaders()),
      );
      final data = response.data;
      if (data == null || data['authenticated'] != true) {
        await _clearLocalSession();
        lastAuthStatus = AdminAuthStatus.sessionExpired;
        lastAuthMessage = 'Your session expired. Sign in again.';
        return null;
      }
      _syncSessionFromServerPayload(data);
      lastAuthStatus = AdminAuthStatus.authenticated;
      return _session;
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      if (status == 401) {
        final outcome = await _refreshSession();
        if (outcome == _RefreshOutcome.refreshed) {
          lastAuthStatus = AdminAuthStatus.authenticated;
          return _session;
        }
        if (outcome == _RefreshOutcome.transientFailure) {
          return _session;
        }
        await _clearLocalSession();
        lastAuthStatus = AdminAuthStatus.sessionExpired;
        lastAuthMessage = 'Your session expired. Sign in again.';
        return null;
      }
      if (status == 403) {
        await _clearLocalSession();
        lastAuthStatus = AdminAuthStatus.unauthorized;
        lastAuthMessage = 'This GitHub account is not authorized as an admin.';
        return null;
      }
      final mapped = _mapDioError(
        error,
        fallback: 'Could not verify your session right now.',
      );
      lastAuthStatus = mapped.authStatus;
      lastAuthMessage = mapped.message;
      // Preserve stored credentials during temporary network or 503 outages.
      return _session;
    } on Object {
      return null;
    }
  }

  void _syncSessionFromServerPayload(Map<String, dynamic> data) {
    final current = _session;
    if (current == null) return;
    final admin = data['admin'] as Map<String, dynamic>?;
    final login = (admin?['login'] as String?) ?? current.login;
    final id = (admin?['id'] as num?)?.toInt() ?? current.id;
    final role = (data['role'] as String?) ?? current.role;
    final sessionId = (data['sessionId'] as String?) ?? current.sessionId;
    final expiresAt =
        (data['expiresAt'] as num?)?.toInt() ?? current.expiresAtEpochSeconds;
    final permissions =
        (data['permissions'] as List<dynamic>?)?.whereType<String>().toList(
          growable: false,
        ) ??
        current.permissions;
    final scopes =
        (data['scopes'] as List<dynamic>?)
            ?.whereType<Map<String, dynamic>>()
            .toList(growable: false) ??
        current.scopes;
    _session = AdminSession(
      accessToken: current.accessToken,
      refreshToken: current.refreshToken,
      sessionId: sessionId,
      id: id,
      login: login,
      expiresAtEpochSeconds: expiresAt,
      role: role,
      permissions: permissions,
      scopes: scopes,
    );
  }

  Future<Uri> buildMobileAuthorizeUrl() async {
    return _buildPkceAuthorizeUrl('/auth/mobile');
  }

  /// Builds a Google OIDC + PKCE authorize URL that reuses the exact same
  /// verified Android App Link callback (`/auth/mobile/callback`).
  Future<Uri> buildGoogleMobileAuthorizeUrl({String? inviteToken}) async {
    final trimmed = inviteToken?.trim() ?? '';
    return _buildPkceAuthorizeUrl(
      '/auth/google/mobile',
      extraQuery: trimmed.isNotEmpty ? {'invite': trimmed} : null,
    );
  }

  Future<Uri> _buildPkceAuthorizeUrl(
    String path, {
    Map<String, String>? extraQuery,
  }) async {
    final verifier = _randomBase64Url32();
    final state = _randomBase64Url32();
    final challenge = base64UrlEncode(
      sha256.convert(utf8.encode(verifier)).bytes,
    ).replaceAll('=', '');

    _pendingState = state;
    _pendingVerifier = verifier;
    _lastCompletedState = null;
    try {
      await Future.wait([
        _storage.write(key: _pendingStateKey, value: state),
        _storage.write(key: _pendingVerifierKey, value: verifier),
      ]);
    } on Object {
      // Keep in-memory pending values if secure storage is temporarily busy.
    }

    return Uri.parse(_endpoint(path)).replace(
      queryParameters: {
        'state': state,
        'code_challenge': challenge,
        'code_challenge_method': 'S256',
        ...?extraQuery,
      },
    );
  }

  Future<void> cancelPendingSignIn() async {
    await _clearPendingOAuth();
    lastAuthStatus = AdminAuthStatus.canceled;
    lastAuthMessage = 'GitHub sign-in was canceled.';
  }

  Future<AdminSession> handleAuthCallback(Uri uri) async {
    if (!isAdminAuthCallbackUri(uri)) {
      throw const AdminApiException(
        code: 'invalid_callback',
        message: 'Unexpected sign-in callback URL.',
      );
    }

    final returnedState = uri.queryParameters['state'];
    if (returnedState != null &&
        returnedState == _lastCompletedState &&
        _session != null) {
      return _session!;
    }

    final expectedState =
        _pendingState ?? await _storage.read(key: _pendingStateKey);
    final codeVerifier =
        _pendingVerifier ?? await _storage.read(key: _pendingVerifierKey);
    await _clearPendingOAuth();

    if (expectedState == null ||
        codeVerifier == null ||
        returnedState != expectedState) {
      throw const AdminApiException(
        code: 'invalid_state',
        message: 'Sign-in session expired or did not match. Try again.',
      );
    }

    final errorCode = uri.queryParameters['error'];
    if (errorCode != null && errorCode.isNotEmpty) {
      final msg = switch (errorCode) {
        'not_authorized' =>
          'This GitHub account is not authorized as an admin.',
        'provider_denied' => 'GitHub sign-in was canceled.',
        'permission_scope' =>
          'Unexpected GitHub permission scope was returned.',
        'mobile_auth_store_unavailable' =>
          'Sign-in service is temporarily unavailable. Try again shortly.',
        'provider_unavailable' =>
          'GitHub sign-in is temporarily unavailable. Try again shortly.',
        _ => 'Sign-in could not be completed. Try again.',
      };
      throw AdminApiException(code: errorCode, message: msg);
    }

    final code = uri.queryParameters['code'];
    if (code == null || code.isEmpty) {
      throw const AdminApiException(
        code: 'missing_code',
        message: 'Missing sign-in code from callback.',
      );
    }

    try {
      final response = await _dio.post<Map<String, dynamic>>(
        _endpoint('/api/v1/auth/mobile/exchange'),
        data: {
          'code': code,
          'codeVerifier': codeVerifier,
          'deviceLabel': 'ExaHub Android',
        },
        options: Options(headers: {'Content-Type': 'application/json'}),
      );
      final session = await _persistTokenResponse(
        response.data ?? const {},
        expectedEpoch: _sessionEpoch,
      );
      _lastCompletedState = expectedState;
      lastAuthStatus = AdminAuthStatus.authenticated;
      lastAuthMessage = null;
      return session;
    } on DioException catch (error) {
      throw _mapDioError(error, fallback: 'Sign-in exchange failed.');
    }
  }

  Future<_RefreshOutcome> _refreshSession() async {
    final active = _refreshInFlight;
    if (active != null) return active;
    final task = _performRefresh();
    _refreshInFlight = task;
    try {
      return await task;
    } finally {
      if (identical(_refreshInFlight, task)) _refreshInFlight = null;
    }
  }

  Future<_RefreshOutcome> _performRefresh() async {
    final refreshToken = _session?.refreshToken;
    if (refreshToken == null || refreshToken.isEmpty) {
      return _RefreshOutcome.unauthorized;
    }
    final epoch = _sessionEpoch;
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        _endpoint('/api/v1/auth/mobile/refresh'),
        data: {'refreshToken': refreshToken},
        options: Options(headers: {'Content-Type': 'application/json'}),
      );
      if (epoch != _sessionEpoch) {
        return _RefreshOutcome.unauthorized;
      }
      await _persistTokenResponse(
        response.data ?? const {},
        expectedEpoch: epoch,
      );
      return _RefreshOutcome.refreshed;
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      if (status == 401 || status == 403) {
        if (epoch == _sessionEpoch) {
          await _clearLocalSession();
          lastAuthStatus = status == 403
              ? AdminAuthStatus.unauthorized
              : AdminAuthStatus.sessionExpired;
          lastAuthMessage = status == 403
              ? 'This GitHub account is not authorized as an admin.'
              : 'Your session expired. Sign in again.';
        }
        return _RefreshOutcome.unauthorized;
      }
      final mapped = _mapDioError(
        error,
        fallback: 'Could not refresh your session right now.',
      );
      lastAuthStatus = mapped.authStatus;
      lastAuthMessage = mapped.message;
      return _RefreshOutcome.transientFailure;
    } on AdminApiException catch (error) {
      lastAuthStatus = error.authStatus;
      lastAuthMessage = error.message;
      return _RefreshOutcome.unauthorized;
    } on Object {
      return _RefreshOutcome.transientFailure;
    }
  }

  Future<AdminSession> _persistTokenResponse(
    Map<String, dynamic> data, {
    required int expectedEpoch,
  }) async {
    final accessToken = data['accessToken'] as String?;
    final refreshToken = data['refreshToken'] as String?;
    final sessionId = data['sessionId'] as String?;
    final admin = data['admin'] as Map<String, dynamic>?;
    final expiresAt = (data['expiresAt'] as num?)?.toInt();
    final id = (admin?['id'] as num?)?.toInt();
    final login = admin?['login'] as String?;
    final role = (data['role'] as String?) ?? '';
    final permissions =
        (data['permissions'] as List<dynamic>?)?.whereType<String>().toList(
          growable: false,
        ) ??
        const <String>[];
    if (accessToken == null ||
        accessToken.isEmpty ||
        id == null ||
        login == null ||
        login.isEmpty ||
        expiresAt == null) {
      throw const AdminApiException(
        code: 'invalid_response',
        message: 'Server returned an incomplete sign-in response.',
      );
    }

    if (expectedEpoch != _sessionEpoch) {
      throw const AdminApiException(
        code: 'session_revoked',
        message: 'Sign-in was canceled or signed out.',
        statusCode: 401,
      );
    }

    final session = AdminSession(
      accessToken: accessToken,
      refreshToken: refreshToken,
      sessionId: sessionId,
      id: id,
      login: login,
      expiresAtEpochSeconds: expiresAt,
      role: role,
      permissions: permissions,
    );
    _session = session;
    // Persist metadata and refresh credentials before accessToken to avoid
    // torn sessions if the process terminates mid-write.
    await Future.wait([
      if (refreshToken != null)
        _storage.write(key: _refreshTokenKey, value: refreshToken),
      if (sessionId != null)
        _storage.write(key: _sessionIdKey, value: sessionId),
      _storage.write(key: _loginKey, value: session.login),
      _storage.write(key: _userIdKey, value: session.id.toString()),
      _storage.write(
        key: _expiresAtKey,
        value: session.expiresAtEpochSeconds.toString(),
      ),
      _storage.write(key: _roleKey, value: role),
      _storage.write(key: _permissionsKey, value: jsonEncode(permissions)),
    ]);
    await _storage.write(key: _accessTokenKey, value: session.accessToken);
    return session;
  }

  Future<void> signOut() async {
    final token = _session?.accessToken;
    _sessionEpoch += 1;
    if (token != null && token.isNotEmpty) {
      try {
        await _dio.post<void>(
          _endpoint('/api/v1/auth/mobile/logout'),
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        );
      } on Object {
        // Always clear local credentials even when offline.
      }
    }
    await _clearLocalSession();
    lastAuthStatus = AdminAuthStatus.signedOut;
    lastAuthMessage = null;
  }

  Future<void> _clearLocalSession() async {
    _sessionEpoch += 1;
    _session = null;
    _lastCompletedState = null;
    await _clearPendingOAuth();
    for (final key in [
      _accessTokenKey,
      _refreshTokenKey,
      _sessionIdKey,
      _loginKey,
      _userIdKey,
      _expiresAtKey,
      _roleKey,
      _permissionsKey,
    ]) {
      try {
        await _storage.delete(key: key);
      } on Object {
        // Ignore storage errors during logout.
      }
    }
  }

  Future<void> _clearPendingOAuth() async {
    _pendingState = null;
    _pendingVerifier = null;
    for (final key in [_pendingStateKey, _pendingVerifierKey]) {
      try {
        await _storage.delete(key: key);
      } on Object {
        // Ignore storage cleanup errors.
      }
    }
  }

  Future<T> _withAuthRetry<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on DioException catch (error) {
      if (error.response?.statusCode == 401) {
        final outcome = await _refreshSession();
        if (outcome == _RefreshOutcome.refreshed) {
          return await request();
        }
      }
      rethrow;
    }
  }

  Future<AdminCatalogSnapshot> fetchCatalog() async {
    try {
      final response = await _withAuthRetry(
        () => _dio.get<Map<String, dynamic>>(
          _endpoint('/api/v1/catalog'),
          queryParameters: {'refresh': '1'},
          options: Options(headers: _authHeaders()),
        ),
      );
      final data = response.data;
      if (data == null || data['catalog'] is! Map<String, dynamic>) {
        throw const AdminApiException(
          code: 'invalid_catalog',
          message: 'Server returned an invalid catalog payload.',
        );
      }
      final metadata = data['metadata'] as Map<String, dynamic>?;
      final commitSha = metadata?['commitSha'] as String?;
      if (commitSha == null || commitSha.isEmpty) {
        throw const AdminApiException(
          code: 'missing_revision',
          message: 'Server did not return a catalog revision.',
        );
      }
      return AdminCatalogSnapshot(
        catalog: Catalog.fromJson(data['catalog'] as Map<String, dynamic>),
        commitSha: commitSha,
      );
    } on DioException catch (error) {
      throw _mapDioError(
        error,
        fallback: 'Could not load catalog from server.',
      );
    }
  }

  Future<String> createStructure({
    required AdminStructureEntity entity,
    required List<String> parentIds,
    required String id,
    required String name,
    required String expectedCommitSha,
  }) => _postStructure({
    'action': 'create',
    'entity': entity.wireName,
    'parentIds': parentIds,
    'id': id,
    'name': name,
    'expectedCommitSha': expectedCommitSha,
  });

  Future<String> renameStructure({
    required AdminStructureEntity entity,
    required List<String> pathIds,
    required String name,
    required String expectedCommitSha,
  }) => _postStructure({
    'action': 'rename',
    'entity': entity.wireName,
    'pathIds': pathIds,
    'name': name,
    'expectedCommitSha': expectedCommitSha,
  });

  Future<String> deleteStructure({
    required AdminStructureEntity entity,
    required List<String> pathIds,
    required String expectedCommitSha,
  }) => _postStructure({
    'action': 'delete',
    'entity': entity.wireName,
    'pathIds': pathIds,
    'expectedCommitSha': expectedCommitSha,
  });

  Future<String> _postStructure(Map<String, dynamic> body) async {
    try {
      final response = await _withAuthRetry(
        () => _dio.post<Map<String, dynamic>>(
          _endpoint('/api/v1/structure/manage'),
          data: body,
          options: Options(
            headers: _authHeaders(extra: {'Content-Type': 'application/json'}),
          ),
        ),
      );
      return (response.data?['commitSha'] as String?) ?? '';
    } on DioException catch (error) {
      throw _mapDioError(error, fallback: 'Structure update failed.');
    }
  }

  Future<String> updateDocument({
    required String id,
    required String title,
    required String academicYear,
    required String category,
    required String expectedCommitSha,
  }) => _postDocumentManage({
    'action': 'update',
    'id': id,
    'title': title,
    'academicYear': academicYear,
    'category': category,
    'expectedCommitSha': expectedCommitSha,
  });

  Future<String> deleteDocument({
    required String id,
    required String expectedCommitSha,
  }) => _postDocumentManage({
    'action': 'delete',
    'id': id,
    'expectedCommitSha': expectedCommitSha,
  });

  Future<String> deleteSolution({
    required String id,
    required String expectedCommitSha,
  }) => _postDocumentManage({
    'action': 'delete_solution',
    'id': id,
    'expectedCommitSha': expectedCommitSha,
  });

  Future<String> _postDocumentManage(Map<String, dynamic> body) async {
    try {
      final response = await _withAuthRetry(
        () => _dio.post<Map<String, dynamic>>(
          _endpoint('/api/v1/documents/manage'),
          data: body,
          options: Options(
            headers: _authHeaders(extra: {'Content-Type': 'application/json'}),
          ),
        ),
      );
      return (response.data?['commitSha'] as String?) ?? '';
    } on DioException catch (error) {
      throw _mapDioError(error, fallback: 'Document update failed.');
    }
  }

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
    if (bytes.lengthInBytes > maxAdminPdfBytes) {
      throw const AdminApiException(
        code: 'file_too_large',
        message: 'Each upload must be 4 MB or smaller.',
      );
    }
    final metadata = <String, dynamic>{
      'facultyId': facultyId,
      'departmentId': departmentId,
      'yearId': yearId,
      'semesterId': semesterId,
      'moduleId': moduleId,
      'category': category,
      'academicYear': academicYear,
      'title': title,
      'role': role,
      'relatedExamId': ?relatedExamId,
      'replacePlaceholder': replacePlaceholder,
    };
    try {
      final response = await _withAuthRetry(
        () => _dio.post<Map<String, dynamic>>(
          _endpoint('/api/v1/documents/publish'),
          data: Stream.fromIterable([bytes]),
          onSendProgress: onProgress,
          options: Options(
            headers: _authHeaders(
              extra: {
                'Content-Type': 'application/pdf',
                'Content-Length': bytes.lengthInBytes.toString(),
                'x-document-metadata': jsonEncode(metadata),
              },
            ),
          ),
        ),
      );
      return (response.data?['commitSha'] as String?) ?? '';
    } on DioException catch (error) {
      throw _mapDioError(error, fallback: 'PDF upload failed.');
    }
  }

  Future<String> replacePdf({
    required String id,
    required String role,
    required String expectedCommitSha,
    required Uint8List bytes,
    void Function(int sent, int total)? onProgress,
  }) async {
    if (bytes.lengthInBytes > maxAdminPdfBytes) {
      throw const AdminApiException(
        code: 'file_too_large',
        message: 'Each replacement PDF must be 4 MB or smaller.',
      );
    }
    final metadata = {
      'id': id,
      'role': role,
      'expectedCommitSha': expectedCommitSha,
    };
    try {
      final response = await _withAuthRetry(
        () => _dio.put<Map<String, dynamic>>(
          _endpoint('/api/v1/documents/${Uri.encodeComponent(id)}'),
          data: Stream.fromIterable([bytes]),
          onSendProgress: onProgress,
          options: Options(
            headers: _authHeaders(
              extra: {
                'Content-Type': 'application/pdf',
                'Content-Length': bytes.lengthInBytes.toString(),
                'x-document-replacement': jsonEncode(metadata),
              },
            ),
          ),
        ),
      );
      return (response.data?['commitSha'] as String?) ?? '';
    } on DioException catch (error) {
      throw _mapDioError(error, fallback: 'PDF replacement failed.');
    }
  }

  Future<Map<String, dynamic>> fetchStats() async {
    try {
      final response = await _withAuthRetry(
        () => _dio.get<Map<String, dynamic>>(
          _endpoint('/api/v1/stats'),
          options: Options(headers: _authHeaders()),
        ),
      );
      return response.data ?? const {};
    } on DioException catch (error) {
      throw _mapDioError(error, fallback: 'Could not load statistics.');
    }
  }

  Future<List<Map<String, dynamic>>> fetchSubmissions({
    bool queue = false,
  }) async {
    try {
      final response = await _withAuthRetry(
        () => _dio.get<Map<String, dynamic>>(
          _endpoint('/api/v1/submissions'),
          queryParameters: {'view': queue ? 'queue' : 'mine'},
          options: Options(headers: _authHeaders()),
        ),
      );
      final raw = response.data?['submissions'];
      if (raw is! List) return const [];
      return raw.whereType<Map<String, dynamic>>().toList(growable: false);
    } on DioException catch (error) {
      throw _mapDioError(error, fallback: 'Could not load submissions.');
    }
  }

  Future<String> stageSubmissionPdf({
    required Uint8List bytes,
    String kind = 'document',
    void Function(int sent, int total)? onProgress,
  }) async {
    if (bytes.lengthInBytes > maxAdminPdfBytes) {
      throw const AdminApiException(
        code: 'file_too_large',
        message: 'Each upload must be 4 MB or smaller.',
      );
    }
    try {
      final response = await _withAuthRetry(
        () => _dio.post<Map<String, dynamic>>(
          _endpoint('/api/v1/submissions/upload'),
          queryParameters: {'kind': kind},
          data: Stream.fromIterable([bytes]),
          onSendProgress: onProgress,
          options: Options(
            headers: _authHeaders(
              extra: {
                'Content-Type': 'application/pdf',
                'Content-Length': bytes.lengthInBytes.toString(),
              },
            ),
          ),
        ),
      );
      return (response.data?['storageKey'] as String?) ?? '';
    } on DioException catch (error) {
      throw _mapDioError(error, fallback: 'Could not stage PDF upload.');
    }
  }

  Future<Map<String, dynamic>> createSubmission({
    required String kind,
    required String facultyId,
    required String departmentId,
    required String yearId,
    required String semesterId,
    required String moduleId,
    required String category,
    required String title,
    required String academicYear,
    String? targetExamId,
    String? fileStorageKey,
    String? solutionStorageKey,
    String? idempotencyKey,
  }) async {
    try {
      final response = await _withAuthRetry(
        () => _dio.post<Map<String, dynamic>>(
          _endpoint('/api/v1/submissions'),
          data: {
            'kind': kind,
            'facultyId': facultyId,
            'departmentId': departmentId,
            'yearId': yearId,
            'semesterId': semesterId,
            'moduleId': moduleId,
            'category': category,
            'title': title,
            'academicYear': academicYear,
            'targetExamId': ?targetExamId,
            'fileStorageKey': ?fileStorageKey,
            'solutionStorageKey': ?solutionStorageKey,
            'idempotencyKey': ?idempotencyKey,
          },
          options: Options(
            headers: _authHeaders(extra: {'Content-Type': 'application/json'}),
          ),
        ),
      );
      return (response.data?['submission'] as Map<String, dynamic>?) ??
          const {};
    } on DioException catch (error) {
      throw _mapDioError(error, fallback: 'Could not submit contribution.');
    }
  }

  Future<Map<String, dynamic>> actOnSubmission({
    required String id,
    required String action,
    String? note,
  }) async {
    try {
      final response = await _withAuthRetry(
        () => _dio.post<Map<String, dynamic>>(
          _endpoint('/api/v1/submissions/${Uri.encodeComponent(id)}'),
          data: {'action': action, 'note': ?note},
          options: Options(
            headers: _authHeaders(extra: {'Content-Type': 'application/json'}),
          ),
        ),
      );
      return (response.data?['submission'] as Map<String, dynamic>?) ??
          const {};
    } on DioException catch (error) {
      throw _mapDioError(error, fallback: 'Could not update submission.');
    }
  }

  Future<List<Map<String, dynamic>>> fetchDeletionRequests({
    bool queue = false,
  }) async {
    try {
      final response = await _withAuthRetry(
        () => _dio.get<Map<String, dynamic>>(
          _endpoint('/api/v1/deletions'),
          queryParameters: {'view': queue ? 'queue' : 'mine'},
          options: Options(headers: _authHeaders()),
        ),
      );
      final raw = response.data?['requests'];
      if (raw is! List) return const [];
      return raw.whereType<Map<String, dynamic>>().toList(growable: false);
    } on DioException catch (error) {
      throw _mapDioError(error, fallback: 'Could not load deletion requests.');
    }
  }

  Future<Map<String, dynamic>> createDeletionRequest({
    required String examId,
    required String facultyId,
    required String departmentId,
    required String yearId,
    required String semesterId,
    required String moduleId,
    required String reason,
  }) async {
    try {
      final response = await _withAuthRetry(
        () => _dio.post<Map<String, dynamic>>(
          _endpoint('/api/v1/deletions'),
          data: {
            'examId': examId,
            'facultyId': facultyId,
            'departmentId': departmentId,
            'yearId': yearId,
            'semesterId': semesterId,
            'moduleId': moduleId,
            'reason': reason,
          },
          options: Options(
            headers: _authHeaders(extra: {'Content-Type': 'application/json'}),
          ),
        ),
      );
      return response.data ?? const {};
    } on DioException catch (error) {
      throw _mapDioError(error, fallback: 'Could not submit deletion request.');
    }
  }

  Future<Map<String, dynamic>> actOnDeletionRequest({
    required String id,
    required String action,
    String? note,
  }) async {
    try {
      final response = await _withAuthRetry(
        () => _dio.post<Map<String, dynamic>>(
          _endpoint('/api/v1/deletions/${Uri.encodeComponent(id)}'),
          data: {'action': action, 'note': ?note},
          options: Options(
            headers: _authHeaders(extra: {'Content-Type': 'application/json'}),
          ),
        ),
      );
      return response.data ?? const {};
    } on DioException catch (error) {
      throw _mapDioError(error, fallback: 'Could not update deletion request.');
    }
  }

  Future<List<Map<String, dynamic>>> fetchNotifications() async {
    try {
      final response = await _withAuthRetry(
        () => _dio.get<Map<String, dynamic>>(
          _endpoint('/api/v1/notifications'),
          options: Options(headers: _authHeaders()),
        ),
      );
      final raw = response.data?['notifications'];
      if (raw is! List) return const [];
      return raw.whereType<Map<String, dynamic>>().toList(growable: false);
    } on DioException catch (error) {
      throw _mapDioError(error, fallback: 'Could not load notifications.');
    }
  }

  Future<List<Map<String, dynamic>>> fetchTeam({
    String? role,
    String? status,
    String? search,
  }) async {
    try {
      final response = await _withAuthRetry(
        () => _dio.get<Map<String, dynamic>>(
          _endpoint('/api/v1/team'),
          queryParameters: {
            if (role != null && role.isNotEmpty) 'role': role,
            if (status != null && status.isNotEmpty) 'status': status,
            if (search != null && search.trim().isNotEmpty)
              'search': search.trim(),
          },
          options: Options(headers: _authHeaders()),
        ),
      );
      final raw = response.data?['users'];
      if (raw is! List) return const [];
      return raw.whereType<Map<String, dynamic>>().toList(growable: false);
    } on DioException catch (error) {
      throw _mapDioError(error, fallback: 'Could not load team accounts.');
    }
  }

  Future<Map<String, dynamic>> createTeamUser({
    required String fullName,
    required String email,
    required String role,
    List<String>? permissions,
    List<Map<String, dynamic>> scopes = const [],
  }) async {
    try {
      final response = await _withAuthRetry(
        () => _dio.post<Map<String, dynamic>>(
          _endpoint('/api/v1/team'),
          data: {
            'fullName': fullName,
            'email': email,
            'role': role,
            'permissions': ?permissions,
            'scopes': scopes,
          },
          options: Options(
            headers: _authHeaders(extra: {'Content-Type': 'application/json'}),
          ),
        ),
      );
      return response.data ?? const {};
    } on DioException catch (error) {
      throw _mapDioError(error, fallback: 'Could not create team account.');
    }
  }

  Future<Map<String, dynamic>> fetchTeamUserDetail(int id) async {
    try {
      final response = await _withAuthRetry(
        () => _dio.get<Map<String, dynamic>>(
          _endpoint('/api/v1/team/$id'),
          options: Options(headers: _authHeaders()),
        ),
      );
      return response.data ?? const {};
    } on DioException catch (error) {
      throw _mapDioError(error, fallback: 'Could not load account details.');
    }
  }

  Future<Map<String, dynamic>> updateTeamUser({
    required int id,
    String? fullName,
    String? status,
    String? suspendedReason,
    List<String>? permissions,
    List<Map<String, dynamic>>? scopes,
    int? managedBy,
    bool? revokeSessions,
    bool? revokeInvitations,
  }) async {
    try {
      final response = await _withAuthRetry(
        () => _dio.patch<Map<String, dynamic>>(
          _endpoint('/api/v1/team/$id'),
          data: {
            'fullName': ?fullName,
            'status': ?status,
            'suspendedReason': ?suspendedReason,
            'permissions': ?permissions,
            'scopes': ?scopes,
            'managedBy': ?managedBy,
            'revokeSessions': ?revokeSessions,
            'revokeInvitations': ?revokeInvitations,
          },
          options: Options(
            headers: _authHeaders(extra: {'Content-Type': 'application/json'}),
          ),
        ),
      );
      return response.data ?? const {};
    } on DioException catch (error) {
      throw _mapDioError(error, fallback: 'Could not update account.');
    }
  }

  Future<void> archiveTeamUser(int id) async {
    try {
      await _withAuthRetry(
        () => _dio.delete<Map<String, dynamic>>(
          _endpoint('/api/v1/team/$id'),
          options: Options(headers: _authHeaders()),
        ),
      );
    } on DioException catch (error) {
      throw _mapDioError(error, fallback: 'Could not archive account.');
    }
  }

  Future<bool> markNotificationRead(String id) async {
    try {
      final response = await _withAuthRetry(
        () => _dio.post<Map<String, dynamic>>(
          _endpoint('/api/v1/notifications'),
          data: {'id': id},
          options: Options(
            headers: _authHeaders(extra: {'Content-Type': 'application/json'}),
          ),
        ),
      );
      return response.data?['ok'] == true;
    } on DioException catch (error) {
      throw _mapDioError(error, fallback: 'Could not update notification.');
    }
  }

  Future<List<Map<String, dynamic>>> fetchAuditLogs({int limit = 80}) async {
    try {
      final response = await _withAuthRetry(
        () => _dio.get<Map<String, dynamic>>(
          _endpoint('/api/v1/audit'),
          queryParameters: {'limit': limit.toString()},
          options: Options(headers: _authHeaders()),
        ),
      );
      final raw = response.data?['logs'];
      if (raw is! List) return const [];
      return raw.whereType<Map<String, dynamic>>().toList(growable: false);
    } on DioException catch (error) {
      throw _mapDioError(error, fallback: 'Could not load audit log.');
    }
  }

  Future<Map<String, dynamic>> fetchSubmissionDetail(String id) async {
    try {
      final response = await _withAuthRetry(
        () => _dio.get<Map<String, dynamic>>(
          _endpoint('/api/v1/submissions/${Uri.encodeComponent(id)}'),
          options: Options(headers: _authHeaders()),
        ),
      );
      return response.data ?? const {};
    } on DioException catch (error) {
      throw _mapDioError(error, fallback: 'Could not load submission details.');
    }
  }

  AdminApiException _mapDioError(
    DioException error, {
    required String fallback,
  }) {
    final status = error.response?.statusCode;
    final body = error.response?.data;
    String code = 'request_failed';
    String message = fallback;
    String? correlationId = error.response?.headers.value('x-correlation-id');
    if (body is Map<String, dynamic>) {
      final nested = body['error'];
      if (nested is Map<String, dynamic>) {
        if (nested['code'] is String) code = nested['code'] as String;
        if (nested['message'] is String) message = nested['message'] as String;
        if (nested['correlationId'] is String) {
          correlationId = nested['correlationId'] as String;
        }
      }
    } else if (status == 404) {
      code = 'endpoint_missing';
      message = 'Mobile admin endpoint is not deployed yet on saoudi.online. Deploy the latest exahub-admin update.';
    } else if (status == 401) {
      code = 'unauthenticated';
      message = 'Session expired. Sign in again.';
    } else if (status == 403) {
      code = 'forbidden';
      message = 'This GitHub account is not authorized as an admin.';
    } else if (status == 503 || status == 502 || status == 504) {
      code = 'mobile_auth_store_unavailable';
      message = 'Server is temporarily unavailable. Try again shortly.';
    } else if (error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout) {
      code = 'network_error';
      message = 'Could not reach saoudi.online. Check your connection.';
    }
    return AdminApiException(
      code: code,
      message: message,
      statusCode: status,
      correlationId: correlationId,
    );
  }
}

String _randomBase64Url32() {
  final random = Random.secure();
  final bytes = List<int>.generate(32, (_) => random.nextInt(256));
  return base64UrlEncode(bytes).replaceAll('=', '');
}

String slugifyAdminId(String value) {
  final slug = value
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  if (slug.isEmpty) return '';
  return slug.length > 64 ? slug.substring(0, 64) : slug;
}

String suggestDocumentTitle(String fileName) {
  final stripped = fileName
      .replaceAll(RegExp(r'\.pdf$', caseSensitive: false), '')
      .replaceAll(RegExp(r'[_-]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return stripped.length > 180 ? stripped.substring(0, 180) : stripped;
}

String defaultAcademicYear() {
  final now = DateTime.now();
  final start = now.month >= 9 ? now.year : now.year - 1;
  return '$start-${start + 1}';
}
