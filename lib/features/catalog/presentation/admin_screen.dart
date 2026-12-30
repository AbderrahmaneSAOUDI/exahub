import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/liquid_glass.dart';
import '../../../app/theme.dart';
import '../../admin/data/admin_api_client.dart';
import '../../admin/data/admin_auth_links.dart';
import '../../admin/presentation/collab_workspace_screen.dart';
import '../models/catalog.dart';

final Uri exaHubAdminDashboardUri = Uri(
  scheme: 'https',
  host: 'www.saoudi.online',
  path: '/exahub-admin/',
);

typedef AdminDashboardLauncher = Future<bool> Function(Uri uri);
typedef AdminPdfPicker = Future<PickedAdminPdf?> Function();

enum _AdminTab { quickAdd, manage }

enum _UploadRole { document, solution }

class AdminScreen extends StatefulWidget {
  const AdminScreen({
    super.key,
    this.apiClient,
    this.launchDashboard,
    this.pickPdf,
    this.authLinks,
    this.initialAuthCallback,
    this.linkCoordinator,
  });

  final AdminApiClient? apiClient;
  final AdminDashboardLauncher? launchDashboard;
  final AdminPdfPicker? pickPdf;
  final Stream<Uri>? authLinks;
  final Uri? initialAuthCallback;
  final AdminAuthLinkCoordinator? linkCoordinator;

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  late final AdminApiClient _api = widget.apiClient ?? AdminApiClient();
  StreamSubscription<Uri>? _linkSubscription;

  AdminSession? _session;
  Catalog? _catalog;
  String? _commitSha;

  bool _initializing = true;
  bool _signingIn = false;
  bool _loadingCatalog = false;
  bool _busy = false;
  double? _uploadProgress;
  String? _errorMessage;
  String? _correlationId;
  AdminAuthStatus _authStatus = AdminAuthStatus.signedOut;

  _AdminTab _tab = _AdminTab.quickAdd;

  // Quick Add state (sticky across uploads for speed).
  _UploadRole _uploadRole = _UploadRole.document;
  String _category = 'Cours';
  String? _qaFacultyId;
  String? _qaDepartmentId;
  String? _qaYearId;
  String? _qaSemesterId;
  String? _qaModuleId;
  String? _qaTargetExamId;
  bool _keepContext = true;
  PickedAdminPdf? _pickedPdf;
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _academicYearController = TextEditingController(
    text: defaultAcademicYear(),
  );
  final TextEditingController _inviteTokenController = TextEditingController();

  // Manage drill-down state.
  String? _mFacultyId;
  String? _mDepartmentId;
  String? _mYearId;
  String? _mSemesterId;
  String? _mModuleId;
  String _manageCategoryFilter = 'All';

  @override
  void initState() {
    super.initState();
    widget.linkCoordinator?.setActiveAdminListener(true);
    _listenForAuthCallbacks();
    unawaited(_bootstrap());
  }

  @override
  void dispose() {
    widget.linkCoordinator?.setActiveAdminListener(false);
    _linkSubscription?.cancel();
    _titleController.dispose();
    _academicYearController.dispose();
    _inviteTokenController.dispose();
    super.dispose();
  }

  void _listenForAuthCallbacks() {
    final Stream<Uri>? stream =
        widget.authLinks ??
        (widget.linkCoordinator == null ? _safeAppLinksStream() : null);
    if (stream == null) return;
    _linkSubscription = stream.listen(
      (uri) {
        if (isAdminAuthCallbackUri(uri)) {
          unawaited(_completeSignIn(uri));
        }
      },
      onError: (_) {
        // Ignore unrelated malformed deep links.
      },
    );
  }

  Stream<Uri>? _safeAppLinksStream() {
    try {
      return AppLinks().uriLinkStream;
    } on Object {
      return null;
    }
  }

  Future<void> _bootstrap() async {
    final initialCallback =
        widget.initialAuthCallback ??
        widget.linkCoordinator?.takePendingCallback();
    if (initialCallback != null && isAdminAuthCallbackUri(initialCallback)) {
      if (!mounted) return;
      setState(() => _initializing = false);
      await _completeSignIn(initialCallback);
      return;
    }

    final session = await _api.restoreSession();
    if (!mounted) return;
    setState(() {
      _session = session;
      _initializing = false;
      _authStatus = session != null
          ? AdminAuthStatus.authenticated
          : _api.lastAuthStatus;
      _errorMessage = session == null ? _api.lastAuthMessage : null;
      _correlationId = null;
    });
    if (session != null) {
      await _refreshCatalog();
    }
  }

  Future<void> _startSignIn({bool google = false}) async {
    if (_signingIn || _authStatus == AdminAuthStatus.connecting) return;
    setState(() {
      _signingIn = true;
      _authStatus = AdminAuthStatus.connecting;
      _errorMessage = null;
      _correlationId = null;
    });
    try {
      final authorizeUri = google
          ? await _api.buildGoogleMobileAuthorizeUrl(
              inviteToken: _inviteTokenController.text.trim(),
            )
          : await _api.buildMobileAuthorizeUrl();
      final launch =
          widget.launchDashboard ??
          (uri) => launchUrl(uri, mode: LaunchMode.externalApplication);
      final opened = await launch(authorizeUri);
      if (!mounted) return;
      if (opened) {
        setState(() {
          _signingIn = false;
          _authStatus = AdminAuthStatus.waitingForBrowser;
        });
      } else {
        await _api.cancelPendingSignIn();
        if (!mounted) return;
        setState(() {
          _signingIn = false;
          _authStatus = AdminAuthStatus.serverUnavailable;
          _errorMessage = 'Could not open sign-in in your browser. Try again.';
        });
      }
    } on AdminApiException catch (error) {
      if (mounted) {
        setState(() {
          _signingIn = false;
          _authStatus = error.authStatus;
          _errorMessage = error.message;
          _correlationId = error.correlationId;
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _signingIn = false;
          _authStatus = AdminAuthStatus.serverUnavailable;
          _errorMessage = 'Could not start sign-in. Try again.';
        });
      }
    }
  }

  Future<void> _cancelWaitingForBrowser() async {
    await _api.cancelPendingSignIn();
    if (!mounted) return;
    setState(() {
      _signingIn = false;
      _authStatus = AdminAuthStatus.canceled;
      _errorMessage = 'GitHub sign-in was canceled.';
      _correlationId = null;
    });
  }

  Future<void> _completeSignIn(Uri uri) async {
    if (_authStatus == AdminAuthStatus.completing) return;
    setState(() {
      _signingIn = true;
      _authStatus = AdminAuthStatus.completing;
      _errorMessage = null;
      _correlationId = null;
    });
    try {
      final session = await _api.handleAuthCallback(uri);
      if (!mounted) return;
      setState(() {
        _session = session;
        _authStatus = AdminAuthStatus.authenticated;
        _errorMessage = null;
        _correlationId = null;
        _signingIn = false;
      });
      showLiquidGlassSnackBar(context, 'Signed in as @${session.login}.');
      await _refreshCatalog();
    } on AdminApiException catch (error) {
      if (mounted) {
        setState(() {
          _signingIn = false;
          _authStatus = error.authStatus;
          _errorMessage = error.message;
          _correlationId = error.correlationId;
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _signingIn = false;
          _authStatus = AdminAuthStatus.serverUnavailable;
          _errorMessage = 'Sign-in failed. Try again.';
        });
      }
    }
  }

  Future<void> _signOut() async {
    await _api.signOut();
    if (!mounted) return;
    setState(() {
      _session = null;
      _catalog = null;
      _commitSha = null;
      _authStatus = AdminAuthStatus.signedOut;
      _errorMessage = null;
      _correlationId = null;
      _pickedPdf = null;
      _resetManagePath();
    });
  }

  Future<void> _openWebDashboard() async {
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
    }
  }

  Future<void> _refreshCatalog({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loadingCatalog = true;
        _errorMessage = null;
      });
    }
    try {
      final snapshot = await _api.fetchCatalog();
      if (!mounted) return;
      setState(() {
        _catalog = snapshot.catalog;
        _commitSha = snapshot.commitSha;
        _errorMessage = null;
        _reconcileSelections(snapshot.catalog);
      });
    } on AdminApiException catch (error) {
      if (!mounted) return;
      if (error.statusCode == 401) {
        await _signOut();
        if (!mounted) return;
        setState(() {
          _authStatus = AdminAuthStatus.sessionExpired;
          _errorMessage = 'Session expired. Sign in again.';
          _correlationId = error.correlationId;
        });
      } else {
        setState(() {
          _errorMessage = error.message;
          _correlationId = error.correlationId;
        });
      }
    } on Object {
      if (mounted) {
        setState(() => _errorMessage = 'Could not load catalog from server.');
      }
    } finally {
      if (mounted && !silent) setState(() => _loadingCatalog = false);
    }
  }

  void _reconcileSelections(Catalog catalog) {
    final f =
        _findById(catalog.faculties, _qaFacultyId, (e) => e.id) ??
        (catalog.faculties.isNotEmpty ? catalog.faculties.first : null);
    _qaFacultyId = f?.id;
    final d = f == null
        ? null
        : (_findById(f.departments, _qaDepartmentId, (e) => e.id) ??
              (f.departments.isNotEmpty ? f.departments.first : null));
    _qaDepartmentId = d?.id;
    final y = d == null
        ? null
        : (_findById(d.years, _qaYearId, (e) => e.id) ??
              (d.years.isNotEmpty ? d.years.first : null));
    _qaYearId = y?.id;
    final s = y == null
        ? null
        : (_findById(y.semesters, _qaSemesterId, (e) => e.id) ??
              (y.semesters.isNotEmpty ? y.semesters.first : null));
    _qaSemesterId = s?.id;
    final m = s == null
        ? null
        : (_findById(s.modules, _qaModuleId, (e) => e.id) ??
              (s.modules.isNotEmpty ? s.modules.first : null));
    _qaModuleId = m?.id;
    final e = m == null
        ? null
        : (_findById(m.exams, _qaTargetExamId, (x) => x.id) ??
              (m.exams.isNotEmpty ? m.exams.first : null));
    _qaTargetExamId = e?.id;

    // Keep manage path valid if an entity was deleted remotely.
    final mf = _findById(catalog.faculties, _mFacultyId, (x) => x.id);
    if (mf == null) {
      _resetManagePath();
      return;
    }
    final md = _findById(mf.departments, _mDepartmentId, (x) => x.id);
    if (md == null) {
      _mDepartmentId = _mYearId = _mSemesterId = _mModuleId = null;
      return;
    }
    final my = _findById(md.years, _mYearId, (x) => x.id);
    if (my == null) {
      _mYearId = _mSemesterId = _mModuleId = null;
      return;
    }
    final ms = _findById(my.semesters, _mSemesterId, (x) => x.id);
    if (ms == null) {
      _mSemesterId = _mModuleId = null;
      return;
    }
    final mm = _findById(ms.modules, _mModuleId, (x) => x.id);
    if (mm == null) {
      _mModuleId = null;
    }
  }

  void _resetManagePath() {
    _mFacultyId = null;
    _mDepartmentId = null;
    _mYearId = null;
    _mSemesterId = null;
    _mModuleId = null;
    _manageCategoryFilter = 'All';
  }

  Future<PickedAdminPdf?> _pickPdfFile() async {
    if (widget.pickPdf != null) return widget.pickPdf!();
    final picked = await FilePicker.pickFile(
      dialogTitle: 'Select PDF file',
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
    );
    if (picked == null) return null;
    final size = picked.lengthSync() ?? await picked.length();
    if (size != null && size > maxAdminPdfBytes) {
      throw _PdfTooLargeException(size);
    }
    final bytes = await picked.readAsBytes();
    return PickedAdminPdf(name: picked.name, bytes: bytes);
  }

  Future<void> _selectQuickAddPdf() async {
    try {
      final file = await _pickPdfFile();
      if (file == null || !mounted) return;
      if (file.sizeBytes > maxAdminPdfBytes) {
        showLiquidGlassSnackBar(
          context,
          'PDF must be 4 MB or smaller (${_formatBytes(file.sizeBytes)}).',
          isError: true,
        );
        return;
      }
      setState(() {
        _pickedPdf = file;
        if (_titleController.text.trim().isEmpty &&
            _uploadRole == _UploadRole.document) {
          _titleController.text = suggestDocumentTitle(file.name);
        }
      });
    } on _PdfTooLargeException catch (error) {
      if (mounted) {
        showLiquidGlassSnackBar(
          context,
          'PDF must be 4 MB or smaller (${_formatBytes(error.sizeBytes)}).',
          isError: true,
        );
      }
    } on Object {
      if (mounted) {
        showLiquidGlassSnackBar(
          context,
          'Could not read the selected PDF.',
          isError: true,
        );
      }
    }
  }

  Future<void> _publishQuickAdd() async {
    final pdf = _pickedPdf;
    final fId = _qaFacultyId;
    final dId = _qaDepartmentId;
    final yId = _qaYearId;
    final sId = _qaSemesterId;
    final mId = _qaModuleId;
    if (fId == null ||
        dId == null ||
        yId == null ||
        sId == null ||
        mId == null) {
      showLiquidGlassSnackBar(
        context,
        'Choose faculty, speciality, year, semester, and module first.',
        isError: true,
      );
      return;
    }
    if (pdf == null) {
      showLiquidGlassSnackBar(context, 'Pick a PDF file first.', isError: true);
      return;
    }
    final title = _titleController.text.trim();
    final academicYear = _academicYearController.text.trim();
    if (_uploadRole == _UploadRole.document && title.isEmpty) {
      showLiquidGlassSnackBar(
        context,
        'Enter a document title.',
        isError: true,
      );
      return;
    }
    if (academicYear.length < 4) {
      showLiquidGlassSnackBar(
        context,
        'Enter a valid academic year (e.g. 2025-2026).',
        isError: true,
      );
      return;
    }
    if (_uploadRole == _UploadRole.solution && _qaTargetExamId == null) {
      showLiquidGlassSnackBar(
        context,
        'Select which material this solution belongs to.',
        isError: true,
      );
      return;
    }

    setState(() {
      _busy = true;
      _uploadProgress = 0;
    });
    try {
      await _api.publishPdf(
        facultyId: fId,
        departmentId: dId,
        yearId: yId,
        semesterId: sId,
        moduleId: mId,
        category: _category,
        academicYear: academicYear,
        title: _uploadRole == _UploadRole.solution ? 'Solution' : title,
        bytes: pdf.bytes,
        role: _uploadRole == _UploadRole.solution ? 'solution' : 'document',
        relatedExamId: _uploadRole == _UploadRole.solution
            ? _qaTargetExamId
            : null,
        onProgress: (sent, total) {
          if (!mounted || total <= 0) return;
          setState(() => _uploadProgress = (sent / total).clamp(0.0, 1.0));
        },
      );
      if (!mounted) return;
      await _refreshCatalog(silent: true);
      if (!mounted) return;
      final wasSolution = _uploadRole == _UploadRole.solution;
      setState(() {
        _pickedPdf = null;
        _titleController.clear();
        if (!_keepContext) {
          _uploadRole = _UploadRole.document;
        }
      });
      showLiquidGlassSnackBar(
        context,
        wasSolution
            ? 'Solution published. Ready for next file.'
            : 'Material published. Ready for next file.',
      );
    } on AdminApiException catch (error) {
      if (mounted) {
        showLiquidGlassSnackBar(context, error.message, isError: true);
      }
    } on Object {
      if (mounted) {
        showLiquidGlassSnackBar(
          context,
          'Publish failed. Try again.',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _uploadProgress = null;
        });
      }
    }
  }

  Future<void> _showCreateStructureDialog({
    required AdminStructureEntity entity,
    required List<String> parentIds,
    bool updateQuickAdd = false,
  }) async {
    final commitSha = _commitSha;
    if (commitSha == null) {
      showLiquidGlassSnackBar(
        context,
        'Refresh the catalog first.',
        isError: true,
      );
      return;
    }
    final created = await showDialog<({String id, String name})>(
      context: context,
      builder: (_) => _CreateStructureDialog(entity: entity),
    );
    if (created == null || !mounted) return;

    await _runMutation(
      action: () => _api.createStructure(
        entity: entity,
        parentIds: parentIds,
        id: created.id,
        name: created.name,
        expectedCommitSha: commitSha,
      ),
      successMessage: '${entity.singularLabel} "${created.name}" created.',
      afterRefresh: () {
        if (!updateQuickAdd) return;
        setState(() {
          switch (entity) {
            case AdminStructureEntity.faculty:
              _qaFacultyId = created.id;
              _qaDepartmentId = _qaYearId = _qaSemesterId = _qaModuleId = null;
            case AdminStructureEntity.department:
              _qaDepartmentId = created.id;
              _qaYearId = _qaSemesterId = _qaModuleId = null;
            case AdminStructureEntity.year:
              _qaYearId = created.id;
              _qaSemesterId = _qaModuleId = null;
            case AdminStructureEntity.semester:
              _qaSemesterId = created.id;
              _qaModuleId = null;
            case AdminStructureEntity.module:
              _qaModuleId = created.id;
          }
        });
      },
    );
  }

  Future<void> _showRenameStructureDialog({
    required AdminStructureEntity entity,
    required List<String> pathIds,
    required String currentName,
  }) async {
    final commitSha = _commitSha;
    if (commitSha == null) return;
    final nextName = await showDialog<String>(
      context: context,
      builder: (_) =>
          _RenameStructureDialog(entity: entity, currentName: currentName),
    );
    if (nextName == null || nextName == currentName || !mounted) return;
    await _runMutation(
      action: () => _api.renameStructure(
        entity: entity,
        pathIds: pathIds,
        name: nextName,
        expectedCommitSha: commitSha,
      ),
      successMessage: '${entity.singularLabel} renamed.',
    );
  }

  Future<void> _confirmDeleteStructure({
    required AdminStructureEntity entity,
    required List<String> pathIds,
    required String name,
  }) async {
    final commitSha = _commitSha;
    if (commitSha == null) return;
    final confirmed = await showLiquidGlassBottomSheet<bool>(
      context: context,
      builder: (sheetContext) => LiquidGlassBottomSheet(
        title: 'Delete ${entity.singularLabel}?',
        message: 'Remove "$name"? Only empty items can be deleted.',
        destructiveTint: true,
        actions: [
          LiquidGlassButton(
            label: 'Delete',
            style: LiquidGlassButtonStyle.destructive,
            onPressed: () => Navigator.of(sheetContext).pop(true),
          ),
          LiquidGlassButton(
            label: 'Cancel',
            style: LiquidGlassButtonStyle.secondary,
            onPressed: () => Navigator.of(sheetContext).pop(false),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _runMutation(
      action: () => _api.deleteStructure(
        entity: entity,
        pathIds: pathIds,
        expectedCommitSha: commitSha,
      ),
      successMessage: '${entity.singularLabel} deleted.',
    );
  }

  Future<void> _showExamActions(
    ExamItem item, {
    required String facultyId,
    required String departmentId,
    required String yearId,
    required String semesterId,
    required String moduleId,
  }) async {
    await showLiquidGlassBottomSheet<void>(
      context: context,
      builder: (sheetContext) => LiquidGlassBottomSheet(
        title: item.title,
        message:
            '${item.category} · ${item.academicYear} · ${_formatSizeKb(item.sizeKb)}',
        actions: [
          LiquidGlassButton(
            label: 'Edit details',
            icon: Icons.edit_outlined,
            style: LiquidGlassButtonStyle.secondary,
            onPressed: () {
              Navigator.of(sheetContext).pop();
              unawaited(_showEditExamDialog(item));
            },
          ),
          LiquidGlassButton(
            label: 'Replace PDF',
            icon: Icons.upload_file_outlined,
            style: LiquidGlassButtonStyle.secondary,
            onPressed: () {
              Navigator.of(sheetContext).pop();
              unawaited(_replaceExistingPdf(item, role: 'document'));
            },
          ),
          LiquidGlassButton(
            label: item.solutionUrl == null
                ? 'Add solution PDF'
                : 'Replace solution PDF',
            icon: Icons.task_alt_rounded,
            style: LiquidGlassButtonStyle.secondary,
            onPressed: () {
              Navigator.of(sheetContext).pop();
              if (item.solutionUrl == null) {
                unawaited(
                  _uploadSolutionForExam(
                    item,
                    facultyId: facultyId,
                    departmentId: departmentId,
                    yearId: yearId,
                    semesterId: semesterId,
                    moduleId: moduleId,
                  ),
                );
              } else {
                unawaited(_replaceExistingPdf(item, role: 'solution'));
              }
            },
          ),
          if (item.solutionUrl != null)
            LiquidGlassButton(
              label: 'Remove solution',
              icon: Icons.remove_circle_outline_rounded,
              style: LiquidGlassButtonStyle.secondary,
              onPressed: () {
                Navigator.of(sheetContext).pop();
                unawaited(_confirmDeleteSolution(item));
              },
            ),
          LiquidGlassButton(
            label: 'Delete material',
            icon: Icons.delete_outline_rounded,
            style: LiquidGlassButtonStyle.destructive,
            onPressed: () {
              Navigator.of(sheetContext).pop();
              unawaited(_confirmDeleteExam(item));
            },
          ),
        ],
      ),
    );
  }

  Future<void> _showEditExamDialog(ExamItem item) async {
    final commitSha = _commitSha;
    if (commitSha == null) return;
    final updated =
        await showDialog<({String title, String year, String category})>(
          context: context,
          builder: (_) => _EditExamDialog(item: item),
        );
    if (updated == null || !mounted) return;
    await _runMutation(
      action: () => _api.updateDocument(
        id: item.id,
        title: updated.title,
        academicYear: updated.year,
        category: updated.category,
        expectedCommitSha: commitSha,
      ),
      successMessage: 'Material updated.',
    );
  }

  Future<void> _replaceExistingPdf(
    ExamItem item, {
    required String role,
  }) async {
    final commitSha = _commitSha;
    if (commitSha == null) return;
    final pdf = await _pickPdfFile();
    if (pdf == null || !mounted) return;
    if (pdf.sizeBytes > maxAdminPdfBytes) {
      showLiquidGlassSnackBar(
        context,
        'PDF must be 4 MB or smaller.',
        isError: true,
      );
      return;
    }
    await _runMutation(
      action: () => _api.replacePdf(
        id: item.id,
        role: role,
        expectedCommitSha: commitSha,
        bytes: pdf.bytes,
      ),
      successMessage: role == 'solution'
          ? 'Solution PDF replaced.'
          : 'Material PDF replaced.',
    );
  }

  Future<void> _uploadSolutionForExam(
    ExamItem item, {
    required String facultyId,
    required String departmentId,
    required String yearId,
    required String semesterId,
    required String moduleId,
  }) async {
    final pdf = await _pickPdfFile();
    if (pdf == null || !mounted) return;
    if (pdf.sizeBytes > maxAdminPdfBytes) {
      showLiquidGlassSnackBar(
        context,
        'PDF must be 4 MB or smaller.',
        isError: true,
      );
      return;
    }
    await _runMutation(
      action: () => _api.publishPdf(
        facultyId: facultyId,
        departmentId: departmentId,
        yearId: yearId,
        semesterId: semesterId,
        moduleId: moduleId,
        category: item.category,
        academicYear: item.academicYear,
        title: '${item.title} solution',
        bytes: pdf.bytes,
        role: 'solution',
        relatedExamId: item.id,
      ),
      successMessage: 'Solution PDF added.',
    );
  }

  Future<void> _confirmDeleteSolution(ExamItem item) async {
    final commitSha = _commitSha;
    if (commitSha == null) return;
    final confirmed = await showLiquidGlassBottomSheet<bool>(
      context: context,
      builder: (sheetContext) => LiquidGlassBottomSheet(
        title: 'Remove solution?',
        message: 'Delete the solution PDF for "${item.title}"?',
        destructiveTint: true,
        actions: [
          LiquidGlassButton(
            label: 'Remove solution',
            style: LiquidGlassButtonStyle.destructive,
            onPressed: () => Navigator.of(sheetContext).pop(true),
          ),
          LiquidGlassButton(
            label: 'Cancel',
            style: LiquidGlassButtonStyle.secondary,
            onPressed: () => Navigator.of(sheetContext).pop(false),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _runMutation(
      action: () =>
          _api.deleteSolution(id: item.id, expectedCommitSha: commitSha),
      successMessage: 'Solution removed.',
    );
  }

  Future<void> _confirmDeleteExam(ExamItem item) async {
    final commitSha = _commitSha;
    if (commitSha == null) return;
    final confirmed = await showLiquidGlassBottomSheet<bool>(
      context: context,
      builder: (sheetContext) => LiquidGlassBottomSheet(
        title: 'Delete material?',
        message: 'Remove "${item.title}" and its PDF files from the catalog?',
        destructiveTint: true,
        actions: [
          LiquidGlassButton(
            label: 'Delete material',
            style: LiquidGlassButtonStyle.destructive,
            onPressed: () => Navigator.of(sheetContext).pop(true),
          ),
          LiquidGlassButton(
            label: 'Cancel',
            style: LiquidGlassButtonStyle.secondary,
            onPressed: () => Navigator.of(sheetContext).pop(false),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _runMutation(
      action: () =>
          _api.deleteDocument(id: item.id, expectedCommitSha: commitSha),
      successMessage: 'Material deleted.',
    );
  }

  Future<void> _runMutation({
    required Future<String> Function() action,
    required String successMessage,
    VoidCallback? afterRefresh,
  }) async {
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      await _refreshCatalog(silent: true);
      if (!mounted) return;
      afterRefresh?.call();
      showLiquidGlassSnackBar(context, successMessage);
    } on AdminApiException catch (error) {
      if (!mounted) return;
      showLiquidGlassSnackBar(context, error.message, isError: true);
      if (error.statusCode == 409) {
        await _refreshCatalog(silent: true);
      }
    } on Object {
      if (mounted) {
        showLiquidGlassSnackBar(
          context,
          'Operation failed. Refresh and try again.',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openCollabWorkspace() {
    final session = _session;
    final catalog = _catalog;
    if (session == null || catalog == null) return;
    Navigator.of(context).push(
      buildGlassRoute<void>(
        builder: (_) => CollabWorkspaceScreen(
          api: _api,
          session: session,
          catalog: catalog,
          onSignOut: _signOut,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    // Contributors use the dedicated collaborative workspace exclusively (never direct Quick Add/Manage).
    if (session != null && session.isContributor && _catalog != null) {
      return CollabWorkspaceScreen(
        api: _api,
        session: session,
        catalog: _catalog!,
        onSignOut: _signOut,
      );
    }
    return LiquidGlassScaffold(
      ambientVariant: AmbientVariant.admin,
      appBar: LiquidGlassAppBar(
        title: 'Admin',
        subtitle: session == null ? null : '@${session.login}',
        actions: session == null
            ? [
                LiquidGlassIconButton(
                  icon: Icons.open_in_browser_rounded,
                  tooltip: 'Open web dashboard',
                  onPressed: _openWebDashboard,
                ),
              ]
            : [
                if (_catalog != null)
                  LiquidGlassIconButton(
                    icon: Icons.groups_outlined,
                    tooltip: 'Workspace & Team',
                    onPressed: _openCollabWorkspace,
                  ),
                LiquidGlassIconButton(
                  icon: Icons.refresh_rounded,
                  tooltip: 'Refresh catalog',
                  onPressed: _loadingCatalog || _busy ? null : _refreshCatalog,
                ),
                LiquidGlassIconButton(
                  icon: Icons.open_in_browser_rounded,
                  tooltip: 'Open web dashboard',
                  onPressed: _openWebDashboard,
                ),
                LiquidGlassIconButton(
                  icon: Icons.logout_rounded,
                  tooltip: 'Sign out',
                  onPressed: _busy ? null : _signOut,
                ),
              ],
      ),
      body: _initializing
          ? const Center(child: CircularProgressIndicator())
          : session == null
          ? _buildSignedOutView(context)
          : _buildDashboardView(context),
    );
  }

  Widget _buildSignedOutView(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final statusBanner = switch (_authStatus) {
      AdminAuthStatus.connecting => (
        label: 'Connecting to ExaHub…',
        color: scheme.primary,
        isProgress: true,
      ),
      AdminAuthStatus.waitingForBrowser => (
        label: 'Waiting for browser authentication. Finish signing in with GitHub and return to ExaHub.',
        color: scheme.primary,
        isProgress: false,
      ),
      AdminAuthStatus.completing => (
        label: 'Completing authentication securely…',
        color: scheme.primary,
        isProgress: true,
      ),
      AdminAuthStatus.canceled => (
        label: _errorMessage ?? 'Authentication was canceled.',
        color: scheme.onSurfaceVariant,
        isProgress: false,
      ),
      AdminAuthStatus.unauthorized => (
        label: _errorMessage ?? 'This GitHub account is not authorized.',
        color: scheme.error,
        isProgress: false,
      ),
      AdminAuthStatus.sessionExpired => (
        label: _errorMessage ?? 'Your session expired. Sign in again.',
        color: scheme.error,
        isProgress: false,
      ),
      AdminAuthStatus.networkUnavailable => (
        label:
            _errorMessage ??
            'Network unavailable. Check your connection and try again.',
        color: scheme.error,
        isProgress: false,
      ),
      AdminAuthStatus.serverUnavailable => (
        label:
            _errorMessage ??
            'Server is temporarily unavailable. Try again shortly.',
        color: scheme.error,
        isProgress: false,
      ),
      AdminAuthStatus.signedOut || AdminAuthStatus.authenticated => null,
    };

    final busySignIn =
        _signingIn ||
        _authStatus == AdminAuthStatus.connecting ||
        _authStatus == AdminAuthStatus.completing;

    return ListView(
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
                color: scheme.primary,
              ),
              const SizedBox(height: 14),
              Text(
                'In-app Admin panel',
                style: ExaTypography.cardTitle(scheme.onSurface),
              ),
              const SizedBox(height: 8),
              Text(
                'Sign in with GitHub to manage faculties, specialities, years, '
                'semesters, modules, materials, and solutions right inside the '
                'app. No personal access token is stored.',
                style: ExaTypography.cardSubtitle(scheme.onSurfaceVariant),
              ),
              if (statusBanner != null) ...[
                const SizedBox(height: 14),
                if (statusBanner.isProgress) ...[
                  const LinearProgressIndicator(),
                  const SizedBox(height: 8),
                ],
                Text(
                  statusBanner.label,
                  style: ExaTypography.cardSubtitle(statusBanner.color),
                ),
                if (_correlationId != null && _correlationId!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Ref: $_correlationId',
                    style: ExaTypography.sectionLabel(scheme.onSurfaceVariant),
                  ),
                ],
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        LiquidGlassButton(
          label: 'Continue with Google',
          icon: Icons.account_circle_outlined,
          loading: busySignIn,
          onPressed: busySignIn ? null : () => _startSignIn(google: true),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _inviteTokenController,
          decoration: const InputDecoration(
            labelText: 'Invitation code (optional, first Google sign-in)',
          ),
        ),
        const SizedBox(height: 12),
        LiquidGlassButton(
          label: _authStatus == AdminAuthStatus.waitingForBrowser
              ? 'Restart sign-in with GitHub'
              : 'Sign in with GitHub',
          icon: Icons.login_rounded,
          style: LiquidGlassButtonStyle.secondary,
          loading: busySignIn,
          onPressed: busySignIn ? null : () => _startSignIn(google: false),
        ),
        if (_authStatus == AdminAuthStatus.waitingForBrowser) ...[
          const SizedBox(height: 10),
          LiquidGlassButton(
            label: 'Cancel sign-in',
            icon: Icons.close_rounded,
            style: LiquidGlassButtonStyle.secondary,
            onPressed: _cancelWaitingForBrowser,
          ),
        ],
        const SizedBox(height: 10),
        LiquidGlassButton(
          label: 'Open web dashboard',
          icon: Icons.open_in_browser_rounded,
          style: LiquidGlassButtonStyle.secondary,
          onPressed: _openWebDashboard,
        ),
      ],
    );
  }

  Widget _buildDashboardView(BuildContext context) {
    final catalog = _catalog;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            ExaSpacing.screenHorizontal,
            10,
            ExaSpacing.screenHorizontal,
            8,
          ),
          child: LiquidGlassSegmentedControl<_AdminTab>(
            values: const [_AdminTab.quickAdd, _AdminTab.manage],
            selected: _tab,
            label: (t) => t == _AdminTab.quickAdd ? 'Quick Add' : 'Manage',
            onChanged: (t) => setState(() => _tab = t),
          ),
        ),
        if (_busy && _uploadProgress != null)
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: ExaSpacing.screenHorizontal,
            ),
            child: LinearProgressIndicator(value: _uploadProgress),
          )
        else if (_busy || _loadingCatalog)
          const Padding(
            padding: EdgeInsets.symmetric(
              horizontal: ExaSpacing.screenHorizontal,
            ),
            child: LinearProgressIndicator(),
          ),
        Expanded(
          child: catalog == null
              ? _buildCatalogLoadState(context)
              : _tab == _AdminTab.quickAdd
              ? _buildQuickAddTab(context, catalog)
              : _buildManageTab(context, catalog),
        ),
      ],
    );
  }

  Widget _buildCatalogLoadState(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (_loadingCatalog) {
      return const GlassSkeleton(itemCount: 4);
    }
    return ListView(
      padding: const EdgeInsets.all(ExaSpacing.screenHorizontal),
      children: [
        LiquidGlassCard(
          minHeight: 0,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _errorMessage ?? 'Catalog not loaded yet.',
                style: ExaTypography.cardSubtitle(scheme.error),
              ),
              const SizedBox(height: 14),
              LiquidGlassButton(
                label: 'Retry',
                icon: Icons.refresh_rounded,
                onPressed: _refreshCatalog,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildQuickAddTab(BuildContext context, Catalog catalog) {
    final scheme = Theme.of(context).colorScheme;
    final faculties = catalog.faculties;
    final faculty = _findById(faculties, _qaFacultyId, (e) => e.id);
    final departments = faculty?.departments ?? const <Department>[];
    final department = _findById(departments, _qaDepartmentId, (e) => e.id);
    final years = department?.years ?? const <YearLevel>[];
    final year = _findById(years, _qaYearId, (e) => e.id);
    final semesters = year?.semesters ?? const <Semester>[];
    final semester = _findById(semesters, _qaSemesterId, (e) => e.id);
    final modules = semester?.modules ?? const <Module>[];
    final module = _findById(modules, _qaModuleId, (e) => e.id);
    final exams = module?.exams ?? const <ExamItem>[];
    final targetExam = _findById(exams, _qaTargetExamId, (e) => e.id);
    final now = DateTime.now();
    final academicStart = now.month >= 9 ? now.year : now.year - 1;
    final quickYears = [
      '${academicStart - 1}-$academicStart',
      '$academicStart-${academicStart + 1}',
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        ExaSpacing.screenHorizontal,
        10,
        ExaSpacing.screenHorizontal,
        28,
      ),
      children: [
        if (_errorMessage != null) ...[
          LiquidGlassCard(
            minHeight: 0,
            padding: const EdgeInsets.all(12),
            child: Text(
              _errorMessage!,
              style: ExaTypography.cardSubtitle(scheme.error),
            ),
          ),
          const SizedBox(height: 10),
        ],
        LiquidGlassCard(
          minHeight: 0,
          padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _PickerWithAddRow<Faculty>(
                label: 'Faculty',
                value: faculty,
                items: faculties,
                itemLabel: (e) => e.name,
                onChanged: (v) => setState(() {
                  _qaFacultyId = v.id;
                  final nextDept = v.departments.isNotEmpty
                      ? v.departments.first
                      : null;
                  _qaDepartmentId = nextDept?.id;
                  final nextYear = nextDept != null && nextDept.years.isNotEmpty
                      ? nextDept.years.first
                      : null;
                  _qaYearId = nextYear?.id;
                  final nextSem =
                      nextYear != null && nextYear.semesters.isNotEmpty
                      ? nextYear.semesters.first
                      : null;
                  _qaSemesterId = nextSem?.id;
                  final nextMod = nextSem != null && nextSem.modules.isNotEmpty
                      ? nextSem.modules.first
                      : null;
                  _qaModuleId = nextMod?.id;
                  _qaTargetExamId = nextMod != null && nextMod.exams.isNotEmpty
                      ? nextMod.exams.first.id
                      : null;
                }),
                onAdd: _busy
                    ? null
                    : () => _showCreateStructureDialog(
                        entity: AdminStructureEntity.faculty,
                        parentIds: const [],
                        updateQuickAdd: true,
                      ),
              ),
              const SizedBox(height: 10),
              _PickerWithAddRow<Department>(
                label: 'Speciality',
                value: department,
                items: departments,
                itemLabel: (e) => e.name,
                onChanged: (v) => setState(() {
                  _qaDepartmentId = v.id;
                  final nextYear = v.years.isNotEmpty ? v.years.first : null;
                  _qaYearId = nextYear?.id;
                  final nextSem =
                      nextYear != null && nextYear.semesters.isNotEmpty
                      ? nextYear.semesters.first
                      : null;
                  _qaSemesterId = nextSem?.id;
                  final nextMod = nextSem != null && nextSem.modules.isNotEmpty
                      ? nextSem.modules.first
                      : null;
                  _qaModuleId = nextMod?.id;
                  _qaTargetExamId = nextMod != null && nextMod.exams.isNotEmpty
                      ? nextMod.exams.first.id
                      : null;
                }),
                onAdd: _busy || faculty == null
                    ? null
                    : () => _showCreateStructureDialog(
                        entity: AdminStructureEntity.department,
                        parentIds: [faculty.id],
                        updateQuickAdd: true,
                      ),
              ),
              const SizedBox(height: 10),
              _PickerWithAddRow<YearLevel>(
                label: 'Year',
                value: year,
                items: years,
                itemLabel: (e) => e.name,
                onChanged: (v) => setState(() {
                  _qaYearId = v.id;
                  final nextSem = v.semesters.isNotEmpty
                      ? v.semesters.first
                      : null;
                  _qaSemesterId = nextSem?.id;
                  final nextMod = nextSem != null && nextSem.modules.isNotEmpty
                      ? nextSem.modules.first
                      : null;
                  _qaModuleId = nextMod?.id;
                  _qaTargetExamId = nextMod != null && nextMod.exams.isNotEmpty
                      ? nextMod.exams.first.id
                      : null;
                }),
                onAdd: _busy || faculty == null || department == null
                    ? null
                    : () => _showCreateStructureDialog(
                        entity: AdminStructureEntity.year,
                        parentIds: [faculty.id, department.id],
                        updateQuickAdd: true,
                      ),
              ),
              const SizedBox(height: 10),
              _PickerWithAddRow<Semester>(
                label: 'Semester',
                value: semester,
                items: semesters,
                itemLabel: (e) => e.name,
                onChanged: (v) => setState(() {
                  _qaSemesterId = v.id;
                  final nextMod = v.modules.isNotEmpty ? v.modules.first : null;
                  _qaModuleId = nextMod?.id;
                  _qaTargetExamId = nextMod != null && nextMod.exams.isNotEmpty
                      ? nextMod.exams.first.id
                      : null;
                }),
                onAdd:
                    _busy ||
                        faculty == null ||
                        department == null ||
                        year == null
                    ? null
                    : () => _showCreateStructureDialog(
                        entity: AdminStructureEntity.semester,
                        parentIds: [faculty.id, department.id, year.id],
                        updateQuickAdd: true,
                      ),
              ),
              const SizedBox(height: 10),
              _PickerWithAddRow<Module>(
                label: 'Module',
                value: module,
                items: modules,
                itemLabel: (e) => e.name,
                onChanged: (v) => setState(() {
                  _qaModuleId = v.id;
                  _qaTargetExamId = v.exams.isNotEmpty
                      ? v.exams.first.id
                      : null;
                }),
                onAdd:
                    _busy ||
                        faculty == null ||
                        department == null ||
                        year == null ||
                        semester == null
                    ? null
                    : () => _showCreateStructureDialog(
                        entity: AdminStructureEntity.module,
                        parentIds: [
                          faculty.id,
                          department.id,
                          year.id,
                          semester.id,
                        ],
                        updateQuickAdd: true,
                      ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        LiquidGlassCard(
          minHeight: 0,
          padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LiquidGlassSegmentedControl<_UploadRole>(
                values: const [_UploadRole.document, _UploadRole.solution],
                selected: _uploadRole,
                label: (r) =>
                    r == _UploadRole.document ? 'Material' : 'Solution',
                onChanged: (r) => setState(() => _uploadRole = r),
              ),
              const SizedBox(height: 12),
              if (_uploadRole == _UploadRole.document) ...[
                LiquidGlassSegmentedControl<String>(
                  values: const ['Cours', 'TD', 'TP'],
                  selected: _category,
                  label: (c) => c,
                  onChanged: (c) => setState(() => _category = c),
                ),
                const SizedBox(height: 12),
                LiquidGlassTextField(
                  controller: _titleController,
                  label: 'Title',
                  hintText: 'Auto-filled from PDF filename',
                ),
                const SizedBox(height: 12),
                LiquidGlassTextField(
                  controller: _academicYearController,
                  label: 'Academic year',
                  hintText: '2025-2026',
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final yr in quickYears)
                      ActionChip(
                        label: Text(yr),
                        onPressed: () =>
                            setState(() => _academicYearController.text = yr),
                      ),
                  ],
                ),
              ] else ...[
                if (exams.isEmpty || targetExam == null)
                  Text(
                    'No materials in this module yet. Add a material first.',
                    style: ExaTypography.cardSubtitle(scheme.onSurfaceVariant),
                  )
                else
                  LiquidGlassDropdown<ExamItem>(
                    label: 'Attach solution to',
                    value: targetExam,
                    items: exams,
                    itemLabel: (e) => '${e.title} (${e.category})',
                    onChanged: (e) => setState(() => _qaTargetExamId = e.id),
                  ),
              ],
              const SizedBox(height: 14),
              LiquidGlassButton(
                label: _pickedPdf == null
                    ? 'Pick PDF (max 4 MB)'
                    : '${_pickedPdf!.name} (${_formatBytes(_pickedPdf!.sizeBytes)})',
                icon: Icons.attach_file_rounded,
                style: LiquidGlassButtonStyle.secondary,
                onPressed: _busy ? null : _selectQuickAddPdf,
              ),
              const SizedBox(height: 8),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Keep path for next upload',
                  style: ExaTypography.cardSubtitle(scheme.onSurface),
                ),
                value: _keepContext,
                onChanged: (v) => setState(() => _keepContext = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        LiquidGlassButton(
          label: _uploadRole == _UploadRole.solution
              ? 'Publish Solution'
              : 'Publish Material',
          icon: Icons.cloud_upload_outlined,
          loading: _busy,
          onPressed: _busy ? null : _publishQuickAdd,
        ),
      ],
    );
  }

  Widget _buildManageTab(BuildContext context, Catalog catalog) {
    final faculty = _findById(catalog.faculties, _mFacultyId, (e) => e.id);
    final department = faculty == null
        ? null
        : _findById(faculty.departments, _mDepartmentId, (e) => e.id);
    final year = department == null
        ? null
        : _findById(department.years, _mYearId, (e) => e.id);
    final semester = year == null
        ? null
        : _findById(year.semesters, _mSemesterId, (e) => e.id);
    final module = semester == null
        ? null
        : _findById(semester.modules, _mModuleId, (e) => e.id);

    final breadcrumbs = <({String label, VoidCallback onTap})>[
      (label: 'Faculties', onTap: () => setState(_resetManagePath)),
      if (faculty != null)
        (
          label: faculty.name,
          onTap: () => setState(() {
            _mDepartmentId = _mYearId = _mSemesterId = _mModuleId = null;
          }),
        ),
      if (department != null)
        (
          label: department.name,
          onTap: () => setState(() {
            _mYearId = _mSemesterId = _mModuleId = null;
          }),
        ),
      if (year != null)
        (
          label: year.name,
          onTap: () => setState(() {
            _mSemesterId = _mModuleId = null;
          }),
        ),
      if (semester != null)
        (
          label: semester.name,
          onTap: () => setState(() {
            _mModuleId = null;
          }),
        ),
      if (module != null) (label: module.name, onTap: () {}),
    ];

    final Widget content;
    if (faculty == null) {
      content = _buildStructureList(
        entity: AdminStructureEntity.faculty,
        parentIds: const [],
        items: catalog.faculties
            .map(
              (f) => (
                id: f.id,
                name: f.name,
                meta: '${f.departments.length} specialities',
              ),
            )
            .toList(),
        onOpen: (id) => setState(() => _mFacultyId = id),
      );
    } else if (department == null) {
      content = _buildStructureList(
        entity: AdminStructureEntity.department,
        parentIds: [faculty.id],
        items: faculty.departments
            .map(
              (d) => (id: d.id, name: d.name, meta: '${d.years.length} years'),
            )
            .toList(),
        onOpen: (id) => setState(() => _mDepartmentId = id),
      );
    } else if (year == null) {
      content = _buildStructureList(
        entity: AdminStructureEntity.year,
        parentIds: [faculty.id, department.id],
        items: department.years
            .map(
              (y) => (
                id: y.id,
                name: y.name,
                meta: '${y.semesters.length} semesters',
              ),
            )
            .toList(),
        onOpen: (id) => setState(() => _mYearId = id),
      );
    } else if (semester == null) {
      content = _buildStructureList(
        entity: AdminStructureEntity.semester,
        parentIds: [faculty.id, department.id, year.id],
        items: year.semesters
            .map(
              (s) =>
                  (id: s.id, name: s.name, meta: '${s.modules.length} modules'),
            )
            .toList(),
        onOpen: (id) => setState(() => _mSemesterId = id),
      );
    } else if (module == null) {
      content = _buildStructureList(
        entity: AdminStructureEntity.module,
        parentIds: [faculty.id, department.id, year.id, semester.id],
        items: semester.modules
            .map(
              (m) =>
                  (id: m.id, name: m.name, meta: '${m.exams.length} materials'),
            )
            .toList(),
        onOpen: (id) => setState(() => _mModuleId = id),
      );
    } else {
      content = _buildModuleMaterialsList(
        facultyId: faculty.id,
        departmentId: department.id,
        yearId: year.id,
        semesterId: semester.id,
        module: module,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(
            horizontal: ExaSpacing.screenHorizontal,
            vertical: 4,
          ),
          child: Row(
            children: [
              for (var i = 0; i < breadcrumbs.length; i++) ...[
                ActionChip(
                  label: Text(breadcrumbs[i].label),
                  onPressed: breadcrumbs[i].onTap,
                ),
                if (i != breadcrumbs.length - 1)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 2),
                    child: Icon(Icons.chevron_right_rounded, size: 16),
                  ),
              ],
            ],
          ),
        ),
        Expanded(child: content),
      ],
    );
  }

  Widget _buildStructureList({
    required AdminStructureEntity entity,
    required List<String> parentIds,
    required List<({String id, String name, String meta})> items,
    required ValueChanged<String> onOpen,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        ExaSpacing.screenHorizontal,
        8,
        ExaSpacing.screenHorizontal,
        28,
      ),
      children: [
        LiquidGlassButton(
          label: 'Add ${entity.singularLabel}',
          icon: Icons.add_rounded,
          onPressed: _busy
              ? null
              : () => _showCreateStructureDialog(
                  entity: entity,
                  parentIds: parentIds,
                ),
        ),
        const SizedBox(height: 12),
        if (items.isEmpty)
          EmptyState(message: 'No ${entity.pluralLabel.toLowerCase()} yet.')
        else
          for (var i = 0; i < items.length; i++) ...[
            Builder(
              builder: (context) {
                final entry = items[i];
                final pathIds = [...parentIds, entry.id];
                return LiquidGlassCard(
                  minHeight: 68,
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 8, 12),
                  onTap: () => onOpen(entry.id),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entry.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: ExaTypography.cardTitle(scheme.onSurface),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${entry.id} · ${entry.meta}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: ExaTypography.cardSubtitle(
                                scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      PopupMenuButton<String>(
                        tooltip: 'Actions',
                        onSelected: (action) {
                          if (action == 'rename') {
                            unawaited(
                              _showRenameStructureDialog(
                                entity: entity,
                                pathIds: pathIds,
                                currentName: entry.name,
                              ),
                            );
                          } else if (action == 'delete') {
                            unawaited(
                              _confirmDeleteStructure(
                                entity: entity,
                                pathIds: pathIds,
                                name: entry.name,
                              ),
                            );
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'rename', child: Text('Rename')),
                          PopupMenuItem(value: 'delete', child: Text('Delete')),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
            if (i != items.length - 1)
              const SizedBox(height: ExaSpacing.cardGap),
          ],
      ],
    );
  }

  Widget _buildModuleMaterialsList({
    required String facultyId,
    required String departmentId,
    required String yearId,
    required String semesterId,
    required Module module,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final filtered = _manageCategoryFilter == 'All'
        ? module.exams
        : module.exams
              .where((e) => e.category == _manageCategoryFilter)
              .toList(growable: false);

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        ExaSpacing.screenHorizontal,
        8,
        ExaSpacing.screenHorizontal,
        28,
      ),
      children: [
        LiquidGlassButton(
          label: 'Quick Add material here',
          icon: Icons.add_rounded,
          onPressed: () {
            setState(() {
              _qaFacultyId = facultyId;
              _qaDepartmentId = departmentId;
              _qaYearId = yearId;
              _qaSemesterId = semesterId;
              _qaModuleId = module.id;
              _uploadRole = _UploadRole.document;
              _tab = _AdminTab.quickAdd;
            });
          },
        ),
        const SizedBox(height: 10),
        LiquidGlassSegmentedControl<String>(
          values: const ['All', 'Cours', 'TD', 'TP'],
          selected: _manageCategoryFilter,
          label: (v) => v,
          onChanged: (v) => setState(() => _manageCategoryFilter = v),
        ),
        const SizedBox(height: 12),
        if (filtered.isEmpty)
          const EmptyState(message: 'No materials in this module.')
        else
          for (var i = 0; i < filtered.length; i++) ...[
            Builder(
              builder: (context) {
                final item = filtered[i];
                final hasSolution = item.solutionUrl != null;
                return LiquidGlassCard(
                  minHeight: 72,
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 12, 12),
                  onTap: _busy
                      ? null
                      : () => _showExamActions(
                          item,
                          facultyId: facultyId,
                          departmentId: departmentId,
                          yearId: yearId,
                          semesterId: semesterId,
                          moduleId: module.id,
                        ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: ExaTypography.cardTitle(scheme.onSurface),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${item.category} · ${item.academicYear} · ${_formatSizeKb(item.sizeKb)}'
                              '${hasSolution ? ' · Solution ✓' : ''}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: ExaTypography.cardSubtitle(
                                scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        Icons.more_vert_rounded,
                        color: scheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                );
              },
            ),
            if (i != filtered.length - 1)
              const SizedBox(height: ExaSpacing.cardGap),
          ],
      ],
    );
  }
}

class _PickerWithAddRow<T> extends StatelessWidget {
  const _PickerWithAddRow({
    required this.label,
    required this.value,
    required this.items,
    required this.itemLabel,
    required this.onChanged,
    required this.onAdd,
  });

  final String label;
  final T? value;
  final List<T> items;
  final String Function(T) itemLabel;
  final ValueChanged<T> onChanged;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: items.isEmpty || value == null
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: ExaTypography.sectionLabel(
                        scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'None yet — tap + to create',
                      style: ExaTypography.cardSubtitle(
                        scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                )
              : LiquidGlassDropdown<T>(
                  label: label,
                  value: value as T,
                  items: items,
                  itemLabel: itemLabel,
                  onChanged: onChanged,
                ),
        ),
        const SizedBox(width: 8),
        LiquidGlassIconButton(
          icon: Icons.add_rounded,
          tooltip: 'Add $label',
          onPressed: onAdd,
        ),
      ],
    );
  }
}

T? _findById<T>(List<T> items, String? id, String Function(T) idOf) {
  if (id == null) return null;
  for (final item in items) {
    if (idOf(item) == id) return item;
  }
  return null;
}

String _formatBytes(int bytes) {
  if (bytes >= 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  return '${(bytes / 1024).ceil()} KB';
}

String _formatSizeKb(int sizeKb) {
  if (sizeKb >= 1024) {
    return '${(sizeKb / 1024).toStringAsFixed(1)} MB';
  }
  return '$sizeKb KB';
}

class _CreateStructureDialog extends StatefulWidget {
  const _CreateStructureDialog({required this.entity});
  final AdminStructureEntity entity;

  @override
  State<_CreateStructureDialog> createState() => _CreateStructureDialogState();
}

class _CreateStructureDialogState extends State<_CreateStructureDialog> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _idController = TextEditingController();
  bool _idTouched = false;

  @override
  void dispose() {
    _nameController.dispose();
    _idController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LiquidGlassDialog(
    title: 'Add ${widget.entity.singularLabel}',
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        LiquidGlassTextField(
          controller: _nameController,
          label: 'Name',
          hintText: 'e.g. Computer Science',
          onChanged: (value) {
            if (!_idTouched) {
              _idController.text = slugifyAdminId(value);
            }
          },
        ),
        const SizedBox(height: 12),
        LiquidGlassTextField(
          controller: _idController,
          label: 'ID (lowercase slug)',
          hintText: 'e.g. computer-science',
          onChanged: (_) => _idTouched = true,
        ),
      ],
    ),
    actions: [
      LiquidGlassButton(
        label: 'Create',
        onPressed: () {
          final name = _nameController.text.trim();
          final id = _idController.text.trim();
          if (name.isEmpty ||
              !RegExp(r'^[a-z0-9][a-z0-9_-]{0,63}$').hasMatch(id)) {
            showLiquidGlassSnackBar(
              context,
              'Enter a valid name and lowercase slug ID.',
              isError: true,
            );
            return;
          }
          Navigator.of(context).pop((id: id, name: name));
        },
      ),
      LiquidGlassButton(
        label: 'Cancel',
        style: LiquidGlassButtonStyle.secondary,
        onPressed: () => Navigator.of(context).pop(),
      ),
    ],
  );
}

class _RenameStructureDialog extends StatefulWidget {
  const _RenameStructureDialog({
    required this.entity,
    required this.currentName,
  });
  final AdminStructureEntity entity;
  final String currentName;

  @override
  State<_RenameStructureDialog> createState() => _RenameStructureDialogState();
}

class _RenameStructureDialogState extends State<_RenameStructureDialog> {
  late final TextEditingController _nameController = TextEditingController(
    text: widget.currentName,
  );

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LiquidGlassDialog(
    title: 'Rename ${widget.entity.singularLabel}',
    content: LiquidGlassTextField(
      controller: _nameController,
      label: 'New name',
    ),
    actions: [
      LiquidGlassButton(
        label: 'Save',
        onPressed: () {
          final value = _nameController.text.trim();
          if (value.isEmpty) return;
          Navigator.of(context).pop(value);
        },
      ),
      LiquidGlassButton(
        label: 'Cancel',
        style: LiquidGlassButtonStyle.secondary,
        onPressed: () => Navigator.of(context).pop(),
      ),
    ],
  );
}

class _PdfTooLargeException implements Exception {
  const _PdfTooLargeException(this.sizeBytes);
  final int sizeBytes;
}

class _EditExamDialog extends StatefulWidget {
  const _EditExamDialog({required this.item});
  final ExamItem item;

  @override
  State<_EditExamDialog> createState() => _EditExamDialogState();
}

class _EditExamDialogState extends State<_EditExamDialog> {
  late final TextEditingController _titleController = TextEditingController(
    text: widget.item.title,
  );
  late final TextEditingController _yearController = TextEditingController(
    text: widget.item.academicYear,
  );
  late String _category = widget.item.category;

  @override
  void dispose() {
    _titleController.dispose();
    _yearController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LiquidGlassDialog(
    title: 'Edit material',
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LiquidGlassTextField(controller: _titleController, label: 'Title'),
        const SizedBox(height: 12),
        LiquidGlassTextField(
          controller: _yearController,
          label: 'Academic year',
          hintText: '2025-2026',
        ),
        const SizedBox(height: 12),
        LiquidGlassSegmentedControl<String>(
          values: const ['Cours', 'TD', 'TP'],
          selected: _category,
          label: (v) => v,
          onChanged: (v) => setState(() => _category = v),
        ),
      ],
    ),
    actions: [
      LiquidGlassButton(
        label: 'Save changes',
        onPressed: () {
          final title = _titleController.text.trim();
          final year = _yearController.text.trim();
          if (title.isEmpty || year.length < 4) {
            showLiquidGlassSnackBar(
              context,
              'Enter a valid title and academic year (e.g. 2025-2026).',
              isError: true,
            );
            return;
          }
          Navigator.of(context)
              .pop((title: title, year: year, category: _category));
        },
      ),
      LiquidGlassButton(
        label: 'Cancel',
        style: LiquidGlassButtonStyle.secondary,
        onPressed: () => Navigator.of(context).pop(),
      ),
    ],
  );
}
