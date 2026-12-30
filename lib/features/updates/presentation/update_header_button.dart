import 'package:material_ui/material_ui.dart';

import '../../../app/liquid_glass.dart';
import '../../../app/theme.dart';
import '../data/app_update_controller.dart';
import 'update_panel.dart';

/// Compact 3D Liquid Glass header orb displaying live OTA update status.
class UpdateHeaderButton extends StatelessWidget {
  const UpdateHeaderButton({super.key, required this.controller});

  final AppUpdateController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final state = controller.state;
      final dark = Theme.of(context).brightness == Brightness.dark;
      final fg = dark ? ExaColors.darkTextPrimary : ExaColors.lightTextPrimary;
      final reduceMotion = MediaQuery.disableAnimationsOf(context);

      final isBusy =
          state.phase == AppUpdatePhase.checking ||
          state.phase == AppUpdatePhase.downloading;

      final indicatorColor = switch (state.phase) {
        AppUpdatePhase.available =>
          dark ? ExaColors.blueSoft : ExaColors.blueBright,
        AppUpdatePhase.restartRequired => ExaColors.forestLight,
        AppUpdatePhase.offline || AppUpdatePhase.error =>
          dark ? ExaColors.darkDestructiveText : ExaColors.burgundyLight,
        _ => null,
      };

      final tooltip = switch (state.phase) {
        AppUpdatePhase.checking => 'Checking for updates',
        AppUpdatePhase.downloading => 'Downloading update',
        AppUpdatePhase.available => 'Update available',
        AppUpdatePhase.restartRequired => 'Update ready — restart to apply',
        AppUpdatePhase.offline => 'Updates offline',
        AppUpdatePhase.error => 'Update check failed',
        AppUpdatePhase.upToDate => 'App is up to date',
        AppUpdatePhase.unavailable ||
        AppUpdatePhase.unsupported => 'App updates unavailable in this build',
        AppUpdatePhase.initializing || AppUpdatePhase.idle => 'App updates',
      };

      final iconChild = Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          if (isBusy && !reduceMotion)
            SizedBox(
              width: 19,
              height: 19,
              child: CircularProgressIndicator(strokeWidth: 2, color: fg),
            )
          else
            Icon(
              state.phase == AppUpdatePhase.restartRequired
                  ? Icons.system_update_alt_rounded
                  : Icons.system_update_rounded,
              size: 20,
              color: fg,
            ),
          if (indicatorColor != null)
            PositionedDirectional(
              top: -2,
              end: -2,
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: indicatorColor,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: dark
                        ? const Color(0xFF0A1D33)
                        : Colors.white.withValues(alpha: 0.92),
                    width: 1.4,
                  ),
                ),
              ),
            ),
        ],
      );

      return LiquidGlassIconButton(
        icon: Icons.system_update_rounded,
        tooltip: tooltip,
        iconChild: iconChild,
        onPressed: () => showUpdatePanel(context, controller),
      );
    },
  );
}
