typedef SecureKeyDelete = Future<void> Function(String key);

const legacyGitHubCredentialKeys = [
  'exahub.github.token',
  'exahub.github.owner',
  'exahub.github.repo',
  'exahub.github.branch',
];

Future<void> retireLegacyGitHubCredentials({
  required SecureKeyDelete deleteKey,
}) async {
  Object? failure;
  for (final key in legacyGitHubCredentialKeys) {
    try {
      await deleteKey(key);
    } on Object catch (error) {
      failure ??= error;
    }
  }
  if (failure != null) {
    throw StateError('Legacy credential cleanup could not finish.');
  }
}
