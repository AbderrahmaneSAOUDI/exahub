import 'package:material_ui/material_ui.dart';

import '../../../app/liquid_glass.dart';
import '../../../app/theme.dart';
import '../data/admin_api_client.dart';

class CollabSubmissionsTab extends StatelessWidget {
  const CollabSubmissionsTab({
    super.key,
    required this.session,
    required this.items,
    required this.loading,
    required this.showQueue,
    required this.onToggleQueue,
    required this.onRefresh,
    required this.onAction,
  });

  final AdminSession session;
  final List<Map<String, dynamic>> items;
  final bool loading;
  final bool showQueue;
  final ValueChanged<bool> onToggleQueue;
  final Future<void> Function() onRefresh;
  final Future<void> Function(String id, String action, {String? note}) onAction;

  Future<void> _promptReasonAndAct(
    BuildContext context,
    String id,
    String action,
    String title,
  ) async {
    final controller = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: const InputDecoration(hintText: 'Enter reason (min 3 chars)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final text = controller.text.trim();
              if (text.length >= 3) Navigator.of(dialogContext).pop(text);
            },
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (note != null && note.length >= 3) {
      await onAction(id, action, note: note);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final canReview = session.isOwner || session.hasPermission('review:content');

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
          if (canReview) ...[
            LiquidGlassSegmentedControl<bool>(
              values: const [false, true],
              selected: showQueue,
              label: (q) => q ? 'Review Queue' : 'My Submissions',
              onChanged: onToggleQueue,
            ),
            const SizedBox(height: 12),
          ],
          if (loading && items.isEmpty)
            const GlassSkeleton(itemCount: 4)
          else if (items.isEmpty)
            LiquidGlassCard(
              minHeight: 0,
              padding: const EdgeInsets.all(20),
              child: Text(
                showQueue
                    ? 'No submissions in your review scope.'
                    : 'You have not submitted any materials yet.',
                style: ExaTypography.cardSubtitle(scheme.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
            )
          else
            ...items.map((sub) {
              final id = '${sub['id'] ?? ''}';
              final status = '${sub['status'] ?? 'unknown'}';
              final title = '${sub['title'] ?? 'Untitled'}';
              final scope =
                  '${sub['facultyId'] ?? ''}/${sub['departmentId'] ?? ''}/${sub['yearId'] ?? ''}/${sub['semesterId'] ?? ''}/${sub['moduleId'] ?? ''}';
              final reviewNote = sub['reviewNote'] as String?;
              final pubError = sub['publicationError'] as String?;
              final isMine = (sub['submittedBy'] as num?)?.toInt() == session.id;

              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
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
                              title,
                              style: ExaTypography.cardTitle(scheme.onSurface),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.primary.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(
                                ExaRadii.pill,
                              ),
                            ),
                            child: Text(
                              status.replaceAll('_', ' ').toUpperCase(),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: scheme.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${sub['kind'] ?? ''} · $scope · ${sub['category'] ?? ''}',
                        style: ExaTypography.cardSubtitle(
                          scheme.onSurfaceVariant,
                        ),
                      ),
                      if (reviewNote != null && reviewNote.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Note: $reviewNote',
                          style: ExaTypography.cardSubtitle(scheme.onSurface),
                        ),
                      ],
                      if (pubError != null && pubError.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Publish error: $pubError',
                          style: ExaTypography.cardSubtitle(scheme.error),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (canReview && status == 'pending_review') ...[
                            _ActionChip(
                              label: 'Approve',
                              onTap: () => onAction(id, 'approve'),
                            ),
                            _ActionChip(
                              label: 'Changes',
                              onTap: () => _promptReasonAndAct(
                                context,
                                id,
                                'request_changes',
                                'Request changes',
                              ),
                            ),
                            _ActionChip(
                              label: 'Reject',
                              destructive: true,
                              onTap: () => _promptReasonAndAct(
                                context,
                                id,
                                'reject',
                                'Reject submission',
                              ),
                            ),
                          ],
                          if (canReview &&
                              (status == 'publication_failed' ||
                                  status == 'approved'))
                            _ActionChip(
                              label: 'Retry publish',
                              onTap: () => onAction(id, 'retry_publish'),
                            ),
                          if (isMine &&
                              (status == 'pending_review' ||
                                  status == 'changes_requested'))
                            _ActionChip(
                              label: 'Withdraw',
                              destructive: true,
                              onTap: () => onAction(id, 'withdraw'),
                            ),
                          if (isMine &&
                              (status == 'changes_requested' ||
                                  status == 'rejected'))
                            _ActionChip(
                              label: 'Resubmit',
                              onTap: () => onAction(id, 'resubmit'),
                            ),
                        ],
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

class _ActionChip extends StatelessWidget {
  const _ActionChip({
    required this.label,
    required this.onTap,
    this.destructive = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = destructive ? scheme.error : scheme.primary;
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: fg,
        side: BorderSide(color: fg.withValues(alpha: 0.45)),
        visualDensity: VisualDensity.compact,
        shape: const StadiumBorder(),
      ),
      child: Text(label),
    );
  }
}
