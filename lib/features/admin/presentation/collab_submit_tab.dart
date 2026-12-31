import 'dart:async';
import 'dart:math';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/liquid_glass.dart';
import '../../../app/theme.dart';
import '../../catalog/models/catalog.dart';
import '../data/admin_api_client.dart';

class CollabSubmitTab extends StatefulWidget {
  const CollabSubmitTab({
    super.key,
    required this.api,
    required this.catalog,
    required this.onSubmitted,
  });

  final AdminApiClient api;
  final Catalog catalog;
  final Future<void> Function() onSubmitted;

  @override
  State<CollabSubmitTab> createState() => _CollabSubmitTabState();
}

class _CollabSubmitTabState extends State<CollabSubmitTab> {
  String? _facultyId;
  String? _departmentId;
  String? _yearId;
  String? _semesterId;
  String? _moduleId;
  String _category = 'Cours';

  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _academicYearController = TextEditingController(
    text: defaultAcademicYear(),
  );

  List<PickedAdminPdf> _selectedPdfs = const [];
  PickedAdminPdf? _solutionPdf;
  bool _submitting = false;
  double? _progress;
  final List<({String name, bool ok, String message})> _results = [];

  @override
  void initState() {
    super.initState();
    _initDefaults();
  }

  @override
  void didUpdateWidget(covariant CollabSubmitTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.catalog != widget.catalog) _initDefaults();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _academicYearController.dispose();
    super.dispose();
  }

  void _initDefaults() {
    final c = widget.catalog;
    if (c.faculties.isEmpty) return;
    final f = c.faculties.firstWhere(
      (x) => x.id == _facultyId,
      orElse: () => c.faculties.first,
    );
    _facultyId = f.id;
    if (f.departments.isEmpty) return;
    final d = f.departments.firstWhere(
      (x) => x.id == _departmentId,
      orElse: () => f.departments.first,
    );
    _departmentId = d.id;
    if (d.years.isEmpty) return;
    final y = d.years.firstWhere(
      (x) => x.id == _yearId,
      orElse: () => d.years.first,
    );
    _yearId = y.id;
    if (y.semesters.isEmpty) return;
    final s = y.semesters.firstWhere(
      (x) => x.id == _semesterId,
      orElse: () => y.semesters.first,
    );
    _semesterId = s.id;
    if (s.modules.isEmpty) return;
    final m = s.modules.firstWhere(
      (x) => x.id == _moduleId,
      orElse: () => s.modules.first,
    );
    _moduleId = m.id;
  }

  String _randomKey() {
    final r = Random.secure();
    final bytes = List<int>.generate(12, (_) => r.nextInt(256));
    return 'mob-${bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join()}';
  }

  Future<void> _pickDocuments() async {
    try {
      final picked = await FilePicker.pickFiles(
        dialogTitle: 'Select PDF file(s)',
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
      );
      if (picked.isEmpty || !mounted) return;
      final loaded = <PickedAdminPdf>[];
      for (final file in picked) {
        final size = file.lengthSync() ?? await file.length();
        if (size != null && size > maxAdminPdfBytes) {
          if (mounted) {
            showLiquidGlassSnackBar(
              context,
              '${file.name} exceeds 4 MB limit.',
              isError: true,
            );
          }
          continue;
        }
        final bytes = await file.readAsBytes();
        if (bytes.lengthInBytes > maxAdminPdfBytes) continue;
        loaded.add(PickedAdminPdf(name: file.name, bytes: bytes));
      }
      if (!mounted) return;
      setState(() {
        _selectedPdfs = loaded;
        if (loaded.length == 1 && _titleController.text.trim().isEmpty) {
          _titleController.text = suggestDocumentTitle(loaded.first.name);
        }
      });
    } on Object {
      if (mounted) {
        showLiquidGlassSnackBar(
          context,
          'Could not read selected PDF files.',
          isError: true,
        );
      }
    }
  }

  Future<void> _pickSolution() async {
    try {
      final picked = await FilePicker.pickFile(
        dialogTitle: 'Select optional solution PDF',
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
      );
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      if (bytes.lengthInBytes > maxAdminPdfBytes) {
        if (mounted) {
          showLiquidGlassSnackBar(
            context,
            'Solution PDF exceeds 4 MB limit.',
            isError: true,
          );
        }
        return;
      }
      setState(() => _solutionPdf = PickedAdminPdf(name: picked.name, bytes: bytes));
    } on Object {
      if (mounted) {
        showLiquidGlassSnackBar(
          context,
          'Could not read solution PDF.',
          isError: true,
        );
      }
    }
  }

  Future<void> _submitAll() async {
    if (_facultyId == null ||
        _departmentId == null ||
        _yearId == null ||
        _semesterId == null ||
        _moduleId == null) {
      showLiquidGlassSnackBar(
        context,
        'Choose an academic destination first.',
        isError: true,
      );
      return;
    }
    if (_selectedPdfs.isEmpty) {
      showLiquidGlassSnackBar(
        context,
        'Select at least one PDF file.',
        isError: true,
      );
      return;
    }
    final title = _titleController.text.trim();
    final academicYear = _academicYearController.text.trim();
    if (title.isEmpty || academicYear.length < 4) {
      showLiquidGlassSnackBar(
        context,
        'Enter a valid title and academic year.',
        isError: true,
      );
      return;
    }

    setState(() {
      _submitting = true;
      _progress = 0;
      _results.clear();
    });

    try {
      String? solutionKey;
      if (_selectedPdfs.length == 1 && _solutionPdf != null) {
        solutionKey = await widget.api.stageSubmissionPdf(
          bytes: _solutionPdf!.bytes,
          kind: 'solution',
        );
      }

      for (var i = 0; i < _selectedPdfs.length; i++) {
        final pdf = _selectedPdfs[i];
        final itemTitle = _selectedPdfs.length == 1
            ? title
            : '$title — ${suggestDocumentTitle(pdf.name)}';
        try {
          final fileKey = await widget.api.stageSubmissionPdf(
            bytes: pdf.bytes,
            kind: 'document',
            onProgress: (sent, total) {
              if (!mounted || total <= 0) return;
              setState(
                () => _progress =
                    ((i + (sent / total)) / _selectedPdfs.length).clamp(0, 1),
              );
            },
          );
          await widget.api.createSubmission(
            kind: 'new_document',
            facultyId: _facultyId!,
            departmentId: _departmentId!,
            yearId: _yearId!,
            semesterId: _semesterId!,
            moduleId: _moduleId!,
            category: _category,
            title: itemTitle.length > 180
                ? itemTitle.substring(0, 180)
                : itemTitle,
            academicYear: academicYear,
            fileStorageKey: fileKey,
            solutionStorageKey: solutionKey,
            idempotencyKey: _randomKey(),
          );
          _results.add((
            name: pdf.name,
            ok: true,
            message: 'Submitted for review',
          ));
        } on AdminApiException catch (error) {
          _results.add((name: pdf.name, ok: false, message: error.message));
        } on Object {
          _results.add((
            name: pdf.name,
            ok: false,
            message: 'Upload failed — retry later.',
          ));
        }
        if (mounted) setState(() {});
      }

      if (!mounted) return;
      final anySuccess = _results.any((r) => r.ok);
      if (anySuccess) {
        unawaited(widget.onSubmitted());
        if (_results.every((r) => r.ok)) {
          setState(() {
            _selectedPdfs = const [];
            _solutionPdf = null;
            _titleController.clear();
          });
          showLiquidGlassSnackBar(
            context,
            'Submitted privately for review.',
          );
        }
      }
    } on AdminApiException catch (error) {
      if (mounted) {
        showLiquidGlassSnackBar(context, error.message, isError: true);
      }
    } finally {
      if (mounted) {
        setState(() {
          _submitting = false;
          _progress = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final faculties = widget.catalog.faculties;
    final faculty = faculties.where((x) => x.id == _facultyId).firstOrNull;
    final departments = faculty?.departments ?? const [];
    final dept = departments.where((x) => x.id == _departmentId).firstOrNull;
    final years = dept?.years ?? const [];
    final year = years.where((x) => x.id == _yearId).firstOrNull;
    final semesters = year?.semesters ?? const [];
    final sem = semesters.where((x) => x.id == _semesterId).firstOrNull;
    final modules = sem?.modules ?? const [];

    return ListView(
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
          child: Text(
            'Contributions are uploaded to private staging and enter pending '
            'review before appearing to students.',
            style: ExaTypography.cardSubtitle(scheme.onSurfaceVariant),
          ),
        ),
        const SizedBox(height: 14),
        _PickerField(
          label: 'Faculty',
          value: _facultyId,
          items: [for (final f in faculties) (f.id, f.name)],
          onChanged: (v) => setState(() {
            _facultyId = v;
            _departmentId = _yearId = _semesterId = _moduleId = null;
            _initDefaults();
          }),
        ),
        _PickerField(
          label: 'Department / Speciality',
          value: _departmentId,
          items: [for (final d in departments) (d.id, d.name)],
          onChanged: (v) => setState(() {
            _departmentId = v;
            _yearId = _semesterId = _moduleId = null;
            _initDefaults();
          }),
        ),
        Row(
          children: [
            Expanded(
              child: _PickerField(
                label: 'Year',
                value: _yearId,
                items: [for (final y in years) (y.id, y.name)],
                onChanged: (v) => setState(() {
                  _yearId = v;
                  _semesterId = _moduleId = null;
                  _initDefaults();
                }),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _PickerField(
                label: 'Semester',
                value: _semesterId,
                items: [for (final s in semesters) (s.id, s.name)],
                onChanged: (v) => setState(() {
                  _semesterId = v;
                  _moduleId = null;
                  _initDefaults();
                }),
              ),
            ),
          ],
        ),
        Row(
          children: [
            Expanded(
              flex: 2,
              child: _PickerField(
                label: 'Module',
                value: _moduleId,
                items: [for (final m in modules) (m.id, m.name)],
                onChanged: (v) => setState(() => _moduleId = v),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _PickerField(
                label: 'Type',
                value: _category,
                items: const [('Cours', 'Cours'), ('TD', 'TD'), ('TP', 'TP')],
                onChanged: (v) {
                  if (v != null) setState(() => _category = v);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _titleController,
          decoration: const InputDecoration(labelText: 'Material title'),
          maxLength: 180,
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _academicYearController,
          decoration: const InputDecoration(labelText: 'Academic year'),
          maxLength: 20,
        ),
        const SizedBox(height: 10),
        LiquidGlassButton(
          label: _selectedPdfs.isEmpty
              ? 'Select PDF(s) (single or batch)'
              : '${_selectedPdfs.length} PDF(s) selected',
          icon: Icons.upload_file_rounded,
          style: LiquidGlassButtonStyle.secondary,
          onPressed: _submitting ? null : _pickDocuments,
        ),
        if (_selectedPdfs.length == 1) ...[
          const SizedBox(height: 8),
          LiquidGlassButton(
            label: _solutionPdf == null
                ? 'Attach optional solution PDF'
                : 'Solution: ${_solutionPdf!.name}',
            icon: Icons.task_alt_rounded,
            style: LiquidGlassButtonStyle.secondary,
            onPressed: _submitting ? null : _pickSolution,
          ),
        ],
        if (_progress != null) ...[
          const SizedBox(height: 12),
          LinearProgressIndicator(value: _progress),
        ],
        const SizedBox(height: 14),
        LiquidGlassButton(
          label: 'Stage & submit for review',
          icon: Icons.send_rounded,
          loading: _submitting,
          onPressed: _submitting ? null : _submitAll,
        ),
        if (_results.isNotEmpty) ...[
          const SizedBox(height: 14),
          ..._results.map(
            (r) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: LiquidGlassCard(
                minHeight: 0,
                padding: const EdgeInsets.all(12),
                child: Text(
                  '${r.ok ? '✓' : '✗'} ${r.name}: ${r.message}',
                  style: ExaTypography.cardSubtitle(
                    r.ok ? scheme.primary : scheme.error,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _PickerField extends StatelessWidget {
  const _PickerField({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final String label;
  final String? value;
  final List<(String, String)> items;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final safeValue = items.any((e) => e.$1 == value) ? value : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DropdownButtonFormField<String>(
        key: ValueKey('${label}_$safeValue'),
        initialValue: safeValue,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: [
          for (final (id, name) in items)
            DropdownMenuItem(
              value: id,
              child: Text(name, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: onChanged,
      ),
    );
  }
}
