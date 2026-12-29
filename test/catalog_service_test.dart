import 'dart:io';

import 'package:ExaHub/features/catalog/data/catalog_service.dart';
import 'package:ExaHub/features/catalog/models/catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('re-downloads a replaced PDF for the same catalog item', () async {
    final directory = await Directory.systemTemp.createTemp('exahub-pdf-');
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final responses = <String, List<int>>{
      '/old.pdf': '%PDF-1.4 old document'.codeUnits,
      '/new.pdf': '%PDF-1.7 replacement document'.codeUnits,
      '/invalid.pdf': 'not a PDF response'.codeUnits,
    };
    final subscription = server.listen((request) async {
      request.response
        ..headers.contentType = ContentType('application', 'pdf')
        ..add(responses[request.uri.path]!);
      await request.response.close();
    });
    addTearDown(() async {
      await subscription.cancel();
      await server.close(force: true);
      await directory.delete(recursive: true);
    });

    final service = PdfDownloadService(downloadDirectory: directory);
    ExamItem itemFor(String path) => ExamItem(
      id: 'exam-1',
      title: 'Exam',
      academicYear: '2025-2026',
      category: 'Cours',
      pdfUrl: 'http://${server.address.host}:${server.port}$path',
      sizeKb: 1,
    );
    final original = itemFor('/old.pdf');
    final replacement = itemFor('/new.pdf');

    final firstFile = await service.download(original, onProgress: (_, _) {});
    expect(await service.isDownloaded(original), isTrue);
    expect(await service.isDownloaded(replacement), isFalse);

    final replacementFile = await service.download(
      replacement,
      onProgress: (_, _) {},
    );
    expect(replacementFile.path, firstFile.path);
    expect(await service.isDownloaded(replacement), isTrue);
    expect(
      await replacementFile.readAsString(),
      '%PDF-1.7 replacement document',
    );

    final invalid = itemFor('/invalid.pdf');
    await expectLater(
      service.download(invalid, onProgress: (_, _) {}),
      throwsA(isA<FileSystemException>()),
    );
    expect(await service.isDownloaded(invalid), isFalse);
  });
}
