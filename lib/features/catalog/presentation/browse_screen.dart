import 'dart:async';
import 'dart:io';

import 'package:url_launcher/url_launcher.dart';

import 'package:material_ui/material_ui.dart';

import '../../../app/catalog_tiles.dart';
import '../../../app/liquid_glass.dart';
import '../../../app/theme.dart';
import '../data/catalog_service.dart';
import '../models/catalog.dart';
import 'admin_screen.dart';
import 'pdf_viewer_screen.dart';

class BrowseScreen extends StatefulWidget {
  const BrowseScreen({super.key, this.catalogService});

  final CatalogService? catalogService;

  @override
  State<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends State<BrowseScreen>
    with WidgetsBindingObserver {
  late final CatalogService _service =
      widget.catalogService ?? CatalogService();
  late Future<Catalog> _catalog;
  int _titleTaps = 0;
  bool _wasBackgrounded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _catalog = _service.loadCatalog();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _wasBackgrounded = true;
    } else if (state == AppLifecycleState.resumed && _wasBackgrounded) {
      _wasBackgrounded = false;
      if (ModalRoute.of(context)?.isCurrent ?? true) {
        unawaited(_refreshCatalog());
      }
    }
  }

  Future<void> _refreshCatalog() async {
    final next = _service.loadCatalog();
    setState(() {
      _catalog = next;
    });
    try {
      await next;
    } on Object {
      // FutureBuilder renders the error state and its retry action.
    }
  }

  void _retry() {
    unawaited(_refreshCatalog());
  }

  Future<void> _openAdmin() async {
    _titleTaps++;
    if (_titleTaps >= 5) {
      _titleTaps = 0;
      await Navigator.of(context)
          .push(buildGlassRoute<void>(builder: (_) => const AdminScreen()));
      if (mounted) _retry();
    }
  }

  void _cycleAppearance() {
    final next = switch (appThemeMode.value) {
      ThemeMode.system => ThemeMode.dark,
      ThemeMode.dark => ThemeMode.light,
      ThemeMode.light => ThemeMode.system,
    };
    unawaited(saveThemeMode(next));
  }

  Future<void> _showAbout() => showLiquidGlassBottomSheet<void>(
    context: context,
    builder: (sheetContext) => LiquidGlassBottomSheet(
      title: 'About ExaHub',
      message: 'ExaHub helps students browse and download academic materials.\n\nDeveloped by Abderrahmane Saoudi.',
      actions: [
        LiquidGlassButton(
          label: 'GitHub',
          style: LiquidGlassButtonStyle.secondary,
          onPressed: () {
            launchUrl(
              Uri.https('github.com', '/AbderrahmaneSAOUDI'),
              mode: LaunchMode.externalApplication,
            );
          },
        ),
        LiquidGlassButton(
          label: 'Website',
          style: LiquidGlassButtonStyle.secondary,
          onPressed: () {
            launchUrl(
              Uri.https('saoudi.online'),
              mode: LaunchMode.externalApplication,
            );
          },
        ),
        LiquidGlassButton(
          label: 'Close',
          style: LiquidGlassButtonStyle.primary,
          onPressed: () => Navigator.of(sheetContext).pop(),
        ),
      ],
    ),
  );

  Widget _appearanceButton() => ValueListenableBuilder<ThemeMode>(
    valueListenable: appThemeMode,
    builder: (context, mode, _) => LiquidGlassIconButton(
      icon: switch (mode) {
        ThemeMode.system => Icons.brightness_auto_rounded,
        ThemeMode.dark => Icons.dark_mode_rounded,
        ThemeMode.light => Icons.light_mode_rounded,
      },
      tooltip: switch (mode) {
        ThemeMode.system => 'Appearance: auto',
        ThemeMode.dark => 'Appearance: dark',
        ThemeMode.light => 'Appearance: light',
      },
      onPressed: _cycleAppearance,
    ),
  );

  @override
  Widget build(BuildContext context) => FutureBuilder<Catalog>(
    future: _catalog,
    builder: (context, snapshot) {
      final isError = snapshot.hasError;
      final isLoading = snapshot.connectionState == ConnectionState.waiting;
      return LiquidGlassScaffold(
        ambientVariant: isError ? AmbientVariant.error : AmbientVariant.years,
        appBar: LiquidGlassAppBar(
          title: 'ExaHub',
          automaticallyImplyLeading: false,
          onTitleTap: _openAdmin,
          actions: [
            IconButton(
              tooltip: 'Refresh catalog',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _retry,
            ),
            LiquidGlassIconButton(
              icon: Icons.info_outline_rounded,
              tooltip: 'About ExaHub',
              onPressed: _showAbout,
            ),
            _appearanceButton(),
          ],
        ),
        body: ExaMotionSwitcher(
          duration: ExaDurations.route,
          child: isLoading
              ? const GlassSkeleton(key: ValueKey('loading'), itemCount: 3)
              : isError
              ? ErrorState(
                  key: const ValueKey('error'),
                  title: "Couldn't load the catalog.",
                  message: 'Check your connection.',
                  primaryLabel: 'Try again',
                  onPrimary: _retry,
                )
              : RefreshIndicator(
                  onRefresh: _refreshCatalog,
                  child: _FacultiesView(
                    key: const ValueKey('catalog'),
                    catalog: snapshot.requireData,
                  ),
                ),
        ),
      );
    },
  );
}

class _FacultiesView extends StatelessWidget {
  const _FacultiesView({super.key, required this.catalog});
  final Catalog catalog;

  @override
  Widget build(BuildContext context) {
    final faculties = catalog.faculties;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        ExaSpacing.screenHorizontal,
        14,
        ExaSpacing.screenHorizontal,
        24,
      ),
      children: [
        if (faculties.isEmpty)
          const EmptyState(message: 'No faculties available.')
        else
          for (var i = 0; i < faculties.length; i += 2) ...[
            GlassEntrance(
              index: i,
              child: Row(
                children: [
                  for (final j in [i, i + 1])
                    if (j < faculties.length)
                      Expanded(
                        child: Padding(
                          padding: EdgeInsetsDirectional.only(
                            end: j == i ? 6 : 0,
                            start: j == i + 1 ? 6 : 0,
                          ),
                          child: AcademicYearTile(
                            code: _facultyCode(faculties[j].id),
                            title: _facultyDisplayName(
                              faculties[j].id,
                              faculties[j].name,
                            ),
                            subtitle: _countLabel(
                              faculties[j].departments.length,
                              'department',
                              'departments',
                            ),
                            tileTopColor: const Color(0xFF1A3A8C),
                            tileBottomColor: const Color(0xFF010B33),
                            onTap: () => Navigator.of(context).push(
                              buildGlassRoute<void>(
                                builder: (_) =>
                                    DepartmentsPage(faculty: faculties[j]),
                              ),
                            ),
                          ),
                        ),
                      ),
                ],
              ),
            ),
            if (i != faculties.length - 1)
              const SizedBox(height: ExaSpacing.cardGap),
          ],
      ],
    );
  }
}

class DepartmentsPage extends StatelessWidget {
  const DepartmentsPage({super.key, required this.faculty});
  final Faculty faculty;

  @override
  Widget build(BuildContext context) {
    final departments = faculty.departments;
    return LiquidGlassScaffold(
      ambientVariant: AmbientVariant.catalog,
      appBar: LiquidGlassAppBar(
        title: _facultyDisplayName(faculty.id, faculty.name),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          ExaSpacing.screenHorizontal,
          14,
          ExaSpacing.screenHorizontal,
          24,
        ),
        children: [
          if (departments.isEmpty)
            const EmptyState(message: 'No departments available.')
          else
            for (var i = 0; i < departments.length; i += 2) ...[
              GlassEntrance(
                index: i,
                child: Row(
                  children: [
                    for (final j in [i, i + 1])
                      if (j < departments.length)
                        Expanded(
                          child: Padding(
                            padding: EdgeInsetsDirectional.only(
                              end: j == i ? 6 : 0,
                              start: j == i + 1 ? 6 : 0,
                            ),
                            child: AcademicYearTile(
                              code: _departmentCode(departments[j].id),
                              title: _departmentDisplayName(
                                departments[j].id,
                                departments[j].name,
                              ),
                              subtitle: _countLabel(
                                departments[j].years.length,
                                'year',
                                'years',
                              ),
                              tileTopColor: j.isEven
                                  ? const Color(0xFF536EA3)
                                  : const Color(0xFF1A3A8C),
                              tileBottomColor: j.isEven
                                  ? const Color(0xFF283D6D)
                                  : const Color(0xFF010B33),
                              onTap: () => Navigator.of(context).push(
                                buildGlassRoute<void>(
                                  builder: (_) =>
                                      YearsPage(department: departments[j]),
                                ),
                              ),
                            ),
                          ),
                        ),
                  ],
                ),
              ),
              if (i + 2 < departments.length)
                const SizedBox(height: ExaSpacing.cardGap),
            ],
        ],
      ),
    );
  }
}

class YearsPage extends StatelessWidget {
  const YearsPage({super.key, required this.department});
  final Department department;

  @override
  Widget build(BuildContext context) {
    final years = department.years;
    return LiquidGlassScaffold(
      ambientVariant: AmbientVariant.years,
      appBar: LiquidGlassAppBar(
        title: _departmentDisplayName(department.id, department.name),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          ExaSpacing.screenHorizontal,
          14,
          ExaSpacing.screenHorizontal,
          24,
        ),
        children: [
          if (years.isEmpty)
            const EmptyState(message: 'No academic years available.')
          else
            for (var i = 0; i < years.length; i++) ...[
              GlassEntrance(
                index: i,
                child: AcademicYearTile.forYear(
                  id: years[i].id,
                  name: years[i].name,
                  subtitle: _yearSubtitle(years[i]),
                  onTap: () => Navigator.of(context).push(
                    buildGlassRoute<void>(
                      builder: (_) => SemestersPage(year: years[i]),
                    ),
                  ),
                ),
              ),
              if (i != years.length - 1)
                const SizedBox(height: ExaSpacing.cardGap),
            ],
        ],
      ),
    );
  }
}

class SemestersPage extends StatelessWidget {
  const SemestersPage({super.key, required this.year});
  final YearLevel year;

  @override
  Widget build(BuildContext context) => LiquidGlassScaffold(
    ambientVariant: AmbientVariant.catalog,
    appBar: LiquidGlassAppBar(title: year.name),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(
        ExaSpacing.screenHorizontal,
        14,
        ExaSpacing.screenHorizontal,
        24,
      ),
      children: [
        if (year.semesters.isEmpty)
          const EmptyState(message: 'No semesters available.')
        else
          for (var s = 0; s < year.semesters.length; s++) ...[
            if (s > 0) const SizedBox(height: ExaSpacing.sectionGap + 4),
            _SectionLabel(_semesterDisplayName(year.semesters[s].name)),
            if (year.semesters[s].modules.isEmpty)
              const EmptyState(message: 'No modules in this semester.')
            else
              for (var m = 0; m < year.semesters[s].modules.length; m++) ...[
                Builder(
                  builder: (context) {
                    final module = year.semesters[s].modules[m];
                    return GlassEntrance(
                      index: m,
                      child: AcademicModuleTile(
                        code: AcademicModuleTile.monogramFor(module.name),
                        title: module.name,
                        subtitle: _moduleSubtitle(module),
                        alternateTone: s.isOdd,
                        onTap: () => Navigator.of(context).push(
                          buildGlassRoute<void>(
                            builder: (_) => ModulePage(module: module),
                          ),
                        ),
                      ),
                    );
                  },
                ),
                if (m != year.semesters[s].modules.length - 1)
                  const SizedBox(height: ExaSpacing.cardGap),
              ],
          ],
      ],
    ),
  );
}

class ModulePage extends StatefulWidget {
  const ModulePage({
    super.key,
    required this.module,
    this.downloadService,
    this.catalogService,
  });

  final Module module;
  final PdfDownloadService? downloadService;
  final CatalogService? catalogService;

  @override
  State<ModulePage> createState() => _ModulePageState();
}

class _ModulePageState extends State<ModulePage> with WidgetsBindingObserver {
  late final PdfDownloadService _downloads =
      widget.downloadService ?? PdfDownloadService.shared;
  late final CatalogService _catalogService =
      widget.catalogService ?? CatalogService(downloads: _downloads);
  late Module _module = widget.module;
  String _category = 'Cours';
  String? _downloadingId;
  double? _progress;
  Set<String> _cachedIds = const {};
  bool _wasBackgrounded = false;

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshCachedState();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _wasBackgrounded = true;
    } else if (state == AppLifecycleState.resumed && _wasBackgrounded) {
      _wasBackgrounded = false;
      unawaited(_refreshModule());
    }
  }

  Future<void> _refreshModule() async {
    try {
      final catalog = await _catalogService.loadCatalog();
      final module = _findModule(catalog, _module.id);
      if (!mounted || module == null) return;
      setState(() => _module = module);
      await _refreshCachedState();
    } on Object {
      // Keep the visible catalog when refresh is unavailable.
    }
  }

  Module? _findModule(Catalog catalog, String id) {
    for (final faculty in catalog.faculties) {
      for (final department in faculty.departments) {
        for (final year in department.years) {
          for (final semester in year.semesters) {
            for (final module in semester.modules) {
              if (module.id == id) return module;
            }
          }
        }
      }
    }
    return null;
  }

  Future<void> _refreshCachedState() async {
    final cached = <String>{};
    for (final item in _module.exams) {
      try {
        if (await _downloads.isDownloaded(item)) cached.add(item.id);
      } on Object {
        // Ignore invalid local cache checks for malformed IDs.
      }
    }
    if (mounted) setState(() => _cachedIds = cached);
  }

  Future<void> _open(ExamItem item) async {
    if (_downloadingId != null) return;
    setState(() {
      _downloadingId = item.id;
      _progress = 0;
    });
    try {
      final local = await _downloads.download(
        item,
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _progress = total > 0 ? received / total : null;
          });
        },
      );
      if (!mounted) return;
      setState(() {
        _cachedIds = {..._cachedIds, item.id};
      });
      await Navigator.of(context).push(
        buildGlassRoute<void>(
          builder: (_) => PdfViewerScreen(item: item, initialFile: local),
        ),
      );
      if (mounted) await _refreshCachedState();
    } catch (error) {
      if (mounted) {
        final message = switch (error) {
          PdfNotFoundException() =>
            'This file is no longer published. Refresh the catalog.',
          CatalogChangedException() =>
            'The catalog changed. Refresh the document list and try again.',
          _ => 'Download failed. Check your connection.',
        };
        showLiquidGlassSnackBar(context, message, isError: true);
      }
    } finally {
      if (mounted) {
        setState(() {
          _downloadingId = null;
          _progress = null;
        });
      }
    }
  }

  Future<void> _removeSaved(ExamItem item) async {
    final confirmed = await showLiquidGlassBottomSheet<bool>(
      context: context,
      builder: (sheetContext) => LiquidGlassBottomSheet(
        title: 'Remove saved files?',
        message: 'Delete the offline exam and solution PDFs from this device?',
        destructiveTint: true,
        actions: [
          LiquidGlassButton(
            label: 'Remove saved files',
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
    final exam = await _downloads.fileFor(item);
    final solution = await _downloads.solutionFileFor(item);
    for (final file in [
      exam,
      solution,
      File('${exam.path}.metadata.json'),
      File('${solution.path}.metadata.json'),
      File('${exam.path}.url'),
      File('${solution.path}.url'),
    ]) {
      if (await file.exists()) await file.delete();
    }
    await _refreshCachedState();
  }

  @override
  Widget build(BuildContext context) {
    final availableCategories = _module.exams.map((e) => e.category).toSet();
    final categories = const ['Cours', 'TD', 'TP'];
    final tabs = availableCategories.isEmpty
        ? categories
        : [
            ...categories,
            ...availableCategories.where((c) => !categories.contains(c)),
          ];
    final selectedCategory = tabs.contains(_category) ? _category : tabs.first;
    final items = _module.exams
        .where((e) => e.category == selectedCategory)
        .toList(growable: false);

    final ambient = selectedCategory == 'TP' && items.isNotEmpty
        ? AmbientVariant.years
        : AmbientVariant.catalog;

    return LiquidGlassScaffold(
      ambientVariant: ambient,
      appBar: LiquidGlassAppBar(title: _module.name, actions: []),
      body: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          ExaSpacing.screenHorizontal,
          12,
          ExaSpacing.screenHorizontal,
          24,
        ),
        children: [
          Row(
            children: [
              Expanded(
                child: LiquidGlassSegmentedControl<String>(
                  values: tabs,
                  selected: selectedCategory,
                  label: (value) => value,
                  onChanged: (value) => setState(() => _category = value),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (items.isEmpty)
            EmptyState(message: 'No materials in this category.')
          else ...[
            for (var i = 0; i < items.length; i++) ...[
              Builder(
                builder: (context) {
                  final item = items[i];
                  final isDownloading = _downloadingId == item.id;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      GlassEntrance(
                        index: i,
                        child: DocumentTile(
                          title: item.title,
                          subtitle:
                              '${_formatAcademicYear(item.academicYear)} · ${item.sizeKb} KB',
                          hasSolution: item.solutionUrl != null,
                          isCached: _cachedIds.contains(item.id),
                          progress: isDownloading ? _progress : null,
                          onRemoveSaved:
                              _cachedIds.contains(item.id) && !isDownloading
                              ? () => _removeSaved(item)
                              : null,
                          onTap: () => _open(item),
                        ),
                      ),
                    ],
                  );
                },
              ),
              if (i != items.length - 1)
                const SizedBox(height: ExaSpacing.cardGap),
            ],
          ],
        ],
      ),
    );
  }
}

/// Appearance settings screen matching reference 19.
class AppearanceScreen extends StatelessWidget {
  const AppearanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final primaryInk = dark
        ? ExaColors.darkTextPrimary
        : ExaColors.lightTextPrimary;

    final options = [
      (
        mode: ThemeMode.system,
        label: 'System default',
        icon: Icons.brightness_auto_rounded,
        top: const Color(0xFF3E5587),
        bottom: const Color(0xFF1A2A52),
      ),
      (
        mode: ThemeMode.light,
        label: 'Light',
        icon: Icons.light_mode_rounded,
        top: const Color(0xFF536EA3),
        bottom: const Color(0xFF283D6D),
      ),
      (
        mode: ThemeMode.dark,
        label: 'Dark',
        icon: Icons.dark_mode_rounded,
        top: const Color(0xFF1A3A8C),
        bottom: const Color(0xFF010B33),
      ),
    ];

    return LiquidGlassScaffold(
      ambientVariant: AmbientVariant.years,
      appBar: const LiquidGlassAppBar(title: 'Appearance'),
      body: ValueListenableBuilder<ThemeMode>(
        valueListenable: appThemeMode,
        builder: (context, activeMode, _) => ListView(
          padding: const EdgeInsets.fromLTRB(
            ExaSpacing.screenHorizontal,
            14,
            ExaSpacing.screenHorizontal,
            24,
          ),
          children: [
            _SectionLabel('Theme'),
            for (var i = 0; i < options.length; i++) ...[
              LiquidGlassCard(
                minHeight: 72,
                padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 16, 12),
                semanticsLabel: options[i].label,
                onTap: () => saveThemeMode(options[i].mode),
                child: Row(
                  children: [
                    LiquidGlassIconTile(
                      icon: options[i].icon,
                      topColor: options[i].top,
                      bottomColor: options[i].bottom,
                      size: 46,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        options[i].label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ExaTypography.cardTitle(primaryInk),
                      ),
                    ),
                    const SizedBox(width: 10),
                    LiquidGlassRadio(selected: activeMode == options[i].mode),
                  ],
                ),
              ),
              if (i != options.length - 1)
                const SizedBox(height: ExaSpacing.cardGap),
            ],
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 2, bottom: 10),
      child: Text(
        text,
        style: ExaTypography.sectionLabel(
          dark ? ExaColors.darkSectionLabel : ExaColors.lightSectionLabel,
        ),
      ),
    );
  }
}

String _facultyCode(String id) => _hierarchyCode(id);

String _facultyDisplayName(String id, String fallback) => fallback;

String _departmentCode(String id) => _hierarchyCode(id);

String _departmentDisplayName(String id, String fallback) => fallback;

String _hierarchyCode(String id) {
  final normalized = id.trim().toUpperCase();
  return normalized.substring(0, normalized.length.clamp(1, 3));
}

String _semesterDisplayName(String name) {
  final normalized = name.trim().toUpperCase();
  return switch (normalized) {
    'S1' => 'Semester 1',
    'S2' => 'Semester 2',
    'S3' => 'Semester 3',
    'S4' => 'Semester 4',
    'S5' => 'Semester 5',
    'S6' => 'Semester 6',
    _ => name,
  };
}

String _yearSubtitle(YearLevel year) {
  if (year.semesters.isEmpty) return 'No semesters';
  return year.semesters.map((s) => s.name).join(' · ');
}

String _moduleSubtitle(Module module) {
  final count = _countLabel(module.exams.length, 'material', 'materials');
  if (module.exams.isEmpty) return count;
  final categories = module.exams.map((e) => e.category).toSet().join(', ');
  return '$count · $categories';
}

String _formatAcademicYear(String year) => year.replaceAll('-', '–');

String _countLabel(int count, String singular, String plural) =>
    '$count ${count == 1 ? singular : plural}';
