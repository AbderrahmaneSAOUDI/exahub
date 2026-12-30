import 'dart:async';
import 'dart:io';

import 'package:url_launcher/url_launcher.dart';

import 'package:material_ui/material_ui.dart';

import '../../../app/catalog_tiles.dart';
import '../../../app/liquid_glass.dart';
import '../../../app/theme.dart';
import '../../admin/data/admin_auth_links.dart';
import '../../updates/data/app_update_controller.dart';
import '../../updates/presentation/update_header_button.dart';
import '../data/catalog_service.dart';
import '../models/catalog.dart';
import 'admin_screen.dart';
import 'pdf_viewer_screen.dart';

class BrowseScreen extends StatefulWidget {
  const BrowseScreen({
    super.key,
    this.catalogService,
    this.authLinkCoordinator,
    this.updateController,
  });

  final CatalogService? catalogService;
  final AdminAuthLinkCoordinator? authLinkCoordinator;
  final AppUpdateController? updateController;

  @override
  State<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends State<BrowseScreen> {
  late final CatalogService _service =
      widget.catalogService ?? CatalogService();
  late final AppUpdateController _updateController =
      widget.updateController ?? AppUpdateController();
  late final bool _ownsUpdateController = widget.updateController == null;
  late Future<Catalog> _catalog;
  int _titleTaps = 0;
  int _refreshTurns = 0;

  @override
  void initState() {
    super.initState();
    _catalog = _service.loadCachedCatalog();
    if (_ownsUpdateController) {
      unawaited(_updateController.initialize());
    }
  }

  @override
  void dispose() {
    if (_ownsUpdateController) _updateController.dispose();
    super.dispose();
  }

  Future<Catalog> _loadWithMinSkeleton() async {
    final fetch = _service.loadCatalog();
    final minDelay = Future<void>.delayed(const Duration(milliseconds: 450));
    Catalog? result;
    Object? error;
    StackTrace? stackTrace;
    try {
      result = await fetch;
    } catch (e, st) {
      error = e;
      stackTrace = st;
    }
    await minDelay;
    if (error != null) Error.throwWithStackTrace(error, stackTrace!);
    return result!;
  }

  Future<void> _refreshCatalog() async {
    final next = _loadWithMinSkeleton();
    setState(() {
      _refreshTurns++;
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
      await Navigator.of(context).push(
        buildGlassRoute<void>(
          builder: (_) => AdminScreen(
            authLinks: widget.authLinkCoordinator?.callbacks,
            linkCoordinator: widget.authLinkCoordinator,
          ),
        ),
      );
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

  Future<void> _openExternalLink(Uri uri) async {
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && mounted) {
        showLiquidGlassSnackBar(
          context,
          'Could not open the link. Try again.',
          isError: true,
        );
      }
    } on Object {
      if (mounted) {
        showLiquidGlassSnackBar(
          context,
          'Could not open the link. Try again.',
          isError: true,
        );
      }
    }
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
            unawaited(
              _openExternalLink(Uri.https('github.com', '/AbderrahmaneSAOUDI')),
            );
          },
        ),
        LiquidGlassButton(
          label: 'Website',
          style: LiquidGlassButtonStyle.secondary,
          onPressed: () {
            unawaited(_openExternalLink(Uri.https('saoudi.online')));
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
    builder: (context, mode, _) {
      final dark = Theme.of(context).brightness == Brightness.dark;
      final fg = dark ? ExaColors.darkTextPrimary : ExaColors.lightTextPrimary;
      final icon = switch (mode) {
        ThemeMode.system => Icons.brightness_auto_rounded,
        ThemeMode.dark => Icons.dark_mode_rounded,
        ThemeMode.light => Icons.light_mode_rounded,
      };
      final reduceMotion = MediaQuery.disableAnimationsOf(context);
      return LiquidGlassIconButton(
        icon: icon,
        tooltip: switch (mode) {
          ThemeMode.system => 'Appearance: auto',
          ThemeMode.dark => 'Appearance: dark',
          ThemeMode.light => 'Appearance: light',
        },
        iconChild: AnimatedSwitcher(
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 300),
          switchInCurve: Curves.easeOutBack,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) => reduceMotion
              ? child
              : FadeTransition(
                  opacity: animation,
                  child: ScaleTransition(
                    scale: Tween<double>(
                      begin: 0.55,
                      end: 1.0,
                    ).animate(animation),
                    child: RotationTransition(
                      turns: Tween<double>(
                        begin: -0.25,
                        end: 0.0,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                ),
          child: Icon(icon, key: ValueKey(mode), size: 20, color: fg),
        ),
        onPressed: _cycleAppearance,
      );
    },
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
          leading: GestureDetector(
            onTap: _openAdmin,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.asset(
                'assets/logo/android/launcher-144.png',
                width: 34,
                height: 34,
                fit: BoxFit.cover,
                semanticLabel: 'ExaHub app icon',
              ),
            ),
          ),
          onTitleTap: _openAdmin,
          actions: [
            IconButton(
              tooltip: 'Refresh catalog',
              icon: AnimatedRotation(
                turns: _refreshTurns.toDouble(),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 520),
                curve: Curves.easeOutCubic,
                child: const Icon(Icons.refresh_rounded),
              ),
              onPressed: _retry,
            ),
            UpdateHeaderButton(controller: _updateController),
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
              ? const GlassSkeleton(
                  key: ValueKey('loading'),
                  itemCount: 4,
                  isGrid: true,
                )
              : isError
              ? ErrorState(
                  key: const ValueKey('error'),
                  title: "Couldn't load the catalog.",
                  message: 'Check your connection.',
                  primaryLabel: 'Try again',
                  onPrimary: _retry,
                )
              : _FacultiesView(
                  key: const ValueKey('catalog'),
                  catalog: snapshot.requireData,
                ),
        ),
      );
    },
  );
}

class _TwoColumnGrid extends StatelessWidget {
  const _TwoColumnGrid({required this.itemCount, required this.itemBuilder});

  final int itemCount;
  final Widget Function(BuildContext context, int index) itemBuilder;

  @override
  Widget build(BuildContext context) => ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    padding: const EdgeInsets.fromLTRB(
      ExaSpacing.screenHorizontal,
      14,
      ExaSpacing.screenHorizontal,
      24,
    ),
    children: [
      for (var i = 0; i < itemCount; i += 2) ...[
        GlassEntrance(
          index: i,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: itemBuilder(context, i)),
                const SizedBox(width: ExaSpacing.cardGap),
                Expanded(
                  child: i + 1 < itemCount
                      ? itemBuilder(context, i + 1)
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ),
        if (i + 2 < itemCount) const SizedBox(height: ExaSpacing.cardGap),
      ],
    ],
  );
}

class _FacultiesView extends StatelessWidget {
  const _FacultiesView({super.key, required this.catalog});
  final Catalog catalog;

  @override
  Widget build(BuildContext context) {
    final faculties = catalog.faculties;
    if (faculties.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          ExaSpacing.screenHorizontal,
          14,
          ExaSpacing.screenHorizontal,
          24,
        ),
        children: const [EmptyState(message: 'No faculties available.')],
      );
    }
    return _TwoColumnGrid(
      itemCount: faculties.length,
      itemBuilder: (context, index) {
        final faculty = faculties[index];
        return AcademicGridTile(
          code: _facultyCode(faculty.id),
          title: _facultyDisplayName(faculty.id, faculty.name),
          subtitle: _countLabel(
            faculty.departments.length,
            'department',
            'departments',
          ),
          tileTopColor: index.isEven
              ? const Color(0xFF1A3A8C)
              : const Color(0xFF536EA3),
          tileBottomColor: index.isEven
              ? const Color(0xFF010B33)
              : const Color(0xFF283D6D),
          onTap: () => Navigator.of(context).push(
            buildGlassRoute<void>(
              builder: (_) => DepartmentsPage(faculty: faculty),
            ),
          ),
        );
      },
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
      body: departments.isEmpty
          ? ListView(
              padding: const EdgeInsets.fromLTRB(
                ExaSpacing.screenHorizontal,
                14,
                ExaSpacing.screenHorizontal,
                24,
              ),
              children: const [
                EmptyState(message: 'No departments available.'),
              ],
            )
          : _TwoColumnGrid(
              itemCount: departments.length,
              itemBuilder: (context, index) {
                final department = departments[index];
                return AcademicGridTile(
                  code: _departmentCode(department.id),
                  title: _departmentDisplayName(department.id, department.name),
                  subtitle: _countLabel(
                    department.years.length,
                    'year',
                    'years',
                  ),
                  tileTopColor: index.isEven
                      ? const Color(0xFF536EA3)
                      : const Color(0xFF1A3A8C),
                  tileBottomColor: index.isEven
                      ? const Color(0xFF283D6D)
                      : const Color(0xFF010B33),
                  onTap: () => Navigator.of(context).push(
                    buildGlassRoute<void>(
                      builder: (_) => YearsPage(department: department),
                    ),
                  ),
                );
              },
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

class SemestersPage extends StatefulWidget {
  const SemestersPage({super.key, required this.year});
  final YearLevel year;

  @override
  State<SemestersPage> createState() => _SemestersPageState();
}

class _SemestersPageState extends State<SemestersPage> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final semesters = widget.year.semesters;
    final selectedIndex = semesters.isEmpty
        ? 0
        : _selectedIndex.clamp(0, semesters.length - 1);
    final activeSemester = semesters.isEmpty ? null : semesters[selectedIndex];
    final hasMultiple = semesters.length > 1;

    return LiquidGlassScaffold(
      ambientVariant: selectedIndex.isEven
          ? AmbientVariant.catalog
          : AmbientVariant.years,
      appBar: LiquidGlassAppBar(title: widget.year.name),
      body: semesters.isEmpty
          ? ListView(
              padding: const EdgeInsets.fromLTRB(
                ExaSpacing.screenHorizontal,
                14,
                ExaSpacing.screenHorizontal,
                24,
              ),
              children: const [EmptyState(message: 'No semesters available.')],
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                ExaSpacing.screenHorizontal,
                12,
                ExaSpacing.screenHorizontal,
                24,
              ),
              children: [
                if (hasMultiple) ...[
                  LiquidGlassSegmentedControl<int>(
                    values: [for (var i = 0; i < semesters.length; i++) i],
                    selected: selectedIndex,
                    label: (index) =>
                        _semesterDisplayName(semesters[index].name),
                    onChanged: (index) =>
                        setState(() => _selectedIndex = index),
                  ),
                  const SizedBox(height: 16),
                ],
                if (activeSemester != null)
                  ExaMotionSwitcher(
                    duration: ExaDurations.state,
                    child: Column(
                      key: ValueKey('${activeSemester.id}-$selectedIndex'),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!hasMultiple)
                          _SectionLabel(
                            _semesterDisplayName(activeSemester.name),
                          ),
                        if (activeSemester.modules.isEmpty)
                          const EmptyState(
                            message: 'No modules in this semester.',
                          )
                        else
                          for (
                            var m = 0;
                            m < activeSemester.modules.length;
                            m++
                          ) ...[
                            Builder(
                              builder: (context) {
                                final module = activeSemester.modules[m];
                                return GlassEntrance(
                                  index: m,
                                  child: AcademicModuleTile(
                                    code: AcademicModuleTile.monogramFor(
                                      module.name,
                                    ),
                                    title: module.name,
                                    subtitle: _moduleSubtitle(module),
                                    alternateTone: selectedIndex.isOdd,
                                    onTap: () => Navigator.of(context).push(
                                      buildGlassRoute<void>(
                                        builder: (_) =>
                                            ModulePage(module: module),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                            if (m != activeSemester.modules.length - 1)
                              const SizedBox(height: ExaSpacing.cardGap),
                          ],
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}

class ModulePage extends StatefulWidget {
  const ModulePage({super.key, required this.module, this.downloadService});

  final Module module;
  final PdfDownloadService? downloadService;

  @override
  State<ModulePage> createState() => _ModulePageState();
}

class _ModulePageState extends State<ModulePage> {
  static const int _maxConcurrentDownloads = 5;

  late final PdfDownloadService _downloads =
      widget.downloadService ?? PdfDownloadService.shared;
  String _category = 'Cours';
  final Map<String, double?> _downloadProgress = {};
  final Map<String, ({File exam, File? solution})> _cachedFiles = {};
  Set<String> _cachedIds = const {};
  String? _autoOpenId;

  @override
  void initState() {
    super.initState();
    unawaited(_refreshCachedState());
  }

  Future<void> _refreshCachedState() async {
    final checks = await Future.wait(
      widget.module.exams.map((item) async {
        try {
          final exam = await _downloads.getLocalFileIfExists(item);
          if (exam == null) return null;
          File? solution;
          if (item.solutionUrl != null) {
            solution = await _downloads.getLocalSolutionFileIfExists(item);
            if (solution == null) return null;
          }
          return (id: item.id, exam: exam, solution: solution);
        } on Object {
          // Ignore invalid local cache checks for malformed IDs.
          return null;
        }
      }),
    );
    final cached = <String>{};
    final files = <String, ({File exam, File? solution})>{};
    for (final entry in checks) {
      if (entry == null) continue;
      cached.add(entry.id);
      files[entry.id] = (exam: entry.exam, solution: entry.solution);
    }
    if (!mounted) return;
    setState(() {
      _cachedIds = cached;
      _cachedFiles
        ..clear()
        ..addAll(files);
    });
  }

  Future<void> _openViewer(
    ExamItem item,
    File examFile,
    File? solutionFile,
  ) async {
    await Navigator.of(context).push(
      buildGlassRoute<void>(
        builder: (_) => PdfViewerScreen(
          item: item,
          initialFile: examFile,
          initialSolutionFile: solutionFile,
          downloadService: _downloads,
        ),
      ),
    );
    if (mounted) unawaited(_refreshCachedState());
  }

  Future<void> _open(ExamItem item) async {
    if (_downloadProgress.containsKey(item.id)) return;

    // Instant open from in-memory resolved local files.
    final cached = _cachedFiles[item.id];
    if (cached != null && await cached.exam.exists()) {
      final hasSolution = item.solutionUrl != null;
      final solutionReady =
          !hasSolution ||
          (cached.solution != null && await cached.solution!.exists());
      if (solutionReady) {
        if (mounted) {
          await _openViewer(item, cached.exam, cached.solution);
        }
        return;
      }
    }

    // Fast disk-only check before starting any network download.
    final localExam = await _downloads.getLocalFileIfExists(item);
    final localSolution = item.solutionUrl != null
        ? await _downloads.getLocalSolutionFileIfExists(item)
        : null;
    if (localExam != null &&
        (item.solutionUrl == null || localSolution != null)) {
      if (!mounted) return;
      setState(() {
        _cachedIds = {..._cachedIds, item.id};
        _cachedFiles[item.id] = (exam: localExam, solution: localSolution);
      });
      await _openViewer(item, localExam, localSolution);
      return;
    }

    if (!mounted) return;
    if (_downloadProgress.length >= _maxConcurrentDownloads) {
      showLiquidGlassSnackBar(
        context,
        'You can download up to $_maxConcurrentDownloads materials at the same time.',
        isError: true,
      );
      return;
    }

    final startingAlone = _downloadProgress.isEmpty;
    var lastReportedPercent = -1;
    setState(() {
      _downloadProgress[item.id] = 0;
      _autoOpenId = startingAlone ? item.id : null;
    });
    try {
      final files = await _downloads.downloadWithSolution(
        item,
        onProgress: (received, total) {
          if (!mounted || total <= 0) return;
          final next = (received / total).clamp(0.0, 1.0);
          final percent = (next * 100).round();
          if (percent == lastReportedPercent && next < 1.0) return;
          lastReportedPercent = percent;
          setState(() {
            _downloadProgress[item.id] = next;
          });
        },
      );
      if (!mounted) return;
      final shouldAutoOpen = _autoOpenId == item.id;
      setState(() {
        _downloadProgress.remove(item.id);
        _cachedIds = {..._cachedIds, item.id};
        _cachedFiles[item.id] = files;
        if (shouldAutoOpen) _autoOpenId = null;
      });
      if (shouldAutoOpen) {
        await _openViewer(item, files.exam, files.solution);
      }
    } catch (error) {
      if (mounted) {
        if (_autoOpenId == item.id) _autoOpenId = null;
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
      if (mounted && _downloadProgress.containsKey(item.id)) {
        setState(() {
          _downloadProgress.remove(item.id);
          if (_autoOpenId == item.id) _autoOpenId = null;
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
    await _downloads.removeCachedFiles(item);
    if (!mounted) return;
    setState(() {
      _cachedIds = {..._cachedIds}..remove(item.id);
      _cachedFiles.remove(item.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final availableCategories = widget.module.exams
        .map((e) => e.category)
        .toSet();
    final categories = const ['Cours', 'TD', 'TP'];
    final tabs = availableCategories.isEmpty
        ? categories
        : [
            ...categories,
            ...availableCategories.where((c) => !categories.contains(c)),
          ];
    final selectedCategory = tabs.contains(_category) ? _category : tabs.first;
    final items = widget.module.exams
        .where((e) => e.category == selectedCategory)
        .toList(growable: false);

    final ambient = selectedCategory == 'TP' && items.isNotEmpty
        ? AmbientVariant.years
        : AmbientVariant.catalog;

    return LiquidGlassScaffold(
      ambientVariant: ambient,
      appBar: LiquidGlassAppBar(title: widget.module.name, actions: []),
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
          ExaMotionSwitcher(
            duration: ExaDurations.state,
            child: items.isEmpty
                ? const EmptyState(
                    key: ValueKey('empty'),
                    message: 'No materials in this category.',
                  )
                : Column(
                    key: ValueKey('items:$selectedCategory'),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < items.length; i++) ...[
                        Builder(
                          builder: (context) {
                            final item = items[i];
                            final isDownloading = _downloadProgress.containsKey(
                              item.id,
                            );
                            final isCached = _cachedIds.contains(item.id);
                            return GlassEntrance(
                              index: i,
                              child: DocumentTile(
                                title: item.title,
                                subtitle:
                                    '${_formatAcademicYear(item.academicYear)} · ${_formatSize(_totalSizeKb(item))}',
                                hasSolution: item.solutionUrl != null,
                                isCached: isCached,
                                progress: isDownloading
                                    ? (_downloadProgress[item.id] ?? 0)
                                    : null,
                                onRemoveSaved: isCached && !isDownloading
                                    ? () => _removeSaved(item)
                                    : null,
                                onTap: () => _open(item),
                              ),
                            );
                          },
                        ),
                        if (i != items.length - 1)
                          const SizedBox(height: ExaSpacing.cardGap),
                      ],
                    ],
                  ),
          ),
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

int _totalSizeKb(ExamItem item) =>
    item.sizeKb + (item.solutionUrl != null ? (item.solutionSizeKb ?? 0) : 0);

String _formatSize(int sizeKb) {
  if (sizeKb >= 1024) {
    final mb = sizeKb / 1024;
    return '${mb.toStringAsFixed(mb >= 10 ? 0 : 1)} MB';
  }
  return '$sizeKb KB';
}

String _countLabel(int count, String singular, String plural) =>
    '$count ${count == 1 ? singular : plural}';
