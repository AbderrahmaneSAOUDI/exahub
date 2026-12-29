import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ExaHub/features/catalog/data/catalog_service.dart';
import 'package:ExaHub/features/catalog/models/catalog.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory directory;
  late _PdfServer server;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('exahub-pdf-');
    server = await _PdfServer.start();
  });

  tearDown(() async {
    await server.close();
    if (await directory.exists()) await directory.delete(recursive: true);
  });

  test(
    'revalidates same-path content and keeps stable content through restart',
    () async {
      final service = PdfDownloadService(downloadDirectory: directory);
      final oldBytes = '%PDF-1.4 old bytes'.codeUnits;
      final newBytes = '%PDF-1.4 new bytes'.codeUnits;
      await server.set('/exam.pdf', oldBytes, etag: '"exam-v1"');
      final item = _item(server.url('/exam.pdf').toString());
      await service.reconcileCatalog(_catalogWith(item));

      final original = await service.download(item, onProgress: (_, _) {});
      expect(await original.readAsString(), '%PDF-1.4 old bytes');
      expect(server.getCount('/exam.pdf'), 1);

      await service.download(item, onProgress: (_, _) {});
      expect(server.getCount('/exam.pdf'), 1);

      final restartedService = PdfDownloadService(downloadDirectory: directory);
      final restarted = await restartedService.download(
        item,
        onProgress: (_, _) {},
      );
      expect(await restarted.readAsString(), '%PDF-1.4 old bytes');
      expect(server.getCount('/exam.pdf'), 1);

      await server.set('/exam.pdf', newBytes, etag: '"exam-v2"');
      await restartedService.reconcileCatalog(_catalogWith(item));
      final replaced = await restartedService.download(
        item,
        onProgress: (_, _) {},
      );
      expect(await replaced.readAsString(), '%PDF-1.4 new bytes');
      expect(server.getCount('/exam.pdf'), 2);

      await server.set(
        '/moved.pdf',
        '%PDF-1.4 moved bytes'.codeUnits,
        etag: '"moved-v1"',
      );
      final movedItem = _item(server.url('/moved.pdf').toString());
      await restartedService.reconcileCatalog(_catalogWith(movedItem));
      final moved = await restartedService.download(
        movedItem,
        onProgress: (_, _) {},
      );
      expect(await moved.readAsString(), '%PDF-1.4 moved bytes');
      expect(moved.path, replaced.path);
    },
  );

  test(
    'catalog fetch uses GitHub API raw content with cache revalidation',
    () async {
      RequestOptions? captured;
      final dio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              captured = options;
              handler.resolve(
                Response<String>(
                  requestOptions: options,
                  statusCode: HttpStatus.ok,
                  data: jsonEncode(const Catalog(faculties: []).toJson()),
                ),
              );
            },
          ),
        );
      final service = CatalogService(
        dio: dio,
        downloads: PdfDownloadService(downloadDirectory: directory),
        cacheDirectory: directory,
      );

      await service.loadCatalog();

      expect(captured?.uri.host, 'api.github.com');
      expect(captured?.uri.queryParameters['ref'], 'main');
      expect(
        int.tryParse(captured!.uri.queryParameters['refresh'] ?? ''),
        isNotNull,
      );
      final headers = captured!.headers.map(
        (key, value) => MapEntry(key.toLowerCase(), value),
      );
      expect(headers['cache-control'], 'no-cache, no-store, max-age=0');
      expect(headers['pragma'], 'no-cache');
      expect(headers['accept'], 'application/vnd.github.raw+json');
      expect(headers['x-github-api-version'], '2026-03-10');
    },
  );

  test('converts GitHub raw exam and solution URLs to Contents API URLs', () {
    const base =
        'https://raw.githubusercontent.com/AbderrahmaneSAOUDI/'
        'exahub-data/main/FST/MI/l1/s1/l1-mi-s1/';
    const examPath = 'l1-mi-s1-2025-2026-td-exahub-acceptance-20261229-a.pdf';
    const solutionPath =
        'l1-mi-s1-2025-2026-td-exahub-acceptance-20261229-a_solution.pdf';

    expect(
      githubContentsApiUrl('$base$examPath'),
      'https://api.github.com/repos/AbderrahmaneSAOUDI/exahub-data/contents/'
      'FST/MI/l1/s1/l1-mi-s1/$examPath?ref=main',
    );
    expect(
      githubContentsApiUrl('$base$solutionPath'),
      'https://api.github.com/repos/AbderrahmaneSAOUDI/exahub-data/contents/'
      'FST/MI/l1/s1/l1-mi-s1/$solutionPath?ref=main',
    );
    const customUrl = 'https://example.test/custom.pdf';
    expect(githubContentsApiUrl(customUrl), customUrl);
  });

  test(
    'loadCachedCatalog reads local cache without making network requests',
    () async {
      var requests = 0;
      final dio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              requests++;
              handler.reject(DioException(requestOptions: options));
            },
          ),
        );
      final cachedCatalog = _catalogWith(
        _item('https://example.invalid/exam.pdf'),
      );
      await File('${directory.path}/catalog_cache.json').writeAsString(
        jsonEncode(cachedCatalog.toJson()),
      );
      final service = CatalogService(
        dio: dio,
        downloads: PdfDownloadService(downloadDirectory: directory),
        cacheDirectory: directory,
      );

      final loaded = await service.loadCachedCatalog();
      expect(loaded.faculties.length, 1);
      expect(requests, 0);
    },
  );

  test(
    'downloadWithSolution fetches exam and solution together and enables instant local lookup',
    () async {
      final service = PdfDownloadService(downloadDirectory: directory);
      await server.set(
        '/exam.pdf',
        '%PDF-1.4 exam'.codeUnits,
        etag: '"exam-both-v1"',
      );
      await server.set(
        '/solution.pdf',
        '%PDF-1.4 solution'.codeUnits,
        etag: '"sol-both-v1"',
      );
      final item = _item(
        server.url('/exam.pdf').toString(),
        solutionUrl: server.url('/solution.pdf').toString(),
      );

      final progressEvents = <(int, int)>[];
      final files = await service.downloadWithSolution(
        item,
        onProgress: (received, total) => progressEvents.add((received, total)),
      );

      expect(await files.exam.readAsString(), '%PDF-1.4 exam');
      expect(await files.solution!.readAsString(), '%PDF-1.4 solution');
      expect(progressEvents, isNotEmpty);
      expect(await service.isFullyDownloaded(item), isTrue);

      final localExam = await service.getLocalFileIfExists(item);
      final localSol = await service.getLocalSolutionFileIfExists(item);
      expect(localExam?.path, files.exam.path);
      expect(localSol?.path, files.solution?.path);
      expect(server.getCount('/exam.pdf'), 1);
      expect(server.getCount('/solution.pdf'), 1);
    },
  );

  test(
    'updates solutions and removes cached files after confirmed deletion',
    () async {
      final service = PdfDownloadService(downloadDirectory: directory);
      await server.set(
        '/exam.pdf',
        '%PDF-1.4 exam'.codeUnits,
        etag: '"exam-v1"',
      );
      await server.set(
        '/solution.pdf',
        '%PDF-1.4 old solution'.codeUnits,
        etag: '"solution-v1"',
      );
      final item = _item(
        server.url('/exam.pdf').toString(),
        solutionUrl: server.url('/solution.pdf').toString(),
      );

      await service.download(item, onProgress: (_, _) {});
      final oldSolution = await service.downloadSolution(
        item,
        onProgress: (_, _) {},
      );
      expect(await oldSolution.readAsString(), '%PDF-1.4 old solution');

      await server.set(
        '/solution.pdf',
        '%PDF-1.4 new solution'.codeUnits,
        etag: '"solution-v2"',
      );
      final replacedSolution = await service.downloadSolution(
        item,
        onProgress: (_, _) {},
      );
      expect(await replacedSolution.readAsString(), '%PDF-1.4 new solution');

      await service.reconcileCatalog(
        _catalogWith(_item(server.url('/exam.pdf').toString())),
      );
      expect(await replacedSolution.exists(), isFalse);
      expect(await service.fileFor(item).then((file) => file.exists()), isTrue);

      await server.remove('/exam.pdf');
      await expectLater(
        service.download(item, onProgress: (_, _) {}),
        throwsA(isA<PdfNotFoundException>()),
      );
      expect(
        await service.fileFor(item).then((file) => file.exists()),
        isFalse,
      );

      await service.reconcileCatalog(const Catalog(faculties: []));
      expect(await directory.list().toList(), isEmpty);
    },
  );

  test(
    'preserves valid cache through offline periods and refreshes on reconnect',
    () async {
      final onlineService = PdfDownloadService(downloadDirectory: directory);
      await server.set(
        '/exam.pdf',
        '%PDF-1.4 before offline'.codeUnits,
        etag: '"offline-v1"',
      );
      final item = _item(server.url('/exam.pdf').toString());
      final cached = await onlineService.download(item, onProgress: (_, _) {});

      final offlineDio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              if (options.method == 'HEAD') {
                handler.reject(
                  DioException(
                    requestOptions: options,
                    type: DioExceptionType.connectionError,
                  ),
                );
              } else {
                handler.next(options);
              }
            },
          ),
        );
      final offlineService = PdfDownloadService(
        dio: offlineDio,
        downloadDirectory: directory,
      );
      final offline = await offlineService.download(
        item,
        onProgress: (_, _) {},
      );
      expect(offline.path, cached.path);
      expect(await offline.readAsString(), '%PDF-1.4 before offline');

      await server.set(
        '/exam.pdf',
        '%PDF-1.4 after reconnect'.codeUnits,
        etag: '"offline-v2"',
      );
      final reconnectedService = PdfDownloadService(
        downloadDirectory: directory,
      );
      final reconnected = await reconnectedService.download(
        item,
        onProgress: (_, _) {},
      );
      expect(await reconnected.readAsString(), '%PDF-1.4 after reconnect');
    },
  );

  test(
    'keeps the previous file after interruption or invalid replacement',
    () async {
      final service = PdfDownloadService(downloadDirectory: directory);
      await server.set(
        '/exam.pdf',
        '%PDF-1.4 last good copy'.codeUnits,
        etag: '"good-v1"',
      );
      final item = _item(server.url('/exam.pdf').toString());
      final target = await service.download(item, onProgress: (_, _) {});

      await server.set(
        '/exam.pdf',
        'server error'.codeUnits,
        etag: '"error-v2"',
        getStatus: HttpStatus.internalServerError,
      );
      await expectLater(
        service.download(item, onProgress: (_, _) {}),
        throwsA(isA<DioException>()),
      );
      expect(await target.readAsString(), '%PDF-1.4 last good copy');

      await server.set(
        '/exam.pdf',
        'not a PDF'.codeUnits,
        etag: '"invalid-v3"',
      );
      await expectLater(
        service.download(item, onProgress: (_, _) {}),
        throwsA(isA<FileSystemException>()),
      );
      expect(await target.readAsString(), '%PDF-1.4 last good copy');

      await target.writeAsString('corrupted local file');
      await server.set(
        '/exam.pdf',
        '%PDF-1.4 repaired local'.codeUnits,
        etag: '"repaired-v4"',
      );
      final repaired = await service.download(item, onProgress: (_, _) {});
      expect(await repaired.readAsString(), '%PDF-1.4 repaired local');
    },
  );

  test(
    'deduplicates concurrent requests and retries a mid-download revision',
    () async {
      final service = PdfDownloadService(downloadDirectory: directory);
      await server.set(
        '/exam.pdf',
        '%PDF-1.4 revision one'.codeUnits,
        etag: '"race-v1"',
      );
      server.beforeNextGet = () async {
        await server.set(
          '/exam.pdf',
          '%PDF-1.4 revision two'.codeUnits,
          etag: '"race-v2"',
        );
      };
      final item = _item(server.url('/exam.pdf').toString());

      final first = service.download(item, onProgress: (_, _) {});
      final second = service.download(item, onProgress: (_, _) {});
      final files = await Future.wait([first, second]);

      expect(files.first.path, files.last.path);
      expect(await files.first.readAsString(), '%PDF-1.4 revision two');
      expect(server.getCount('/exam.pdf'), 2);
    },
  );

  test(
    'catalog deletion during a download prevents stale cache commit',
    () async {
      final service = PdfDownloadService(downloadDirectory: directory);
      await server.set(
        '/exam.pdf',
        '%PDF-1.4 downloaded after deletion'.codeUnits,
        etag: '"deleted-race"',
      );
      final item = _item(server.url('/exam.pdf').toString());
      await service.reconcileCatalog(_catalogWith(item));
      server.beforeNextGet = () =>
          service.reconcileCatalog(const Catalog(faculties: []));

      await expectLater(
        service.download(item, onProgress: (_, _) {}),
        throwsA(isA<CatalogChangedException>()),
      );
      expect(
        await service.fileFor(item).then((file) => file.exists()),
        isFalse,
      );
      expect(await directory.list().toList(), isEmpty);
    },
  );
}

ExamItem _item(String pdfUrl, {String? solutionUrl}) => ExamItem(
  id: 'exam-1',
  title: 'Exam',
  academicYear: '2025-2026',
  category: 'Cours',
  pdfUrl: pdfUrl,
  sizeKb: 1,
  solutionUrl: solutionUrl,
  solutionSizeKb: solutionUrl == null ? null : 1,
);

Catalog _catalogWith(ExamItem item) => Catalog(
  faculties: [
    Faculty(
      id: 'science',
      name: 'Science',
      departments: [
        Department(
          id: 'math',
          name: 'Mathematics',
          years: [
            YearLevel(
              id: 'l1',
              name: 'First year',
              semesters: [
                Semester(
                  id: 's1',
                  name: 'Semester 1',
                  modules: [
                    Module(id: 'module-1', name: 'Algebra', exams: [item]),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    ),
  ],
);

class _PdfServer {
  _PdfServer._(this._server);

  final HttpServer _server;
  final Map<String, _PdfResponse> _responses = {};
  final Map<String, int> _getCounts = {};
  Future<void> Function()? beforeNextGet;

  static Future<_PdfServer> start() async =>
      _PdfServer._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));

  Uri url(String path) => Uri(
    scheme: 'http',
    host: _server.address.host,
    port: _server.port,
    path: path,
  );

  int getCount(String path) => _getCounts[path] ?? 0;

  Future<void> set(
    String path,
    List<int> bytes, {
    required String etag,
    int getStatus = HttpStatus.ok,
  }) async {
    _responses[path] = _PdfResponse(bytes, etag, getStatus);
    await _ready;
  }

  Future<void> remove(String path) async {
    _responses.remove(path);
    await _ready;
  }

  Future<void> get _ready async {
    if (_subscription == null) {
      _subscription = _server.listen(_handle);
    }
  }

  StreamSubscription<HttpRequest>? _subscription;

  Future<void> _handle(HttpRequest request) async {
    final response = request.response;
    var entry = _responses[request.uri.path];
    if (entry == null) {
      response.statusCode = HttpStatus.notFound;
      await response.close();
      return;
    }
    if (request.method == 'HEAD') {
      response.headers.set(HttpHeaders.etagHeader, entry.etag);
      response.headers.contentType = ContentType('application', 'pdf');
      response.headers.contentLength = entry.bytes.length;
      await response.close();
      return;
    }

    _getCounts.update(
      request.uri.path,
      (count) => count + 1,
      ifAbsent: () => 1,
    );
    final beforeGet = beforeNextGet;
    beforeNextGet = null;
    if (beforeGet != null) {
      await beforeGet();
      entry = _responses[request.uri.path];
      if (entry == null) {
        response.statusCode = HttpStatus.notFound;
        await response.close();
        return;
      }
    }
    response.statusCode = entry.getStatus;
    response.headers.set(HttpHeaders.etagHeader, entry.etag);
    response.headers.contentType = ContentType('application', 'pdf');
    if (entry.getStatus == HttpStatus.ok) response.add(entry.bytes);
    await response.close();
  }

  Future<void> close() async {
    await _subscription?.cancel();
    await _server.close(force: true);
  }
}

class _PdfResponse {
  const _PdfResponse(this.bytes, this.etag, this.getStatus);
  final List<int> bytes;
  final String etag;
  final int getStatus;
}
