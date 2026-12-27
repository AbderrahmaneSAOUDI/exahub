import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class GitHubCatalogService {
  GitHubCatalogService({Dio? dio, FlutterSecureStorage? storage})
    : _dio = dio ?? Dio(),
      _storage = storage ?? const FlutterSecureStorage();
  final Dio _dio;
  final FlutterSecureStorage _storage;
  static const _tokenKey = 'exahub.github.token';
  static const _ownerKey = 'exahub.github.owner';
  static const _repoKey = 'exahub.github.repo';
  static const _branchKey = 'exahub.github.branch';
  Future<String?> get token => _storage.read(key: _tokenKey);
  Future<String> get owner async =>
      await _storage.read(key: _ownerKey) ?? 'AbderrahmaneSAOUDI';
  Future<String> get repo async =>
      await _storage.read(key: _repoKey) ?? 'exahub-data';
  Future<String> get branch async =>
      await _storage.read(key: _branchKey) ?? 'main';

  Future<void> saveSettings({
    required String token,
    required String owner,
    required String repo,
    required String branch,
  }) async {
    await _storage.write(key: _tokenKey, value: token.trim());
    await _storage.write(key: _ownerKey, value: owner.trim());
    await _storage.write(key: _repoKey, value: repo.trim());
    await _storage.write(key: _branchKey, value: branch.trim());
  }

  Future<({Map<String, dynamic> json, String sha})> fetchCatalog() async {
    final response = await _request('GET', 'catalog.json');
    final content = base64.decode(
      (response.data!['content'] as String).replaceAll('\n', ''),
    );
    return (
      json: jsonDecode(utf8.decode(content)) as Map<String, dynamic>,
      sha: response.data!['sha'] as String,
    );
  }

  Future<void> putBytes(String path, List<int> bytes, String message) async {
    String? existingSha;
    try {
      existingSha = (await _request('GET', path)).data!['sha'] as String?;
    } on DioException catch (error) {
      if (error.response?.statusCode != 404) rethrow;
    }
    await _request(
      'PUT',
      path,
      data: {
        'message': message,
        'content': base64Encode(bytes),
        'branch': await branch,
        if (existingSha != null) 'sha': existingSha,
      },
    );
  }

  Future<void> deletePath(String path, String message) async {
    final current = await _request('GET', path);
    await _request(
      'DELETE',
      path,
      data: {
        'message': message,
        'sha': current.data!['sha'],
        'branch': await branch,
      },
    );
  }

  Future<void> saveCatalog(
    Map<String, dynamic> json,
    String sha,
    String message,
  ) async {
    await _request(
      'PUT',
      'catalog.json',
      data: {
        'message': message,
        'content': base64Encode(
          utf8.encode(const JsonEncoder.withIndent('  ').convert(json)),
        ),
        'sha': sha,
        'branch': await branch,
      },
    );
  }

  Future<Response<Map<String, dynamic>>> _request(
    String method,
    String path, {
    Object? data,
  }) async {
    final pat = await token;
    if (pat == null || pat.isEmpty)
      throw StateError('GitHub token is not configured');
    final url =
        'https://api.github.com/repos/${await owner}/${await repo}/contents/$path';
    return _dio.request<Map<String, dynamic>>(
      url,
      data: data,
      options: Options(
        method: method,
        headers: {
          'Authorization': 'Bearer $pat',
          'Accept': 'application/vnd.github+json',
          'X-GitHub-Api-Version': '2022-11-28',
        },
        responseType: ResponseType.json,
      ),
    );
  }
}
