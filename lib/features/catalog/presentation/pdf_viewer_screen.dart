import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_pdfview/flutter_pdfview.dart';

import '../../../app/theme.dart';
import '../data/catalog_service.dart';
import '../models/catalog.dart';

class PdfViewerScreen extends StatefulWidget {
  const PdfViewerScreen({
    super.key,
    required this.item,
    required this.initialFile,
  });
  final ExamItem item;
  final File initialFile;
  @override
  State<PdfViewerScreen> createState() => _PdfViewerScreenState();
}

class _PdfViewerScreenState extends State<PdfViewerScreen> {
  final _downloads = PdfDownloadService();
  late File _file;
  bool _solution = false;
  bool _switching = false;
  int? _pages;
  int _page = 0;
  @override
  void initState() {
    super.initState();
    _file = widget.initialFile;
  }

  Future<void> _switchDocument() async {
    if (_switching || widget.item.solutionUrl == null) return;
    setState(() => _switching = true);
    try {
      if (_solution) {
        _file = await _downloads.fileFor(widget.item.id);
      } else {
        final cached = await _downloads.solutionFileFor(widget.item.id);
        _file = await cached.exists()
            ? cached
            : await _downloads.downloadSolution(
                widget.item,
                onProgress: (_, __) {},
              );
      }
      if (mounted)
        setState(() {
          _solution = !_solution;
          _switching = false;
          _pages = null;
          _page = 0;
        });
    } catch (_) {
      if (mounted) {
        setState(() => _switching = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not load the solution. Check your connection.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _delete() async {
    final exam = await _downloads.fileFor(widget.item.id);
    final solution = await _downloads.solutionFileFor(widget.item.id);
    if (await exam.exists()) await exam.delete();
    if (await solution.exists()) await solution.delete();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF030405),
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      title: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                _solution
                    ? 'Solution • ${widget.item.solutionSizeKb ?? 0} KB'
                    : 'Offline • ${widget.item.sizeKb} KB',
                style: const TextStyle(color: accent, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
      actions: [
        if (widget.item.solutionUrl != null)
          TextButton(
            onPressed: _switching ? null : _switchDocument,
            child: _switching
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(_solution ? 'Exam' : 'Solution'),
          ),
        IconButton(
          tooltip: 'Delete saved files',
          onPressed: _delete,
          icon: const Icon(Icons.delete_outline),
        ),
      ],
    ),
    body: Stack(
      children: [
        PDFView(
          key: ValueKey(_file.path),
          filePath: _file.path,
          enableSwipe: true,
          swipeHorizontal: false,
          autoSpacing: true,
          pageFling: true,
          backgroundColor: const Color(0xFF030405),
          onRender: (pages) => setState(() => _pages = pages),
          onPageChanged: (page, pages) => setState(() {
            _page = page ?? 0;
            _pages = pages;
          }),
        ),
        if (_pages != null && _pages! > 0)
          Positioned(
            bottom: 18,
            left: 0,
            right: 0,
            child: Center(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xDD141922),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white24),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  child: Text(
                    '${_page + 1} / $_pages',
                    style: const TextStyle(color: Colors.white70),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
