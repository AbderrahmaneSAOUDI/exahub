import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/liquid_glass.dart';
import '../../../app/theme.dart';

final Uri exaHubAdminDashboardUri = Uri(
  scheme: 'https',
  host: 'www.saoudi.online',
  path: '/exahub-admin/',
);

typedef AdminDashboardLauncher = Future<bool> Function(Uri uri);

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key, this.launchDashboard});

  final AdminDashboardLauncher? launchDashboard;

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  bool _opening = false;

  Future<void> _openDashboard() async {
    if (_opening) return;
    setState(() => _opening = true);
    try {
      final launch =
          widget.launchDashboard ??
          (uri) => launchUrl(uri, mode: LaunchMode.externalApplication);
      final opened = await launch(exaHubAdminDashboardUri);
      if (!opened && mounted) {
        showLiquidGlassSnackBar(
          context,
          'Could not open ExaHub Admin. Try again.',
          isError: true,
        );
      }
    } on Object {
      if (mounted) {
        showLiquidGlassSnackBar(
          context,
          'Could not open ExaHub Admin. Try again.',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) => LiquidGlassScaffold(
    ambientVariant: AmbientVariant.admin,
    appBar: const LiquidGlassAppBar(title: 'Admin'),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(
        ExaSpacing.screenHorizontal,
        20,
        ExaSpacing.screenHorizontal,
        24,
      ),
      children: [
        LiquidGlassCard(
          minHeight: 0,
          padding: const EdgeInsetsDirectional.fromSTEB(20, 22, 20, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.admin_panel_settings_outlined,
                size: 30,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 16),
              Text(
                'Manage academic documents securely',
                style: ExaTypography.cardTitle(
                  Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Sign in to the ExaHub Admin dashboard in your browser to '
                'upload, edit, replace, and remove documents.',
                style: ExaTypography.cardSubtitle(
                  Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'The dashboard handles sign-in and document changes. This app '
                'does not ask for a GitHub token.',
                style: ExaTypography.cardSubtitle(
                  Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        LiquidGlassButton(
          label: 'Open ExaHub Admin in browser',
          icon: Icons.open_in_browser_rounded,
          loading: _opening,
          onPressed: _opening ? null : _openDashboard,
        ),
      ],
    ),
  );
}
