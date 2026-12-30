import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/liquid_glass.dart';
import '../../../app/theme.dart';
import '../data/app_update_controller.dart';

/// Opens the compact Liquid Glass update sheet matching ExaHub's panel motion.
Future<void> showUpdatePanel(
  BuildContext context,
  AppUpdateController controller,
) {
  unawaited(controller.refreshLocalPatchState());
  return showLiquidGlassBottomSheet<void>(
    context: context,
    builder: (sheetContext) => _UpdatePanelSheet(
      controller: controller,
      onClose: () => Navigator.of(sheetContext).pop(),
    ),
  );
}

class _UpdatePanelSheet extends StatelessWidget {
  const _UpdatePanelSheet({required this.controller, required this.onClose});

  final AppUpdateController controller;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final state = controller.state;
      final dark = Theme.of(context).brightness == Brightness.dark;
      final primaryInk = dark
          ? ExaColors.darkTextPrimary
          : ExaColors.lightTextPrimary;
      final secondaryInk = dark
          ? ExaColors.darkTextSecondary
          : ExaColors.lightTextSecondary;
      final dividerColor = dark
          ? ExaColors.darkDivider
          : ExaColors.lightDivider;
      final reduceMotion = MediaQuery.disableAnimationsOf(context);

      final isBusy =
          state.phase == AppUpdatePhase.checking ||
          state.phase == AppUpdatePhase.downloading;

      final versionLabel = state.appInfo.hasVersion
          ? state.appInfo.versionName
          : 'Unavailable';
      final buildLabel = state.appInfo.versionCode.isNotEmpty
          ? state.appInfo.versionCode
          : '—';
      final currentPatchLabel = state.updaterAvailable
          ? (state.currentPatchNumber != null
                ? 'Patch ${state.currentPatchNumber}'
                : 'Base release')
          : 'Unavailable';
      final pendingPatchLabel = state.hasPendingPatch
          ? 'Patch ${state.nextPatchNumber}'
          : null;
      final lastCheckedLabel = state.lastCheckedAt != null
          ? _formatTimestamp(state.lastCheckedAt!)
          : 'Not checked yet';

      final statusIcon = switch (state.phase) {
        AppUpdatePhase.upToDate => Icons.check_circle_outline_rounded,
        AppUpdatePhase.available => Icons.cloud_download_outlined,
        AppUpdatePhase.restartRequired => Icons.restart_alt_rounded,
        AppUpdatePhase.offline => Icons.wifi_off_rounded,
        AppUpdatePhase.error => Icons.error_outline_rounded,
        AppUpdatePhase.unavailable ||
        AppUpdatePhase.unsupported => Icons.info_outline_rounded,
        _ => Icons.system_update_rounded,
      };
      final statusColor = switch (state.phase) {
        AppUpdatePhase.upToDate || AppUpdatePhase.restartRequired =>
          dark ? const Color(0xFF7EC572) : ExaColors.forest,
        AppUpdatePhase.available =>
          dark ? ExaColors.blueSoft : ExaColors.blueBright,
        AppUpdatePhase.offline || AppUpdatePhase.error =>
          dark ? ExaColors.darkDestructiveText : ExaColors.lightDestructiveText,
        _ => primaryInk,
      };

      final List<Widget> actions = switch (state.phase) {
        AppUpdatePhase.checking => [
          const LiquidGlassButton(
            label: 'Checking for updates…',
            loading: true,
            onPressed: null,
          ),
          LiquidGlassButton(
            label: 'Close',
            style: LiquidGlassButtonStyle.secondary,
            onPressed: onClose,
          ),
        ],
        AppUpdatePhase.downloading => [
          const LiquidGlassButton(
            label: 'Downloading update…',
            loading: true,
            onPressed: null,
          ),
          LiquidGlassButton(
            label: 'Close',
            style: LiquidGlassButtonStyle.secondary,
            onPressed: onClose,
          ),
        ],
        AppUpdatePhase.available => [
          LiquidGlassButton(
            label: 'Download update',
            icon: Icons.cloud_download_outlined,
            style: LiquidGlassButtonStyle.primary,
            onPressed: () {
              unawaited(controller.downloadUpdate());
            },
          ),
          LiquidGlassButton(
            label: 'Close',
            style: LiquidGlassButtonStyle.secondary,
            onPressed: onClose,
          ),
        ],
        AppUpdatePhase.offline || AppUpdatePhase.error => [
          LiquidGlassButton(
            label: 'Retry',
            icon: Icons.refresh_rounded,
            style: LiquidGlassButtonStyle.primary,
            onPressed: () {
              unawaited(controller.checkForUpdates(manual: true));
            },
          ),
          LiquidGlassButton(
            label: 'Close',
            style: LiquidGlassButtonStyle.secondary,
            onPressed: onClose,
          ),
        ],
        AppUpdatePhase.restartRequired ||
        AppUpdatePhase.unavailable ||
        AppUpdatePhase.unsupported => [
          LiquidGlassButton(
            label: 'Close',
            style: LiquidGlassButtonStyle.primary,
            onPressed: onClose,
          ),
        ],
        _ => [
          LiquidGlassButton(
            label: 'Check for updates',
            icon: Icons.refresh_rounded,
            style: LiquidGlassButtonStyle.primary,
            onPressed: () {
              unawaited(controller.checkForUpdates(manual: true));
            },
          ),
          LiquidGlassButton(
            label: 'Close',
            style: LiquidGlassButtonStyle.secondary,
            onPressed: onClose,
          ),
        ],
      };

      return LiquidGlassBottomSheet(
        title: 'App updates',
        destructiveTint: state.phase == AppUpdatePhase.error,
        body: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.56,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(statusIcon, size: 20, color: statusColor),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            state.statusMessage,
                            style: ExaTypography.body(statusColor),
                          ),
                          if (state.phase ==
                              AppUpdatePhase.restartRequired) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Close and reopen ExaHub to apply the update.',
                              style: ExaTypography.cardSubtitle(secondaryInk),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                if (isBusy) ...[
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(ExaRadii.pill),
                    child: SizedBox(
                      height: 4,
                      child: LinearProgressIndicator(
                        value: reduceMotion ? 0.5 : null,
                        backgroundColor: dark
                            ? Colors.white.withValues(alpha: 0.14)
                            : const Color(0x22011047),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          dark ? ExaColors.blueSoft : ExaColors.navy,
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                LiquidGlassSurface(
                  variant: LiquidGlassVariant.card,
                  radius: ExaRadii.card,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _MetaRow(label: 'Version', value: versionLabel),
                      Divider(height: 16, color: dividerColor),
                      _MetaRow(label: 'Build / versionCode', value: buildLabel),
                      Divider(height: 16, color: dividerColor),
                      _MetaRow(
                        label: 'Current patch',
                        value: currentPatchLabel,
                      ),
                      if (pendingPatchLabel != null) ...[
                        Divider(height: 16, color: dividerColor),
                        _MetaRow(
                          label: 'Pending patch',
                          value: pendingPatchLabel,
                          highlightColor: dark
                              ? const Color(0xFF7EC572)
                              : ExaColors.forest,
                        ),
                      ],
                      Divider(height: 16, color: dividerColor),
                      _MetaRow(label: 'Track', value: state.track),
                      Divider(height: 16, color: dividerColor),
                      _MetaRow(label: 'Last checked', value: lastCheckedLabel),
                    ],
                  ),
                ),
                if (state.nativeAutoUpdateEnabled &&
                    state.updaterAvailable) ...[
                  const SizedBox(height: 12),
                  Text(
                    state.track == 'stable'
                        ? 'Automatic background updates are managed by Shorebird on the stable track.'
                        : 'Native background updates check stable on launch. This build checks ${state.track}.',
                    style: ExaTypography.cardSubtitle(secondaryInk),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'OTA acceptance marker: MANUAL-A',
                    style: ExaTypography.cardSubtitle(primaryInk),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: actions,
      );
    },
  );

  static String _formatTimestamp(DateTime timestamp) {
    final local = timestamp.toLocal();
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    final h = local.hour.toString().padLeft(2, '0');
    final min = local.minute.toString().padLeft(2, '0');
    return '$y-$m-$d $h:$min';
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({
    required this.label,
    required this.value,
    this.highlightColor,
  });

  final String label;
  final String value;
  final Color? highlightColor;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final primaryInk =
        highlightColor ??
        (dark ? ExaColors.darkTextPrimary : ExaColors.lightTextPrimary);
    final secondaryInk = dark
        ? ExaColors.darkTextSecondary
        : ExaColors.lightTextSecondary;

    return Row(
      children: [
        Expanded(
          child: Text(label, style: ExaTypography.cardSubtitle(secondaryInk)),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: ExaTypography.cardTitle(primaryInk).copyWith(fontSize: 13.5),
          ),
        ),
      ],
    );
  }
}
