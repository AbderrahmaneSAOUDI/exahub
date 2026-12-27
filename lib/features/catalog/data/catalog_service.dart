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
  PdfDownloadService({Dio? dio}) : _dio = dio ?? Dio();

  final Dio _dio;

  Future<Directory> _pdfDirectory() async {
    final documents = await getApplicationDocumentsDirectory();
    final directory = Directory('${documents.path}/pdfs');
    await directory.create(recursive: true);
    return directory;
  }

  Future<File> fileFor(String id) async {
    final safeId = _safeId(id);
    return File('${(await _pdfDirectory()).path}/$safeId.pdf');
  }

  Future<File> solutionFileFor(String id) async {
    final safeId = _safeId(id);
    return File('${(await _pdfDirectory()).path}/${safeId}_solution.pdf');
  }

  Future<bool> isSolutionDownloaded(String id) async =>
      (await solutionFileFor(id)).exists();

  Future<bool> isDownloaded(String id) async => (await fileFor(id)).exists();

  Future<File> download(
    ExamItem item, {
    required void Function(int received, int total) onProgress,
  }) async {
    final target = await fileFor(item.id);
    if (await target.exists()) return target;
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
      return await temporary.rename(target.path);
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
    final target = await solutionFileFor(item.id);
    if (await target.exists()) return target;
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
      return await temporary.rename(target.path);
    } catch (_) {
      if (await temporary.exists()) await temporary.delete();
      rethrow;
    }
  }

  String _safeId(String id) {
    if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(id)) {
      throw ArgumentError.value(id, 'id', 'Invalid exam id');
    }
    return id;
  }
}
