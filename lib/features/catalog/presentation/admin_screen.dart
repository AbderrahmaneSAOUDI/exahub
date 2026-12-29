import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/catalog_tiles.dart';
import '../../../app/liquid_glass.dart';
import '../../../app/theme.dart';
import '../data/github_catalog_service.dart';
import '../models/catalog.dart';

typedef PickedPdf = ({String name, List<int> bytes, int size});

typedef AdminMaterialRow = ({
  YearLevel year,
  Semester semester,
  Module module,
  ExamItem item,
});

enum _AdminItemAction { edit, delete }

class AdminScreen extends StatefulWidget {
  const AdminScreen({
    super.key,
    this.githubService,
    this.initialCatalogJson,
    this.initialError,
  });

  final GitHubCatalogService? githubService;
  final Map<String, dynamic>? initialCatalogJson;
  final String? initialError;

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  late final GitHubCatalogService _github =
      widget.githubService ?? GitHubCatalogService();
  Map<String, dynamic>? _json;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialCatalogJson != null || widget.initialError != null) {
      _json = widget.initialCatalogJson;
      _error = widget.initialError;
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final token = await _github.token;
      if (!mounted) return;
      if (token == null || token.trim().isEmpty) {
        await _openSettings();
      }
      if (mounted) await _load();
    });
  }

  Future<void> _openSettings() async {
    final saved = await Navigator.of(context).push<bool>(
      buildGlassRoute<bool>(
        builder: (_) => AdminGitHubSettingsScreen(githubService: _github),
      ),
    );
    if (saved == true && mounted) {
      await _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await _github.fetchCatalog();
      if (mounted) setState(() => _json = result.json);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Check repository access and token.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  List<AdminMaterialRow> get _items {
    final catalog = _json == null ? null : Catalog.fromJson(_json!);
    if (catalog == null) return [];
    return [
      for (final f in catalog.faculties)
        for (final d in f.departments)
          for (final y in d.years)
            for (final s in y.semesters)
              for (final m in s.modules)
                for (final e in m.exams)
                  (year: y, semester: s, module: m, item: e),
    ];
  }

  Future<void> _openUpload() async {
    final json = _json;
    if (json == null) return;
    final catalog = Catalog.fromJson(json);
    final updated = await Navigator.of(context).push<bool>(
      buildGlassRoute<bool>(
        builder: (_) => AdminMaterialFormScreen.upload(
          githubService: _github,
          catalog: catalog,
        ),
      ),
    );
    if (updated == true && mounted) await _load();
  }

  Future<void> _openEdit(AdminMaterialRow row) async {
    final updated = await Navigator.of(context).push<bool>(
      buildGlassRoute<bool>(
        builder: (_) => AdminMaterialFormScreen.edit(
          githubService: _github,
          row: row,
        ),
      ),
    );
    if (updated == true && mounted) await _load();
  }

  Future<void> _openRowMenu(
    BuildContext anchorContext,
    AdminMaterialRow row,
  ) async {
    final action = await showLiquidGlassPopupMenu<_AdminItemAction>(
      context: anchorContext,
      items: const [
        LiquidGlassMenuItem(
          value: _AdminItemAction.edit,
          label: 'Edit material',
          icon: Icons.edit_outlined,
        ),
        LiquidGlassMenuItem(
          value: _AdminItemAction.delete,
          label: 'Delete material',
          icon: Icons.delete_outline_rounded,
          destructive: true,
        ),
      ],
    );
    if (!mounted || action == null) return;
    switch (action) {
      case _AdminItemAction.edit:
        await _openEdit(row);
      case _AdminItemAction.delete:
        await _confirmDelete(row);
    }
  }

  Future<void> _confirmDelete(AdminMaterialRow row) async {
    final confirmed = await showLiquidGlassBottomSheet<bool>(
      context: context,
      builder: (sheetContext) => LiquidGlassBottomSheet(
        title: 'Delete material?',
        message: 'Remove this material and its PDF files?',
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
    if (confirmed != true) return;
    setState(() => _busy = true);
    try {
      final latest = await _github.fetchCatalog();
      final base =
          'FST/MI/${row.year.id}/${row.semester.id}/${row.module.id}/${row.item.id}';
      await _github.deletePath('$base.pdf', 'Delete ${row.item.id} exam');
      if (row.item.solutionUrl != null) {
        await _github.deletePath(
          '${base}_solution.pdf',
          'Delete ${row.item.id} solution',
        );
      }
      (_findModule(latest.json, row.module.id)['exams'] as List).removeWhere(
        (e) => e['id'] == row.item.id,
      );
      await _github.saveCatalog(
        latest.json,
        latest.sha,
        'Remove ${row.item.id}',
      );
      await _load();
      if (mounted) showLiquidGlassSnackBar(context, 'Material deleted.');
    } catch (_) {
      if (mounted) {
        showLiquidGlassSnackBar(
          context,
          'Delete failed. Check GitHub access and retry.',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final sectionColor = dark
        ? ExaColors.darkSectionLabel
        : ExaColors.lightSectionLabel;
    final items = _items;
    final hasError = _error != null && !_busy;

    return LiquidGlassScaffold(
      ambientVariant: hasError ? AmbientVariant.error : AmbientVariant.years,
      appBar: const LiquidGlassAppBar(title: 'Admin'),
      bottomBar: hasError || _busy
          ? null
          : Padding(
              padding: const EdgeInsets.fromLTRB(
                ExaSpacing.screenHorizontal,
                8,
                ExaSpacing.screenHorizontal,
                ExaSpacing.bottomActionPadding,
              ),
              child: LiquidGlassButton(
                label: 'GitHub settings',
                style: LiquidGlassButtonStyle.secondary,
                onPressed: _openSettings,
              ),
            ),
      body: _busy
          ? const GlassSkeleton(itemCount: 3)
          : hasError
          ? ErrorState(
              title: "Couldn't read catalog.json.",
              message: _error,
              primaryLabel: 'Retry',
              onPrimary: _load,
              secondaryLabel: 'GitHub settings',
              onSecondary: _openSettings,
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                ExaSpacing.screenHorizontal,
                14,
                ExaSpacing.screenHorizontal,
                20,
              ),
              children: [
                LiquidGlassButton(
                  label: 'Upload material',
                  icon: Icons.add_rounded,
                  style: LiquidGlassButtonStyle.primary,
                  onPressed: _json == null ? null : _openUpload,
                ),
                const SizedBox(height: 22),
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: 2,
                    bottom: 10,
                  ),
                  child: Text(
                    'Materials',
                    style: ExaTypography.sectionLabel(sectionColor),
                  ),
                ),
                if (items.isEmpty)
                  const EmptyState(message: 'No materials in catalog.')
                else
                  for (var i = 0; i < items.length; i++) ...[
                    Builder(
                      builder: (context) {
                        final row = items[i];
                        final year = row.item.academicYear.replaceAll('-', '–');
                        return DocumentTile(
                          title: row.item.title,
                          subtitle:
                              '${row.year.name} · ${row.semester.name} · $year',
                          hasSolution: row.item.solutionUrl != null,
                          onTap: () => _openEdit(row),
                          trailing: Builder(
                            builder: (anchorContext) => LiquidGlassIconButton(
                              icon: Icons.more_horiz_rounded,
                              tooltip: 'Material actions',
                              plain: true,
                              onPressed: () => _openRowMenu(anchorContext, row),
                            ),
                          ),
                        );
                      },
                    ),
                    if (i != items.length - 1)
                      const SizedBox(height: ExaSpacing.cardGap),
                  ],
              ],
            ),
    );
  }
}

/// Dedicated Liquid Glass GitHub settings screen matching reference 11.
class AdminGitHubSettingsScreen extends StatefulWidget {
  const AdminGitHubSettingsScreen({super.key, required this.githubService});
  final GitHubCatalogService githubService;

  @override
  State<AdminGitHubSettingsScreen> createState() =>
      _AdminGitHubSettingsScreenState();
}

class _AdminGitHubSettingsScreenState extends State<AdminGitHubSettingsScreen> {
  final _token = TextEditingController();
  final _owner = TextEditingController();
  final _repo = TextEditingController();
  final _branch = TextEditingController();
  String? _tokenError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadCurrent();
  }

  Future<void> _loadCurrent() async {
    try {
      final token = await widget.githubService.token;
      final owner = await widget.githubService.owner;
      final repo = await widget.githubService.repo;
      final branch = await widget.githubService.branch;
      if (!mounted) return;
      _token.text = token ?? '';
      _owner.text = owner;
      _repo.text = repo;
      _branch.text = branch;
    } on Object {
      // Keep default empty inputs if storage cannot be read.
    }
  }

  Future<void> _save() async {
    if (_token.text.trim().isEmpty) {
      setState(() => _tokenError = 'Token is required.');
      return;
    }
    setState(() {
      _saving = true;
      _tokenError = null;
    });
    try {
      await widget.githubService.saveSettings(
        token: _token.text,
        owner: _owner.text,
        repo: _repo.text,
        branch: _branch.text,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        showLiquidGlassSnackBar(
          context,
          "Couldn't save GitHub settings.",
          isError: true,
        );
      }
    }
  }

  @override
  void dispose() {
    _token.dispose();
    _owner.dispose();
    _repo.dispose();
    _branch.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LiquidGlassScaffold(
    ambientVariant: AmbientVariant.admin,
    appBar: const LiquidGlassAppBar(title: 'GitHub settings'),
    bottomBar: Padding(
      padding: const EdgeInsets.fromLTRB(
        ExaSpacing.screenHorizontal,
        8,
        ExaSpacing.screenHorizontal,
        ExaSpacing.bottomActionPadding,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          LiquidGlassButton(
            label: 'Save settings',
            loading: _saving,
            onPressed: _save,
          ),
          const SizedBox(height: 10),
          LiquidGlassButton(
            label: 'Cancel',
            style: LiquidGlassButtonStyle.secondary,
            onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          ),
        ],
      ),
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(
        ExaSpacing.screenHorizontal,
        14,
        ExaSpacing.screenHorizontal,
        24,
      ),
      children: [
        LiquidGlassTextField(
          controller: _token,
          label: 'Personal access token',
          obscureText: true,
          errorText: _tokenError,
          textInputAction: TextInputAction.next,
          onChanged: (_) {
            if (_tokenError != null) setState(() => _tokenError = null);
          },
        ),
        const SizedBox(height: 16),
        LiquidGlassTextField(
          controller: _owner,
          label: 'Repository owner',
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: 16),
        LiquidGlassTextField(
          controller: _repo,
          label: 'Repository name',
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: 16),
        LiquidGlassTextField(
          controller: _branch,
          label: 'Branch',
          textInputAction: TextInputAction.done,
        ),
      ],
    ),
  );
}

/// Dedicated Upload/Edit screen matching references 12 and 13.
class AdminMaterialFormScreen extends StatefulWidget {
  const AdminMaterialFormScreen.upload({
    super.key,
    required this.githubService,
    required Catalog this.catalog,
  }) : row = null;

  const AdminMaterialFormScreen.edit({
    super.key,
    required this.githubService,
    required AdminMaterialRow this.row,
  }) : catalog = null;

  final GitHubCatalogService githubService;
  final Catalog? catalog;
  final AdminMaterialRow? row;

  bool get isEdit => row != null;

  @override
  State<AdminMaterialFormScreen> createState() =>
      _AdminMaterialFormScreenState();
}

class _AdminMaterialFormScreenState extends State<AdminMaterialFormScreen> {
  late final TextEditingController _title;
  late final TextEditingController _academicYear;
  late String _category;
  List<YearLevel> _years = const [];
  YearLevel? _year;
  Semester? _semester;
  Module? _module;
  PickedPdf? _examPdf;
  PickedPdf? _solutionPdf;
  String? _titleError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final row = widget.row;
    if (row != null) {
      _title = TextEditingController(text: row.item.title);
      _academicYear = TextEditingController(text: row.item.academicYear);
      _category = row.item.category;
    } else {
      _title = TextEditingController();
      _academicYear = TextEditingController(text: '2024-2025');
      _category = 'Cours';
      final departments = widget.catalog!.faculties
          .expand((f) => f.departments)
          .toList(growable: false);
      if (departments.isNotEmpty) {
        _years = departments.first.years;
        if (_years.isNotEmpty) {
          _year = _years.first;
          if (_year!.semesters.isNotEmpty) {
            _semester = _year!.semesters.first;
            if (_semester!.modules.isNotEmpty) {
              _module = _semester!.modules.first;
            }
          }
        }
      }
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _academicYear.dispose();
    super.dispose();
  }

  Future<PickedPdf?> _pickPdf() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
    );
    if (result.isEmpty) return null;
    final file = result.single;
    final bytes = await file.readAsBytes();
    return (
      name: file.name,
      bytes: bytes,
      size: await file.length() ?? bytes.length,
    );
  }

  Future<void> _submit() async {
    final trimmedTitle = _title.text.trim();
    if (trimmedTitle.isEmpty) {
      setState(() => _titleError = 'Title is required.');
      return;
    }
    if (!widget.isEdit &&
        (_year == null || _semester == null || _module == null)) {
      showLiquidGlassSnackBar(
        context,
        'Choose year, semester, and module.',
        isError: true,
      );
      return;
    }
    if (!widget.isEdit && _examPdf == null) {
      showLiquidGlassSnackBar(
        context,
        'Choose the required PDF file.',
        isError: true,
      );
      return;
    }

    setState(() {
      _saving = true;
      _titleError = null;
    });
    var stage = 'Reading the latest catalog';
    try {
      final owner = await widget.githubService.owner;
      final repo = await widget.githubService.repo;
      final branch = await widget.githubService.branch;

      if (widget.isEdit) {
        final row = widget.row!;
        final latest = await widget.githubService.fetchCatalog();
        final jsonItem = _findExam(latest.json, row.item.id);
        final selectedSolution = _solutionPdf;
        if (selectedSolution != null) {
          final base =
              'FST/MI/${row.year.id}/${row.semester.id}/${row.module.id}/${row.item.id}';
          stage = 'Uploading solution PDF';
          await widget.githubService.putBytes(
            '${base}_solution.pdf',
            selectedSolution.bytes,
            'Update ${row.item.id} solution',
          );
          jsonItem['solutionUrl'] =
              'https://raw.githubusercontent.com/$owner/$repo/$branch/${base}_solution.pdf';
          jsonItem['solutionSizeKb'] = (selectedSolution.size / 1024).ceil();
        }
        jsonItem['title'] = trimmedTitle;
        jsonItem['academicYear'] = _academicYear.text.trim();
        jsonItem['category'] = _category;
        stage = 'Saving the catalog update';
        await widget.githubService.saveCatalog(
          latest.json,
          latest.sha,
          'Update ${row.item.id}',
        );
      } else {
        final year = _year!;
        final semester = _semester!;
        final module = _module!;
        final exam = _examPdf!;
        final solution = _solutionPdf;
        final id = 'material-${DateTime.now().microsecondsSinceEpoch}';
        final base = 'FST/MI/${year.id}/${semester.id}/${module.id}/$id';
        stage = 'Uploading exam PDF';
        await widget.githubService.putBytes(
          '$base.pdf',
          exam.bytes,
          'Add $id exam',
        );
        String? solutionUrl;
        if (solution != null) {
          stage = 'Uploading solution PDF';
          await widget.githubService.putBytes(
            '${base}_solution.pdf',
            solution.bytes,
            'Add $id solution',
          );
          solutionUrl =
              'https://raw.githubusercontent.com/$owner/$repo/$branch/${base}_solution.pdf';
        }
        stage = 'Reading the latest catalog';
        final latest = await widget.githubService.fetchCatalog();
        final moduleJson = _findModule(latest.json, module.id);
        (moduleJson['exams'] as List).add(
          ExamItem(
            id: id,
            title: trimmedTitle,
            academicYear: _academicYear.text.trim(),
            category: _category,
            pdfUrl:
                'https://raw.githubusercontent.com/$owner/$repo/$branch/$base.pdf',
            sizeKb: (exam.size / 1024).ceil(),
            solutionUrl: solutionUrl,
            solutionSizeKb: solution == null
                ? null
                : (solution.size / 1024).ceil(),
          ).toJson(),
        );
        stage = 'Saving the catalog update';
        await widget.githubService.saveCatalog(
          latest.json,
          latest.sha,
          'Add $id to catalog',
        );
      }

      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (error) {
      final detail = switch (error) {
        DioException(:final response) when response != null =>
          'HTTP ${response.statusCode}${_githubMessage(response.data)}',
        DioException(:final type) => 'Network error ($type)',
        StateError(:final message) => message,
        _ => error.runtimeType.toString(),
      };
      if (mounted) {
        setState(() => _saving = false);
        showLiquidGlassSnackBar(
          context,
          '$stage failed: $detail',
          isError: true,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final labelColor = dark
        ? ExaColors.darkSectionLabel
        : ExaColors.lightSectionLabel;
    final existingSolution = widget.row?.item.solutionUrl != null;
    final existingSolutionSize = widget.row?.item.solutionSizeKb;

    return LiquidGlassScaffold(
      ambientVariant: AmbientVariant.admin,
      appBar: LiquidGlassAppBar(
        title: widget.isEdit ? 'Edit material' : 'Upload material',
      ),
      bottomBar: Padding(
        padding: const EdgeInsets.fromLTRB(
          ExaSpacing.screenHorizontal,
          8,
          ExaSpacing.screenHorizontal,
          ExaSpacing.bottomActionPadding,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LiquidGlassButton(
              label: widget.isEdit ? 'Save changes' : 'Upload material',
              loading: _saving,
              onPressed: _submit,
            ),
            if (widget.isEdit) ...[
              const SizedBox(height: 10),
              LiquidGlassButton(
                label: 'Cancel',
                style: LiquidGlassButtonStyle.secondary,
                onPressed: _saving
                    ? null
                    : () => Navigator.of(context).pop(false),
              ),
            ],
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          ExaSpacing.screenHorizontal,
          14,
          ExaSpacing.screenHorizontal,
          24,
        ),
        children: [
          if (!widget.isEdit && _year != null && _semester != null && _module != null) ...[
            Row(
              children: [
                Expanded(
                  child: LiquidGlassDropdown<YearLevel>(
                    label: 'Year',
                    value: _year!,
                    items: _years,
                    itemLabel: (y) => y.name,
                    onChanged: (value) => setState(() {
                      _year = value;
                      _semester = value.semesters.isNotEmpty
                          ? value.semesters.first
                          : null;
                      _module = _semester != null && _semester!.modules.isNotEmpty
                          ? _semester!.modules.first
                          : null;
                    }),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: LiquidGlassDropdown<Semester>(
                    label: 'Semester',
                    value: _semester!,
                    items: _year!.semesters,
                    itemLabel: (s) => s.name,
                    onChanged: (value) => setState(() {
                      _semester = value;
                      _module = value.modules.isNotEmpty
                          ? value.modules.first
                          : null;
                    }),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            LiquidGlassDropdown<Module>(
              label: 'Module',
              value: _module!,
              items: _semester!.modules,
              itemLabel: (m) => m.name,
              onChanged: (value) => setState(() => _module = value),
            ),
            const SizedBox(height: 16),
          ],
          LiquidGlassTextField(
            controller: _title,
            label: 'Title',
            errorText: _titleError,
            textInputAction: TextInputAction.next,
            onChanged: (_) {
              if (_titleError != null) setState(() => _titleError = null);
            },
          ),
          const SizedBox(height: 16),
          LiquidGlassTextField(
            controller: _academicYear,
            label: 'Academic year',
            textInputAction: TextInputAction.done,
          ),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 2, bottom: 8),
            child: Text(
              'Category',
              style: ExaTypography.sectionLabel(labelColor),
            ),
          ),
          LiquidGlassSegmentedControl<String>(
            values: const ['Cours', 'TD', 'TP'],
            selected: _category,
            label: (value) => value,
            onChanged: (value) => setState(() => _category = value),
          ),
          const SizedBox(height: 18),
          if (widget.isEdit) ...[
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 2, bottom: 8),
              child: Text(
                'Solution PDF',
                style: ExaTypography.sectionLabel(labelColor),
              ),
            ),
            DocumentTile(
              title: _solutionPdf != null
                  ? _solutionPdf!.name
                  : existingSolution
                  ? 'Current solution'
                  : 'Add solution PDF',
              subtitle: _solutionPdf != null
                  ? '${(_solutionPdf!.size / 1024).ceil()} KB · Replace file'
                  : existingSolution
                  ? '${existingSolutionSize ?? 0} KB · Replace file'
                  : 'Optional · PDF only',
              isSolution: true,
              onTap: () async {
                final file = await _pickPdf();
                if (file != null && mounted) {
                  setState(() => _solutionPdf = file);
                }
              },
              trailing: Icon(
                Icons.refresh_rounded,
                size: 20,
                color: dark
                    ? ExaColors.darkTextPrimary
                    : ExaColors.lightTextPrimary,
              ),
            ),
          ] else
            Row(
              children: [
                Expanded(
                  child: _FilePickerGlassCard(
                    title: _examPdf?.name ?? '+ Required PDF',
                    subtitle: _examPdf != null
                        ? '${(_examPdf!.size / 1024).ceil()} KB'
                        : 'PDF only',
                    onTap: () async {
                      final file = await _pickPdf();
                      if (file != null && mounted) {
                        setState(() => _examPdf = file);
                      }
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _FilePickerGlassCard(
                    title: _solutionPdf?.name ?? '+ Solution PDF',
                    subtitle: _solutionPdf != null
                        ? '${(_solutionPdf!.size / 1024).ceil()} KB'
                        : 'Optional',
                    onTap: () async {
                      final file = await _pickPdf();
                      if (file != null && mounted) {
                        setState(() => _solutionPdf = file);
                      }
                    },
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _FilePickerGlassCard extends StatelessWidget {
  const _FilePickerGlassCard({
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final primaryInk = dark
        ? ExaColors.darkTextPrimary
        : ExaColors.lightTextPrimary;
    final secondaryInk = dark
        ? ExaColors.darkTextSecondary
        : ExaColors.lightTextSecondary;

    return LiquidGlassCard(
      minHeight: 74,
      radius: ExaRadii.field,
      padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 14, 14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ExaTypography.button(primaryInk),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ExaTypography.cardSubtitle(secondaryInk),
          ),
        ],
      ),
    );
  }
}

String _githubMessage(Object? data) {
  if (data is Map && data['message'] is String) {
    return ': ${data['message']}';
  }
  return '';
}

Map<String, dynamic> _findModule(Map<String, dynamic> json, String id) {
  for (final f in json['faculties'] as List) {
    for (final d in f['departments'] as List) {
      for (final y in d['years'] as List) {
        for (final s in y['semesters'] as List) {
          for (final m in s['modules'] as List) {
            if (m['id'] == id) return m as Map<String, dynamic>;
          }
        }
      }
    }
  }
  throw StateError('Module no longer exists');
}

Map<String, dynamic> _findExam(Map<String, dynamic> json, String id) {
  for (final f in json['faculties'] as List) {
    for (final d in f['departments'] as List) {
      for (final y in d['years'] as List) {
        for (final s in y['semesters'] as List) {
          for (final m in s['modules'] as List) {
            for (final e in m['exams'] as List) {
              if (e['id'] == id) return e as Map<String, dynamic>;
            }
          }
        }
      }
    }
  }
  throw StateError('Item no longer exists');
}
