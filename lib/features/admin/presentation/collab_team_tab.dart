import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/liquid_glass.dart';
import '../../../app/theme.dart';
import '../data/admin_api_client.dart';

class CollabTeamTab extends StatefulWidget {
  const CollabTeamTab({
    super.key,
    required this.session,
    required this.users,
    required this.loading,
    required this.onRefresh,
    required this.onCreateUser,
    required this.onUpdateUser,
    required this.onArchiveUser,
  });

  final AdminSession session;
  final List<Map<String, dynamic>> users;
  final bool loading;
  final Future<void> Function() onRefresh;
  final Future<Map<String, dynamic>> Function({
    required String fullName,
    required String email,
    required String role,
    required List<Map<String, dynamic>> scopes,
  }) onCreateUser;
  final Future<void> Function({
    required int id,
    String? status,
    bool? revokeSessions,
    bool? revokeInvitations,
    List<Map<String, dynamic>>? scopes,
  }) onUpdateUser;
  final Future<void> Function(int id) onArchiveUser;

  @override
  State<CollabTeamTab> createState() => _CollabTeamTabState();
}

class _CollabTeamTabState extends State<CollabTeamTab> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _facultyController = TextEditingController();
  final TextEditingController _deptController = TextEditingController();
  final TextEditingController _yearController = TextEditingController();
  final TextEditingController _moduleController = TextEditingController();
  String _role = 'contributor';
  String? _lastInviteUrl;
  bool _creating = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _facultyController.dispose();
    _deptController.dispose();
    _yearController.dispose();
    _moduleController.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    if (name.length < 2 || !email.contains('@')) {
      showLiquidGlassSnackBar(
        context,
        'Enter a valid name and Google email.',
        isError: true,
      );
      return;
    }
    final scope = <String, dynamic>{
      if (_facultyController.text.trim().isNotEmpty)
        'facultyId': _facultyController.text.trim().toLowerCase(),
      if (_deptController.text.trim().isNotEmpty)
        'departmentId': _deptController.text.trim().toLowerCase(),
      if (_yearController.text.trim().isNotEmpty)
        'yearId': _yearController.text.trim().toLowerCase(),
      if (_moduleController.text.trim().isNotEmpty)
        'moduleId': _moduleController.text.trim().toLowerCase(),
    };

    setState(() => _creating = true);
    try {
      final result = await widget.onCreateUser(
        fullName: name,
        email: email,
        role: widget.session.isOwner ? _role : 'contributor',
        scopes: scope.isEmpty ? const [] : [scope],
      );
      final invitePath =
          (result['invitation'] as Map<String, dynamic>?)?['invitePath']
              as String?;
      if (mounted) {
        _nameController.clear();
        _emailController.clear();
        setState(() {
          _lastInviteUrl = invitePath != null
              ? 'https://www.saoudi.online$invitePath'
              : null;
        });
      }
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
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
          LiquidGlassCard(
            minHeight: 0,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.session.isOwner
                      ? 'Add Editor or Contributor'
                      : 'Add Contributor (managed by you)',
                  style: ExaTypography.cardTitle(scheme.onSurface),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _nameController,
                  decoration: const InputDecoration(labelText: 'Full name'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Google email'),
                ),
                if (widget.session.isOwner) ...[
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: _role,
                    decoration: const InputDecoration(labelText: 'Role'),
                    items: const [
                      DropdownMenuItem(
                        value: 'contributor',
                        child: Text('Contributor'),
                      ),
                      DropdownMenuItem(value: 'editor', child: Text('Editor')),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _role = v);
                    },
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _facultyController,
                        decoration: const InputDecoration(
                          labelText: 'Faculty ID',
                          hintText: 'fst',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _deptController,
                        decoration: const InputDecoration(
                          labelText: 'Dept ID',
                          hintText: 'mi',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _yearController,
                        decoration: const InputDecoration(
                          labelText: 'Year ID',
                          hintText: 'l1 (opt)',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _moduleController,
                        decoration: const InputDecoration(
                          labelText: 'Module ID',
                          hintText: 'optional',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                LiquidGlassButton(
                  label: 'Create & generate invite',
                  icon: Icons.person_add_alt_1_rounded,
                  loading: _creating,
                  onPressed: _creating ? null : _create,
                ),
                if (_lastInviteUrl != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'One-time invite link (share securely):',
                          style: ExaTypography.cardSubtitle(scheme.primary),
                        ),
                        const SizedBox(height: 4),
                        SelectableText(
                          _lastInviteUrl!,
                          style: ExaTypography.cardSubtitle(scheme.onSurface),
                        ),
                        TextButton.icon(
                          onPressed: () {
                            Clipboard.setData(
                              ClipboardData(text: _lastInviteUrl!),
                            );
                            showLiquidGlassSnackBar(
                              context,
                              'Invite link copied.',
                            );
                          },
                          icon: const Icon(Icons.copy_rounded, size: 16),
                          label: const Text('Copy link'),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            widget.session.isOwner
                ? 'Administrative accounts'
                : 'Contributors you manage',
            style: ExaTypography.sectionLabel(scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          if (widget.loading && widget.users.isEmpty)
            const GlassSkeleton(itemCount: 3)
          else if (widget.users.isEmpty)
            LiquidGlassCard(
              minHeight: 0,
              padding: const EdgeInsets.all(18),
              child: Text(
                'No accounts found.',
                style: ExaTypography.cardSubtitle(scheme.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
            )
          else
            ...widget.users.map((u) {
              final id = (u['id'] as num?)?.toInt() ?? 0;
              final role = '${u['role'] ?? ''}';
              final status = '${u['status'] ?? ''}';
              final name = '${u['fullName'] ?? u['login'] ?? ''}';
              final email = '${u['email'] ?? u['login'] ?? ''}';
              final isOwnerRow = role == 'owner';
              final canAct = !isOwnerRow && status != 'archived';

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
                              name,
                              style: ExaTypography.cardTitle(scheme.onSurface),
                            ),
                          ),
                          Text(
                            '${role.toUpperCase()} · ${status.toUpperCase()}',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: scheme.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        email,
                        style: ExaTypography.cardSubtitle(
                          scheme.onSurfaceVariant,
                        ),
                      ),
                      if (canAct) ...[
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton(
                              onPressed: () => widget.onUpdateUser(
                                id: id,
                                status: status == 'suspended'
                                    ? 'active'
                                    : 'suspended',
                                revokeSessions: status != 'suspended',
                              ),
                              child: Text(
                                status == 'suspended'
                                    ? 'Reactivate'
                                    : 'Suspend',
                              ),
                            ),
                            OutlinedButton(
                              onPressed: () => widget.onUpdateUser(
                                id: id,
                                revokeSessions: true,
                              ),
                              child: const Text('Revoke sessions'),
                            ),
                            OutlinedButton(
                              onPressed: () => widget.onArchiveUser(id),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: scheme.error,
                              ),
                              child: const Text('Archive'),
                            ),
                          ],
                        ),
                      ],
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
