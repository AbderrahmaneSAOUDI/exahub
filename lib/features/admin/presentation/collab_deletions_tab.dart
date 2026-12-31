import 'package:material_ui/material_ui.dart';

import '../../../app/liquid_glass.dart';
import '../../../app/theme.dart';
import '../../catalog/models/catalog.dart';
import '../data/admin_api_client.dart';

class CollabDeletionsTab extends StatefulWidget {
  const CollabDeletionsTab({
    super.key,
    required this.session,
    required this.catalog,
    required this.items,
    required this.loading,
    required this.showQueue,
    required this.onToggleQueue,
    required this.onRefresh,
    required this.onCreate,
    required this.onAction,
  });

  final AdminSession session;
  final Catalog catalog;
  final List<Map<String, dynamic>> items;
  final bool loading;
  final bool showQueue;
  final ValueChanged<bool> onToggleQueue;
  final Future<void> Function() onRefresh;
  final Future<void> Function({
    required String examId,
    required String facultyId,
    required String departmentId,
    required String yearId,
    required String semesterId,
    required String moduleId,
    required String reason,
  }) onCreate;
  final Future<void> Function(String id, String action, {String? note}) onAction;

  @override
  State<CollabDeletionsTab> createState() => _CollabDeletionsTabState();
}

class _CollabDeletionsTabState extends State<CollabDeletionsTab> {
  final TextEditingController _reasonController = TextEditingController();
  String? _selectedExamId;
  bool _submitting = false;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  List<
    ({
      String examId,
      String title,
      String facultyId,
      String departmentId,
      String yearId,
      String semesterId,
      String moduleId,
    })
  >
  _flattenCatalog() {
    final out =
        <
          ({
            String examId,
            String title,
            String facultyId,
            String departmentId,
            String yearId,
            String semesterId,
            String moduleId,
          })
        >[];
    for (final f in widget.catalog.faculties) {
      for (final d in f.departments) {
        for (final y in d.years) {
          for (final s in y.semesters) {
            for (final m in s.modules) {
              for (final e in m.exams) {
                out.add((
                  examId: e.id,
                  title: '${e.title} (${m.name})',
                  facultyId: f.id,
                  departmentId: d.id,
                  yearId: y.id,
                  semesterId: s.id,
                  moduleId: m.id,
                ));
              }
            }
          }
        }
      }
    }
    return out;
  }

  Future<void> _submitRequest() async {
    final exams = _flattenCatalog();
    final selected = exams.where((e) => e.examId == _selectedExamId).firstOrNull;
    final reason = _reasonController.text.trim();
    if (selected == null || reason.length < 5) {
      showLiquidGlassSnackBar(
        context,
        'Choose a material and enter a reason (min 5 chars).',
        isError: true,
      );
      return;
    }
    setState(() => _submitting = true);
    try {
      await widget.onCreate(
        examId: selected.examId,
        facultyId: selected.facultyId,
        departmentId: selected.departmentId,
        yearId: selected.yearId,
        semesterId: selected.semesterId,
        moduleId: selected.moduleId,
        reason: reason,
      );
      if (mounted) {
        _reasonController.clear();
        setState(() => _selectedExamId = null);
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _promptRejectReason(String id) async {
    final controller = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reject & restore'),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Reason (material restores if no other hold remains)',
          ),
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
            child: const Text('Reject'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (note != null && note.length >= 3) {
      await widget.onAction(id, 'reject', note: note);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final canReview =
        widget.session.isOwner ||
        widget.session.hasPermission('review:deletion');
    final canRequest =
        widget.session.isOwner ||
        widget.session.hasPermission('deletion:request');
    final exams = _flattenCatalog();
    final safeExamId = exams.any((e) => e.examId == _selectedExamId)
        ? _selectedExamId
        : null;

    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          ExaSpacing.screenHorizontal,
          12,
          ExaSpacing.screenHorizontal,
          28,
        ),
        children: [
          if (canRequest) ...[
            LiquidGlassCard(
              minHeight: 0,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Request deletion',
                    style: ExaTypography.cardTitle(scheme.onSurface),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'An accepted request immediately hides the material from online students while preserving the file for review.',
                    style: ExaTypography.cardSubtitle(scheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    key: ValueKey('del_$safeExamId'),
                    initialValue: safeExamId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Select material',
                    ),
                    items: [
                      for (final e in exams)
                        DropdownMenuItem(
                          value: e.examId,
                          child: Text(e.title, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) => setState(() => _selectedExamId = v),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _reasonController,
                    maxLines: 2,
                    maxLength: 800,
                    decoration: const InputDecoration(
                      labelText: 'Reason (required)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  LiquidGlassButton(
                    label: 'Request deletion & hide',
                    icon: Icons.visibility_off_outlined,
                    style: LiquidGlassButtonStyle.destructive,
                    loading: _submitting,
                    onPressed: _submitting ? null : _submitRequest,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (canReview) ...[
            LiquidGlassSegmentedControl<bool>(
              values: const [false, true],
              selected: widget.showQueue,
              label: (q) => q ? 'Deletion Queue' : 'My Requests',
              onChanged: widget.onToggleQueue,
            ),
            const SizedBox(height: 12),
          ],
          if (widget.loading && widget.items.isEmpty)
            const GlassSkeleton(itemCount: 3)
          else if (widget.items.isEmpty)
            LiquidGlassCard(
              minHeight: 0,
              padding: const EdgeInsets.all(20),
              child: Text(
                'No deletion requests found.',
                style: ExaTypography.cardSubtitle(scheme.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
            )
          else
            ...widget.items.map((req) {
              final id = '${req['id'] ?? ''}';
              final status = '${req['status'] ?? ''}';
              final examId = '${req['examId'] ?? ''}';
              final reason = '${req['reason'] ?? ''}';
              final isMine =
                  (req['requestedBy'] as num?)?.toInt() == widget.session.id;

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
                              examId,
                              style: ExaTypography.cardTitle(scheme.onSurface),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            status.replaceAll('_', ' ').toUpperCase(),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: scheme.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        reason,
                        style: ExaTypography.cardSubtitle(
                          scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (canReview && status == 'pending_review') ...[
                            OutlinedButton(
                              onPressed: () => widget.onAction(id, 'approve'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: scheme.error,
                              ),
                              child: const Text('Approve deletion'),
                            ),
                            OutlinedButton(
                              onPressed: () => _promptRejectReason(id),
                              child: const Text('Reject & restore'),
                            ),
                          ],
                          if (isMine && status == 'pending_review')
                            OutlinedButton(
                              onPressed: () => widget.onAction(id, 'withdraw'),
                              child: const Text('Withdraw'),
                            ),
                          if (widget.session.isOwner && status == 'approved')
                            OutlinedButton(
                              onPressed: () => widget.onAction(id, 'restore'),
                              child: const Text('Restore visibility'),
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
