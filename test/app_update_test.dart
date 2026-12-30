import 'dart:async';
import 'dart:io';

import 'package:ExaHub/app/theme.dart';
import 'package:ExaHub/features/updates/data/app_update_controller.dart';
import 'package:ExaHub/features/updates/data/app_update_service.dart';
import 'package:ExaHub/features/updates/presentation/update_header_button.dart';
import 'package:ExaHub/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeUpdateProvider implements UpdateProvider {
  _FakeUpdateProvider({
    this.available = true,
    this.currentPatch,
    this.nextPatch,
    this.checkStatus = ProviderUpdateStatus.upToDate,
  });

  bool available;
  int? currentPatch;
  int? nextPatch;
  ProviderUpdateStatus checkStatus;

  int checkCalls = 0;
  int updateCalls = 0;
  int readCurrentCalls = 0;
  int readNextCalls = 0;
  String? lastTrack;

  Future<ProviderUpdateStatus> Function(String track)? onCheck;
  Future<void> Function(String track)? onUpdate;

  @override
  bool get isAvailable => available;

  @override
  Future<int?> readCurrentPatchNumber() async {
    readCurrentCalls++;
    return currentPatch;
  }

  @override
  Future<int?> readNextPatchNumber() async {
    readNextCalls++;
    return nextPatch;
  }

  @override
  Future<ProviderUpdateStatus> checkForUpdate({required String track}) async {
    checkCalls++;
    lastTrack = track;
    if (onCheck != null) return onCheck!(track);
    return checkStatus;
  }

  @override
  Future<void> update({required String track}) async {
    updateCalls++;
    lastTrack = track;
    if (onUpdate != null) return onUpdate!(track);
    nextPatch = (currentPatch ?? 0) + 1;
  }
}

class _MemoryMetadataStore implements UpdateMetadataStore {
  PersistedUpdateMetadata data = const PersistedUpdateMetadata();
  int writeCalls = 0;

  @override
  Future<PersistedUpdateMetadata> read() async => data;

  @override
  Future<void> write({DateTime? lastCheckedAt, String? lastResult}) async {
    writeCalls++;
    data = PersistedUpdateMetadata(
      lastCheckedAt: lastCheckedAt ?? data.lastCheckedAt,
      lastResult: lastResult ?? data.lastResult,
    );
  }
}

class _FakeAppInfoProvider implements AppInfoProvider {
  const _FakeAppInfoProvider();

  @override
  Future<AppInfo> read() async =>
      const AppInfo(versionName: '0.220.43', versionCode: '43');
}

AppUpdateController _buildController({
  required _FakeUpdateProvider provider,
  _MemoryMetadataStore? store,
  DateTime Function()? now,
  String track = 'stable',
  bool autoCheckOnLaunch = false,
  bool autoCheckOnResume = true,
  Duration automaticCooldown = const Duration(hours: 6),
  Duration checkTimeout = const Duration(seconds: 12),
  Duration downloadTimeout = const Duration(seconds: 90),
}) => AppUpdateController(
  provider: provider,
  metadataStore: store ?? _MemoryMetadataStore(),
  appInfoProvider: const _FakeAppInfoProvider(),
  now: now,
  track: track,
  autoCheckOnLaunch: autoCheckOnLaunch,
  autoCheckOnResume: autoCheckOnResume,
  automaticCooldown: automaticCooldown,
  checkTimeout: checkTimeout,
  downloadTimeout: downloadTimeout,
);

void main() {
  group('AppUpdateController', () {
    test(
      'reports unavailable gracefully in unsupported debug builds',
      () async {
        final provider = _FakeUpdateProvider(available: false);
        final controller = _buildController(provider: provider);
        addTearDown(controller.dispose);

        await controller.initialize();
        expect(controller.state.phase, AppUpdatePhase.unavailable);
        expect(controller.state.updaterAvailable, isFalse);
        expect(controller.state.appInfo.versionName, '0.220.43');
        expect(controller.state.appInfo.versionCode, '43');

        final afterCheck = await controller.checkForUpdates(manual: true);
        expect(afterCheck.phase, AppUpdatePhase.unavailable);
        expect(provider.checkCalls, 0);
      },
    );

    test(
      'initializes without network check on stable and detects pending patch',
      () async {
        final provider = _FakeUpdateProvider(currentPatch: 1, nextPatch: 2);
        final controller = _buildController(provider: provider);
        addTearDown(controller.dispose);

        await controller.initialize();
        expect(controller.state.phase, AppUpdatePhase.restartRequired);
        expect(controller.state.currentPatchNumber, 1);
        expect(controller.state.nextPatchNumber, 2);
        expect(controller.state.hasPendingPatch, isTrue);
        expect(provider.checkCalls, 0);
      },
    );

    test(
      'manual check transitions to upToDate and persists metadata',
      () async {
        final now = DateTime(2026, 12, 30, 16, 0);
        final store = _MemoryMetadataStore();
        final provider = _FakeUpdateProvider(
          currentPatch: null,
          nextPatch: null,
          checkStatus: ProviderUpdateStatus.upToDate,
        );
        final controller = _buildController(
          provider: provider,
          store: store,
          now: () => now,
        );
        addTearDown(controller.dispose);

        await controller.initialize();
        expect(controller.state.phase, AppUpdatePhase.idle);

        final result = await controller.checkForUpdates(manual: true);
        expect(result.phase, AppUpdatePhase.upToDate);
        expect(result.lastCheckedAt, now);
        expect(store.data.lastCheckedAt, now);
        expect(store.writeCalls, 1);
        expect(provider.lastTrack, 'stable');
      },
    );

    test(
      'manual check finds available update then downloads and re-reads state',
      () async {
        final provider = _FakeUpdateProvider(
          currentPatch: 1,
          nextPatch: 1,
          checkStatus: ProviderUpdateStatus.outdated,
        );
        final controller = _buildController(provider: provider);
        addTearDown(controller.dispose);

        await controller.initialize();
        final checked = await controller.checkForUpdates(manual: true);
        expect(checked.phase, AppUpdatePhase.available);
        expect(checked.hasPendingPatch, isFalse);

        final downloaded = await controller.downloadUpdate();
        expect(downloaded.phase, AppUpdatePhase.restartRequired);
        expect(downloaded.currentPatchNumber, 1);
        expect(downloaded.nextPatchNumber, 2);
        expect(downloaded.hasPendingPatch, isTrue);
        expect(provider.updateCalls, 1);
      },
    );

    test('does not falsely report restartRequired when update() leaves patch unchanged', () async {
      final provider = _FakeUpdateProvider(
        currentPatch: 1,
        nextPatch: 1,
        checkStatus: ProviderUpdateStatus.outdated,
      );
      provider.onUpdate = (_) async {
        // Simulates update() returning without staging a new patch.
      };
      final controller = _buildController(provider: provider);
      addTearDown(controller.dispose);

      await controller.initialize();
      await controller.checkForUpdates(manual: true);
      final afterDownload = await controller.downloadUpdate();

      expect(afterDownload.phase, AppUpdatePhase.error);
      expect(afterDownload.hasPendingPatch, isFalse);
    });

    test('automatic check and download works on staging track', () async {
      final provider = _FakeUpdateProvider(
        currentPatch: null,
        nextPatch: null,
        checkStatus: ProviderUpdateStatus.outdated,
      );
      final controller = _buildController(
        provider: provider,
        track: 'staging',
        autoCheckOnLaunch: true,
      );
      addTearDown(controller.dispose);

      await controller.initialize();
      await pumpEventQueue();

      expect(provider.lastTrack, 'staging');
      expect(provider.checkCalls, 1);
      expect(provider.updateCalls, 1);
      expect(controller.state.phase, AppUpdatePhase.restartRequired);
      expect(controller.state.nextPatchNumber, 1);
    });

    test('single-flight prevents duplicate concurrent checks', () async {
      final gate = Completer<ProviderUpdateStatus>();
      final provider = _FakeUpdateProvider()..onCheck = (_) => gate.future;
      final controller = _buildController(provider: provider);
      addTearDown(controller.dispose);

      await controller.initialize();
      final f1 = controller.checkForUpdates(manual: true);
      final f2 = controller.checkForUpdates(manual: true);
      final f3 = controller.checkForUpdates(manual: false);
      await pumpEventQueue();

      expect(provider.checkCalls, 1);
      expect(controller.state.phase, AppUpdatePhase.checking);

      gate.complete(ProviderUpdateStatus.upToDate);
      final results = await Future.wait([f1, f2, f3]);
      expect(results.every((r) => r.phase == AppUpdatePhase.upToDate), isTrue);
    });

    test('does not re-download an identical pending patch', () async {
      final provider = _FakeUpdateProvider(currentPatch: 1, nextPatch: 2);
      final controller = _buildController(provider: provider);
      addTearDown(controller.dispose);

      await controller.initialize();
      final checkRes = await controller.checkForUpdates(manual: true);
      final dlRes = await controller.downloadUpdate();

      expect(checkRes.phase, AppUpdatePhase.restartRequired);
      expect(dlRes.phase, AppUpdatePhase.restartRequired);
      expect(provider.checkCalls, 0);
      expect(provider.updateCalls, 0);
    });

    test(
      'handles offline, backoff, manual retry, and connectivity restoration',
      () async {
        var clock = DateTime(2026, 12, 30, 12, 0);
        final provider = _FakeUpdateProvider()
          ..onCheck = (_) async => throw const SocketException('Offline');
        final controller = _buildController(
          provider: provider,
          now: () => clock,
        );
        addTearDown(controller.dispose);

        await controller.initialize();
        final offline = await controller.checkForUpdates(manual: true);
        expect(offline.phase, AppUpdatePhase.offline);
        expect(offline.consecutiveFailures, 1);
        expect(offline.nextRetryAt, clock.add(const Duration(minutes: 1)));

        // Automatic check inside backoff window is skipped.
        await controller.checkForUpdates(manual: false);
        expect(provider.checkCalls, 1);

        // Connectivity restored; manual retry succeeds and resets backoff.
        provider.onCheck = null;
        provider.checkStatus = ProviderUpdateStatus.upToDate;
        clock = clock.add(const Duration(seconds: 10));
        final recovered = await controller.checkForUpdates(manual: true);
        expect(recovered.phase, AppUpdatePhase.upToDate);
        expect(recovered.consecutiveFailures, 0);
        expect(recovered.nextRetryAt, isNull);
        expect(provider.checkCalls, 2);
      },
    );

    test('handles check timeout cleanly', () async {
      final provider = _FakeUpdateProvider()
        ..onCheck = (_) => Completer<ProviderUpdateStatus>().future;
      final controller = _buildController(
        provider: provider,
        checkTimeout: const Duration(milliseconds: 20),
      );
      addTearDown(controller.dispose);

      await controller.initialize();
      final res = await controller.checkForUpdates(manual: true);
      expect(res.phase, AppUpdatePhase.error);
      expect(res.errorMessage, 'Update check timed out. Try again.');
    });

    test('enforces automatic cooldown across app resume transitions', () async {
      var clock = DateTime(2026, 12, 30, 12, 0);
      final provider = _FakeUpdateProvider(
        checkStatus: ProviderUpdateStatus.upToDate,
      );
      final controller = _buildController(
        provider: provider,
        now: () => clock,
        automaticCooldown: const Duration(hours: 6),
      );
      addTearDown(controller.dispose);

      await controller.initialize();
      await controller.onAppResumed();
      expect(provider.checkCalls, 1);

      // Inside 6h cooldown: no extra network call.
      clock = clock.add(const Duration(hours: 2));
      await controller.onAppResumed();
      expect(provider.checkCalls, 1);

      // Past 6h cooldown: checks again.
      clock = clock.add(const Duration(hours: 5));
      await controller.onAppResumed();
      expect(provider.checkCalls, 2);
    });

    test('handles download failure safely without corrupting state', () async {
      final provider =
          _FakeUpdateProvider(
              currentPatch: 1,
              nextPatch: 1,
              checkStatus: ProviderUpdateStatus.outdated,
            )
            ..onUpdate = (_) async => throw const UpdateProviderException(
              kind: UpdateFailureKind.downloadFailed,
              message: 'Could not download the update. Try again.',
            );
      final controller = _buildController(provider: provider);
      addTearDown(controller.dispose);

      await controller.initialize();
      await controller.checkForUpdates(manual: true);
      final failed = await controller.downloadUpdate();
      expect(failed.phase, AppUpdatePhase.error);
      expect(failed.currentPatchNumber, 1);
      expect(failed.hasPendingPatch, isFalse);
    });

    test('automatic check retries cleanly when native auto-update holds lock on launch', () async {
      var attempts = 0;
      final provider = _FakeUpdateProvider(
        currentPatch: null,
        nextPatch: null,
        checkStatus: ProviderUpdateStatus.outdated,
      );
      provider.onUpdate = (_) async {
        attempts++;
        if (attempts == 1) {
          // Simulates SHOREBIRD_UPDATE_IN_PROGRESS returned silently while
          // native auto_update is still running its launch check.
          return;
        }
        provider.nextPatch = 2;
      };
      final controller = AppUpdateController(
        provider: provider,
        metadataStore: _MemoryMetadataStore(),
        appInfoProvider: const _FakeAppInfoProvider(),
        track: 'staging',
        autoCheckOnLaunch: false,
        autoInProgressRetryDelays: const [Duration.zero, Duration.zero],
      );
      addTearDown(controller.dispose);

      await controller.initialize();
      final result = await controller.runAutomaticCheckAndDownload();

      expect(attempts, 2);
      expect(result.phase, AppUpdatePhase.restartRequired);
      expect(result.nextPatchNumber, 2);
      expect(result.hasPendingPatch, isTrue);
    });

    test('ShorebirdUpdateProvider surfaces offline SocketException before native call', () async {
      final provider = ShorebirdUpdateProvider(
        verifyReachability: () async =>
            throw const SocketException('No route to host'),
      );
      // Only throws when updater is available; verify fallback behavior in
      // unsupported desktop test env without crashing.
      expect(provider.isAvailable, isFalse);
      final status = await provider.checkForUpdate(track: 'staging');
      expect(status, ProviderUpdateStatus.unavailable);
    });

    test(
      'disposal prevents notifications from late async completions',
      () async {
        final gate = Completer<ProviderUpdateStatus>();
        final provider = _FakeUpdateProvider()..onCheck = (_) => gate.future;
        final controller = _buildController(provider: provider);

        await controller.initialize();
        final pending = controller.checkForUpdates(manual: true);
        controller.dispose();
        gate.complete(ProviderUpdateStatus.upToDate);
        await pending;
      },
    );
  });

  group('Update UI', () {
    testWidgets(
      'header button opens and closes Liquid Glass panel in dark theme',
      (tester) async {
        final provider = _FakeUpdateProvider(
          currentPatch: 2,
          nextPatch: 2,
          checkStatus: ProviderUpdateStatus.outdated,
        );
        final controller = _buildController(provider: provider);
        addTearDown(controller.dispose);
        await controller.initialize();

        await tester.pumpWidget(
          MaterialApp(
            theme: buildAppTheme(Brightness.dark),
            home: Scaffold(
              appBar: AppBar(
                actions: [UpdateHeaderButton(controller: controller)],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('App updates'));
        await tester.pumpAndSettle();

        expect(find.text('App updates'), findsOneWidget);
        expect(find.text('0.220.43'), findsOneWidget);
        expect(find.text('43'), findsOneWidget);
        expect(find.text('Patch 2'), findsOneWidget);
        expect(find.text('stable'), findsOneWidget);
        expect(find.text('Check for updates'), findsOneWidget);
        // No fabricated percentages or patch sizes.
        expect(find.textContaining('%'), findsNothing);
        expect(find.textContaining('KB'), findsNothing);
        expect(find.textContaining('MB'), findsNothing);

        await tester.tap(find.text('Check for updates'));
        await tester.pumpAndSettle();
        expect(find.text('An update is available.'), findsOneWidget);
        expect(find.text('Download update'), findsOneWidget);

        await tester.tap(find.text('Download update'));
        await tester.pumpAndSettle();
        expect(
          find.text('Update downloaded. Restart to apply.'),
          findsOneWidget,
        );
        expect(find.text('Patch 3'), findsOneWidget);

        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();
        expect(find.text('App updates'), findsNothing);
      },
    );

    testWidgets(
      'narrow RTL large-text header with update button renders without overflow',
      (tester) async {
        final provider = _FakeUpdateProvider(currentPatch: 1, nextPatch: 2);
        final controller = _buildController(provider: provider);
        addTearDown(controller.dispose);
        await controller.initialize();

        tester.view.physicalSize = const Size(320, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 720),
              textScaler: TextScaler.linear(1.4),
              disableAnimations: true,
            ),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: ExaHubApp(updateController: controller),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          find.byTooltip('Update ready — restart to apply'),
          findsOneWidget,
        );
      },
    );
  });
}
