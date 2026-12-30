import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../models/catalog.dart';

const String catalogUrl =
    'https://api.github.com/repos/AbderrahmaneSAOUDI/exahub-data/contents/catalog.json';
const String rawCatalogUrl =
    'https://raw.githubusercontent.com/AbderrahmaneSAOUDI/exahub-data/main/catalog.json';
const String publicVisibilityUrl =
    'https://www.saoudi.online/exahub-admin/api/v1/public/visibility';

/// Filters out exam items whose IDs are currently hidden by an authoritative
/// visibility restriction (accepted deletion request, Owner hold, or archive).
/// Runs in O(N) time over total catalog items with O(H) Set lookup.
Catalog filterHiddenExams(Catalog catalog, Set<String> hiddenExamIds) {
  if (hiddenExamIds.isEmpty) return catalog;
  return Catalog(
    faculties: catalog.faculties
        .map(
          (f) => Faculty(
            id: f.id,
            name: f.name,
            departments: f.departments
                .map(
                  (d) => Department(
                    id: d.id,
                    name: d.name,
                    years: d.years
                        .map(
                          (y) => YearLevel(
                            id: y.id,
                            name: y.name,
                            semesters: y.semesters
                                .map(
                                  (s) => Semester(
                                    id: s.id,
                                    name: s.name,
                                    modules: s.modules
                                        .map(
                                          (m) => Module(
                                            id: m.id,
                                            name: m.name,
                                            exams: m.exams
                                                .where(
                                                  (e) => !hiddenExamIds
                                                      .contains(e.id),
                                                )
                                                .toList(growable: false),
                                          ),
                                        )
                                        .toList(growable: false),
                                  ),
                                )
                                .toList(growable: false),
                          ),
                        )
                        .toList(growable: false),
                  ),
                )
                .toList(growable: false),
          ),
        )
        .toList(growable: false),
  );
}
final RegExp _safeIdPattern = RegExp(r'^[A-Za-z0-9_-]+$');
const Map<String, String> _githubRawHeaders = {
  'Accept': 'application/vnd.github.raw+json',
  'X-GitHub-Api-Version': '2026-03-10',
  'Cache-Control': 'no-cache, no-store, max-age=0',
  'Pragma': 'no-cache',
};

bool _isGitHubRateLimited(DioException error) {
  final status = error.response?.statusCode;
  if (status == 429) return true;
  return status == 403 &&
      error.response?.headers.value('x-ratelimit-remaining') == '0';
}

String githubContentsApiUrl(String sourceUrl) {
  final uri = Uri.tryParse(sourceUrl);
  if (uri == null || uri.host != 'raw.githubusercontent.com') return sourceUrl;
  final segments = uri.pathSegments;
  if (segments.length < 4) return sourceUrl;
  final owner = segments[0];
  final repository = segments[1];
  final reference = segments[2];
  final path = segments.skip(3).join('/');
  return Uri.https(
    'api.github.com',
    '/repos/$owner/$repository/contents/$path',
    {'ref': reference},
  ).toString();
}

class CatalogService {
  CatalogService({
    Dio? dio,
    Dio? visibilityDio,
    PdfDownloadService? downloads,
    this._cacheDirectory,
  }) : _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 4),
               receiveTimeout: const Duration(seconds: 5),
             ),
           ),
       _visibilityDio =
           visibilityDio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 3),
               receiveTimeout: const Duration(seconds: 3),
             ),
           ),
       _downloads = downloads ?? PdfDownloadService.shared;

  final Dio _dio;
  final Dio _visibilityDio;
  final PdfDownloadService _downloads;
  final Directory? _cacheDirectory;

  /// Loads catalog from local cache (or bundled asset) with no network I/O,
  /// applying the last persisted visibility restrictions immediately.
  Future<Catalog> loadCachedCatalog() async {
    final directory =
        _cacheDirectory ?? await getApplicationDocumentsDirectory();
    final cache = File('${directory.path}/catalog_cache.json');
    final hiddenIds = await _readCachedHiddenExamIds(directory);
    if (await cache.exists()) {
      try {
        return filterHiddenExams(
          _decode(await cache.readAsString()),
          hiddenIds,
        );
      } on Object {
        // Ignore corrupted cache and fall back to bundled catalog.
      }
    }
    return filterHiddenExams(
      _decode(await rootBundle.loadString('assets/mock_catalog.json')),
      hiddenIds,
    );
  }

  Future<Catalog> loadCatalog() async {
    final directory =
        _cacheDirectory ?? await getApplicationDocumentsDirectory();
    final cache = File('${directory.path}/catalog_cache.json');

    // Fetch catalog and visibility overlay in parallel to minimize propagation latency.
    final visibilityFuture = _fetchHiddenExamIds(directory);

    late final Catalog catalog;
    try {
      Response<String> response;
      try {
        response = await _dio.get<String>(
          '$catalogUrl?ref=main&refresh=${DateTime.now().microsecondsSinceEpoch}',
          options: Options(
            responseType: ResponseType.plain,
            headers: _githubRawHeaders,
          ),
        );
      } on DioException catch (error) {
        if (!_isGitHubRateLimited(error)) rethrow;
        response = await _dio.get<String>(
          rawCatalogUrl,
          options: Options(
            responseType: ResponseType.plain,
            headers: const {
              'Cache-Control': 'no-cache, no-store, max-age=0',
              'Pragma': 'no-cache',
            },
          ),
        );
      }
      final body = response.data;
      if (body == null || body.isEmpty) {
        throw const FormatException('Empty catalog');
      }
      catalog = _decode(body);
      final temporary = File('${cache.path}.tmp');
      await temporary.writeAsString(body, flush: true);
      await temporary.rename(cache.path);
    } catch (_) {
      final hiddenIds = await visibilityFuture;
      if (await cache.exists()) {
        try {
          return filterHiddenExams(
            _decode(await cache.readAsString()),
            hiddenIds,
          );
        } on Object {
          // An invalid cache is ignored and the bundled catalog is used.
        }
      }
      return filterHiddenExams(
        _decode(await rootBundle.loadString('assets/mock_catalog.json')),
        hiddenIds,
      );
    }
    final hiddenIds = await visibilityFuture;
    final visibleCatalog = filterHiddenExams(catalog, hiddenIds);
    await _downloads.reconcileCatalog(visibleCatalog);
    return visibleCatalog;
  }

  Future<Set<String>> _readCachedHiddenExamIds(Directory directory) async {
    try {
      final file = File('${directory.path}/visibility_cache.json');
      if (!await file.exists()) return const {};
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map<String, dynamic>) return const {};
      final raw = decoded['hiddenExamIds'];
      if (raw is! List) return const {};
      return raw.whereType<String>().toSet();
    } on Object {
      return const {};
    }
  }

  Future<Set<String>> _fetchHiddenExamIds(Directory directory) async {
    try {
      final response = await _visibilityDio.get<Map<String, dynamic>>(
        publicVisibilityUrl,
        options: Options(
          sendTimeout: const Duration(seconds: 3),
          receiveTimeout: const Duration(seconds: 3),
          headers: const {
            'Cache-Control': 'no-cache, no-store, max-age=0',
            'Pragma': 'no-cache',
          },
        ),
      );
      final data = response.data;
      // Never treat a degraded server response as an authoritative empty restriction list!
      if (data == null || data['degraded'] == true) {
        return await _readCachedHiddenExamIds(directory);
      }
      final raw = data['hiddenExamIds'];
      if (raw is! List) {
        return await _readCachedHiddenExamIds(directory);
      }
      final ids = raw.whereType<String>().toSet();
      try {
        final file = File('${directory.path}/visibility_cache.json');
        final tmp = File('${file.path}.tmp');
        await tmp.writeAsString(
          jsonEncode({
            'hiddenExamIds': ids.toList()..sort(),
            'updatedAt': DateTime.now().toIso8601String(),
          }),
          flush: true,
        );
        await tmp.rename(file.path);
      } on Object {
        // Non-fatal cache write failure.
      }
      return ids;
    } on Object {
      // Preserve last known authoritative hidden set during transient backend outages.
      return await _readCachedHiddenExamIds(directory);
    }
  }

  Catalog _decode(String source) {
    final json = jsonDecode(source) as Map<String, dynamic>;
    return Catalog.fromJson(json);
  }
}

class PdfDownloadService {
  static final PdfDownloadService shared = PdfDownloadService();

  PdfDownloadService({Dio? dio, this._downloadDirectory})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 4),
              receiveTimeout: const Duration(seconds: 10),
            ),
          );

  final Dio _dio;
  final Directory? _downloadDirectory;
  final Map<String, Future<File>> _inFlight = {};
  Map<String, ExamItem>? _latestCatalogItems;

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
      await _readCachedPdf(await solutionFileFor(item), item.solutionUrl) !=
      null;

  Future<bool> isDownloaded(ExamItem item) async =>
      await _readCachedPdf(await fileFor(item), item.pdfUrl) != null;

  /// Returns true when the exam PDF and its solution (if any) are both local.
  Future<bool> isFullyDownloaded(ExamItem item) async {
    if (!await isDownloaded(item)) return false;
    if (item.solutionUrl != null && !await isSolutionDownloaded(item)) {
      return false;
    }
    return true;
  }

  /// Fast local-only exam lookup without SHA-256 hashing or network probes.
  Future<File?> getLocalFileIfExists(ExamItem item) =>
      _fastLocalFile(item, solution: false);

  /// Fast local-only solution lookup without SHA-256 hashing or network probes.
  Future<File?> getLocalSolutionFileIfExists(ExamItem item) =>
      item.solutionUrl == null
      ? Future.value(null)
      : _fastLocalFile(item, solution: true);

  Future<File?> _fastLocalFile(ExamItem item, {required bool solution}) async {
    final expectedUrl = solution ? item.solutionUrl : item.pdfUrl;
    if (expectedUrl == null) return null;
    try {
      final target = solution
          ? await solutionFileFor(item)
          : await fileFor(item);
      if (!await target.exists()) return null;
      final metadataFile = File('${target.path}.metadata.json');
      if (await metadataFile.exists()) {
        final raw = jsonDecode(await metadataFile.readAsString());
        if (raw is! Map<String, dynamic> || raw['url'] != expectedUrl) {
          return null;
        }
      }
      return target;
    } on Object {
      return null;
    }
  }

  /// Deletes all locally cached exam and solution files for [item].
  Future<void> removeCachedFiles(ExamItem item) async {
    await _removeCachedPdf(await fileFor(item));
    await _removeCachedPdf(await solutionFileFor(item));
  }

  /// Downloads the exam PDF and, when present, its solution PDF in parallel.
  Future<({File exam, File? solution})> downloadWithSolution(
    ExamItem item, {
    required void Function(int received, int total) onProgress,
  }) async {
    if (item.solutionUrl == null) {
      final exam = await download(item, onProgress: onProgress);
      return (exam: exam, solution: null);
    }

    var examReceived = 0;
    var examTotal = (item.sizeKb > 0 ? item.sizeKb : 1) * 1024;
    var solutionReceived = 0;
    var solutionTotal =
        ((item.solutionSizeKb ?? 0) > 0 ? item.solutionSizeKb! : 1) * 1024;

    void report() {
      onProgress(examReceived + solutionReceived, examTotal + solutionTotal);
    }

    final results = await Future.wait<File>([
      download(
        item,
        onProgress: (received, total) {
          examReceived = received;
          if (total > 0) examTotal = total;
          report();
        },
      ),
      downloadSolution(
        item,
        onProgress: (received, total) {
          solutionReceived = received;
          if (total > 0) solutionTotal = total;
          report();
        },
      ),
    ]);
    return (exam: results[0], solution: results[1]);
  }

  Future<File> download(
    ExamItem item, {
    required void Function(int received, int total) onProgress,
  }) => _singleFlight(
    'exam:${item.id}',
    () => _ensureCurrent(item, item.pdfUrl, onProgress),
  );

  Future<File> downloadSolution(
    ExamItem item, {
    required void Function(int received, int total) onProgress,
  }) {
    final url = item.solutionUrl;
    if (url == null) throw StateError('This item has no solution');
    return _singleFlight(
      'solution:${item.id}',
      () => _ensureCurrent(item, url, onProgress, solution: true),
    );
  }

  Future<File> _singleFlight(String key, Future<File> Function() task) async {
    final active = _inFlight[key];
    if (active != null) return active;
    final next = task();
    _inFlight[key] = next;
    try {
      return await next;
    } finally {
      if (identical(_inFlight[key], next)) _inFlight.remove(key);
    }
  }

  Future<File> _ensureCurrent(
    ExamItem item,
    String sourceUrl,
    void Function(int received, int total) onProgress, {
    bool solution = false,
  }) async {
    _ensureMatchesLatestCatalog(item, sourceUrl, solution);
    final target = solution ? await solutionFileFor(item) : await fileFor(item);
    final cached = await _readCachedPdf(target, sourceUrl);
    var requestUrl = githubContentsApiUrl(sourceUrl);
    var requestHeaders = requestUrl == sourceUrl ? null : _githubRawHeaders;
    _PdfRemoteRevision? remote;
    try {
      remote = await _probeRemote(requestUrl, headers: requestHeaders);
    } on PdfNotFoundException {
      await _removeCachedPdf(target);
      rethrow;
    } on DioException catch (error) {
      if (requestUrl != sourceUrl && _isGitHubRateLimited(error)) {
        requestUrl = sourceUrl;
        requestHeaders = null;
        try {
          remote = await _probeRemote(requestUrl);
        } on PdfNotFoundException {
          await _removeCachedPdf(target);
          rethrow;
        } on DioException catch (fallbackError) {
          if (fallbackError.response == null && cached != null) return target;
          rethrow;
        }
      } else {
        if (error.response == null && cached != null) return target;
        rethrow;
      }
    }

    if (cached != null && remote?.etag != null && remote!.etag == cached.etag) {
      return target;
    }

    var expectedRevision = remote;
    for (var attempt = 0; attempt < 2; attempt++) {
      final temporary = File('${target.path}.part');
      try {
        Response<dynamic> response;
        try {
          response = await _dio.download(
            requestUrl,
            temporary.path,
            onReceiveProgress: onProgress,
            options: Options(
              receiveTimeout: const Duration(minutes: 2),
              headers: requestHeaders,
            ),
          );
        } on DioException catch (error) {
          if (requestUrl != sourceUrl && _isGitHubRateLimited(error)) {
            requestUrl = sourceUrl;
            requestHeaders = null;
            try {
              expectedRevision = await _probeRemote(requestUrl);
            } on PdfNotFoundException {
              await _removeCachedPdf(target);
              rethrow;
            }
            response = await _dio.download(
              requestUrl,
              temporary.path,
              onReceiveProgress: onProgress,
              options: Options(receiveTimeout: const Duration(minutes: 2)),
            );
          } else {
            rethrow;
          }
        }
        if (!await temporary.exists() || await temporary.length() == 0) {
          throw const FileSystemException('Downloaded PDF is empty');
        }
        await _validatePdf(temporary);
        final digest = await _sha256(temporary);
        _ensureMatchesLatestCatalog(item, sourceUrl, solution);
        final responseEtag = _strongEtag(response.headers.value('etag'));

        if (expectedRevision?.etag != null &&
            responseEtag != null &&
            responseEtag != expectedRevision!.etag) {
          await temporary.delete();
          expectedRevision = await _probeRemote(
            requestUrl,
            headers: requestHeaders,
          );
          continue;
        }
        if (expectedRevision?.etag != null && responseEtag == null) {
          final afterDownload = await _probeRemote(
            requestUrl,
            headers: requestHeaders,
          );
          if (afterDownload?.etag != expectedRevision!.etag) {
            await temporary.delete();
            expectedRevision = afterDownload;
            continue;
          }
        }

        final etag = responseEtag ?? expectedRevision?.etag;
        if (cached != null && cached.sha256 == digest) {
          await temporary.delete();
          await _writeMetadata(target, sourceUrl, etag, digest);
          return target;
        }

        await temporary.rename(target.path);
        await _writeMetadata(target, sourceUrl, etag, digest);
        return target;
      } catch (_) {
        if (await temporary.exists()) await temporary.delete();
        rethrow;
      }
    }
    throw StateError('The PDF changed repeatedly while it was downloading.');
  }

  Future<_PdfRemoteRevision?> _probeRemote(
    String sourceUrl, {
    Map<String, String>? headers,
  }) async {
    final response = await _dio.head<void>(
      sourceUrl,
      options: Options(
        receiveTimeout: const Duration(seconds: 10),
        headers: headers,
        validateStatus: (status) =>
            status == 404 ||
            status == 405 ||
            status == 501 ||
            (status != null && status >= 200 && status < 300),
      ),
    );
    if (response.statusCode == 404) throw const PdfNotFoundException();
    if (response.statusCode == 405 || response.statusCode == 501) return null;
    return _PdfRemoteRevision(
      etag: _strongEtag(response.headers.value('etag')),
    );
  }

  String? _strongEtag(String? value) {
    if (value == null ||
        value.trim().isEmpty ||
        value.trimLeft().startsWith('W/')) {
      return null;
    }
    return value.trim();
  }

  Future<_PdfCacheMetadata?> _readCachedPdf(
    File target,
    String? expectedUrl,
  ) async {
    if (expectedUrl == null || !await target.exists()) return null;
    try {
      await _validatePdf(target);
      final digest = await _sha256(target);
      final metadataFile = File('${target.path}.metadata.json');
      if (await metadataFile.exists()) {
        final raw = jsonDecode(await metadataFile.readAsString());
        if (raw is! Map<String, dynamic> || raw['url'] != expectedUrl) {
          return null;
        }
        final storedHash = raw['sha256'];
        if (storedHash is! String || storedHash != digest) return null;
        return _PdfCacheMetadata(
          url: expectedUrl,
          etag: raw['etag'] as String?,
          sha256: digest,
        );
      }

      final legacySource = File('${target.path}.url');
      if (await legacySource.exists() &&
          await legacySource.readAsString() != expectedUrl) {
        return null;
      }
      return _PdfCacheMetadata(url: expectedUrl, etag: null, sha256: digest);
    } on Object {
      return null;
    }
  }

  Future<void> _writeMetadata(
    File target,
    String sourceUrl,
    String? etag,
    String digest,
  ) async {
    final metadataFile = File('${target.path}.metadata.json');
    final temporary = File('${metadataFile.path}.tmp');
    await temporary.writeAsString(
      jsonEncode({'url': sourceUrl, 'etag': etag, 'sha256': digest}),
      flush: true,
    );
    await temporary.rename(metadataFile.path);
    final legacySource = File('${target.path}.url');
    if (await legacySource.exists()) await legacySource.delete();
  }

  Future<void> _removeCachedPdf(File target) async {
    for (final file in [
      target,
      File('${target.path}.metadata.json'),
      File('${target.path}.url'),
      File('${target.path}.part'),
    ]) {
      if (await file.exists()) await file.delete();
    }
  }

  Future<void> reconcileCatalog(Catalog catalog) async {
    final items = {
      for (final faculty in catalog.faculties)
        for (final department in faculty.departments)
          for (final year in department.years)
            for (final semester in year.semesters)
              for (final module in semester.modules)
                for (final item in module.exams)
                  if (_safeIdPattern.hasMatch(item.id)) item.id: item,
    };
    _latestCatalogItems = items;
    final directory = await _pdfDirectory();

    await for (final entry in directory.list()) {
      if (entry is! File) continue;
      final name = entry.uri.pathSegments.last;
      if (name.endsWith('_solution.pdf')) {
        final id = name.substring(0, name.length - '_solution.pdf'.length);
        final item = items[id];
        if (item == null || item.solutionUrl == null) {
          await _removeCachedPdf(entry);
        }
      } else if (name.endsWith('.pdf')) {
        final id = name.substring(0, name.length - '.pdf'.length);
        if (!items.containsKey(id)) await _removeCachedPdf(entry);
      } else if (name.endsWith('.pdf.metadata.json')) {
        final pdfPath = name.substring(
          0,
          name.length - '.metadata.json'.length,
        );
        if (!await File('${directory.path}/$pdfPath').exists()) {
          if (await entry.exists()) await entry.delete();
        }
      } else if (name.endsWith('.pdf.url')) {
        final pdfPath = name.substring(0, name.length - '.url'.length);
        if (!await File('${directory.path}/$pdfPath').exists()) {
          if (await entry.exists()) await entry.delete();
        }
      }
    }
  }

  void _ensureMatchesLatestCatalog(
    ExamItem item,
    String sourceUrl,
    bool solution,
  ) {
    final latestItems = _latestCatalogItems;
    if (latestItems == null) return;
    final latest = latestItems[item.id];
    if (latest == null) throw const CatalogChangedException();
    final latestUrl = solution ? latest.solutionUrl : latest.pdfUrl;
    if (latestUrl != sourceUrl) throw const CatalogChangedException();
  }

  Future<String> _sha256(File file) async =>
      (await sha256.bind(file.openRead()).first).toString();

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
    if (!_safeIdPattern.hasMatch(id)) {
      throw ArgumentError.value(id, 'id', 'Invalid exam id');
    }
    return id;
  }
}

class PdfNotFoundException implements Exception {
  const PdfNotFoundException();
}

class CatalogChangedException implements Exception {
  const CatalogChangedException();
}

class _PdfRemoteRevision {
  const _PdfRemoteRevision({required this.etag});
  final String? etag;
}

class _PdfCacheMetadata {
  const _PdfCacheMetadata({
    required this.url,
    required this.etag,
    required this.sha256,
  });
  final String url;
  final String? etag;
  final String sha256;
}
