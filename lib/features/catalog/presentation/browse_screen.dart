import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../data/catalog_service.dart';
import '../models/catalog.dart';
import 'admin_screen.dart';
import 'pdf_viewer_screen.dart';

class BrowseScreen extends StatefulWidget {
  const BrowseScreen({super.key});
  @override
  State<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends State<BrowseScreen> {
  final _service = CatalogService();
  late Future<Catalog> _catalog;
  int _titleTaps = 0;
  @override
  void initState() {
    super.initState();
    _catalog = _service.loadCatalog();
  }

  Future<void> _adminTap() async {
    _titleTaps++;
    if (_titleTaps >= 5) {
      _titleTaps = 0;
      await Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const AdminScreen()));
      if (mounted) setState(() => _catalog = _service.loadCatalog());
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Catalog>(
    future: _catalog,
    builder: (context, snapshot) => AppPage(
      title: 'ExaHub',
      subtitle: 'University exam archive',
      onTitleTap: _adminTap,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 16, bottom: 8),
            child: Image.asset(
              'assets/logo/master/rounded.png',
              width: 64,
              height: 64,
            ),
          ),
          Expanded(
            child: switch (snapshot.connectionState) {
              ConnectionState.waiting => const Center(
                child: CircularProgressIndicator(),
              ),
              _ when snapshot.hasError => const EmptyNotice(
                'Could not load the catalog.',
              ),
              _ => _CatalogEntry(catalog: snapshot.requireData),
            },
          ),
        ],
      ),
    ),
  );
}

class _CatalogEntry extends StatelessWidget {
  const _CatalogEntry({required this.catalog});
  final Catalog catalog;
  @override
  Widget build(BuildContext context) {
    if (catalog.faculties.length == 1 &&
        catalog.faculties.single.departments.length == 1) {
      return _YearsPage(
        department: catalog.faculties.single.departments.single,
      );
    }
    return SelectionPage(
      title: 'Faculties',
      items: catalog.faculties
          .map(
            (e) => (
              _displayName(e.id, e.name),
              e.departments.length,
              () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => _DepartmentsPage(faculty: e),
                ),
              ),
            ),
          )
          .toList(),
    );
  }
}

class _DepartmentsPage extends StatelessWidget {
  const _DepartmentsPage({required this.faculty});
  final Faculty faculty;
  @override
  Widget build(BuildContext context) => SelectionPage(
    title: _displayName(faculty.id, faculty.name),
    items: faculty.departments
        .map(
          (e) => (
            _displayName(e.id, e.name),
            e.years.length,
            () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => _YearsPage(department: e),
              ),
            ),
          ),
        )
        .toList(),
  );
}

class _YearsPage extends StatelessWidget {
  const _YearsPage({required this.department});
  final Department department;
  @override
  Widget build(BuildContext context) => SelectionPage(
    title: _displayName(department.id, department.name),
    items: department.years
        .map(
          (e) => (
            e.name,
            e.semesters.length,
            () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => _SemestersPage(year: e)),
            ),
          ),
        )
        .toList(),
  );
}

class _SemestersPage extends StatelessWidget {
  const _SemestersPage({required this.year});
  final YearLevel year;
  @override
  Widget build(BuildContext context) => AppPage(
    title: year.name,
    subtitle: 'Semesters and modules',
    child: ListView(
      padding: const EdgeInsets.fromLTRB(18, 100, 18, 24),
      children: [
        if (year.semesters.isEmpty)
          const EmptyNotice('No semesters available.'),
        for (final semester in year.semesters) ...[
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 8),
            child: Text(
              semester.name,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          for (final module in semester.modules)
            GlassCard(
              title: module.name,
              subtitle: '${module.exams.length} items',
              icon: Icons.menu_book_outlined,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => _ModulePage(module: module),
                ),
              ),
            ),
        ],
      ],
    ),
  );
}

class _ModulePage extends StatefulWidget {
  const _ModulePage({required this.module});
  final Module module;
  @override
  State<_ModulePage> createState() => _ModulePageState();
}

class _ModulePageState extends State<_ModulePage> {
  final _downloads = PdfDownloadService();
  String _category = 'Cours';
  String? _downloading;
  double? _progress;
  Future<void> _open(ExamItem item) async {
    if (_downloading != null) return;
    setState(() {
      _downloading = item.id;
      _progress = 0;
    });
    try {
      final file = await _downloads.fileFor(item.id);
      final local = await file.exists()
          ? file
          : await _downloads.download(
              item,
              onProgress: (r, t) {
                if (mounted) setState(() => _progress = t > 0 ? r / t : null);
              },
            );
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => PdfViewerScreen(item: item, initialFile: local),
        ),
      );
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Download failed. Check your connection.'),
          ),
        );
    } finally {
      if (mounted)
        setState(() {
          _downloading = null;
          _progress = null;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.module.exams
        .where((e) => e.category == _category)
        .toList();
    return AppPage(
      title: widget.module.name,
      subtitle: 'Cours, TD and TP',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 100, 18, 24),
        children: [
          Wrap(
            spacing: 8,
            children: [
              for (final category in const ['Cours', 'TD', 'TP'])
                ChoiceChip(
                  label: Text(category),
                  selected: _category == category,
                  onSelected: (_) => setState(() => _category = category),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (items.isEmpty) const EmptyNotice('No items in this category.'),
          for (final item in items)
            GlassCard(
              title: item.title,
              subtitle:
                  '${item.academicYear}  •  ${item.sizeKb} KB${item.solutionUrl == null ? '' : '  •  Solution available'}',
              icon: Icons.picture_as_pdf_outlined,
              trailing: _downloading == item.id
                  ? Text(
                      _progress == null
                          ? '…'
                          : '${(_progress! * 100).round()}%',
                    )
                  : const Icon(Icons.download_outlined),
              onTap: () => _open(item),
            ),
        ],
      ),
    );
  }
}

typedef Selection = (String, int, VoidCallback);

String _displayName(String id, String name) => switch (id) {
  'fst' => 'Faculty of Science and Technology — FST',
  'mi' => 'Mathematics and Computer Science — MI',
  _ => name,
};

class SelectionPage extends StatelessWidget {
  const SelectionPage({super.key, required this.title, required this.items});
  final String title;
  final List<Selection> items;
  @override
  Widget build(BuildContext context) => AppPage(
    title: title,
    subtitle: 'Choose an option',
    child: ListView(
      padding: const EdgeInsets.fromLTRB(18, 100, 18, 24),
      children: [
        for (final item in items)
          GlassCard(
            title: item.$1,
            subtitle: '${item.$2} available',
            icon: Icons.school_outlined,
            onTap: item.$3,
          ),
      ],
    ),
  );
}

class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
    this.onTitleTap,
  });
  final String title, subtitle;
  final Widget child;
  final VoidCallback? onTitleTap;
  @override
  Widget build(BuildContext context) => Scaffold(
    extendBodyBehindAppBar: true,
    appBar: AppBar(
      titleSpacing: 0,
      title: GestureDetector(
        onTap: onTitleTap,
        child: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
    body: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0D1117), ink, Color(0xFF090D13)],
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(padding: const EdgeInsets.only(top: 94), child: child),
      ),
    ),
  );
}

class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
    this.trailing,
  });
  final String title, subtitle;
  final IconData icon;
  final VoidCallback onTap;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .06),
      border: Border.all(color: Colors.white.withValues(alpha: .14)),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              Icon(icon, color: accent),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: Colors.white60,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              trailing ??
                  const Icon(Icons.chevron_right, color: Colors.white54),
            ],
          ),
        ),
      ),
    ),
  );
}

class EmptyNotice extends StatelessWidget {
  const EmptyNotice(this.message, {super.key});
  final String message;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white60),
      ),
    ),
  );
}
