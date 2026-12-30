import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shorebird_code_push/shorebird_code_push.dart';

/// Build-time configuration for Shorebird OTA updates.
abstract final class UpdateTrackConfig {
  /// Defaults to `stable`. May be overridden only at build time via
  /// `--dart-define=SHOREBIRD_TRACK=staging` for isolated QA builds.
  static const String configuredTrack = String.fromEnvironment(
    'SHOREBIRD_TRACK',
    defaultValue: 'stable',
  );

  /// Reflects `shorebird.yaml` where `auto_update` remains enabled (`true`) so
  /// the native Shorebird engine can check `stable` and discover rollbacks even
  /// if Dart code fails before rendering UI.
  static const bool nativeAutoUpdateEnabled = true;

  static bool isValidTrack(String value) {
    final trimmed = value.trim();
    return trimmed.isNotEmpty && trimmed.length <= 128;
  }

  static String normalizeTrack(String value) {
    final trimmed = value.trim();
    return isValidTrack(trimmed) ? trimmed : 'stable';
  }
}

/// Runtime package metadata read from the host platform.
class AppInfo {
  const AppInfo({
    required this.versionName,
    required this.versionCode,
    this.packageName = 'com.exahub.exahub',
  });

  final String versionName;
  final String versionCode;
  final String packageName;

  bool get hasVersion => versionName.trim().isNotEmpty;
}

/// Abstraction for reading the installed application version and build code.
abstract class AppInfoProvider {
  Future<AppInfo> read();
}

/// Reads Android `PackageInfo` via a zero-dependency native `MethodChannel`.
class MethodChannelAppInfoProvider implements AppInfoProvider {
  const MethodChannelAppInfoProvider();

  static const MethodChannel _channel = MethodChannel(
    'com.exahub.exahub/app_info',
  );

  @override
  Future<AppInfo> read() async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>('getAppInfo');
      if (raw == null) {
        return const AppInfo(versionName: '', versionCode: '');
      }
      return AppInfo(
        packageName: (raw['packageName'] as String?) ?? 'com.exahub.exahub',
        versionName: (raw['versionName'] as String?) ?? '',
        versionCode: (raw['versionCode'] as String?) ?? '',
      );
    } on MissingPluginException {
      return const AppInfo(versionName: '', versionCode: '');
    } on PlatformException {
      return const AppInfo(versionName: '', versionCode: '');
    } on Object {
      return const AppInfo(versionName: '', versionCode: '');
    }
  }
}

/// Status returned when checking a track for updates.
enum ProviderUpdateStatus { upToDate, outdated, restartRequired, unavailable }

/// Categorized failures produced by [UpdateProvider] operations.
enum UpdateFailureKind {
  offline,
  serverUnreachable,
  timeout,
  downloadFailed,
  installFailed,
  noUpdate,
  unknown,
}

/// Typed exception wrapping updater failures without exposing internals.
class UpdateProviderException implements Exception {
  const UpdateProviderException({required this.kind, required this.message});

  final UpdateFailureKind kind;
  final String message;

  @override
  String toString() => 'UpdateProviderException($kind): $message';
}

/// Classifies a [SocketException] from DNS/TCP reachability probes or updater calls.
UpdateProviderException classifySocketException(SocketException error) {
  final lower = error.message.toLowerCase();
  final osLower = (error.osError?.message ?? '').toLowerCase();
  final combined = '$lower $osLower';
  final looksOfflineOrDns =
      combined.contains('failed host lookup') ||
      combined.contains('no address associated') ||
      combined.contains('name or service not known') ||
      combined.contains('eai_nodata') ||
      combined.contains('network is unreachable') ||
      combined.contains('network unreachable') ||
      combined.contains('software caused connection abort');
  if (looksOfflineOrDns) {
    return const UpdateProviderException(
      kind: UpdateFailureKind.offline,
      message: 'No internet connection.',
    );
  }
  return const UpdateProviderException(
    kind: UpdateFailureKind.serverUnreachable,
    message: 'Could not reach the update server. Try again.',
  );
}

/// Lightweight TCP connect probe against `api.shorebird.dev:443`.
///
/// Real-device testing on `shorebird_code_push: 2.0.7` (latest on pub.dev)
/// showed that when the device is offline, the native Rust updater logs
/// `UnknownHostException` but returns `UpdateStatus.upToDate` instead of
/// throwing. Probing TCP port 443 directly catches offline, DNS failures, and
/// blocked/unreachable update servers without external services or extra deps.
/// Note: TLS/HTTP/captive-portal errors occurring after TCP connect remain
/// masked by `shorebird_code_push: 2.0.7` inside `checkForDownloadableUpdate()`.
Future<void> probeShorebirdReachability({
  String host = 'api.shorebird.dev',
  int port = 443,
  Duration timeout = const Duration(seconds: 6),
  Future<Socket> Function(String host, int port, {Duration? timeout})? connect,
}) async {
  final dial = connect ?? Socket.connect;
  try {
    final socket = await dial(host, port, timeout: timeout);
    socket.destroy();
  } on SocketException catch (error) {
    throw classifySocketException(error);
  } on TimeoutException {
    throw const UpdateProviderException(
      kind: UpdateFailureKind.timeout,
      message: 'Update check timed out. Try again.',
    );
  }
}

/// Mockable boundary around the official Shorebird updater SDK.
abstract class UpdateProvider {
  bool get isAvailable;

  Future<int?> readCurrentPatchNumber();

  Future<int?> readNextPatchNumber();

  Future<ProviderUpdateStatus> checkForUpdate({
    required String track,
    bool skipReachabilityProbe = false,
  });

  Future<void> update({
    required String track,
    bool skipReachabilityProbe = false,
  });
}

/// Production [UpdateProvider] backed by `package:shorebird_code_push`.
class ShorebirdUpdateProvider implements UpdateProvider {
  ShorebirdUpdateProvider({
    ShorebirdUpdater? updater,
    Future<void> Function()? verifyReachability,
    DateTime Function()? now,
    this.reachabilityCacheWindow = const Duration(seconds: 15),
  }) : _updater = updater ?? ShorebirdUpdater(),
       _verifyReachability = verifyReachability ?? probeShorebirdReachability,
       _now = now ?? DateTime.now;

  final ShorebirdUpdater _updater;
  final Future<void> Function() _verifyReachability;
  final DateTime Function() _now;
  final Duration reachabilityCacheWindow;

  DateTime? _lastReachableAt;

  @override
  bool get isAvailable {
    try {
      return _updater.isAvailable;
    } on Object {
      return false;
    }
  }

  UpdateTrack _toTrack(String track) {
    final normalized = UpdateTrackConfig.normalizeTrack(track);
    return switch (normalized) {
      'stable' => UpdateTrack.stable,
      'beta' => UpdateTrack.beta,
      'staging' => UpdateTrack.staging,
      _ => UpdateTrack(normalized),
    };
  }

  Future<void> _ensureReachable({required bool skipProbe}) async {
    if (skipProbe) return;
    final cached = _lastReachableAt;
    if (cached != null && _now().difference(cached) < reachabilityCacheWindow) {
      return;
    }
    try {
      await _verifyReachability();
      _lastReachableAt = _now();
    } on UpdateProviderException {
      _lastReachableAt = null;
      rethrow;
    } on SocketException catch (error) {
      _lastReachableAt = null;
      throw classifySocketException(error);
    } on TimeoutException {
      _lastReachableAt = null;
      throw const UpdateProviderException(
        kind: UpdateFailureKind.timeout,
        message: 'Update check timed out. Try again.',
      );
    }
  }

  @override
  Future<int?> readCurrentPatchNumber() async {
    if (!isAvailable) return null;
    try {
      final patch = await _updater.readCurrentPatch();
      return patch?.number;
    } on ReadPatchException {
      return null;
    } on Object {
      return null;
    }
  }

  @override
  Future<int?> readNextPatchNumber() async {
    if (!isAvailable) return null;
    try {
      final patch = await _updater.readNextPatch();
      return patch?.number;
    } on ReadPatchException {
      return null;
    } on Object {
      return null;
    }
  }

  @override
  Future<ProviderUpdateStatus> checkForUpdate({
    required String track,
    bool skipReachabilityProbe = false,
  }) async {
    if (!isAvailable) return ProviderUpdateStatus.unavailable;
    try {
      await _ensureReachable(skipProbe: skipReachabilityProbe);
      final status = await _updater.checkForUpdate(track: _toTrack(track));
      return switch (status) {
        UpdateStatus.upToDate => ProviderUpdateStatus.upToDate,
        UpdateStatus.outdated => ProviderUpdateStatus.outdated,
        UpdateStatus.restartRequired => ProviderUpdateStatus.restartRequired,
        UpdateStatus.unavailable => ProviderUpdateStatus.unavailable,
      };
    } on UpdateProviderException {
      rethrow;
    } on SocketException catch (error) {
      _lastReachableAt = null;
      throw classifySocketException(error);
    } on TimeoutException {
      _lastReachableAt = null;
      throw const UpdateProviderException(
        kind: UpdateFailureKind.timeout,
        message: 'Update check timed out. Try again.',
      );
    } on UpdateException catch (error) {
      throw _mapUpdateException(error);
    } on Object {
      throw const UpdateProviderException(
        kind: UpdateFailureKind.unknown,
        message: 'Unable to check for updates. Try again.',
      );
    }
  }

  @override
  Future<void> update({
    required String track,
    bool skipReachabilityProbe = false,
  }) async {
    if (!isAvailable) {
      throw const UpdateProviderException(
        kind: UpdateFailureKind.unknown,
        message: 'Updates are unavailable in this build.',
      );
    }
    try {
      await _ensureReachable(skipProbe: skipReachabilityProbe);
      await _updater.update(track: _toTrack(track));
    } on UpdateProviderException {
      rethrow;
    } on SocketException catch (error) {
      _lastReachableAt = null;
      throw classifySocketException(error);
    } on TimeoutException {
      _lastReachableAt = null;
      throw const UpdateProviderException(
        kind: UpdateFailureKind.timeout,
        message: 'Update download timed out. Try again.',
      );
    } on UpdateException catch (error) {
      throw _mapUpdateException(error);
    } on Object {
      throw const UpdateProviderException(
        kind: UpdateFailureKind.downloadFailed,
        message: 'Could not download the update. Try again.',
      );
    }
  }

  UpdateProviderException _mapUpdateException(UpdateException error) {
    final lower = error.message.toLowerCase();
    final looksOffline =
        lower.contains('failed host lookup') ||
        lower.contains('network is unreachable') ||
        lower.contains('no address associated') ||
        lower.contains('dns');
    if (looksOffline) {
      _lastReachableAt = null;
      return const UpdateProviderException(
        kind: UpdateFailureKind.offline,
        message: 'No internet connection.',
      );
    }
    final looksUnreachable =
        lower.contains('connection refused') ||
        lower.contains('connection reset') ||
        lower.contains('no route to host');
    if (looksUnreachable) {
      _lastReachableAt = null;
      return const UpdateProviderException(
        kind: UpdateFailureKind.serverUnreachable,
        message: 'Could not reach the update server. Try again.',
      );
    }
    return switch (error.reason) {
      UpdateFailureReason.noUpdate => const UpdateProviderException(
        kind: UpdateFailureKind.noUpdate,
        message: "You're up to date.",
      ),
      UpdateFailureReason.downloadFailed => const UpdateProviderException(
        kind: UpdateFailureKind.downloadFailed,
        message: 'Could not download the update. Try again.',
      ),
      UpdateFailureReason.installFailed => const UpdateProviderException(
        kind: UpdateFailureKind.installFailed,
        message: 'Could not apply the update. Try again.',
      ),
      UpdateFailureReason.unknown => const UpdateProviderException(
        kind: UpdateFailureKind.unknown,
        message: 'Unable to check for updates. Try again.',
      ),
    };
  }
}

/// Persisted non-sensitive metadata from previous update checks.
class PersistedUpdateMetadata {
  const PersistedUpdateMetadata({this.lastCheckedAt, this.lastResult});

  final DateTime? lastCheckedAt;
  final String? lastResult;
}

/// Abstraction for persisting lightweight update check metadata.
abstract class UpdateMetadataStore {
  Future<PersistedUpdateMetadata> read();

  Future<void> write({DateTime? lastCheckedAt, String? lastResult});
}

/// Reuses `FlutterSecureStorage` already bundled with ExaHub.
class SecureStorageUpdateMetadataStore implements UpdateMetadataStore {
  const SecureStorageUpdateMetadataStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _lastCheckedKey = 'updates.lastCheckedAt';
  static const _lastResultKey = 'updates.lastResult';

  final FlutterSecureStorage _storage;

  @override
  Future<PersistedUpdateMetadata> read() async {
    try {
      final rawDate = await _storage.read(key: _lastCheckedKey);
      final rawResult = await _storage.read(key: _lastResultKey);
      final parsed = rawDate == null ? null : DateTime.tryParse(rawDate);
      return PersistedUpdateMetadata(
        lastCheckedAt: parsed?.toLocal(),
        lastResult: rawResult,
      );
    } on Object {
      return const PersistedUpdateMetadata();
    }
  }

  @override
  Future<void> write({DateTime? lastCheckedAt, String? lastResult}) async {
    try {
      if (lastCheckedAt != null) {
        await _storage.write(
          key: _lastCheckedKey,
          value: lastCheckedAt.toUtc().toIso8601String(),
        );
      }
      if (lastResult != null) {
        await _storage.write(key: _lastResultKey, value: lastResult);
      }
    } on Object {
      // Ignore storage errors so update operations stay non-fatal.
    }
  }
}
