import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/liquid_glass.dart';
import '../../../app/theme.dart';
import '../../catalog/models/catalog.dart';
import '../data/admin_api_client.dart';

const Map<String, String> _permLabels = {
  'catalog:read': 'Browse catalog',
  'stats:personal': 'View own statistics',
  'submission:upload_single': 'Upload single PDF (review)',
  'submission:upload_batch': 'Batch upload PDFs (review)',
  'submission:edit_own': 'Edit own submissions',
  'material:edit_own': 'Update own materials',
  'deletion:request': 'Request deletion (hide)',
  'document:publish': 'Direct publish documents',
  'document:update': 'Direct edit metadata',
  'document:replace': 'Direct replace PDF',
  'document:delete': 'Delete authorized content',
  'document:delete_solution': 'Remove solution PDF',
  'solution:publish': 'Direct publish solutions',
  'solution:replace': 'Direct replace solutions',
  'review:content': 'Review submissions',
  'review:deletion': 'Review deletion requests',
  'contributors:create': 'Create Contributors',
  'contributors:update': 'Edit own Contributors',
  'contributors:suspend': 'Suspend own Contributors',
  'contributors:remove': 'Archive own Contributors',
};

const List<String> _contributorPerms = [
  'catalog:read',
  'stats:personal',
  'submission:upload_single',
  'submission:upload_batch',
  'submission:edit_own',
  'material:edit_own',
  'deletion:request',
];

const List<String> _editorPerms = [
  ..._contributorPerms,
  'document:publish',
  'document:update',
  'document:replace',
  'document:delete',
  'document:delete_solution',
  'solution:publish',
  'solution:replace',
  'review:content',
  'review:deletion',
  'contributors:create',
  'contributors:update',
  'contributors:suspend',
  'contributors:remove',
];

String formatAcademicScopeReadable(
  Map<String, dynamic> scope,
  Catalog catalog,
) {
  final facId = scope['facultyId'] as String?;
  final deptId = scope['departmentId'] as String?;
  final yearId = scope['yearId'] as String?;
  final semId = scope['semesterId'] as String?;
  final modId = scope['moduleId'] as String?;
  final type = scope['materialType'] as String?;
  final parts = <String>[];

  Faculty? fac;
  if (facId != null && facId.isNotEmpty) {
    fac = catalog.faculties.where((f) => f.id == facId).firstOrNull;
    parts.add(fac?.name ?? facId);
  }
  Department? dept;
  if (deptId != null && deptId.isNotEmpty) {
    dept = fac?.departments.where((d) => d.id == deptId).firstOrNull;
    parts.add(dept?.name ?? deptId);
  }
  YearLevel? year;
  if (yearId != null && yearId.isNotEmpty) {
    year = dept?.years.where((y) => y.id == yearId).firstOrNull;
    parts.add(year?.name ?? yearId);
  }
  Semester? sem;
  if (semId != null && semId.isNotEmpty) {
    sem = year?.semesters.where((s) => s.id == semId).firstOrNull;
    parts.add(sem?.name ?? semId);
  }
  if (modId != null && modId.isNotEmpty) {
    final mod = sem?.modules.where((m) => m.id == modId).firstOrNull;
    parts.add(mod?.name ?? modId);
  }
  if (type != null && type.isNotEmpty) {
    parts.add('[$type]');
  }
  return parts.isEmpty ? 'Global scope' : parts.join(' › ');
}

String _scopeKey(Map<String, dynamic> s) => [
  s['facultyId'] ?? '',
  s['departmentId'] ?? '',
  s['yearId'] ?? '',
  s['semesterId'] ?? '',
  s['moduleId'] ?? '',
  s['materialType'] ?? '',
].join('|');

class CollabTeamTab extends StatefulWidget {
  const CollabTeamTab({
    super.key,
    required this.session,
    required this.catalog,
    required this.users,
    required this.loading,
    required this.onRefresh,
    required this.onCreateUser,
    required this.onUpdateUser,
    required this.onArchiveUser,
  });

  final AdminSession session;
  final Catalog catalog;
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
    List<String>? permissions,
    List<Map<String, dynamic>>? scopes,
    int? managedBy,
  }) onUpdateUser;
  final Future<void> Function(int id) onArchiveUser;

  @override
  State<CollabTeamTab> createState() => _CollabTeamTabState();
}

class _CollabTeamTabState extends State<CollabTeamTab> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  String _role = 'contributor';
  List<Map<String, dynamic>> _selectedScopes = const [];
  String? _lastInviteUrl;
  bool _creating = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _searchController.dispose();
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

    setState(() => _creating = true);
    try {
      final result = await widget.onCreateUser(
        fullName: name,
        email: email,
        role: widget.session.isOwner ? _role : 'contributor',
        scopes: _selectedScopes,
      );
      final invitePath =
          (result['invitation'] as Map<String, dynamic>?)?['invitePath']
              as String?;
      if (mounted) {
        _nameController.clear();
        _emailController.clear();
        setState(() {
          _selectedScopes = const [];
          _lastInviteUrl = invitePath != null
              ? 'https://www.saoudi.online$invitePath'
              : null;
        });
      }
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<void> _openManageSheet(Map<String, dynamic> user) async {
    final id = (user['id'] as num?)?.toInt() ?? 0;
    final role = '${user['role'] ?? 'contributor'}';
    final name = '${user['fullName'] ?? user['login'] ?? ''}';
    final email = '${user['email'] ?? user['login'] ?? ''}';
    final initialPerms = ((user['permissions'] as List?) ?? const [])
        .whereType<String>()
        .toSet();
    final initialScopes = ((user['scopes'] as List?) ?? const [])
        .whereType<Map>()
        .map((m) => Map<String, dynamic>.from(m))
        .toList();
    final initialManager = (user['managedBy'] as num?)?.toInt();

    final managers = widget.users
        .where((m) {
          final mr = '${m['role'] ?? ''}';
          final ms = '${m['status'] ?? ''}';
          final mid = (m['id'] as num?)?.toInt() ?? 0;
          return (mr == 'owner' || mr == 'editor') &&
              ms == 'active' &&
              mid != id;
        })
        .toList(growable: false);

    final result =
        await showModalBottomSheet<
          ({
            List<String> permissions,
            List<Map<String, dynamic>> scopes,
            int? managedBy,
          })
        >(
          context: context,
          isScrollControlled: true,
          backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          builder: (sheetContext) => _ManageUserSheet(
            name: name,
            email: email,
            role: role,
            isOwnerActor: widget.session.isOwner,
            catalog: widget.catalog,
            initialPermissions: initialPerms,
            initialScopes: initialScopes,
            initialManagedBy: initialManager,
            eligibleManagers: managers,
          ),
        );
    if (result == null || !mounted) return;
    await widget.onUpdateUser(
      id: id,
      permissions: result.permissions,
      scopes: result.scopes,
      managedBy: widget.session.isOwner ? result.managedBy : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final query = _searchController.text.trim().toLowerCase();
    final filtered = widget.users.where((u) {
      if (query.isEmpty) return true;
      final hay = '${u['fullName'] ?? ''} ${u['email'] ?? ''} ${u['login'] ?? ''}'
          .toLowerCase();
      return hay.contains(query);
    }).toList(growable: false);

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
                    key: ValueKey('create_role_$_role'),
                    initialValue: _role,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Role'),
                    items: const [
                      DropdownMenuItem(
                        value: 'contributor',
                        child: Text(
                          'Contributor (review required)',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      DropdownMenuItem(
                        value: 'editor',
                        child: Text(
                          'Editor (direct publish + review)',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _role = v);
                    },
                  ),
                ],
                const SizedBox(height: 12),
                AcademicScopeSelector(
                  catalog: widget.catalog,
                  scopes: _selectedScopes,
                  onChanged: (next) => setState(() => _selectedScopes = next),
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
          TextField(
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: 'Search name or email…',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: 10),
          if (widget.loading && widget.users.isEmpty)
            const GlassSkeleton(itemCount: 3)
          else if (filtered.isEmpty)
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
            ...filtered.map((u) {
              final id = (u['id'] as num?)?.toInt() ?? 0;
              final role = '${u['role'] ?? ''}';
              final status = '${u['status'] ?? ''}';
              final name = '${u['fullName'] ?? u['login'] ?? ''}';
              final email = '${u['email'] ?? u['login'] ?? ''}';
              final scopes = ((u['scopes'] as List?) ?? const [])
                  .whereType<Map>()
                  .map(
                    (s) => formatAcademicScopeReadable(
                      Map<String, dynamic>.from(s),
                      widget.catalog,
                    ),
                  )
                  .join(' · ');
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
                      const SizedBox(height: 4),
                      Text(
                        scopes.isEmpty ? 'No scope assigned' : scopes,
                        style: ExaTypography.cardSubtitle(
                          scheme.onSurfaceVariant,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (canAct) ...[
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => _openManageSheet(u),
                              icon: const Icon(Icons.tune_rounded, size: 16),
                              label: const Text('Manage'),
                            ),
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

/// Graphical hierarchical academic scope selector backed by the real [Catalog].
class AcademicScopeSelector extends StatefulWidget {
  const AcademicScopeSelector({
    super.key,
    required this.catalog,
    required this.scopes,
    required this.onChanged,
  });

  final Catalog catalog;
  final List<Map<String, dynamic>> scopes;
  final ValueChanged<List<Map<String, dynamic>>> onChanged;

  @override
  State<AcademicScopeSelector> createState() => _AcademicScopeSelectorState();
}

class _AcademicScopeSelectorState extends State<AcademicScopeSelector> {
  String? _facultyId;
  String? _deptId;
  String? _yearId;
  String? _semId;
  String? _moduleId;
  String? _materialType;

  void _addCurrent() {
    final entry = <String, dynamic>{
      if (_facultyId != null && _facultyId!.isNotEmpty) 'facultyId': _facultyId,
      if (_deptId != null && _deptId!.isNotEmpty) 'departmentId': _deptId,
      if (_yearId != null && _yearId!.isNotEmpty) 'yearId': _yearId,
      if (_semId != null && _semId!.isNotEmpty) 'semesterId': _semId,
      if (_moduleId != null && _moduleId!.isNotEmpty) 'moduleId': _moduleId,
      if (_materialType != null && _materialType!.isNotEmpty)
        'materialType': _materialType,
    };
    if (entry.isEmpty) return;
    final key = _scopeKey(entry);
    if (widget.scopes.any((s) => _scopeKey(s) == key)) return;
    widget.onChanged([...widget.scopes, entry]);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final faculties = widget.catalog.faculties;
    final fac = faculties.where((f) => f.id == _facultyId).firstOrNull;
    final depts = fac?.departments ?? const [];
    final dept = depts.where((d) => d.id == _deptId).firstOrNull;
    final years = dept?.years ?? const [];
    final year = years.where((y) => y.id == _yearId).firstOrNull;
    final sems = year?.semesters ?? const [];
    final sem = sems.where((s) => s.id == _semId).firstOrNull;
    final mods = sem?.modules ?? const [];

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Academic scope selector',
            style: ExaTypography.sectionLabel(scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String?>(
            key: ValueKey('sc_fac_$_facultyId'),
            initialValue: faculties.any((f) => f.id == _facultyId)
                ? _facultyId
                : null,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Faculty'),
            items: [
              const DropdownMenuItem(value: null, child: Text('Choose faculty…')),
              for (final f in faculties)
                DropdownMenuItem(
                  value: f.id,
                  child: Text(f.name, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (v) => setState(() {
              _facultyId = v;
              _deptId = _yearId = _semId = _moduleId = null;
            }),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String?>(
                  key: ValueKey('sc_dept_$_facultyId$_deptId'),
                  initialValue: depts.any((d) => d.id == _deptId)
                      ? _deptId
                      : null,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Department'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('All')),
                    for (final d in depts)
                      DropdownMenuItem(
                        value: d.id,
                        child: Text(d.name, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => setState(() {
                    _deptId = v;
                    _yearId = _semId = _moduleId = null;
                  }),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<String?>(
                  key: ValueKey('sc_year_$_deptId$_yearId'),
                  initialValue: years.any((y) => y.id == _yearId)
                      ? _yearId
                      : null,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Level'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('All')),
                    for (final y in years)
                      DropdownMenuItem(
                        value: y.id,
                        child: Text(y.name, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => setState(() {
                    _yearId = v;
                    _semId = _moduleId = null;
                  }),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String?>(
                  key: ValueKey('sc_sem_$_yearId$_semId'),
                  initialValue: sems.any((s) => s.id == _semId) ? _semId : null,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Semester'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('All')),
                    for (final s in sems)
                      DropdownMenuItem(
                        value: s.id,
                        child: Text(s.name, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => setState(() {
                    _semId = v;
                    _moduleId = null;
                  }),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<String?>(
                  key: ValueKey('sc_type_$_materialType'),
                  initialValue: _materialType,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Type'),
                  items: const [
                    DropdownMenuItem(value: null, child: Text('All')),
                    DropdownMenuItem(value: 'Cours', child: Text('Cours')),
                    DropdownMenuItem(value: 'TD', child: Text('TD')),
                    DropdownMenuItem(value: 'TP', child: Text('TP')),
                  ],
                  onChanged: (v) => setState(() => _materialType = v),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          DropdownButtonFormField<String?>(
            key: ValueKey('sc_mod_$_semId$_moduleId'),
            initialValue: mods.any((m) => m.id == _moduleId) ? _moduleId : null,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Module'),
            items: [
              const DropdownMenuItem(value: null, child: Text('All modules')),
              for (final m in mods)
                DropdownMenuItem(
                  value: m.id,
                  child: Text(m.name, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (v) => setState(() => _moduleId = v),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              onPressed: _addCurrent,
              icon: const Icon(Icons.add_rounded, size: 16),
              label: const Text('Add scope'),
            ),
          ),
          if (widget.scopes.isEmpty)
            Text(
              'No scopes selected yet.',
              style: ExaTypography.cardSubtitle(scheme.onSurfaceVariant),
            )
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var i = 0; i < widget.scopes.length; i++)
                  InputChip(
                    label: Text(
                      formatAcademicScopeReadable(
                        widget.scopes[i],
                        widget.catalog,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    onDeleted: () {
                      final next = [...widget.scopes]..removeAt(i);
                      widget.onChanged(next);
                    },
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _ManageUserSheet extends StatefulWidget {
  const _ManageUserSheet({
    required this.name,
    required this.email,
    required this.role,
    required this.isOwnerActor,
    required this.catalog,
    required this.initialPermissions,
    required this.initialScopes,
    required this.initialManagedBy,
    required this.eligibleManagers,
  });

  final String name;
  final String email;
  final String role;
  final bool isOwnerActor;
  final Catalog catalog;
  final Set<String> initialPermissions;
  final List<Map<String, dynamic>> initialScopes;
  final int? initialManagedBy;
  final List<Map<String, dynamic>> eligibleManagers;

  @override
  State<_ManageUserSheet> createState() => _ManageUserSheetState();
}

class _ManageUserSheetState extends State<_ManageUserSheet> {
  late Set<String> _perms;
  late List<Map<String, dynamic>> _scopes;
  int? _managedBy;

  @override
  void initState() {
    super.initState();
    _perms = {...widget.initialPermissions};
    _scopes = widget.initialScopes.map((e) => Map<String, dynamic>.from(e)).toList();
    _managedBy = widget.initialManagedBy;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final allowed = widget.role == 'editor' ? _editorPerms : _contributorPerms;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.78,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${widget.name} (${widget.role.toUpperCase()})',
                style: ExaTypography.appBarTitle(scheme.onSurface),
              ),
              Text(
                widget.email,
                style: ExaTypography.cardSubtitle(scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView(
                  children: [
                    AcademicScopeSelector(
                      catalog: widget.catalog,
                      scopes: _scopes,
                      onChanged: (next) => setState(() => _scopes = next),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Permissions (${widget.role} ceiling)',
                      style: ExaTypography.sectionLabel(scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 6),
                    for (final perm in allowed)
                      CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(_permLabels[perm] ?? perm),
                        subtitle: Text(
                          _perms.contains(perm) ? 'Granted' : 'Restricted',
                          style: ExaTypography.cardSubtitle(
                            _perms.contains(perm)
                                ? scheme.primary
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                        value: _perms.contains(perm),
                        onChanged: (checked) => setState(() {
                          if (checked == true) {
                            _perms.add(perm);
                          } else {
                            _perms.remove(perm);
                          }
                        }),
                      ),
                    if (widget.isOwnerActor &&
                        widget.eligibleManagers.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<int>(
                        key: ValueKey('mgr_$_managedBy'),
                        initialValue:
                            widget.eligibleManagers.any(
                              (m) => (m['id'] as num?)?.toInt() == _managedBy,
                            )
                            ? _managedBy
                            : null,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Managing administrator',
                        ),
                        items: [
                          for (final m in widget.eligibleManagers)
                            DropdownMenuItem(
                              value: (m['id'] as num).toInt(),
                              child: Text(
                                '${m['fullName'] ?? m['login']} (${m['role']})',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (v) => setState(() => _managedBy = v),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: LiquidGlassButton(
                      label: 'Save changes',
                      onPressed: () => Navigator.of(context).pop((
                        permissions: _perms.toList(),
                        scopes: _scopes,
                        managedBy: _managedBy,
                      )),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
