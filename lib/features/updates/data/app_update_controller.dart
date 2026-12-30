import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'app_update_service.dart';

/// Explicit state machine phases for ExaHub OTA updates.
enum AppUpdatePhase {
  initializing,
  unavailable,
  idle,
  checking,
  upToDate,
  available,
  downloading,
  restartRequired,
  offline,
  error,
  unsupported,
}

/// Immutable snapshot presented by the header button and update panel.
@immutable
class AppUpdateState {
  const AppUpdateState({
    required this.phase,
    required this.updaterAvailable,
    required this.appInfo,
    required this.track,
    required this.nativeAutoUpdateEnabled,
    this.currentPatchNumber,
    this.nextPatchNumber,
    this.lastCheckedAt,
    this.lastResultMessage,
    this.errorMessage,
    this.consecutiveFailures = 0,
    this.nextRetryAt,
  });

  factory AppUpdateState.initial({
    required String track,
    required bool nativeAutoUpdateEnabled,
  }) => AppUpdateState(
    phase: AppUpdatePhase.initializing,
    updaterAvailable: false,
    appInfo: const AppInfo(versionName: '', versionCode: ''),
    track: track,
    nativeAutoUpdateEnabled: nativeAutoUpdateEnabled,
  );

  final AppUpdatePhase phase;
  final bool updaterAvailable;
  final AppInfo appInfo;
  final int? currentPatchNumber;
  final int? nextPatchNumber;
  final String track;
  final bool nativeAutoUpdateEnabled;
  final DateTime? lastCheckedAt;
  final String? lastResultMessage;
  final String? errorMessage;
  final int consecutiveFailures;
  final DateTime? nextRetryAt;

  bool get isBusy =>
      phase == AppUpdatePhase.checking ||
      phase == AppUpdatePhase.downloading ||
      phase == AppUpdatePhase.initializing;

  /// True only when the updater reports a downloaded patch distinct from the
  /// currently running patch.
  bool get hasPendingPatch =>
      nextPatchNumber != null && nextPatchNumber != currentPatchNumber;

  bool get showIndicator =>
      phase == AppUpdatePhase.available ||
      phase == AppUpdatePhase.restartRequired ||
      phase == AppUpdatePhase.offline ||
      phase == AppUpdatePhase.error;

  String get statusMessage => switch (phase) {
    AppUpdatePhase.initializing => 'Preparing updater…',
    AppUpdatePhase.unavailable ||
    AppUpdatePhase.unsupported => 'Updates are unavailable in this build.',
    AppUpdatePhase.idle => 'Ready to check for updates.',
    AppUpdatePhase.checking => 'Checking for updates…',
    AppUpdatePhase.upToDate => "You're up to date.",
    AppUpdatePhase.available => 'An update is available.',
    AppUpdatePhase.downloading => 'Downloading update…',
    AppUpdatePhase.restartRequired => 'Update downloaded. Restart to apply.',
    AppUpdatePhase.offline => 'No internet connection.',
    AppUpdatePhase.error =>
      errorMessage ?? 'Unable to check for updates. Try again.',
  };

  AppUpdateState copyWith({
    AppUpdatePhase? phase,
    bool? updaterAvailable,
    AppInfo? appInfo,
    Object? currentPatchNumber = _keep,
    Object? nextPatchNumber = _keep,
    String? track,
    bool? nativeAutoUpdateEnabled,
    Object? lastCheckedAt = _keep,
    Object? lastResultMessage = _keep,
    Object? errorMessage = _keep,
    int? consecutiveFailures,
    Object? nextRetryAt = _keep,
  }) => AppUpdateState(
    phase: phase ?? this.phase,
    updaterAvailable: updaterAvailable ?? this.updaterAvailable,
    appInfo: appInfo ?? this.appInfo,
    currentPatchNumber: identical(currentPatchNumber, _keep)
        ? this.currentPatchNumber
        : currentPatchNumber as int?,
    nextPatchNumber: identical(nextPatchNumber, _keep)
        ? this.nextPatchNumber
        : nextPatchNumber as int?,
    track: track ?? this.track,
    nativeAutoUpdateEnabled:
        nativeAutoUpdateEnabled ?? this.nativeAutoUpdateEnabled,
    lastCheckedAt: identical(lastCheckedAt, _keep)
        ? this.lastCheckedAt
        : lastCheckedAt as DateTime?,
    lastResultMessage: identical(lastResultMessage, _keep)
        ? this.lastResultMessage
        : lastResultMessage as String?,
    errorMessage: identical(errorMessage, _keep)
        ? this.errorMessage
        : errorMessage as String?,
    consecutiveFailures: consecutiveFailures ?? this.consecutiveFailures,
    nextRetryAt: identical(nextRetryAt, _keep)
        ? this.nextRetryAt
        : nextRetryAt as DateTime?,
  );

  static const Object _keep = Object();
}

/// Centralized, single-flight controller for ExaHub OTA updates.
///
/// Works alongside Shorebird's native `auto_update: true` engine without
/// competing for duplicate downloads or overlapping FFI isolates:
/// - Tracks any timed-out underlying native isolate (`_inFlightNativeOp`) so a
///   subsequent retry cannot spawn a second concurrent call into Shorebird's
///   Rust config lock.
/// - Guards async emissions and persistence with an operation token so late
///   completions after timeout or disposal never overwrite newer state.
/// - Only persists `lastCheckedAt` after verified successful checks/downloads.
class AppUpdateController extends ChangeNotifier {
  AppUpdateController({
    UpdateProvider? provider,
    UpdateMetadataStore? metadataStore,
    AppInfoProvider? appInfoProvider,
    DateTime Function()? now,
    String? track,
    bool? nativeAutoUpdateEnabled,
    bool? autoCheckOnLaunch,
    this.autoCheckOnResume = true,
    this.automaticCooldown = const Duration(hours: 6),
    this.checkTimeout = const Duration(seconds: 25),
    this.downloadTimeout = const Duration(seconds: 90),
    this.backoffSchedule = const [
      Duration(minutes: 1),
      Duration(minutes: 5),
      Duration(minutes: 15),
      Duration(minutes: 60),
    ],
    this.autoInProgressRetryDelays = const [
      Duration(seconds: 4),
      Duration(seconds: 10),
      Duration(seconds: 16),
    ],
  }) : _provider = provider ?? ShorebirdUpdateProvider(),
       _metadataStore =
           metadataStore ?? const SecureStorageUpdateMetadataStore(),
       _appInfoProvider =
           appInfoProvider ?? const MethodChannelAppInfoProvider(),
       _now = now ?? DateTime.now,
       _track = UpdateTrackConfig.normalizeTrack(
         track ?? UpdateTrackConfig.configuredTrack,
       ),
       _nativeAutoUpdateEnabled =
           nativeAutoUpdateEnabled ?? UpdateTrackConfig.nativeAutoUpdateEnabled,
       _autoCheckOnLaunch =
           autoCheckOnLaunch ??
           (UpdateTrackConfig.normalizeTrack(
                 track ?? UpdateTrackConfig.configuredTrack,
               ) !=
               'stable'),
       _state = AppUpdateState.initial(
         track: UpdateTrackConfig.normalizeTrack(
           track ?? UpdateTrackConfig.configuredTrack,
         ),
         nativeAutoUpdateEnabled:
             nativeAutoUpdateEnabled ??
             UpdateTrackConfig.nativeAutoUpdateEnabled,
       );

  static const String unverifiedUpdateMessage =
      'Update could not be verified. Try again.';
  static const String finishingPreviousOpMessage =
      'Previous update check is still finishing. Try again in a moment.';

  final UpdateProvider _provider;
  final UpdateMetadataStore _metadataStore;
  final AppInfoProvider _appInfoProvider;
  final DateTime Function() _now;
  final String _track;
  final bool _nativeAutoUpdateEnabled;
  final bool _autoCheckOnLaunch;
  final bool autoCheckOnResume;
  final Duration automaticCooldown;
  final Duration checkTimeout;
  final Duration downloadTimeout;
  final List<Duration> backoffSchedule;
  final List<Duration> autoInProgressRetryDelays;

  AppUpdateState _state;
  AppUpdateState get state => _state;

  Future<void>? _inFlightInit;
  Future<AppUpdateState>? _inFlightCheck;
  Future<AppUpdateState>? _inFlightDownload;
  Future<AppUpdateState>? _inFlightAutoFlow;

  /// Underlying native Shorebird FFI call, kept even if the Dart timeout fired,
  /// to prevent overlapping native isolate calls into Shorebird's config lock.
  Future<void>? _inFlightNativeOp;

  int _operationToken = 0;
  int _manualOverrideGeneration = 0;
  bool _disposed = false;
  bool _initialized = false;

  /// Non-blocking startup initialization. Never throws and never requires auth.
  Future<void> initialize() {
    if (_initialized) return Future.value();
    final active = _inFlightInit;
    if (active != null) return active;
    final task = _runInitialize();
    _inFlightInit = task;
    return task;
  }

  Future<void> _runInitialize() async {
    try {
      final results = await Future.wait([
        _appInfoProvider.read(),
        _metadataStore.read(),
      ]);
      final info = results[0] as AppInfo;
      final meta = results[1] as PersistedUpdateMetadata;
      final available = _provider.isAvailable;

      if (!available) {
        _emit(
          _state.copyWith(
            phase: AppUpdatePhase.unavailable,
            updaterAvailable: false,
            appInfo: info,
            lastCheckedAt: meta.lastCheckedAt,
            lastResultMessage: meta.lastResult,
            errorMessage: null,
          ),
        );
        _initialized = true;
        return;
      }

      final current = await _provider.readCurrentPatchNumber();
      final next = await _provider.readNextPatchNumber();
      final pending = next != null && next != current;

      _emit(
        _state.copyWith(
          phase: pending ? AppUpdatePhase.restartRequired : AppUpdatePhase.idle,
          updaterAvailable: true,
          appInfo: info,
          currentPatchNumber: current,
          nextPatchNumber: next,
          lastCheckedAt: meta.lastCheckedAt,
          lastResultMessage: meta.lastResult,
          errorMessage: null,
        ),
      );
      _initialized = true;

      if (_autoCheckOnLaunch && !pending) {
        unawaited(runAutomaticCheckAndDownload());
      }
    } on Object {
      _initialized = true;
      _emit(
        _state.copyWith(
          phase: AppUpdatePhase.unavailable,
          updaterAvailable: false,
          errorMessage: null,
        ),
      );
    } finally {
      _inFlightInit = null;
    }
  }

  /// Re-reads local running/pending patch numbers with zero network traffic.
  Future<void> refreshLocalPatchState() async {
    if (_disposed || !_provider.isAvailable) return;
    if (_state.phase == AppUpdatePhase.checking ||
        _state.phase == AppUpdatePhase.downloading ||
        _inFlightNativeOp != null) {
      return;
    }
    final current = await _provider.readCurrentPatchNumber();
    final next = await _provider.readNextPatchNumber();
    if (_disposed) return;
    final pending = next != null && next != current;

    final nextPhase = pending
        ? AppUpdatePhase.restartRequired
        : (_state.phase == AppUpdatePhase.restartRequired
              ? AppUpdatePhase.idle
              : _state.phase);
    if (current != _state.currentPatchNumber ||
        next != _state.nextPatchNumber ||
        nextPhase != _state.phase) {
      _emit(
        _state.copyWith(
          phase: nextPhase,
          updaterAvailable: true,
          currentPatchNumber: current,
          nextPatchNumber: next,
          errorMessage: pending ? null : _state.errorMessage,
        ),
      );
    }
  }

  /// Handles app foreground resume without spamming update servers.
  Future<void> onAppResumed() async {
    if (_disposed || !_initialized) return;
    await refreshLocalPatchState();
    if (!autoCheckOnResume || !_state.updaterAvailable) return;
    if (_state.hasPendingPatch || _state.isBusy) return;
    if (_inFlightNativeOp != null || _inFlightAutoFlow != null) return;
    if (!_canRunAutomaticCheck()) return;
    await runAutomaticCheckAndDownload();
  }

  /// Checks for an update against the configured track.
  ///
  /// When [manual] is `false`, cooldown and exponential backoff apply.
  /// Concurrent calls coalesce onto a single in-flight request.
  Future<AppUpdateState> checkForUpdates({bool manual = false}) {
    if (_disposed) return Future.value(_state);
    if (manual) _manualOverrideGeneration++;
    final activeDownload = _inFlightDownload;
    if (activeDownload != null) return activeDownload;
    final activeCheck = _inFlightCheck;
    if (activeCheck != null) return activeCheck;

    if (!_initialized && _inFlightInit != null) {
      return _inFlightInit!.then((_) => checkForUpdates(manual: manual));
    }

    if (!_provider.isAvailable) {
      _emit(
        _state.copyWith(
          phase: AppUpdatePhase.unavailable,
          updaterAvailable: false,
          errorMessage: null,
        ),
      );
      return Future.value(_state);
    }

    if (_inFlightNativeOp != null) {
      _emit(
        _state.copyWith(
          phase: AppUpdatePhase.error,
          errorMessage: finishingPreviousOpMessage,
        ),
      );
      return Future.value(_state);
    }

    if (!manual && !_canRunAutomaticCheck()) {
      return Future.value(_state);
    }

    final token = ++_operationToken;
    final task = _performCheck(token: token);
    _inFlightCheck = task;
    return task;
  }

  Future<AppUpdateState> _performCheck({required int token}) async {
    try {
      // Re-read local patch state before touching the network so a patch
      // already downloaded by native auto-update never triggers redundant work.
      final preCurrent = await _provider.readCurrentPatchNumber();
      final preNext = await _provider.readNextPatchNumber();
      if (_isStale(token)) return _state;
      if (preNext != null && preNext != preCurrent) {
        _emit(
          _state.copyWith(
            phase: AppUpdatePhase.restartRequired,
            updaterAvailable: true,
            currentPatchNumber: preCurrent,
            nextPatchNumber: preNext,
            errorMessage: null,
            consecutiveFailures: 0,
            nextRetryAt: null,
          ),
        );
        return _state;
      }

      _emit(
        _state.copyWith(
          phase: AppUpdatePhase.checking,
          updaterAvailable: true,
          currentPatchNumber: preCurrent,
          nextPatchNumber: preNext,
          errorMessage: null,
        ),
      );

      final nativeFuture = _provider.checkForUpdate(track: _track);
      final trackedNative = _trackNativeOp(nativeFuture);
      final status = await trackedNative.timeout(checkTimeout);
      if (_isStale(token)) return _state;

      final current = await _provider.readCurrentPatchNumber();
      final next = await _provider.readNextPatchNumber();
      if (_isStale(token)) return _state;
      final checkedAt = _now();
      final pending = next != null && next != current;

      final nextPhase = switch (status) {
        ProviderUpdateStatus.unavailable => AppUpdatePhase.unavailable,
        ProviderUpdateStatus.restartRequired => AppUpdatePhase.restartRequired,
        ProviderUpdateStatus.outdated =>
          pending ? AppUpdatePhase.restartRequired : AppUpdatePhase.available,
        ProviderUpdateStatus.upToDate =>
          pending ? AppUpdatePhase.restartRequired : AppUpdatePhase.upToDate,
      };
      final resultText = switch (nextPhase) {
        AppUpdatePhase.upToDate => "You're up to date.",
        AppUpdatePhase.available => 'An update is available.',
        AppUpdatePhase.restartRequired =>
          'Update downloaded. Restart to apply.',
        AppUpdatePhase.unavailable => 'Updates are unavailable in this build.',
        _ => null,
      };

      // Persist `lastCheckedAt` ONLY on verified successful outcomes.
      final shouldPersistTimestamp =
          nextPhase == AppUpdatePhase.upToDate ||
          nextPhase == AppUpdatePhase.available ||
          nextPhase == AppUpdatePhase.restartRequired;
      await _metadataStore.write(
        lastCheckedAt: shouldPersistTimestamp ? checkedAt : null,
        lastResult: resultText,
      );
      if (_isStale(token)) return _state;

      _emit(
        _state.copyWith(
          phase: nextPhase,
          updaterAvailable: nextPhase != AppUpdatePhase.unavailable,
          currentPatchNumber: current,
          nextPatchNumber: next,
          lastCheckedAt: shouldPersistTimestamp
              ? checkedAt
              : _state.lastCheckedAt,
          lastResultMessage: resultText,
          errorMessage: null,
          consecutiveFailures: 0,
          nextRetryAt: null,
        ),
      );
      return _state;
    } on UpdateProviderException catch (error) {
      if (_isStale(token)) return _state;
      return _handleFailure(
        token: token,
        kind: error.kind,
        message: error.message,
      );
    } on SocketException catch (error) {
      if (_isStale(token)) return _state;
      final classified = classifySocketException(error);
      return _handleFailure(
        token: token,
        kind: classified.kind,
        message: classified.message,
      );
    } on TimeoutException {
      if (_isStale(token)) return _state;
      // Invalidate token so a late completion from the underlying isolate
      // cannot overwrite the timeout state or timestamp.
      if (token == _operationToken) _operationToken++;
      return _handleFailure(
        token: _operationToken,
        kind: UpdateFailureKind.timeout,
        message: 'Update check timed out. Try again.',
      );
    } on Object {
      if (_isStale(token)) return _state;
      return _handleFailure(
        token: token,
        kind: UpdateFailureKind.unknown,
        message: 'Unable to check for updates. Try again.',
      );
    } finally {
      _inFlightCheck = null;
    }
  }

  /// Downloads and stages the latest compatible patch for the configured track.
  ///
  /// Always re-reads `current` and `next` patch numbers afterwards rather than
  /// assuming completion equals an installed update.
  Future<AppUpdateState> downloadUpdate({
    bool skipReachabilityProbe = false,
    bool manual = true,
  }) {
    if (_disposed) return Future.value(_state);
    if (manual) _manualOverrideGeneration++;
    final activeDownload = _inFlightDownload;
    if (activeDownload != null) return activeDownload;
    final activeCheck = _inFlightCheck;
    if (activeCheck != null) {
      return activeCheck.then((_) {
        if (_state.phase == AppUpdatePhase.available &&
            !_state.hasPendingPatch) {
          return downloadUpdate(skipReachabilityProbe: true, manual: manual);
        }
        return _state;
      });
    }

    if (!_provider.isAvailable) {
      _emit(
        _state.copyWith(
          phase: AppUpdatePhase.unavailable,
          updaterAvailable: false,
          errorMessage: null,
        ),
      );
      return Future.value(_state);
    }

    if (_inFlightNativeOp != null) {
      _emit(
        _state.copyWith(
          phase: AppUpdatePhase.error,
          errorMessage: finishingPreviousOpMessage,
        ),
      );
      return Future.value(_state);
    }

    final token = ++_operationToken;
    final task = _performDownload(
      token: token,
      skipReachabilityProbe: skipReachabilityProbe,
    );
    _inFlightDownload = task;
    return task;
  }

  Future<AppUpdateState> _performDownload({
    required int token,
    required bool skipReachabilityProbe,
  }) async {
    try {
      final preCurrent = await _provider.readCurrentPatchNumber();
      final preNext = await _provider.readNextPatchNumber();
      if (_isStale(token)) return _state;
      if (preNext != null && preNext != preCurrent) {
        _emit(
          _state.copyWith(
            phase: AppUpdatePhase.restartRequired,
            updaterAvailable: true,
            currentPatchNumber: preCurrent,
            nextPatchNumber: preNext,
            errorMessage: null,
            consecutiveFailures: 0,
            nextRetryAt: null,
          ),
        );
        return _state;
      }

      _emit(
        _state.copyWith(
          phase: AppUpdatePhase.downloading,
          updaterAvailable: true,
          currentPatchNumber: preCurrent,
          nextPatchNumber: preNext,
          errorMessage: null,
        ),
      );

      final nativeFuture = _provider.update(
        track: _track,
        skipReachabilityProbe: skipReachabilityProbe,
      );
      await _trackNativeOp(nativeFuture).timeout(downloadTimeout);
      if (_isStale(token)) return _state;

      final current = await _provider.readCurrentPatchNumber();
      final next = await _provider.readNextPatchNumber();
      if (_isStale(token)) return _state;
      final pending = next != null && next != current;
      final checkedAt = _now();

      if (pending) {
        const message = 'Update downloaded. Restart to apply.';
        await _metadataStore.write(
          lastCheckedAt: checkedAt,
          lastResult: message,
        );
        if (_isStale(token)) return _state;
        _emit(
          _state.copyWith(
            phase: AppUpdatePhase.restartRequired,
            updaterAvailable: true,
            currentPatchNumber: current,
            nextPatchNumber: next,
            lastCheckedAt: checkedAt,
            lastResultMessage: message,
            errorMessage: null,
            consecutiveFailures: 0,
            nextRetryAt: null,
          ),
        );
      } else {
        // Re-read status honestly if update() returned without staging a patch
        // (for example SHOREBIRD_UPDATE_IN_PROGRESS on launch).
        final verifyFuture = _provider.checkForUpdate(
          track: _track,
          skipReachabilityProbe: true,
        );
        final status = await _trackNativeOp(verifyFuture).timeout(checkTimeout);
        if (_isStale(token)) return _state;
        final resolvedPhase = switch (status) {
          ProviderUpdateStatus.restartRequired =>
            AppUpdatePhase.restartRequired,
          ProviderUpdateStatus.upToDate => AppUpdatePhase.upToDate,
          ProviderUpdateStatus.outdated => AppUpdatePhase.error,
          ProviderUpdateStatus.unavailable => AppUpdatePhase.unavailable,
        };
        final message = switch (resolvedPhase) {
          AppUpdatePhase.restartRequired =>
            'Update downloaded. Restart to apply.',
          AppUpdatePhase.upToDate => "You're up to date.",
          AppUpdatePhase.unavailable =>
            'Updates are unavailable in this build.',
          _ => unverifiedUpdateMessage,
        };
        // NEVER overwrite `lastCheckedAt` when the update failed verification.
        final shouldPersistTimestamp =
            resolvedPhase == AppUpdatePhase.restartRequired ||
            resolvedPhase == AppUpdatePhase.upToDate;
        await _metadataStore.write(
          lastCheckedAt: shouldPersistTimestamp ? checkedAt : null,
          lastResult: message,
        );
        if (_isStale(token)) return _state;
        _emit(
          _state.copyWith(
            phase: resolvedPhase,
            updaterAvailable: resolvedPhase != AppUpdatePhase.unavailable,
            currentPatchNumber: current,
            nextPatchNumber: next,
            lastCheckedAt: shouldPersistTimestamp
                ? checkedAt
                : _state.lastCheckedAt,
            lastResultMessage: message,
            errorMessage: resolvedPhase == AppUpdatePhase.error
                ? message
                : null,
            consecutiveFailures: resolvedPhase == AppUpdatePhase.error
                ? _state.consecutiveFailures + 1
                : 0,
            nextRetryAt: resolvedPhase == AppUpdatePhase.error
                ? _computeNextRetry()
                : null,
          ),
        );
      }
      return _state;
    } on UpdateProviderException catch (error) {
      if (_isStale(token)) return _state;
      if (error.kind == UpdateFailureKind.noUpdate) {
        final checkedAt = _now();
        const message = "You're up to date.";
        await _metadataStore.write(
          lastCheckedAt: checkedAt,
          lastResult: message,
        );
        if (_isStale(token)) return _state;
        _emit(
          _state.copyWith(
            phase: AppUpdatePhase.upToDate,
            lastCheckedAt: checkedAt,
            lastResultMessage: message,
            errorMessage: null,
            consecutiveFailures: 0,
            nextRetryAt: null,
          ),
        );
        return _state;
      }
      return _handleFailure(
        token: token,
        kind: error.kind,
        message: error.message,
      );
    } on SocketException catch (error) {
      if (_isStale(token)) return _state;
      final classified = classifySocketException(error);
      return _handleFailure(
        token: token,
        kind: classified.kind,
        message: classified.message,
      );
    } on TimeoutException {
      if (_isStale(token)) return _state;
      if (token == _operationToken) _operationToken++;
      return _handleFailure(
        token: _operationToken,
        kind: UpdateFailureKind.timeout,
        message: 'Update download timed out. Try again.',
      );
    } on Object {
      if (_isStale(token)) return _state;
      return _handleFailure(
        token: token,
        kind: UpdateFailureKind.downloadFailed,
        message: 'Could not download the update. Try again.',
      );
    } finally {
      _inFlightDownload = null;
    }
  }

  /// Checks and, if outdated, downloads in one single-flight background flow.
  ///
  /// When native `auto_update: true` is still running on launch, Shorebird's
  /// `update()` returns `SHOREBIRD_UPDATE_IN_PROGRESS` silently without
  /// staging a patch. Bound-retry a few times (skipping redundant reachability
  /// probes) so automatic staging updates complete without manual intervention.
  Future<AppUpdateState> runAutomaticCheckAndDownload() {
    if (_disposed) return Future.value(_state);
    final activeFlow = _inFlightAutoFlow;
    if (activeFlow != null) return activeFlow;
    final startManualGen = _manualOverrideGeneration;
    final flow = _executeAutoFlow(startManualGen);
    _inFlightAutoFlow = flow;
    return flow;
  }

  Future<AppUpdateState> _executeAutoFlow(int startManualGen) async {
    try {
      final checked = await checkForUpdates(manual: false);
      if (_disposed || _manualOverrideGeneration != startManualGen) {
        return _state;
      }
      if (checked.phase != AppUpdatePhase.available ||
          checked.hasPendingPatch) {
        return checked;
      }
      var result = await downloadUpdate(
        skipReachabilityProbe: true,
        manual: false,
      );
      for (final delay in autoInProgressRetryDelays) {
        if (_disposed ||
            _manualOverrideGeneration != startManualGen ||
            result.hasPendingPatch ||
            result.phase != AppUpdatePhase.error ||
            result.errorMessage != unverifiedUpdateMessage) {
          break;
        }
        await Future<void>.delayed(delay);
        if (_disposed ||
            _manualOverrideGeneration != startManualGen ||
            _state.hasPendingPatch ||
            _inFlightNativeOp != null) {
          break;
        }
        result = await downloadUpdate(
          skipReachabilityProbe: false,
          manual: false,
        );
      }
      return result;
    } finally {
      _inFlightAutoFlow = null;
    }
  }

  Future<T> _trackNativeOp<T>(Future<T> future) {
    final completer = Completer<void>();
    _inFlightNativeOp = completer.future;
    void finish() {
      if (identical(_inFlightNativeOp, completer.future)) {
        _inFlightNativeOp = null;
      }
      if (!completer.isCompleted) completer.complete();
    }

    unawaited(
      future.then<void>(
        (_) => finish(),
        onError: (Object _, StackTrace _) => finish(),
      ),
    );
    return future;
  }

  bool _isStale(int token) => _disposed || token != _operationToken;

  bool _canRunAutomaticCheck() {
    if (_state.hasPendingPatch) return false;
    final currentTime = _now();
    final retryAt = _state.nextRetryAt;
    if (retryAt != null && currentTime.isBefore(retryAt)) return false;
    final lastCheck = _state.lastCheckedAt;
    if (lastCheck != null &&
        currentTime.difference(lastCheck) < automaticCooldown) {
      return false;
    }
    return true;
  }

  Duration _computeBackoff(int failures) {
    if (backoffSchedule.isEmpty) return const Duration(minutes: 5);
    final index = (failures - 1).clamp(0, backoffSchedule.length - 1);
    return backoffSchedule[index];
  }

  DateTime _computeNextRetry() {
    final failures = _state.consecutiveFailures + 1;
    return _now().add(_computeBackoff(failures));
  }

  Future<AppUpdateState> _handleFailure({
    required int token,
    required UpdateFailureKind kind,
    required String message,
  }) async {
    final failures = _state.consecutiveFailures + 1;
    final nextRetry = _now().add(_computeBackoff(failures));
    final phase = kind == UpdateFailureKind.offline
        ? AppUpdatePhase.offline
        : AppUpdatePhase.error;
    // Never overwrite `lastCheckedAt` on failed operations.
    await _metadataStore.write(lastResult: message);
    if (_isStale(token)) return _state;
    _emit(
      _state.copyWith(
        phase: phase,
        errorMessage: message,
        lastResultMessage: message,
        consecutiveFailures: failures,
        nextRetryAt: nextRetry,
      ),
    );
    return _state;
  }

  void _emit(AppUpdateState next) {
    _state = next;
    if (!_disposed) notifyListeners();
  }

  bool get nativeAutoUpdateEnabled => _nativeAutoUpdateEnabled;

  @override
  void dispose() {
    _disposed = true;
    _operationToken++;
    super.dispose();
  }
}
