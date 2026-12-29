import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../models/catalog.dart';

const String catalogUrl =
    'https://raw.githubusercontent.com/AbderrahmaneSAOUDI/exahub-data/main/catalog.json';

class CatalogService {
  CatalogService({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 4),
              receiveTimeout: const Duration(seconds: 5),
            ),
          );

  final Dio _dio;

  Future<Catalog> loadCatalog() async {
    final directory = await getApplicationDocumentsDirectory();
    final cache = File('${directory.path}/catalog_cache.json');

    try {
      final response = await _dio.get<String>(
        '$catalogUrl?refresh=${DateTime.now().millisecondsSinceEpoch}',
        options: Options(responseType: ResponseType.plain),
      );
      final body = response.data;
      if (body == null || body.isEmpty)
        throw const FormatException('Empty catalog');
      final faculty = _decode(body);
      final temporary = File('${cache.path}.tmp');
      await temporary.writeAsString(body, flush: true);
      await temporary.rename(cache.path);
      return faculty;
    } catch (_) {
      if (await cache.exists()) {
        try {
          return _decode(await cache.readAsString());
        } on Object {
          // An invalid cache is ignored and the bundled catalog is used.
        }
      }
      return _decode(await rootBundle.loadString('assets/mock_catalog.json'));
    }
  }

  Catalog _decode(String source) {
    final json = jsonDecode(source) as Map<String, dynamic>;
    return Catalog.fromJson(json);
  }
}

class PdfDownloadService {
  PdfDownloadService({Dio? dio, Directory? downloadDirectory})
    : _dio = dio ?? Dio(),
      _downloadDirectory = downloadDirectory;

  final Dio _dio;
  final Directory? _downloadDirectory;

  Future<Directory> _pdfDirectory() async {
    if (_downloadDirectory case final directory?) {
      await directory.create(recursive: true);
      return directory;
    }
    final documents = await getApplicationDocumentsDirectory();
    final directory = Directory('${documents.path}/pdfs');
    await directory.create(recursive: true);
    return directory;
  }

  Future<File> fileFor(ExamItem item) async {
    final safeId = _safeId(item.id);
    return File('${(await _pdfDirectory()).path}/$safeId.pdf');
  }

  Future<File> solutionFileFor(ExamItem item) async {
    final safeId = _safeId(item.id);
    return File('${(await _pdfDirectory()).path}/${safeId}_solution.pdf');
  }

  Future<bool> isSolutionDownloaded(ExamItem item) async =>
      _matchesSource(await solutionFileFor(item), item.solutionUrl);

  Future<bool> isDownloaded(ExamItem item) async =>
      _matchesSource(await fileFor(item), item.pdfUrl);

  Future<File> download(
    ExamItem item, {
    required void Function(int received, int total) onProgress,
  }) async {
    final target = await fileFor(item);
    if (await _matchesSource(target, item.pdfUrl)) return target;
    final temporary = File('${target.path}.part');
    try {
      await _dio.download(
        item.pdfUrl,
        temporary.path,
        onReceiveProgress: onProgress,
        options: Options(receiveTimeout: const Duration(minutes: 2)),
      );
      if (!await temporary.exists() || await temporary.length() == 0) {
        throw const FileSystemException('Downloaded PDF is empty');
      }
      await _validatePdf(temporary);
      await _replaceCachedFile(temporary, target, item.pdfUrl);
      return target;
    } catch (_) {
      if (await temporary.exists()) await temporary.delete();
      rethrow;
    }
  }

  Future<File> downloadSolution(
    ExamItem item, {
    required void Function(int received, int total) onProgress,
  }) async {
    final url = item.solutionUrl;
    if (url == null) throw StateError('This item has no solution');
    final target = await solutionFileFor(item);
    if (await _matchesSource(target, url)) return target;
    final temporary = File('${target.path}.part');
    try {
      await _dio.download(
        url,
        temporary.path,
        onReceiveProgress: onProgress,
        options: Options(receiveTimeout: const Duration(minutes: 2)),
      );
      if (!await temporary.exists() || await temporary.length() == 0)
        throw const FileSystemException('Downloaded solution is empty');
      await _validatePdf(temporary);
      await _replaceCachedFile(temporary, target, url);
      return target;
    } catch (_) {
      if (await temporary.exists()) await temporary.delete();
      rethrow;
    }
  }

  Future<bool> _matchesSource(File target, String? sourceUrl) async {
    if (sourceUrl == null || !await target.exists()) return false;
    final source = File('${target.path}.url');
    if (!await source.exists()) return false;
    try {
      return (await source.readAsString()) == sourceUrl;
    } on FileSystemException {
      return false;
    }
  }

  Future<void> _replaceCachedFile(
    File temporary,
    File target,
    String sourceUrl,
  ) async {
    if (await target.exists()) await target.delete();
    final cached = await temporary.rename(target.path);
    final source = File('${target.path}.url');
    final sourceTemporary = File('${source.path}.tmp');
    await sourceTemporary.writeAsString(sourceUrl, flush: true);
    if (await source.exists()) await source.delete();
    await sourceTemporary.rename(source.path);
    if (await cached.length() == 0) {
      await cached.delete();
      if (await source.exists()) await source.delete();
      throw const FileSystemException('Cached PDF is empty');
    }
  }

  Future<void> _validatePdf(File file) async {
    final handle = await file.open();
    try {
      final header = await handle.read(1024);
      for (var offset = 0; offset <= header.length - 5; offset++) {
        if (header[offset] == 0x25 &&
            header[offset + 1] == 0x50 &&
            header[offset + 2] == 0x44 &&
            header[offset + 3] == 0x46 &&
            header[offset + 4] == 0x2d) {
          return;
        }
      }
    } finally {
      await handle.close();
    }
    throw const FileSystemException('Downloaded file is not a PDF');
  }

  String _safeId(String id) {
    if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(id)) {
      throw ArgumentError.value(id, 'id', 'Invalid exam id');
    }
    return id;
  }
}
