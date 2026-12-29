import 'package:ExaHub/core/storage/retire_legacy_github_credentials.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'retires every legacy GitHub setting without reading credential values',
    () async {
      final deletedKeys = <String>[];

      await retireLegacyGitHubCredentials(
        deleteKey: (key) async => deletedKeys.add(key),
      );

      expect(deletedKeys, legacyGitHubCredentialKeys);
    },
  );

  test(
    'continues retiring keys when secure storage reports a failure',
    () async {
      final deletedKeys = <String>[];

      await expectLater(
        retireLegacyGitHubCredentials(
          deleteKey: (key) async {
            deletedKeys.add(key);
            if (key == legacyGitHubCredentialKeys.first) {
              throw StateError('test failure');
            }
          },
        ),
        throwsA(isA<StateError>()),
      );

      expect(deletedKeys, legacyGitHubCredentialKeys);
    },
  );
}
