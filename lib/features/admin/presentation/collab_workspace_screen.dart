import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/liquid_glass.dart';
import '../../../app/theme.dart';
import '../../catalog/models/catalog.dart';
import '../data/admin_api_client.dart';
import 'collab_dashboard_tab.dart';
import 'collab_deletions_tab.dart';
import 'collab_submissions_tab.dart';
import 'collab_submit_tab.dart';
import 'collab_team_tab.dart';

enum _WorkspaceSection { dashboard, submit, submissions, deletions, team }

class CollabWorkspaceScreen extends StatefulWidget {
  const CollabWorkspaceScreen({
    super.key,
    required this.api,
    required this.session,
    required this.catalog,
    required this.onSignOut,
  });

  final AdminApiClient api;
  final AdminSession session;
  final Catalog catalog;
  final Future<void> Function() onSignOut;

  @override
  State<CollabWorkspaceScreen> createState() => _CollabWorkspaceScreenState();
}

class _CollabWorkspaceScreenState extends State<CollabWorkspaceScreen> {
  _WorkspaceSection _section = _WorkspaceSection.dashboard;
  bool _loading = false;
  bool _showSubmissionQueue = false;
  bool _showDeletionQueue = false;

  Map<String, dynamic>? _stats;
  List<Map<String, dynamic>> _notifications = const [];
  List<Map<String, dynamic>> _submissions = const [];
  List<Map<String, dynamic>> _deletions = const [];
  List<Map<String, dynamic>> _team = const [];

  bool get _canManageTeam =>
      widget.session.isOwner ||
      (widget.session.isEditor &&
          (widget.session.hasPermission('contributors:create') ||
              widget.session.hasPermission('contributors:update') ||
              widget.session.hasPermission('contributors:suspend') ||
              widget.session.hasPermission('contributors:remove')));

  @override
  void initState() {
    super.initState();
    _showSubmissionQueue = widget.session.isOwner || widget.session.isEditor;
    _showDeletionQueue = widget.session.isOwner || widget.session.isEditor;
    unawaited(_refreshAll());
  }

  Future<void> _refreshAll() async {
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      final results = await Future.wait<Object?>([
        widget.api.fetchStats().catchError((_) => <String, dynamic>{}),
        widget.api.fetchNotifications().catchError(
          (_) => <Map<String, dynamic>>[],
        ),
        widget.api
            .fetchSubmissions(queue: _showSubmissionQueue)
            .catchError((_) => <Map<String, dynamic>>[]),
        widget.api
            .fetchDeletionRequests(queue: _showDeletionQueue)
            .catchError((_) => <Map<String, dynamic>>[]),
        if (_canManageTeam)
          widget.api.fetchTeam().catchError((_) => <Map<String, dynamic>>[])
        else
          Future.value(<Map<String, dynamic>>[]),
      ]);
      if (!mounted) return;
      setState(() {
        _stats = results[0] as Map<String, dynamic>;
        _notifications = results[1] as List<Map<String, dynamic>>;
        _submissions = results[2] as List<Map<String, dynamic>>;
        _deletions = results[3] as List<Map<String, dynamic>>;
        _team = results[4] as List<Map<String, dynamic>>;
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openAuditLog() async {
    try {
      final logs = await widget.api.fetchAuditLogs();
      if (!mounted) return;
      await showLiquidGlassBottomSheet<void>(
        context: context,
        builder: (sheetContext) => SizedBox(
          height: MediaQuery.of(context).size.height * 0.65,
          child: LiquidGlassBottomSheet(
            title: 'Audit log',
            message: logs.isEmpty
                ? 'No audit events recorded yet.'
                : logs
                      .take(25)
                      .map(
                        (l) =>
                            '${l['action']} · ${l['actorLogin']} · ${l['result']}',
                      )
                      .join('\n'),
            actions: [
              LiquidGlassButton(
                label: 'Close',
                style: LiquidGlassButtonStyle.primary,
                onPressed: () => Navigator.of(sheetContext).pop(),
              ),
            ],
          ),
        ),
      );
    } on AdminApiException catch (error) {
      if (mounted) {
        showLiquidGlassSnackBar(context, error.message, isError: true);
      }
    }
  }

  Future<void> _handleSubmissionAction(
    String id,
    String action, {
    String? note,
  }) async {
    try {
      await widget.api.actOnSubmission(id: id, action: action, note: note);
      if (mounted) {
        showLiquidGlassSnackBar(context, 'Submission updated.');
      }
      await _refreshAll();
    } on AdminApiException catch (error) {
      if (mounted) {
        showLiquidGlassSnackBar(context, error.message, isError: true);
      }
    }
  }

  Future<void> _handleCreateDeletion({
    required String examId,
    required String facultyId,
    required String departmentId,
    required String yearId,
    required String semesterId,
    required String moduleId,
    required String reason,
  }) async {
    try {
      await widget.api.createDeletionRequest(
        examId: examId,
        facultyId: facultyId,
        departmentId: departmentId,
        yearId: yearId,
        semesterId: semesterId,
        moduleId: moduleId,
        reason: reason,
      );
      if (mounted) {
        showLiquidGlassSnackBar(
          context,
          'Deletion requested. Material is immediately hidden from students.',
        );
      }
      await _refreshAll();
    } on AdminApiException catch (error) {
      if (mounted) {
        showLiquidGlassSnackBar(context, error.message, isError: true);
      }
    }
  }

  Future<void> _handleDeletionAction(
    String id,
    String action, {
    String? note,
  }) async {
    try {
      final result = await widget.api.actOnDeletionRequest(
        id: id,
        action: action,
        note: note,
      );
      if (mounted) {
        final msg = action == 'reject'
            ? (result['restored'] == true
                  ? 'Rejected & material restored.'
                  : 'Rejected; another restriction remains active.')
            : 'Deletion request updated.';
        showLiquidGlassSnackBar(context, msg);
      }
      await _refreshAll();
    } on AdminApiException catch (error) {
      if (mounted) {
        showLiquidGlassSnackBar(context, error.message, isError: true);
      }
    }
  }

  Future<Map<String, dynamic>> _handleCreateUser({
    required String fullName,
    required String email,
    required String role,
    required List<Map<String, dynamic>> scopes,
  }) async {
    try {
      final res = await widget.api.createTeamUser(
        fullName: fullName,
        email: email,
        role: role,
        scopes: scopes,
      );
      if (mounted) {
        showLiquidGlassSnackBar(context, 'Account created.');
      }
      await _refreshAll();
      return res;
    } on AdminApiException catch (error) {
      if (mounted) {
        showLiquidGlassSnackBar(context, error.message, isError: true);
      }
      return const {};
    }
  }

  Future<void> _handleUpdateUser({
    required int id,
    String? status,
    bool? revokeSessions,
    bool? revokeInvitations,
    List<String>? permissions,
    List<Map<String, dynamic>>? scopes,
    int? managedBy,
  }) async {
    try {
      await widget.api.updateTeamUser(
        id: id,
        status: status,
        revokeSessions: revokeSessions,
        revokeInvitations: revokeInvitations,
        permissions: permissions,
        scopes: scopes,
        managedBy: managedBy,
      );
      if (mounted) {
        showLiquidGlassSnackBar(context, 'Account updated.');
      }
      await _refreshAll();
    } on AdminApiException catch (error) {
      if (mounted) {
        showLiquidGlassSnackBar(context, error.message, isError: true);
      }
    }
  }

  Future<void> _handleArchiveUser(int id) async {
    try {
      await widget.api.archiveTeamUser(id);
      if (mounted) {
        showLiquidGlassSnackBar(context, 'Account archived safely.');
      }
      await _refreshAll();
    } on AdminApiException catch (error) {
      if (mounted) {
        showLiquidGlassSnackBar(context, error.message, isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sections = <_WorkspaceSection>[
      _WorkspaceSection.dashboard,
      _WorkspaceSection.submit,
      _WorkspaceSection.submissions,
      _WorkspaceSection.deletions,
      if (_canManageTeam) _WorkspaceSection.team,
    ];

    return LiquidGlassScaffold(
      ambientVariant: AmbientVariant.admin,
      appBar: LiquidGlassAppBar(
        title: widget.session.isOwner ? 'Workspace' : 'Contributor',
        subtitle: '${widget.session.role.toUpperCase()} · ${widget.session.login}',
        actions: [
          LiquidGlassIconButton(
            icon: Icons.refresh_rounded,
            tooltip: 'Refresh',
            onPressed: _loading ? null : _refreshAll,
          ),
          LiquidGlassIconButton(
            icon: Icons.logout_rounded,
            tooltip: 'Sign out',
            onPressed: () async {
              await widget.onSignOut();
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ExaSpacing.screenHorizontal,
              8,
              ExaSpacing.screenHorizontal,
              6,
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final minControlWidth = sections.length * 78.0;
                final control = LiquidGlassSegmentedControl<_WorkspaceSection>(
                  values: sections,
                  selected: sections.contains(_section)
                      ? _section
                      : _WorkspaceSection.dashboard,
                  label: (s) => switch (s) {
                    _WorkspaceSection.dashboard => 'Stats',
                    _WorkspaceSection.submit => 'Upload',
                    _WorkspaceSection.submissions => 'Reviews',
                    _WorkspaceSection.deletions => 'Deletions',
                    _WorkspaceSection.team => 'Team',
                  },
                  onChanged: (s) => setState(() => _section = s),
                );
                if (constraints.maxWidth >= minControlWidth) {
                  return control;
                }
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(width: minControlWidth, child: control),
                );
              },
            ),
          ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(
                horizontal: ExaSpacing.screenHorizontal,
              ),
              child: LinearProgressIndicator(),
            ),
          Expanded(
            child: switch (_section) {
              _WorkspaceSection.dashboard => CollabDashboardTab(
                session: widget.session,
                stats: _stats,
                notifications: _notifications,
                loading: _loading,
                onRefresh: _refreshAll,
                onMarkNotificationRead: (id) async {
                  try {
                    await widget.api.markNotificationRead(id);
                    if (!mounted) return;
                    await _refreshAll();
                  } on AdminApiException catch (error) {
                    if (!mounted) return;
                    showLiquidGlassSnackBar(
                      this.context,
                      error.message,
                      isError: true,
                    );
                  }
                },
                onOpenAuditLog: widget.session.isOwner ? _openAuditLog : null,
              ),
              _WorkspaceSection.submit => CollabSubmitTab(
                api: widget.api,
                catalog: widget.catalog,
                onSubmitted: _refreshAll,
              ),
              _WorkspaceSection.submissions => CollabSubmissionsTab(
                session: widget.session,
                items: _submissions,
                loading: _loading,
                showQueue: _showSubmissionQueue,
                onToggleQueue: (q) {
                  setState(() => _showSubmissionQueue = q);
                  unawaited(_refreshAll());
                },
                onRefresh: _refreshAll,
                onAction: _handleSubmissionAction,
              ),
              _WorkspaceSection.deletions => CollabDeletionsTab(
                session: widget.session,
                catalog: widget.catalog,
                items: _deletions,
                loading: _loading,
                showQueue: _showDeletionQueue,
                onToggleQueue: (q) {
                  setState(() => _showDeletionQueue = q);
                  unawaited(_refreshAll());
                },
                onRefresh: _refreshAll,
                onCreate: _handleCreateDeletion,
                onAction: _handleDeletionAction,
              ),
              _WorkspaceSection.team => CollabTeamTab(
                session: widget.session,
                catalog: widget.catalog,
                users: _team,
                loading: _loading,
                onRefresh: _refreshAll,
                onCreateUser: _handleCreateUser,
                onUpdateUser: _handleUpdateUser,
                onArchiveUser: _handleArchiveUser,
              ),
            },
          ),
        ],
      ),
    );
  }
}
