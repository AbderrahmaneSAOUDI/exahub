import 'package:material_ui/material_ui.dart';

import '../../../app/liquid_glass.dart';
import '../../../app/theme.dart';
import '../data/admin_api_client.dart';

class CollabDashboardTab extends StatelessWidget {
  const CollabDashboardTab({
    super.key,
    required this.session,
    required this.stats,
    required this.notifications,
    required this.loading,
    required this.onRefresh,
    required this.onMarkNotificationRead,
    required this.onOpenAuditLog,
  });

  final AdminSession session;
  final Map<String, dynamic>? stats;
  final List<Map<String, dynamic>> notifications;
  final bool loading;
  final Future<void> Function() onRefresh;
  final Future<void> Function(String id) onMarkNotificationRead;
  final VoidCallback? onOpenAuditLog;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final personal = stats?['personal'] as Map<String, dynamic>?;
    final global = session.isOwner
        ? (stats?['global'] as Map<String, dynamic>?)
        : null;

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          ExaSpacing.screenHorizontal,
          12,
          ExaSpacing.screenHorizontal,
          28,
        ),
        children: [
          LiquidGlassCard(
            minHeight: 0,
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(
                  session.isOwner
                      ? Icons.shield_outlined
                      : session.isEditor
                      ? Icons.verified_user_outlined
                      : Icons.person_outline_rounded,
                  color: scheme.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        session.login,
                        style: ExaTypography.cardTitle(scheme.onSurface),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${session.role.toUpperCase()} · ${session.isOwner ? 'Global + personal statistics' : 'Personal statistics only'}',
                        style: ExaTypography.cardSubtitle(
                          scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: ExaSpacing.sectionGap),
          if (loading && stats == null)
            const GlassSkeleton(itemCount: 3)
          else ...[
            Text(
              'Personal statistics',
              style: ExaTypography.sectionLabel(scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            _StatsGrid(
              items: [
                ('Uploaded', '${personal?['uploadedFiles'] ?? 0}'),
                ('Pending', '${personal?['pendingSubmissions'] ?? 0}'),
                ('Revisions', '${personal?['changesRequested'] ?? 0}'),
                ('Published', '${personal?['publishedMaterials'] ?? 0}'),
                ('Rejected', '${personal?['rejectedSubmissions'] ?? 0}'),
                ('Deletions', '${personal?['deletionRequests'] ?? 0}'),
              ],
            ),
            if (global != null) ...[
              const SizedBox(height: ExaSpacing.sectionGap),
              Text(
                'Global ecosystem (Owner)',
                style: ExaTypography.sectionLabel(scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 8),
              _StatsGrid(
                items: [
                  ('Editors', '${global['editorsCount'] ?? 0}'),
                  ('Contributors', '${global['contributorsCount'] ?? 0}'),
                  ('Pending subs', '${global['pendingSubmissions'] ?? 0}'),
                  ('Del. queue', '${global['pendingDeletionRequests'] ?? 0}'),
                  ('Hidden items', '${global['activeHiddenItems'] ?? 0}'),
                  ('Failed pub.', '${global['failedPublications'] ?? 0}'),
                ],
              ),
              if (onOpenAuditLog != null) ...[
                const SizedBox(height: 12),
                LiquidGlassButton(
                  label: 'View Audit Log',
                  icon: Icons.history_rounded,
                  style: LiquidGlassButtonStyle.secondary,
                  onPressed: onOpenAuditLog,
                ),
              ],
            ],
          ],
          const SizedBox(height: ExaSpacing.sectionGap),
          Text(
            'Authorized academic scopes',
            style: ExaTypography.sectionLabel(scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          if (session.scopes.isEmpty)
            LiquidGlassCard(
              minHeight: 0,
              padding: const EdgeInsets.all(14),
              child: Text(
                'No academic scope is assigned yet.',
                style: ExaTypography.cardSubtitle(scheme.onSurfaceVariant),
              ),
            )
          else
            ...session.scopes.map((scope) {
              final label = [
                scope['facultyId'],
                scope['departmentId'],
                scope['domainId'],
                scope['specialtyId'],
                scope['yearId'],
                scope['semesterId'],
                scope['moduleId'],
                scope['materialType'],
              ].whereType<String>().where((s) => s.isNotEmpty).join(' / ');
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: LiquidGlassCard(
                  minHeight: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  child: Text(
                    label.isEmpty ? 'Global scope' : label,
                    style: ExaTypography.cardSubtitle(scheme.onSurface),
                  ),
                ),
              );
            }),
          const SizedBox(height: ExaSpacing.sectionGap),
          Text(
            'Notifications',
            style: ExaTypography.sectionLabel(scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          if (notifications.isEmpty)
            LiquidGlassCard(
              minHeight: 0,
              padding: const EdgeInsets.all(14),
              child: Text(
                'No notifications yet.',
                style: ExaTypography.cardSubtitle(scheme.onSurfaceVariant),
              ),
            )
          else
            ...notifications.take(20).map((n) {
              final id = '${n['id'] ?? ''}';
              final read = n['readAt'] != null;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: LiquidGlassCard(
                  minHeight: 0,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${n['title'] ?? 'Update'}',
                              style: ExaTypography.cardTitle(
                                read
                                    ? scheme.onSurfaceVariant
                                    : scheme.onSurface,
                              ),
                            ),
                          ),
                          if (!read && id.isNotEmpty)
                            TextButton(
                              onPressed: () => onMarkNotificationRead(id),
                              child: const Text('Mark read'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${n['body'] ?? ''}',
                        style: ExaTypography.cardSubtitle(
                          scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.items});

  final List<(String, String)> items;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final scaler = MediaQuery.textScalerOf(context);
    final tileHeight = (scaler.scale(19) * 1.2 + scaler.scale(12.5) * 1.3 + 28)
        .clamp(76.0, 128.0);
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        mainAxisExtent: tileHeight,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final (label, value) = items[index];
        return LiquidGlassCard(
          minHeight: 0,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  style: ExaTypography.appBarTitle(scheme.onSurface),
                  maxLines: 1,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                style: ExaTypography.cardSubtitle(scheme.onSurfaceVariant),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        );
      },
    );
  }
}
