import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_pdfview/flutter_pdfview.dart';

import '../../../app/liquid_glass.dart';
import '../../../app/theme.dart';
import '../data/catalog_service.dart';
import '../models/catalog.dart';

class PdfViewerScreen extends StatefulWidget {
  const PdfViewerScreen({
    super.key,
    required this.item,
    required this.initialFile,
    this.initialSolutionFile,
    this.downloadService,
    this.customPdfBuilder,
  });

  final ExamItem item;
  final File initialFile;
  final File? initialSolutionFile;
  final PdfDownloadService? downloadService;

  /// Optional test hook allowing visual capture without platform PDF views.
  final WidgetBuilder? customPdfBuilder;

  @override
  State<PdfViewerScreen> createState() => _PdfViewerScreenState();
}

class _PdfViewerScreenState extends State<PdfViewerScreen> {
  late final PdfDownloadService _downloads =
      widget.downloadService ?? PdfDownloadService.shared;
  late File _examFile = widget.initialFile;
  File? _solutionFile;
  bool _solution = false;
  bool _loadingSolution = false;
  bool _retrying = false;
  String? _examError;
  String? _solutionError;
  bool _examPageErrorShown = false;
  bool _solutionPageErrorShown = false;
  int _reloadToken = 0;

  @override
  void initState() {
    super.initState();
    _solutionFile = widget.initialSolutionFile;
    if (_solutionFile == null && widget.item.solutionUrl != null) {
      unawaited(_preloadLocalSolution());
    }
  }

  Future<void> _preloadLocalSolution() async {
    final local = await _downloads.getLocalSolutionFileIfExists(widget.item);
    if (!mounted || local == null || _solutionFile != null) return;
    setState(() => _solutionFile = local);
  }

  Future<void> _selectSolution(bool showSolution) async {
    if (showSolution == _solution) return;
    if (!showSolution) {
      setState(() => _solution = false);
      return;
    }
    if (widget.item.solutionUrl == null) return;

    // Instant switch when solution file is already available locally.
    if (_solutionFile != null) {
      setState(() => _solution = true);
      return;
    }

    final local = await _downloads.getLocalSolutionFileIfExists(widget.item);
    if (!mounted) return;
    if (local != null) {
      setState(() {
        _solutionFile = local;
        _solution = true;
      });
      return;
    }

    if (_loadingSolution) return;
    setState(() => _loadingSolution = true);
    try {
      final downloaded = await _downloads.downloadSolution(
        widget.item,
        onProgress: (_, _) {},
      );
      if (!mounted) return;
      setState(() {
        _solutionFile = downloaded;
        _solution = true;
        _loadingSolution = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() => _loadingSolution = false);
        final message = switch (error) {
          PdfNotFoundException() =>
            'This file is no longer published. Refresh the catalog.',
          CatalogChangedException() =>
            'The catalog changed. Refresh the document list and try again.',
          _ => "Couldn't load the PDF. Check your connection.",
        };
        showLiquidGlassSnackBar(context, message, isError: true);
      }
    }
  }

  Future<void> _redownloadCurrent() async {
    if (_retrying) return;
    final showSolution = _solution;
    setState(() {
      _retrying = true;
      if (showSolution) {
        _solutionError = null;
        _solutionPageErrorShown = false;
      } else {
        _examError = null;
        _examPageErrorShown = false;
      }
    });
    try {
      final File fresh;
      if (showSolution) {
        fresh = await _downloads.downloadSolution(
          widget.item,
          onProgress: (_, _) {},
        );
      } else {
        fresh = await _downloads.download(widget.item, onProgress: (_, _) {});
      }
      if (!mounted) return;
      setState(() {
        if (showSolution) {
          _solutionFile = fresh;
        } else {
          _examFile = fresh;
        }
        _reloadToken += 1;
        _retrying = false;
      });
    } catch (error) {
      if (!mounted) return;
      final message = switch (error) {
        PdfNotFoundException() =>
          'This file is no longer published. Refresh the catalog.',
        CatalogChangedException() =>
          'The catalog changed. Refresh the document list and try again.',
        _ => "Couldn't re-download the PDF. Check your connection.",
      };
      setState(() {
        if (showSolution) {
          _solutionError = message;
        } else {
          _examError = message;
        }
        _retrying = false;
      });
    }
  }

  void _handlePdfError(dynamic _, {required bool isSolution}) {
    if (!mounted) return;
    setState(() {
      const message =
          'Could not open this PDF. It may be corrupted or unsupported.';
      if (isSolution) {
        _solutionError = message;
      } else {
        _examError = message;
      }
    });
  }

  void _handlePageError(int? page, dynamic _, {required bool isSolution}) {
    if (!mounted) return;
    if (isSolution ? _solutionPageErrorShown : _examPageErrorShown) return;
    if (isSolution) {
      _solutionPageErrorShown = true;
    } else {
      _examPageErrorShown = true;
    }
    final label = page == null ? 'a page' : 'page ${page + 1}';
    showLiquidGlassSnackBar(
      context,
      'Could not render $label of this PDF.',
      isError: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final showingSolution = _solution && _solutionFile != null;
    final activeError = showingSolution ? _solutionError : _examError;
    final sizeKb = _solution
        ? (widget.item.solutionSizeKb ?? 0)
        : widget.item.sizeKb;
    final subtitle = _solution
        ? 'Solution · Offline · $sizeKb KB'
        : '${widget.item.category} · Offline · $sizeKb KB';

    return LiquidGlassScaffold(
      ambientVariant: AmbientVariant.catalog,
      appBar: LiquidGlassAppBar(
        title: widget.item.title,
        subtitle: subtitle,
        actions: widget.item.solutionUrl == null
            ? const []
            : [
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 4),
                  child: SizedBox(
                    width: 126,
                    child: LiquidGlassSegmentedControl<bool>(
                      values: const [false, true],
                      selected: _solution,
                      label: (isSolution) => isSolution ? 'Solution' : 'Exam',
                      onChanged: _selectSolution,
                    ),
                  ),
                ),
              ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(
          ExaSpacing.screenHorizontal,
          10,
          ExaSpacing.screenHorizontal,
          16,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: (dark ? Colors.black : ExaColors.navy).withValues(
                  alpha: dark ? 0.42 : 0.10,
                ),
                blurRadius: 22,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (widget.customPdfBuilder != null)
                  widget.customPdfBuilder!(context)
                else
                  IndexedStack(
                    index: showingSolution ? 1 : 0,
                    children: [
                      PDFView(
                        key: ValueKey('exam:${_examFile.path}:$_reloadToken'),
                        filePath: _examFile.path,
                        enableSwipe: true,
                        swipeHorizontal: false,
                        autoSpacing: true,
                        pageFling: true,
                        backgroundColor: Colors.white,
                        onError: (error) =>
                            _handlePdfError(error, isSolution: false),
                        onPageError: (page, error) =>
                            _handlePageError(page, error, isSolution: false),
                      ),
                      if (_solutionFile case final solutionFile?)
                        PDFView(
                          key: ValueKey(
                            'solution:${solutionFile.path}:$_reloadToken',
                          ),
                          filePath: solutionFile.path,
                          enableSwipe: true,
                          swipeHorizontal: false,
                          autoSpacing: true,
                          pageFling: true,
                          backgroundColor: Colors.white,
                          onError: (error) =>
                              _handlePdfError(error, isSolution: true),
                          onPageError: (page, error) =>
                              _handlePageError(page, error, isSolution: true),
                        )
                      else
                        const ColoredBox(color: Colors.white),
                    ],
                  ),
                if (activeError != null)
                  ColoredBox(
                    color: dark ? const Color(0xFF101828) : Colors.white,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.error_outline_rounded,
                              size: 40,
                              color: Theme.of(context).colorScheme.error,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              activeError,
                              textAlign: TextAlign.center,
                              style: ExaTypography.cardSubtitle(
                                Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 16),
                            LiquidGlassButton(
                              label: _retrying
                                  ? 'Re-downloading...'
                                  : 'Re-download PDF',
                              icon: Icons.refresh_rounded,
                              onPressed: _retrying ? null : _redownloadCurrent,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                AnimatedSwitcher(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 220),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  child: _loadingSolution
                      ? ColoredBox(
                          key: const ValueKey('loading-solution'),
                          color: Colors.white.withValues(alpha: 0.72),
                          child: const Center(
                            child: CircularProgressIndicator(strokeWidth: 2.2),
                          ),
                        )
                      : const SizedBox.shrink(key: ValueKey('idle')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
