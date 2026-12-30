import 'dart:async';

import 'package:app_links/app_links.dart';

import 'admin_api_client.dart';

/// Coordinates verified HTTPS Android App Links callbacks across cold starts,
/// warm starts, and process death during browser OAuth.
///
/// Deduplicates duplicate delivery of the same URI (for example when a platform
/// emits the initial launch URI on both `getInitialLink()` and `uriLinkStream`).
class AdminAuthLinkCoordinator {
  AdminAuthLinkCoordinator({
    Future<Uri?> Function()? getInitialLink,
    Stream<Uri>? uriLinkStream,
  }) : _getInitialLink = getInitialLink ?? _defaultGetInitialLink,
       _uriLinkStream = uriLinkStream ?? _defaultUriLinkStream();

  final Future<Uri?> Function() _getInitialLink;
  final Stream<Uri>? _uriLinkStream;

  final StreamController<Uri> _callbackController =
      StreamController<Uri>.broadcast();

  static const int _maxSeenUris = 16;

  StreamSubscription<Uri>? _subscription;
  final Set<String> _handledUris = {};
  Uri? _pendingUri;
  bool _hasActiveListener = false;
  bool _started = false;

  /// Stream of deduplicated, verified Admin App Link callback URIs.
  Stream<Uri> get callbacks => _callbackController.stream;

  /// Starts listening for initial (cold-start) and subsequent (warm-start)
  /// verified callback links. Calling more than once is a no-op.
  Future<void> start({
    required void Function(Uri uri) onNewRouteCallback,
  }) async {
    if (_started) return;
    _started = true;

    _subscription = _uriLinkStream?.listen(
      (uri) => _handleIncoming(uri, onNewRouteCallback: onNewRouteCallback),
      onError: (_) {
        // Ignore unrelated malformed deep links.
      },
    );

    try {
      final initialUri = await _getInitialLink();
      if (initialUri != null) {
        _handleIncoming(initialUri, onNewRouteCallback: onNewRouteCallback);
      }
    } on Object {
      // Initial link lookup is optional in tests or unsupported platforms.
    }
  }

  /// Marks whether an `AdminScreen` instance is actively subscribed.
  void setActiveAdminListener(bool active) {
    _hasActiveListener = active;
  }

  /// Consumes and clears a buffered cold-start/background callback URI.
  Uri? takePendingCallback() {
    final uri = _pendingUri;
    _pendingUri = null;
    return uri;
  }

  void _handleIncoming(
    Uri uri, {
    required void Function(Uri uri) onNewRouteCallback,
  }) {
    if (!isAdminAuthCallbackUri(uri)) return;
    final key = uri.toString();
    if (_handledUris.contains(key)) return;
    _handledUris.add(key);
    if (_handledUris.length > _maxSeenUris) {
      _handledUris.remove(_handledUris.first);
    }

    if (_hasActiveListener) {
      _callbackController.add(uri);
      return;
    }

    _pendingUri = uri;
    onNewRouteCallback(uri);
  }

  void dispose() {
    _subscription?.cancel();
    _callbackController.close();
  }

  static Future<Uri?> _defaultGetInitialLink() async {
    try {
      return await AppLinks().getInitialLink();
    } on Object {
      return null;
    }
  }

  static Stream<Uri>? _defaultUriLinkStream() {
    try {
      return AppLinks().uriLinkStream;
    } on Object {
      return null;
    }
  }
}
