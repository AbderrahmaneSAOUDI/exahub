import 'package:file_picker/file_picker.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../data/github_catalog_service.dart';
import '../models/catalog.dart';

typedef PickedPdf = ({String name, List<int> bytes, int size});

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});
  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  final _github = GitHubCatalogService();
  Map<String, dynamic>? _json;
  String? _error;
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (await _github.token == null && mounted) await _settings();
      await _load();
    });
  }

  Future<void> _settings() async {
    final token = TextEditingController(text: await _github.token ?? '');
    final owner = TextEditingController(text: await _github.owner);
    final repo = TextEditingController(text: await _github.repo);
    final branch = TextEditingController(text: await _github.branch);
    if (!mounted) return;
    final form = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('GitHub settings'),
        content: Form(
          key: form,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: token,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Personal access token',
                  ),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Token is required'
                      : null,
                ),
                TextFormField(
                  controller: owner,
                  decoration: const InputDecoration(
                    labelText: 'Repository owner',
                  ),
                ),
                TextFormField(
                  controller: repo,
                  decoration: const InputDecoration(
                    labelText: 'Repository name',
                  ),
                ),
                TextFormField(
                  controller: branch,
                  decoration: const InputDecoration(labelText: 'Branch'),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(context, true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved == true) {
      await _github.saveSettings(
        token: token.text,
        owner: owner.text,
        repo: repo.text,
        branch: branch.text,
      );
      if (mounted) await _load();
    }
    token.dispose();
    owner.dispose();
    repo.dispose();
    branch.dispose();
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
      if (mounted)
        setState(
          () => _error = 'Could not read catalog.json. Check the token and repository access.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  List<({YearLevel year, Semester semester, Module module, ExamItem item})>
  get _items {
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

  Future<void> _create() async {
    final catalog = Catalog.fromJson(_json!);
    final departments = catalog.faculties.expand((f) => f.departments).toList();
    if (departments.isEmpty) return;
    final d = departments.first;
    var year = d.years.first;
    var sem = year.semesters.first;
    var module = sem.modules.first;
    final title = TextEditingController();
    final academicYear = TextEditingController(text: '2024-2025');
    String category = 'Cours';
    PickedPdf? exam;
    PickedPdf? solution;
    final created = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: const Text('Upload course material'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<YearLevel>(
                  initialValue: year,
                  decoration: const InputDecoration(labelText: 'Year'),
                  items: [
                    for (final value in d.years)
                      DropdownMenuItem(value: value, child: Text(value.name)),
                  ],
                  onChanged: (value) => refresh(() {
                    year = value!;
                    sem = year.semesters.first;
                    module = sem.modules.first;
                  }),
                ),
                DropdownButtonFormField<Semester>(
                  key: ValueKey(year.id),
                  initialValue: sem,
                  decoration: const InputDecoration(labelText: 'Semester'),
                  items: [
                    for (final value in year.semesters)
                      DropdownMenuItem(value: value, child: Text(value.name)),
                  ],
                  onChanged: (value) => refresh(() {
                    sem = value!;
                    module = sem.modules.first;
                  }),
                ),
                DropdownButtonFormField<Module>(
                  key: ValueKey('${year.id}-${sem.id}'),
                  initialValue: module,
                  decoration: const InputDecoration(labelText: 'Module'),
                  items: [
                    for (final value in sem.modules)
                      DropdownMenuItem(value: value, child: Text(value.name)),
                  ],
                  onChanged: (value) => refresh(() => module = value!),
                ),
                TextField(
                  controller: title,
                  decoration: const InputDecoration(labelText: 'Title'),
                ),
                TextField(
                  controller: academicYear,
                  decoration: const InputDecoration(labelText: 'Academic year'),
                ),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: [
                    for (final c in const ['Cours', 'TD', 'TP'])
                      DropdownMenuItem(value: c, child: Text(c)),
                  ],
                  onChanged: (v) => refresh(() => category = v!),
                ),
                TextButton.icon(
                  onPressed: () async {
                    final f = await _pickPdf();
                    if (f != null) refresh(() => exam = f);
                  },
                  icon: const Icon(Icons.upload_file),
                  label: Text(exam?.name ?? 'Choose required PDF'),
                ),
                TextButton.icon(
                  onPressed: () async {
                    final f = await _pickPdf();
                    if (f != null) refresh(() => solution = f);
                  },
                  icon: const Icon(Icons.add),
                  label: Text(solution?.name ?? 'Choose optional solution'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Upload'),
            ),
          ],
        ),
      ),
    );
    if (created != true) {
      title.dispose();
      academicYear.dispose();
      return;
    }
    final selectedExam = exam;
    final selectedSolution = solution;
    if (title.text.trim().isEmpty || selectedExam == null) {
      _message('Enter a title and choose the required exam PDF.');
      title.dispose();
      academicYear.dispose();
      return;
    }
    setState(() => _busy = true);
    var stage = 'Preparing upload';
    try {
      final id = 'material-${DateTime.now().microsecondsSinceEpoch}';
      final base = 'FST/MI/${year.id}/${sem.id}/${module.id}/$id';
      final owner = await _github.owner;
      final repo = await _github.repo;
      final branch = await _github.branch;
      stage = 'Uploading exam PDF';
      await _github.putBytes('$base.pdf', selectedExam.bytes, 'Add $id exam');
      final solutionUrl = selectedSolution == null
          ? null
          : 'https://raw.githubusercontent.com/$owner/$repo/$branch/${base}_solution.pdf';
      if (selectedSolution != null) {
        stage = 'Uploading solution PDF';
        await _github.putBytes(
          '${base}_solution.pdf',
          selectedSolution.bytes,
          'Add $id solution',
        );
      }
      stage = 'Reading the latest catalog';
      final latest = await _github.fetchCatalog();
      final moduleJson = _findModule(latest.json, module.id);
      (moduleJson['exams'] as List).add(
        ExamItem(
          id: id,
          title: title.text.trim(),
          academicYear: academicYear.text.trim(),
          category: category,
          pdfUrl:
              'https://raw.githubusercontent.com/$owner/$repo/$branch/$base.pdf',
          sizeKb: (selectedExam.size / 1024).ceil(),
          solutionUrl: solutionUrl,
          solutionSizeKb: selectedSolution == null
              ? null
              : (selectedSolution.size / 1024).ceil(),
        ).toJson(),
      );
      stage = 'Saving the catalog update';
      await _github.saveCatalog(latest.json, latest.sha, 'Add $id to catalog');
      stage = 'Refreshing the Admin list';
      await _load();
    } catch (error) {
      final detail = switch (error) {
        DioException(:final response) when response != null =>
          'HTTP ${response.statusCode}${_githubMessage(response.data)}',
        DioException(:final type) => 'Network error ($type)',
        StateError(:final message) => message,
        _ => error.runtimeType.toString(),
      };
      if (mounted) {
        setState(() => _error = '$stage failed: $detail');
        _message('$stage failed: $detail');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
      title.dispose();
      academicYear.dispose();
    }
  }

  String _githubMessage(Object? data) {
    if (data is Map && data['message'] is String) {
      return ': ${data['message']}';
    }
    return '';
  }

  Map<String, dynamic> _findModule(Map<String, dynamic> json, String id) {
    for (final f in json['faculties'] as List)
      for (final d in f['departments'] as List)
        for (final y in d['years'] as List)
          for (final s in y['semesters'] as List)
            for (final m in s['modules'] as List) {
              if (m['id'] == id) return m as Map<String, dynamic>;
            }
    throw StateError('Module no longer exists');
  }

  Future<void> _edit(
    ({YearLevel year, Semester semester, Module module, ExamItem item}) row,
  ) async {
    final item = row.item;
    final title = TextEditingController(text: item.title);
    final year = TextEditingController(text: item.academicYear);
    String category = item.category;
    PickedPdf? solution;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: const Text('Edit material'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: title,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              TextField(
                controller: year,
                decoration: const InputDecoration(labelText: 'Academic year'),
              ),
              DropdownButtonFormField<String>(
                initialValue: category,
                items: [
                  for (final c in const ['Cours', 'TD', 'TP'])
                    DropdownMenuItem(value: c, child: Text(c)),
                ],
                onChanged: (v) => refresh(() => category = v!),
              ),
              TextButton.icon(
                onPressed: () async {
                  final file = await _pickPdf();
                  if (file != null) refresh(() => solution = file);
                },
                icon: const Icon(Icons.upload_file),
                label: Text(
                  solution?.name ??
                      (item.solutionUrl == null
                          ? 'Add solution PDF'
                          : 'Replace solution PDF'),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      final selectedSolution = solution;
      setState(() => _busy = true);
      var stage = 'Reading the latest catalog';
      try {
        final latest = await _github.fetchCatalog();
        final jsonItem = _findExam(latest.json, item.id);
        if (selectedSolution != null) {
          final base =
              'FST/MI/${row.year.id}/${row.semester.id}/${row.module.id}/${item.id}';
          final owner = await _github.owner;
          final repo = await _github.repo;
          final branch = await _github.branch;
          stage = 'Uploading solution PDF';
          await _github.putBytes(
            '${base}_solution.pdf',
            selectedSolution.bytes,
            'Update ${item.id} solution',
          );
          jsonItem['solutionUrl'] =
              'https://raw.githubusercontent.com/$owner/$repo/$branch/${base}_solution.pdf';
          jsonItem['solutionSizeKb'] = (selectedSolution.size / 1024).ceil();
        }
        jsonItem['title'] = title.text.trim();
        jsonItem['academicYear'] = year.text.trim();
        jsonItem['category'] = category;
        stage = 'Saving the catalog update';
        await _github.saveCatalog(latest.json, latest.sha, 'Update ${item.id}');
        await _load();
        _message(
          selectedSolution == null
              ? 'Saved changes to ${title.text.trim()}.'
              : 'Solution added to ${title.text.trim()}.',
        );
      } catch (error) {
        final detail = switch (error) {
          DioException(:final response) when response != null =>
            'HTTP ${response.statusCode}${_githubMessage(response.data)}',
          DioException(:final type) => 'Network error ($type)',
          StateError(:final message) => message,
          _ => error.runtimeType.toString(),
        };
        _message('$stage failed: $detail');
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    }
    title.dispose();
    year.dispose();
  }

  Map<String, dynamic> _findExam(Map<String, dynamic> json, String id) {
    for (final f in json['faculties'] as List)
      for (final d in f['departments'] as List)
        for (final y in d['years'] as List)
          for (final s in y['semesters'] as List)
            for (final m in s['modules'] as List)
              for (final e in m['exams'] as List) {
                if (e['id'] == id) return e as Map<String, dynamic>;
              }
    throw StateError('Item no longer exists');
  }

  Future<void> _delete(
    ({YearLevel year, Semester semester, Module module, ExamItem item}) row,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete material?'),
        content: const Text(
          'This removes its catalog entry and GitHub PDF files.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      final latest = await _github.fetchCatalog();
      final base =
          'FST/MI/${row.year.id}/${row.semester.id}/${row.module.id}/${row.item.id}';
      await _github.deletePath('$base.pdf', 'Delete ${row.item.id} exam');
      if (row.item.solutionUrl != null)
        await _github.deletePath(
          '${base}_solution.pdf',
          'Delete ${row.item.id} solution',
        );
      (_findModule(latest.json, row.module.id)['exams'] as List).removeWhere(
        (e) => e['id'] == row.item.id,
      );
      await _github.saveCatalog(
        latest.json,
        latest.sha,
        'Remove ${row.item.id}',
      );
      await _load();
    } catch (_) {
      _message('Delete failed. Check GitHub access and retry.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _message(String text) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF07090E),
    appBar: AppBar(
      title: const Text('Admin'),
      actions: [
        IconButton(
          onPressed: _settings,
          icon: const Icon(Icons.settings_outlined),
        ),
      ],
    ),
    body: _busy
        ? const Center(child: CircularProgressIndicator())
        : _error != null
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_error!, textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            ),
          )
        : ListView(
            padding: const EdgeInsets.all(18),
            children: [
              FilledButton.icon(
                onPressed: _create,
                icon: const Icon(Icons.add),
                label: const Text('Upload material'),
              ),
              const SizedBox(height: 16),
              for (final row in _items)
                Card(
                  color: Colors.white.withValues(alpha: .06),
                  child: ListTile(
                    title: Text(row.item.title),
                    subtitle: Text(
                      '${row.year.name} • ${row.semester.name} • ${row.module.name} • ${row.item.category}',
                    ),
                    trailing: Wrap(
                      children: [
                        IconButton(
                          onPressed: () => _edit(row),
                          icon: const Icon(Icons.edit_outlined),
                        ),
                        IconButton(
                          onPressed: () => _delete(row),
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
  );
}
