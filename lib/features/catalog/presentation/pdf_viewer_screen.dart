import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_pdfview/flutter_pdfview.dart';

import '../../../app/liquid_glass.dart';
import '../../../app/theme.dart';
import '../data/catalog_service.dart';
import '../models/catalog.dart';

enum _PdfMenuAction { toggleSolution, removeFiles }

class PdfViewerScreen extends StatefulWidget {
  const PdfViewerScreen({
    super.key,
    required this.item,
    required this.initialFile,
    this.downloadService,
    this.customPdfBuilder,
  });

  final ExamItem item;
  final File initialFile;
  final PdfDownloadService? downloadService;

  /// Optional test hook allowing visual capture without platform PDF views.
  final WidgetBuilder? customPdfBuilder;

  @override
  State<PdfViewerScreen> createState() => _PdfViewerScreenState();
}

class _PdfViewerScreenState extends State<PdfViewerScreen> {
  late final PdfDownloadService _downloads =
      widget.downloadService ?? PdfDownloadService.shared;
  late File _file;
  bool _solution = false;
  bool _switching = false;
  int? _pages;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _file = widget.initialFile;
    if (widget.customPdfBuilder != null) {
      _pages = 1;
      _page = 0;
    }
  }

  Future<void> _selectSolution(bool showSolution) async {
    if (_switching || showSolution == _solution) return;
    if (showSolution && widget.item.solutionUrl == null) return;
    setState(() => _switching = true);
    try {
      final File target;
      if (showSolution) {
        target = await _downloads.downloadSolution(
          widget.item,
          onProgress: (_, _) {},
        );
      } else {
        target = await _downloads.download(widget.item, onProgress: (_, _) {});
      }
      if (!mounted) return;
      setState(() {
        _file = target;
        _solution = showSolution;
        _switching = false;
        _pages = widget.customPdfBuilder != null ? 1 : null;
        _page = 0;
      });
    } catch (error) {
      if (mounted) {
        setState(() => _switching = false);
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

  Future<void> _confirmRemoveFiles() async {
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
    final exam = await _downloads.fileFor(widget.item);
    final solution = await _downloads.solutionFileFor(widget.item);
    if (await exam.exists()) await exam.delete();
    if (await solution.exists()) await solution.delete();
    for (final file in [
      File('${exam.path}.metadata.json'),
      File('${solution.path}.metadata.json'),
      File('${exam.path}.url'),
      File('${solution.path}.url'),
    ]) {
      if (await file.exists()) await file.delete();
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _openMenu(BuildContext anchorContext) async {
    final action = await showLiquidGlassPopupMenu<_PdfMenuAction>(
      context: anchorContext,
      items: [
        if (widget.item.solutionUrl != null)
          LiquidGlassMenuItem(
            value: _PdfMenuAction.toggleSolution,
            label: _solution ? 'View exam' : 'View solution',
            icon: Icons.swap_horiz_rounded,
          ),
        const LiquidGlassMenuItem(
          value: _PdfMenuAction.removeFiles,
          label: 'Remove saved files',
          icon: Icons.delete_outline_rounded,
          destructive: true,
        ),
      ],
    );
    if (!mounted || action == null) return;
    switch (action) {
      case _PdfMenuAction.toggleSolution:
        await _selectSolution(!_solution);
      case _PdfMenuAction.removeFiles:
        await _confirmRemoveFiles();
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final primaryInk = dark
        ? ExaColors.darkTextPrimary
        : ExaColors.lightTextPrimary;
    final secondaryInk = dark
        ? ExaColors.darkTextSecondary
        : ExaColors.lightTextSecondary;
    final destructiveInk = dark
        ? ExaColors.darkDestructiveText
        : ExaColors.lightDestructiveText;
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
        actions: [
          Builder(
            builder: (anchorContext) => LiquidGlassIconButton(
              icon: Icons.more_horiz_rounded,
              tooltip: 'Document options',
              plain: true,
              onPressed: () => _openMenu(anchorContext),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(
          ExaSpacing.screenHorizontal,
          10,
          ExaSpacing.screenHorizontal,
          14,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.item.solutionUrl != null) ...[
              LiquidGlassSegmentedControl<bool>(
                values: const [false, true],
                selected: _solution,
                label: (isSolution) => isSolution ? 'Solution' : 'Exam',
                onChanged: _selectSolution,
              ),
              const SizedBox(height: 16),
            ],
            Expanded(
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
                        PDFView(
                          key: ValueKey(_file.path),
                          filePath: _file.path,
                          enableSwipe: true,
                          swipeHorizontal: false,
                          autoSpacing: true,
                          pageFling: true,
                          backgroundColor: Colors.white,
                          onRender: (pages) {
                            if (mounted) setState(() => _pages = pages);
                          },
                          onPageChanged: (page, pages) {
                            if (mounted) {
                              setState(() {
                                _page = page ?? 0;
                                _pages = pages;
                              });
                            }
                          },
                        ),
                      if (_switching)
                        ColoredBox(
                          color: Colors.white.withValues(alpha: 0.72),
                          child: const Center(
                            child: CircularProgressIndicator(strokeWidth: 2.2),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_pages != null && _pages! > 0)
              Center(
                child: Text(
                  '${_page + 1} / $_pages',
                  style: ExaTypography.body(primaryInk).copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              )
            else
              Center(
                child: Text(
                  '—',
                  style: ExaTypography.cardSubtitle(secondaryInk),
                ),
              ),
            const SizedBox(height: 12),
            Divider(
              height: 1,
              thickness: 0.8,
              color: dark ? ExaColors.darkDivider : ExaColors.lightDivider,
            ),
            const SizedBox(height: 4),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: _confirmRemoveFiles,
                style: TextButton.styleFrom(
                  foregroundColor: destructiveInk,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 10,
                  ),
                  minimumSize: const Size(48, 44),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(
                  'Remove saved files',
                  style: ExaTypography.button(destructiveInk)
                      .copyWith(fontWeight: FontWeight.w400),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
